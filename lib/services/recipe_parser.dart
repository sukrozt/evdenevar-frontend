import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import '../text.dart';
import 'api_service.dart';

// Works like recipe_parser.py in the backend: change both together.

class RecipePage {
  final String? title;
  final List<String> lines;

  RecipePage({this.title, required this.lines});
}

Future<String> downloadPage(http.Client client, String url) async {
  final http.Response response;
  try {
    response = await client
        .get(Uri.parse(url), headers: {'User-Agent': 'EvdeNeVar/1.0'})
        .timeout(const Duration(seconds: 20));
  } catch (e) {
    debugPrint('Opening $url failed: $e');
    throw ApiException('Sayfa açılamadı. Linki ve interneti kontrol et');
  }
  if (response.statusCode != 200) {
    throw ApiException('Site bu sayfayı vermedi. Malzemeleri kopyalayıp yapıştırabilirsin');
  }
  final contentType = response.headers['content-type'] ?? '';
  // Without a charset, response.body would assume Latin-1.
  return contentType.toLowerCase().contains('charset=')
      ? response.body
      : utf8.decode(response.bodyBytes, allowMalformed: true);
}

/// Sites describe their recipes in JSON-LD for search engines; some mark the
/// elements of the page instead.
RecipePage readRecipePage(String page) {
  final document = html.parse(page);
  for (final script in document.querySelectorAll('script[type="application/ld+json"]')) {
    final Map<String, dynamic>? recipe;
    try {
      // Line breaks inside of texts are a common mistake.
      recipe = _findRecipe(json.decode(script.text.replaceAll(RegExp(r'[\x00-\x1f]'), ' ')));
    } on FormatException {
      continue;
    }
    if (recipe == null) continue;
    final lines = recipe['recipeIngredient'];
    final title = recipe['name'];
    return RecipePage(
      title: title is String ? _plainText(title) : null,
      lines: [
        for (final line in lines is List ? lines : '$lines'.split('\n'))
          if (line is String) _plainText(line),
      ],
    );
  }
  final marked = document.querySelectorAll(
    '[itemprop="recipeIngredient"], [itemprop="ingredients"]',
  );
  return RecipePage(lines: [for (final element in marked) element.text]);
}

/// Texts may contain tags and codes such as &amp;.
String _plainText(String text) => (html.parseFragment(text).text ?? '').trim();

Map<String, dynamic>? _findRecipe(dynamic node) {
  if (node is Map<String, dynamic>) {
    final kinds = node['@type'];
    final isRecipe = kinds == 'Recipe' || (kinds is List && kinds.contains('Recipe'));
    final ingredients = node['recipeIngredient'];
    if (isRecipe && ingredients != null && ingredients != '' && '$ingredients' != '[]') return node;
  }
  final children = switch (node) {
    final Map<String, dynamic> map => map.values,
    final List<dynamic> list => list,
    _ => const <dynamic>[],
  };
  for (final child in children) {
    if (_findRecipe(child) case final recipe?) return recipe;
  }
  return null;
}

final List<List<String>> _measures = [
  for (final phrase in const [
    'su bardagi', 'cay bardagi', 'kahve fincani', 'turk kahvesi fincani', 'yemek kasigi', //
    'tatli kasigi', 'cay kasigi', 'corba kasigi', 'orta boy', 'buyuk boy', 'kucuk boy',
    'yeteri kadar', 'yeterince', 'istege bagli', 'istege gore', 'aldigi kadar',
    'alabildigi kadar', 'goz karari', 'bir miktar',
  ])
    phrase.split(' '),
  for (final word
      in ('adet tane kg kilo kilogram g gr gram mg ml cl dl l lt litre cc bardak fincan kase kepce '
              'kasik paket kutu kavanoz poset sise demet bag dis dal yaprak dilim tutam cimdik avuc '
              'damla bas parca kalip tepeleme silme dolusu dolu kadar biraz az bol yarim ceyrek '
              'bucuk bir iki uc dort bes alti yedi sekiz dokuz on buyuk kucuk orta iri taze')
          .split(' '))
    [word],
]..sort((a, b) => b.length.compareTo(a.length));

const _water = {'su', 'ilik su', 'sicak su', 'soguk su', 'kaynar su', 'icme suyu'};

/// doğranmış, rendelenmiş...
bool _isParticiple(String word) =>
    word.length > 5 && word.endsWith('mis') && !word.endsWith('yemis');

List<String> _stripMeasure(List<String> words) {
  while (words.isNotEmpty) {
    final folded = [for (final word in words) foldText(word).replaceAll('.', '')];
    if (!folded.first.contains(RegExp('[a-z]')) || _isParticiple(folded.first)) {
      words = words.sublist(1);
      continue;
    }
    final measure = _measures
        .where((m) => listEquals(folded.take(m.length).toList(), m))
        .firstOrNull;
    if (measure == null) break;
    words = words.sublist(measure.length);
  }
  return words;
}

final _brackets = RegExp(r'\([^()]*\)');

/// "2 su bardağı un (elenmiş)" -> [un]; "Tuz, karabiber" -> both.
List<String> ingredientNames(String line) {
  while (line.contains(_brackets)) {
    line = line.replaceAll(_brackets, ' ');
  }
  if (line.trim().endsWith(':')) return []; // a heading, such as "Üzeri için:"
  line = line
      .split(':')
      .last
      // 1,5 is not a list.
      .replaceAllMapped(RegExp(r'(\d)[.,](\d)'), (m) => '${m[1]}${m[2]}')
      // 200gr
      .replaceAllMapped(RegExp(r'(\d)(\p{L})', unicode: true), (m) => '${m[1]} ${m[2]}');

  final names = <String>[];
  for (final part in line.split(RegExp(r'[,;+\n]|\s(?:ve|ile)\s'))) {
    final options = [
      for (final option in part.split(RegExp(r'\s(?:veya|ya da|yada)\s')))
        _stripMeasure(
          option
              .replaceAll(RegExp(r'^[ .\-–•*/]+|[ .\-–•*/]+$'), '')
              .split(RegExp(r'\s+'))
              .where((word) => word.isNotEmpty)
              .toList(),
        ),
    ];
    // "kırmızı ya da sarı mercimek": only the longer option is complete.
    final words = options.reduce((a, b) => b.length > a.length ? b : a);
    if (words.isEmpty || _isParticiple(foldText(words.last))) continue;
    final name = words.join(' ');
    if (!_water.contains(foldText(name)) && name.length <= 60) names.add(name);
  }
  return names;
}

const _endings = {'i', 'u', 'si', 'su', 'yi', 'yu', 'lar', 'ler', 'lari', 'leri'};
const _softened = {'k': 'g', 'p': 'b', 't': 'd'};

bool _isSameWord(String a, String b) {
  if (a.length > b.length) (a, b) = (b, a);
  if (a == b) return true;
  final last = a[a.length - 1];
  final soft = a.substring(0, a.length - 1) + (_softened[last] ?? last);
  final start = b.substring(0, a.length);
  return (start == a || start == soft) && _endings.contains(b.substring(a.length));
}

/// Compares from the last word, which says what a thing is in Turkish:
/// "tam yağlı süt" is "süt", but "süt tozu" is not.
bool isSameProduct(String ingredient, String item) {
  List<String> words(String text) =>
      RegExp('[a-z0-9]+').allMatches(foldText(text)).map((m) => m[0]!).toList().reversed.toList();
  final a = words(ingredient);
  final b = words(item);
  if (a.isEmpty || b.isEmpty) return false;
  for (var i = 0; i < a.length && i < b.length; i++) {
    if (!_isSameWord(a[i], b[i])) return false;
  }
  return true;
}
