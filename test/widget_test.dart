import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/item.dart';
import 'package:flutter_application_1/widgets/expiry_banner.dart';

import 'fake_backend.dart';

void main() {
  late FakeBackend backend;

  setUp(() => backend = FakeBackend());

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(EvdeNeVarApp(api: backend.api));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // Forms scroll, so the target may be out of view.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('creates a default location and room on first start', (tester) async {
    await start(tester);
    expect(find.text('Evde Ne Var'), findsOneWidget);
    expect(find.text('Ev'), findsOneWidget);
    expect(find.text('Genel'), findsOneWidget);
    expect(find.text('Bu odada eşya yok.'), findsOneWidget);
  });

  testWidgets('adds, edits, toggles and deletes an item', (tester) async {
    await start(tester);

    await tap(tester, find.text('Eşya ekle'));
    await tap(tester, find.text('Kaydet'));
    expect(find.text('Bir ad yaz'), findsOneWidget);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Gıda'));
    await tester.enterText(field('Eşyanın adı'), 'Süt');
    await tester.enterText(field('Miktar'), '1,5');
    await tap(tester, find.text('Kaydet'));
    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('1,5 adet'), findsOneWidget);

    await tap(tester, find.text('Süt'));
    await tester.enterText(field('Eşyanın adı'), 'Ayran');
    await tap(tester, find.text('Kaydet'));
    expect(find.text('Ayran'), findsOneWidget);
    expect(find.text('Süt'), findsNothing);

    await tap(tester, find.byTooltip('Diğer işlemler'));
    await tap(tester, find.text('Bitti olarak işaretle'));
    expect(backend.items.single['is_available'], false);
    await tap(tester, find.text('Geri al'));
    expect(backend.items.single['is_available'], true);

    await tap(tester, find.byTooltip('Diğer işlemler'));
    await tap(tester, find.text('Sil'));
    await tap(tester, find.text('Vazgeç'));
    expect(backend.items, hasLength(1));
    await tap(tester, find.text('Ayran'));
    await tap(tester, find.byTooltip('Sil'));
    await tap(tester, find.widgetWithText(FilledButton, 'Sil'));
    expect(backend.items, isEmpty);
    expect(find.text('Bu odada eşya yok.'), findsOneWidget);
  });

  testWidgets('counts food down to out of stock and back', (tester) async {
    final kitchen = backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    backend.addItem(kitchen['id'], 'Yumurta', {'category': 'food', 'amount': 2.0});
    await start(tester);

    // Two taps before the list has reloaded must both count.
    await tester.tap(find.byTooltip('1 adet azalt'));
    await tester.tap(find.byTooltip('1 adet azalt'));
    await tester.pumpAndSettle();
    expect(find.text('Evde yok'), findsOneWidget);

    await tap(tester, find.text('Aldım'));
    await tap(tester, find.text('Kaydet'));
    expect(find.text('1 adet'), findsOneWidget);
    expect(backend.items.single['is_available'], true);
  });

  testWidgets('buying from the shopping list asks for a new date', (tester) async {
    final kitchen = backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    final today = DateTime.now();
    backend.addItem(kitchen['id'], 'Süt', {
      'category': 'food',
      'best_before': formatDate(today),
    });
    backend.addItem(kitchen['id'], 'Matkap', {'category': 'electronics', 'is_available': false});
    await start(tester);
    expect(find.text('1 ürünün tarihi yaklaşıyor'), findsOneWidget);
    expect(find.text('Süt: son gün bugün'), findsOneWidget);
    expect(find.text('Son gün bugün'), findsOneWidget);

    await tap(tester, find.byTooltip('1 adet azalt'));
    expect(backend.items.first['best_before'], isNull);
    expect(find.textContaining('tarihi yaklaşıyor'), findsNothing);
    expect(find.widgetWithText(Badge, '2'), findsOneWidget);

    await tap(tester, find.text('Alışveriş listesi'));
    await tap(tester, find.text('Aldım').first);
    expect(find.text('🥛 Süt alındı'), findsOneWidget);
    expect(find.text('Seçilmedi'), findsOneWidget);
    await tester.enterText(field('Miktar'), '0');
    await tap(tester, find.text('Kaydet'));
    expect(find.text('Geçerli bir miktar yaz'), findsOneWidget);
    await tester.enterText(field('Miktar'), '2');
    await tap(tester, find.text('Son kullanma tarihi'));
    expect(find.text('Tarih seçin'), findsOneWidget);
    await tap(tester, find.text('İptal'));
    await tap(tester, find.text('1 hafta'));
    await tap(tester, find.text('Kaydet'));
    expect(backend.items.first['amount'], 2);
    expect(
      backend.items.first['best_before'],
      formatDate(DateTime(today.year, today.month, today.day + 7)),
    );

    // A drill has no date to ask for.
    await tap(tester, find.text('Aldım'));
    expect(backend.items.last['is_available'], true);
    expect(find.textContaining('Alınacak bir şey yok'), findsOneWidget);
  });

  group('sharing the shopping list', () {
    const expected = '🛒 Alışveriş listesi\n🥛 Süt (Sütaş)\n☕ Kupa';

    Future<void> openList(WidgetTester tester) async {
      final kitchen = backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
      backend.addItem(kitchen['id'], 'Kupa', {'is_available': false});
      backend.addItem(kitchen['id'], 'Süt', {
        'category': 'food',
        'brand': 'Sütaş',
        'is_available': false,
      });
      backend.addItem(kitchen['id'], 'Ekmek');
      await start(tester);
      await tap(tester, find.text('Alışveriş listesi'));
    }

    testWidgets('opens the system menu on a phone', (tester) async {
      MethodCall? call;
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (c) async {
        call = c;
        return 'ok';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await openList(tester);
      await tap(tester, find.text('Listeyi paylaş'));
      expect(call?.arguments['text'], expected);
    });

    testWidgets('offers its own menu on Linux', (tester) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copied = c.arguments['text'];
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

      await openList(tester);
      await tap(tester, find.text('Listeyi paylaş'));
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Telegram'), findsOneWidget);
      expect(find.text('SMS'), findsNothing);
      await tap(tester, find.text('Kopyala'));
      expect(copied, expected);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });

  testWidgets('form follows the room and the chosen category', (tester) async {
    backend.addRoom(backend.addLocation('Ev'), 'MUTFAK');
    await start(tester);
    await tap(tester, find.text('Eşya ekle'));
    // Food is suggested because of the room.
    expect(field('Miktar'), findsOneWidget);
    expect(find.text('Son kullanma tarihi'), findsOneWidget);

    await tap(tester, find.widgetWithText(ChoiceChip, 'İlaç'));
    expect(find.text('kutu'), findsOneWidget);
    await tap(tester, find.byTooltip('Birim seç'));
    for (final unit in ['hap', 'mg', 'sprey']) {
      expect(find.text(unit), findsOneWidget);
    }
    await tap(tester, find.text('kutu').last);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Elektronik ve alet'));
    expect(field('Miktar'), findsNothing);
    expect(find.text('Son kullanma tarihi'), findsNothing);
    expect(field('Marka (isteğe bağlı)'), findsOneWidget);

    await tester.enterText(field('Eşyanın adı'), 'Matkap');
    await tester.pump();
    expect(find.text('🛠️'), findsOneWidget);
    await tester.enterText(field('Marka (isteğe bağlı)'), 'Bosch');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Diğer'));
    // Never hide something the user typed.
    expect(field('Marka (isteğe bağlı)'), findsOneWidget);
    await tap(tester, find.text('Diğer ayrıntılar'));
    expect(field('Miktar'), findsOneWidget);

    await tap(tester, find.text('Kaydet'));
    expect(backend.items.single['category'], 'other');
    expect(backend.items.single['brand'], 'Bosch');
    expect(find.byTooltip('1 adet azalt'), findsNothing);
  });

  testWidgets('gives an old item a category without losing its state', (tester) async {
    final kitchen = backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    backend.addItem(kitchen['id'], 'Kahve', {'is_available': false});
    await start(tester);

    await tap(tester, find.text('Kahve'));
    await tap(tester, find.text('Kaydet'));
    expect(backend.items.single['category'], isNull);
    expect(backend.items.single['is_available'], false);

    await tap(tester, find.text('Kahve'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Gıda'));
    await tap(tester, find.text('Kaydet'));
    expect(backend.items.single['category'], 'food');
    expect(backend.items.single['is_available'], false);
    expect(find.text('Evde yok'), findsOneWidget);
  });

  testWidgets('adds a room to a location that has none, then switches rooms', (tester) async {
    final location = backend.addLocation('Ev');
    await start(tester);
    expect(find.text('Bu mekanda henüz oda yok.'), findsOneWidget);
    expect(find.text('Eşya ekle'), findsNothing);

    await tap(tester, find.text('Oda ekle'));
    await tester.enterText(find.byType(TextField), 'Mutfak');
    await tap(tester, find.text('Kaydet'));
    expect(find.text('Mutfak'), findsOneWidget);

    final pantry = backend.addRoom(location, 'Kiler');
    backend.addItem(pantry['id'], 'Pirinç');
    await tap(tester, find.byType(PopupMenuButton<VoidCallback>).first);
    await tap(tester, find.text('🔄 Yenile'));
    expect(find.text('Pirinç'), findsNothing);
    await tap(tester, find.text('Kiler'));
    expect(find.text('Pirinç'), findsOneWidget);
  });

  testWidgets('deletes a location only after confirmation', (tester) async {
    backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    backend.addRoom(backend.addLocation('Yazlık'), 'Salon');
    await start(tester);

    await tap(tester, find.byType(PopupMenuButton<VoidCallback>).first);
    await tap(tester, find.text('🗑️ Bu mekanı sil'));
    expect(backend.locations, hasLength(2));
    await tap(tester, find.widgetWithText(FilledButton, 'Sil'));
    expect(backend.locations.single['name'], 'Yazlık');
    expect(find.text('Salon'), findsOneWidget);
  });

  testWidgets('the warning names what has expired and opens the list', (tester) async {
    final kitchen = backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    final today = DateTime.now();
    for (final (name, days) in [('Süt', 3), ('Peynir', -2), ('Yumurta', 1), ('Bal', 90)]) {
      backend.addItem(kitchen['id'], name, {
        'best_before': formatDate(DateTime(today.year, today.month, today.day + days)),
      });
    }
    await start(tester);
    expect(find.text('Peynir: 2 gün geçti'), findsOneWidget);
    expect(find.text('Yumurta: son gün yarın'), findsOneWidget);
    expect(find.text('ve 1 ürün daha'), findsOneWidget);

    await tap(tester, find.text('1 ürünün tarihi geçti'));
    expect(find.text('Peynir'), findsOneWidget);
    expect(find.text('Bal'), findsNothing);
  });

  testWidgets('the warning is only about the room that is open', (tester) async {
    final home = backend.addLocation('Ev');
    final kitchen = backend.addRoom(home, 'Mutfak');
    final bathroom = backend.addRoom(home, 'Banyo');
    backend.addRoom(home, 'Salon');
    final office = backend.addRoom(backend.addLocation('Ofis'), 'Dolap');
    final today = DateTime.now();
    for (final (room, name, days) in [
      (kitchen, 'Süt', 2),
      (bathroom, 'Krem', -1),
      (office, 'Çay', 0),
    ]) {
      backend.addItem(room['id'], name, {
        'best_before': formatDate(DateTime(today.year, today.month, today.day + days)),
      });
    }
    await start(tester);
    expect(find.text('1 ürünün tarihi yaklaşıyor'), findsOneWidget);
    expect(find.text('Süt: 2 gün kaldı'), findsOneWidget);

    await tap(tester, find.text('Banyo'));
    expect(find.text('Krem: dün geçti'), findsOneWidget);
    expect(find.textContaining('Süt'), findsNothing);
    // The list it opens is about this room too.
    await tap(tester, find.text('1 ürünün tarihi geçti'));
    expect(find.text('Krem'), findsOneWidget);
    expect(find.text('Süt'), findsNothing);
    await tap(tester, find.byType(BackButton));

    await tap(tester, find.text('Salon'));
    expect(find.byType(ExpiryBanner), findsNothing);
    await tap(tester, find.text('Ofis'));
    expect(find.text('Çay: son gün bugün'), findsOneWidget);
  });

  testWidgets('adds what a recipe needs and home lacks to the list', (tester) async {
    final home = backend.addLocation('Ev');
    backend.addRoom(home, 'Salon');
    final kitchen = backend.addRoom(home, 'Mutfak');
    final milk = backend.addItem(kitchen['id'], 'Süt', {'category': 'food', 'amount': 2.0});
    final eggs = backend.addItem(kitchen['id'], 'Yumurta', {'is_available': false});
    await start(tester);
    // Also reachable from the shopping list.
    await tap(tester, find.text('Alışveriş listesi'));
    expect(find.text('Tariften ekle'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Tariften ekle'));

    backend.recipe = 'Sayfa açılamadı. Linki kontrol et';
    await tester.enterText(find.byType(TextField), ' https://example.com/kek ');
    await tap(tester, find.text('Evde ne eksik, bak'));
    expect(find.text('Sayfa açılamadı. Linki kontrol et'), findsOneWidget);

    Map<String, dynamic> ingredient(String line, String name, [Object? item]) => {
      'line': line, 'name': name, 'item': item, //
    };
    backend.recipe = {
      'title': 'Kek',
      'ingredients': [
        ingredient('1 su bardağı süt', 'süt', milk),
        ingredient('3 yumurta', 'yumurta', eggs),
        ingredient('2 su bardağı un', 'un'),
        ingredient('1 tutam tuz', 'tuz'),
      ],
    };
    await tap(tester, find.text('Evde ne eksik, bak'));
    expect(backend.recipeSources.last, 'https://example.com/kek');
    expect(find.text('Evde var: Süt, 2 adet'), findsOneWidget);
    expect(find.text('Zaten listede: Yumurta'), findsOneWidget);
    expect(find.text('Evde yok'), findsNWidgets(2));

    await tap(tester, find.text('1 tutam tuz'));
    await tap(tester, find.text('1 ürünü listeye ekle'));
    expect(find.text('1 ürün listeye eklendi'), findsOneWidget);
    expect(find.widgetWithText(Badge, '2'), findsOneWidget);
    expect(backend.items, hasLength(3));
    expect(backend.items.last['is_available'], false);
    expect(backend.items.last['room_id'], kitchen['id']);
  });

  testWidgets('shows the reason when the server refuses', (tester) async {
    backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    await start(tester);
    await tap(tester, find.text('Mekan ekle'));
    await tester.enterText(find.byType(TextField), 'Ev');
    await tap(tester, find.text('Kaydet'));
    expect(find.text('Mekan eklenemedi: Name is taken'), findsOneWidget);
  });

  testWidgets('offers a retry when the server is unreachable', (tester) async {
    backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    backend.offline = true;
    await start(tester);
    expect(find.text('Mekanlar yüklenemedi.'), findsOneWidget);

    backend.offline = false;
    await tap(tester, find.text('Tekrar dene'));
    expect(find.text('Mutfak'), findsOneWidget);
  });

  testWidgets('searches every room, and can place an item without a room', (tester) async {
    final kitchen = backend.addRoom(backend.addLocation('Ev'), 'Mutfak');
    backend.addItem(kitchen['id'], 'Süt');
    backend.addItem(999, 'IHLAMUR', {'is_available': false});
    await start(tester);

    await tap(tester, find.byTooltip('Ara'));
    expect(find.text('Ev / Mutfak'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ıhlamur');
    await tester.pumpAndSettle();
    expect(find.text('Süt'), findsNothing);
    expect(find.text('Odası yok'), findsOneWidget);

    await tap(tester, find.text('IHLAMUR'));
    await tap(tester, find.byType(DropdownButtonFormField<int>));
    await tap(tester, find.text('Ev / Mutfak').last);
    await tap(tester, find.text('Kaydet'));
    expect(backend.items.last['room_id'], kitchen['id']);

    await tap(tester, find.byType(BackButton));
    expect(find.text('IHLAMUR'), findsOneWidget);
  });
}
