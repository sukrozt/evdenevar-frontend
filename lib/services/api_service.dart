import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/item.dart';
import '../models/location.dart';
import '../models/recipe.dart';
import '../models/room.dart';
import 'http_api_service.dart';
import 'local_api_service.dart';
import 'storage.dart';

/// Has a message that can be shown to the user.
class ApiException implements Exception {
  final String message;

  ApiException(this.message);

  @override
  String toString() => message;
}

/// Set with `--dart-define=API_URL=http://192.168.1.10:8000`.
const configuredApiUrl = String.fromEnvironment('API_URL');

/// Where the inventory is kept. Every method throws an [ApiException] when it
/// fails.
abstract class ApiService {
  ApiService();

  /// A phone keeps its own data, unless it was built for a backend. Everything
  /// else uses the backend.
  factory ApiService.forThisDevice() {
    final onPhone =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return onPhone && configuredApiUrl.isEmpty
        ? LocalApiService(storage: FileStorage(), client: http.Client())
        : HttpApiService();
  }

  Future<List<Location>> fetchLocations();
  Future<Location> addLocation(String name);
  Future<void> renameLocation(int locationId, String name);

  /// Deletes its rooms and their items, too.
  Future<void> deleteLocation(int locationId);

  Future<Room> addRoom(String name, int locationId);
  Future<void> renameRoom(int roomId, String name);

  /// Deletes its items, too.
  Future<void> deleteRoom(int roomId);

  Future<List<Item>> fetchItems();
  Future<void> addItem(Item item);
  Future<void> updateItem(Item item);

  /// Adds [delta] to the stock and returns the changed item.
  Future<Item> adjustItem(int itemId, double delta);
  Future<void> deleteItem(int itemId);

  /// Compares a recipe with what is at home. [source] is a link, or the
  /// ingredients themselves.
  Future<Recipe> checkRecipe(String source);

  Future<void> createDefaultLocationAndRoom() async {
    final location = await addLocation('Ev');
    await addRoom('Genel', location.id);
  }
}
