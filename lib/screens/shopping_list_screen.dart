import 'package:flutter/material.dart';
import '../emoji.dart';
import '../models/item.dart';
import '../models/item_category.dart';
import '../models/location.dart';
import '../services/api_service.dart';
import '../services/share_service.dart';
import '../text.dart';
import '../widgets/app_background.dart';
import '../widgets/message_view.dart';
import 'item_actions.dart';

/// Everything that has run out, by category and then by name.
List<Item> shoppingList(List<Item> items) {
  int order(Item item) => (item.category ?? ItemCategory.other).index;
  return items.where((item) => item.stock == 0).toList()..sort((a, b) {
    final byCategory = order(a).compareTo(order(b));
    return byCategory != 0 ? byCategory : foldText(a.name).compareTo(foldText(b.name));
  });
}

String shoppingListText(List<Item> list) => [
  '🛒 Alışveriş listesi',
  for (final item in list)
    '${itemEmoji(item)} ${item.name}${item.brand == null ? '' : ' (${item.brand})'}',
].join('\n');

class ShoppingListScreen extends StatefulWidget {
  final ApiService api;
  final List<Location> locations;

  const ShoppingListScreen({super.key, required this.api, required this.locations});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> with ItemActions {
  @override
  ApiService get api => widget.api;

  @override
  List<Location> get locations => widget.locations;

  @override
  void initState() {
    super.initState();
    reloadItems();
  }

  Widget _buildRecipeCard() => Card(
    clipBehavior: Clip.antiAlias,
    margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: const ExcludeSemantics(child: Text('🍲', style: TextStyle(fontSize: 34))),
      title: const Text('Tariften ekle'),
      subtitle: const Text('Linki yapıştır, eksikleri listeye ekleyelim'),
      trailing: const Icon(Icons.chevron_right),
      onTap: openRecipe,
    ),
  );

  Widget _buildBody(List<Item> list) {
    if (items == null) {
      return itemsFailed
          ? MessageView.retry(message: 'Eşyalar yüklenemedi.', onRetry: reloadItems)
          : const Center(child: CircularProgressIndicator());
    }
    // New items need a room to go to.
    final hasRooms = locations.any((l) => l.rooms.isNotEmpty);
    if (list.isEmpty) {
      return Column(
        children: [
          if (hasRooms) _buildRecipeCard(),
          const Expanded(
            child: MessageView(
              icon: Icons.shopping_cart_outlined,
              message: 'Alınacak bir şey yok.\nBiten eşyalar burada görünür.',
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        if (hasRooms) _buildRecipeCard(),
        for (final item in list) buildItemTile(item, showPlace: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = shoppingList(items ?? []);
    return Scaffold(
      appBar: AppBar(title: const Text('Alışveriş listesi')),
      body: AppBackground(child: _buildBody(list)),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: list.isEmpty
          ? null
          : Builder(
              builder: (context) => FloatingActionButton.extended(
                onPressed: () =>
                    shareText(context, subject: 'Alışveriş listesi', text: shoppingListText(list)),
                icon: const Icon(Icons.share),
                label: const Text('Listeyi paylaş'),
              ),
            ),
    );
  }
}
