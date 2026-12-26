import 'package:flutter/material.dart';

class EmojiAvatar extends StatelessWidget {
  final String emoji;

  /// Dimmed, for things that are not at home.
  final bool faded;

  const EmojiAvatar(this.emoji, {super.key, this.faded = false});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Opacity(
      opacity: faded ? 0.5 : 1,
      child: Container(
        width: 60,
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: faded ? colors.surfaceContainerHighest : colors.primaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        // Decoration only: the name next to it says the same.
        child: ExcludeSemantics(child: Text(emoji, style: const TextStyle(fontSize: 34))),
      ),
    );
  }
}
