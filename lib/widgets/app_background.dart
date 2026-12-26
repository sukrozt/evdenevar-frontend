import 'package:flutter/material.dart';

/// Dark enough for white text in the light and the dark theme.
const headerColors = [Color(0xFF004D40), Color(0xFF00796B)];

/// A soft tint that fades out downwards, behind the content of every screen.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(colors.primaryContainer.withValues(alpha: 0.45), colors.surface),
            colors.surface,
          ],
        ),
      ),
      child: SizedBox.expand(child: child),
    );
  }
}
