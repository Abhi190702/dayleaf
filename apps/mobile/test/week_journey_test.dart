import 'dart:io';
import 'package:flutter/services.dart' show FontLoader, ByteData;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:dayleaf/domain.dart';
import 'package:dayleaf/main.dart';
import 'package:dayleaf/vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'week_test.dart' show setup, make;

void main() {
  testWidgets('Approve selected week, see reminder minutes and undo from Care', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final j = setup();
    j.data['ready'] = true;
    if (const bool.fromEnvironment('DAYLEAF_CAPTURE')) {
      await tester.runAsync(() async {
        final dir =
            '${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts';
        for (final entry in {
          'Roboto': [
            'roboto-regular.ttf',
            'roboto-medium.ttf',
            'roboto-bold.ttf',
          ],
          'MaterialIcons': ['materialicons-regular.otf'],
        }.entries) {
          final loader = FontLoader(entry.key);
          for (final f in entry.value) {
            loader.addFont(
              File(
                '$dir/$f',
              ).readAsBytes().then((b) => ByteData.sublistView(b)),
            );
          }
          await loader.load();
        }
      });
    }
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: Dayleaf(fixture: j),
      ),
    );
    Future<void> capture(String name) async {
      if (!const bool.fromEnvironment('DAYLEAF_CAPTURE')) return;
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final frame = await render.toImage(pixelRatio: 1.5);
        final png = await frame.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '../../docs/screens/$name.png',
        ).writeAsBytes(png!.buffer.asUint8List());
        frame.dispose();
      });
    }

    await tester.pumpAndSettle();
    Future<void> seek(Finder target) async {
      await tester.scrollUntilVisible(
        target,
        270,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
        maxScrolls: 26,
      );
      await tester.pumpAndSettle();
    }

    Future<void> choose(String text) async {
      final target = find.text(text);
      await seek(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Care').last);
    await tester.pumpAndSettle();
    await capture('week-care');
    await choose('Plan seven days');
    await capture('week-editor');
    final field = find.widgetWithText(
      TextFormField,
      'Morning skin reminder · HH:mm',
    );
    await seek(field);
    await tester.enterText(field, '07:30');
    await choose('Preview changes');
    expect(find.text('Your week'), findsOneWidget);
    await capture('week-review');
    expect(j.data['receipt'], isNull);
    await choose('Apply selected changes');
    expect(j.data['receipt'], isNotNull);
    expect(reminderTimes(j), contains('2026:12:22:7:30'));
    await choose('Undo week changes');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(j.data['receipt'], isNull);
    expect(j.events, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'A19 encrypted schema 1 backup roundtrip before and after week',
    () async {
      final j = setup();
      j.data['threads'] = [
        {
          'id': 'thread',
          'messages': [
            {'text': 'Synthetic', 'role': 'user'},
          ],
        },
      ];
      j.data['hourMorning'] = '9';
      j.record(j.plan(j.today).first, j.today, 'Done');
      final key = await cipher.newSecretKey();
      final legacy = await openBox(await seal(j.data, key), key);
      expect(legacy, j.data);
      final upgraded = Journal(legacy, clock: j.now);
      final plan = make(upgraded);
      final next = plan.prepare(upgraded, 'guest');
      final restored = await openBox(await seal(next, key), key);
      expect(restored, next);
      expect(restored['events'], j.events);
      expect(restored['threads'], j.data['threads']);
      expect(restored['hourMorning'], '9');
    },
  );
}
