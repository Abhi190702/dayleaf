part of 'domain.dart';

class BottleForecast {
  final int days, observations, span;
  final String runsOut, reorder;
  const BottleForecast(
    this.days,
    this.observations,
    this.span,
    this.runsOut,
    this.reorder,
  );
  String get description =>
      'About $days days left · around $runsOut. Check a refill by $reorder. Based on $observations uses over $span days.';
}

const goalTags = [
  'Dry skin',
  'Dry hair',
  'Frizz',
  'Dry body skin',
  'Sensitive skin',
  'Scalp comfort',
  'Sun protection',
];
const goalRoles = <String, List<String>>{
  'Dry skin': ['Moisturiser', 'Cleanser'],
  'Dry hair': ['Conditioner', 'Shampoo'],
  'Frizz': ['Conditioner', 'Styling'],
  'Dry body skin': ['Lotion', 'Body wash'],
  'Sensitive skin': ['Moisturiser', 'Cleanser'],
  'Scalp comfort': ['Shampoo'],
  'Sun protection': ['Sunscreen'],
};

extension BottleTracker on Journal {
  Set<String> get careFocus => {
    if (p['skin'] == 'Dry' || (p['skinConcerns'] ?? []).contains('Dryness'))
      'Dry skin',
    if ((p['skinConcerns'] ?? []).contains('Sensitivity')) 'Sensitive skin',
    if ((p['hairConcerns'] ?? []).contains('Dryness')) 'Dry hair',
    if ((p['hairConcerns'] ?? []).contains('Frizz')) 'Frizz',
    if ((p['bodyConcerns'] ?? []).contains('Dryness')) 'Dry body skin',
    if ((p['careFocus'] is List))
      ...(p['careFocus'] as List).whereType<String>().where(goalTags.contains),
  }..removeAll(p['mutedFocus'] is List ? p['mutedFocus'] : []);
  List<String> goalFit(RowData item) => [
    for (final g in careFocus)
      if ((item['benefits'] ?? []).contains(g) &&
          goalRoles[g]!.contains(item['role']))
        g,
  ];

  BottleForecast? forecast(RowData item) {
    if (item['state'] != 'Owned' ||
        item['careHold'] == true ||
        item['reaction'] != null ||
        item['hold'] != null) {
      return null;
    }
    final leftNow = left(item);
    if (leftNow == null || leftNow <= 0) return null;
    final events = uses(item['id']);
    if (events.any((e) => (number(e['dose']) ?? 0) <= 0)) return null;
    final start = day(offset(now(), -27));
    final recent = events
        .where(
          (e) =>
              e['date'].compareTo(start) >= 0 &&
              e['date'].compareTo(today) <= 0,
        )
        .toList();
    if (recent.length < 3 || recent.map((e) => e['date']).toSet().length < 3) {
      return null;
    }
    final last = DateTime.parse(recent.last['date']);
    if (apart(now(), last) > 7) return null;
    final span = events.first['date'].compareTo(start) < 0
        ? 28
        : apart(now(), DateTime.parse(recent.first['date'])) + 1;
    final total = recent.fold<num>(0, (n, e) => n + number(e['dose'])!);
    final length = leftNow * span / total;
    if (!length.isFinite || length > 730) return null;
    final days = length.ceil();
    final until = day(offset(now(), days));
    if ((limit(item) ?? '9999').compareTo(today) <= 0) return null;
    final lead = (int.tryParse('${item['lead']}') ?? 7).clamp(1, 28).toInt();
    return BottleForecast(
      days,
      recent.length,
      span,
      until,
      day(offset(now(), max(0, days - lead))),
    );
  }

  bool refillDue(RowData item) =>
      item['state'] == 'Owned' &&
      (item['refill'] == true ||
          (left(item) ?? double.infinity) <= (number(item['low']) ?? 0) ||
          forecast(item)?.reorder == today ||
          (limit(item) ?? '9999').compareTo(day(offset(now(), 14))) <= 0);

  String bottleStatus(RowData item) {
    final amount = left(item), count = uses(item['id']).length;
    final heading =
        '$count logged uses · ${amount == null ? "amount unknown" : "${fmt(amount)} ${item['unit']} left"}';
    if (item['state'] != 'Owned') return '$heading · ${item["state"]}';
    if (amount == 0) return '$heading · Empty';
    final date = limit(item);
    if (date != null && date.compareTo(today) <= 0) {
      return '$heading · Past date limit';
    }
    if (item['careHold'] == true ||
        item['reaction'] != null ||
        item['hold'] != null) {
      return '$heading · Review discomfort before choosing a replacement.';
    }
    final f = forecast(item);
    if (f == null) {
      return '$heading. Add starting quantity and measured uses on at least three recent days. Estimates need amounts for every use.';
    }
    if (date != null && date.compareTo(f.runsOut) <= 0) {
      return '$heading. Check the date limit on $date before projected depletion.';
    }
    return '$heading. ${f.description}';
  }

  List<RowData> alternatives(RowData item, {num? cap}) =>
      item['role'] == 'Other'
      ? []
      : rankOwned(today, role: item['role'], budget: cap ?? number(p['budget']))
            .where(
              (r) =>
                  r['id'] != item['id'] &&
                  (r['definition'] ?? r['id']) !=
                      (item['definition'] ?? item['id']) &&
                  norm(titleOf(r)) != norm(titleOf(item)) &&
                  !['Too heavy', 'Too expensive'].contains(r['experience']) &&
                  !matchesFor(r).any((x) => x.row['kind'] == 'Avoid texture'),
            )
            .toList();

  String observations(RowData item) {
    final samples = rows(item['outcomeLog'] ?? []);
    if (samples.isEmpty) return 'No benefit check-ins yet.';
    return [
      for (final g in samples.map((s) => s['goal']).toSet())
        '$g · ${samples.where((s) => s['goal'] == g && s['value'] == 'Better').length} better out of ${samples.where((s) => s['goal'] == g).length} check-ins · latest ${samples.lastWhere((s) => s['goal'] == g)['value']}',
    ].join('\n');
  }

  String goalProgress() {
    final days = {for (var d = 0; d < 7; d++) day(offset(now(), -d))};
    final lines = <String>[];
    for (final area in enabled) {
      int planned = 0, done = 0;
      for (final date in days) {
        for (final step in scheduled(date).where((r) => r['dept'] == area)) {
          planned++;
          if (events['$date/${step["id"]}']?['status'] == 'Done') done++;
        }
      }
      if (planned > 0) {
        lines.add('$area · $done of $planned scheduled steps done');
      }
    }
    return [
      if (p['goals'] != null) 'This week · ${p['goals']}',
      if (careFocus.isNotEmpty) careFocus.join(' · '),
      if (lines.isNotEmpty)
        'Last 7 days'
      else
        'No scheduled steps in the last week.',
      ...lines,
      for (final area in enabled)
        if (scheduled(today)
                .where(
                  (s) =>
                      s['dept'] == area &&
                      !events.containsKey('$today/${s["id"]}'),
                )
                .firstOrNull
            case final next?)
          '$area next · ${next["name"]} · ${next["slot"]}',
    ].join('\n');
  }
}
