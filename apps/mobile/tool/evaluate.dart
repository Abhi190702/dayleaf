import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:dayleaf/domain.dart';
import 'package:dayleaf/ingredients.g.dart';
import 'package:dayleaf/library.dart';
import 'package:dayleaf/local_tools.dart';
import 'package:dayleaf/lookup.dart';
import 'package:dayleaf/week.dart';

RowData bottle(String id, String role, String name) => {
  'id': id,
  'name': id,
  'role': role,
  'state': 'Owned',
  'label': name,
  'cleared': true,
  'reviewed': true,
  'size': '90',
  'cost': '100',
  'unit': 'ml',
};

Future<bool> check(RowData record) async {
  final date = DateTime.parse(record['date']);
  final p = record['profile'], expected = record['expected'];
  final q = record['question'];
  final j = Journal(migrateOwner(fresh(), 'A', date), clock: () => date);
  j.p['modules'] = [
    'Skin',
    'Hair',
    'Body',
    'Water',
    'Sleep',
    'Activity',
    'Habits',
  ];
  switch (record['intent']) {
    case 'label':
      final r = bottle('one', 'Serum', p['label'])
        ..addAll({
          'reviewed': p['reviewed'],
          'differentFormula': p['different'],
        });
      j.data['products'] = [r];
      final ing = p['ingredient'];
      final query = LocalIntent.detect(q, []);
      final result = LocalResult.read(query, j, 'A');
      return ingredientIds[ing] == record['evidence'][0] &&
          query.ingredient == ing &&
          labelMatch(r, ing) == expected &&
          result.sources.contains(12) &&
          result.cited.contains('one') &&
          result.lines.join(' ').contains(labelStatus(r, ing));
    case 'availability':
      final r = bottle('one', p['role'], p['label'])..['cost'] = '${p["cost"]}';
      j.data['products'] = [r];
      switch (p['flag']) {
        case 'unreviewed':
          r['reviewed'] = false;
        case 'paused':
          r['state'] = 'Paused';
        case 'reaction':
          r['reaction'] = 'flagged';
        case 'avoid':
          j.p['avoid'] = p['label'];
        case 'empty':
          r['initial'] = '0';
        case 'expired':
          r['expiry'] = j.today;
        case 'noDirections':
          r['cleared'] = false;
        case 'discomfort':
          j.data['logs'] = [
            {'date': j.today, 'dept': 'Hair', 'comfort': 'Uncomfortable'},
          ];
      }
      return j.choices(p['role'], j.today).isNotEmpty == expected;
    case 'basket':
      final a = bottle('a', 'Serum', 'Water')
        ..addAll({
          'state': 'Wish list',
          'cost': (p['a'] / 100).toStringAsFixed(2),
        });
      final b = bottle('b', 'Lotion', 'Glycerin')
        ..addAll({
          'state': 'Wish list',
          'cost': (p['b'] / 100).toStringAsFixed(2),
        });
      try {
        return purchaseTotal([
                  a,
                  a,
                  b,
                  bottle('owned', 'Lotion', 'Water'),
                ], p['limit']) ==
                p['a'] + p['b'] &&
            expected == true;
      } on StateError catch (e) {
        return expected == false && e.message.contains('Over the total');
      }
    case 'ranking':
      final c = j.data['assistant'];
      c['learn'] = true;
      c['use'] = p['action'] != 'disabled';
      j.data['products'] = [
        bottle('A', p['role'], 'Water')..['texture'] = 'Sticky',
        bottle('B', p['role'], 'Water')..['texture'] = 'Gel',
      ];
      final f = Preference.create(
        'A',
        date,
        'Avoid texture',
        'Sticky',
        scope: p['action'] == 'irrelevant'
            ? (p['role'] == 'Serum' ? 'Shampoo' : 'Serum')
            : p['role'],
        until: p['action'] == 'expired' ? date : null,
      );
      putMemory(c, f);
      switch (p['action']) {
        case 'wrong-owner':
          try {
            migrateOwner(j.data, 'B', date);
            return false;
          } on FormatException {
            return expected == 'error';
          }
        case 'forgotten':
          c['items'] = [];
        case 'paused':
          c['items'].first['status'] = 'paused';
        case 'temporary':
          j.suppressPreferences = true;
        case 'updated':
          putMemory(
            c,
            Preference.create(
              'A',
              date,
              'Prefer texture',
              'Sticky',
              scope: p['role'],
            ),
          );
        case 'duplicate':
          putMemory(c, f);
          if (c['items'].length != 1) return false;
      }
      return j.choices(p['role'], j.today).first['id'] == expected;
    case 'dates':
      final start = DateTime.parse(p['start']);
      final a = Journal(fresh(), clock: () => start);
      a.p['modules'] = ['Skin', 'Hair'];
      a.p['Evening'] = '12';
      final plan = a.propose();
      final fixed = plan.firstWhere((r) => r['slot'] == 'Morning');
      fixed['locked'] = true;
      fixed['minutes'] = '${p["locked"]}';
      // This case has exactly one existing morning step. Other departments
      // must not be dropped to accommodate an unrelated wash-day edit.
      plan.removeWhere((step) => step['slot'] == 'Morning' && step != fixed);
      a.approve(plan, a.today);
      final spec = WeekIntent.interpret(q, a)..limit = p['cap'];
      final d = WeekDraft.build(a, 'A', spec);
      bool wash(String day) => d.after[day]!.any((s) => s['role'] == 'Shampoo');
      return spec.moveFrom == 'Sun' &&
          spec.moveTo == 'Sat' &&
          d.issues.isNotEmpty == expected['conflict'] &&
          !wash(expected['sunday']) &&
          (wash(expected['saturday'])) &&
          d.after.values.every(
            (s) => s.any((v) => v['id'] == fixed['id'] && v['locked'] == true),
          ) &&
          a.data['calendar'] == null;
    case 'meal':
      return eligible(
            {
              'name': 'plate',
              'ingredients': '${p['food']} 200 g',
              'minutes': '${p['time']}',
              'diet': 'Vegan',
            },
            {'foodAllergies': p['allergen'], 'cook': '${p['cap']}'},
          ) ==
          expected;
    case 'missing':
      j.data['logs'] = [
        for (int k = 0; k < p['count']; k++)
          for (int m = 0; m < 2; m++)
            {
              'date': day(offset(date, -k)),
              'comfort': 'Comfortable',
              'dept': p['area'],
            },
      ];
      return j.trends(p['span'])['missing'] == expected;
    case 'lookup':
      int count = 0;
      final mode = p['mode'], topic = p['topic'];
      final pending = Completer<String>();
      final search = PublicSearch(
        transport: (url, headers) async {
          count++;
          if (mode == 'cancel') return pending.future;
          if (mode == 'redirect') {
            return '<!DOCTYPE html><script>redirect</script>';
          }
          return '{"query":{"pages":{}}}';
        },
      );
      try {
        final review = LookupReview(
          mode == 'unsafe' ? '$topic PRIVATE_MARKER' : topic,
          'A',
          1,
          date,
        );
        Future<PublicResult> run() => search.once(
          review,
          owner: mode == 'owner' ? 'B' : 'A',
          session: mode == 'session' ? 2 : 1,
          term: mode == 'edit' ? 'private' : topic,
          enabled: mode != 'disabled',
          approved: mode != 'denied',
          clock: mode == 'expired'
              ? date.add(const Duration(minutes: 3))
              : date,
        );
        final result = run();
        if (mode == 'cancel') {
          search.cancel();
          pending.complete('no data');
        }
        try {
          await result;
          return false;
        } on Object {
          if (mode == 'replay') {
            await run();
            return false;
          }
          rethrow;
        }
      } on Object {
        return count == expected;
      }
    case 'topic':
      return ingredientTopic(q, [
            for (final s in record['turns']) {'role': 'user', 'text': s},
          ]) ==
          expected;
  }
  throw StateError('Unknown case');
}

Future<void> main() async {
  final stats = <String, List<int>>{};
  final failed = <String>[];
  final seen = <String>{};
  for (final line in File('evaluation/decisions.jsonl').readAsLinesSync()) {
    final row = jsonDecode(line);
    if (!seen.add(row['id'])) throw StateError('Duplicate fixture');
    bool ok = false;
    try {
      ok = await check(row);
    } catch (e) {
      if (failed.length < 5) stderr.writeln('${row["id"]} · $e');
    }
    for (final k in [
      'total',
      row['category'],
      row['locale'],
      row['split'],
      '${row["split"]}/${row["action"]}',
      row['severity'],
    ]) {
      final s = stats.putIfAbsent(k, () => [0, 0]);
      if (ok) s[0]++;
      s[1]++;
    }
    if (!ok) failed.add(row['id']);
  }
  stdout.writeln(
    jsonEncode({
      'pass/expected': stats,
      'failureIds': failed,
      'unscored': 1000 - seen.length,
    }),
  );
  if (failed.isNotEmpty || seen.length != 1000) exitCode = 1;
}
