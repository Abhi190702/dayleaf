import 'dart:convert';
import 'package:dayleaf/domain.dart';
import 'package:dayleaf/library.dart';
import 'package:dayleaf/vault.dart';
import 'package:dayleaf/main.dart';
import 'package:flutter_test/flutter_test.dart';

Journal sample() {
  final j = Journal(fresh(), clock: () => DateTime(2026, 12, 21, 10));
  j.p['modules'] = ['Skin', 'Water'];
  j.p['name'] = 'Mira';
  j.data['products'].add(<String, dynamic>{
    'id': 'A',
    'name': 'Cloud wash',
    'role': 'Cleanser',
    'state': 'Owned',
    'label': 'Water, Niacinamide',
    'reviewed': true,
    'unit': 'ml',
    'size': '100',
    'cost': '500',
    'dose': '2',
    'cleared': true,
    'updated': j.today,
  });
  j.data['recipes'] = catalog();
  return j;
}

void main() {
  test(
    'match labels before ranking and reject an unknown price under a cap',
    () {
      final j = sample();
      final a = j.products.first;
      a['size'] = '50';
      final b = copy(a)
        ..addAll({
          'id': 'B',
          'name': 'Unconfirmed',
          'reviewed': false,
          'cost': '100',
        });
      final c = copy(a)
        ..addAll({
          'id': 'C',
          'name': 'Plain',
          'label': 'Water',
          'size': '30',
          'cost': '360',
        });
      final d = copy(a)
        ..remove('cost')
        ..addAll({'id': 'D', 'name': 'Unpriced'});
      j.data['products'].addAll([b, c, d]);
      expect(j.rankOwned(j.today, ingredient: 'Nicotinamide', budget: 500), [
        a,
      ]);
      expect(j.fitIssue(d, j.today, budget: 500), contains('Price missing'));
      expect(j.fitIssue(a, j.today, budget: 499), 'Over budget');
      expect(comparePrice(a, c), 'Cloud wash costs less per ml');
      expect(unitPrice(a), 10);
      expect(unitPrice(c), 12);
      c['unit'] = 'g';
      expect(comparePrice(a, c), contains('Different units'));
      b['reviewed'] = true;
      expect(j.rankOwned(j.today, ingredient: 'niacinamide', budget: 500), [
        b,
        a,
      ]);
      b['state'] = 'Wish list';
      expect(j.rankOwned(j.today, ingredient: 'niacinamide', budget: 500), [a]);
    },
  );

  test('keep and existing routine preferences never override exclusions', () {
    final j = sample(), a = j.products.first;
    final b = copy(a)
      ..addAll({'id': 'B', 'label': 'Water, Glycerin', 'cost': '90'});
    j.data['products'].add(b);
    expect(j.choices('Cleanser', j.today).first, b);
    a['feedback'] = 'Keep';
    expect(j.choices('Cleanser', j.today).first, a);
    j.approve(j.propose(), j.today);
    a.remove('feedback');
    expect(j.choices('Cleanser', j.today).first, a);
    j.p['avoid'] = 'Niacinamide';
    expect(j.choices('Cleanser', j.today), [b]);
    b['expiry'] = j.today;
    expect(j.choices('Cleanser', j.today), isEmpty);
  });

  test(
    'remembered facts survive local encryption and validate types',
    () async {
      final key = await cipher.newSecretKey();
      final d = sample().data;
      d['preferences'].add('short answers');
      expect((await openBox(await seal(d, key), key))['preferences'], [
        'short answers',
      ]);
      d['preferences'].add(42);
      await expectLater(
        openBox(await seal(d, key), key),
        throwsFormatException,
      );
    },
  );
  test(
    'general references survive adding a label but revoked facts cannot return',
    () {
      final facts = contextChoices(sample());
      final history = {
        'messages': [
          {'context': '[]', 'text': 'What is niacinamide?', 'role': 'user'},
        ],
      };
      expect(historyFor(history, facts), hasLength(1));
    },
  );
  test('bottle changes affect only future occurrences', () {
    final j = sample(), steps = j.propose();
    j.approve(steps, j.today);
    j.record(steps.first, j.today, 'Done');
    j.products.first['name'] = 'Updated';
    expect(j.scheduled(j.today).first['bottle'], 'Cloud wash');
    expect(j.scheduled('2026-12-22').first['bottle'], 'Updated');
  });

  test(
    'one-off reminders stop after completion, pause and department disable',
    () {
      final j = sample(), step = sample().propose().last;
      step['mode'] = 'Once';
      step['slot'] = 'Evening';
      step.remove('item');
      j.approve([step], j.today);
      expect(reminderTimes(j), {'2026:12:21:20:0'});
      j.record(step, j.today, 'Done');
      expect(reminderTimes(j), isEmpty);
      j.undo('${j.today}/${step["id"]}');
      j.p['modules'] = [];
      expect(reminderTimes(j), isEmpty);
      j.p['modules'] = ['Water', 'Skin'];
      step['paused'] = true;
      j.approve([step], j.today);
      expect(reminderTimes(j), isEmpty);
    },
  );
  test('identity only never grants plan use', () {
    expect(allowedPlan(['openid', 'profile', 'email']), false);
    expect(allowedPlan(['resource.invoke']), false);
    expect(planApproved, false);
  });
  test('one dose per occurrence and undo survives reopen', () {
    final j = sample(), s = j.propose().first, r = j.products.first;
    j.approve([s], j.today);
    j.record(s, j.today, 'Done');
    j.record(s, j.today, 'Done');
    expect(j.left(r), 98);
    final again = Journal(copy(j.data));
    expect(again.left(r), 98);
    again.undo('${j.today}/${s["id"]}');
    expect(again.left(r), 100);
    j.data['products'].add({...r, 'id': 'B'});
    expect(j.left(j.products.last), 100);
    expect(j.uses('A'), hasLength(1));
  });
  test('no stock underflow or wish list use', () {
    final j = sample(), s = j.propose().first, r = j.products.first;
    r['state'] = 'Wish list';
    expect(() => j.record(s, j.today, 'Done'), throwsStateError);
    r['state'] = 'Owned';
    r['initial'] = '1';
    expect(() => j.record(s, j.today, 'Done'), throwsStateError);
    j.record(s, j.today, 'Done', amount: 1);
    expect(j.left(r), 0);
  });
  test('two profiles, shorter mornings and incomplete labels', () {
    final a = sample(), b = sample();
    b.p['modules'] = ['Hair'];
    b.p['wash'] = ['Mon'];
    final plan = b.propose();
    b.approve(plan, b.today);
    expect(b.scheduled(b.today).every((s) => s['dept'] == 'Hair'), isTrue);
    expect(plan.first['mode'], 'Wash days');
    expect(a.propose().length, greaterThan(a.propose(cap: 2).length));
    a.products.first['reviewed'] = false;
    expect(labelMatch(a.products.first, 'niacinamide'), 'Unknown label');
    expect(a.propose().first['item'], isNull);
  });
  test('allergy and schedule changes reject stale proposals', () {
    final j = sample(), plan = j.propose();
    j.approve(plan, j.today);
    expect(() => j.approve(plan, j.today, base: 'empty'), throwsStateError);
    j.p['allergies'] = 'nicotinamide';
    expect(j.propose().first['item'], isNull);
    expect(() => j.approve(plan, j.today), throwsStateError);
    expect(j.plan(j.today).first['bottle'], 'Cloud wash');
  });
  test('unit prices and label matching', () {
    final a = sample().products.first..['size'] = '50';
    final c = {...a, 'size': '30', 'cost': '360', 'label': 'Aqua'};
    expect(unitPrice(a), 10);
    expect(unitPrice(c), 12);
    expect(labelMatch(c, 'niacinamide'), 'Absent from reviewed label');
    expect(labelMatch(a, 'nicotinamide'), 'Listed');
  });
  test('planner respects pauses, expiry, stock and timing', () {
    final j = sample(), r = j.products.first;
    r['opened'] = '2024-01-31';
    r['months'] = '1';
    expect(pao(r), '2024-02-29');
    expect(j.propose().first['item'], null);
    r.remove('opened');
    r['state'] = 'Paused';
    expect(j.propose().first['item'], null);
    expect(j.summary(7)['checkIns'], 0);
  });
  test('diet, portions and allowed meals', () {
    final recipes = catalog().where(
      (r) => eligible(r, {'diet': 'Vegan', 'exclude': 'banana'}),
    );
    expect(recipes, isNotEmpty);
    expect(
      recipes.any(
        (r) => r['ingredients'].contains('Banana') || r['diet'] != 'Vegan',
      ),
      false,
    );
    expect(
      groceries([
        {'ingredients': 'Rice 80 g, Rice 2 cup', 'servings': 2},
      ]),
      {'Rice · g': 160, 'Rice · cup': 4},
    );
  });
  test('private photo omitted, deleted context invalidates history', () {
    final j = sample();
    j.products.first['photo'] = 'PERSONAL';
    final facts = contextChoices(j);
    expect(jsonEncode(facts), isNot(contains('PERSONAL')));
    final thread = {
      'messages': [
        {'role': 'user', 'text': 'question', 'context': jsonEncode(facts)},
      ],
    };
    expect(historyFor(thread, facts), hasLength(1));
    expect(historyFor(thread, []), isEmpty);
    expect(urgent('my tongue is swelling'), isTrue);
  });
  test('stream handles Hindi, duplicates and truncation', () async {
    const line = 'data: {"seq":1,"type":"text","data":"नमस्ते","id":"q"}\n\n';
    const end = 'data: {"seq":2,"type":"completed","id":"q"}\n\n';
    Stream<List<int>> bytes(String s) =>
        Stream.fromIterable(utf8.encode(s).map((b) => [b]));
    expect(
      await decodeEvents(bytes(line + line + end), 'q').toList(),
      hasLength(2),
    );
    await expectLater(
      decodeEvents(bytes(line), 'q').drain<void>(),
      throwsA(isA<GatewayProblem>()),
    );
  });
  test(
    'portable backup authenticates before restore',
    () async {
      final j = sample();
      j.products.first['photo'] = 'cHJpdmF0ZQ==';
      final bytes = await backup(j.data, 'a long test password');
      await expectLater(
        restore(bytes, 'incorrect password'),
        throwsA(anything),
      );
      expect(j.products.first['photo'], 'cHJpdmF0ZQ==');
      final copy = await restore(bytes, 'a long test password');
      expect(copy['products'][0]['photo'], 'cHJpdmF0ZQ==');
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
