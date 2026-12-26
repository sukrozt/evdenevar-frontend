import 'package:flutter/material.dart';
import '../emoji.dart';
import '../models/item.dart';
import '../models/item_category.dart';
import '../models/location.dart';
import '../models/recipe.dart';
import '../services/api_service.dart';
import '../widgets/app_background.dart';

/// Compares a recipe with what is at home and puts the rest on the shopping
/// list. Pops the number of added items.
class RecipeScreen extends StatefulWidget {
  final ApiService api;
  final List<Location> locations;

  const RecipeScreen({super.key, required this.api, required this.locations});

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final _source = TextEditingController();
  Recipe? _recipe;
  final _selected = <RecipeIngredient>{};
  String? _error;
  bool _busy = false;
  int _added = 0;
  late int? _roomId = _suggestRoom();

  /// The kitchen, if there is one.
  int? _suggestRoom() {
    final rooms = widget.locations.expand((l) => l.rooms);
    return (rooms.where((r) => ItemCategory.forRoom(r.name) == ItemCategory.food).firstOrNull ??
            rooms.firstOrNull)
        ?.id;
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _check() async {
    final source = _source.text.trim();
    if (source.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    _recipe = null;
    _selected.clear();
    await _run(() async {
      final recipe = await widget.api.checkRecipe(source);
      _recipe = recipe;
      _selected.addAll(recipe.ingredients.where((i) => i.item == null));
    });
  }

  Future<void> _addSelected() async {
    await _run(() async {
      for (final ingredient in _selected.toList()) {
        await widget.api.addItem(
          Item(
            name: ingredient.name,
            category: ItemCategory.food,
            amount: 1,
            unit: ItemCategory.food.units.first,
            isAvailable: false,
            roomId: _roomId,
          ),
        );
        // So that trying again after an error adds nothing twice.
        _selected.remove(ingredient);
        _added++;
      }
    });
    if (mounted && _error == null) Navigator.pop(context, _added);
  }

  Widget _buildIngredient(RecipeIngredient ingredient) {
    final item = ingredient.item;
    final status = ingredient.isAtHome
        ? 'Evde var: ${item!.name}, ${item.amountText} ${item.unit}'
        : ingredient.isOnList
        ? 'Zaten listede: ${item!.name}'
        : 'Evde yok';
    return CheckboxListTile(
      secondary: Text(
        emojiForItemName(ingredient.name, ItemCategory.food),
        style: const TextStyle(fontSize: 30),
      ),
      title: Text(ingredient.line),
      subtitle: Text(
        status,
        style: TextStyle(
          color: item == null
              ? Theme.of(context).colorScheme.error
              : Theme.of(context).colorScheme.primary,
        ),
      ),
      value: ingredient.isOnList || _selected.contains(ingredient),
      onChanged: ingredient.isOnList || _busy
          ? null
          : (checked) =>
                setState(() => checked! ? _selected.add(ingredient) : _selected.remove(ingredient)),
    );
  }

  List<Widget> _buildResult(Recipe recipe) {
    return [
      const SizedBox(height: 24),
      Text(recipe.title ?? 'Malzemeler', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 4),
      const Text('İşaretli olanlar alışveriş listesine eklenir. Miktarları kontrol etmeyi unutma.'),
      const SizedBox(height: 12),
      Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(children: [for (final i in recipe.ingredients) _buildIngredient(i)]),
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<int>(
        initialValue: _roomId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Alınca konacağı oda'),
        items: [
          for (final location in widget.locations)
            for (final room in location.rooms)
              DropdownMenuItem(value: room.id, child: Text('${location.name} / ${room.name}')),
        ],
        onChanged: (value) => _roomId = value,
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _selected.isEmpty || _busy ? null : _addSelected,
        icon: const Icon(Icons.add_shopping_cart),
        label: Text(
          _selected.isEmpty ? 'Eklenecek ürün yok' : '${_selected.length} ürünü listeye ekle',
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    return PopScope(
      canPop: _added == 0,
      onPopInvokedWithResult: (didPop, _) {
        // Report items added before an error, too.
        if (!didPop) Navigator.pop(context, _added);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Tariften ekle')),
        body: AppBackground(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _source,
                minLines: 1,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Tarif linki veya malzemeler',
                  hintText: 'https://…',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _check,
                child: const Text('Evde ne eksik, bak'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (_busy && recipe == null)
                const Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (recipe != null) ..._buildResult(recipe),
            ],
          ),
        ),
      ),
    );
  }
}
