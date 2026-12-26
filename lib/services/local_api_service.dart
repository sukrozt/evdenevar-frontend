import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/item.dart';
import '../models/location.dart';
import '../models/recipe.dart';
import '../models/room.dart';
import '../text.dart';
import 'api_service.dart';
import 'recipe_parser.dart';
import 'storage.dart';

/// Keeps the inventory on the device itself, by the same rules as the backend.
///
/// The data is one JSON document, which is also what a backup contains:
/// `{version, next_id, locations: [{id, name, rooms: [...]}], items: [...]}`.
class LocalApiService extends ApiService {
  LocalApiService({required this._storage, required this._client});

  final Storage _storage;
  final http.Client _client;

  static const _version = 1;

  String? _saved;
  Future<void> _lastChange = Future.value();

  Future<String> _load() async {
    if (_saved case final saved?) return saved;
    final String text;
    try {
      text =
          await _storage.read() ??
          json.encode({'version': _version, 'next_id': 1, 'locations': [], 'items': []});
      _validate(text);
    } catch (e) {
      // Never replaced by an empty inventory: the file may still be rescued.
      debugPrint('Reading the inventory failed: $e');
      throw ApiException('Kayıtlar okunamadı');
    }
    return _saved = text;
  }

  Future<_Data> _read() async => _Data(json.decode(await _load()));

  /// Runs [action] on a copy, which only counts once it is safely stored.
  /// Changes wait for each other, so that none is lost.
  Future<T> _change<T>(T Function(_Data data) action) {
    final change = _lastChange.then((_) async {
      final data = await _read();
      final result = action(data);
      await _save(json.encode(data.json));
      return result;
    });
    _lastChange = change.then((_) {}, onError: (_) {});
    return change;
  }

  Future<void> _save(String text) async {
    try {
      await _storage.write(text);
    } catch (e) {
      debugPrint('Saving the inventory failed: $e');
      throw ApiException('Telefona kaydedilemedi');
    }
    _saved = text;
  }

  // --- Locations and rooms ---

  @override
  Future<List<Location>> fetchLocations() async {
    final data = await _read();
    return data.locations.map(Location.fromJson).toList();
  }

  @override
  Future<Location> addLocation(String name) => _change((data) {
    data.checkLocationName(name);
    final location = {'id': data.newId(), 'name': name.trim(), 'rooms': <dynamic>[]};
    data.locations.add(location);
    return Location.fromJson(location);
  });

  @override
  Future<void> renameLocation(int locationId, String name) => _change((data) {
    final location = data.location(locationId);
    data.checkLocationName(name, exceptId: locationId);
    location['name'] = name.trim();
  });

  @override
  Future<void> deleteLocation(int locationId) => _change((data) {
    final location = data.location(locationId);
    for (final room in location['rooms'] as List) {
      data.deleteItemsOf(room['id']);
    }
    data.locations.remove(location);
  });

  @override
  Future<Room> addRoom(String name, int locationId) => _change((data) {
    final room = {'id': data.newId(), 'name': name.trim(), 'location_id': locationId};
    (data.location(locationId)['rooms'] as List).add(room);
    return Room.fromJson(room);
  });

  @override
  Future<void> renameRoom(int roomId, String name) =>
      _change((data) => data.room(roomId)['name'] = name.trim());

  @override
  Future<void> deleteRoom(int roomId) => _change((data) {
    data.room(roomId);
    for (final location in data.locations) {
      (location['rooms'] as List).removeWhere((room) => room['id'] == roomId);
    }
    data.deleteItemsOf(roomId);
  });

  // --- Items ---

  @override
  Future<List<Item>> fetchItems() async => (await _read()).items.map(Item.fromJson).toList();

  Map<String, dynamic> _itemJson(Item item, int id) => {
    'id': id,
    ...item.toJson(),
    // The date belongs to what is at home; the next purchase gets its own.
    if (item.stock == 0) 'best_before': null,
  };

  @override
  Future<void> addItem(Item item) => _change((data) {
    if (item.roomId case final roomId?) data.room(roomId);
    data.items.add(_itemJson(item, data.newId()));
  });

  @override
  Future<void> updateItem(Item item) => _change((data) {
    final index = data.itemIndex(item.id!);
    // An item without a room may stay like that.
    if (item.roomId != data.items[index]['room_id']) data.room(item.roomId!);
    data.items[index] = _itemJson(item, item.id!);
  });

  @override
  Future<Item> adjustItem(int itemId, double delta) => _change((data) {
    final json = data.items[data.itemIndex(itemId)];
    // Rounded, because 0.3 - 0.1 is not exactly 0.2.
    final wanted = ((Item.fromJson(json).stock + delta) * 1000).round() / 1000;
    json['amount'] = wanted > 0 ? wanted : 0;
    json['is_available'] = wanted > 0;
    if (wanted <= 0) json['best_before'] = null;
    return Item.fromJson(json);
  });

  @override
  Future<void> deleteItem(int itemId) =>
      _change((data) => data.items.removeAt(data.itemIndex(itemId)));

  // --- Recipes ---

  @override
  Future<Recipe> checkRecipe(String source) async {
    final text = source.trim();
    final RecipePage page;
    if (RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(text)) {
      page = readRecipePage(await downloadPage(_client, text));
    } else {
      page = RecipePage(lines: text.split('\n'));
    }

    final items = await fetchItems();
    final ingredients = <String, RecipeIngredient>{};
    for (final line in page.lines) {
      for (final name in ingredientNames(line)) {
        final matches = items.where((item) => isSameProduct(name, item.name));
        ingredients.putIfAbsent(
          foldText(name),
          () => RecipeIngredient(
            name: name,
            line: line.trim(),
            // Prefer something that is at home over the same thing that ran out.
            item: matches.where((item) => item.stock > 0).firstOrNull ?? matches.firstOrNull,
          ),
        );
      }
    }
    if (ingredients.isEmpty) {
      throw ApiException('Malzeme bulunamadı. Malzemeleri kopyalayıp yapıştırabilirsin');
    }
    return Recipe(title: page.title, ingredients: ingredients.values.toList());
  }

  // --- Backup ---

  Future<String> exportBackup() async {
    await _lastChange;
    return const JsonEncoder.withIndent('  ').convert(json.decode(await _load()));
  }

  /// The number of items in a backup. Throws when [text] is not a backup.
  static int countItems(String text) {
    try {
      return _validate(text);
    } catch (e) {
      debugPrint('Not a backup: $e');
      throw ApiException('Bu dosya bir Evde Ne Var yedeği değil');
    }
  }

  /// Replaces everything with the contents of a backup.
  Future<void> restoreBackup(String text) {
    countItems(text);
    // Works even when the current data can not be read any more.
    final restore = _lastChange.then((_) => _save(text));
    _lastChange = restore.then((_) {}, onError: (_) {});
    return restore;
  }

  /// Throws unless [text] can be used completely. Returns the number of items.
  static int _validate(String text) {
    final data = _Data(json.decode(text));
    if (data.json['version'] != _version) throw const FormatException('Unknown version');
    final ids = <int>[];
    for (final location in data.locations) {
      Location.fromJson(location);
      ids.add(location['id'] as int);
      ids.addAll([for (final room in location['rooms'] as List) room['id'] as int]);
    }
    for (final item in data.items) {
      Item.fromJson(item).toJson();
      ids.add(item['id'] as int);
    }
    if (ids.any((id) => id >= (data.json['next_id'] as int))) {
      throw const FormatException('next_id is already in use');
    }
    return data.items.length;
  }
}

/// Typed access to the JSON document.
class _Data {
  final Map<String, dynamic> json;
  final List<Map<String, dynamic>> locations;
  final List<Map<String, dynamic>> items;

  _Data._(this.json, this.locations, this.items);

  factory _Data(dynamic decoded) {
    final json = decoded as Map<String, dynamic>;
    final locations = (json['locations'] as List).cast<Map<String, dynamic>>();
    final items = (json['items'] as List).cast<Map<String, dynamic>>();
    return _Data._(json, locations, items);
  }

  int newId() {
    final id = json['next_id'] as int;
    json['next_id'] = id + 1;
    return id;
  }

  Map<String, dynamic> location(int id) => locations.firstWhere(
    (location) => location['id'] == id,
    orElse: () => throw ApiException('Mekan bulunamadı'),
  );

  Map<String, dynamic> room(int id) {
    for (final location in locations) {
      for (final room in location['rooms'] as List) {
        if (room['id'] == id) return room;
      }
    }
    throw ApiException('Oda bulunamadı');
  }

  int itemIndex(int id) {
    final index = items.indexWhere((item) => item['id'] == id);
    if (index < 0) throw ApiException('Eşya bulunamadı');
    return index;
  }

  void deleteItemsOf(int roomId) => items.removeWhere((item) => item['room_id'] == roomId);

  void checkLocationName(String name, {int? exceptId}) {
    if (locations.any((l) => l['name'] == name.trim() && l['id'] != exceptId)) {
      throw ApiException('Bu isimde bir mekan zaten var');
    }
  }
}
