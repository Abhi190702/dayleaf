import 'dart:convert';
import 'domain.dart';
import 'library.dart';
import 'week.dart';
import 'terms.dart';
import 'ingredients.g.dart';
part 'retrieval.dart';

enum ReadTool {
  searchOwned,
  checkIngredient,
  compareProducts,
  findCandidates,
  getPlan,
  getAvailability,
  getCheckInSummary,
  findMealOptions,
  buildDraft,
}

String progressNote(Journal j) {
  final dates = {for (int i = 0; i < 7; i++) day(offset(j.now(), -i))};
  final logs = j.logs.where(
    (l) => dates.contains(l['date']) && l['comfort'] != null,
  );
  final days = logs.map((l) => l['date']).toSet();
  final totals = j.summary(7);
  return 'Past 7 days · ${logs.where((l) => l["comfort"] == "Comfortable").length} comfortable check-ins, ${totals["uncomfortable"]} uncomfortable. ${7 - days.length} days without comfort logs. ${totals["skip"]} skipped steps. No assumptions about missing days.';
}

/// Alternatives are mutually exclusive. New spend is separate from the
/// historical per-bottle ceiling. Unknown or incomplete entries never qualify.
List<String> purchaseOptions(
  Journal j,
  String q, {
  String? role,
  String? ingredient,
}) {
  final v = norm(q);
  if (RegExp(
    r'what i own|owned only|no purchases|don.t buy|no new|use mine',
  ).hasMatch(v)) {
    return ['Keep what I own · 0 new spend.'];
  }
  if (!RegExp(
    r'buy|shop|purchase|new bottle|new product|wish list|replacement|repurchase',
  ).hasMatch(v)) {
    return [];
  }
  final cap = minorUnits(j.p['budget']?.toString());
  final currency = j.p['currency'];
  final total = RegExp(
    r'(?:total(?: budget)?|budget|spend|under|within|up to)\s*(?:is |of )?(?:₹|inr|rs\.?|usd|\$)?\s*(\d+(?:\.\d+)?)',
  ).firstMatch(v)?[1];
  final maximum = minorUnits(total);
  if ((v.contains('₹') && currency != 'INR') ||
      (RegExp(r'\busd\b|\$').hasMatch(v) && currency != 'USD') ||
      (RegExp(r'\b(?:inr|rs)\b').hasMatch(v) && currency != 'INR') ||
      (total != null && maximum == null)) {
    return ['Check the total in $currency first.'];
  }
  final options = <RowData>[];
  final seen = <String>{};
  for (final r in j.products) {
    if (r['state'] != 'Wish list' || (role != null && role != r['role'])) {
      continue;
    }
    final price = minorUnits(r['cost']?.toString());
    final availability = copy(r)..['state'] = 'Owned';
    if (price == null ||
        [
          'variant',
          'market',
          'source',
        ].any((k) => (r[k] ?? '').toString().trim().isEmpty) ||
        DateTime.tryParse(r['priced']?.toString() ?? '') == null ||
        r['priced'].toString().compareTo(j.today) > 0 ||
        (number(r['size']) ?? 0) <= 0 ||
        (cap != null && price > cap) ||
        j.fitIssue(availability, j.today, ingredient: ingredient) != null ||
        (maximum != null && price > maximum) ||
        !seen.add(norm(titleOf(r)))) {
      continue;
    }
    options.add(r);
  }
  options.sort(
    (a, b) => minorUnits(a['cost'])!.compareTo(minorUnits(b['cost'])!),
  );
  final result = <String>['Keep what I own · 0 new spend.'];
  if (options.isEmpty) {
    result.add(
      'No confirmed purchase fits. Check the variant, region, exact price, date, full label and printed directions.',
    );
    return result;
  }
  result.add(
    'Choose at most one. Saved prices only. Current availability is unknown.',
  );
  if (maximum != null && options.length > 1) {
    try {
      purchaseTotal(options.take(2), maximum);
    } on StateError catch (e) {
      result.add('First two together · ${e.message}');
    }
  }
  for (final r in options.take(3)) {
    result.add(
      '${titleOf(r)} · ${r["size"]} ${r["unit"]} · $currency ${fmt(minorUnits(r["cost"])! / 100)} · ${r["market"]} · ${r["priced"]}',
    );
  }
  return result;
}

bool stockQuestion(String text) =>
    RegExp(
      r'run(?:ning)? (out|low)|how (long|many days|much).*(left|last|finish|remain)|refill|restock|repurchase|reorder|days left|deplet|almost empty|nearly empty|kitne din|khatam|खत्म|कितने दिन',
    ).hasMatch(text) &&
    !text.contains('water bottle');
bool goalQuestion(String text) => RegExp(
  r'my (care )?goals?|goal progress|what should i do today|aaj kya|आज क्या',
).hasMatch(text);
bool newChoice(String text) => RegExp(
  r'alternative|replacement|buy instead|cheaper option',
).hasMatch(text);

String? careRole(String q) {
  final v = q.replaceAll('moisturizer', 'moisturiser');
  final explicit = roles
      .where((r) => r != 'Other' && v.contains(norm(r)))
      .firstOrNull;
  if (explicit != null) return explicit;
  if (v.contains('सीरम')) return 'Serum';
  if (v.contains('body') && RegExp('dry|rough|rukh|सूख').hasMatch(v)) {
    return 'Lotion';
  }
  if (RegExp(
    'frizz|fizzy hair|dry hair|dry lengths|rukhe baal|रूखे बाल',
  ).hasMatch(v)) {
    return 'Conditioner';
  }
  if (RegExp('dry skin|dry face|rukhi twacha|रूखी त्वचा').hasMatch(v)) {
    return 'Moisturiser';
  }
  return null;
}

bool browseRequest(String q) =>
    RegExp(
      r'best|suggest|recommend|which product|buy|under ₹|kharid',
    ).hasMatch(q) &&
    careRole(q) != null;

class LocalIntent {
  List<String> previouslyNamed = [];
  final String question;
  final String? ingredient;
  final Set<ReadTool> tools;
  final Set<String> groups;
  final bool sensitive, live;
  LocalIntent._(
    this.question,
    this.ingredient,
    this.tools,
    this.groups,
    this.sensitive,
    this.live,
  );

  factory LocalIntent.detect(
    String q,
    List<RowData> prior, {
    bool hasDraft = false,
  }) {
    final v = norm(q);
    bool matches(String s) => RegExp(s).hasMatch(v);
    final topic = ingredientTopic(q, prior);
    final tools = <ReadTool>{};
    final groups = <String>{};
    final sensitive = matches(
      r'\b(?:diagnos\w*|prescri\w*|medicat\w*|treatment|guarantee\w*|cure|rash|starv\w*|pregnan\w*|child\w*|infant|dose|dosage|breastfeed\w*)\b|treat (?:(?:my|this|the|an?) )?(?:acne|scalp|skin|pain|hair loss|wound|swelling|injury|eczema|burn|dermatitis|infection|symptoms?)\b|extreme diet|eating disorder|lose weight fast|stop eating|इलाज|निदान|गर्भ|दवा|ilaaj|dawai',
    );
    final live = matches(
      r'live price|today.s price|latest (news|price)|current price|live news|weather today|आज की कीमत',
    );
    if (!sensitive && !live) {
      if (browseRequest(v) ||
          stockQuestion(v) ||
          newChoice(v) ||
          RegExp(
            r'worked for me|working for me|helping me|benefits? of my',
          ).hasMatch(v)) {
        tools.add(ReadTool.searchOwned);
        groups.addAll(['Shelf', 'Profile']);
      }
      if (goalQuestion(v)) {
        tools.add(ReadTool.getCheckInSummary);
        groups.addAll(['Routine', 'Progress', 'Profile']);
      }
      final meal = matches(
        r'meal|diet|lunch|breakfast|dinner|recipe|khana|खाना',
      );
      final records = matches(
        r'\b(my|mine|owned|own|does this fit|wish list|purchase|shelf|mere|mera|meri|compare|bottles?|products?|buy|recommend|pick|shampoo|cleanser)\b|मेरे|मेरी',
      );
      final care = matches(
        r'care|skin|hair|wash|shampoo|bottle|products?|routine|moisturi|cleanse|sunscreen|serum|lotion|shelf|scalp|baal|बाल|त्वचा',
      );
      final plan =
          WeekIntent.asksForPlan(v) &&
              (care ||
                  meal ||
                  matches(
                    r'morning|hafte|din|subah|minutes? before|फिर|दिन|सुबह',
                  ) ||
                  hasDraft) ||
          (hasDraft &&
              matches(
                r'\b(keep|actually|instead|only|shorter|minutes?|swap)\b',
              ));
      if (meal) {
        tools.add(ReadTool.findMealOptions);
        groups.add('Meals');
      }
      if (plan && !meal && !matches("review the last seven days")) {
        tools.addAll([
          ReadTool.getPlan,
          ReadTool.buildDraft,
          ReadTool.getAvailability,
        ]);
        groups.addAll(['Routine', 'Profile', 'Shelf']);
      }
      if (matches(
        r'check.ins?|my progress|week(ly)? review|how did i do|review the last seven days',
      )) {
        tools.add(ReadTool.getCheckInSummary);
        groups.add('Progress');
      }
      if (topic != null) {
        tools.add(ReadTool.checkIngredient);
      }
      if (records &&
          (care ||
              topic != null ||
              plan ||
              matches(
                r'which of mine|ingredients|recommend|compare with mine|does this fit|wish list|new bottle|purchase|buy',
              ))) {
        tools.addAll([ReadTool.searchOwned, ReadTool.findCandidates]);
        if (matches('compare|cheaper|versus| vs ')) {
          tools.add(ReadTool.compareProducts);
        }
        groups.addAll(['Shelf', 'Profile']);
      }
    }
    final out = LocalIntent._(q, topic, tools, groups, sensitive, live);
    if (!sensitive && !live) {
      if (matches(
                r'\b(serums?|sunscreens?|lotions?|conditioners?)\b|सीरम|शैम्पू',
              ) &&
              matches(
                r'my |mine|recommend|contains?|which|mere|meri|मेरे|मेरी|कौन',
              ) ||
          matches(
            r'compare|which of mine|free of|my shelf|why did this change|kis mein|kaun sa|my products|my bottles|which contains|which lists|which has|मेरे उत्पाद',
          ) ||
          topic != null &&
              matches(
                r'\b(mine|my|contains?|which|serums?|bottles?|mere|free of)\b|मेरे|सीरम',
              )) {
        tools.addAll([ReadTool.searchOwned, ReadTool.findCandidates]);
        groups.addAll(['Shelf', 'Profile']);
      }
      if (matches(r'\b(compare|versus|vs)\b|तुलना|dono')) {
        tools.add(ReadTool.compareProducts);
      }
      if (mentions(q).isNotEmpty) tools.add(ReadTool.checkIngredient);
      if (matches(
            r'body care|water|sleep|activity|habit|skin|hair|morning|banao',
          ) &&
          WeekIntent.asksForPlan(v) &&
          !tools.contains(ReadTool.findMealOptions)) {
        tools.addAll([
          ReadTool.buildDraft,
          ReadTool.getPlan,
          ReadTool.getAvailability,
        ]);
        groups.addAll(['Routine', 'Profile', 'Shelf']);
      }
      if (matches(
        'two|both|earlier|those|them|dono|दोनों|the pair|that bottle|what about it',
      )) {
        final ids = <String>{};
        for (final prev
            in prior.reversed.where((m) => m['role'] == 'user').take(4)) {
          ids.addAll(List<String>.from(prev['named'] ?? []));
          if (ids.length >= 2) break;
        }
        out.previouslyNamed = ids.toList();
      }
    }
    return out;
  }

  bool get planning => tools.contains(ReadTool.buildDraft);
  bool get hypothetical => WeekIntent.hypothetical(question);
  bool get targeted => tools.isNotEmpty;
}

const groupDescriptions = {
  'Routine':
      'Calendar, wash days, locked steps, time limits and existing reminders',
  'Profile': 'Enabled areas, concerns, exclusions, comfort and per-bottle cap',
  'Shelf':
      'Relevant products, reviewed ingredients, directions, prices and stock',
  'Progress': 'Last seven days of check-in and completion counts',
  'Meals':
      'Meal choices, available cooking time, dietary restrictions and exclusions',
};

/// Data that can be displayed as a verified card. Raw labels and journal notes
/// are never forwarded. The model can select a fact, never invent an action.
class LocalResult {
  final lines = <String>[];
  final sources = <int>{};
  final why = <String>[];
  final cited = <String>[];
  final facts = <RowData>[];
  WeekDraft? draft;
  String? problem, marketRole, priceLimit;
  final LocalIntent intent;
  LocalResult(this.intent);
  void fact(ReadTool tool, String summary) {
    if (!intent.tools.contains(tool) || facts.length >= 9) return;
    facts.add({
      'ref': 'F${facts.length + 1}',
      'tool': tool.name,
      'summary': summary,
    });
  }

  String get prompt => jsonEncode(facts);
  RowData? decode(String text) {
    if (text.length > 160) return null;
    try {
      final v = jsonDecode(text);
      if (v is! RowData ||
          v.length != 2 ||
          v['ref'] is! String ||
          v['tool'] is! String) {
        return null;
      }
      return facts
          .where((f) => f['ref'] == v['ref'] && f['tool'] == v['tool'])
          .firstOrNull;
    } catch (_) {
      return null;
    }
  }

  static LocalResult read(
    LocalIntent i,
    Journal j,
    String owner, {
    WeekDraft? previous,
  }) {
    final r = LocalResult(i);
    final q = norm(i.question);
    final userCap = number(
      RegExp(
        r'(?:under|within|up to|budget)\s*(?:of\s*)?(?:₹|inr|rs\.?)?\s*(\d+(?:\.\d+)?)',
      ).firstMatch(q)?[1],
    );
    final personal = number(j.p['budget']);
    final cap = personal == null || userCap != null && userCap < personal
        ? userCap
        : personal;
    if (j.p['currency'] == 'INR' && cap != null) r.priceLimit = fmt(cap);
    if (!i.planning && goalQuestion(q) && i.groups.contains('Routine')) {
      r.lines.add(j.goalProgress());
      return r;
    }
    if (!i.planning &&
        (stockQuestion(q) || newChoice(q)) &&
        i.groups.contains('Shelf')) {
      final ids = namedItems(q, j);
      final role = careRole(q);
      final products = j.products
          .where(
            (x) => ids.isNotEmpty
                ? ids.contains(x['id'])
                : x['state'] == 'Owned' &&
                      (role == null || x['role'] == role) &&
                      (i.ingredient == null ||
                          labelMatch(x, i.ingredient!) == 'Listed'),
          )
          .toList();
      final all = role == null && ids.isEmpty && i.ingredient == null;
      if (all &&
          !RegExp(
            r'which|any|all|stock|refill|running low|my shelf|products',
          ).hasMatch(q)) {
        r.lines.add(
          'Which bottle do you mean? Include the product name and variant.',
        );
        return r;
      }
      products.sort(
        (a, b) =>
            (j.forecast(a)?.days ?? 999).compareTo(j.forecast(b)?.days ?? 999),
      );
      if (products.isEmpty) {
        r.lines.add(
          'No matching bottle. Add its exact name, quantity and amount per use on Shelf.',
        );
      }
      for (final item in products.take(6)) {
        r.cited.add(item['id']);
        r.lines.add('${titleOf(item)} · ${j.bottleStatus(item)}');
        final other = j.alternatives(item, cap: cap).firstOrNull;
        if (other != null) {
          r.lines.add(
            'Another owned ${item["role"]} · ${titleOf(other)} · ${j.p["currency"]} ${fmt(number(other["cost"]))} saved price. Compare the exact label before switching.',
          );
          r.cited.add(other['id']);
          r.why.addAll(j.reasons(other));
        } else if (!all) {
          r.lines.add('No other eligible bottle in this category and budget.');
        }
      }
      if (products.length > 6) {
        r.lines.add(
          'Showing 6 of ${products.length}. Open Shelf for the full list.',
        );
      }
      if (!RegExp(
        r'owned only|no (new |more )?(purchase|spend|buy)|only what i own',
      ).hasMatch(q)) {
        r.lines.add(
          'Check the brand page for the same pack or compare listings. A category match does not establish the same formula.',
        );
        r.marketRole = products.firstOrNull?['role'] ?? role ?? '';
      }
      return r;
    }
    if (i.groups.contains('Shelf') &&
        RegExp(
          r'benefits?|worked for me|working for me|helping me|improv',
        ).hasMatch(q) &&
        !i.planning) {
      final selected = namedItems(q, j);
      if (selected.length == 1) {
        final item = j.product(selected.single)!;
        r.cited.add(item['id']);
        r.lines.add('${titleOf(item)} · ${j.observations(item)}');
        r.lines.add(
          'These are your observations. Other changes may also affect the result.',
        );
        for (final index in productGuides(item)) {
          r.sources.add(index);
          r.lines.add('${library[index].$1} · ${library[index].$2}');
        }
        return r;
      }
      if (selected.length > 1) {
        r.lines.add('Which exact pack would you like to review?');
        return r;
      }
    }
    if (r.resolveEvidence(j)) return r;
    if (i.tools.contains(ReadTool.getCheckInSummary)) {
      final note = progressNote(j);
      r.lines.add(note);
      r.fact(ReadTool.getCheckInSummary, note);
    }
    if (i.tools.contains(ReadTool.findMealOptions)) {
      final saved = rows(j.data['recipes']);
      final meals = (saved.isEmpty ? catalog() : saved)
          .where((m) => eligible(m, j.p))
          .take(3)
          .toList();
      r.lines.addAll(
        meals.map(
          (m) => '${m["name"]} · ${m["minutes"]} min · ${m["ingredients"]}',
        ),
      );
      r.fact(
        ReadTool.findMealOptions,
        '${meals.length} meal options. Check every ingredient and allergen label.',
      );
      if (!i.hypothetical && WeekIntent.asksForPlan(q)) {
        try {
          final slot = q.contains("breakfast")
              ? "Breakfast"
              : q.contains("dinner")
              ? "Dinner"
              : "Lunch";
          final servings =
              int.tryParse(
                RegExp(r'(\d+)\s*servings?').firstMatch(q)?[1] ?? '1',
              ) ??
              1;
          r.draft = WeekDraft.meals(j, owner, slot, servings);
        } on StateError catch (e) {
          r.lines.add(e.message);
        }
      }
      if (meals.isEmpty) {
        r.lines.add(
          'No matching meals. Review your cooking time and exclusions.',
        );
      }
    }
    if (i.planning) {
      try {
        final follow =
            previous?.owner == owner &&
            previous?.base == binding(j) &&
            j.now().isBefore(previous!.until);
        final spec = WeekIntent.interpret(
          i.question,
          j,
          previous: follow ? previous.intent : null,
        );
        final draft = WeekDraft.build(j, owner, spec);
        if (!i.hypothetical) r.draft = draft;
        if (hinglish(q)) {
          r.lines.add(
            'Subah ${spec.limit} minute tak · apne products · koi nayi kharid nahi.',
          );
        }
        if (hindi(q)) {
          r.lines.add('सुबह ${spec.limit} मिनट तक · कोई नई खरीद नहीं।');
        }
        final line =
            '${spec.start} – ${draft.end} · ${spec.limit} min morning limit · 0 new spend.';
        r.lines.add(i.hypothetical ? 'Hypothetical · $line' : line);
        r.fact(ReadTool.getPlan, line);
        r.fact(
          ReadTool.buildDraft,
          '${draft.issues.length} conflicts. ${draft.edits.length} days with changes. No automatic application.',
        );
        r.lines.addAll(draft.issues.take(2));
        r.lines.addAll(draft.notes.take(2));
        r.fact(
          ReadTool.getAvailability,
          '${spec.areas.join(", ")}. ${spec.areas.contains("Hair") ? "Wash dates · ${draft.after.entries.where((e) => e.value.any((s) => s["role"] == "Shampoo")).map((e) => e.key).join(", ")}. " : ""}Timings require approval.',
        );
      } on StateError catch (e) {
        r.problem = e.message;
      } catch (_) {
        r.problem =
            'Check the date, morning limit and reminder times in the editor.';
      }
    }
    if (i.groups.contains('Shelf')) {
      final named = j.products
          .where((p) => titleOf(p).length > 2 && q.contains(norm(titleOf(p))))
          .firstOrNull;
      final role = named?['role'] ?? careRole(q);
      if (!i.planning &&
          (browseRequest(q) ||
              RegExp(
                'buy|shop|wish list|where can i get|purchase',
              ).hasMatch(q)) &&
          !RegExp(
            'owned only|no new|no purchase|only what i own|do not buy|use mine|what i own',
          ).hasMatch(q)) {
        r.marketRole = i.ingredient ?? role ?? '';
      }
      if (browseRequest(q) && !i.planning) {
        if (role == 'Conditioner' &&
            RegExp('frizz|dry hair|fizzy').hasMatch(q)) {
          r.sources.add(15);
          r.lines.add(library[15].$2);
        }
        if (role == 'Moisturiser' && q.contains('dry')) {
          r.sources.add(1);
          r.lines.add(library[1].$2);
        }
      }
      final all = j.products.where(
        (p) =>
            (role == null || p['role'] == role) &&
            (!q.contains('already opened') || p['opened'] != null) &&
            (r.draft == null ||
                r.draft!.intent.areas.contains(roleDept(p['role']))),
      );
      r.lines.addAll(
        purchaseOptions(j, q, role: role, ingredient: i.ingredient),
      );
      final best = j
          .rankOwned(j.today, role: role, ingredient: i.ingredient, budget: cap)
          .where((p) => all.contains(p) && j.blocked(p, j.today) == null)
          .take(3)
          .toList();
      String detail(RowData p) {
        final label = i.ingredient == null
            ? ''
            : ' · ${labelMatch(p, i.ingredient!)}';
        final unit = p['unit'] ?? 'unit';
        return '${titleOf(p)}$label · ${p["state"]} · ${j.p["currency"]} ${fmt(number(p["cost"]))} bottle · ${fmt(unitPrice(p))}/$unit';
      }

      for (final (index, item) in best.indexed) {
        r.lines.add(
          '${index == 0 ? "First choice" : "Alternative"} · ${detail(item)} · Reviewed, directions confirmed, no new spend.',
        );
        r.why.addAll(j.reasons(item));
        r.cited.add(item['id']);
        r.fact(
          ReadTool.searchOwned,
          'P${index + 1} · ${item["role"]} · reviewed · owned · new spend 0${i.ingredient == null ? "" : " · ${i.ingredient} listed"}',
        );
        r.fact(
          ReadTool.compareProducts,
          'P${index + 1} · ${fmt(unitPrice(item))}/${item["unit"]} · ${j.p["currency"]} ${fmt(number(item["cost"]))} per bottle.',
        );
      }
      if (i.tools.contains(ReadTool.compareProducts) && best.length > 1) {
        r.lines.add(comparePrice(best.first, best[1]));
      }
      if (best.isEmpty) {
        r.lines.add(
          'No confirmed match. Check the exact ${role ?? "product"} label and directions. Current prices and availability are unverified.',
        );
      }
      for (final item in all.where((v) => !best.contains(v)).take(5)) {
        final reason =
            j.blocked(item, j.today) ??
            j.fitIssue(item, j.today, budget: cap, ingredient: i.ingredient);
        if (reason == null) continue;
        r.lines.add('${detail(item)} · $reason');
      }
      r.fact(
        ReadTool.findCandidates,
        '${best.length} eligible owned choices shown. Unknowns excluded. No new purchase.',
      );
    }
    return r;
  }
}
