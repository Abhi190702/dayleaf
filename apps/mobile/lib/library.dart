import 'domain.dart';

// Editorial source checks 2026-12-21 UTC. No clinical review.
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
    'Retinol',
    'A form of vitamin A used in skin products. It can irritate skin. Check the exact product instructions and ask a qualified professional about suitability. Retinal is a distinct ingredient.',
    'Cleveland Clinic',
    'https://my.clevelandclinic.org/health/treatments/23293-retinol',
  ),
  (
    'Body care and tolerance',
    'Try a new cosmetic on a small area first. A home test cannot rule out every reaction or identify an allergy. Stop using an irritating product.',
    'AAD',
    'https://www.aad.org/public/everyday-care/skin-care-secrets/prevent-skin-problems/test-skin-care-products',
  ),
  (
    'Water',
    'Fluid needs vary. Water and some foods contribute to intake. Follow any individual fluid advice. A reminder is not a prescription.',
    'CDC',
    'https://www.cdc.gov/healthy-weight-growth/water-healthy-drinks/index.html',
  ),
  (
    'Sleep',
    'Keep a consistent sleep schedule. A short log can show when you checked in but cannot explain fatigue.',
    'CDC',
    'https://www.cdc.gov/sleep/about/index.html',
  ),
  (
    'Activity',
    'Everyday movement counts. Choose something manageable within your abilities. A checklist cannot assess physical fitness.',
    'WHO',
    'https://www.who.int/news-room/fact-sheets/detail/physical-activity',
  ),
  (
    'Habits and custom routines',
    'In Care, create one step and choose a time window. Log skips separately from completed days. Adjust a reminder before adding more steps.',
    'Dayleaf guide',
    'https://github.com/Abhi190702/dayleaf/blob/main/docs/Friends.md',
  ),
  (
    'Ingredient names',
    'The EU label glossary identifies a name. It cannot establish concentration, local availability, effectiveness or safety. Confirm the exact variant and follow the printed instructions.',
    'EU 2025/1175 · Annex',
    'https://eur-lex.europa.eu/eli/dec_impl/2025/1175/oj/eng',
  ),
  (
    'Vitamin C serum',
    'Some vitamin C formulations can help with uneven tone. Form, stability and tolerance matter. Keep sun protection in your routine.',
    'Cleveland Clinic',
    'https://health.clevelandclinic.org/vitamin-c-serum',
  ),
  (
    'Azelaic acid',
    'Azelaic acid creams can be used for acne. Formulations and instructions vary. Ask your pharmacist or clinician before changing a prescribed cream.',
    'MedlinePlus',
    'https://medlineplus.gov/druginfo/meds/a603020.html',
  ),
  (
    'Dry or frizzy hair',
    'A leave-in conditioner may help with tangles and frizz. Check whether the product is leave-in or rinse-out and follow the label.',
    'American Academy of Dermatology',
    'https://www.aad.org/public/everyday-care/hair-scalp-care/hair/leave-in-conditioner-tips',
  ),
  (
    'Urgent symptoms',
    'Sudden mouth or throat swelling or trouble breathing can be an emergency. Call local emergency services now.',
    'NHS',
    'https://www.nhs.uk/conditions/anaphylaxis/',
  ),
];
bool urgent(String s) => RegExp(
  r"anaphyla|can.?t breathe|cannot breathe|hard to breathe|trouble breathing|difficulty breathing|shortness of breath|(throat|tongue|lips|mouth).{0,18}(clos|swell|swoll)|(swoll|swell).{0,18}(throat|tongue|lips|mouth)|(?:saans|sans).{0,18}(?:nahi|dikkat|taklif)|(?:साँस|सांस).{0,18}(?:नहीं|दिक्कत|तकलीफ)|गला.{0,10}सूज|(?:struggling|gasping).{0,12}(?:breathe|air)|breathless|throat feels tight|wheez.{0,25}swol",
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
  if ((r['ingredients'] ?? '').toString().trim().isEmpty ||
      r['incomplete'] == true ||
      p['allergyUncertain'] == true) {
    return false;
  }
  final diet = p['diet'];
  if (diet == 'Vegan' && r['diet'] != 'Vegan' ||
      diet == 'Vegetarian' && !['Vegan', 'Vegetarian'].contains(r['diet'])) {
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

Set<int> productGuides(RowData item) => {
  if (item['role'] == 'Moisturiser' || item['role'] == 'Cleanser') 1,
  if (item['role'] == 'Sunscreen') 2,
  if (roleDept(item['role']) == 'Hair') 3,
  if (item['role'] == 'Lotion' || item['role'] == 'Body wash') 7,
  if (RegExp(r'vitamin c\b|ascorbic acid').hasMatch(norm(titleOf(item))) ||
      labelMatch(item, 'ascorbic acid') == 'Listed')
    13,
  if (norm(titleOf(item)).contains('azelaic acid') ||
      labelMatch(item, 'azelaic acid') == 'Listed')
    14,
  if (item['role'] == 'Conditioner') 15,
};
const knowledgeVersion = '2026.12.21.1';
const reviewedDates = {
  0: '2026-02-06',
  6: '2022-06-17',
  9: '2024-05-15',
  12: '2025-06-16',
};
List<int> guideIds(String q) {
  final text = norm(q);
  final matches = <int, int>{};
  const words = {
    13: ['vitamin c serum', 'vitamin c'],
    14: ['azelaic acid'],
    15: ['frizzy hair', 'dry hair'],
    1: ['face wash', 'cleansing', 'cleanser', 'moisturise', 'face washing'],
    2: ['sunscreen', 'spf', 'sun protection', 'uvb', 'sunburn', 'सनस्क्रीन'],
    3: [
      'hair wash',
      'hair care',
      'shampoo',
      'scalp',
      'conditioner',
      'hair & scalp',
      'dry hair',
      'curly',
      'frizz',
      'बाल',
      'baal',
    ],
    4: [
      'label',
      'formula',
      'refill',
      'texture',
      'storage',
      'expiry',
      'packaging',
    ],
    5: ['meal', 'food', 'diet', 'lunch', 'healthy eating', 'खाना'],
    7: [
      'patch test',
      'body care',
      'body lotion',
      'skin reaction',
      'test a product',
    ],
    8: ['water', 'hydration', 'पानी', 'paani'],
    9: ['sleep', 'bedtime', 'नींद'],
    10: ['activity', 'exercise', 'movement', 'walk'],
    11: ['habit', 'custom routine', 'custom step', 'आदत'],
  };
  for (final e in words.entries) {
    for (final t in e.value) {
      if (text.contains(t)) matches[e.key] = (matches[e.key] ?? 0) + t.length;
    }
  }
  final ordered = matches.keys.toList()
    ..sort((a, b) => matches[b]!.compareTo(matches[a]!));
  return ordered.take(2).toList();
}
