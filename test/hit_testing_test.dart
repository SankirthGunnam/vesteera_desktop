import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/render/hit_testing.dart';
import 'package:vesteera_desktop/render/sheet_geometry.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

void main() {
  const viewport = SheetViewport(scale: 1, origin: Offset.zero);

  ResolvedPanel square({
    required String id,
    required double x,
    required Placement placement,
    int panelIndex = 0,
    int copyIndex = 0,
  }) {
    final stitch = [
      Point2(x: x, y: 0),
      Point2(x: x + 100, y: 0),
      Point2(x: x + 100, y: 100),
      Point2(x: x, y: 100),
    ];
    final cut = [
      Point2(x: x - 10, y: -10),
      Point2(x: x + 110, y: -10),
      Point2(x: x + 110, y: 110),
      Point2(x: x - 10, y: 110),
    ];
    return ResolvedPanel(
      panel: Panel2D(
        id: id,
        name: id,
        stitchLine: stitch,
        cutLine: cut,
        notches: const [],
        grainline: null,
        foldLine: null,
        label: null,
        cutCount: 1,
        mirror: false,
        stitchLengthMm: 400,
        cutLengthMm: 480,
      ),
      notchPoints: const [],
      label: id,
      placement: placement,
      panelIndex: panelIndex,
      copyIndex: copyIndex,
    );
  }

  const identity = Placement(
    offsetX: 0,
    offsetY: 0,
    bounds: Bounds(xMin: 0, yMin: 0, xMax: 100, yMax: 100),
  );

  test('point-in-ring accepts an interior point and rejects the outside', () {
    const ring = [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)];
    expect(pointInRing(const Offset(5, 5), ring), isTrue);
    expect(pointInRing(const Offset(20, 5), ring), isFalse);
  });

  test('a pointer on a vertex of the selected panel hits that handle', () {
    final panels = [square(id: 'a', x: 0, placement: identity)];
    final hit = hitTestSheet(
      canvasPixels: const Offset(0, 0),
      viewport: viewport,
      panels: panels,
      selectedIndex: 0,
    );
    expect(hit, isA<CanvasHitVertex>());
    expect((hit as CanvasHitVertex).vertexIndex, 0);
  });

  test('a pointer inside a panel body selects that panel', () {
    final panels = [
      square(id: 'a', x: 0, placement: identity),
      square(
        id: 'b',
        x: 0,
        panelIndex: 1,
        placement: const Placement(
          offsetX: 200,
          offsetY: 0,
          bounds: Bounds(xMin: 0, yMin: 0, xMax: 100, yMax: 100),
        ),
      ),
    ];
    final hit = hitTestSheet(
      canvasPixels: const Offset(250, 50),
      viewport: viewport,
      panels: panels,
      selectedIndex: 0,
    );
    expect(hit, isA<CanvasHitPanel>());
    expect((hit as CanvasHitPanel).panelIndex, 1);
  });

  test('layout offsets are applied before hit testing', () {
    final panels = [
      square(
        id: 'a',
        x: 0,
        placement: const Placement(
          offsetX: 40,
          offsetY: 80,
          bounds: Bounds(xMin: 0, yMin: 0, xMax: 100, yMax: 100),
        ),
      ),
    ];
    final hit = hitTestSheet(
      canvasPixels: const Offset(40, 80),
      viewport: viewport,
      panels: panels,
      selectedIndex: 0,
    );
    expect(hit, isA<CanvasHitVertex>());
    expect((hit as CanvasHitVertex).vertexIndex, 0);
  });

  test('empty sheet space hits nothing', () {
    final panels = [square(id: 'a', x: 0, placement: identity)];
    final hit = hitTestSheet(
      canvasPixels: const Offset(400, 400),
      viewport: viewport,
      panels: panels,
      selectedIndex: 0,
    );
    expect(hit, isA<CanvasHitNone>());
  });

  test('a hit on any copy selects the one panel they share', () {
    final panels = [
      square(id: 'kali', x: 0, placement: identity, panelIndex: 3),
      square(
        id: 'kali',
        x: 0,
        panelIndex: 3,
        copyIndex: 1,
        placement: const Placement(
          offsetX: 200,
          offsetY: 0,
          bounds: Bounds(xMin: 0, yMin: 0, xMax: 100, yMax: 100),
        ),
      ),
    ];
    final hit = hitTestSheet(
      canvasPixels: const Offset(250, 50),
      viewport: viewport,
      panels: panels,
      selectedIndex: null,
    );
    expect((hit as CanvasHitPanel).panelIndex, 3);
  });

  test('only the first copy of the selected panel has handles', () {
    final panels = [
      square(id: 'kali', x: 0, placement: identity, panelIndex: 3),
      square(
        id: 'kali',
        x: 0,
        panelIndex: 3,
        copyIndex: 1,
        placement: const Placement(
          offsetX: 200,
          offsetY: 0,
          bounds: Bounds(xMin: 0, yMin: 0, xMax: 100, yMax: 100),
        ),
      ),
    ];
    // The corner of copy 1 is not grabbable; it is just part of that piece.
    final onCopy = hitTestSheet(
      canvasPixels: const Offset(200, 0),
      viewport: viewport,
      panels: panels,
      selectedIndex: 3,
    );
    expect(onCopy, isA<CanvasHitPanel>());
    // The same corner of copy 0 is a handle.
    final onFirst = hitTestSheet(
      canvasPixels: const Offset(0, 0),
      viewport: viewport,
      panels: panels,
      selectedIndex: 3,
    );
    expect(onFirst, isA<CanvasHitVertex>());
  });

  test('a pointer ignores pieces that live on another page', () {
    final panels = [
      square(id: 'a', x: 0, placement: identity),
      square(
        id: 'b',
        x: 0,
        panelIndex: 1,
        placement: const Placement(
          offsetX: 0,
          offsetY: 0,
          bounds: Bounds(xMin: 0, yMin: 0, xMax: 100, yMax: 100),
        ),
      ),
    ];
    panels[1] = ResolvedPanel(
      panel: panels[1].panel,
      notchPoints: panels[1].notchPoints,
      label: panels[1].label,
      placement: panels[1].placement,
      panelIndex: 1,
      page: 1,
    );
    final hit = hitTestSheet(
      canvasPixels: const Offset(50, 50),
      viewport: viewport,
      panels: panels,
      selectedIndex: null,
      page: 0,
    );
    expect((hit as CanvasHitPanel).panelIndex, 0);
  });
}
