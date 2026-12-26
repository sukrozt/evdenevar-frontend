import 'package:flutter/material.dart';
import '../models/item.dart';
import '../models/location.dart';
import '../services/api_service.dart';
import '../widgets/item_dialog.dart';
import '../widgets/item_tile.dart';
import '../widgets/purchase_dialog.dart';
import 'recipe_screen.dart';

/// Loading and changing items, shared by the screens that list them.
mixin ItemActions<T extends StatefulWidget> on State<T> {
  ApiService get api;
  List<Location> get locations;

  /// Items of every room; null until they have been loaded.
  List<Item>? items;
  bool itemsFailed = false;
  int _lastRequest = 0;

  Future<void> reloadItems() async {
    final request = ++_lastRequest;
    List<Item>? fetched;
    await attempt('Eşyalar yüklenemedi', () async => fetched = await api.fetchItems());
    // A slower, older answer must not replace a newer one.
    if (!mounted || request != _lastRequest) return;
    setState(() {
      itemsFailed = fetched == null;
      items = fetched ?? items;
    });
  }

  String placeOf(Item item) {
    for (final location in locations) {
      for (final room in location.rooms) {
        if (room.id == item.roomId) return '${location.name} / ${room.name}';
      }
    }
    return 'Odası yok';
  }

  void showMessage(String message, {VoidCallback? onUndo}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          persist: false,
          action: onUndo == null ? null : SnackBarAction(label: 'Geri al', onPressed: onUndo),
        ),
      );
  }

  /// Runs [action]; if it fails, shows [failure] with the reason and returns false.
  Future<bool> attempt(String failure, Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      if (mounted) showMessage('$failure: $e');
      return false;
    }
  }

  Future<bool> confirmDelete(String name, {String? warning}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('"$name" silinsin mi?'),
        content: warning == null ? null : Text(warning),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<bool> _changeItem(String failure, Future<void> Function() action) async {
    if (!await attempt(failure, action) || !mounted) return false;
    await reloadItems();
    return mounted;
  }

  /// Puts [item] back exactly as it was.
  void _restore(Item item) {
    if (mounted) _changeItem('Geri alınamadı', () => api.updateItem(item));
  }

  void _tellFinished(Item before) =>
      showMessage('${before.name} alışveriş listesine eklendi', onUndo: () => _restore(before));

  Future<void> addItem(int roomId) async {
    final item = await showDialog<Item>(
      context: context,
      builder: (context) => ItemDialog(locations: locations, initialRoomId: roomId),
    );
    if (item != null && mounted) await _changeItem('Eşya eklenemedi', () => api.addItem(item));
  }

  Future<void> editItem(Item item) async {
    final edited = await showDialog<Item>(
      context: context,
      builder: (context) =>
          ItemDialog(locations: locations, item: item, onDelete: () => deleteItem(item)),
    );
    if (edited != null && mounted) {
      await _changeItem('Eşya güncellenemedi', () => api.updateItem(edited));
    }
  }

  Future<void> adjustItem(Item item, double delta) async {
    Item? changed;
    final done = await _changeItem('Eşya güncellenemedi', () async {
      changed = await api.adjustItem(item.id!, delta);
    });
    if (done && changed!.stock == 0) _tellFinished(item);
  }

  Future<void> finishItem(Item item) async {
    if (await _changeItem('Eşya güncellenemedi', () => api.updateItem(item.asFinished()))) {
      _tellFinished(item);
    }
  }

  Future<void> buyItem(Item item) async {
    final bought = PurchaseDialog.isNeededFor(item)
        ? await showDialog<Item>(
            context: context,
            builder: (context) => PurchaseDialog(item: item),
          )
        : item.asBought(amount: item.amount > 0 ? item.amount : 1);
    if (bought == null || !mounted) return;
    if (await _changeItem('Eşya güncellenemedi', () => api.updateItem(bought))) {
      showMessage('${item.name} alındı', onUndo: () => _restore(item));
    }
  }

  Future<void> deleteItem(Item item) async {
    if (mounted && await confirmDelete(item.name)) {
      await _changeItem('Eşya silinemedi', () => api.deleteItem(item.id!));
    }
  }

  Future<void> openRecipe() async {
    final added = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (context) => RecipeScreen(api: api, locations: locations),
      ),
    );
    if (added == null || added == 0 || !mounted) return;
    await reloadItems();
    if (mounted) showMessage('$added ürün listeye eklendi');
  }

  Widget buildItemTile(Item item, {bool showPlace = false}) => ItemTile(
    item: item,
    place: showPlace ? placeOf(item) : null,
    onEdit: () => editItem(item),
    onAdjust: (delta) => adjustItem(item, delta),
    onFinished: () => finishItem(item),
    onBought: () => buyItem(item),
    onDelete: () => deleteItem(item),
  );
}
