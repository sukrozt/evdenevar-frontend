class Room {
  final int id;
  final String name;
  final int? locationId;

  Room({
    required this.id,
    required this.name,
    this.locationId,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'Noname Room',
      locationId: json['location_id'],
    );
  }
}

