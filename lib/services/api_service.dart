import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/location.dart';
import '../models/item.dart';

class ApiService {
  // Use 10.0.2.2 for Android Emulator, 127.0.0.1 for iOS Simulator/Web
  static const String baseUrl = 'http://127.0.0.1:8000';

  Future<List<Location>> fetchLocations() async {
    final response = await http.get(Uri.parse('$baseUrl/locations/'));
    if (response.statusCode == 200) {
      List data = json.decode(response.body);
      return data.map((json) => Location.fromJson(json)).toList();
    } else {
      throw Exception('Mekanlar getirilemedi: ${response.statusCode}');
    }
  }

  Future<void> createDefaultLocationAndRoom() async {
    final locRes = await http.post(
      Uri.parse('$baseUrl/locations/'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"name": "Home"}),
    );
    if (locRes.statusCode == 200) {
      final locData = json.decode(locRes.body);
      final locId = locData['id'];
      await http.post(
        Uri.parse('$baseUrl/locations/$locId/rooms/'),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"name": "General"}),
      );
    }
  }

  Future<List<Item>> fetchItemsForRoom(int roomId) async {
    final response = await http.get(Uri.parse('$baseUrl/rooms/$roomId/items/'));
    if (response.statusCode == 200) {
      List data = json.decode(response.body);
      return data.map((json) => Item.fromJson(json)).toList();
    } else {
      throw Exception('Eşyalar getirilemedi: ${response.statusCode}');
    }
  }

  Future<void> addItem(String name, String amount, String unit, bool isAvailable, int roomId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/items/'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "name": name,
        "amount": double.tryParse(amount) ?? 1.0,
        "unit": unit,
        "is_available": isAvailable,
        "room_id": roomId
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Eşya eklenemedi: ${response.statusCode}');
    }
  }

  Future<void> addLocation(String name) async {
    final response = await http.post(
      Uri.parse('$baseUrl/locations/'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"name": name}),
    );
    if (response.statusCode != 200) {
      throw Exception('Mekan eklenemedi: ${response.statusCode}');
    }
  }

  Future<void> addRoom(String name, int locationId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/locations/$locationId/rooms/'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"name": name}),
    );
    if (response.statusCode != 200) {
      throw Exception('Oda eklenemedi: ${response.statusCode}');
    }
  }

  Future<void> deleteLocation(int locationId) async {
    final response = await http.delete(Uri.parse('$baseUrl/locations/$locationId'));
    if (response.statusCode != 200) {
      throw Exception('Mekan silinemedi: ${response.statusCode}');
    }
  }

  Future<void> deleteRoom(int roomId) async {
    final response = await http.delete(Uri.parse('$baseUrl/rooms/$roomId'));
    if (response.statusCode != 200) {
      throw Exception('Oda silinemedi: ${response.statusCode}');
    }
  }
}

