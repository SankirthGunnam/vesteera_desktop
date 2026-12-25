import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/domain/draft_request_ops.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_documents.dart';
import 'support/fake_pattern_engine.dart';
import 'support/fake_studio.dart';

void main() {
  final engine = FakePatternEngine();
  late FakeDocumentService service;
  late FakeStudioSettings studio;
  late List<SavedDocument> savedEvents;

  DraftRequest sample(GarmentKind g) =>
      FakePatternEngine().sampleDraftRequest(g);

  MeasurementDocument doc({
    String id = '',
    String name = '',
    String phone = '',
    GarmentKind garment = GarmentKind.sareeBlouse,
    bool inches = false,
  }) => MeasurementDocument(
    customerId: id,
    customerName: name,
    phone: phone,
    request: sample(garment),
    inches: inches,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 1),
  );

  Future<void> pump(
    WidgetTester tester, {
    MeasurementDocument? draft,
    SavedDocument? initial,
    GarmentKind? startGarment,
    bool withStudio = true,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      DocumentsScope(
        hub: DocumentsHub(
          service: service,
          recent: InMemoryRecentFiles(),
          studio: withStudio ? studio : null,
        ),
        child: MaterialApp(
          theme: buildVesteeraTheme(Brightness.light),
          home: MeasureScreen(
            engine: engine,
            draft: draft,
            initial: initial,
            startGarment: startGarment,
            onSaved: savedEvents.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('save-button')));
    await tester.pumpAndSettle();
  }

  setUp(() {
    service = FakeDocumentService(nextSavePath: '/lib/new.vesteera');
    studio = FakeStudioSettings();
    savedEvents = [];
  });

  group('phone validation', () {
    const table = <String, bool>{
      '': true,
      '   ': true,
      '98450 12345': true,
      '+91 98450 12345': true,
      '(040) 2345-6789': true,
      '1234567': true,
      '123456789012345': true,
      '123456': false,
      '1234567890123456': false,
      'abc': false,
      '98450x12345': false,
      '+ - ( )': false,
    };
    table.forEach((input, ok) {
      test('"$input" is ${ok ? 'valid' : 'rejected'}', () {
        expect(
          validatePhone(input),
          ok ? isNull : 'Phone numbers have 7 to 15 digits',
        );
      });
    });
  });

  testWidgets('a bad phone shows the inline error and blocks saving', (
    tester,
  ) async {
    await pump(tester, draft: doc(id: 'abc'));
    await tester.enterText(find.byKey(const ValueKey('phone-field')), '123');
    await tester.pump();
    expect(find.text('Phone numbers have 7 to 15 digits'), findsOneWidget);

    await save(tester);
    expect(service.files, isEmpty);
  });

  testWidgets('an empty phone does not block saving', (tester) async {
    await pump(
      tester,
      draft: doc(id: 'abc', name: 'Anita Rao'),
    );
    await save(tester);
    expect(service.files['/lib/new.vesteera']?.phone, '');
  });

  testWidgets('saving a legacy document assigns a customerId', (tester) async {
    await pump(
      tester,
      initial: SavedDocument(
        path: '/lib/old.vesteera',
        document: doc(name: 'Old'),
      ),
    );
    await save(tester);
    final saved = service.files['/lib/old.vesteera']!;
    expect(saved.customerId, isNotEmpty);
    expect(savedEvents.single.document.customerId, saved.customerId);
  });

  testWidgets('saving keeps an existing customerId, name and phone', (
    tester,
  ) async {
    await pump(
      tester,
      initial: SavedDocument(
        path: '/lib/anita.vesteera',
        document: doc(id: 'id-1', name: 'Anita Rao', phone: '98450 12345'),
      ),
    );
    expect(
      find.text('Saved customer · changes update their file'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('phone-field')),
      '98450 99999',
    );
    await tester.pump();
    await save(tester);
    final saved = service.files['/lib/anita.vesteera']!;
    expect(saved.customerId, 'id-1');
    expect(saved.customerName, 'Anita Rao');
    expect(saved.phone, '98450 99999');
  });

  testWidgets('a new-garment draft prefills identity but starts blank', (
    tester,
  ) async {
    await pump(
      tester,
      draft: doc(
        id: 'id-9',
        name: 'Anita Rao',
        phone: '98450 12345',
        garment: GarmentKind.kameez,
      ),
      startGarment: GarmentKind.lehenga,
    );
    expect(find.widgetWithText(TextField, 'Anita Rao'), findsOneWidget);
    expect(find.widgetWithText(TextField, '98450 12345'), findsOneWidget);
    expect(find.text('Across back'), findsWidgets); // draft wins: kameez
    // The engine's sample numbers are not shown as if they were measured.
    expect(find.text('0 of 7'), findsOneWidget);
    expect(
      find.text('Saved customer · changes update their file'),
      findsOneWidget,
    );

    // No path yet: the first save goes through Save As and keeps the id.
    await save(tester);
    expect(service.files['/lib/new.vesteera']!.customerId, 'id-9');
  });

  testWidgets('a draft keeps the body numbers copied from an earlier file', (
    tester,
  ) async {
    final base = sample(GarmentKind.kameez);
    await pump(
      tester,
      draft: doc(
        id: 'id-9',
        name: 'Anita Rao',
        garment: GarmentKind.kameez,
      ).copyWith(request: base.copyWith(bustMm: 950, waistMm: 800)),
    );
    expect(find.text('2 of 7'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('field-bust_round')))
          .controller!
          .text,
      '95.0',
    );
  });

  testWidgets('opening a saved file loads its values as measured', (
    tester,
  ) async {
    await pump(
      tester,
      initial: SavedDocument(
        path: '/lib/anita.vesteera',
        document: doc(
          id: 'id-1',
          name: 'Anita Rao',
        ).copyWith(request: sample(GarmentKind.sareeBlouse), inches: true),
      ),
    );
    final bust = tester
        .widget<TextField>(find.byKey(const ValueKey('field-bust_round')))
        .controller!
        .text;
    expect(bust, '36.2');
    expect(find.text('Saved ${_clock(DateTime(2026, 12, 1))}'), findsOneWidget);
    // Nothing changed yet, so nothing is unsaved.
    expect(find.byKey(const ValueKey('unsaved-dot')), findsNothing);
    expect(find.text('Unsaved changes'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('field-bust_round')),
      '37',
    );
    await tester.pump();
    expect(find.text('Unsaved changes'), findsOneWidget);
    expect(find.byKey(const ValueKey('unsaved-dot')), findsOneWidget);

    await save(tester);
    final saved = service.files['/lib/anita.vesteera']!;
    expect(saved.request.bustMm, closeTo(37 * 25.4, 1e-9));
    expect(saved.customerId, 'id-1');
    expect(find.text('Unsaved changes'), findsNothing);
  });

  testWidgets('Cmd S saves from inside a measurement field', (tester) async {
    await pump(
      tester,
      initial: SavedDocument(
        path: '/lib/anita.vesteera',
        document: doc(id: 'id-1', name: 'Anita Rao', inches: true),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('field-waist_round')),
      '30',
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(
      service.files['/lib/anita.vesteera']!.request.waistMm,
      closeTo(30 * 25.4, 1e-9),
    );
  });

  testWidgets('startGarment selects the tab when there is no draft', (
    tester,
  ) async {
    await pump(tester, startGarment: GarmentKind.petticoat);
    expect(find.text('Petticoat length'), findsWidgets);
    expect(find.textContaining('Provisional fields'), findsOneWidget);
  });

  testWidgets('units default from the studio settings', (tester) async {
    studio.defaultInches = true;
    await pump(tester);
    expect(find.text('in'), findsWidgets);
    expect(find.text('cm'), findsOneWidget); // only the segmented button
  });

  testWidgets('a document keeps its own units over the studio default', (
    tester,
  ) async {
    studio.defaultInches = true;
    await pump(tester, draft: doc(id: 'x', inches: false));
    expect(find.text('in'), findsNothing);
  });

  testWidgets('a brand-new customer gets an id and saves into the library', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byKey(const ValueKey('name-field')), 'Kavya');
    await save(tester);
    expect(service.lastInitialDirectory, studio.libraryFolder);
    expect(service.files['/lib/new.vesteera']!.customerId, isNotEmpty);
  });
}

String _clock(DateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = t.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${t.hour < 12 ? 'am' : 'pm'}';
}
