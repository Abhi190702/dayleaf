import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dayleaf/main.dart';
import 'domain_test.dart' show sample;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final home =
        Platform.environment['FLUTTER_ROOT'] ??
        File(
          Platform.resolvedExecutable,
        ).parent.parent.parent.parent.parent.parent.path;
    for (final font in {
      'Roboto': 'roboto-regular.ttf',
      'DayleafBold': 'roboto-bold.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final file = File(
        '$home/bin/cache/artifacts/material_fonts/${font.value}',
      );
      if (file.existsSync()) {
        final loader = FontLoader(
          font.key == 'DayleafBold' ? 'Roboto' : font.key,
        )..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        await loader.load();
      }
    }
  });
  for (final dark in [false, true]) {
    testWidgets('Offline navigation and visuals, dark=$dark', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      final root = GlobalKey();
      final j = sample();
      j.approve(j.propose(), j.today);
      j.data['theme'] = dark ? 'Dark' : 'Light';
      j.data['ready'] = true;
      await tester.pumpWidget(
        RepaintBoundary(
          key: root,
          child: Dayleaf(fixture: j),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> shot(String key) async {
        if (!const bool.fromEnvironment('SHOTS')) return;
        final boundary =
            root.currentContext!.findRenderObject() as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: 2);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          await Directory('../../docs/screens').create(recursive: true);
          await File(
            '../../docs/screens/$key.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          img.dispose();
        });
      }

      await shot(dark ? 'dark' : 'today');
      await tester.tap(find.text('Gentle cleanse'));
      await tester.pumpAndSettle();
      expect(j.left(j.products.first), 98);
      await tester.tap(find.text('Gentle cleanse'));
      await tester.pumpAndSettle();
      expect(j.left(j.products.first), 100);
      for (final tab in ['Care', 'Shelf', 'Progress', 'Ask']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        if (!dark) await shot(tab.toLowerCase());
        if (tab == 'Care' || tab == 'Shelf') {
          await tester.tap(
            find.text(tab == 'Care' ? 'Edit routine' : 'Cloud wash').first,
          );
          await tester.pumpAndSettle();
          if (!dark) await shot(tab == 'Care' ? 'plan' : 'product');
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('Small onboarding and hair-only navigation', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    final j = sample();
    j.p['modules'] = ['Hair'];
    await tester.pumpWidget(Dayleaf(fixture: j));
    await tester.pumpAndSettle();
    expect(find.text('Skip setup'), findsOneWidget);
    await tester.tap(find.text('Skip setup'));
    await tester.pumpAndSettle();
    expect(find.text('Choose care areas'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
