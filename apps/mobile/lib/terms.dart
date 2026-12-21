import 'ingredients.g.dart';

String lexical(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0900-\u097f]+'), ' ').trim();
const synonyms = {
  'nicotinamide': 'niacinamide',
  'नियासिनामाइड': 'niacinamide',
  'नायसिनामाइड': 'niacinamide',
  'रेटिनॉल': 'retinol',
  'रेटिनोल': 'retinol',
  'सैलिसिलिक एसिड': 'salicylic acid',
  'ग्लिसरीन': 'glycerin',
  'ग्लाइकोलिक एसिड': 'glycolic acid',
  'glycerol': 'glycerin',
  'water': 'aqua',
  'purified water': 'aqua',
  'perfume': 'fragrance',
  'parfum': 'fragrance',
  'sls': 'sodium lauryl sulfate',
  'sles': 'sodium laureth sulfate',
  'shea butter': 'butyrospermum parkii butter',
  'vitamin b3 niacinamide': 'niacinamide',
  'vitamin c ascorbic acid': 'ascorbic acid',
  'castor oil': 'ricinus communis seed oil',
  'coconut oil': 'cocos nucifera oil',
  'retinaldehyde': 'retinal',
  'mineral oil': 'paraffinum liquidum',
};
const suggestions = {
  'niacinmide': 'niacinamide',
  'niacinimide': 'niacinamide',
  'niacinamid': 'niacinamide',
  'retinoll': 'retinol',
  'salicilic acid': 'salicylic acid',
};
final keysByTerm = <String, String>{
  for (final n in ingredientIds.keys) lexical(n): n,
  ...synonyms,
};
String canonical(String v) => keysByTerm[lexical(v)] ?? lexical(v);
final _heads = <String, List<String>>{};
List<String> mentions(String question, {bool suggest = true}) {
  if (_heads.isEmpty) {
    for (final key in {...keysByTerm.keys, ...suggestions.keys}) {
      if (key == 'water') continue;
      (_heads[key.split(' ').first] ??= []).add(key);
    }
    for (final a in _heads.values) {
      a.sort((x, y) => y.length.compareTo(x.length));
    }
  }
  final tokens = lexical(question).split(' '), found = <String>{};
  for (int i = 0; i < tokens.length; i++) {
    final candidates = _heads[tokens[i]];
    if (candidates == null) continue;
    for (final key in candidates) {
      if (!suggest && suggestions.containsKey(key)) continue;
      final n = key.split(' ').length;
      if (tokens.skip(i).take(n).join(' ') == key) {
        found.add(suggestions[key] ?? canonical(key));
        i += n - 1;
        break;
      }
    }
  }
  return found.toList();
}

Set<String> labelNames(String text) {
  final result = <String>{};
  for (final part
      in text
          .replaceAll(
            RegExp(r'1,2-hexanediol', caseSensitive: false),
            '1 2 hexanediol',
          )
          .split(RegExp('[,;\\n•]+'))) {
    final cleaned = part
        .replaceFirst(
          RegExp(r'^\s*(ingredients?|inci)\s*:', caseSensitive: false),
          '',
        )
        .trim();
    if (cleaned.isEmpty) continue;
    final full = canonical(cleaned);
    if (keysByTerm.containsKey(lexical(cleaned))) {
      result.add(full);
      continue;
    }
    final pieces = cleaned
        .split(RegExp('[()]'))
        .map(canonical)
        .where((v) => v.isNotEmpty)
        .toSet();
    if (pieces.length == 1 ||
        (pieces.isNotEmpty &&
            pieces.every((v) => v == canonical(pieces.first)))) {
      result.addAll(pieces);
    } else {
      result.add(full);
    }
  }
  return result;
}

bool nearName(String a, String b) {
  if (a == b) return true;
  if (a.length < 5 || b.length < 5 || (a.length - b.length).abs() > 1) {
    return false;
  }
  final big = a.length >= b.length ? a : b,
      small = a.length >= b.length ? b : a;
  for (int k = 0; k < small.length; k++) {
    if (big[k] != small[k]) {
      return big.substring(k + 1) ==
          small.substring(k + (big.length == small.length ? 1 : 0));
    }
  }
  return true;
}
