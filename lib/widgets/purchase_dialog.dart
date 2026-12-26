import 'package:flutter/material.dart';
import '../emoji.dart';
import '../models/item.dart';
import 'best_before_field.dart';

/// Asks how much was bought and its new best-before date. Pops the restocked
/// [Item], or null on cancel.
class PurchaseDialog extends StatefulWidget {
  final Item item;

  const PurchaseDialog({super.key, required this.item});

  /// Things like a drill have nothing to ask about.
  static bool isNeededFor(Item item) => item.category?.counted ?? true;

  @override
  State<PurchaseDialog> createState() => _PurchaseDialogState();
}

class _PurchaseDialogState extends State<PurchaseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: formatAmount(widget.item.amount > 0 ? widget.item.amount : _usualAmount),
  );
  DateTime? _bestBefore;

  /// 1, except for g and ml, where buying a single one makes no sense.
  double get _usualAmount => widget.item.step < 1 ? 1 : widget.item.step;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      widget.item.asBought(amount: parseAmount(_amount.text)!, bestBefore: _bestBefore),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${itemEmoji(widget.item)} ${widget.item.name} alındı'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _amount,
                  decoration: InputDecoration(labelText: 'Miktar', suffixText: widget.item.unit),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) => (parseAmount(v) ?? 0) > 0 ? null : 'Geçerli bir miktar yaz',
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (widget.item.category?.showsBestBefore ?? true)
                  BestBeforeField(
                    value: _bestBefore,
                    onChanged: (date) => setState(() => _bestBefore = date),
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
