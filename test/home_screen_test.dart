import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/home_screen.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_studio.dart';

final now = DateTime(2026, 12, 25, 10, 0);

void main() {
  group('helpers', () {
    test('relativeSavedLabel', () {
      String l(DateTime t) => relativeSavedLabel(t, now);
      expect(l(DateTime(2026, 12, 25, 9, 59, 40)), 'Just now');
      expect(l(DateTime(2026, 12, 25, 9, 45)), '15 min ago');
      expect(l(DateTime(2026, 12, 25, 0, 5)), 'Today, 12:05 am');
      expect(l(DateTime(2026, 12, 24, 18, 42)), 'Yesterday, 6:42 pm');
      expect(l(DateTime(2026, 12, 22, 8)), '22 Dec');
      expect(l(DateTime(2025, 12, 22, 8)), '22 Dec 2025');
    });
    test('formatCm and date and ellipsis', () {
      expect(formatCm(920), '92.0');
      expect(formatCm(null), '—');
      expect(formatCm(0), '—');
      expect(formatLongDate(now), 'Friday 25 December 2026');
      final s = middleEllipsis(
        '/Users/someone/Documents/Studio/Customers/Vesteera',
        24,
      );
      expect(s.length, 24);
      expect(s, contains('…'));
      expect(middleEllipsis('/short'), '/short');
    });
  });

  group('screen', () {
    late List<String> log;
    late FakeStudioSettings studio;

    Future<void> pump(
      WidgetTester tester,
      FakeCustomerLibrary lib, {
      Size size = const Size(1440, 900),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      log = [];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildVesteeraTheme(Brightness.dark),
          home: Scaffold(
            body: HomeScreen(
              library: lib,
              studio: studio,
              clock: () => now,
              onStartGarment: (g) => log.add('start ${g.name}'),
              onStartFromCustomer: () => log.add('saved'),
              onOpenFile: (f) => log.add('open ${f.customerName}'),
              onAllCustomers: () => log.add('all'),
              onOpenTable: () => log.add('table'),
              onOpenSettings: () => log.add('settings'),
            ),
          ),
        ),
      );
    }

    List<LibraryFile> people(int n) => [
      for (var i = 0; i < n; i++)
        sampleFile(
          id: 'c$i',
          name: i == 0 ? 'Kavya Reddy' : 'Customer Number$i',
          path: '/lib/$i.vesteera',
          updatedAt: DateTime(
            2026,
            12,
            24,
            18,
            42,
          ).subtract(Duration(hours: i * 7)),
          bust: i == 1 ? null : 920,
        ),
    ];

    setUp(() => studio = FakeStudioSettings());

    for (final size in const [
      Size(1440, 900),
      Size(1100, 700),
      Size(900, 600),
      Size(600, 800),
    ]) {
      testWidgets('populated has no overflow at $size', (tester) async {
        await pump(tester, FakeCustomerLibrary(people(30)), size: size);
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -2000),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
      testWidgets('empty has no overflow at $size', (tester) async {
        await pump(tester, FakeCustomerLibrary([]), size: size);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('header, cards, rows and status strip', (tester) async {
      await pump(tester, FakeCustomerLibrary(people(4)));
      expect(find.text('Lakshmi Tailors'), findsOneWidget);
      expect(find.text('4 customers · 4 files'), findsOneWidget);
      expect(find.text('Friday 25 December 2026'), findsOneWidget);
      expect(find.text('7 measurements'), findsNWidgets(2));
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Measurements only'), findsWidgets);
      expect(find.textContaining('saved yesterday, 6:42 pm'), findsOneWidget);
      expect(find.text('900 × 600 mm'), findsOneWidget);
      expect(find.text('4 files'), findsOneWidget); // saved this month
      expect(find.text('4 more than November'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
    });

    testWidgets('blank shop name falls back', (tester) async {
      studio.shopName = '';
      await pump(tester, FakeCustomerLibrary(people(1)));
      expect(find.text('Your studio'), findsOneWidget);
    });

    testWidgets('callbacks fire', (tester) async {
      await pump(tester, FakeCustomerLibrary(people(4)));
      await tester.tap(find.text('Lehenga'));
      await tester.tap(find.text('Saved customer'));
      await tester.tap(find.text('All customers'));
      await tester.tap(find.text('Change'));
      await tester.tap(find.text('Cutting table & laser'));
      await tester.tap(find.text('Open settings'));
      await tester.tap(find.text('Resume'));
      await tester.tap(find.text('Customer Number2').last);
      expect(log, [
        'start lehenga', 'saved', 'all', 'table', 'table', 'settings',
        'open Kavya Reddy', 'open Customer Number2', //
      ]);
    });

    testWidgets('Enter on a focused row opens it', (tester) async {
      await pump(tester, FakeCustomerLibrary(people(4)));
      for (var i = 0; i < 30 && log.isEmpty; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        if (i > 6) await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      }
      expect(log, isNotEmpty);
      expect(log.first, startsWith('open '));
    });

    testWidgets('first-run empty state', (tester) async {
      await pump(tester, FakeCustomerLibrary([]));
      expect(find.text('Your studio is ready'), findsOneWidget);
      expect(find.text('Saree blouse'), findsOneWidget);
      expect(find.textContaining('could not be read'), findsNothing);
      await tester.tap(find.text('Choose data folder'));
      await tester.tap(find.text('Open a customer file'));
      await tester.tap(find.text('Kameez'));
      expect(log, ['settings', 'all', 'start kameez']);
    });

    testWidgets('empty with unreadable files warns', (tester) async {
      await pump(
        tester,
        FakeCustomerLibrary(
          [],
          unreadable: [sampleFile(error: 'bad', id: '')],
        ),
      );
      expect(find.text('1 file could not be read'), findsOneWidget);
      await tester.tap(find.text('See which'));
      expect(log, ['all']);
    });

    testWidgets('rebuilds when the library changes', (tester) async {
      final lib = FakeCustomerLibrary([]);
      await pump(tester, lib);
      expect(find.text('Your studio is ready'), findsOneWidget);
      lib.noteSaved(sampleFile());
      await tester.pump();
      expect(find.text('Your studio is ready'), findsNothing);
      expect(find.text('1 customer · 1 file'), findsOneWidget);
    });
  });
}
