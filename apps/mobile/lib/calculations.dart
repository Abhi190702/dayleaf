import 'domain.dart';
import 'week.dart';

/// Only accept complete quantities from the current question or the immediately
/// preceding verified calculation. No access to journal, memory or online data.
String? calculate(String prompt, List<RowData> turns) {
  final q = norm(prompt);
  final previous = turns.lastOrNull;
  final prior = previous?['calculation'] == true ? norm(previous!['text']) : '';
  final candidates = [q, if (prior.isNotEmpty) prior];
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
