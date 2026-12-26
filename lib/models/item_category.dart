import '../text.dart';

/// Decides which form fields and quick actions an item gets. The names are
/// stored by the backend: keep them in sync with Category in schemas.py.
enum ItemCategory {
  food(
    'Gıda',
    '🍽️',
    counted: true,
    showsBestBefore: true,
    units: ['adet', 'paket', 'demet', 'kg', 'g', 'lt', 'ml'],
    rooms: ['mutfak', 'kiler', 'buzdolab', 'kitchen', 'pantry'],
  ),
  cleaning(
    'Temizlik ve bakım',
    '🧽',
    counted: true,
    units: ['adet', 'paket', 'lt', 'ml'],
    rooms: ['banyo', 'tuvalet', 'bath', 'toilet', 'laundry'],
  ),
  medicine(
    'İlaç',
    '💊',
    counted: true,
    showsBestBefore: true,
    units: ['kutu', 'hap', 'mg', 'ml', 'sprey', 'adet'],
  ),
  office(
    'Ofis',
    '📎',
    counted: true,
    units: ['adet', 'paket', 'kutu'],
    rooms: ['ofis', 'çalışma', 'office', 'study'],
  ),
  electronics(
    'Elektronik ve alet',
    '🔌',
    showsBrand: true,
    units: ['adet'],
    rooms: ['garaj', 'garage'],
  ),
  other('Diğer', '📦', units: ['adet', 'paket', 'kutu']);

  const ItemCategory(
    this.label,
    this.emoji, {
    this.counted = false,
    this.showsBestBefore = false,
    this.showsBrand = false,
    required this.units,
    this.rooms = const [],
  });

  final String label;
  final String emoji;

  /// Gets used up, so it has an amount and - / + buttons.
  final bool counted;
  final bool showsBestBefore;
  final bool showsBrand;

  /// Suggested units; the first one is the default.
  final List<String> units;

  /// Parts of room names that suggest this category.
  final List<String> rooms;

  static ItemCategory? fromId(String? id) => values.asNameMap()[id];

  static ItemCategory forRoom(String roomName) {
    final name = foldText(roomName);
    return values.firstWhere(
      (category) => category.rooms.any((part) => name.contains(foldText(part))),
      orElse: () => other,
    );
  }
}
