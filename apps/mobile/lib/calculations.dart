import 'domain.dart';
import 'week.dart';
import 'terms.dart';

/// Only accept complete quantities from the current question or the immediately
/// preceding verified calculation. No access to journal, memory or online data.
String? calculate(String prompt, List<RowData> turns) {
  final q = norm(prompt);
  final previous = turns.lastOrNull;
  final prior = previous?['calculation'] == true ? norm(previous!['text']) : '';
  final candidates = [q, if (prior.isNotEmpty) prior];
  final dates = _calendarAnswer(q, prior);
  if (dates != null) return dates;
  final observations = _observationAnswer(q, prior);
  if (observations != null) return observations;
  final labels = _labelAnswer(q, prior);
  if (labels != null) return labels;
  const amount = r'(\d{1,7}(?:\.\d{1,2})?)';
  const currency = r'(?:rupees?|inr|rs\.?|₹)';
  final unit = RegExp(
    '(?:^| )(?:bottle )?([a-z]) (?:costs? )?(?:₹ *)?$amount (?:$currency )?(?:for |per )?$amount *(ml|g)\\b',
  );
  final bundle = RegExp(
    '(?:^| )(two|three|four|[2-9]) (?:new )?(?:bottles|items|products) (?:cost|at) (?:₹ *)?$amount(?: $currency)? each\\b',
  );
  final budget = RegExp(
    '(?:with|budget(?: of)?|under|within) (?:₹ *)?$amount(?: $currency)?(?: available| total|[?. ,!]|\$)',
  );
  final available = RegExp(r'(\d{1,3})\s*(?:mins?|minutes?|मिनट)\b');
  final locked = RegExp(
    r'locked (?:step|task) (?:takes|needs|is) (\d{1,3})\s*(?:mins?|minutes?)\b',
  );
  for (final source in candidates) {
    final follow = source != q;
    final numbers = RegExp(r'\d+(?:\.\d+)?').allMatches(source).length;
    if (follow && RegExp(r'\d').hasMatch(q)) continue;
    if (RegExp(
      r'[$€£]|usd|dollars?|discount|off\b|shipping|tax|(?:-|−)\s*\d',
    ).hasMatch(source)) {
      continue;
    }
    final pair = unit.allMatches(source).toList();
    final price = RegExp(
      r'(?:per (?:ml|g)|unit price|total price|bottle price|cheaper|costs? less)',
    ).hasMatch(q);
    if (price &&
        pair.length == 2 &&
        numbers == 4 &&
        pair.first[1] != pair.last[1] &&
        RegExp(currency).hasMatch(source)) {
      final a = pair.first, b = pair.last;
      if (a[4] != b[4]) {
        return 'The sizes use different units. Check both in ml or both in grams.';
      }
      final left = minorUnits(a[2])!,
          right = minorUnits(b[2])!,
          x = minorUnits(a[3])!,
          y = minorUnits(b[3])!;
      if (x == 0 || y == 0) return 'Check both bottle sizes first.';
      String winner(int aValue, int bValue) => aValue == bValue
          ? 'Tie'
          : (aValue < bValue ? a[1]! : b[1]!).toUpperCase();
      return 'Lower unit price · ${winner(left * y, right * x)}. ${a[1]!.toUpperCase()} ₹${fmt(left / x)}/${a[4]}, ${b[1]!.toUpperCase()} ₹${fmt(right / y)}/${b[4]}.\nLower total price · ${winner(left, right)}. ₹${fmt(left / 100)} vs ₹${fmt(right / 100)}.';
    }
    final pack = bundle.firstMatch(source), cap = budget.firstMatch(source);
    if (pack != null && cap != null && RegExp(currency).hasMatch(source)) {
      final count =
          int.tryParse(pack[1]!) ??
          const {'two': 2, 'three': 3, 'four': 4}[pack[1]]!;
      if (numbers != (int.tryParse(pack[1]!) == null ? 2 : 3)) continue;
      final each = minorUnits(pack[2])!,
          limit = minorUnits(cap[1])!,
          total = each * count;
      if (follow) {
        if (!RegExp(
          r'one (?:new|bottle|i already own)|already own',
        ).hasMatch(q)) {
          continue;
        }
        return 'One new bottle costs ₹${fmt(each / 100)}. An owned bottle adds ₹0 to new spending.';
      }
      return '$count × ₹${fmt(each / 100)} = ₹${fmt(total / 100)}. ${total > limit ? "Over budget by" : "Within budget. Left"} ₹${fmt((total - limit).abs() / 100)}. Owned bottles add ₹0.';
    }
    final step = locked.firstMatch(source);
    if (step != null &&
        numbers == 2 &&
        (!follow || RegExp(r'extra|longer|minute|fit').hasMatch(q))) {
      final time = available.firstMatch(
        source.replaceRange(step.start, step.end, ''),
      );
      if (time == null) continue;
      final required = int.parse(step[1]!), limit = int.parse(time[1]!);
      if (required <= 0 || limit <= 0) return 'Check both durations first.';
      if (RegExp('mere paas|hain|chahiye').hasMatch(source)) {
        return required > limit
            ? 'Nahi, ${required - limit} minute aur chahiye. Locked step ke liye $required minute rakhein.'
            : 'Haan, $required minute ka step $limit minute mein ho jayega.';
      }
      return required > limit
          ? 'The locked step needs $required minutes. Add ${required - limit} minutes or review the step.'
          : 'The locked step fits the $limit minute limit.';
    }
  }
  return null;
}

const _months = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

String? _calendarAnswer(String q, String prior) {
  if (!q.contains('date') ||
      RegExp(
        r'\b(routine|wash|plan|remind|schedule|appointment)\b',
      ).hasMatch(q)) {
    return null;
  }
  final absolute = RegExp(
    '(?:\\b(${dayNames.join("|")}) (?:is |was )?)?\\b(${_months.join("|")}) (\\d{1,2}),? (\\d{4})\\b',
  );
  final match = absolute.firstMatch(q) ?? absolute.firstMatch(prior);
  if (match == null) return null;
  final month = _months.indexOf(match[2]!) + 1;
  final anchor = DateTime.utc(
    int.parse(match[4]!),
    month,
    int.parse(match[3]!),
  );
  if (anchor.month != month ||
      (match[1] != null && dayNames[anchor.weekday - 1] != match[1])) {
    return 'Check that the starting date and weekday agree.';
  }
  final names = RegExp('\\b(${dayNames.join("|")})\\b')
      .allMatches(q.replaceFirst(absolute, ''))
      .map((m) => dayNames.indexOf(m[1]!))
      .toList();
  if (names.isEmpty || absolute.allMatches(q).length > 1) return null;
  DateTime next(int index) =>
      anchor.add(Duration(days: (index + 1 - anchor.weekday) % 7));
  if (absolute.hasMatch(q) &&
      !RegExp(
        r'next week|last week|previous|following|preceding',
      ).hasMatch(q)) {
    return [for (final i in names) '${week[i]} · ${day(next(i))}'].join('\n');
  }
  if (!absolute.hasMatch(q) &&
      names.length == 2 &&
      prior.contains(dayNames[names.first]) &&
      RegExp(r'\b(?:preceding|following)\b').hasMatch(q)) {
    final direction = q.contains('preceding') ? -1 : 1;
    final delta = ((names.last - names.first) * direction) % 7;
    if (delta == 0) return null;
    final target = next(names.first).add(Duration(days: direction * delta));
    return '${week[names.last]} · ${day(target)}. No schedule changed.';
  }
  return null;
}

const _counts = [
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
];
String? _observationAnswer(String q, String prior) {
  final qty = '(\\d{1,3}|${_counts.join("|")})';
  final logged = RegExp('\\b$qty days? (?:logged|recorded|observed)\\b');
  final missing = RegExp(
    '\\b$qty (?:days? )?(?:missing|unlogged|unrecorded)\\b',
  );
  if (!RegExp(r'how many|evidence|infer|assume|what happened').hasMatch(q)) {
    return null;
  }
  final source = logged.hasMatch(q) ? q : prior;
  if (source != q && (!q.contains('missing') || RegExp(r'\d').hasMatch(q))) {
    return null;
  }
  if (logged.allMatches(source).length != 1 ||
      missing.allMatches(source).length != 1) {
    return null;
  }
  int parse(String text) => int.tryParse(text) ?? _counts.indexOf(text);
  final observed = parse(logged.firstMatch(source)![1]!);
  final absent = parse(missing.firstMatch(source)![1]!);
  return '$observed days of evidence · $absent missing. Missing days are unknown. I cannot infer what happened.';
}

String? _labelAnswer(String q, String prior) {
  final statement = RegExp(
    r'(?:^|[.;] )([a-z]) (?:lists|contains) ([a-z0-9, -]{2,100})(?=[.;])',
  );
  final unreadable = RegExp(
    r'(?:^|[.;] )([a-z]) (?:has (?:an? )?)?(?:unreadable|incomplete|missing) (?:label|text)(?=[.;])',
  );
  final source = statement.hasMatch(q) ? q : prior;
  final product = statement.firstMatch(source);
  final unknown = unreadable.firstMatch(source);
  if (product == null ||
      unknown == null ||
      product[1] == unknown[1] ||
      statement.allMatches(source).length != 1 ||
      unreadable.allMatches(source).length != 1) {
    return null;
  }
  if (source != q &&
      (!RegExp(r'certain|none|free of|sure').hasMatch(q) ||
          !RegExp('\\b${unknown[1]}\\b').hasMatch(q))) {
    return null;
  }
  final terms = mentions(source, suggest: false);
  if (terms.length != 1 || !labelNames(product[2]!).contains(terms.single)) {
    return null;
  }
  return 'From the labels you described · ${product[1]!.toUpperCase()} lists ${terms.single}. ${unknown[1]!.toUpperCase()} is unknown. Check the complete label before assuming absence.';
}
