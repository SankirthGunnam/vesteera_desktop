import 'dart:math' as math;

import 'package:vesteera_desktop/src/rust/geometry.dart';

/// Axis-aligned bounds of a stitch line, in millimetres.
class ShapeBounds {
  const ShapeBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  double get width => maxX - minX;
  double get height => maxY - minY;
  double get longest => math.max(width, height);
}

ShapeBounds boundsOf(List<Point2> points) {
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;
  for (final p in points) {
    minX = math.min(minX, p.x);
    minY = math.min(minY, p.y);
    maxX = math.max(maxX, p.x);
    maxY = math.max(maxY, p.y);
  }
  return ShapeBounds(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
}

/// Moves [points] so the bounding box starts at the origin.
List<Point2> normalizeOrigin(List<Point2> points) {
  if (points.isEmpty) return points;
  final b = boundsOf(points);
  return [for (final p in points) Point2(x: p.x - b.minX, y: p.y - b.minY)];
}

/// Scales [points] so the longest side of the bounding box is [longestMm].
List<Point2> scaleLongestSide(List<Point2> points, double longestMm) {
  final origin = normalizeOrigin(points);
  if (origin.isEmpty) return origin;
  final longest = boundsOf(origin).longest;
  if (longest <= 0) return origin;
  final s = longestMm / longest;
  return [for (final p in origin) Point2(x: p.x * s, y: p.y * s)];
}

/// Drops a repeated closing point and consecutive duplicates.
List<Point2> closeRing(List<Point2> points) {
  if (points.length < 2) return List.of(points);
  final out = <Point2>[points.first];
  for (var i = 1; i < points.length; i++) {
    final p = points[i];
    final prev = out.last;
    if ((p.x - prev.x).abs() > 1e-6 || (p.y - prev.y).abs() > 1e-6) {
      out.add(p);
    }
  }
  if (out.length > 1) {
    final first = out.first;
    final last = out.last;
    if ((first.x - last.x).abs() < 1e-6 && (first.y - last.y).abs() < 1e-6) {
      out.removeLast();
    }
  }
  return out;
}

/// Ramer–Douglas–Peucker simplification. [epsilon] is in the same units as
/// the points.
List<Point2> simplifyRing(List<Point2> points, double epsilon) {
  final ring = closeRing(points);
  if (ring.length < 4) return ring;
  final closed = [...ring, ring.first];
  final kept = _rdp(closed, epsilon);
  return closeRing(kept);
}

List<Point2> _rdp(List<Point2> points, double epsilon) {
  if (points.length < 3) return List.of(points);
  var maxDist = 0.0;
  var index = 0;
  final first = points.first;
  final last = points.last;
  for (var i = 1; i < points.length - 1; i++) {
    final d = _perpDist(points[i], first, last);
    if (d > maxDist) {
      maxDist = d;
      index = i;
    }
  }
  if (maxDist <= epsilon) return [first, last];
  final left = _rdp(points.sublist(0, index + 1), epsilon);
  final right = _rdp(points.sublist(index), epsilon);
  return [...left.sublist(0, left.length - 1), ...right];
}

double _perpDist(Point2 p, Point2 a, Point2 b) {
  final dx = b.x - a.x;
  final dy = b.y - a.y;
  final len2 = dx * dx + dy * dy;
  if (len2 == 0) {
    final ex = p.x - a.x;
    final ey = p.y - a.y;
    return math.sqrt(ex * ex + ey * ey);
  }
  final t = ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2;
  final qx = a.x + t * dx;
  final qy = a.y + t * dy;
  final ex = p.x - qx;
  final ey = p.y - qy;
  return math.sqrt(ex * ex + ey * ey);
}

/// True when [points] can be cut: at least a triangle with a real area.
bool isUsableOutline(List<Point2> points) {
  final ring = closeRing(points);
  if (ring.length < 3) return false;
  final b = boundsOf(ring);
  return b.width >= 2 && b.height >= 2 && _area(ring).abs() >= 4;
}

double _area(List<Point2> ring) {
  var a = 0.0;
  for (var i = 0; i < ring.length; i++) {
    final p = ring[i];
    final q = ring[(i + 1) % ring.length];
    a += p.x * q.y - q.x * p.y;
  }
  return a / 2;
}
