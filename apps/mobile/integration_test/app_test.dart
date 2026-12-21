import 'package:dayleaf/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Fresh local install opens a hair-only profile', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use on this phone'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use on this phone'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip setup'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Skin'), findsNothing);
  });
}
