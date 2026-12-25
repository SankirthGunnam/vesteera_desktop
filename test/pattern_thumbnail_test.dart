import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/widgets/pattern_thumbnail.dart';

import 'support/fake_studio.dart';

PanelInput panel(String name, double x, double w, double h) => PanelInput(
  id: name,
  name: name,
  stitchLine: [
    Point2(x: x, y: 0),
    Point2(x: x + w, y: 0),
    Point2(x: x + w, y: h),
    Point2(x: x, y: h),
  ],
  seamAllowanceMm: 10,
  notches: const [],
  cutCount: 1,
  mirror: false,
);

LibraryFile withPanels(
  List<PanelInput>? panels, [
  GarmentKind g = GarmentKind.sareeBlouse,
]) {
  final f = sampleFile(garment: g);
  return LibraryFile(
    path: f.path,
    customerId: f.customerId,
    customerName: f.customerName,
    phone: f.phone,
    garment: g,
    garmentLabel: f.garmentLabel,
    updatedAt: f.updatedAt,
    panels: panels,
  );
}

Future<void> pump(
  WidgetTester tester,
  LibraryFile f, {
  double w = 280,
  double h = 80,
}) => tester.pumpWidget(
  MaterialApp(
    home: Center(
      child: PatternThumbnail(file: f, width: w, height: h),
    ),
  ),
);

void main() {
  testWidgets('draws panels in a box of the requested size', (tester) async {
    final f = withPanels([panel('a', 0, 400, 600), panel('b', 500, 420, 620)]);
    await pump(tester, f);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(PatternThumbnail)), const Size(280, 80));
    expect(
      find.bySemanticsLabel('Saree blouse pattern, 2 panels'),
      findsOneWidget,
    );
  });

  testWidgets('measurements-only file draws a silhouette for every garment', (
    tester,
  ) async {
    for (final g in GarmentKind.values) {
      await pump(tester, withPanels(null, g), w: 120, h: 60);
      expect(tester.takeException(), isNull);
    }
    expect(find.bySemanticsLabel(RegExp('No pattern yet')), findsOneWidget);
  });

  testWidgets('more than six panels and degenerate panels do not throw', (
    tester,
  ) async {
    final many = [
      for (var i = 0; i < 9; i++) panel('p$i', i * 500.0, 400, 600),
    ];
    final bad = PanelInput(
      id: 'x',
      name: 'x',
      stitchLine: const [Point2(x: 1, y: 1), Point2(x: 1, y: 1)],
      seamAllowanceMm: 10,
      notches: const [],
      cutCount: 1,
      mirror: false,
    );
    await pump(tester, withPanels([...many, bad]));
    expect(tester.takeException(), isNull);
    await pump(tester, withPanels([bad]), w: 10, h: 10);
    expect(tester.takeException(), isNull);
    final label = find.bySemanticsLabel('Saree blouse pattern, 6 panels');
    await pump(tester, withPanels(many));
    expect(label, findsOneWidget);
  });

  test('painter repaints only when inputs change', () {
    final a = [panel('a', 0, 400, 600)];
    final p = PatternThumbnailPainter(panels: a, garment: GarmentKind.kameez);
    expect(
      p.shouldRepaint(
        PatternThumbnailPainter(panels: a, garment: GarmentKind.kameez),
      ),
      isFalse,
    );
    expect(
      p.shouldRepaint(
        PatternThumbnailPainter(panels: a, garment: GarmentKind.lehenga),
      ),
      isTrue,
    );
    expect(
      p.shouldRepaint(
        PatternThumbnailPainter(
          panels: [panel('a', 0, 401, 600)],
          garment: GarmentKind.kameez,
        ),
      ),
      isTrue,
    );
  });

  test('kindOf returns the garment', () {
    expect(
      PatternThumbnail.kindOf(withPanels(null, GarmentKind.lehenga)),
      GarmentKind.lehenga,
    );
  });
}
