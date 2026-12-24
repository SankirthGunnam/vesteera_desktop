import 'dart:ui';

import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/src/rust/table.dart';

/// Moves a drafted panel to where [piece] sits on its table.
///
/// This repeats what `rust/src/table.rs` does when it places a piece (mirror,
/// then a quarter turn, then a shift), so an edited panel can be re-placed
/// without laying the whole table out again. While a handle is dragged the
/// layout is held still and every piece is re-placed with this.
Panel2D placePanel(Panel2D panel, PlacedPiece piece) {
  Point2 move(Point2 p) {
    var x = p.x;
    var y = p.y;
    if (piece.mirrored) {
      x = -x;
    }
    if (piece.rotated) {
      final turnedX = -y;
      y = x;
      x = turnedX;
    }
    return Point2(x: x + piece.offsetX, y: y + piece.offsetY);
  }

  List<Point2> ring(List<Point2> points) {
    if (points.isEmpty) {
      return const [];
    }
    if (!piece.mirrored) {
      return [for (final p in points) move(p)];
    }
    // A mirrored ring keeps its first vertex first and runs the other way, so
    // notch positions (fractions of the perimeter) flip with `1 - t`.
    return [
      move(points.first),
      for (var i = points.length - 1; i >= 1; i--) move(points[i]),
    ];
  }

  final grain = panel.grainline;
  final fold = panel.foldLine;

  return Panel2D(
    id: panel.id,
    name: panel.name,
    stitchLine: ring(panel.stitchLine),
    cutLine: ring(panel.cutLine),
    notches: [
      for (final n in panel.notches)
        Notch(t: piece.mirrored ? (1 - n.t) % 1.0 : n.t, id: n.id),
    ],
    grainline: grain == null
        ? null
        : GrainLine(start: move(grain.start), end: move(grain.end)),
    foldLine: fold == null ? null : [for (final p in fold) move(p)],
    // Keep the label the layout wrote for this copy ("3 of 12").
    label: piece.panel.label,
    cutCount: 1,
    mirror: false,
    stitchLengthMm: panel.stitchLengthMm,
    cutLengthMm: panel.cutLengthMm,
  );
}

/// The drafted panel's own coordinates for a point on [piece]'s table.
///
/// The inverse of [placePanel] for a single point; it lets a drag on any copy
/// edit the one pattern they all share.
Point2 panelPointFor(PlacedPiece piece, Offset tableMm) {
  var x = tableMm.dx - piece.offsetX;
  var y = tableMm.dy - piece.offsetY;
  if (piece.rotated) {
    final backX = y;
    y = -x;
    x = backX;
  }
  if (piece.mirrored) {
    x = -x;
  }
  return Point2(x: x, y: y);
}
