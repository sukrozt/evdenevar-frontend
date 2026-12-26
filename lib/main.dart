import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/inventory_screen.dart';
import 'services/api_service.dart';
import 'widgets/app_background.dart';

void main() {
  runApp(const EvdeNeVarApp());
}

class EvdeNeVarApp extends StatelessWidget {
  final ApiService? api;

  const EvdeNeVarApp({super.key, this.api});

  /// Larger than Material's defaults, to be easy to read and to hit.
  static ThemeData _theme(Brightness brightness) {
    const buttonSize = Size(64, 52);
    final colors = ColorScheme.fromSeed(seedColor: Colors.teal, brightness: brightness);
    return ThemeData(
      colorScheme: colors,
      appBarTheme: AppBarTheme(
        backgroundColor: headerColors.first,
        foregroundColor: Colors.white,
        // Keeps the header from changing colour while scrolling.
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: brightness == Brightness.light ? Colors.white : colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        titleMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        titleSmall: TextStyle(fontSize: 18),
        bodyLarge: TextStyle(fontSize: 18),
        bodyMedium: TextStyle(fontSize: 16),
        bodySmall: TextStyle(fontSize: 15),
        labelLarge: TextStyle(fontSize: 17),
      ),
      iconTheme: IconThemeData(size: 28, color: colors.onSurface),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonSize),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: buttonSize)),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Evde Ne Var',
      // Also translates Flutter's own parts, such as the calendar.
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: InventoryScreen(api: api),
    );
  }
}
