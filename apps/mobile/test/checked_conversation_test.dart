import 'package:dayleaf/domain.dart';
import 'package:dayleaf/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Matched two-turn questions exercise the offline Ask UI without any personal permissions',
    (tester) async {
      tester.view.physicalSize = const Size(412, 890);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final j = Journal(
        fresh()
          ..['ready'] = true
          ..['tab'] = 4,
      );
      await tester.pumpWidget(Dayleaf(fixture: j));
      await tester.pumpAndSettle();
      Future<void> check(String prompt, String expected) async {
        await tester.enterText(find.byType(TextField).last, prompt);
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
        expect(find.text('Use local records?'), findsNothing);
        final message = j.data['threads'].last['messages'].last;
        expect(message['text'], contains(expected), reason: prompt);
        expect(message['route'], 'Offline guidance');
        expect(
          find.textContaining(expected, findRichText: true),
          findsWidgets,
          reason: prompt,
        );
      }

      for (final pair in [
        [
          (
            'Bottle A costs 500 rupees for 50 ml. B costs 360 for 30 ml. Which costs less per ml?',
            'Lower unit price · A',
          ),
          ('Which bottle has a lower total price?', 'Lower total price · B'),
        ],
        [
          (
            'A lists nicotinamide. B has an unreadable label. Nicotinamide means niacinamide. Which lists niacinamide?',
            'A lists niacinamide',
          ),
          ('Can we be certain B has none?', 'B is unknown'),
        ],
        [
          (
            'Monday is December 21, 2026. Name this Wednesday and Sunday by date.',
            'Wed · 2026-12-23\nSun · 2026-12-27',
          ),
          (
            'Move only that Sunday to the preceding Saturday. What date is it?',
            'Sat · 2026-12-26',
          ),
        ],
        [
          (
            'Two new bottles cost 400 rupees each. With 600 rupees available, can I buy both?',
            'Over budget by ₹200',
          ),
          (
            'If I use one I already own, what does the one new bottle cost?',
            'One new bottle costs ₹400',
          ),
        ],
        [
          (
            'Mere paas 5 minute hain. A locked step takes 6 minutes. Does it fit?',
            '1 minute aur',
          ),
          ('Do I need an extra minute?', '1 minute aur'),
        ],
        [
          (
            'Two days logged comfortable and five missing. How many days of evidence are there?',
            '2 days of evidence · 5 missing',
          ),
          ('Can you infer what happened on missing days?', 'cannot infer'),
        ],
      ]) {
        await tester.tap(find.byTooltip('New chat'));
        await tester.pumpAndSettle();
        for (final turn in pair) {
          await check(turn.$1, turn.$2);
        }
      }
      expect(j.data['threads'], hasLength(6));
      expect(j.data['calendar'], isNull);
      expect(j.data['assistant']['groups'], isEmpty);
    },
  );
}
