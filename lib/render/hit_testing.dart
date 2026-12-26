import 'dart:ui';

import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/render/sheet_geometry.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';

/// Map a canvas pointer onto a vertex handle or a piece body.
///
/// [selectedIndex] is a drafted panel's index, not a piece's. Only the active
/// copy of the selected panel has handles, and they win over piece bodies, so a
/// drafter can grab a corner without first missing it and selecting a
/// neighbour. A hit on any copy selects the panel they all share.
CanvasHit hitTestSheet({
  required Offset canvasPixels,
  required SheetViewport viewport,
  required List<ResolvedPanel> panels,
  required int? selectedIndex,
  int selectedCopy = 0,
  int? page,
}) {
  final millimetres = viewport.toMillimetres(canvasPixels);
  final radiusMm = vertexHitRadiusPx / viewport.scale;

  if (selectedIndex != null) {
    for (final piece in panels) {
      if (piece.panelIndex != selectedIndex ||
          piece.copyIndex != selectedCopy) {
        continue;
      }
      if (page != null && piece.page != page) {
        continue;
      }
      final vertex = _hitVertex(millimetres, piece, radiusMm);
      if (vertex != null) {
        return CanvasHitVertex(selectedIndex, vertex);
      }
    }
  }

  for (var index = panels.length - 1; index >= 0; index--) {
    final piece = panels[index];
    if (page != null && piece.page != page) {
      continue;
    }
    if (_hitPanel(millimetres, piece)) {
      return CanvasHitPanel(piece.panelIndex, piece.copyIndex);
    }
  }

  return const CanvasHitNone();
}

int? _hitVertex(Offset millimetres, ResolvedPanel panel, double radiusMm) {
  final placement = panel.placement;
  var bestIndex = -1;
  var bestDistance = radiusMm;

  for (var i = 0; i < panel.panel.stitchLine.length; i++) {
    final vertex = placedMillimetres(panel.panel.stitchLine[i], placement);
    final distance = (vertex - millimetres).distance;
    if (distance <= bestDistance) {
      bestDistance = distance;
      bestIndex = i;
    }
  }

  return bestIndex < 0 ? null : bestIndex;
}

bool _hitPanel(Offset millimetres, ResolvedPanel panel) {
  final placement = panel.placement;
  final cut = [
    for (final point in panel.panel.cutLine)
      placedMillimetres(point, placement),
  ];
  if (pointInRing(millimetres, cut)) {
    return true;
  }
  final stitch = [
    for (final point in panel.panel.stitchLine)
      placedMillimetres(point, placement),
  ];
  return pointInRing(millimetres, stitch);
}

/// Placement used when a resolved panel is missing one, so hit tests stay safe.
Placement fallbackPlacement() => const Placement(
  offsetX: 0,
  offsetY: 0,
  bounds: Bounds(xMin: 0, yMin: 0, xMax: 0, yMax: 0),
);
