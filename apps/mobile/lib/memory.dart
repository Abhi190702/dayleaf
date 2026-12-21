part of 'domain.dart';

const memoryKinds = [
  'Avoid texture',
  'Prefer texture',
  'Short answers',
  'Preference',
];
const textures = [
  'Sticky',
  'Gel',
  'Light',
  'Rich',
  'Heavy',
  'Cream',
  'Oil',
  'Foam',
  'Matte',
  'Fragrance-free',
];
const scopes = ['All', ...roles];
const savedAccess = ['Shelf', 'Profile', 'Routine', 'Meals', 'Progress'];

class Preference {
  final RowData row;
  Preference._(this.row);
  factory Preference.read(RowData source, String owner) {
    final r = copy(source);
    if (r['v'] != 1 ||
        r['owner'] != owner ||
        r['id'] is! String ||
        r['id'].isEmpty ||
        !memoryKinds.contains(r['kind']) ||
        !scopes.contains(r['scope']) ||
        r['value'] is! String ||
        r['value'].trim().isEmpty ||
        r['value'].length > 240 ||
        !['confirmed', 'paused', 'review'].contains(r['status']) ||
        r['pin'] is! bool ||
        !['legacy', 'editor', 'ask'].contains(r['source']) ||
        r['refs'] is! List ||
        (r['refs'] as List).any((e) => e is! String) ||
        r['rev'] is! int ||
        r['rev'] < 1 ||
        [
          'created',
          'updated',
          'from',
        ].any((k) => DateTime.tryParse('${r[k]}') == null) ||
        (r['until'] != null && DateTime.tryParse('${r['until']}') == null)) {
      throw const FormatException('Invalid preference');
    }
    if (r['kind'].endsWith('texture') && !textures.contains(r['value'])) {
      throw const FormatException('Invalid texture');
    }
    return Preference._(r);
  }
  factory Preference.create(
    String owner,
    DateTime now,
    String kind,
    String value, {
    String scope = 'All',
    String source = 'editor',
    DateTime? until,
    RowData? old,
  }) {
    final stamp = now.toUtc().toIso8601String();
    return Preference.read({
      'v': 1,
      'id': old?['id'] ?? id(),
      'owner': owner,
      'kind': kind,
      'scope': scope,
      'value': value.trim(),
      'source': source,
      'refs': [],
      'created': old?['created'] ?? stamp,
      'updated': stamp,
      'from': stamp,
      'until': until?.toUtc().toIso8601String(),
      'status': source == 'legacy' ? 'review' : 'confirmed',
      'rev': (old?['rev'] ?? 0) + 1,
      'pin': old?['pin'] ?? false,
    }, owner);
  }
  String get label => '${row["kind"]} · ${row["value"]} · ${row["scope"]}';
  bool active(DateTime now) =>
      row['status'] == 'confirmed' &&
      !now.isBefore(DateTime.parse(row['from'])) &&
      (row['until'] == null || now.isBefore(DateTime.parse(row['until'])));
  static RowData? parse(String q) {
    final v = norm(q);
    if (RegExp(
      r"\b(friend|sister|mom|brother|suppose|if|imagine|hypothetical|maybe|today|don't remember|do not remember|never remember)\b|अगर|दोस्त|बहन|सिर्फ आज",
    ).hasMatch(v)) {
      return null;
    }
    if (!RegExp(
      r'\b(remember|dislike|hate|prefer|yaad)\b|याद रख',
    ).hasMatch(v)) {
      return null;
    }
    final found = textures
        .where((x) => RegExp('\\b${norm(x)}\\b').hasMatch(v))
        .toList();
    if (found.length != 1) return null;
    final role = roles.where((x) => v.contains(norm(x))).firstOrNull;
    return {
      'kind':
          RegExp(
            r"hate|dislike|avoid|don't like|do not like|नापसंद|pasand nahi",
          ).hasMatch(v)
          ? 'Avoid texture'
          : 'Prefer texture',
      'scope': role ?? 'All',
      'value': found.first,
      'week': RegExp('week|hafte|सप्ताह').hasMatch(v),
    };
  }
}

RowData migrateOwner(RowData original, String owner, DateTime now) {
  final d = copy(original);
  final prior = d['assistant'];
  if (prior != null &&
      (prior is! RowData || prior['v'] != 1 || prior['owner'] != owner)) {
    throw const FormatException('Wrong memory owner or version');
  }
  final settings = d['assistant'] ??= <String, dynamic>{
    'v': 1,
    'owner': owner,
    'learn': false,
    'use': false,
    'online': false,
    'groups': [],
    'revision': 0,
    'items': [],
  };
  if (['learn', 'use', 'online'].any((k) => settings[k] is! bool) ||
      settings['revision'] is! int ||
      settings['groups'] is! List ||
      (settings['groups'] as List).any((g) => !savedAccess.contains(g)) ||
      settings['items'] is! List) {
    throw const FormatException('Invalid memory controls');
  }
  final ids = <String>{};
  for (final m in rows(settings['items'])) {
    final pref = Preference.read(m, owner);
    if (!ids.add(pref.row['id'])) {
      throw const FormatException('Duplicate memory');
    }
  }
  for (final v in List<String>.from(d['preferences'] ?? [])) {
    if (v.trim().isEmpty) continue;
    if (v.length > 240) {
      (settings['legacyReview'] ??= []).add(v);
      continue;
    }
    if (!rows(settings['items']).any((m) => norm(m['value']) == norm(v))) {
      settings['items'].add(
        Preference.create(owner, now, 'Preference', v, source: 'legacy').row,
      );
    }
  }
  d['preferences'] = [];
  if (d['route'] != 'qwen' || d['qwenConfirmed'] != true) {
    d['route'] = 'offline';
  }
  d.remove('gateway');
  d.remove('lastSuccess');
  for (final thread in rows(d['threads'])) {
    if (!['offline', 'qwen'].contains(thread['route'])) {
      thread['readOnly'] = true;
      thread['route'] = 'archive';
      if (d['activeThread'] == thread['id']) d.remove('activeThread');
    }
  }
  return d;
}

void putMemory(RowData settings, Preference entry) {
  final r = entry.row;
  if (r['owner'] != settings['owner'] || settings['learn'] != true) {
    throw StateError('Saving is disabled');
  }
  final items = settings['items'] as List;
  items.removeWhere(
    (m) =>
        m['id'] == r['id'] ||
        (m['scope'] == r['scope'] &&
            norm(m['value']) == norm(r['value']) &&
            (m['kind'] == r['kind'] ||
                (r['kind'].endsWith('texture') &&
                    m['kind'].endsWith('texture')))),
  );
  items.add(r);
}

extension MemoryJournal on Journal {
  List<Preference> get activePreferences {
    final settings = data['assistant'];
    if (settings == null || settings['use'] != true || suppressPreferences) {
      return [];
    }
    return rows(settings['items'])
        .map((m) => Preference.read(m, settings['owner']))
        .where((m) => m.active(now()))
        .toList()
      ..sort((a, b) => (b.row['pin'] ? 1 : 0) - (a.row['pin'] ? 1 : 0));
  }

  List<Preference> matchesFor(RowData product) => activePreferences
      .where(
        (p) =>
            (p.row['scope'] == 'All' || p.row['scope'] == product['role']) &&
            p.row['kind'].endsWith('texture') &&
            p.row['value'] == product['texture'],
      )
      .toList();
  List<String> reasons(RowData r) => [
    for (final g in goalFit(r)) 'Your goal · $g',
    for (final f in matchesFor(r)) f.label,
    if (r['experience'] == 'Worked for me') 'You marked this as working',
    if (['Too heavy', 'Too expensive'].contains(r['experience']))
      'You marked this ${r["experience"]}',
    if (r['feedback'] == 'Keep') 'Marked Keep',
    if (r['opened'] != null) 'Already open',
  ];
  int priorityFor(RowData r) =>
      matchesFor(r).fold<int>(
        0,
        (n, p) => n + (p.row['kind'] == 'Avoid texture' ? -64 : 32),
      ) +
      (r['experience'] == 'Worked for me'
          ? 16
          : ['Too heavy', 'Too expensive'].contains(r['experience'])
          ? -24
          : 0);
  RowData trends(int span) {
    final dates = {for (var i = 0; i < span; i++) day(offset(now(), -i))};
    final seen = logs
        .where((l) => dates.contains(l['date']) && l['comfort'] != null)
        .map((l) => l['date'])
        .toSet();
    final reports = rows(
      data['outcomes'],
    ).where((l) => dates.contains(l['date']));
    int eligible = 0, total = 0, done = 0, minutes = 0;
    for (final d in dates) {
      final steps = scheduled(d);
      if (steps.isNotEmpty) eligible++;
      total += steps.length;
      for (final s in steps) {
        if (events['$d/${s["id"]}']?['status'] == 'Done') done++;
        minutes += int.tryParse('${s['minutes']}') ?? 0;
      }
    }
    return {
      'days': span,
      'eligible': eligible,
      'observed': seen.length,
      'missing': span - seen.length,
      'total': total,
      'done': done,
      'minutes': minutes,
      'feedback': reports.where((r) => r['item'] != null).length,
      'long': reports
          .where((r) => r['value'] == 'Routine too long')
          .map((r) => r['date'])
          .toSet()
          .length,
    };
  }
}
