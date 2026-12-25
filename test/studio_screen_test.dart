import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/laser/grbl_machine.dart';
import 'package:vesteera_desktop/screens/studio_screen.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_documents.dart';
import 'support/fake_grbl.dart';
import 'support/fake_pattern_engine.dart';

void main() {
  // The tooltip carries the platform's shortcut label, so match by prefix.
  final laserTooltip = RegExp(r'^Laser job');
  Future<void> pumpStudio(WidgetTester tester, FakePatternEngine engine) {
    return tester.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.light),
        home: StudioScreen(
          engine: engine,
          machine: GrblMachine(finder: FakeGrblFinder()),
        ),
      ),
    );
  }

  testWidgets('studio shows the document panels and layers', (tester) async {
    await pumpStudio(tester, FakePatternEngine());
    await tester.pumpAndSettle();

    expect(find.text('Vesteera Studio'), findsOneWidget);
    // Panel names appear both in the list and in the inspector's name field.
    expect(find.text('Front bodice'), findsWidgets);
    expect(find.text('Back bodice'), findsWidgets);
    expect(find.text('Layers'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
    expect(find.byType(ClipRect), findsWidgets);
    expect(find.text('Page 1 of 1'), findsOneWidget);
    expect(find.byKey(const Key('canvas-h-scroll')), findsOneWidget);
    expect(find.byKey(const Key('canvas-v-scroll')), findsOneWidget);
  });

  testWidgets('the canvas shows one cutting-table page per tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpStudio(tester, FakePatternEngine(piecesPerPage: 1));
    await tester.pumpAndSettle();

    expect(find.text('Page 1'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);
    expect(find.textContaining('Page 1 of'), findsOneWidget);

    await tester.tap(find.text('Page 2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Page 2 of'), findsOneWidget);
  });

  testWidgets('adding a panel updates the panel list', (tester) async {
    await pumpStudio(tester, FakePatternEngine());
    await tester.pumpAndSettle();

    expect(find.text('Panel 3'), findsNothing);

    await tester.tap(find.byTooltip('Add panel'));
    await tester.pumpAndSettle();

    // The new panel is appended and becomes the selected panel.
    expect(find.text('Panel 3'), findsWidgets);
  });

  testWidgets('an oversized panel warns before writing a laser job', (
    tester,
  ) async {
    await pumpStudio(tester, FakePatternEngine(fitsOnBed: false));
    await tester.pumpAndSettle();

    expect(find.text('Too big for the table'), findsOneWidget);
  });

  testWidgets('the laser page previews the job and runs a dry run', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const job =
        'G21\nM5\nG0 X10 Y10\nM3 S800\nG1 F1200\nG1 X70 Y10\nG1 X70 Y50\nM5\nM2\n';
    await pumpStudio(tester, FakePatternEngine(gcode: job));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(laserTooltip));
    await tester.pumpAndSettle();

    expect(find.text('Laser job'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('USB'), findsOneWidget);
    expect(find.text('Bluetooth'), findsOneWidget);
    expect(find.text('Auto-connect'), findsOneWidget);
    expect(find.textContaining('Looking for the laser'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Ready to cut'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ready to cut'), findsOneWidget);
    expect(find.text('G1 X70 Y50'), findsOneWidget);

    await tester.tap(find.byTooltip('Run simulation'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(find.byTooltip('Run simulation'), findsOneWidget);
  });

  testWidgets('a laser job that does not fit cannot be saved', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpStudio(
      tester,
      FakePatternEngine(
        fitsOnBed: false,
        gcode: 'G0 X10 Y10\nM3 S800\nG1 X20 Y20\n',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(laserTooltip));
    await tester.pumpAndSettle();

    expect(find.textContaining('Does not fit the table.'), findsOneWidget);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save G-code'),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('each copy is its own piece, and extra pages are offered', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // One piece to a page, so the garment needs several pages.
    await pumpStudio(tester, FakePatternEngine(piecesPerPage: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(laserTooltip));
    await tester.pumpAndSettle();

    expect(find.text('Page 1'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);
    expect(find.textContaining('Cut page 1, then feed page 2'), findsOneWidget);
    expect(find.text('Save page 1 G-code'), findsOneWidget);

    await tester.tap(find.text('Page 2'));
    await tester.pumpAndSettle();
    expect(find.text('Save page 2 G-code'), findsOneWidget);
    expect(find.textContaining('this is the last page'), findsOneWidget);
  });

  testWidgets('the laser page says what is cut and what is left out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final engine = FakePatternEngine();
    await pumpStudio(tester, engine);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(laserTooltip));
    await tester.pumpAndSettle();

    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Choose device'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('In the cut file'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('In the cut file'), findsOneWidget);
    expect(find.text('Cut outline'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Not cut: on screen only'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Not cut: on screen only'), findsOneWidget);
    expect(find.text('Stitch line'), findsOneWidget);
    expect(find.text('Labels'), findsOneWidget);
    // Marks and punches are off until the tailor asks for them.
    expect(engine.lastOptions!.scoreMarks, isFalse);
    expect(engine.lastOptions!.punchNotches, isFalse);
  });

  testWidgets('saving panels keeps the customer identity and shows it', (
    tester,
  ) async {
    final service = FakeDocumentService(nextSavePath: '/lib/anita.vesteera');
    final engine = FakePatternEngine();
    final saved = <SavedDocument>[];
    final document = MeasurementDocument(
      customerId: 'id-1',
      customerName: 'Anita Rao',
      phone: '98450 12345',
      request: engine.sampleDraftRequest(GarmentKind.sareeBlouse),
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      DocumentsScope(
        hub: DocumentsHub(service: service, recent: InMemoryRecentFiles()),
        child: MaterialApp(
          theme: buildVesteeraTheme(Brightness.light),
          home: StudioScreen(
            engine: engine,
            panels: engine.generateGarment(document.request),
            document: document,
            onSaved: saved.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Anita Rao · 98450 12345'), findsOneWidget);

    await tester.tap(find.byTooltip('Add panel'));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();

    final file = service.files['/lib/anita.vesteera']!;
    expect(file.customerId, 'id-1');
    expect(file.phone, '98450 12345');
    expect(file.customerName, 'Anita Rao');
    expect(file.panels, isNotNull);
    expect(saved.single.document.customerId, 'id-1');
  });
}
