import 'package:flutter/material.dart';
import 'screens/inventory_screen.dart';

void main() {
  runApp(const EvdeNeVarApp());
}

class EvdeNeVarApp extends StatelessWidget {
  const EvdeNeVarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'What\'s at Home',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const InventoryScreen(),
    );
  }
}