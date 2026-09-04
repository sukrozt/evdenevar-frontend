class Item {
  final int id;
  final String name;
  final String? category;
  final String? brand;
  final double amount;
  final String unit;
  final bool isAvailable;
  final int? roomId;

  Item({
    required this.id,
    required this.name,
    this.category,
    this.brand,
    required this.amount,
    required this.unit,
    required this.isAvailable,
    this.roomId,
  });

  factory Item.fromJson(Map<String, dynamic> json) {
    return Item(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'Unknown Item',
      category: json['category'],
      brand: json['brand'],
      amount: (json['amount'] ?? 1.0).toDouble(),
      unit: json['unit'] ?? 'adet',
      isAvailable: json['is_available'] ?? true,
      roomId: json['room_id'],
    );
  }
}

