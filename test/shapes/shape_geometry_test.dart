import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/shapes/builtin_shapes.dart';
import 'package:vesteera_desktop/shapes/png_trace.dart';
import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/shapes/svg_import.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';

void main() {
  test('every built-in motif is a cuttable outline', () {
    final shapes = builtinShapes();
    expect(shapes, isNotEmpty);
    for (final shape in shapes) {
      expect(isUsableOutline(shape.points), isTrue, reason: shape.name);
      expect(shape.toPanel().stitchLine.length, greaterThanOrEqualTo(3));
    }
  });

  test('an SVG circle becomes a closed outline of the asked size', () {
    const svg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
  <circle cx="50" cy="50" r="40"/>
</svg>
''';
    final points = importSvgOutline(svg, longestMm: 60);
    expect(isUsableOutline(points), isTrue);
    final b = boundsOf(points);
    expect(b.longest, closeTo(60, 1.5));
  });

  test('an SVG path is traced', () {
    const svg = '<svg><path d="M 10 10 L 90 10 L 90 70 L 10 70 Z"/></svg>';
    final points = importSvgOutline(svg, longestMm: 80);
    expect(points.length, greaterThanOrEqualTo(4));
    expect(boundsOf(points).longest, closeTo(80, 0.2));
  });

  test('a dark motif on a light ground is traced to a closed outline', () {
    const size = 96;
    final rgba = Uint8List(size * size * 4);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final i = (y * size + x) * 4;
        final dx = x - 48;
        final dy = y - 48;
        final ink = dx * dx + dy * dy <= 28 * 28;
        rgba[i] = ink ? 17 : 255;
        rgba[i + 1] = ink ? 17 : 255;
        rgba[i + 2] = ink ? 17 : 255;
        rgba[i + 3] = 255;
      }
    }
    final points = traceRgbaOutline(rgba, size, size, longestMm: 50);
    expect(isUsableOutline(points), isTrue);
    expect(boundsOf(points).longest, closeTo(50, 2));
  });

  test('saving a template writes a new custom shape', () async {
    final library = MemoryShapeLibrary();
    final circle = library.shapes.firstWhere((s) => s.name == 'Circle');
    final saved = await library.save(circle.copyWith(name: 'Neck circle'));
    expect(saved.builtin, isFalse);
    expect(saved.id, isNot(circle.id));
    expect(library.shapes.any((s) => s.name == 'Neck circle'), isTrue);
    expect(library.shapes.any((s) => s.id == circle.id), isTrue);
  });

  test('simplify keeps a square as a square', () {
    final square = [
      const Point2(x: 0, y: 0),
      const Point2(x: 10, y: 0),
      const Point2(x: 10, y: 10),
      const Point2(x: 0, y: 10),
    ];
    expect(simplifyRing(square, 0.5).length, 4);
  });
}
