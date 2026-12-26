import 'package:flutter/material.dart';
import '../models/item.dart';

/// Warns about [items], which must be sorted by best-before date and not empty.
/// Orange while there is time left, red once something has expired.
class ExpiryBanner extends StatelessWidget {
  final List<Item> items;
  final VoidCallback onTap;

  const ExpiryBanner({super.key, required this.items, required this.onTap});

  static const _shown = 2;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final expired = items.where((item) => item.daysLeft(now)! < 0).length;
    final hidden = items.length - _shown;
    final text = expired > 0 ? Colors.white : const Color(0xFF3E2000);
    final theme = Theme.of(context).textTheme;

    return Card(
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: expired > 0
                ? const [Color(0xFFB71C1C), Color(0xFFD32F2F)]
                : const [Color(0xFFFFCA28), Color(0xFFFFA000)],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expired > 0
                            ? '$expired ürünün tarihi geçti'
                            : '${items.length} ürünün tarihi yaklaşıyor',
                        style: theme.titleMedium?.copyWith(color: text),
                      ),
                      const SizedBox(height: 4),
                      for (final item in items.take(_shown))
                        Text(
                          '${item.name}: ${shortDaysLeft(item.daysLeft(now)!)}',
                          style: theme.bodyMedium?.copyWith(color: text),
                        ),
                      if (hidden > 0)
                        Text(
                          've $hidden ürün daha',
                          style: theme.bodyMedium?.copyWith(color: text),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: text, size: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
