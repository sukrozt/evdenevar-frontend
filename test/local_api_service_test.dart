import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/item.dart';
import 'package:flutter_application_1/models/item_category.dart';
import 'package:flutter_application_1/services/api_service.dart';
import 'package:flutter_application_1/services/local_api_service.dart';
import 'package:flutter_application_1/services/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryStorage implements Storage {
  String? text;
  bool full = false;

  @override
  Future<String?> read() async => text;

  @override
  Future<void> write(String text) async {
    if (full) throw const FileSystemException('full');
    this.text = text;
  }
}

void main() {
  late MemoryStorage storage;
  late LocalApiService api;
  late int kitchen;
  http.Response Function(http.Request) site = (_) => http.Response('', 404);

  LocalApiService open(Storage storage) => LocalApiService(
    storage: storage,
    client: MockClient((request) async => site(request)),
  );

  Matcher failsWith(String message) =>
      throwsA(isA<ApiException>().having((e) => e.message, 'message', contains(message)));

  Item item(String name, {double amount = 1, bool available = true, DateTime? date}) => Item(
    name: name,
    category: ItemCategory.food,
    amount: amount,
    unit: 'adet',
    isAvailable: available,
    bestBefore: date,
    roomId: kitchen,
  );

  Future<Item> add(Item item) async {
    await api.addItem(item);
    return (await api.fetchItems()).last;
  }

  setUp(() async {
    storage = MemoryStorage();
    api = open(storage);
    kitchen = (await api.addRoom('Mutfak', (await api.addLocation('Ev')).id)).id;
  });

  test('everything is still there after a restart', () async {
    final date = DateTime(2027, 1, 5);
    final milk = await add(item('Süt', amount: 1.5, date: date));
    api = open(storage);
    final location = (await api.fetchLocations()).single;
    expect([location.name, location.rooms.single.name], ['Ev', 'Mutfak']);
    final loaded = (await api.fetchItems()).single;
    expect(loaded.toJson(), milk.toJson());
    expect([loaded.id, loaded.bestBefore], [milk.id, date]);
    // New ids do not repeat old ones.
    expect((await api.addLocation('Yazlık')).id, greaterThan(milk.id!));
  });

  test('locations and rooms', () async {
    final home = (await api.fetchLocations()).single;
    await expectLater(api.addLocation(' Ev '), failsWith('zaten var'));
    final other = await api.addLocation('Yazlık');
    await expectLater(api.renameLocation(other.id, 'Ev'), failsWith('zaten var'));
    await api.renameLocation(other.id, 'Yazlık');
    await api.renameRoom(kitchen, 'Kiler');
    expect((await api.fetchLocations()).first.rooms.single.name, 'Kiler');
    await expectLater(api.addRoom('Oda', 999), failsWith('Mekan bulunamadı'));

    await add(item('Süt'));
    await api.deleteLocation(home.id);
    expect((await api.fetchLocations()).single.name, 'Yazlık');
    expect(await api.fetchItems(), isEmpty);
    await expectLater(api.deleteRoom(kitchen), failsWith('Oda bulunamadı'));
  });

  test('deleting a room deletes its items', () async {
    await add(item('Süt'));
    await api.deleteRoom(kitchen);
    expect((await api.fetchLocations()).single.rooms, isEmpty);
    expect(await api.fetchItems(), isEmpty);
  });

  test('stock follows the same rules as in the backend', () async {
    final date = DateTime(2027);
    var milk = await add(item('Süt', amount: 0.3, date: date));
    milk = await api.adjustItem(milk.id!, -0.1);
    expect([milk.amount, milk.bestBefore], [0.2, date]);
    milk = await api.adjustItem(milk.id!, -5);
    expect([milk.stock, milk.isAvailable, milk.bestBefore], [0, false, null]);
    expect((await api.adjustItem(milk.id!, 1)).stock, 1);

    final eggs = await add(item('Yumurta', amount: 3, available: false, date: date));
    expect(eggs.bestBefore, isNull);
    expect((await api.adjustItem(eggs.id!, 1)).amount, 1);
    await api.updateItem(eggs.asBought(amount: 2, bestBefore: date));
    expect((await api.fetchItems()).last.bestBefore, date);

    // Taps that come faster than they can be saved all count.
    await Future.wait([for (var i = 0; i < 5; i++) api.adjustItem(milk.id!, 1)]);
    expect((await api.fetchItems()).first.amount, 6);
    await api.deleteItem(milk.id!);
    await expectLater(api.adjustItem(milk.id!, 1), failsWith('Eşya bulunamadı'));
  });

  test('an item without a room can still be changed', () async {
    final data = json.decode(storage.text!);
    data['items'].add({'id': data['next_id']++, ...item('Eski').toJson(), 'room_id': null});
    api = open(MemoryStorage()..text = json.encode(data));
    final old = (await api.fetchItems()).single;
    await api.updateItem(old.asFinished());
    expect((await api.fetchItems()).single.isAvailable, false);
  });

  test('a failed save changes nothing and does not block later ones', () async {
    storage.full = true;
    await expectLater(api.addItem(item('Süt')), failsWith('kaydedilemedi'));
    expect(await api.fetchItems(), isEmpty);
    storage.full = false;
    await add(item('Un'));
    expect((await api.fetchItems()).single.name, 'Un');
  });

  test('unreadable data is reported and never overwritten', () async {
    final broken = MemoryStorage()..text = '{"version": 1, "locat';
    final service = open(broken);
    await expectLater(service.fetchLocations(), failsWith('okunamadı'));
    await expectLater(service.addLocation('Ev'), failsWith('okunamadı'));
    expect(broken.text, '{"version": 1, "locat');
    // A backup gets it going again.
    await service.restoreBackup(await api.exportBackup());
    expect((await service.fetchLocations()).single.name, 'Ev');
  });

  test('backup and restore', () async {
    await add(item('Süt'));
    final backup = await api.exportBackup();
    expect(LocalApiService.countItems(backup), 1);
    await api.deleteRoom(kitchen);
    await api.restoreBackup(backup);
    expect((await api.fetchItems()).single.name, 'Süt');
    expect((await open(storage).fetchItems()).single.name, 'Süt');

    final duplicateIds = backup.replaceFirst(RegExp('"next_id": \\d+'), '"next_id": 1');
    for (final bad in ['', '[]', '{}', 'merhaba', '{"version": 2}', duplicateIds]) {
      expect(() => LocalApiService.countItems(bad), failsWith('yedeği değil'));
    }
  });

  test('files survive an interrupted write', () async {
    final directory = await Directory.systemTemp.createTemp('evdenevar');
    addTearDown(() => directory.delete(recursive: true));
    final files = FileStorage(directory: directory);
    expect(await files.read(), isNull);
    await files.write('bir');
    await files.write('iki ğüş');
    File('${directory.path}/evdenevar.json.tmp').writeAsStringSync('yar');
    expect(await FileStorage(directory: directory).read(), 'iki ğüş');
  });

  test('checks a recipe from a link', () async {
    await add(item('Süt', available: false));
    await add(item('Pınar süt', amount: 2));
    await add(item('Yumurta', available: false));
    site = (request) {
      expect(request.url.toString(), 'https://example.com/kek');
      final recipe = {
        '@graph': [
          {'@type': 'WebPage'},
          {
            '@type': ['Recipe'],
            'name': 'Kek &amp; krema',
            'recipeIngredient': ['1 su bardağı süt', '3 yumurta', '2 bardak un', '1 tutam un'],
          },
        ],
      };
      return http.Response.bytes(
        utf8.encode('<script type="application/ld+json">${json.encode(recipe)}</script>'),
        200,
      );
    };
    final recipe = await api.checkRecipe(' https://example.com/kek ');
    expect(recipe.title, 'Kek & krema');
    expect(
      {for (final i in recipe.ingredients) i.name: i.item?.name},
      {'süt': 'Pınar süt', 'yumurta': 'Yumurta', 'un': null},
    );
    expect(await api.fetchItems(), hasLength(3));

    site = (_) => http.Response('<p>Merhaba</p>', 200);
    await expectLater(api.checkRecipe('https://example.com'), failsWith('Malzeme bulunamadı'));
    site = (_) => throw http.ClientException('offline');
    await expectLater(api.checkRecipe('https://example.com'), failsWith('açılamadı'));
    final pasted = await api.checkRecipe('2 yumurta\n\n1 paket maya');
    expect([for (final i in pasted.ingredients) i.name], ['yumurta', 'maya']);
  });

  testWidgets('the app runs without a backend and offers backups', (tester) async {
    final fresh = MemoryStorage();
    await tester.pumpWidget(EvdeNeVarApp(api: open(fresh)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eşya ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Kumanda');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Kumanda'), findsOneWidget);
    expect(LocalApiService.countItems(fresh.text!), 1);

    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(PopupMenuButton<VoidCallback>),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('💾 Yedek al'), findsOneWidget);
    expect(find.text('📂 Yedeği geri yükle'), findsOneWidget);
  });
}
