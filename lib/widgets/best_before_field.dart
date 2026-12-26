import 'package:flutter/material.dart';
import '../models/item.dart';

/// Picks a best-before date: one tap for common durations, or a calendar.
class BestBeforeField extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const BestBeforeField({super.key, required this.value, required this.onChanged});

  static const _shortcuts = {'3 gün': 3, '1 hafta': 7, '1 ay': 30};

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && context.mounted) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final date = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Son kullanma tarihi'),
          subtitle: Text(date == null ? 'Seçilmedi' : displayDate(date)),
          onTap: () => _pick(context),
          trailing: date == null
              ? const Icon(Icons.calendar_today)
              : IconButton(
                  icon: const Icon(Icons.clear),
                  tooltip: 'Tarihi sil',
                  onPressed: () => onChanged(null),
                ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final MapEntry(key: label, value: days) in _shortcuts.entries)
              ActionChip(
                label: Text(label),
                onPressed: () {
                  final now = DateTime.now();
                  onChanged(DateTime(now.year, now.month, now.day + days));
                },
              ),
          ],
        ),
      ],
    );
  }
}
