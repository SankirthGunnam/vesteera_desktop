import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';

void main() {
  group('SheetViewport', () {
    test('converts millimetres to pixels and back', () {
      const viewport = SheetViewport(scale: 2.0, origin: Offset(100, 50));
      final pixels = viewport.toPixels(const Offset(10, 20));
      expect(pixels, const Offset(120, 90));
      expect(viewport.toMillimetres(pixels), const Offset(10, 20));
    });

    test('fit centres the bounds in the space left over', () {
      final viewport = SheetViewport.fit(
        canvas: const Size(800, 600),
        bounds: const Rect.fromLTWH(0, 0, 200, 100),
        padding: 40,
      );

      // Width is the limiting dimension: (800 - 80) / 200 = 3.6 px per mm.
      expect(viewport.scale, closeTo(3.6, 1e-9));
      // Height has 520 - 360 = 160 px to spare, split above and below.
      expect(viewport.toPixels(const Offset(0, 0)), const Offset(40, 120));
    });

    test('fit survives a degenerate zero-size panel', () {
      final viewport = SheetViewport.fit(
        canvas: const Size(800, 600),
        bounds: const Rect.fromLTWH(10, 10, 0, 0),
      );
      expect(viewport.scale.isFinite, isTrue);
      expect(viewport.scale, greaterThan(0));
    });

    test('zooming keeps the millimetre under the cursor fixed', () {
      const viewport = SheetViewport(scale: 1.0, origin: Offset(10, 10));
      const focal = Offset(210, 110);
      final before = viewport.toMillimetres(focal);

      final zoomed = viewport.zoomedAt(focal, 2.0);

      expect(zoomed.scale, 2.0);
      expect(zoomed.toMillimetres(focal).dx, closeTo(before.dx, 1e-9));
      expect(zoomed.toMillimetres(focal).dy, closeTo(before.dy, 1e-9));
    });

    test('zoom is clamped to the supported range', () {
      const viewport = SheetViewport(
        scale: 1.0,
        origin: Offset.zero,
        minScale: 0.5,
        maxScale: 2.0,
      );
      expect(viewport.zoomedAt(Offset.zero, 0.01).scale, 0.5);
      expect(viewport.zoomedAt(Offset.zero, 100).scale, 2.0);
    });

    test('panning shifts the origin without changing scale', () {
      const viewport = SheetViewport(scale: 2.0, origin: Offset(5, 5));
      final panned = viewport.panBy(const Offset(-10, 15));
      expect(panned.scale, 2.0);
      expect(panned.origin, const Offset(-5, 20));
    });

    test('visible millimetres cover the whole canvas', () {
      const viewport = SheetViewport(scale: 2.0, origin: Offset(20, 20));
      final visible = viewport.visibleMillimetres(const Size(400, 200));
      // Origin sits 20 px in, so the canvas starts 10 mm before the pattern origin.
      expect(visible.left, -10);
      expect(visible.top, -10);
      expect(visible.width, closeTo(200, 1e-9));
      expect(visible.height, closeTo(100, 1e-9));
    });
  });
}
