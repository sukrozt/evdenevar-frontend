import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_application_1/services/http_api_service.dart';

/// In-memory stand-in for the FastAPI backend.
class FakeBackend {
  final locations = <Map<String, dynamic>>[];
  final items = <Map<String, dynamic>>[];
  final requests = <String>[];
  bool offline = false;

  /// What the recipe check answers; an error message when it is a String.
  Object recipe = '';
  final recipeSources = <String>[];
  int _nextId = 1;

  late final api = HttpApiService(client: MockClient(_handle));

  Map<String, dynamic> addLocation(String name) {
    final location = {'id': _nextId++, 'name': name, 'rooms': <Map<String, dynamic>>[]};
    locations.add(location);
    return location;
  }

  Map<String, dynamic> addRoom(Map<String, dynamic> location, String name) {
    final room = {'id': _nextId++, 'name': name, 'location_id': location['id']};
    (location['rooms'] as List).add(room);
    return room;
  }

  Map<String, dynamic> addItem(int roomId, String name, [Map<String, dynamic> extra = const {}]) {
    final item = {
      'id': _nextId++, 'name': name, 'amount': 1.0, 'unit': 'adet',
      'is_available': true, 'room_id': roomId, ...extra,
    };
    items.add(item);
    return item;
  }

  Future<http.Response> _handle(http.Request request) async {
    if (offline) throw http.ClientException('offline');
    final path = request.url.path;
    requests.add('${request.method} $path');
    if (!path.endsWith('/')) return http.Response('', 307);

    final parts = request.url.pathSegments.where((s) => s.isNotEmpty).toList();
    final id = parts.length > 1 ? int.tryParse(parts[1]) : null;
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : json.decode(request.body) as Map<String, dynamic>;

    switch ((request.method, parts.first, parts.length)) {
      case ('GET', 'locations', 1):
        return _ok(locations);
      case ('POST', 'locations', 1):
        if (locations.any((l) => l['name'] == body['name'])) {
          return http.Response(json.encode({'detail': 'Name is taken'}), 409);
        }
        return _ok(addLocation(body['name']));
      case ('POST', 'locations', 3):
        return _ok(addRoom(locations.firstWhere((l) => l['id'] == id), body['name']));
      case ('DELETE', 'locations', 2):
        locations.removeWhere((l) => l['id'] == id);
        return _ok({});
      case ('POST', 'recipes', 2):
        recipeSources.add(body['source']);
        return switch (recipe) {
          final String error => http.Response.bytes(
            utf8.encode(json.encode({'detail': error})),
            422,
          ),
          final answer => _ok(answer),
        };
      case ('GET', 'items', 1):
        return _ok(items);
      case ('POST', 'items', 1):
        return _ok(addItem(body['room_id'], body['name'], body));
      case ('POST', 'items', 3):
        final item = items.firstWhere((i) => i['id'] == id);
        final num stock = item['is_available'] ? item['amount'] : 0;
        final num wanted = stock + body['delta'];
        item['amount'] = wanted > 0 ? wanted : 0;
        item['is_available'] = wanted > 0;
        if (wanted <= 0) item['best_before'] = null;
        return _ok(item);
      case ('PUT', 'items', 2):
        if (!body['is_available'] || body['amount'] == 0) body['best_before'] = null;
        return _ok(items.firstWhere((i) => i['id'] == id)..addAll(body));
      case ('DELETE', 'items', 2):
        items.removeWhere((i) => i['id'] == id);
        return _ok({});
    }
    return http.Response('unexpected ${request.method} $path', 500);
  }

  http.Response _ok(Object body) => http.Response.bytes(utf8.encode(json.encode(body)), 200);
}
