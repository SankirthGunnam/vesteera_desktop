import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/app.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/domain/draft_request_ops.dart';
import 'package:vesteera_desktop/screens/customers_screen.dart';
import 'package:vesteera_desktop/screens/garments_screen.dart';
import 'package:vesteera_desktop/screens/home_screen.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/screens/settings_screen.dart';
import 'package:vesteera_desktop/screens/table_screen.dart';
import 'package:vesteera_desktop/shell/studio_rail.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';

import '../support/fake_documents.dart';
import '../support/fake_pattern_engine.dart';
import '../support/fake_studio.dart';

void main() {
  late FakePatternEngine engine;
  late FakeDocumentService service;
  late InMemoryRecentFiles recent;
  late FakeCustomerLibrary library;
  late FakeStudioSettings studio;

  MeasurementDocument docFor(LibraryFile f, {double bust = 920}) {
    final now = DateTime(2026, 12, 1);
    return MeasurementDocument(
      customerId: f.customerId,
      customerName: f.customerName,
      phone: f.phone,
      request: engine.sampleDraftRequest(f.garment).copyWith(bustMm: bust),
      createdAt: now,
      updatedAt: now,
    );
  }

  setUp(() {
    engine = FakePatternEngine();
    service = FakeDocumentService();
    recent = InMemoryRecentFiles();
    studio = FakeStudioSettings();
    final files = [
      sampleFile(
        id: 'c1',
        name: 'Kavya Reddy',
        phone: '+91 98450 12345',
        path: '/lib/kavya.vesteera',
      ),
      sampleFile(
        id: 'c2',
        name: 'Anita Rao',
        phone: '+91 99887 76655',
        path: '/lib/anita.vesteera',
        updatedAt: DateTime(2026, 12, 20),
      ),
      sampleFile(
        id: 'c3',
        name: 'Ananya Iyer',
        phone: '+91 90000 11111',
        path: '/lib/ananya.vesteera',
        garment: GarmentKind.lehenga,
        garmentLabel: 'Lehenga',
        updatedAt: DateTime(2026, 12, 10),
      ),
    ];
    library = FakeCustomerLibrary(files);
    for (final f in files) {
      service.files[f.path] = docFor(f, bust: 1100);
    }
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      VesteeraApp(
        engine: engine,
        documents: DocumentsHub(
          service: service,
          recent: recent,
          library: library,
          studio: studio,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool selected(WidgetTester tester, String key) =>
      tester.widget<RailItem>(find.byKey(ValueKey(key))).selected;

  Future<void> search(WidgetTester tester, String query) async {
    await tester.tap(find.byKey(const ValueKey('global-search')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('global-search')), query);
    await tester.pump();
  }

  group('rail', () {
    testWidgets('navigates the sections and marks the current one', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(selected(tester, 'nav-home'), isTrue);
      expect(selected(tester, 'nav-customers'), isFalse);

      final targets = {
        'nav-customers': find.byType(CustomersScreen),
        'nav-garments': find.byType(GarmentsScreen),
        'nav-table': find.byType(TableScreen),
        'nav-settings': find.byType(SettingsScreen),
        'nav-home': find.byType(HomeScreen),
      };
      for (final e in targets.entries) {
        await tester.tap(find.byKey(ValueKey(e.key)));
        await tester.pumpAndSettle();
        expect(e.value, findsOneWidget, reason: e.key);
        expect(selected(tester, e.key), isTrue, reason: e.key);
      }
    });

    testWidgets('keyboard shortcuts switch sections', (tester) async {
      await pump(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pumpAndSettle();
      expect(find.byType(CustomersScreen), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.comma);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    });

    testWidgets('is 232 wide, and collapses to 64 under 1260', (tester) async {
      await pump(tester);
      expect(
        tester.getSize(find.byKey(const ValueKey('studio-rail'))).width,
        232,
      );
      expect(find.text('Garments & patterns'), findsOneWidget);

      await pump(tester, size: const Size(1100, 700));
      expect(
        tester.getSize(find.byKey(const ValueKey('studio-rail'))).width,
        64,
      );
      expect(find.text('Garments & patterns'), findsNothing);
    });

    testWidgets('shows the studio and the live customer count', (tester) async {
      await pump(tester);
      expect(find.text('Lakshmi Tailors'), findsWidgets);
      expect(find.text('Banjara Hills, Hyderabad'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nav-customers')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(find.text('3 customers on this computer'), findsOneWidget);

      library.noteSaved(
        sampleFile(id: 'c9', name: 'Zara Khan', path: '/lib/zara.vesteera'),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nav-customers')),
          matching: find.text('4'),
        ),
        findsOneWidget,
      );
      expect(find.text('4 customers on this computer'), findsOneWidget);
    });

    testWidgets('an unnamed studio offers to be named', (tester) async {
      studio.shopName = '';
      await pump(tester);
      expect(find.text('Name your studio'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('studio-slot')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });

  group('search', () {
    testWidgets('with no query lists the 3 most recent', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('global-search')));
      await tester.pump();
      expect(find.byKey(const ValueKey('search-panel')), findsOneWidget);
      expect(find.byKey(const ValueKey('search-result-c1')), findsOneWidget);
      expect(find.byKey(const ValueKey('search-result-c2')), findsOneWidget);
      expect(find.byKey(const ValueKey('search-result-c3')), findsOneWidget);
    });

    testWidgets('finds by name, by phone digits and by both', (tester) async {
      await pump(tester);
      await search(tester, 'rao');
      expect(find.byKey(const ValueKey('search-result-c2')), findsOneWidget);
      expect(find.byKey(const ValueKey('search-result-c1')), findsNothing);

      await search(tester, '98450');
      expect(find.byKey(const ValueKey('search-result-c1')), findsOneWidget);
      expect(find.byKey(const ValueKey('search-result-c2')), findsNothing);

      await search(tester, 'kavya 9845');
      expect(find.byKey(const ValueKey('search-result-c1')), findsOneWidget);

      await search(tester, 'rao 98450');
      expect(find.byKey(const ValueKey('search-empty')), findsOneWidget);
    });

    testWidgets('says so when nobody matches', (tester) async {
      await pump(tester);
      await search(tester, 'zzz');
      expect(find.text('No customer matches "zzz"'), findsOneWidget);
    });

    testWidgets('arrow keys and Enter open the customer; Esc closes', (
      tester,
    ) async {
      await pump(tester);
      await search(tester, 'an'); // Anita, Ananya
      expect(find.byKey(const ValueKey('search-result-c2')), findsOneWidget);
      expect(find.byKey(const ValueKey('search-result-c3')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('search-panel')), findsNothing);
      final screen = tester.widget<CustomersScreen>(
        find.byType(CustomersScreen),
      );
      expect(screen.initialCustomerId, 'c3');

      await search(tester, 'rao');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search-panel')), findsNothing);
    });

    testWidgets('clicking a result opens that customer', (tester) async {
      await pump(tester);
      await search(tester, 'kavya');
      await tester.tap(find.byKey(const ValueKey('search-result-c1')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CustomersScreen>(find.byType(CustomersScreen))
            .initialCustomerId,
        'c1',
      );
    });

    testWidgets('Cmd/Ctrl+K focuses the field', (tester) async {
      await pump(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(find.byKey(const ValueKey('search-panel')), findsOneWidget);
    });

    testWidgets('"Saved customer" picks a customer, then the garment', (
      tester,
    ) async {
      await pump(tester);
      tester.widget<HomeScreen>(find.byType(HomeScreen)).onStartFromCustomer();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-result-c1')));
      await tester.pumpAndSettle();
      expect(find.text('New garment for Kavya Reddy'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('garment-card-lehenga')));
      await tester.tap(find.byKey(const ValueKey('picker-start')));
      await tester.pumpAndSettle();

      final draft = tester
          .widget<MeasureScreen>(find.byType(MeasureScreen))
          .draft!;
      expect(draft.customerId, 'c1');
      expect(draft.request.garment, GarmentKind.lehenga);
    });
  });

  group('flows', () {
    testWidgets('New measurement: picker, then a form for a new customer', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('new-measurement')));
      await tester.pumpAndSettle();
      expect(find.text('New measurement'), findsWidgets);
      expect(
        find.byKey(const ValueKey('garment-card-sareeBlouse')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('garment-card-kameez')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('picker-start')));
      await tester.pumpAndSettle();

      final screen = tester.widget<MeasureScreen>(find.byType(MeasureScreen));
      expect(screen.draft!.customerId, isNotEmpty);
      expect(screen.draft!.customerName, isEmpty);
      expect(screen.draft!.request.garment, GarmentKind.kameez);
      expect(screen.startGarment, GarmentKind.kameez);
      expect(screen.draft!.inches, studio.defaultInches);
    });

    testWidgets('keys 1-4 choose a garment, Enter starts', (tester) async {
      await pump(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MeasureScreen>(find.byType(MeasureScreen))
            .draft!
            .request
            .garment,
        GarmentKind.petticoat,
      );
    });

    testWidgets('Home tiles skip the picker', (tester) async {
      await pump(tester);
      tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .onStartGarment(GarmentKind.lehenga);
      await tester.pumpAndSettle();
      final draft = tester
          .widget<MeasureScreen>(find.byType(MeasureScreen))
          .draft!;
      expect(draft.request.garment, GarmentKind.lehenga);
      expect(draft.customerId, isNotEmpty);
    });

    testWidgets('New garment keeps the customer and carries the body over', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('nav-customers')));
      await tester.pumpAndSettle();
      final customer = library.customers.firstWhere((c) => c.id == 'c1');
      tester
          .widget<CustomersScreen>(find.byType(CustomersScreen))
          .onNewGarment(customer);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('garment-card-kameez')));
      await tester.tap(find.byKey(const ValueKey('picker-start')));
      await tester.pumpAndSettle();

      final draft = tester
          .widget<MeasureScreen>(find.byType(MeasureScreen))
          .draft!;
      expect(draft.customerId, 'c1');
      expect(draft.customerName, 'Kavya Reddy');
      expect(draft.phone, '+91 98450 12345');
      expect(draft.notes, isEmpty);
      expect(draft.request.garment, GarmentKind.kameez);
      expect(draft.request.bustMm, 1100);
    });

    testWidgets('Re-measure opens the latest file', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('nav-customers')));
      await tester.pumpAndSettle();
      final customer = library.customers.firstWhere((c) => c.id == 'c2');
      tester
          .widget<CustomersScreen>(find.byType(CustomersScreen))
          .onRemeasure(customer);
      await tester.pumpAndSettle();

      final screen = tester.widget<MeasureScreen>(find.byType(MeasureScreen));
      expect(screen.initial!.path, '/lib/anita.vesteera');
      expect(screen.initial!.document.customerId, 'c2');
    });

    testWidgets('opening a readable file goes to the form (no panels)', (
      tester,
    ) async {
      await pump(tester);
      tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .onOpenFile(sampleFile(path: '/lib/kavya.vesteera'));
      await tester.pumpAndSettle();
      expect(find.byType(MeasureScreen), findsOneWidget);
      expect(recent.entries.single.path, '/lib/kavya.vesteera');
    });

    testWidgets('an unreadable file shows why and offers Customers', (
      tester,
    ) async {
      await pump(tester);
      final bad = sampleFile(
        id: '',
        path: '/lib/bad.vesteera',
        error: 'This file is damaged: "bustMm" is missing',
      );
      tester.widget<HomeScreen>(find.byType(HomeScreen)).onOpenFile(bad);
      await tester.pumpAndSettle();
      expect(
        find.text('This file is damaged: "bustMm" is missing'),
        findsOneWidget,
      );
      expect(find.byType(MeasureScreen), findsNothing);
      await tester.tap(find.text('Show in Customers'));
      await tester.pumpAndSettle();
      expect(find.byType(CustomersScreen), findsOneWidget);
    });

    testWidgets('a file that cannot be read on open shows the message', (
      tester,
    ) async {
      await pump(tester);
      tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .onOpenFile(sampleFile(path: '/lib/gone.vesteera'));
      await tester.pumpAndSettle();
      expect(find.text('That file could not be found.'), findsOneWidget);
    });

    testWidgets('returning from the form refreshes the library', (
      tester,
    ) async {
      await pump(tester);
      final before = library.refreshes;
      tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .onStartGarment(GarmentKind.lehenga);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(library.refreshes, greaterThan(before));
    });
  });
}
