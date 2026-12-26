import 'package:flutter/material.dart';
import '../emoji.dart';
import '../models/item.dart';
import 'emoji_avatar.dart';

/// Items this close to their best-before date are highlighted.
const expiringSoonDays = 7;

class ItemTile extends StatelessWidget {
  final Item item;

  /// Shown when the list mixes items from several rooms.
  final String? place;
  final VoidCallback onEdit;
  final ValueChanged<double> onAdjust;
  final VoidCallback onFinished;
  final VoidCallback onBought;
  final VoidCallback onDelete;

  const ItemTile({
    super.key,
    required this.item,
    this.place,
    required this.onEdit,
    required this.onAdjust,
    required this.onFinished,
    required this.onBought,
    required this.onDelete,
  });

  Widget? _buildExpiry(ColorScheme colors) {
    final daysLeft = item.daysLeft(DateTime.now());
    if (daysLeft == null || item.stock == 0) return null;
    final text = daysLeft > 30
        ? 'SKT: ${displayDate(item.bestBefore!)}'
        : describeDaysLeft(daysLeft);
    if (daysLeft > expiringSoonDays) return Text(text);

    final expired = daysLeft < 0;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: expired ? colors.error : const Color(0xFFFFCA28),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: expired ? colors.onError : const Color(0xFF3E2000),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// The one thing that is done most often with this item, in large buttons.
  Widget _buildQuickAction(BuildContext context) {
    if (item.stock == 0) {
      return FilledButton.icon(
        onPressed: onBought,
        icon: const Icon(Icons.check),
        label: const Text('Aldım'),
      );
    }
    if (item.category?.counted != true) {
      return TextButton.icon(
        onPressed: onFinished,
        icon: const Icon(Icons.check_circle, color: Colors.green),
        label: const Text('Evde var'),
      );
    }
    final step = formatAmount(item.step);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          iconSize: 28,
          icon: const Icon(Icons.remove),
          tooltip: '$step ${item.unit} azalt',
          onPressed: () => onAdjust(-item.step),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 88),
          child: Text(
            '${item.amountText} ${item.unit}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton.filledTonal(
          iconSize: 28,
          icon: const Icon(Icons.add),
          tooltip: '$step ${item.unit} ekle',
          onPressed: () => onAdjust(item.step),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final inStock = item.stock > 0;
    final details = [
      // Counted items show their amount between the buttons.
      if (inStock && item.category?.counted != true && item.amount != 1)
        '${item.amountText} ${item.unit}',
      ?item.brand,
      ?place,
    ].join(' · ');

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EmojiAvatar(itemEmoji(item), faded: !inStock),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleMedium),
                    if (!inStock) Text('Evde yok', style: TextStyle(color: colors.error)),
                    if (details.isNotEmpty) Text(details),
                    ?_buildExpiry(colors),
                    const SizedBox(height: 8),
                    _buildQuickAction(context),
                  ],
                ),
              ),
              PopupMenuButton<VoidCallback>(
                tooltip: 'Diğer işlemler',
                onSelected: (action) => action(),
                itemBuilder: (context) => [
                  PopupMenuItem(value: onEdit, child: const Text('Düzenle')),
                  if (inStock)
                    PopupMenuItem(value: onFinished, child: const Text('Bitti olarak işaretle')),
                  PopupMenuItem(value: onDelete, child: const Text('Sil')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
