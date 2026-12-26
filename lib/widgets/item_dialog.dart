import 'package:flutter/material.dart';
import '../emoji.dart';
import '../models/item.dart';
import '../models/item_category.dart';
import '../models/location.dart';
import 'best_before_field.dart';

/// Fields that are only shown when they suit the category.
enum _Field { amount, brand, bestBefore, inStock }

/// Creates an item, or edits [item] when given. Pops the resulting [Item], or
/// null on cancel.
class ItemDialog extends StatefulWidget {
  final List<Location> locations;
  final Item? item;
  final int? initialRoomId;

  /// Offers a delete button that closes the dialog and calls this.
  final VoidCallback? onDelete;

  const ItemDialog({
    super.key,
    required this.locations,
    this.item,
    this.initialRoomId,
    this.onDelete,
  });

  @override
  State<ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<ItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name);
  late final _amount = TextEditingController(text: widget.item?.amountText ?? '1');
  late final _unit = TextEditingController(text: widget.item?.unit);
  late final _brand = TextEditingController(text: widget.item?.brand);
  late DateTime? _bestBefore = widget.item?.bestBefore;
  late bool _isAvailable = widget.item?.isAvailable ?? true;
  int? _roomId;
  ItemCategory? _category;
  bool _categoryPicked = false;
  bool _showAll = false;

  /// Fields holding a value stay visible even if the category would hide them.
  final _filled = <_Field>{};

  bool get _counted => _category?.counted ?? false;

  @override
  void initState() {
    super.initState();
    final wanted = widget.item?.roomId ?? widget.initialRoomId;
    // The dropdown requires its value to be one of the options.
    final exists = widget.locations.any((l) => l.rooms.any((r) => r.id == wanted));
    _roomId = exists ? wanted : null;

    final item = widget.item;
    if (item == null) {
      _suggestCategory();
    } else {
      _category = item.category;
      if (item.amount != 1) _filled.add(_Field.amount);
      _filled.add(_Field.inStock);
      if (_counted) _amount.text = formatAmount(item.stock);
    }
    _rememberFilled();
  }

  void _rememberFilled() {
    if (_brand.text.trim().isNotEmpty) _filled.add(_Field.brand);
    if (_bestBefore != null) _filled.add(_Field.bestBefore);
  }

  /// Guesses the category of a new item from its room, until one is picked.
  void _suggestCategory() {
    if (widget.item != null || _categoryPicked) return;
    final room = widget.locations.expand((l) => l.rooms).where((r) => r.id == _roomId).firstOrNull;
    _applyCategory(ItemCategory.forRoom(room?.name ?? ''));
  }

  void _applyCategory(ItemCategory category) {
    // Replace the unit only while it is still the suggested one.
    if (_unit.text.isEmpty || (widget.item == null && _unit.text == _category?.units.first)) {
      _unit.text = category.units.first;
    }
    // Counted items have no switch: an amount of 0 means out of stock.
    if (category.counted && !_counted && !_isAvailable) _amount.text = '0';
    if (!category.counted && _counted) {
      _isAvailable = parseAmount(_amount.text) != 0;
      if (!_isAvailable) _amount.text = '1';
      if (parseAmount(_amount.text) != 1) _filled.add(_Field.amount);
    }
    _category = category;
    _rememberFilled();
  }

  bool _shows(_Field field) {
    if (field == _Field.inStock && _counted) return false;
    if (_showAll || _filled.contains(field)) return true;
    return switch (field) {
      _Field.amount => _counted,
      _Field.brand => _category?.showsBrand ?? false,
      _Field.bestBefore => _category?.showsBestBefore ?? false,
      _Field.inStock => false,
    };
  }

  @override
  void dispose() {
    for (final controller in [_name, _amount, _unit, _brand]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseAmount(_amount.text)!;
    Navigator.pop(
      context,
      Item(
        id: widget.item?.id,
        name: _name.text.trim(),
        category: _category,
        brand: _optional(_brand),
        amount: amount,
        unit: _optional(_unit) ?? 'adet',
        isAvailable: _counted ? amount > 0 : _isAvailable,
        bestBefore: _bestBefore,
        roomId: _roomId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Row(
        children: [
          Expanded(child: Text(widget.item == null ? 'Yeni eşya ekle' : 'Eşyayı düzenle')),
          if (widget.onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: Theme.of(context).colorScheme.error,
              tooltip: 'Sil',
              onPressed: () {
                Navigator.pop(context);
                widget.onDelete!();
              },
            ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            // Room for the outlined label of the first field.
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  autofocus: widget.item == null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Eşyanın adı',
                    // Follows the name while it is being typed.
                    prefixIcon: ValueListenableBuilder(
                      valueListenable: _name,
                      builder: (context, name, _) => Center(
                        widthFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            emojiForItemName(name.text, _category),
                            style: const TextStyle(fontSize: 28),
                          ),
                        ),
                      ),
                    ),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Bir ad yaz' : null,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final category in ItemCategory.values)
                      ChoiceChip(
                        avatar: Text(category.emoji),
                        showCheckmark: false,
                        label: Text(category.label),
                        selected: _category == category,
                        onSelected: (_) => setState(() {
                          _categoryPicked = true;
                          _applyCategory(category);
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_shows(_Field.amount))
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _amount,
                          decoration: const InputDecoration(labelText: 'Miktar'),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) =>
                              parseAmount(v) == null ? 'Geçerli bir miktar yaz' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _unit,
                          decoration: InputDecoration(
                            labelText: 'Birim',
                            suffixIcon: PopupMenuButton<String>(
                              icon: const Icon(Icons.arrow_drop_down),
                              tooltip: 'Birim seç',
                              onSelected: (unit) => _unit.text = unit,
                              itemBuilder: (context) => [
                                for (final unit in (_category ?? ItemCategory.other).units)
                                  PopupMenuItem(value: unit, child: Text(unit)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_shows(_Field.amount)) const SizedBox(height: 12),
                if (_shows(_Field.brand))
                  TextFormField(
                    controller: _brand,
                    decoration: const InputDecoration(labelText: 'Marka (isteğe bağlı)'),
                  ),
                if (_shows(_Field.brand)) const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _roomId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Oda'),
                  items: [
                    for (final location in widget.locations)
                      for (final room in location.rooms)
                        DropdownMenuItem(
                          value: room.id,
                          child: Text('${location.name} / ${room.name}'),
                        ),
                  ],
                  onChanged: (value) => setState(() {
                    _roomId = value;
                    _suggestCategory();
                  }),
                  validator: (v) => v == null ? 'Bir oda seç' : null,
                ),
                if (_shows(_Field.bestBefore))
                  BestBeforeField(
                    value: _bestBefore,
                    onChanged: (date) => setState(() {
                      _filled.add(_Field.bestBefore);
                      _bestBefore = date;
                    }),
                  ),
                if (_shows(_Field.inStock))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Evde var'),
                    value: _isAvailable,
                    onChanged: (value) => setState(() => _isAvailable = value),
                  ),
                if (!_showAll &&
                    _Field.values.any((f) => !_shows(f) && !(f == _Field.inStock && _counted)))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () => setState(() => _showAll = true),
                      child: const Text('Diğer ayrıntılar'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(onPressed: _submit, child: const Text('Kaydet')),
      ],
    );
  }
}
