import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/app.dart';

import 'support/fake_pattern_engine.dart';

void main() {
  testWidgets('studio shows the document panels and layers', (tester) async {
    await tester.pumpWidget(VesteeraApp(engine: FakePatternEngine()));
    await tester.pumpAndSettle();

    expect(find.text('Vesteera Studio'), findsOneWidget);
    // Panel names appear both in the list and in the inspector's name field.
    expect(find.text('Front bodice'), findsWidgets);
    expect(find.text('Back bodice'), findsWidgets);
    expect(find.text('Layers'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('adding a panel updates the panel list', (tester) async {
    await tester.pumpWidget(VesteeraApp(engine: FakePatternEngine()));
    await tester.pumpAndSettle();

    expect(find.text('Panel 3'), findsNothing);

    await tester.tap(find.byTooltip('Add panel'));
    await tester.pumpAndSettle();

    // The new panel is appended and becomes the selected panel.
    expect(find.text('Panel 3'), findsWidgets);
  });

  testWidgets('an oversized panel warns before writing a laser job', (tester) async {
    await tester.pumpWidget(
      VesteeraApp(engine: FakePatternEngine(fitsOnBed: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Does not fit the bed'), findsOneWidget);
  });
}