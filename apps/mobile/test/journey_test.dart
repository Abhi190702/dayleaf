import 'package:dayleaf/domain.dart';
import 'package:dayleaf/main.dart';
import 'package:dayleaf/library.dart';
import 'package:flutter/material.dart';
import 'domain_test.dart' show sample;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Shelf compares two reviewed labels without modifying stock', (
    tester,
  ) async {
    final j = sample();
    final original = j.products.first;
    original['size'] = '50';
    j.data['products'].add({
      ...original,
      'id': 'B',
      'name': 'Clear wash',
      'label': 'Water, Glycerin',
      'size': '30',
      'cost': '360',
    });
    j.data['ready'] = true;
    await tester.pumpWidget(Dayleaf(fixture: j));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shelf').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare & discover'));
    await tester.pumpAndSettle();
    Future<void> choose(Finder target) async {
      await tester.scrollUntilVisible(
        target,
        310,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await choose(find.widgetWithText(CheckboxListTile, 'Cloud wash'));
    await choose(find.widgetWithText(CheckboxListTile, 'Clear wash'));
    await choose(find.text('Compare selected'));
    expect(find.text('Cloud wash costs less per ml'), findsOneWidget);
    expect(find.text('Shared names · water'), findsOneWidget);
    expect(j.events, isEmpty);
    expect(j.left(original), 50);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Fresh profile to a measured cleanser, weekly review and undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 940);
    tester.view.devicePixelRatio = 1;
    final j = Journal(fresh(), clock: () => DateTime(2026, 12, 21, 9));
    await tester.pumpWidget(Dayleaf(fixture: j));
    await tester.pumpAndSettle();
    Future<void> tap(String name) async {
      final finder = find.text(name);
      await tester.ensureVisible(finder.first);
      await tester.pumpAndSettle();
      await tester.tap(finder.first);
      await tester.pumpAndSettle();
    }

    Future<void> scrollTo(String name) async {
      final finder = find.text(name);
      await tester.scrollUntilVisible(
        finder,
        320,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 25,
      );
      await tester.pumpAndSettle();
    }

    Future<void> type(String name, String value) async {
      await scrollTo(name);
      await tester.enterText(
        find
            .ancestor(of: find.text(name), matching: find.byType(TextField))
            .first,
        value,
      );
      await tester.pumpAndSettle();
    }

    await tap('Skin');
    await tap('Continue');
    await tap('Oily');
    await tap('Continue');
    await tap('Add a product');
    await type('Product name', 'Invented cleanser');
    await tap('Cleanser');
    await type('Full size', '100');
    await type('Amount per use', '2');
    await type('Ingredients as printed', 'Water, Niacinamide');
    await scrollTo('I checked the complete label');
    await tap('I checked the complete label');
    await scrollTo('Directions allow this step on my scheduled days');
    await tap('Directions allow this step on my scheduled days');
    await scrollTo('Save product');
    await tap('Save product');
    expect(j.products.single['reviewed'], true);
    await tap('Continue');
    await tap('Continue');
    await tap('Use this plan');
    expect(j.p['skin'], 'Oily');
    expect(j.plan(j.today).first['item'], j.products.first['id']);
    await tap('Gentle cleanse');
    expect(j.left(j.products.first), 98);
    await tester.tap(find.text('Progress').last);
    await tester.pumpAndSettle();
    expect(j.summary(7)['done'], 1);
    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    await tap('Gentle cleanse');
    expect(j.left(j.products.first), 100);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Meal planner fills only eligible dishes and persists serving edits',
    (tester) async {
      final j = Journal(fresh());
      j.p['modules'] = ['Food'];
      j.p['exclude'] = 'Rice, Banana';
      j.data['recipes'] = catalog();
      j.data['ready'] = true;
      await tester.pumpWidget(Dayleaf(fixture: j));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Care').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plan meals & shopping'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fill open meals'));
      await tester.pumpAndSettle();
      final RowData plan = j.data['meals'];
      expect(plan.length, 21);
      expect(plan.values.every((r) => eligible(r, j.p)), true);
      await tester.tap(find.text('Breakfast').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change servings'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '2');
      await tester.tap(find.text('Continue').last);
      await tester.pumpAndSettle();
      expect(plan.values.first['servings'], '2');
      await tester.pumpWidget(const SizedBox());
    },
  );
}
