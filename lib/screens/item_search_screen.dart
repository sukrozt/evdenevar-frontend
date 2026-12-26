import 'package:flutter/material.dart';
import '../models/item.dart';
import '../models/location.dart';
import '../services/api_service.dart';
import '../text.dart';
import '../widgets/app_background.dart';
import '../widgets/item_tile.dart';
import '../widgets/message_view.dart';
import 'item_actions.dart';

enum ItemFilter {
  all('Tümü'),
  outOfStock('Evde yok'),
  expiring('Tarihi yaklaşan');

  const ItemFilter(this.label);
  final String label;
}

List<Item> filterItems(List<Item> items, String query, ItemFilter filter, DateTime now) {
  final needle = foldText(query.trim());
  final result = items.where((item) {
    final matchesFilter = switch (filter) {
      ItemFilter.all => true,
      ItemFilter.outOfStock => item.stock == 0,
      // Something that has run out can no longer expire.
      ItemFilter.expiring =>
        item.stock > 0 && (item.daysLeft(now) ?? expiringSoonDays + 1) <= expiringSoonDays,
    };
    return matchesFilter &&
        [
          item.name,
          ?item.brand,
          ?item.category?.label,
        ].any((text) => foldText(text).contains(needle));
  }).toList();
  if (filter == ItemFilter.expiring) {
    result.sort((a, b) => a.bestBefore!.compareTo(b.bestBefore!));
  }
  return result;
}

/// Searches the items of every room, or only of [roomId] when given.
class ItemSearchScreen extends StatefulWidget {
  final ApiService api;
  final List<Location> locations;
  final int? roomId;
  final ItemFilter initialFilter;

  const ItemSearchScreen({
    super.key,
    required this.api,
    required this.locations,
    this.roomId,
    this.initialFilter = ItemFilter.all,
  });

  @override
  State<ItemSearchScreen> createState() => _ItemSearchScreenState();
}

class _ItemSearchScreenState extends State<ItemSearchScreen> with ItemActions {
  String _query = '';
  late ItemFilter _filter = widget.initialFilter;

  @override
  ApiService get api => widget.api;

  @override
  List<Location> get locations => widget.locations;

  @override
  void initState() {
    super.initState();
    reloadItems();
  }

  Widget _buildResults() {
    final items = this.items;
    if (items == null) {
      return itemsFailed
          ? MessageView.retry(message: 'Eşyalar yüklenemedi.', onRetry: reloadItems)
          : const Center(child: CircularProgressIndicator());
    }
    final roomId = widget.roomId;
    final inScope = roomId == null ? items : items.where((i) => i.roomId == roomId).toList();
    final visible = filterItems(inScope, _query, _filter, DateTime.now());
    if (visible.isEmpty) {
      return const MessageView(icon: Icons.search_off, message: 'Eşleşen eşya yok.');
    }
    return ListView.builder(
      itemCount: visible.length,
      itemBuilder: (context, index) => buildItemTile(visible[index], showPlace: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          // The keyboard would only hide a list that is already filtered.
          autofocus: widget.initialFilter == ItemFilter.all,
          style: const TextStyle(color: Colors.white, fontSize: 20),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            hintText: widget.roomId == null ? 'Tüm eşyalarda ara' : 'Bu odada ara',
            hintStyle: const TextStyle(color: Colors.white70),
            border: InputBorder.none,
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
      ),
      body: AppBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final filter in ItemFilter.values)
                    ChoiceChip(
                      label: Text(filter.label),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
            ),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }
}
