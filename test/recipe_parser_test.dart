import 'package:flutter_application_1/services/recipe_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// The same examples as in the backend's test_recipes.py.
void main() {
  test('ingredient names', () {
    const examples = {
      '2 su bardağı un': ['un'],
      '1,5 su bardağı kırmızı ya da sarı mercimek': ['sarı mercimek'],
      '1 adet kuru soğan ((iri doğranmış))': ['kuru soğan'],
      '200gr kıyma': ['kıyma'],
      '1/2 çay bardağı sıvı yağ': ['sıvı yağ'],
      'Yarım demet maydanoz, ince doğranmış': ['maydanoz'],
      'Tuz, karabiber ve pul biber': ['Tuz', 'karabiber', 'pul biber'],
      '3 diş sarımsak (rendelenmiş)': ['sarımsak'],
      '1 adet orta boy patates': ['patates'],
      '1 kg. pirinç': ['pirinç'],
      'Üzeri için: 1 tatlı kaşığı nane': ['nane'],
      'Sosu için:': <String>[],
      '6 su bardağı sıcak su': <String>[],
      '1 avuç kuruyemiş': ['kuruyemiş'],
      '': <String>[],
    };
    expect({for (final line in examples.keys) line: ingredientNames(line)}, examples);
  });

  test('same product', () {
    const examples = {
      ('süt', 'Pınar Süt'): true,
      ('tam yağlı süt', 'SÜT'): true,
      ('süt tozu', 'Süt'): false,
      ('domates salçası', 'Salça'): true,
      ('domates salçası', 'Domates'): false,
      ('yumurta', 'Yumurtalar'): true,
      ('limon', 'Limonata'): false,
      ('dana eti', 'et'): true,
      ('un', 'Uno'): false,
      ('ekmek', 'Tost ekmeği'): true,
      ('süt', '🥛'): false,
    };
    expect({for (final (a, b) in examples.keys) (a, b): isSameProduct(a, b)}, examples);
  });

  test('marked elements are a fallback', () {
    final page = readRecipePage(
      '<script type="application/ld+json">{bad</script>'
      '<li itemprop="recipeIngredient"><b>2</b> adet<br> elma</li><li>Reklam</li>',
    );
    expect(page.lines, ['2 adet elma']);
  });
}
