import 'item.dart';

class RecipeIngredient {
  final String name;

  /// The ingredient as the recipe has it, with its amount.
  final String line;

  /// The matching item at home, which may have run out.
  final Item? item;

  RecipeIngredient({required this.name, required this.line, this.item});

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) => RecipeIngredient(
    name: json['name'],
    line: json['line'],
    item: json['item'] == null ? null : Item.fromJson(json['item']),
  );

  bool get isAtHome => (item?.stock ?? 0) > 0;

  /// Items that ran out are on the shopping list by themselves.
  bool get isOnList => item != null && !isAtHome;
}

class Recipe {
  final String? title;
  final List<RecipeIngredient> ingredients;

  Recipe({this.title, required this.ingredients});

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    title: json['title'],
    ingredients: [for (final i in json['ingredients'] as List) RecipeIngredient.fromJson(i)],
  );
}
