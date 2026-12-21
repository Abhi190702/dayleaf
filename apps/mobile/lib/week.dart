import 'dart:convert';
import 'domain.dart';
import 'library.dart';

enum WeekKind {
  create,
  duration,
  weekday,
  reminder,
  move,
  swap,
  pause,
  simplify,
  meal,
  wish,
}

int? minorUnits(String? value) {
  if (value == null || !RegExp(r'^\d{1,9}(?:\.\d{1,2})?$').hasMatch(value)) {
    return null;
  }
  final parts = value.split('.');
  return int.parse(parts.first) * 100 +
      int.parse((parts.length == 1 ? '' : parts.last).padRight(2, '0'));
}

int purchaseTotal(Iterable<RowData> records, int limit) {
  var total = 0;
  final seen = <String>{};
  for (final r in records) {
    if (r['state'] == 'Owned' || !seen.add(r['id'])) continue;
    final price = minorUnits(r['cost']?.toString());
    if (price == null) throw StateError('Check the exact bottle price first.');
    total += price;
    if (total > limit) {
      throw StateError(
        'Over the total limit by ${fmt((total - limit) / 100)}. Remove a purchase.',
      );
    }
  }
  return total;
}

bool validMinute(String s) =>
    RegExp(r'^(0[7-9]|1[0-9]|2[01]):[0-5][0-9]$').hasMatch(s);

/// Only the application resolves a short reference into a current-owner record.
class WeekOp {
  WeekOp(this.kind, this.ref, this.value);
  final WeekKind kind;
  final String ref;
  final Object value;
  RowData encode() => {'v': 2, 'op': kind.name, 'ref': ref, 'value': value};
  factory WeekOp.decode(RowData raw, Set<String> allowed) {
    if (raw.length != 4 ||
        raw['v'] != 2 ||
        raw['op'] is! String ||
        !allowed.contains(raw['ref'])) {
      throw const FormatException('Unknown operation or reference');
    }
    final kind = WeekKind.values.where((k) => k.name == raw['op']).firstOrNull;
    final v = raw['value'];
    if (kind == null ||
        !switch (kind) {
          WeekKind.create || WeekKind.pause || WeekKind.wish => v is bool,
          WeekKind.duration ||
          WeekKind.simplify => v is int && v >= 1 && v <= 120,
          WeekKind.move || WeekKind.weekday => v is String && week.contains(v),
          WeekKind.reminder => v is String && validMinute(v),
          WeekKind.swap || WeekKind.meal => v is String && allowed.contains(v),
        }) {
      throw const FormatException('Invalid change');
    }
    return WeekOp(kind, raw['ref'], v);
  }
}

const dayNames = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];
const romanDays = [
  'somvaar',
  'mangalvaar',
  'budhvaar',
  'guruvaar',
  'shukravaar',
  'shanivaar',
  'ravivaar',
];
const hindiDays = [
  'सोमवार',
  'मंगलवार',
  'बुधवार',
  'गुरुवार',
  'शुक्रवार',
  'शनिवार',
  'रविवार',
];

class WeekIntent {
  WeekIntent({
    required this.start,
    required this.limit,
    required this.wash,
    required this.areas,
    this.skinTime,
    this.hairTime,
    this.budget,
    this.moveFrom,
    this.moveTo,
  });
  final String start;
  int limit;
  List<String> wash, areas;
  String? skinTime, hairTime, moveFrom, moveTo;
  int? budget;
  RowData encode() => {
    'schemaVersion': 2,
    'start': start,
    'morningMinutes': limit,
    'hairDays': wash,
    'departments': areas,
    'skinTime': skinTime,
    'hairTime': hairTime,
    'from': moveFrom,
    'to': moveTo,
    'newSpendLimitMinor': budget,
  };
  factory WeekIntent.read(RowData m) {
    if (m['start'] is! String ||
        m['morningMinutes'] is! int ||
        m['schemaVersion'] is! int ||
        ['hairDays', 'departments'].any(
          (key) =>
              m[key] is! List ||
              (m[key] as List).any((x) => x is! String) ||
              (m[key] as List).toSet().length != (m[key] as List).length,
        ) ||
        [
          'skinTime',
          'hairTime',
          'from',
          'to',
        ].any((key) => m[key] != null && m[key] is! String) ||
        (m['newSpendLimitMinor'] != null && m['newSpendLimitMinor'] is! int)) {
      throw const FormatException('Incorrect constraint type.');
    }
    if (m['schemaVersion'] != 2 ||
        m.length != 10 ||
        m.keys.any(
          (k) => !{
            'schemaVersion',
            'start',
            'morningMinutes',
            'hairDays',
            'departments',
            'skinTime',
            'hairTime',
            'from',
            'to',
            'newSpendLimitMinor',
          }.contains(k),
        )) {
      throw const FormatException();
    }
    final parsed = WeekIntent(
      start: m['start'],
      limit: m['morningMinutes'],
      wash: List<String>.from(m['hairDays']),
      areas: List<String>.from(m['departments']),
      skinTime: m['skinTime'],
      hairTime: m['hairTime'],
      moveFrom: m['from'],
      moveTo: m['to'],
      budget: m['newSpendLimitMinor'],
    );
    if (parsed.limit < 1 ||
        parsed.limit > 120 ||
        day(DateTime.parse(parsed.start)) != parsed.start ||
        parsed.wash.any((d) => !week.contains(d)) ||
        parsed.areas.any((d) => !modules.contains(d)) ||
        [
          parsed.skinTime,
          parsed.hairTime,
        ].whereType<String>().any((v) => !validMinute(v)) ||
        (parsed.budget ?? 0) < 0 ||
        (parsed.budget ?? 0) > 99999999999 ||
        (parsed.skinTime != null && parsed.skinTime!.compareTo('12:00') >= 0) ||
        (parsed.hairTime != null && parsed.hairTime!.compareTo('17:00') < 0) ||
        (parsed.moveFrom == null) != (parsed.moveTo == null) ||
        [
          parsed.moveFrom,
          parsed.moveTo,
        ].whereType<String>().any((v) => !week.contains(v))) {
      throw const FormatException();
    }
    return parsed;
  }

  static bool asksForPlan(String q) => RegExp(
    r'\b(plan|routine|schedule|remind\w*|simplif\w*|wash days?|before work|banao|din|haft\w*|subah|shift|move)\b|दिन|सप्ताह|सुबह|योजना|रूटीन',
  ).hasMatch(norm(q));
  static bool hypothetical(String q) =>
      RegExp(r'what if|suppose|hypothetical|agar|अगर').hasMatch(norm(q));

  factory WeekIntent.interpret(String q, Journal j, {WeekIntent? previous}) {
    var v = norm(q);
    for (final pair in {
      'five': '5',
      'paanch': '5',
      'panch': '5',
      'पाँच': '5',
      'पांच': '5',
      'ten': '10',
      'three': '3',
      'two': '2',
    }.entries) {
      v = v.replaceAll(
        RegExp('(^| )${pair.key}(?= (?:min|मिनट))'),
        ' ${pair.value}',
      );
    }
    final times = RegExp(r'(\d{1,2}):(\d{2})\s*(am|pm)?').allMatches(v).map((
      m,
    ) {
      var h = int.parse(m[1]!);
      if (m[3] != null && h <= 12) h = h % 12 + (m[3] == 'pm' ? 12 : 0);
      return '${h.toString().padLeft(2, "0")}:${m[2]}';
    }).toList();
    final found = <int, String>{};
    for (var i = 0; i < 7; i++) {
      final re = RegExp(
        '(\\b(${dayNames[i]}s?|${week[i].toLowerCase()}|${romanDays[i].replaceAll("aa", "a+")})\\b|${hindiDays[i]})',
      );
      final m = re.firstMatch(v);
      if (m != null) found[m.start] = week[i];
    }
    final days = (found.keys.toList()..sort()).map((i) => found[i]!).toList();
    final move =
        RegExp(r'move|shift|instead|swap|badal|बदल').hasMatch(v) &&
        days.length >= 2;
    final date = RegExp(r'\d{4}-\d\d-\d\d').firstMatch(v)?[0];
    final minute = int.tryParse(
      RegExp(r'(\d+)\s*(?:mins?|minutes?|मिनट)').firstMatch(v)?[1] ?? '',
    );
    final cost = RegExp(
      r'(?:₹|inr|rs\.?|budget(?: of| is)?)\s*(\d+(?:\.\d+)?)',
    ).firstMatch(v);
    final skin = RegExp('skin|face|cleanse|त्वचा').hasMatch(v);
    final hair = RegExp('hair|wash|baal|बाल').hasMatch(v);
    final body = RegExp('body|lotion|शरीर').hasMatch(v);
    final areas =
        previous?.areas ??
        [
          if (skin) 'Skin',
          if (hair) 'Hair',
          if (body) 'Body',
          for (final m in ['Water', 'Sleep', 'Activity', 'Habits'])
            if (v.contains(m.toLowerCase())) m,
          if (!skin &&
              !hair &&
              !body &&
              !RegExp('water|sleep|activity|habits').hasMatch(v))
            ...j.enabled.where(
              (s) => ['Skin', 'Hair', 'Body', 'Habits'].contains(s),
            ),
        ];
    return WeekIntent(
      start: date ?? previous?.start ?? j.today,
      limit:
          minute ?? previous?.limit ?? int.tryParse(j.p['Morning'] ?? '') ?? 5,
      areas: areas,
      wash: (!move && days.isNotEmpty)
          ? days
          : previous?.wash ?? List<String>.from(j.p['wash']),
      skinTime:
          times.where((t) => int.parse(t.substring(0, 2)) < 12).firstOrNull ??
          previous?.skinTime,
      hairTime:
          times.where((t) => int.parse(t.substring(0, 2)) >= 12).firstOrNull ??
          previous?.hairTime,
      moveFrom: move ? days.first : previous?.moveFrom,
      moveTo: move ? days[1] : previous?.moveTo,
      budget: minorUnits(cost?[1]) ?? previous?.budget,
    );
  }
}

String binding(Journal j, {bool ignorePreferences = false}) => jsonEncode([
  j.today,
  j.now().timeZoneName,
  j.now().timeZoneOffset.inMinutes,
  j.data['assistant']?['revision'],
  if (!ignorePreferences)
    for (final f in j.activePreferences) [f.row['id'], f.row['rev']],
  j.p,
  j.plans,
  j.events,
  j.data['calendar'],
  j.data['preferences'],
  j.data['meals'],
  j.data['recipes'],
  j.data['remind'],
  j.data['alerts'],
  for (final slot in periods) j.data['hour$slot'],
  for (final r in [...j.products, ...j.logs])
    {
      for (final e in r.entries)
        if (e.key != 'photo') e.key: e.value,
    },
]);

class WeekDraft {
  WeekDraft._(
    this.owner,
    this.intent,
    this.base,
    this.until,
    this.key,
    this.ignorePreferences,
  );
  final bool ignorePreferences;
  bool matches(Journal j) =>
      binding(j, ignorePreferences: ignorePreferences) == base;
  Journal viewOf(Journal j) =>
      Journal(j.data, clock: j.now)..suppressPreferences = ignorePreferences;
  final WeekIntent intent;
  final String owner, base, key;
  final DateTime until;
  final before = <String, List<RowData>>{}, after = <String, List<RowData>>{};
  final issues = <String>{}, notes = <String>{};
  final edits = <String, RowData>{};
  final mealChanges = <String, RowData>{};
  final wished = <RowData>[];
  final skipped = <String>{};
  final pairs = <Set<String>>[];
  Set<String> get changedDates => {
    ...edits.keys,
    for (final slot in mealChanges.keys) slot.split(" ").first,
  };
  String mealSlot = 'Lunch';
  static WeekDraft meals(Journal j, String owner, String slot, int servings) {
    if (!j.enabled.contains('Food') ||
        !['Breakfast', 'Lunch', 'Dinner'].contains(slot) ||
        servings < 1 ||
        servings > 12) {
      throw StateError('Enable Food and choose 1–12 servings.');
    }
    final recipes = rows(j.data['recipes'])
        .where(
          (r) =>
              eligible(r, j.p) &&
              r['ingredients'] is String &&
              (r['ingredients'] as String)
                  .split(',')
                  .every((s) => ingredient.hasMatch(s.trim())),
        )
        .toList();
    if (recipes.isEmpty) {
      throw StateError('Review recipes and meal exclusions first.');
    }
    final d = WeekDraft._(
      owner,
      WeekIntent(start: j.today, limit: 120, wash: [], areas: ['Food']),
      binding(j),
      j.now().add(const Duration(minutes: 15)),
      id(),
      j.suppressPreferences,
    )..mealSlot = slot;
    for (int i = 0; i < 7; i++) {
      final date = day(offset(j.now(), i));
      d.before[date] = [];
      d.after[date] = [];
      if (j.data['meals']['$date $slot'] != null) continue;
      d._change(
        j,
        WeekOp(WeekKind.meal, date, recipes[i % recipes.length]['id']),
      );
      d.mealChanges['$date $slot']!['servings'] = '$servings';
    }
    if (d.mealChanges.isEmpty) {
      throw StateError('All seven slots already have meals.');
    }
    d.notes.add(
      'Only empty slots change. Check every ingredient and allergen label. Nutrition and prices unknown.',
    );
    return d;
  }

  String get end => after.keys.last;
  bool get valid => issues.isEmpty && after.isNotEmpty;
  int minutes(String date, String slot) => after[date]!
      .where((s) => s['slot'] == slot)
      .fold(0, (n, s) => n + int.parse(s['minutes']));
  static WeekDraft build(
    Journal j,
    String owner,
    WeekIntent request, {
    List<WeekOp> changes = const [],
  }) {
    final spec = WeekIntent.read(request.encode());
    final draft = WeekDraft._(
      owner,
      spec,
      binding(j),
      j.now().add(const Duration(minutes: 15)),
      id(),
      j.suppressPreferences,
    );
    if (spec.areas.isEmpty || !j.enabled.toSet().containsAll(spec.areas)) {
      throw StateError('Choose enabled care areas first.');
    }
    if (spec.start.compareTo(j.today) < 0 ||
        apart(DateTime.parse(spec.start), j.now()) > 90) {
      throw StateError('Choose today or a date in the next 90 days.');
    }
    final anchor = DateTime.parse(spec.start);
    final wash = spec.wash.toSet();
    if (spec.moveFrom != null) {
      if (!wash.remove(spec.moveFrom)) {
        draft.issues.add('There is no wash on ${spec.moveFrom} to move.');
      }
      wash.add(spec.moveTo!);
    }
    final profile = copy(j.p)
      ..['wash'] = wash.toList()
      ..['Morning'] = '${spec.limit}'
      ..['priorities'] = [
        ...List<String>.from(j.p['priorities'] ?? []),
        if (wash.isNotEmpty && spec.areas.contains('Hair')) 'Hair',
      ];
    final view = Journal({...j.data, 'profile': profile}, clock: j.now)
      ..suppressPreferences = j.suppressPreferences;
    final stable = <String, String>{};
    for (int i = 0; i < 7; i++) {
      final date = day(offset(anchor, i));
      final current = j.scheduled(date);
      draft.before[date] = current;
      final next = draft.after[date] = <RowData>[];
      bool keep(RowData s) =>
          s['locked'] == true ||
          s['custom'] == true ||
          !spec.areas.contains(s['dept']) ||
          j.events.containsKey('$date/${s["id"]}') ||
          s['mode'] == 'After completion' ||
          s['mode'] == 'Once' ||
          s['mode'] == 'Interval' ||
          s['id'].toString().startsWith('moved-');
      next.addAll(current.where(keep).map(copy));
      final occupied = next
          .where((s) => s['slot'] == 'Morning')
          .fold<int>(0, (n, s) => n + int.parse(s['minutes']));
      var used = occupied;
      final proposals = view.propose(start: date, occurrence: true);
      if (wash.contains(week[DateTime.parse(date).weekday - 1]) &&
          spec.areas.contains('Hair') &&
          !proposals.any((s) => s['role'] == 'Shampoo' && view.due(s, date)) &&
          !next.any((s) => s['role'] == 'Shampoo')) {
        draft.notes.add(
          '$date · Wash does not fit the available evening time or is paused. Check your evening limit and priorities.',
        );
      }
      for (final source in proposals) {
        if (!spec.areas.contains(source['dept']) ||
            keep(source) ||
            !view.due(source, date)) {
          continue;
        }
        final token = '${source["dept"]}/${source["name"]}/${source["slot"]}';
        final row = copy(source);
        final prior = current.where((s) => s['id'] == row['id']).firstOrNull;
        if (prior != null) {
          row['start'] = prior['start'];
          if (prior['at'] != null) row['at'] = prior['at'];
        }
        if (!j.plan(date).any((s) => s['id'] == row['id'])) {
          row['id'] = stable.putIfAbsent(token, id);
        }
        if (next.any((s) => s['id'] == row['id'])) continue;
        if (row['slot'] == 'Morning') {
          final duration = int.parse(row['minutes']);
          if (used + duration > spec.limit) {
            draft.notes.add(
              '${row["name"]} left out to keep the morning short.',
            );
            continue;
          }
          used += duration;
        }
        final at = row['dept'] == 'Skin' && row['slot'] == 'Morning'
            ? spec.skinTime
            : row['dept'] == 'Hair' && row['slot'] == 'Evening'
            ? spec.hairTime
            : null;
        if (at != null) row['at'] = at;
        if (row['item'] == null && row['role'] != null) {
          draft.notes.add('${row["role"]} · check label or leave unlinked.');
        }
        next.add(row);
      }
    }
    for (final op in changes) {
      draft._change(j, op);
    }
    draft._validate(j);
    return draft;
  }

  void revise(Journal j, WeekOp op) {
    if (!matches(j)) throw StateError('Your records changed.');
    _change(j, op);
    issues.clear();
    _validate(j);
  }

  void _change(Journal j, WeekOp op) {
    final refs = <String>{
      for (final d in after.entries)
        for (final s in d.value) '${d.key}/${s["id"]}',
      for (final r in j.products) r['id'],
      for (final r in j.data['recipes']) r['id'],
      ...after.keys,
    };
    WeekOp.decode(op.encode(), refs);
    if (op.kind == WeekKind.meal) {
      if (!after.containsKey(op.ref)) throw const FormatException();
      final dish = rows(
        j.data['recipes'],
      ).firstWhere((r) => r['id'] == op.value);
      if (!eligible(dish, j.p)) throw StateError('Review meal exclusions.');
      final slot = '${op.ref} $mealSlot';
      if (j.data['meals'][slot] != null) {
        throw StateError('Lunch is already planned.');
      }
      mealChanges[slot] = {...dish, 'servings': '1'};
      return;
    }
    if (op.kind == WeekKind.wish) {
      final r = j.product(op.ref);
      if (r == null || r['state'] == 'Avoid' || op.value != true) {
        throw StateError('Choose a reviewed product.');
      }
      if (!j.products.any(
        (x) => x['state'] == 'Wish list' && titleOf(x) == titleOf(r),
      )) {
        wished.add({
          'id': id(),
          'name': titleOf(r),
          'role': r['role'],
          'unit': r['unit'],
          'state': 'Wish list',
          'updated': j.today,
        });
      }
      return;
    }
    if (op.kind == WeekKind.create) {
      if (!after.containsKey(op.ref) || op.value != true) {
        throw const FormatException('Invalid plan target');
      }
      return;
    }
    final key = op.ref.split('/');
    if (key.length != 2 || !after.containsKey(key.first)) {
      throw const FormatException();
    }
    final steps = after[key.first]!;
    final s = steps.firstWhere((s) => s['id'] == key.last);
    if (s['locked'] == true || j.events.containsKey(op.ref)) {
      throw StateError('This step is locked or already recorded.');
    }
    switch (op.kind) {
      case WeekKind.duration:
      case WeekKind.simplify:
        s['minutes'] = op.value.toString();
      case WeekKind.pause:
        if (op.value == true) steps.remove(s);
      case WeekKind.swap:
        final item = j.product(op.value);
        if (item == null || item['role'] != s['role']) {
          throw StateError('Select the same product role.');
        }
        s['item'] = item['id'];
        s['bottle'] = titleOf(item);
      case WeekKind.reminder:
        s['at'] = op.value;
      case WeekKind.move:
      case WeekKind.weekday:
        final to = after.keys.firstWhere(
          (d) => week[DateTime.parse(d).weekday - 1] == op.value,
        );
        if (after[to]!.any((r) => r['id'] == s['id'])) {
          throw StateError('Already scheduled that day.');
        }
        pairs.add({key.first, to});
        steps.remove(s);
        after[to]!.add(s);
      default:
        throw const FormatException();
    }
  }

  void _validate(Journal j) {
    edits.clear();
    for (final date in after.keys) {
      final next = after[date]!, previous = before[date]!;
      final morning = minutes(date, 'Morning');
      if (intent.moveFrom != null && !intent.wash.contains(intent.moveFrom)) {
        issues.add('There is no wash to move on ${intent.moveFrom}.');
      }
      if (skipped.contains(date)) continue;
      final wash = next.where((s) => s['role'] == 'Shampoo').firstOrNull;
      if (next.any((s) => s['role'] == 'Conditioner') &&
          wash == null &&
          previous.any((s) => s['role'] == 'Shampoo')) {
        issues.add('$date · Move or pause both wash steps together.');
      }
      if (morning > intent.limit) {
        issues.add(
          '$date · $morning min required. Raise the limit by ${morning - intent.limit} min or edit a protected step.',
        );
      }
      final seen = <String>{};
      for (final s in next) {
        if (!seen.add(s['id'])) issues.add('Duplicate step on $date.');
        if (s['mode'] == 'After completion') {
          notes.add('Some dates depend on your next completion.');
        }
        if (s['item'] == null || j.events.containsKey('$date/${s["id"]}')) {
          continue;
        }
        final r = j.product(s['item']);
        final why = r == null
            ? 'Missing bottle'
            : j.blocked(r, date) ?? j.fitIssue(r, date);
        if (why != null ||
            r == null ||
            (s['role'] != null && s['role'] != r['role']) ||
            (r['slot'] != null && s['slot'] != r['slot'])) {
          issues.add(
            '$date · ${s["name"]} · ${why ?? "Check the role and label timing"}',
          );
        }
      }
      final delta = <String, dynamic>{};
      for (final s in previous) {
        if (!seen.contains(s['id'])) {
          if (s['locked'] == true || j.events.containsKey('$date/${s["id"]}')) {
            issues.add('Protected step on $date.');
          }
          delta[s['id']] = null;
        }
      }
      for (final s in next) {
        final old = previous.where((v) => v['id'] == s['id']).firstOrNull;
        if (jsonEncode(old) != jsonEncode(s)) delta[s['id']] = copy(s);
      }
      if (delta.isNotEmpty) edits[date] = delta;
    }
  }

  RowData prepare(Journal j, String active, {bool reminders = false}) {
    if (owner != active ||
        !j.now().isBefore(until) ||
        !matches(j) ||
        j.data['receipt']?['key'] == key) {
      throw StateError('This draft is stale. Review a new preview.');
    }
    for (final pair in pairs) {
      if (pair.intersection(skipped).length == 1) {
        throw StateError('Include both sides of the move.');
      }
    }
    if (intent.moveFrom != null) {
      final move = after.keys.where(
        (d) => [
          intent.moveFrom,
          intent.moveTo,
        ].contains(week[DateTime.parse(d).weekday - 1]),
      );
      if (move.where(skipped.contains).length == 1) {
        throw StateError('Include both wash days together.');
      }
    }
    _validate(j);
    if (!valid) throw StateError(issues.firstOrNull ?? 'No eligible change.');
    final next = copy(j.data);
    final calendar = next['calendar'] ??= <String, dynamic>{};
    final prior = <String, dynamic>{};
    final applied = <String, dynamic>{};
    for (final date in edits.keys) {
      if (skipped.contains(date)) continue;
      final target = calendar[date] ??= <String, dynamic>{};
      for (final edit in edits[date]!.entries) {
        final ref = '$date/${edit.key}';
        prior[ref] = {
          'present': target.containsKey(edit.key),
          'value': target[edit.key],
        };
        target[edit.key] = edit.value;
        applied[ref] = edit.value;
      }
    }
    final selectedMeals = <String, dynamic>{};
    for (final e in mealChanges.entries) {
      if (skipped.contains(e.key.split(' ').first)) continue;
      if (!eligible(e.value, j.p) || next['meals'][e.key] != null) {
        throw StateError('Meal needs review.');
      }
      next['meals'][e.key] = e.value;
      selectedMeals[e.key] = e.value;
    }
    next['products'].addAll(wished);
    if (applied.isEmpty && selectedMeals.isEmpty && wished.isEmpty) {
      throw StateError('No changes selected.');
    }
    next['receipt'] = {
      'key': key,
      'start': intent.start,
      'end': end,
      'old': prior,
      'applied': applied,
      'meals': selectedMeals,
      'wish': wished,
      'enabled': reminders && next['remind'] != true,
    };
    if (reminders) next['remind'] = true;
    return next;
  }
}

RowData undoWeek(Journal j, String receipt) {
  final next = copy(j.data);
  final r = next['receipt'];
  if (r == null || r['key'] != receipt) {
    throw StateError('Already undone or replaced.');
  }
  final RowData applied = r['applied'];
  for (final e in applied.entries) {
    final k = e.key.split('/');
    if (k.first.compareTo(j.today) < 0 || j.events.containsKey(e.key)) continue;
    final target = next['calendar'][k.first];
    if (target == null ||
        !target.containsKey(k.last) ||
        jsonEncode(target[k.last]) != jsonEncode(e.value)) {
      throw StateError('Later edits need review.');
    }
    final prior = r['old'][e.key];
    if (prior['present'] == true) {
      target[k.last] = prior['value'];
    } else {
      target.remove(k.last);
    }
  }
  for (final m in (r['meals'] as RowData).entries) {
    if (m.key.split(' ').first.compareTo(j.today) >= 0 &&
        jsonEncode(next['meals'][m.key]) == jsonEncode(m.value)) {
      next['meals'].remove(m.key);
    }
  }
  for (final w in rows(r['wish'])) {
    (next['products'] as List).removeWhere(
      (x) => jsonEncode(x) == jsonEncode(w),
    );
  }
  if (r['enabled'] == true) next['remind'] = false;
  next.remove('receipt');
  return next;
}

/// Prevent concurrent confirmation taps. The live journal is swapped only after a durable write.
class CommitGate {
  bool busy = false;
  Future<void> persist(
    Journal j,
    RowData next,
    Future<void> Function(RowData) write,
  ) async {
    if (busy) throw StateError('Another change is being saved.');
    busy = true;
    try {
      await write(next);
      j.data = next;
    } finally {
      busy = false;
    }
  }
}
