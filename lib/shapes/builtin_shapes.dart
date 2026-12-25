import 'dart:math' as math;

import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';

/// Motifs a tailor commonly cuts and stitches onto a dress: patches, petals,
/// paisleys and simple geometry. Each outline is a closed stitch line.
List<CustomShape> builtinShapes({DateTime? now}) {
  final stamp = now ?? DateTime.fromMillisecondsSinceEpoch(0);
  CustomShape make(String id, String name, List<Point2> points) {
    return CustomShape(
      id: 'builtin-$id',
      name: name,
      source: ShapeSource.builtin,
      points: normalizeOrigin(closeRing(points)),
      updatedAt: stamp,
      builtin: true,
    );
  }

  return [
    make('circle', 'Circle', _ellipse(40, 40)),
    make('oval', 'Oval', _ellipse(50, 32)),
    make('square', 'Square', _regular(4, 70, rotation: math.pi / 4)),
    make('diamond', 'Diamond', _diamond(56, 80)),
    make('hexagon', 'Hexagon', _regular(6, 40)),
    make('triangle', 'Triangle', _regular(3, 48, rotation: -math.pi / 2)),
    make('heart', 'Heart', _heart(80)),
    make('teardrop', 'Teardrop', _teardrop(48, 80)),
    make('petal', 'Petal', _petal(36, 80)),
    make('leaf', 'Leaf', _leaf(40, 90)),
    make('paisley', 'Paisley', _paisley(70, 100)),
    make('crescent', 'Crescent', _crescent(80)),
    make('flower', 'Flower', _flower(80, 6)),
    make('scallop', 'Scallop circle', _scallop(80, 10)),
    make('star', 'Star', _star(80, 5)),
  ];
}

List<Point2> _ellipse(double rx, double ry, {int n = 48}) {
  return [
    for (var i = 0; i < n; i++)
      Point2(
        x: rx + rx * math.cos(2 * math.pi * i / n),
        y: ry + ry * math.sin(2 * math.pi * i / n),
      ),
  ];
}

List<Point2> _regular(int sides, double r, {double rotation = 0}) {
  return [
    for (var i = 0; i < sides; i++)
      Point2(
        x: r + r * math.cos(rotation + 2 * math.pi * i / sides),
        y: r + r * math.sin(rotation + 2 * math.pi * i / sides),
      ),
  ];
}

List<Point2> _diamond(double w, double h) {
  return [
    Point2(x: w / 2, y: 0),
    Point2(x: w, y: h / 2),
    Point2(x: w / 2, y: h),
    Point2(x: 0, y: h / 2),
  ];
}

List<Point2> _heart(double size) {
  const n = 64;
  final raw = <Point2>[];
  for (var i = 0; i < n; i++) {
    final t = 2 * math.pi * i / n;
    final x = 16 * math.pow(math.sin(t), 3).toDouble();
    final y =
        13 * math.cos(t) -
        5 * math.cos(2 * t) -
        2 * math.cos(3 * t) -
        math.cos(4 * t);
    raw.add(Point2(x: x, y: -y));
  }
  return scaleLongestSide(raw, size);
}

List<Point2> _teardrop(double w, double h) {
  const n = 40;
  return [
    for (var i = 0; i < n; i++)
      Point2(
        x: w / 2 + (w / 2) * math.sin(2 * math.pi * i / n) * _dropWidth(i / n),
        y: h * i / n,
      ),
  ];
}

double _dropWidth(double t) {
  // Narrow at the top, full through the lower half.
  final u = t.clamp(0.0, 1.0);
  return math.sin(math.pi * math.pow(u, 0.72).toDouble());
}

List<Point2> _petal(double w, double h) {
  const n = 36;
  return [
    for (var i = 0; i <= n; i++)
      Point2(
        x: w / 2 + (w / 2) * math.sin(math.pi * i / n) * (0.35 + 0.65 * i / n),
        y: h * (1 - math.cos(math.pi * i / n)) / 2,
      ),
    for (var i = n - 1; i > 0; i--)
      Point2(
        x: w / 2 - (w / 2) * math.sin(math.pi * i / n) * (0.35 + 0.65 * i / n),
        y: h * (1 - math.cos(math.pi * i / n)) / 2,
      ),
  ];
}

List<Point2> _leaf(double w, double h) {
  const n = 28;
  final right = <Point2>[];
  final left = <Point2>[];
  for (var i = 0; i <= n; i++) {
    final t = i / n;
    final y = h * t;
    final bulge = math.sin(math.pi * t) * (w / 2) * (0.55 + 0.45 * t);
    right.add(Point2(x: w / 2 + bulge, y: y));
    left.add(Point2(x: w / 2 - bulge * 0.92, y: y));
  }
  return [...right, ...left.reversed.skip(1)];
}

List<Point2> _paisley(double w, double h) {
  // Classic mango: round body, hooked tip.
  const n = 56;
  final pts = <Point2>[];
  for (var i = 0; i < n; i++) {
    final t = 2 * math.pi * i / n;
    final hook = 0.18 * math.sin(3 * t);
    final rx = w * (0.38 + 0.08 * math.cos(t) + hook);
    final ry = h * (0.42 + 0.06 * math.sin(t));
    pts.add(
      Point2(
        x: w * 0.48 + rx * math.cos(t + 0.4),
        y: h * 0.52 + ry * math.sin(t + 0.4) - h * 0.08 * math.cos(t),
      ),
    );
  }
  return pts;
}

List<Point2> _crescent(double size) {
  const n = 36;
  final outer = <Point2>[];
  final inner = <Point2>[];
  for (var i = 0; i <= n; i++) {
    final t = -math.pi * 0.75 + math.pi * 1.5 * i / n;
    outer.add(
      Point2(
        x: size / 2 + (size / 2) * math.cos(t),
        y: size / 2 + (size / 2) * math.sin(t),
      ),
    );
    inner.add(
      Point2(
        x: size * 0.62 + (size * 0.34) * math.cos(t),
        y: size / 2 + (size * 0.34) * math.sin(t),
      ),
    );
  }
  return [...outer, ...inner.reversed];
}

List<Point2> _flower(double size, int petals) {
  const n = 96;
  final r = size / 2;
  return [
    for (var i = 0; i < n; i++)
      Point2(
        x:
            r +
            r *
                (0.62 + 0.38 * math.cos(petals * 2 * math.pi * i / n)) *
                math.cos(2 * math.pi * i / n),
        y:
            r +
            r *
                (0.62 + 0.38 * math.cos(petals * 2 * math.pi * i / n)) *
                math.sin(2 * math.pi * i / n),
      ),
  ];
}

List<Point2> _scallop(double size, int lobes) {
  const n = 120;
  final r = size / 2;
  return [
    for (var i = 0; i < n; i++)
      Point2(
        x:
            r +
            r *
                (0.86 + 0.14 * math.cos(lobes * 2 * math.pi * i / n)) *
                math.cos(2 * math.pi * i / n),
        y:
            r +
            r *
                (0.86 + 0.14 * math.cos(lobes * 2 * math.pi * i / n)) *
                math.sin(2 * math.pi * i / n),
      ),
  ];
}

List<Point2> _star(double size, int points) {
  final r = size / 2;
  final inner = r * 0.42;
  return [
    for (var i = 0; i < points * 2; i++)
      Point2(
        x:
            r +
            (i.isEven ? r : inner) *
                math.cos(-math.pi / 2 + math.pi * i / points),
        y:
            r +
            (i.isEven ? r : inner) *
                math.sin(-math.pi / 2 + math.pi * i / points),
      ),
  ];
}
