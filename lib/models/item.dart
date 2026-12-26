import 'item_category.dart';

class Item {
  /// Null until the item has been saved by the backend.
  final int? id;
  final String name;

  /// Null for items saved before categories existed.
  final ItemCategory? category;
  final String? brand;
  final double amount;
  final String unit;
  final bool isAvailable;
  final DateTime? bestBefore;
  final int? roomId;

  Item({
    this.id,
    required this.name,
    this.category,
    this.brand,
    required this.amount,
    required this.unit,
    required this.isAvailable,
    this.bestBefore,
    this.roomId,
  });

  /// Units that were saved while the app was in English.
  static const _oldUnits = {'pcs': 'adet', 'pack': 'paket', 'box': 'kutu'};

  factory Item.fromJson(Map<String, dynamic> json) {
    final bestBefore = json['best_before'] as String?;
    return Item(
      id: json['id'],
      name: json['name'] ?? 'Unknown Item',
      category: ItemCategory.fromId(json['category']),
      brand: json['brand'],
      amount: (json['amount'] ?? 1.0).toDouble(),
      unit: _oldUnits[json['unit']] ?? json['unit'] ?? 'adet',
      isAvailable: json['is_available'] ?? true,
      bestBefore: bestBefore == null ? null : DateTime.parse(bestBefore),
      roomId: json['room_id'],
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'category': category?.name,
    'brand': brand,
    'amount': amount,
    'unit': unit,
    'is_available': isAvailable,
    'best_before': bestBefore == null ? null : formatDate(bestBefore!),
    'room_id': roomId,
  };

  /// Keeps the amount, as a suggestion for the next purchase.
  Item asFinished() => _copy(isAvailable: false, amount: amount);

  Item asBought({required double amount, DateTime? bestBefore}) =>
      _copy(isAvailable: true, amount: amount, bestBefore: bestBefore);

  Item _copy({required bool isAvailable, required double amount, DateTime? bestBefore}) => Item(
    id: id,
    name: name,
    category: category,
    brand: brand,
    amount: amount,
    unit: unit,
    isAvailable: isAvailable,
    bestBefore: bestBefore,
    roomId: roomId,
  );

  /// "2" rather than "2,0", but "1,5" stays "1,5".
  String get amountText => formatAmount(amount);

  /// What is actually at home; [amount] may be kept for an item that ran out.
  double get stock => isAvailable ? amount : 0;

  /// How much one tap on - or + changes the amount.
  double get step => switch (unit.trim().toLowerCase()) {
    'mg' || 'g' || 'gr' || 'ml' => 100,
    'kg' || 'l' || 'lt' => 0.5,
    _ => 1,
  };

  /// Whole days until the best-before date; negative once it has passed.
  int? daysLeft(DateTime now) {
    final date = bestBefore;
    if (date == null) return null;
    // UTC keeps daylight saving changes from shortening a day.
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }
}

/// Accepts "1,5" as well as "1.5"; null when it is not a valid amount.
double? parseAmount(String? text) {
  final value = double.tryParse((text ?? '').trim().replaceAll(',', '.'));
  return value != null && value.isFinite && value >= 0 ? value : null;
}

String describeDaysLeft(int days) => switch (days) {
  < -1 => 'Tarihi ${-days} gün önce geçti',
  -1 => 'Tarihi dün geçti',
  0 => 'Son gün bugün',
  1 => 'Son gün yarın',
  _ => '$days gün kaldı',
};

/// For lists where the context already says that it is about dates.
String shortDaysLeft(int days) => switch (days) {
  < -1 => '${-days} gün geçti',
  -1 => 'dün geçti',
  0 => 'son gün bugün',
  1 => 'son gün yarın',
  _ => '$days gün kaldı',
};

String formatAmount(double amount) => amount == amount.truncateToDouble()
    ? amount.toStringAsFixed(0)
    : '$amount'.replaceAll('.', ',');

/// 29.12.2026, for people.
String displayDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

/// yyyy-MM-dd, the format the backend uses.
String formatDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
