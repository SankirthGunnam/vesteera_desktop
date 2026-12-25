import 'dart:math' as math;

import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';

/// Reads a simple SVG and returns the largest closed outline, scaled so the
/// longest side is [longestMm].
///
/// Paths with M/L/H/V/C/Q/Z, plus polygon, polyline, rect, circle and ellipse,
/// are accepted. This is enough for a tailor's exported motif.
List<Point2> importSvgOutline(String svg, {double longestMm = 80}) {
  final outlines = <List<Point2>>[
    ..._paths(svg),
    ..._polygons(svg),
    ..._rects(svg),
    ..._circles(svg),
    ..._ellipses(svg),
  ].map(closeRing).where(isUsableOutline).toList();
  if (outlines.isEmpty) {
    throw const FormatException(
      'That SVG has no closed outline. Export a filled path, or draw the '
      'shape and save it as SVG.',
    );
  }
  outlines.sort((a, b) => _absArea(b).compareTo(_absArea(a)));
  return scaleLongestSide(outlines.first, longestMm);
}

double _absArea(List<Point2> ring) {
  var a = 0.0;
  for (var i = 0; i < ring.length; i++) {
    final p = ring[i];
    final q = ring[(i + 1) % ring.length];
    a += p.x * q.y - q.x * p.y;
  }
  return a.abs() / 2;
}

List<List<Point2>> _paths(String svg) {
  final out = <List<Point2>>[];
  final re = RegExp(
    r'''<path\b[^>]*\bd\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  );
  for (final m in re.allMatches(svg)) {
    final ring = _parsePath(m.group(1)!);
    if (ring.length >= 3) out.add(ring);
  }
  return out;
}

List<List<Point2>> _polygons(String svg) {
  final out = <List<Point2>>[];
  final re = RegExp(
    r'''<(?:polygon|polyline)\b[^>]*\bpoints\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  );
  for (final m in re.allMatches(svg)) {
    final nums = _numbers(m.group(1)!);
    final pts = <Point2>[];
    for (var i = 0; i + 1 < nums.length; i += 2) {
      pts.add(Point2(x: nums[i], y: nums[i + 1]));
    }
    if (pts.length >= 3) out.add(pts);
  }
  return out;
}

List<List<Point2>> _rects(String svg) {
  final out = <List<Point2>>[];
  final re = RegExp(r'<rect\b([^>]*)/?>', caseSensitive: false);
  for (final m in re.allMatches(svg)) {
    final attrs = m.group(1)!;
    final x = _attr(attrs, 'x') ?? 0;
    final y = _attr(attrs, 'y') ?? 0;
    final w = _attr(attrs, 'width');
    final h = _attr(attrs, 'height');
    if (w == null || h == null || w <= 0 || h <= 0) continue;
    out.add([
      Point2(x: x, y: y),
      Point2(x: x + w, y: y),
      Point2(x: x + w, y: y + h),
      Point2(x: x, y: y + h),
    ]);
  }
  return out;
}

List<List<Point2>> _circles(String svg) {
  final out = <List<Point2>>[];
  final re = RegExp(r'<circle\b([^>]*)/?>', caseSensitive: false);
  for (final m in re.allMatches(svg)) {
    final attrs = m.group(1)!;
    final cx = _attr(attrs, 'cx') ?? 0;
    final cy = _attr(attrs, 'cy') ?? 0;
    final r = _attr(attrs, 'r');
    if (r == null || r <= 0) continue;
    out.add(_ellipse(cx, cy, r, r));
  }
  return out;
}

List<List<Point2>> _ellipses(String svg) {
  final out = <List<Point2>>[];
  final re = RegExp(r'<ellipse\b([^>]*)/?>', caseSensitive: false);
  for (final m in re.allMatches(svg)) {
    final attrs = m.group(1)!;
    final cx = _attr(attrs, 'cx') ?? 0;
    final cy = _attr(attrs, 'cy') ?? 0;
    final rx = _attr(attrs, 'rx');
    final ry = _attr(attrs, 'ry');
    if (rx == null || ry == null || rx <= 0 || ry <= 0) continue;
    out.add(_ellipse(cx, cy, rx, ry));
  }
  return out;
}

List<Point2> _ellipse(double cx, double cy, double rx, double ry) {
  const n = 48;
  return [
    for (var i = 0; i < n; i++)
      Point2(
        x: cx + rx * math.cos(2 * math.pi * i / n),
        y: cy + ry * math.sin(2 * math.pi * i / n),
      ),
  ];
}

double? _attr(String attrs, String name) {
  final m = RegExp(
    '$name\\s*=\\s*["\']([^"\']+)["\']',
    caseSensitive: false,
  ).firstMatch(attrs);
  if (m == null) return null;
  return double.tryParse(m.group(1)!.replaceAll(RegExp(r'[a-zA-Z%]+$'), ''));
}

List<double> _numbers(String raw) {
  return [
    for (final m in RegExp(
      r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
    ).allMatches(raw))
      double.parse(m.group(0)!),
  ];
}

List<Point2> _parsePath(String d) {
  final tokens = RegExp(
    r'[MmLlHhVvCcQqZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  ).allMatches(d).map((m) => m.group(0)!).toList();
  final pts = <Point2>[];
  var i = 0;
  var cx = 0.0;
  var cy = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  String cmd = 'M';

  double next() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    final t = tokens[i];
    if (RegExp(r'^[A-Za-z]$').hasMatch(t)) {
      cmd = t;
      i++;
      if (cmd == 'Z' || cmd == 'z') {
        cx = startX;
        cy = startY;
        continue;
      }
    }
    final rel = cmd == cmd.toLowerCase();
    switch (cmd.toUpperCase()) {
      case 'M':
        final x = next();
        final y = next();
        cx = rel ? cx + x : x;
        cy = rel ? cy + y : y;
        startX = cx;
        startY = cy;
        pts.add(Point2(x: cx, y: cy));
        cmd = rel ? 'l' : 'L';
      case 'L':
        final x = next();
        final y = next();
        cx = rel ? cx + x : x;
        cy = rel ? cy + y : y;
        pts.add(Point2(x: cx, y: cy));
      case 'H':
        final x = next();
        cx = rel ? cx + x : x;
        pts.add(Point2(x: cx, y: cy));
      case 'V':
        final y = next();
        cy = rel ? cy + y : y;
        pts.add(Point2(x: cx, y: cy));
      case 'C':
        final x1 = next(),
            y1 = next(),
            x2 = next(),
            y2 = next(),
            x = next(),
            y = next();
        final p1x = rel ? cx + x1 : x1;
        final p1y = rel ? cy + y1 : y1;
        final p2x = rel ? cx + x2 : x2;
        final p2y = rel ? cy + y2 : y2;
        final ex = rel ? cx + x : x;
        final ey = rel ? cy + y : y;
        pts.addAll(_cubic(cx, cy, p1x, p1y, p2x, p2y, ex, ey).skip(1));
        cx = ex;
        cy = ey;
      case 'Q':
        final x1 = next(), y1 = next(), x = next(), y = next();
        final p1x = rel ? cx + x1 : x1;
        final p1y = rel ? cy + y1 : y1;
        final ex = rel ? cx + x : x;
        final ey = rel ? cy + y : y;
        pts.addAll(_quad(cx, cy, p1x, p1y, ex, ey).skip(1));
        cx = ex;
        cy = ey;
      default:
        // Skip unknown commands rather than failing the whole file.
        if (i < tokens.length && !RegExp(r'^[A-Za-z]$').hasMatch(tokens[i])) {
          i++;
        }
    }
  }
  return pts;
}

List<Point2> _cubic(
  double x0,
  double y0,
  double x1,
  double y1,
  double x2,
  double y2,
  double x3,
  double y3,
) {
  const n = 12;
  return [
    for (var i = 0; i <= n; i++)
      Point2(
        x: _bezier(x0, x1, x2, x3, i / n),
        y: _bezier(y0, y1, y2, y3, i / n),
      ),
  ];
}

List<Point2> _quad(
  double x0,
  double y0,
  double x1,
  double y1,
  double x2,
  double y2,
) {
  const n = 10;
  return [
    for (var i = 0; i <= n; i++)
      Point2(x: _qbezier(x0, x1, x2, i / n), y: _qbezier(y0, y1, y2, i / n)),
  ];
}

double _bezier(double a, double b, double c, double d, double t) {
  final u = 1 - t;
  return u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d;
}

double _qbezier(double a, double b, double c, double t) {
  final u = 1 - t;
  return u * u * a + 2 * u * t * b + t * t * c;
}
