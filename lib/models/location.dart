import 'room.dart';

class Location {
  final int id;
  final String name;
  final List<Room> rooms;

  Location({
    required this.id,
    required this.name,
    required this.rooms,
  });

  factory Location.fromJson(Map<String, dynamic> json) {
    var roomsList = json['rooms'] as List? ?? [];
    List<Room> parsedRooms = roomsList.map((r) => Room.fromJson(r)).toList();

    return Location(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'Noname Location',
      rooms: parsedRooms,
    );
  }
}

