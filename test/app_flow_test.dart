import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/app.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/domain/draft_request_ops.dart';
import 'package:vesteera_desktop/screens/home_screen.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/screens/studio_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_documents.dart';
import 'support/fake_pattern_engine.dart';
import 'support/fake_studio.dart';

/// A tiny home with buttons wired to [AppFlow], standing in for the dashboard.
class _Home extends StatelessWidget {
  const _Home(this.flow);

  final AppFlow flow;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          onPressed: () => flow.newMeasurement(context),
          child: const Text('flow-new'),
        ),
        TextButton(
          onPressed: () => flow.openFile(context),
          child: const Text('flow-open'),
        ),
        for (final entry in flow.hub.recent.entries)
          TextButton(
            onPressed: () => flow.openRecent(context, entry),
            child: Text('recent ${entry.path}'),
          ),
      ],
    ),
  );
}

void main() {
  late FakePatternEngine engine;
  late FakeDocumentService service;
  late InMemoryRecentFiles recent;

  setUp(() {
    engine = FakePatternEngine();
    service = FakeDocumentService();
    recent = InMemoryRecentFiles();
  });

  void useBigWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget app({bool withScope = true, AppFlow? flow}) {
    final hub = DocumentsHub(
      service: service,
      recent: recent,
      library: FakeCustomerLibrary([]),
      studio: FakeStudioSettings(),
    );
    final f = flow ?? AppFlow(engine: engine, hub: hub);
    final materialApp = MaterialApp(
      theme: buildVesteeraTheme(Brightness.dark),
      home: Builder(builder: (context) => _Home(f)),
    );
    return withScope
        ? DocumentsScope(hub: hub, child: materialApp)
        : materialApp;
  }

  MeasurementDocument sampleDocument({
    String name = 'Anita Rao',
    GarmentKind garment = GarmentKind.sareeBlouse,
    bool inches = false,
    List<dynamic>? panels,
  }) {
    final now = DateTime(2026, 1, 2);
    return MeasurementDocument(
      customerName: name,
      notes: 'Silk, loose fit',
      request: engine.sampleDraftRequest(garment).copyWith(bustMm: 1016),
      inches: inches,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> openNewMeasurement(WidgetTester tester) async {
    await tester.tap(find.text('flow-new'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-start')));
    await tester.pumpAndSettle();
  }

  testWidgets('new measurement: name, Save as, file written, recents updated', (
    tester,
  ) async {
    useBigWindow(tester);
    service.nextSavePath = '/files/anita.vesteera';
    await tester.pumpWidget(app());
    await openNewMeasurement(tester);

    await tester.enterText(
      find.byKey(const ValueKey('name-field')),
      'Anita Rao',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('unsaved-dot')), findsOneWidget);
    expect(find.text('Unsaved changes'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();

    expect(service.files['/files/anita.vesteera']?.customerName, 'Anita Rao');
    expect(recent.entries.single.path, '/files/anita.vesteera');
    expect(find.text('Saved'), findsOneWidget);
    expect(find.byKey(const ValueKey('unsaved-dot')), findsNothing);

    // A second save goes to the same file without asking again.
    service.nextSavePath = '/files/other.vesteera';
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
    expect(service.files.keys, ['/files/anita.vesteera']);
    expect(service.writes, 2);
  });

  testWidgets('Cmd/Ctrl+S saves from the form', (tester) async {
    useBigWindow(tester);
    service.nextSavePath = '/files/a.vesteera';
    await tester.pumpWidget(app());
    await openNewMeasurement(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(service.files, contains('/files/a.vesteera'));
  });

  testWidgets('an invalid field is reported and nothing is saved', (
    tester,
  ) async {
    useBigWindow(tester);
    service.nextSavePath = '/files/a.vesteera';
    await tester.pumpWidget(app());
    await openNewMeasurement(tester);

    await tester.enterText(find.byKey(const ValueKey('phone-field')), '123');
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Phone numbers have 7 to 15 digits'), findsOneWidget);
    expect(find.textContaining('Fix the phone number'), findsOneWidget);
    expect(service.files, isEmpty);
  });

  testWidgets('open recent restores the measurements, units and name', (
    tester,
  ) async {
    useBigWindow(tester);
    service.files['/files/anita.vesteera'] = sampleDocument(inches: true);
    await recent.record(
      SavedDocument(
        path: '/files/anita.vesteera',
        document: service.files['/files/anita.vesteera']!,
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('recent /files/anita.vesteera'));
    await tester.pumpAndSettle();

    expect(find.byType(MeasureScreen), findsOneWidget);
    expect(find.text('Anita Rao'), findsWidgets);
    expect(find.text('Silk, loose fit'), findsOneWidget);
    // 1016 mm shown in inches.
    final bust = tester.widget<TextField>(
      find.byKey(const ValueKey('field-bust_round')),
    );
    expect(bust.controller!.text, '40.0');
    expect(find.byKey(const ValueKey('unsaved-dot')), findsNothing);
  });

  testWidgets('a document with panels opens straight in the studio', (
    tester,
  ) async {
    useBigWindow(tester);
    final panels = engine.generateGarment(
      engine.sampleDraftRequest(GarmentKind.kameez),
    );
    service.files['/files/p.vesteera'] = sampleDocument().copyWith(
      panels: panels,
    );
    await recent.record(
      SavedDocument(
        path: '/files/p.vesteera',
        document: service.files['/files/p.vesteera']!,
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('recent /files/p.vesteera'));
    await tester.pumpAndSettle();

    expect(find.byType(StudioScreen), findsOneWidget);
    expect(find.text('Generated kameez'), findsWidgets);
    expect(find.text('Anita Rao — Saree blouse'), findsOneWidget);
  });

  testWidgets('saving in the studio writes the edited panels', (tester) async {
    useBigWindow(tester);
    final panels = engine.generateGarment(
      engine.sampleDraftRequest(GarmentKind.sareeBlouse),
    );
    service.files['/files/p.vesteera'] = sampleDocument().copyWith(
      panels: panels,
    );
    await recent.record(
      SavedDocument(
        path: '/files/p.vesteera',
        document: service.files['/files/p.vesteera']!,
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('recent /files/p.vesteera'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('unsaved-dot')), findsNothing);
    await tester.tap(find.byTooltip('Add panel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('unsaved-dot')), findsOneWidget);

    await tester.tap(find.byTooltip(RegExp(r'^Save \(')));
    await tester.pumpAndSettle();

    expect(service.files['/files/p.vesteera']!.panels, hasLength(2));
    expect(find.byKey(const ValueKey('unsaved-dot')), findsNothing);
    expect(find.text('Saved'), findsOneWidget);
  });

  group('unsaved changes prompt', () {
    Future<void> editAndGoBack(WidgetTester tester) async {
      useBigWindow(tester);
      service.nextSavePath = '/files/a.vesteera';
      await tester.pumpWidget(app());
      await openNewMeasurement(tester);
      await tester.enterText(find.byKey(const ValueKey('name-field')), 'Meena');
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Save changes?'), findsOneWidget);
    }

    testWidgets('Cancel stays on the form', (tester) async {
      await editAndGoBack(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(MeasureScreen), findsOneWidget);
      expect(service.files, isEmpty);
    });

    testWidgets('Discard leaves without saving', (tester) async {
      await editAndGoBack(tester);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(MeasureScreen), findsNothing);
      expect(service.files, isEmpty);
    });

    testWidgets('Save saves, then leaves', (tester) async {
      await editAndGoBack(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.byType(MeasureScreen), findsNothing);
      expect(service.files['/files/a.vesteera']?.customerName, 'Meena');
    });

    testWidgets('a clean form leaves without asking', (tester) async {
      useBigWindow(tester);
      await tester.pumpWidget(app());
      await openNewMeasurement(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Save changes?'), findsNothing);
      expect(find.byType(MeasureScreen), findsNothing);
    });

    testWidgets('studio asks too, and Discard leaves', (tester) async {
      useBigWindow(tester);
      service.files['/files/p.vesteera'] = sampleDocument().copyWith(
        panels: engine.generateGarment(
          engine.sampleDraftRequest(GarmentKind.sareeBlouse),
        ),
      );
      await recent.record(
        SavedDocument(
          path: '/files/p.vesteera',
          document: service.files['/files/p.vesteera']!,
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('recent /files/p.vesteera'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add panel'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Save changes?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(StudioScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(StudioScreen), findsNothing);
      expect(service.files['/files/p.vesteera']!.panels, hasLength(1));
    });
  });

  testWidgets('an unreadable recent file says why and offers removal', (
    tester,
  ) async {
    useBigWindow(tester);
    await recent.record(
      SavedDocument(path: '/files/gone.vesteera', document: sampleDocument()),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('recent /files/gone.vesteera'));
    await tester.pumpAndSettle();

    expect(find.text('That file could not be found.'), findsOneWidget);
    await tester.tap(find.text('Remove from recent'));
    await tester.pumpAndSettle();
    expect(recent.entries, isEmpty);
  });

  testWidgets('Open file... opens what the dialog picked', (tester) async {
    useBigWindow(tester);
    service.files['/files/x.vesteera'] = sampleDocument(name: 'Zara');
    service.nextOpenPath = '/files/x.vesteera';
    await tester.pumpWidget(app());
    await tester.tap(find.text('flow-open'));
    await tester.pumpAndSettle();

    expect(find.byType(MeasureScreen), findsOneWidget);
    expect(recent.entries.single.path, '/files/x.vesteera');
  });

  testWidgets(
    'VesteeraApp opens the studio home with a library, else the form',
    (tester) async {
      useBigWindow(tester);
      await tester.pumpWidget(
        VesteeraApp(
          engine: engine,
          documents: DocumentsHub(
            service: service,
            recent: recent,
            library: FakeCustomerLibrary([]),
            studio: FakeStudioSettings(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.pumpWidget(VesteeraApp(engine: engine));
      await tester.pumpAndSettle();
      expect(find.byType(MeasureScreen), findsOneWidget);
    },
  );

  testWidgets('without a DocumentsScope the form cannot save and never asks', (
    tester,
  ) async {
    useBigWindow(tester);
    await tester.pumpWidget(app(withScope: false));
    await openNewMeasurement(tester);

    expect(find.byKey(const ValueKey('save-button')), findsNothing);
    expect(find.text('New pattern'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('field-bust_round')),
      '95',
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Save changes?'), findsNothing);
    expect(find.byType(MeasureScreen), findsNothing);
  });
}
