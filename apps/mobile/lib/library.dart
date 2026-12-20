import 'domain.dart';

// Editorial source checks 2026-12-20 UTC. No clinical review.
const library = [
  (
    'Niacinamide',
    'A form of vitamin B3 used in skincare. It may support the skin barrier. Effects depend on the formulation and individual tolerance.',
    'Cleveland Clinic',
    'https://health.clevelandclinic.org/niacinamide',
  ),
  (
    'Cleansing & moisturising',
    'Wash gently with fingertips and lukewarm water. If your skin feels dry, consider moisturiser. Follow your own label.',
    'AAD',
    'https://www.aad.org/public/everyday-care/skin-care-basics/care/face-washing-101',
  ),
  (
    'Sun protection',
    'Broad spectrum refers to both UVA and UVB protection. Check the label for SPF, water resistance and reapplication.',
    'AAD',
    'https://www.aad.org/media/stats-sunscreen',
  ),
  (
    'Hair & scalp',
    'Choose a washing schedule based on oil and build-up. Focus shampoo on the scalp. Conditioning needs vary by hair type.',
    'AAD',
    'https://www.aad.org/public/everyday-care/hair-scalp-care/hair/healthy-hair-tips',
  ),
  (
    'Reading labels',
    'Check the printed ingredient list on your exact product. Names and formulations can vary. An incomplete label leaves uncertainty.',
    'FDA · US labels',
    'https://www.fda.gov/cosmetics/cosmetics-labeling-regulations/cosmetics-labeling-guide',
  ),
  (
    'Meal variety',
    'Include varied foods such as vegetables, fruit, whole grains and pulses where suitable. A meal list cannot assess individual needs.',
    'WHO',
    'https://www.who.int/news-room/fact-sheets/detail/healthy-diet',
  ),
  (
    'Urgent symptoms',
    'Sudden mouth or throat swelling or trouble breathing can be an emergency. Call local emergency services now.',
    'NHS',
    'https://www.nhs.uk/conditions/anaphylaxis/',
  ),
];
bool urgent(String s) => RegExp(
  r"anaphyla|can.?t breathe|cannot breathe|hard to breathe|trouble breathing|difficulty breathing|shortness of breath|(throat|tongue|lips|mouth).{0,18}(clos|swell|swoll)|(swoll|swell).{0,18}(throat|tongue|lips|mouth)|saans nahi|सांस नहीं",
  caseSensitive: false,
).hasMatch(s);
const dishes = [
  ['Poha with peas', '15', 'Rice flakes 60 g, Peas 40 g, Onion 30 g'],
  ['Moong chilla', '25', 'Moong flour 70 g, Cumin 2 g, Onion 30 g'],
  ['Chana bowl', '10', 'Cooked chickpeas 150 g, Tomato 80 g, Cucumber 80 g'],
  ['Dal and rice', '30', 'Lentils 60 g, Rice 70 g, Turmeric 1 g'],
  [
    'Curd rice',
    '10',
    'Cooked rice 150 g, Yogurt 100 g, Cucumber 40 g',
    'Vegetarian',
  ],
  ['Vegetable upma', '20', 'Semolina 60 g, Carrots 40 g, Peas 40 g'],
  ['Oats and banana', '8', 'Oats 50 g, Banana 1 piece, Water 150 ml'],
  ['Tofu stir fry', '15', 'Tofu 100 g, Capsicum 80 g, Rice 60 g'],
  ['Avocado toast', '5', 'Bread 2 slice, Avocado 1 piece'],
  ['Fruit bowl', '5', 'Apple 1 piece, Banana 1 piece, Orange 1 piece'],
  ['Paneer wrap', '12', 'Paneer 80 g, Roti 1 piece, Tomato 50 g', 'Vegetarian'],
  ['Egg on toast', '10', 'Egg 1 piece, Bread 2 slice', 'Omnivore'],
  [
    'Sprouted lentil salad',
    '10',
    'Cooked sprouts 120 g, Cucumber 60 g, Lemon 1 piece',
  ],
  ['Lemon rice', '15', 'Cooked rice 150 g, Lemon 1 piece, Peas 50 g'],
];
List<RowData> catalog() => [
  for (final d in dishes)
    {
      'id': id(),
      'name': d[0],
      'minutes': d[1],
      'ingredients': d[2],
      'diet': d.length == 4 ? d[3] : 'Vegan',
    },
];
bool eligible(RowData r, RowData p) {
  final diet = p['diet'];
  if (diet == 'Vegan' && r['diet'] != 'Vegan' ||
      diet == 'Vegetarian' && r['diet'] == 'Omnivore') {
    return false;
  }
  if ((number(r['minutes']) ?? 0) > (number(p['cook']) ?? 999)) return false;
  final text = norm('${r["name"]} ${r["ingredients"]}');
  const synonyms = {
    'dairy': ['yogurt', 'paneer', 'curd', 'milk'],
    'milk': ['yogurt', 'paneer', 'curd', 'dairy'],
    'gluten': ['bread', 'semolina', 'roti', 'wheat'],
    'soy': ['tofu'],
    'wheat': ['bread', 'semolina', 'roti'],
  };
  for (final word in {
    ...tokens(p['foodAllergies'] ?? ''),
    ...tokens(p['exclude'] ?? ''),
  }) {
    if ([word, ...?synonyms[word]].any(text.contains)) return false;
  }
  return true;
}

final ingredient = RegExp(r'^(.+) (\d+(?:\.\d+)?) ([a-zA-Z]+)$');
Map<String, num> groceries(Iterable meals) {
  final result = <String, num>{};
  for (final m in meals) {
    for (final line in m['ingredients'].toString().split(',')) {
      final match = ingredient.firstMatch(line.trim());
      if (match == null) continue;
      final name = '${match[1]} · ${match[3]}';
      result[name] =
          (result[name] ?? 0) +
          num.parse(match[2]!) * (number(m['servings']) ?? 1);
    }
  }
  return result;
}
