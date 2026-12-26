import 'package:flutter_application_1/emoji.dart';
import 'package:flutter_application_1/models/item.dart';
import 'package:flutter_application_1/models/item_category.dart';
import 'package:flutter_application_1/screens/item_search_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 26, 22);

  Item item(String name, {String? bestBefore, bool available = true}) => Item.fromJson({
    'id': 1, 'name': name, 'amount': 2.0, 'unit': 'adet',
    'is_available': available, 'best_before': bestBefore, 'room_id': 3,
  });

  test('survives a JSON round trip', () {
    final json = item('Süt', bestBefore: '2027-01-05').toJson();
    expect(json['best_before'], '2027-01-05');
    expect(json['room_id'], 3);
    expect(item('Süt').toJson()['best_before'], isNull);
  });

  test('old English units and decimals are shown in Turkish', () {
    final old = Item.fromJson({'name': 'Kalem', 'unit': 'pcs', 'amount': 1.5});
    expect('${old.amountText} ${old.unit}', '1,5 adet');
    expect(parseAmount(old.amountText), 1.5);
    expect(displayDate(DateTime(2027, 1, 5)), '05.01.2027');
  });

  test('counts whole days left', () {
    expect(item('a', bestBefore: '2026-12-26').daysLeft(now), 0);
    expect(item('a', bestBefore: '2026-12-25').daysLeft(now), -1);
    expect(item('a').daysLeft(now), isNull);
  });

  test('expiring filter covers a week and sorts by date', () {
    final items = [
      item('week', bestBefore: '2027-01-02'),
      item('later', bestBefore: '2027-01-03'),
      item('expired', bestBefore: '2026-12-01'),
      item('gone', bestBefore: '2026-12-27', available: false),
      item('undated'),
    ];
    final result = filterItems(items, '', ItemFilter.expiring, now);
    expect(result.map((i) => i.name), ['expired', 'week']);
  });

  test('emoji comes from the name, then from the category', () {
    String emoji(String name) => emojiForItemName(name, ItemCategory.office);
    const expected = {
      'SÜT': '🥛', 'sut': '🥛', 'Yumurtalar': '🥚', 'Zeytinyağı': '🫒', 'Çay bardağı': '🥛',
      'Çay': '🍵', 'Bulaşık deterjanı': '🧴', 'Tuvalet kağıdı': '🧻', 'Ton balığı': '🐟',
      'Et': '🥩', 'Etiket': '📄', 'Su': '💧', 'Sucuk': '🥓', 'Bal': '🍯', 'Pil': '🔋',
      'Maden suyu': '💧', 'Yıldız': '📎', '': '📎',
    };
    expect({for (final name in expected.keys) name: emoji(name)}, expected);
    expect([roomEmoji('MUTFAK'), roomEmoji('10B')], ['🍳', '🚪']);
    expect([locationEmoji('Ev'), locationEmoji('Okul'), locationEmoji('X')], ['🏠', '🏫', '📍']);
  });

  test('search handles Turkish letters', () {
    expect(filterItems([item('Süt')], 'sut', ItemFilter.all, now), hasLength(1));
    expect(filterItems([item('İNCİR')], 'incir', ItemFilter.all, now), hasLength(1));
    expect(filterItems([item('Isırgan')], 'ISIRGAN', ItemFilter.all, now), hasLength(1));
  });
}
