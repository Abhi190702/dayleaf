part of 'local_tools.dart';

String? ingredientTopic(String question, List<RowData> prior) {
  final current = mentions(question);
  if (current.isNotEmpty) return current.length == 1 ? current.single : null;
  final v = norm(question);
  final literal = RegExp(
    r'\b(?:contains?|lists?|includes?)\s+([a-z][a-z -]{1,46})[?.!]*$',
  ).firstMatch(v)?[1];
  if (literal != null &&
      !['it', 'this', 'that', 'them', 'any', 'both'].contains(literal)) {
    return literal;
  }
  if (!RegExp(r'\b(it|this|that|isme|usme|yeh)\b|इसमें|इसका|वह').hasMatch(v)) {
    return null;
  }
  final last = prior.where((m) => m['role'] == 'user').lastOrNull;
  if (last == null) return null;
  final names = mentions(last['text'] ?? '');
  return names.length == 1 ? names.single : last['topic'];
}

bool hindi(String text) => RegExp('[ऀ-ॿ]').hasMatch(text);
bool hinglish(String text) => RegExp(
  r'\b(mere|mera|meri|hindi|hinglish|banao|kaun|kya|hain|batao)\b',
).hasMatch(norm(text));
List<String> namedItems(String question, Journal j) {
  final v = ' ${lexical(question)} ';
  final found = <String>[];
  for (final item in j.products) {
    final name = lexical(item['name']);
    if (name.isEmpty) continue;
    final exact = v.contains(' ${lexical(titleOf(item))} ');
    final explicit = RegExp(
      r'\b(compare|versus|vs|and|bottle|product|about|aur|with|is)\b',
    ).hasMatch(v);
    if (exact && (name.length > 1 || explicit) ||
        (explicit || name.length > 2) && v.contains(' $name ')) {
      found.add(item['id']);
    }
  }
  return found;
}

extension Evidence on LocalResult {
  List<RowData>? decodeSet(String text) {
    if (text.length > 320) return null;
    try {
      final v = jsonDecode(text);
      if (v is! RowData ||
          v.length != 1 ||
          v['facts'] is! List ||
          v['facts'].length < 1 ||
          v['facts'].length > 3) {
        return null;
      }
      final ids = List<String>.from(v['facts']);
      final verified = ids
          .map((id) => facts.singleWhere((f) => f['ref'] == id))
          .toList();
      return ids.toSet().length == ids.length ? verified : null;
    } catch (_) {
      return null;
    }
  }

  bool resolveEvidence(Journal j) {
    final i = intent, q = norm(i.question);
    final topics = mentions(q);
    final personal = i.groups.contains('Shelf');
    if (topics.length > 1 && !personal) {
      lines.add(
        'Which ingredient should I check first? ${topics.join(" or ")}',
      );
      return true;
    }
    if (i.ingredient != null) {
      final name = i.ingredient!;
      final index = ingredientIds[name];
      final source = name == 'azelaic acid'
          ? 14
          : name == 'ascorbic acid'
          ? 13
          : name == 'niacinamide'
          ? 0
          : name == 'retinol'
          ? 6
          : index != null
          ? 12
          : null;
      if (suggestions.keys.any((k) => lexical(q).split(' ').contains(k))) {
        lines.add('Did you mean $name? Check the spelling on the label.');
      }
      if (source != null) {
        sources.add(source);
        if (index != null) why.add('EU 2025/1175 · $name · entry $index');
        if (index != null) sources.add(12);
        if (!personal || i.planning) {
          lines.add('$name · ${library[source].$2}');
          if (q.contains('for me')) {
            lines.add(
              'A name alone cannot tell me how your skin will respond. Check the formula and prior reactions.',
            );
          }
        }
        fact(ReadTool.checkIngredient, '$name · ${library[source].$2}');
      } else {
        lines.add(
          'No verified guide for $name. I can check the exact wording on reviewed labels.',
        );
      }
    }
    if (!personal || i.planning) return false;
    final found = namedItems(i.question, j);
    final ids = found.isNotEmpty ? found : i.previouslyNamed;
    final compare = i.tools.contains(ReadTool.compareProducts);
    final role =
        roles.where((v) => q.contains(norm(v))).firstOrNull ??
        (q.contains('सीरम') ? 'Serum' : null);
    final listCheck =
        !compare &&
        (i.ingredient != null || topics.isNotEmpty) &&
        RegExp(
          r'which|contains?|lists?|has it|free of|mine|कौन|सीरम|isme|kaun',
        ).hasMatch(q) &&
        !RegExp(r'should|recommend|use |best|choose|buy').hasMatch(q);
    if (compare &&
        (ids.isNotEmpty ||
            RegExp(
              'both|two|earlier|those|these|them|pair|dono',
            ).hasMatch(q))) {
      if (ids.length != 2 || ids.any((id) => j.product(id) == null)) {
        lines.add('Which two exact bottles do you mean? Include the variant.');
        return true;
      }
      final pair = ids.map((id) => j.product(id)!).toList();
      for (final item in pair) {
        final reason = j.fitIssue(item, j.today, budget: number(j.p['budget']));
        lines.add(
          '${titleOf(item)} · ${reason ?? "Reviewed"} · saved ${j.p["currency"]} ${fmt(number(item["cost"]))} · ${fmt(unitPrice(item))}/${item["unit"] ?? "unit"}',
        );
        cited.add(item['id']);
      }
      lines.add(comparePrice(pair.first, pair.last));
      return true;
    }
    if (listCheck) {
      final needles = topics.isEmpty ? [i.ingredient!] : topics;
      final all = j.products
          .where(
            (p) =>
                (ids.isEmpty || ids.contains(p['id'])) &&
                (role == null || p['role'] == role),
          )
          .toList();
      if (all.isEmpty) {
        lines.add(
          hindi(q)
              ? 'इस श्रेणी में कोई उत्पाद नहीं मिला।'
              : 'No matching bottles on your shelf. Add the exact product and confirm its label.',
        );
        return true;
      }
      for (final needle in needles) {
        final matches = all
            .where((p) => labelMatch(p, needle) == 'Listed')
            .toList();
        lines.add(
          hindi(q)
              ? '$needle · ${matches.length} लेबल पर मिला'
              : hinglish(q)
              ? '$needle · ${matches.length} labels par mila'
              : '$needle · ${matches.length} of ${all.length} labels list it.',
        );
        for (final p in [
          ...matches,
          ...all.where((p) => !matches.contains(p)),
        ]) {
          final state = labelStatus(p, needle);
          final shown = hindi(q)
              ? (state == 'Listed'
                    ? 'सूची में है'
                    : state.startsWith('Not')
                    ? 'इस लेबल पर नहीं मिला'
                    : 'सटीक लेबल जाँचें')
              : state;
          lines.add('${titleOf(p)} · $shown · ${p["state"]}');
          cited.add(p['id']);
          why.add(
            '${titleOf(p)} · ${p["source"] ?? "Your label"} · ${p["updated"] ?? "date unknown"}',
          );
        }
      }
      lines.add(
        hindi(q)
            ? 'अधूरे लेबल से अनुपस्थिति की पुष्टि नहीं होती।'
            : 'Check the exact label. An incomplete list cannot establish absence or suitability.',
      );
      return true;
    }
    if (i.ingredient == null &&
        RegExp(
          'which contains|which of mine|which has it|free of',
        ).hasMatch(q)) {
      lines.add('Which ingredient do you want me to check?');
      return true;
    }
    return false;
  }
}
