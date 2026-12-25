import 'dart:ui';

import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';

/// Canvas hit radius around a vertex handle, in pixels.
const double vertexHitRadiusPx = 10.0;

/// A panel-local millimetre point after the sheet layout has placed it.
Offset placedMillimetres(Point2 point, Placement placement) =>
    Offset(point.x + placement.offsetX, point.y + placement.offsetY);

/// Convert a sheet millimetre back into the panel's own coordinates.
Point2 panelMillimetres(Offset sheet, Placement placement) =>
    Point2(x: sheet.dx - placement.offsetX, y: sheet.dy - placement.offsetY);

/// Even-odd point-in-polygon test. The ring may be open or closed.
bool pointInRing(Offset point, List<Offset> ring) {
  if (ring.length < 3) {
    return false;
  }

  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i];
    final b = ring[j];
    final crosses = (a.dy > point.dy) != (b.dy > point.dy);
    if (!crosses) {
      continue;
    }
    final atX = (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx;
    if (point.dx < atX) {
      inside = !inside;
    }
  }
  return inside;
}

/// What a canvas pointer landed on.
sealed class CanvasHit {
  const CanvasHit();
}

class CanvasHitNone extends CanvasHit {
  const CanvasHitNone();
}

class CanvasHitPanel extends CanvasHit {
  const CanvasHitPanel(this.panelIndex, [this.copyIndex = 0]);

  final int panelIndex;

  /// The copy that was clicked; it gets the handles.
  final int copyIndex;
}

class CanvasHitVertex extends CanvasHit {
  const CanvasHitVertex(this.panelIndex, this.vertexIndex);

  final int panelIndex;
  final int vertexIndex;
}
