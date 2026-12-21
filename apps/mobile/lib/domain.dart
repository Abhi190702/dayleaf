import 'dart:convert';
import 'dart:math';
import 'terms.dart';
part 'memory.dart';
part 'bottle_tracker.dart';

typedef RowData = Map<String, dynamic>;
String id() =>
    base64Url.encode(List<int>.generate(12, (_) => _rng.nextInt(256)));
final _rng = Random.secure();
String day(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime offset(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
int apart(DateTime a, DateTime b) => DateTime.utc(
  a.year,
  a.month,
  a.day,
).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
RowData copy(RowData v) => jsonDecode(jsonEncode(v));
List<RowData> rows(dynamic v) => List<RowData>.from(v ?? []);
num? number(dynamic v) =>
    num.tryParse('$v')?.isFinite == true ? num.parse('$v') : null;
String fmt(num? n) => n == null
    ? 'Unknown'
    : n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
const modules = [
  'Skin',
  'Hair',
  'Body',
  'Food',
  'Water',
  'Sleep',
  'Activity',
  'Habits',
];
const week = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const periods = ['Morning', 'Midday', 'Evening'];
const roles = [
  'Cleanser',
  'Moisturiser',
  'Sunscreen',
  'Serum',
  'Shampoo',
  'Conditioner',
  'Styling',
  'Body wash',
  'Lotion',
  'Other',
];
String roleDept(String r) => roles.take(4).contains(r)
    ? 'Skin'
    : roles.skip(4).take(3).contains(r)
    ? 'Hair'
    : 'Body';
RowData fresh() => {
  'schema': 1,
  'profile': <String, dynamic>{
    'modules': [],
    'Morning': '5',
    'Evening': '5',
    'Midday': '5',
    'currency': 'INR',
    'days': [...week],
    'wash': ['Wed', 'Sun'],
  },
  'products': [],
  'plans': [],
  'events': <String, dynamic>{},
  'logs': [],
  'meals': <String, dynamic>{},
  'recipes': [],
  'threads': [],
  'preferences': [],
};
String norm(String s) => s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
String alias(String s) => canonical(s);
Set<String> tokens(dynamic s) => labelNames(s?.toString() ?? '');
String labelMatch(RowData item, String needle) {
  if (item['differentFormula'] == true) return 'Different formulation';
  if (item['reviewed'] != true || item['incomplete'] == true) {
    return 'Unknown label';
  }
  final names = labelNames(item['label'] ?? '');
  if (names.isEmpty) return 'Unknown label';
  final n = alias(needle);
  if (n.isEmpty) return 'Check wording';
  if (names.contains(n)) return 'Listed';
  if (names.any(
    (v) =>
        v.contains(n) ||
        nearName(v, n) ||
        v.split(' ').any((s) => nearName(s, n)) ||
        (n == 'fragrance' && RegExp('parfum|perfume').hasMatch(v)),
  )) {
    return 'Check wording';
  }
  return 'Absent from reviewed label';
}

String labelStatus(RowData item, String s) => switch (labelMatch(item, s)) {
  'Unknown label' => 'Unknown label · Unknown or incomplete label',
  'Absent from reviewed label' => 'Not listed on this reviewed label',
  'Check wording' => 'Unclear wording',
  final x => x,
};
String? pao(RowData r) {
  final d = DateTime.tryParse(r['opened'] ?? '');
  final m = int.tryParse(r['months'] ?? '');
  if (d == null || m == null || m <= 0) return null;
  return day(
    DateTime(
      d.year,
      d.month + m,
      min(d.day, DateTime(d.year, d.month + m + 1, 0).day),
    ),
  );
}

String? limit(RowData r) => ([
  r['expiry'],
  pao(r),
].whereType<String>().where((e) => e.isNotEmpty).toList()..sort()).firstOrNull;
num? unitPrice(RowData r) {
  final n = number(r['size']);
  final c = number(r['cost']);
  return n != null && n > 0 && c != null ? c / n : null;
}

String comparePrice(RowData a, RowData b) {
  if (a['unit'] == null || a['unit'] != b['unit']) {
    return 'Different units · compare bottle prices only';
  }
  final x = unitPrice(a), y = unitPrice(b);
  if (x == null || y == null) return 'Add both sizes and prices to compare';
  if (x == y) return 'Same price per ${a["unit"]}';
  return '${titleOf(x < y ? a : b)} costs less per ${a["unit"]}';
}

String titleOf(RowData r) => [
  r['brand'],
  r['name'],
  r['variant'],
].whereType<String>().where((e) => e.isNotEmpty).join(' ');

Set<String> reminderTimes(Journal j) {
  final result = <String>{};
  final alerts = List<String>.from(j.data['alerts'] ?? []);
  void add(DateTime d, int h, [int m = 0]) {
    if (h >= 7 &&
        h < 22 &&
        DateTime(d.year, d.month, d.day, h, m).isAfter(j.now())) {
      result.add('${d.year}:${d.month}:${d.day}:$h:$m');
    }
  }

  final refills = <String>{};
  if (alerts.contains('Refill & expiry')) {
    for (final item in j.products) {
      if (!j.enabled.contains(roleDept(item['role']))) continue;
      final date = j.forecast(item)?.reorder;
      if (date != null) refills.add(date);
    }
  }
  for (var i = 0; i < 28; i++) {
    final d = offset(j.now(), i), date = day(d);
    for (final step in j.scheduled(date)) {
      final event = j.events['$date/${step["id"]}'];
      if (event?['status'] == 'Snooze') {
        final at = DateTime.parse(event['target']);
        add(at, at.hour, at.minute);
        continue;
      }
      if (event != null) continue;
      final h =
          int.tryParse(j.data['hour${step["slot"]}'] ?? '') ??
          [8, 13, 20][periods.indexOf(step['slot'])];
      final time = step['at'];
      if (time is String &&
          RegExp(r'^(0[7-9]|1[0-9]|2[01]):[0-5][0-9]$').hasMatch(time)) {
        add(d, int.parse(time.substring(0, 2)), int.parse(time.substring(3)));
      } else {
        add(d, h);
      }
    }
    if (alerts.contains('Check-in') &&
        j.enabled.isNotEmpty &&
        !j.logs.any((e) => e['date'] == date)) {
      add(d, 20);
    }
    if (alerts.contains('Hydration') && j.enabled.contains('Water')) add(d, 14);
    if (alerts.contains('Meals') && j.enabled.contains('Food')) {
      for (final slot in {'Breakfast': 8, 'Lunch': 13, 'Dinner': 19}.entries) {
        if (j.data['meals']['$date ${slot.key}'] != null) add(d, slot.value);
      }
    }
    if (refills.contains(date) ||
        alerts.contains('Refill & expiry') &&
            j.products.any(
              (r) =>
                  r['state'] == 'Owned' &&
                  j.enabled.contains(roleDept(r['role'])) &&
                  ((i % 7 == 0 &&
                          (j.left(r) ?? 1e10) <= (number(r['low']) ?? 0)) ||
                      limit(r) == day(offset(d, 7)) ||
                      limit(r) == date),
            )) {
      add(d, 18);
    }
  }
  return result;
}

class Journal {
  Journal(this.data, {DateTime Function()? clock})
    : now = clock ?? DateTime.now;
  bool suppressPreferences = false;
  RowData data;
  final DateTime Function() now;
  RowData get p => data['profile'];
  String get today => day(now());
  List<String> get enabled => List<String>.from(p['modules']);
  List<RowData> get products => rows(data['products']);
  List<RowData> get plans => rows(data['plans']);
  List<RowData> get logs => rows(data['logs']);
  RowData get events => data['events'];
  RowData? product(dynamic key) =>
      products.where((r) => r['id'] == key).firstOrNull;
  List<RowData> uses(String key) => rows(
    events.values
        .where((r) => r['item'] == key && r['status'] == 'Done')
        .toList(),
  )..sort((a, b) => a['date'].compareTo(b['date']));
  num? left(RowData r) {
    final start = number(r['initial']) ?? number(r['size']);
    return start == null
        ? null
        : max(
            0,
            start -
                uses(
                  r['id'],
                ).fold<num>(0, (n, e) => n + (number(e['dose']) ?? 0)),
          );
  }

  String? blocked(RowData r, String date, {bool suggest = true}) {
    if (products.any(
      (other) =>
          other['id'] != r['id'] &&
          (other['careHold'] == true ||
              other['state'] == 'Avoid' ||
              other['reaction'] != null ||
              other['hold'] != null) &&
          ((r['definition'] != null &&
                  r['definition'] == other['definition']) ||
              norm(titleOf(r)) == norm(titleOf(other))),
    )) {
      return 'Check a previous reaction or avoidance on this product';
    }
    if (r['hold'] != null || r['careHold'] == true) {
      return 'Held after discomfort · review first';
    }
    if (r['reaction'] != null) return 'Reaction recorded · keep paused';
    if (r['state'] != 'Owned') return r['state'] ?? 'Unavailable';
    if (r['incomplete'] == true || r['differentFormula'] == true) {
      return 'Check exact label and formulation';
    }
    if (left(r) == 0) return 'Empty';
    if ((limit(r) ?? '9999').compareTo(date) <= 0) {
      return 'At or past date limit';
    }
    final avoid = {
      ...tokens(p['allergies'] ?? ''),
      ...tokens(p['avoid'] ?? ''),
    };
    for (final a in avoid) {
      final match = labelMatch(r, a);
      if (match == 'Listed' ||
          match == 'Check wording' ||
          norm(r['label'] ?? '').contains(a)) {
        return 'Review conflict · $a';
      }
    }
    if (r['reviewed'] != true || (r['label'] ?? '').trim().isEmpty) {
      return 'Label needs review';
    }
    if (suggest && r['cleared'] != true) {
      return 'Confirm directions and frequency';
    }
    return suggest ? priceIssue(r, number(p['budget'])) : null;
  }

  String? fitIssue(RowData r, String date, {String? ingredient, num? budget}) {
    final issue = blocked(r, date, suggest: false);
    if (issue != null) return issue;
    if (r['cleared'] != true) return 'Check directions and frequency';
    if (logs.any(
      (l) =>
          l['dept'] == roleDept(r['role'] ?? 'Other') &&
          (l['item'] == null || l['item'] == r['id']) &&
          l['comfort'] == 'Uncomfortable' &&
          l['date'].compareTo(day(offset(now(), -7))) >= 0,
    )) {
      return 'Review recent discomfort';
    }
    if (ingredient != null && ingredient.trim().isNotEmpty) {
      final result = labelMatch(r, ingredient);
      if (result != 'Listed') return result;
    }
    return priceIssue(r, budget);
  }

  String? priceIssue(RowData r, num? budget) {
    if (budget == null) return null;
    final cost = number(r['cost']);
    if (cost == null) return 'Price missing · budget unconfirmed';
    return cost > budget ? 'Over budget' : null;
  }

  List<RowData> rankOwned(
    String date, {
    String? role,
    String? ingredient,
    num? budget,
  }) {
    final list = products
        .where(
          (r) =>
              (role == null || r['role'] == role) &&
              fitIssue(r, date, budget: budget, ingredient: ingredient) == null,
        )
        .toList();
    final linked = plan(
      date,
    ).where((s) => s['paused'] != true).map((s) => s['item']).toSet();
    // Safety precedes preferences, feedback, routine continuity and opened stock.
    int priority(RowData r) =>
        priorityFor(r) +
        min(2, goalFit(r).length) * 6 +
        (linked.contains(r['id']) ? 4 : 0) +
        (r['feedback'] == 'Keep' ? 2 : 0) +
        (r['opened'] != null ? 1 : 0);
    list.sort((a, b) {
      final fit = priority(b).compareTo(priority(a));
      if (fit != 0) return fit;
      final price = (number(a['cost']) ?? double.infinity).compareTo(
        number(b['cost']) ?? double.infinity,
      );
      if (price != 0) return price;
      final name = titleOf(a).compareTo(titleOf(b));
      return name != 0
          ? name
          : a['id'].toString().compareTo(b['id'].toString());
    });
    return list;
  }

  List<RowData> choices(String role, String date) =>
      rankOwned(date, role: role, budget: number(p['budget']));
  String get revision => plans.lastOrNull?['id'] ?? 'empty';
  List<RowData> plan(String date) => rows(
    plans
        .where((r) => r['from'].compareTo(date) <= 0)
        .fold<RowData?>(
          null,
          (latest, r) =>
              latest == null || r['from'].compareTo(latest['from']) >= 0
              ? r
              : latest,
        )?['steps'],
  );
  void approve(List<RowData> steps, String from, {String? base}) {
    if (base != null && base != revision) {
      throw StateError('The plan changed. Review it again.');
    }
    if (from.compareTo(today) < 0) {
      throw StateError('Past plans are read only.');
    }
    if (steps.map((s) => s['id']).toSet().length != steps.length) {
      throw StateError('Duplicate step.');
    }
    for (final s in steps) {
      if (s['item'] == null || s['paused'] == true) continue;
      final r = product(s['item']);
      if (r == null || blocked(r, from, suggest: false) != null) {
        throw StateError('Review the product for ${s["name"]}.');
      }
    }
    data['plans'].add({
      'id': id(),
      'from': from,
      'at': now().toIso8601String(),
      'rule': 1,
      'steps': steps.map(copy).toList(),
    });
  }

  bool due(RowData s, String date) {
    if (!enabled.contains(s['dept']) ||
        s['paused'] == true ||
        date.compareTo(s['start'] ?? '') < 0 ||
        date.compareTo(s['end'] ?? '9999') > 0) {
      return false;
    }
    final d = DateTime.parse(date);
    if (s['mode'] == 'Once') return date == s['start'];
    if (s['mode'] == 'Interval' || s['mode'] == 'After completion') {
      final n = int.tryParse(s['interval'] ?? '') ?? 1;
      if (s['mode'] == 'Interval') {
        return apart(d, DateTime.parse(s['start'])) % max(1, n) == 0;
      }
      final dates =
          events.values
              .where(
                (e) =>
                    e['step'] == s['id'] &&
                    e['date'].compareTo(date) < 0 &&
                    e['status'] == 'Done',
              )
              .map((e) => e['date'] as String)
              .toList()
            ..sort();
      return dates.isEmpty || apart(d, DateTime.parse(dates.last)) >= n;
    }
    return (s['days'] ?? week).contains(week[d.weekday - 1]);
  }

  List<RowData> scheduled(String date) {
    final result = plan(date).where((s) => due(s, date)).toList();
    final RowData calendar = data['calendar']?[date] ?? <String, dynamic>{};
    for (final change in calendar.entries) {
      result.removeWhere((s) => s['id'] == change.key);
      final RowData? s = change.value;
      if (s != null && enabled.contains(s['dept']) && s['paused'] != true) {
        result.add(s);
      }
    }
    for (final e in events.values) {
      if (e['status'] == 'Moved' &&
          e['target'] == date &&
          enabled.contains(e['snapshot']['dept'])) {
        result.add({
          ...e['snapshot'] as RowData,
          'id': 'moved-${e["date"]}-${e["step"]}',
        });
      }
    }
    if (date.compareTo(today) >= 0) {
      for (int i = 0; i < result.length; i++) {
        final current = product(result[i]['item']);
        if (current != null &&
            !events.containsKey('$date/${result[i]["id"]}')) {
          result[i] = {...result[i], 'bottle': titleOf(current)};
        }
      }
    }
    return result;
  }

  List<RowData> propose({int? cap, String? start, bool occurrence = false}) {
    final from = start ?? today;
    final old = plan(from);
    final steps = old
        .where(
          (s) =>
              s['locked'] == true || s['custom'] == true || s['paused'] == true,
        )
        .map(copy)
        .toList();
    final depts = <String>{
      ...List<String>.from(p['priorities'] ?? []),
      ...enabled,
    }.where(enabled.contains);
    final recent = logs
        .where(
          (l) =>
              l['date'].compareTo(day(offset(now(), -7))) >= 0 &&
              l['comfort'] == 'Uncomfortable',
        )
        .map((l) => l['dept'])
        .toSet();
    void add(
      String dept,
      String name,
      int minutes,
      String slot, {
      String? role,
      bool wash = false,
    }) {
      final intended = wash ? p['wash'] : p['days'];
      var used = 0;
      for (int i = 0; i < (occurrence ? 1 : 28); i++) {
        final d = offset(DateTime.parse(from), i);
        if (!intended.contains(week[d.weekday - 1])) continue;
        used = max(
          used,
          steps
              .where((s) => s['slot'] == slot && due(s, day(d)))
              .fold<int>(0, (n, s) => n + int.parse(s['minutes'])),
        );
      }
      if (used + minutes > (cap ?? int.tryParse(p[slot] ?? '') ?? 5) ||
          steps.any(
            (s) => s['dept'] == dept && s['name'] == name && s['slot'] == slot,
          )) {
        return;
      }
      final item = role == null || recent.contains(dept)
          ? null
          : choices(
              role,
              from,
            ).where((r) => r['slot'] == null || r['slot'] == slot).firstOrNull;
      final previous = old
          .where(
            (s) => s['dept'] == dept && s['name'] == name && s['slot'] == slot,
          )
          .firstOrNull;
      final days = wash ? p['wash'] : p['days'];
      if (days.isEmpty) return;
      steps.add({
        'name': name,
        'id': previous?['id'] ?? id(),
        'slot': slot,
        'minutes': '$minutes',
        'dept': dept,
        'start': from,
        'role': ?role,
        'mode': wash ? 'Wash days' : 'Weekdays',
        'days': [...days],
        'item': item?['id'],
        'bottle': item == null ? null : titleOf(item),
        'reason':
            '$dept · $minutes min within your $slot time. ${recent.contains(dept)
                ? "Review recent discomfort before choosing a product."
                : item != null
                ? "Owned $role with reviewed label. Follow printed directions."
                : role == null
                ? "Based on your chosen habits."
                : "No confirmed $role for this time. Use your existing routine or skip."}',
      });
    }

    for (final d in depts) {
      switch (d) {
        case 'Skin':
          add(d, 'Gentle cleanse', 2, 'Morning', role: 'Cleanser');
          add(d, 'Moisturise', 1, 'Morning', role: 'Moisturiser');
          add(d, 'Check sun protection', 1, 'Morning', role: 'Sunscreen');
          add(d, 'Evening cleanse', 2, 'Evening', role: 'Cleanser');
          if ((p['skinConcerns'] ?? []).contains('Dryness')) {
            add(d, 'Moisturise', 1, 'Evening', role: 'Moisturiser');
          }
        case 'Hair':
          add(d, 'Wash scalp', 3, 'Evening', role: 'Shampoo', wash: true);
          add(
            d,
            'Condition lengths',
            2,
            'Evening',
            role: 'Conditioner',
            wash: true,
          );
          add(d, 'Check scalp comfort', 1, 'Morning');
        case 'Body':
          add(d, '${p["area"] ?? "Body"} care', 2, 'Evening', role: 'Lotion');
        case 'Food':
          add(d, 'Plan lunch', 2, 'Midday');
        case 'Water':
          add(d, 'Refill water bottle', 1, 'Midday');
        case 'Sleep':
          add(d, 'Wind down', 2, 'Evening');
        case 'Activity':
          add(d, 'Movement break', 2, 'Midday');
        default:
          add(
            d,
            d == 'Habits' ? p['habit'] ?? 'Take a moment' : d,
            1,
            'Morning',
          );
      }
    }
    return steps;
  }

  void record(
    RowData s,
    String date,
    String status, {
    String? target,
    num? amount,
    bool manual = false,
  }) {
    final key = '$date/${s["id"]}';
    if (events[key]?['status'] == status) return;
    final item = product(s['item']);
    if (status == 'Done' &&
        s['item'] != null &&
        (item == null ||
            item['state'] != 'Owned' ||
            left(item) == 0 ||
            (!manual && blocked(item, date, suggest: false) != null))) {
      throw StateError('Check availability, expiry and label first.');
    }
    final dose = amount ?? number(item?['dose']);
    if (dose != null && dose <= 0) throw StateError('Enter a positive amount.');
    final remaining = item == null ? null : left(item);
    if (status == 'Done' &&
        remaining != null &&
        dose != null &&
        dose > remaining) {
      throw StateError('Only ${fmt(remaining)} left. Record a smaller amount.');
    }
    events[key] = {
      'status': status,
      'date': date,
      'step': s['id'],
      'snapshot': copy(s),
      'item': s['item'],
      'at': now().toIso8601String(),
      'dose': status == 'Done' ? dose : null,
      'target': target,
    };
  }

  void undo(String key) {
    final e = events[key];
    if (e?['status'] == 'Moved' &&
        events.containsKey('${e["target"]}/moved-${e["date"]}-${e["step"]}')) {
      throw StateError('Undo the rescheduled step first.');
    }
    events.remove(key);
  }

  RowData summary(int count, {String? dept, DateTime? end}) {
    int done = 0, skip = 0, dueCount = 0, minutes = 0, missed = 0;
    final dates = <String>[];
    for (var i = count - 1; i >= 0; i--) {
      final date = day(offset(end ?? now(), -i));
      if (date.compareTo(today) > 0) continue;
      dates.add(date);
      for (final s in scheduled(date)) {
        if (dept != null && s['dept'] != dept) continue;
        final e = events['$date/${s["id"]}'];
        if (e?['status'] == 'Moved') continue;
        if (e == null &&
            date == today &&
            [8, 13, 20][periods.indexOf(s['slot'])] > now().hour) {
          continue;
        }
        dueCount++;
        if (e?['status'] == 'Done') {
          done++;
          minutes += int.parse(s['minutes']);
        } else if (e?['status'] == 'Skip') {
          skip++;
        } else if (date != today) {
          missed++;
        }
      }
    }
    final entries = logs.where(
      (l) =>
          dates.contains(l['date']) &&
          (dept == null || l['dept'] == dept) &&
          l['comfort'] != null,
    );
    return {
      'due': dueCount,
      'done': done,
      'skip': skip,
      'missed': missed,
      'plannedMinutesDone': minutes,
      'checkIns': entries.length,
      'uncomfortable': entries
          .where((l) => l['comfort'] == 'Uncomfortable')
          .length,
    };
  }
}
