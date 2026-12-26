import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/location.dart';
import '../models/room.dart';
import '../models/item.dart';
import '../models/recipe.dart';
import 'api_service.dart';

/// Talks to the FastAPI backend.
class HttpApiService extends ApiService {
  HttpApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _timeout = Duration(seconds: 10);
  static const baseUrl = configuredApiUrl == '' ? 'http://127.0.0.1:8000' : configuredApiUrl;

  // Paths must end with "/": the backend redirects otherwise, and redirects of
  // POST/PUT/DELETE are not followed outside the browser.
  Future<dynamic> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
    Duration timeout = _timeout,
  ]) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = json.encode(body);
    }

    final http.Response response;
    try {
      response = await (() async => http.Response.fromStream(
        await _client.send(request),
      ))().timeout(timeout);
    } catch (e) {
      debugPrint('$method $path failed: $e');
      throw ApiException('Sunucuya ulaşılamadı');
    }

    if (response.statusCode != 200) {
      throw ApiException(_errorDetail(response));
    }
    return json.decode(utf8.decode(response.bodyBytes));
  }

  String _errorDetail(http.Response response) {
    try {
      final detail = json.decode(utf8.decode(response.bodyBytes))['detail'];
      if (detail is String) return detail;
    } catch (_) {
      // Not a JSON error body; fall back to the status code.
    }
    return 'Sunucu hatası (${response.statusCode})';
  }

  @override
  Future<List<Location>> fetchLocations() async {
    final List data = await _send('GET', '/locations/');
    return data.map((json) => Location.fromJson(json)).toList();
  }

  @override
  Future<Location> addLocation(String name) async =>
      Location.fromJson(await _send('POST', '/locations/', {'name': name}));

  @override
  Future<void> renameLocation(int locationId, String name) =>
      _send('PUT', '/locations/$locationId/', {'name': name});

  @override
  Future<void> deleteLocation(int locationId) => _send('DELETE', '/locations/$locationId/');

  @override
  Future<Room> addRoom(String name, int locationId) async =>
      Room.fromJson(await _send('POST', '/locations/$locationId/rooms/', {'name': name}));

  @override
  Future<void> renameRoom(int roomId, String name) =>
      _send('PUT', '/rooms/$roomId/', {'name': name});

  @override
  Future<void> deleteRoom(int roomId) => _send('DELETE', '/rooms/$roomId/');

  @override
  Future<List<Item>> fetchItems() async {
    final List data = await _send('GET', '/items/');
    return data.map((json) => Item.fromJson(json)).toList();
  }

  /// [source] is a link, or the ingredients themselves. Takes longer because
  /// the backend has to download the page first.
  @override
  Future<Recipe> checkRecipe(String source) async => Recipe.fromJson(
    await _send('POST', '/recipes/check/', {'source': source}, const Duration(seconds: 25)),
  );

  @override
  Future<void> addItem(Item item) => _send('POST', '/items/', item.toJson());

  @override
  Future<void> updateItem(Item item) => _send('PUT', '/items/${item.id}/', item.toJson());

  /// Returns the item as it is after the change.
  @override
  Future<Item> adjustItem(int itemId, double delta) async =>
      Item.fromJson(await _send('POST', '/items/$itemId/adjust/', {'delta': delta}));

  @override
  Future<void> deleteItem(int itemId) => _send('DELETE', '/items/$itemId/');
}
