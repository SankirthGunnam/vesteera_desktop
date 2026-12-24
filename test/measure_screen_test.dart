import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/app.dart';

import 'support/fake_pattern_engine.dart';

void main() {
  Future<void> pumpForm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(VesteeraApp(engine: FakePatternEngine()));
    await tester.pumpAndSettle();
  }

  testWidgets('measurement form drafts a garment into the studio', (
    tester,
  ) async {
    await pumpForm(tester);

    expect(find.text('Customer measurements'), findsOneWidget);
    expect(find.text('Saree blouse'), findsOneWidget);
    expect(find.text('Lehenga'), findsOneWidget);

    await tester.ensureVisible(find.text('Generate pattern'));
    await tester.tap(find.text('Generate pattern'));
    await tester.pumpAndSettle();

    expect(find.text('Vesteera Studio'), findsOneWidget);
    expect(find.text('Generated sareeBlouse'), findsWidgets);
  });

  testWidgets('switching garment updates the measurement fields', (
    tester,
  ) async {
    await pumpForm(tester);

    await tester.tap(find.text('Lehenga'));
    await tester.pumpAndSettle();

    expect(find.text('Kali count'), findsOneWidget);
    expect(find.text('Ghera / flare'), findsOneWidget);
  });

  testWidgets('an empty measurement blocks generating and says why', (
    tester,
  ) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'Bust'), '');
    await tester.pump();
    expect(find.text('Enter a number'), findsOneWidget);

    await tester.ensureVisible(find.text('Generate pattern'));
    await tester.tap(find.text('Generate pattern'));
    await tester.pumpAndSettle();

    // Still on the form, with a summary message.
    expect(find.text('Customer measurements'), findsOneWidget);
    expect(find.text('Vesteera Studio'), findsNothing);
    expect(find.textContaining('Fix the highlighted'), findsOneWidget);
  });

  testWidgets('negative and oversized numbers are rejected', (tester) async {
    await pumpForm(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'Waist'), '-4');
    await tester.pump();
    expect(find.text('Cannot be negative'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Waist'), '920');
    await tester.pump();
    expect(find.textContaining('Too large'), findsOneWidget);
  });

  testWidgets('style fields may stay at zero to use the formula', (
    tester,
  ) async {
    await pumpForm(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Front neck depth'),
      '0',
    );
    await tester.pump();
    expect(find.text('Must be more than 0'), findsNothing);
  });

  testWidgets('the default lehenga passes its own validation', (tester) async {
    await pumpForm(tester);

    await tester.tap(find.text('Lehenga'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Generate pattern'));
    await tester.tap(find.text('Generate pattern'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Too large'), findsNothing);
    expect(find.text('Vesteera Studio'), findsOneWidget);
  });
}
