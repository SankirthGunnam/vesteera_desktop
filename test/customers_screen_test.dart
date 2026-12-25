import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/customers_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_studio.dart';

LibraryFile _f(
  String id,
  String name,
  String phone,
  int day, {
  String label = 'Saree blouse',
  GarmentKind kind = GarmentKind.sareeBlouse,
  double? bust = 920,
  String notes = '',
  String? error,
  String? path,
}) => sampleFile(
  id: id,
  name: name,
  phone: phone,
  garment: kind,
  garmentLabel: label,
  updatedAt: DateTime(2026, 12, day, 10, 5),
  notes: notes,
  bust: bust,
  error: error,
  path: path ?? '/lib/$id-$label.vesteera',
);

List<LibraryFile> _files() => [
  _f(
    'c1',
    'Kavya Reddy',
    '+91 98450 12345',
    24,
    notes: 'Raw silk, deep back neck',
  ),
  _f(
    'c2',
    'Ananya Iyer',
    '98860 11111',
    23,
    label: 'Lehenga',
    bust: null,
    notes: 'Wedding 14 Jan',
  ),
  _f('c3', 'Meera Pillai', '91234 56789', 22, label: 'Kameez'),
  _f('c4', 'Priya Nair', '90000 10001', 20),
  _f('c5', 'Sunita Deshmukh', '90000 10002', 19, label: 'Petticoat'),
  _f('c6', 'Farhana Sheikh', '90000 10003', 17, label: 'Kameez'),
  _f('c7', 'Lakshmi Venkatesh', '+91 90000 10004', 15),
  _f('c7', 'Lakshmi Venkatesh', '+91 90000 10004', 3, label: 'Lehenga'),
  _f('c7', 'Lakshmi Venkatesh', '+91 90000 10004', 1, label: 'Kameez'),
  _f('c8', 'Anita Rao', '80000 20001', 12),
  _f('c9', 'Anita Rao', '80000 20002', 11),
  _f('c10', 'Divya Menon', '90000 10006', 9, label: 'Lehenga'),
  _f('c11', 'Rukmini Joshi', '90000 10007', 6),
  _f('c12', 'Shabnam Ansari', '90000 10008', 2, label: 'Kameez'),
  _f('c13', 'Revathi Subramanian', '90000 10009', 5, label: 'Petticoat'),
  _f('c14', 'Pooja Agarwal', '90000 10010', 4),
];

Future<FakeCustomerLibrary> _pump(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  List<LibraryFile>? files,
  List<LibraryFile> unreadable = const [],
  void Function(LibraryFile)? onOpen,
  void Function(Customer)? onNew,
  void Function(Customer)? onRemeasure,
  VoidCallback? onChoose,
  String initialQuery = '',
  String? initialId,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final lib = FakeCustomerLibrary(files ?? _files(), unreadable: unreadable);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildVesteeraTheme(Brightness.dark),
      home: Scaffold(
        body: CustomersScreen(
          library: lib,
          onOpenFile: onOpen ?? (_) {},
          onNewGarment: onNew ?? (_) {},
          onRemeasure: onRemeasure ?? (_) {},
          onChooseFolder: onChoose ?? () {},
          initialQuery: initialQuery,
          initialCustomerId: initialId,
        ),
      ),
    ),
  );
  await tester.pump();
  return lib;
}

Finder _row(String id) => find.byKey(ValueKey('customer-row-$id'));
Finder get _filter => find.byKey(const ValueKey('customer-filter'));

List<String> _order(WidgetTester tester) => [
  for (final e
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('customer-row-'),
          )
          .evaluate())
    (e.widget.key as ValueKey<String>).value.substring('customer-row-'.length),
];

void main() {
  testWidgets('shows header counts and rows', (tester) async {
    await _pump(tester);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('14 customers · 16 files, newest first'), findsOneWidget);
    expect(_row('c1'), findsOneWidget);
    expect(find.text('—'), findsWidgets); // Ananya has no bust
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter by name, phone digits and both', (tester) async {
    await _pump(tester);
    await tester.enterText(_filter, 'kavya');
    await tester.pump();
    expect(_order(tester), ['c1']);

    await tester.enterText(_filter, '+91 98450');
    await tester.pump();
    expect(_order(tester), ['c1']);

    await tester.enterText(_filter, '9845012345');
    await tester.pump();
    expect(_order(tester), ['c1']);

    // Same name, different phones: name alone finds both, both together one.
    await tester.enterText(_filter, 'anita');
    await tester.pump();
    expect(_order(tester), ['c8', 'c9']);
    await tester.enterText(_filter, 'anita 20002');
    await tester.pump();
    expect(_order(tester), ['c9']);

    // Notes are searched too.
    await tester.enterText(_filter, 'wedding');
    await tester.pump();
    expect(_order(tester), ['c2']);
  });

  testWidgets(
    'initialQuery fills the filter and initialCustomerId opens drawer',
    (tester) async {
      await _pump(tester, initialQuery: 'meera', initialId: 'c3');
      expect(_order(tester), ['c3']);
      expect(find.byKey(const ValueKey('customer-drawer')), findsOneWidget);
    },
  );

  testWidgets('garment chips filter and show counts', (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('chip-Lehenga')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chip-Lehenga')));
    await tester.pump();
    // c2, c10, and c7 (has a Lehenga file).
    expect(_order(tester).toSet(), {'c2', 'c10', 'c7'});
    await tester.tap(find.byKey(const ValueKey('chip-Lehenga')));
    await tester.pump();
    expect(_order(tester).length, 14);
    await tester.tap(find.byKey(const ValueKey('chip-Kameez')));
    await tester.pump();
    expect(_order(tester).toSet(), {'c3', 'c6', 'c7', 'c12'});
  });

  testWidgets('sort menu and column headers change the order', (tester) async {
    await _pump(tester);
    expect(_order(tester).first, 'c1');
    await tester.tap(find.byKey(const ValueKey('sort-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name A–Z').last);
    await tester.pumpAndSettle();
    expect(_order(tester).first, 'c2'); // Ananya before Anita
    await tester.tap(find.text('Name').first);
    await tester.pump();
    expect(_order(tester).first, 'c5'); // Z–A: Sunita
  }, skip: false);

  testWidgets('Oldest first reverses', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Last saved').last);
    await tester.pump();
    expect(_order(tester).first, 'c12'); // saved on the 2nd
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
  });

  testWidgets('selecting opens drawer with files; footer callbacks', (
    tester,
  ) async {
    LibraryFile? opened;
    Customer? made, re;
    await _pump(
      tester,
      onOpen: (f) => opened = f,
      onNew: (c) => made = c,
      onRemeasure: (c) => re = c,
    );
    expect(find.byKey(const ValueKey('customer-drawer')), findsNothing);
    await tester.tap(_row('c7'));
    await tester.pump();
    expect(find.byKey(const ValueKey('customer-drawer')), findsOneWidget);
    expect(find.text('current'), findsOneWidget);
    expect(find.text('Files'), findsOneWidget);

    await tester.tap(find.text('Open in studio'));
    expect(opened?.customerId, 'c7');
    expect(opened?.garmentLabel, 'Saree blouse');
    await tester.tap(find.text('New garment'));
    expect(made?.id, 'c7');
    await tester.tap(find.text('Re-measure'));
    expect(re?.id, 'c7');

    // A non-latest file opens that file.
    await tester.tap(find.text('Kameez').last);
    expect(opened?.garmentLabel, 'Kameez');
  });

  testWidgets('keyboard: arrows, Enter, Esc', (tester) async {
    LibraryFile? opened;
    await _pump(tester, onOpen: (f) => opened = f);
    await tester.tap(_row('c1'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.text('Ananya Iyer'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened?.customerId, 'c2');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened?.customerId, 'c1');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(const ValueKey('customer-drawer')), findsNothing);
  });

  testWidgets('no results and clear filter', (tester) async {
    await _pump(tester);
    await tester.enterText(_filter, 'xyz');
    await tester.pump();
    expect(find.text("No customers match 'xyz'"), findsOneWidget);
    await tester.tap(find.text('Clear filter').last);
    await tester.pump();
    expect(_order(tester).length, 14);
  });

  testWidgets('empty library offers Choose data folder', (tester) async {
    var chosen = 0;
    await _pump(tester, files: [], onChoose: () => chosen++);
    expect(find.text('No customers yet'), findsOneWidget);
    await tester.tap(find.text('Choose data folder'));
    expect(chosen, 1);
  });

  testWidgets('unreadable banner expands to reasons', (tester) async {
    await _pump(
      tester,
      unreadable: [
        _f(
          '',
          '',
          '',
          1,
          error: 'Not a Vesteera file (bad JSON)',
          path: '/lib/bad.vesteera',
        ),
      ],
    );
    expect(find.text('1 file could not be opened'), findsOneWidget);
    expect(find.text('bad.vesteera', findRichText: true), findsNothing);
    await tester.tap(find.text('1 file could not be opened'));
    await tester.pump();
    expect(
      find.textContaining('Not a Vesteera file', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('selected customer vanishing closes the drawer', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lib = _Vanishing(_files());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: Scaffold(
          body: CustomersScreen(
            library: lib,
            onOpenFile: (_) {},
            onNewGarment: (_) {},
            onRemeasure: (_) {},
            onChooseFolder: () {},
            initialCustomerId: 'c14',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('customer-drawer')), findsOneWidget);
    lib.hide('c14');
    await tester.pump();
    expect(find.byKey(const ValueKey('customer-drawer')), findsNothing);
    expect(_row('c14'), findsNothing);
  });

  for (final size in [
    const Size(1440, 900),
    const Size(1100, 700),
    const Size(900, 600),
  ]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      await _pump(tester, size: size, initialId: 'c7');
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('customer-drawer')), findsOneWidget);
    });
  }

  testWidgets('500 customers build lazily', (tester) async {
    final many = [
      for (var i = 0; i < 500; i++)
        _f(
          'm$i',
          'Person $i',
          '9000${i.toString().padLeft(6, '0')}',
          1 + i % 25,
        ),
    ];
    await _pump(tester, files: many);
    expect(
      find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('customer-row-'),
          )
          .evaluate()
          .length,
      lessThan(40),
    );
  });
}

class _Vanishing extends FakeCustomerLibrary {
  _Vanishing(super.files);
  final _hidden = <String>{};
  void hide(String id) {
    _hidden.add(id);
    notifyListeners();
  }

  @override
  List<Customer> get customers => [
    for (final c in super.customers)
      if (!_hidden.contains(c.id)) c,
  ];
}
