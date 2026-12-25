import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/render/sheet_geometry.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';
import 'package:vesteera_desktop/render/table_view.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Paints the cutting table: the open page, its grid, its pieces, and handles.
///
/// Pieces are drawn where the SVG, DXF and laser job place them, so what is on
/// screen is what will be cut. Everything is painted in pixels;
/// millimetre coordinates are converted once through [viewport].
class PatternPainter extends CustomPainter {
  const PatternPainter({
    required this.panels,
    required this.viewport,
    required this.layers,
    required this.selectedIndex,
    required this.selectedVertex,
    required this.table,
    required this.colors,
    this.selectedCopy = 0,
    this.visiblePage = 0,
  });

  final List<ResolvedPanel> panels;
  final SheetViewport viewport;
  final LayerVisibility layers;
  final int? selectedIndex;
  final int selectedCopy;
  final int? selectedVertex;
  final TableView table;
  final StudioColors colors;
  final int visiblePage;

  Offset _pixels(Point2 point, Placement placement) =>
      viewport.toPixels(placedMillimetres(point, placement));

  Rect _pageRect(int page) => Rect.fromPoints(
    viewport.toPixels(Offset(0, table.topOf(page))),
    viewport.toPixels(
      Offset(table.widthMm, table.topOf(page) + table.heightMm),
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.background);

    final lastPage = table.pageCount < 1 ? 0 : table.pageCount - 1;
    final page = visiblePage.clamp(0, lastPage).toInt();
    final sheetRect = _pageRect(page);
    canvas.drawRect(sheetRect, Paint()..color = PatternLayerColors.sheet);
    _paintGrid(canvas, size, sheetRect, page);
    canvas.drawRect(
      sheetRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.border,
    );

    // Pieces are not clipped to their page, so one that is too big for the
    // table is seen hanging over the edge rather than hidden.
    for (final piece in panels) {
      if (piece.page != page) {
        continue;
      }
      _paintPanel(
        canvas,
        piece,
        piece.panelIndex == selectedIndex,
        piece.panelIndex == selectedIndex && piece.copyIndex == selectedCopy
            ? selectedVertex
            : null,
      );
    }
    canvas.restore();
  }

  /// Mild grid in millimetres, coarsened when zoomed out so it stays readable.
  void _paintGrid(Canvas canvas, Size size, Rect sheetRect, int page) {
    final minorStep = viewport.scale * 10 >= 6 ? 10.0 : 50.0;
    final majorStep = minorStep * 5;
    final top = table.topOf(page);
    // Work in the page's own millimetres, then shift down to its place.
    final visible = viewport
        .visibleMillimetres(size)
        .shift(Offset(0, -top))
        .intersect(Rect.fromLTWH(0, 0, table.widthMm, table.heightMm));
    if (visible.isEmpty) {
      return;
    }

    // Thin on purpose: layer colours must stay at 3:1 against the major grid.
    final minorPaint = Paint()
      ..color = PatternLayerColors.gridMinor
      ..strokeWidth = 0.5;
    final majorPaint = Paint()
      ..color = PatternLayerColors.gridMajor
      ..strokeWidth = 0.9;

    for (
      var x = visible.left - visible.left % minorStep;
      x <= visible.right;
      x += minorStep
    ) {
      if (x < 0 || x > table.widthMm) {
        continue;
      }
      final px = viewport.toPixels(Offset(x, 0)).dx;
      final isMajor = (x % majorStep).abs() < 1e-6;
      canvas.drawLine(
        Offset(px, sheetRect.top),
        Offset(px, sheetRect.bottom),
        isMajor ? majorPaint : minorPaint,
      );
    }

    for (
      var y = visible.top - visible.top % minorStep;
      y <= visible.bottom;
      y += minorStep
    ) {
      if (y < 0 || y > table.heightMm) {
        continue;
      }
      final py = viewport.toPixels(Offset(0, top + y)).dy;
      final isMajor = (y % majorStep).abs() < 1e-6;
      canvas.drawLine(
        Offset(sheetRect.left, py),
        Offset(sheetRect.right, py),
        isMajor ? majorPaint : minorPaint,
      );
    }
  }

  void _paintPanel(
    Canvas canvas,
    ResolvedPanel resolved,
    bool selected,
    int? selectedVertex,
  ) {
    final panel = resolved.panel;
    final placement = resolved.placement;

    if (!resolved.fits) {
      final pixels = [
        for (final point in panel.cutLine) _pixels(point, placement),
      ];
      if (pixels.isNotEmpty) {
        _paintSelectionBox(canvas, _bounds(pixels), VesteeraPalette.error);
      }
    }

    if (layers.isVisible(PatternLayer.allowance)) {
      canvas.drawPath(
        _closedPath(panel.cutLine, placement),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = PatternLayerColors.allowance,
      );
    }

    if (layers.isVisible(PatternLayer.stitch)) {
      canvas.drawPath(
        _closedPath(panel.stitchLine, placement),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = PatternLayerColors.stitch,
      );
    }

    final foldLine = panel.foldLine;
    if (layers.isVisible(PatternLayer.fold) &&
        foldLine != null &&
        foldLine.length >= 2) {
      _drawDashedPolyline(
        canvas,
        foldLine,
        placement,
        PatternLayerColors.fold,
        const [6, 4, 2, 4],
      );
    }

    if (layers.isVisible(PatternLayer.grainline)) {
      final grain = panel.grainline;
      if (grain != null) {
        _drawGrainline(canvas, grain.start, grain.end, placement);
      }
    }

    if (layers.isVisible(PatternLayer.notches)) {
      for (final point in resolved.notchPoints) {
        _drawNotch(canvas, point, placement);
      }
    }

    if (layers.isVisible(PatternLayer.labels) && resolved.label.isNotEmpty) {
      _drawLabel(canvas, resolved);
    }

    if (selected) {
      final pixels = [
        for (final point in panel.stitchLine) _pixels(point, placement),
      ];
      if (pixels.isNotEmpty) {
        // Every copy of the selected panel gets the same tint, so "x4" reads
        // as four highlighted pieces, not one.
        canvas.drawPath(
          _closedPath(panel.stitchLine, placement),
          Paint()
            ..style = PaintingStyle.fill
            ..color = PatternLayerColors.selectionBox.withValues(alpha: 0.18),
        );
        _paintSelectionBox(
          canvas,
          _bounds(pixels),
          PatternLayerColors.selectionBox,
        );
      }
      // Only the active copy shows handles; the others follow its edits.
      if (resolved.copyIndex != selectedCopy) {
        return;
      }
      // Yellow is only 1.3:1 on the sheet, so handles carry a dark outline.
      final fill = Paint()..color = colors.accent;
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = PatternLayerColors.dimension;
      for (var i = 0; i < pixels.length; i++) {
        final size = i == selectedVertex ? 13.0 : 9.0;
        final rect = Rect.fromCenter(
          center: pixels[i],
          width: size,
          height: size,
        );
        canvas.drawRect(rect, fill);
        canvas.drawRect(rect, outline);
      }
    }
  }

  Rect _bounds(List<Offset> points) {
    var rect = Rect.fromPoints(points.first, points.first);
    for (final point in points) {
      rect = rect.expandToInclude(Rect.fromPoints(point, point));
    }
    return rect;
  }

  /// Dashed box with corner ticks around the selected panel.
  void _paintSelectionBox(Canvas canvas, Rect rect, Color color) {
    final box = rect.inflate(10);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    const dash = 5.0;
    const gap = 4.0;
    void line(Offset from, Offset to) {
      final length = (to - from).distance;
      final direction = (to - from) / length;
      for (var d = 0.0; d < length; d += dash + gap) {
        canvas.drawLine(
          from + direction * d,
          from + direction * (d + dash).clamp(0, length),
          paint,
        );
      }
    }

    line(box.topLeft, box.topRight);
    line(box.topRight, box.bottomRight);
    line(box.bottomRight, box.bottomLeft);
    line(box.bottomLeft, box.topLeft);
    final tick = Paint()
      ..strokeWidth = 2
      ..color = color;
    for (final corner in [
      box.topLeft,
      box.topRight,
      box.bottomLeft,
      box.bottomRight,
    ]) {
      canvas.drawRect(
        Rect.fromCenter(center: corner, width: 4, height: 4),
        tick,
      );
    }
  }

  Path _closedPath(List<Point2> points, Placement placement) {
    final path = Path();
    if (points.isEmpty) {
      return path;
    }
    final first = _pixels(points.first, placement);
    path.moveTo(first.dx, first.dy);
    for (final point in points.skip(1)) {
      final px = _pixels(point, placement);
      path.lineTo(px.dx, px.dy);
    }
    path.close();
    return path;
  }

  /// Dashes are drawn manually so the pattern reads the same at every zoom.
  void _drawDashedPolyline(
    Canvas canvas,
    List<Point2> points,
    Placement placement,
    Color color,
    List<double> pattern,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;

    var patternIndex = 0;
    var remaining = pattern[0];
    var draw = true;

    for (var i = 0; i < points.length - 1; i++) {
      final start = _pixels(points[i], placement);
      final end = _pixels(points[i + 1], placement);
      final delta = end - start;
      final length = delta.distance;
      if (length == 0) {
        continue;
      }
      final direction = delta / length;
      var travelled = 0.0;

      while (travelled < length) {
        final segment = (length - travelled).clamp(0.0, remaining);
        if (draw) {
          canvas.drawLine(
            start + direction * travelled,
            start + direction * (travelled + segment),
            paint,
          );
        }
        travelled += segment;
        remaining -= segment;
        if (remaining <= 1e-9) {
          patternIndex = (patternIndex + 1) % pattern.length;
          remaining = pattern[patternIndex];
          draw = !draw;
        }
      }
    }
  }

  void _drawGrainline(
    Canvas canvas,
    Point2 start,
    Point2 end,
    Placement placement,
  ) {
    final from = _pixels(start, placement);
    final to = _pixels(end, placement);
    _drawDashedPolyline(
      canvas,
      [start, end],
      placement,
      PatternLayerColors.grain,
      const [5, 5],
    );

    final delta = to - from;
    final length = delta.distance;
    if (length < 1) {
      return;
    }
    final direction = delta / length;
    final normal = Offset(-direction.dy, direction.dx);
    final head = 8.0;
    final barbs = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PatternLayerColors.grain;

    // Arrowheads point outward at both ends.
    for (final tip in [from, to]) {
      final pointing = tip == from ? -direction : direction;
      final back = tip - pointing * head;
      canvas.drawLine(tip, back + normal * 4, barbs);
      canvas.drawLine(tip, back - normal * 4, barbs);
    }
  }

  void _drawNotch(Canvas canvas, Point2 point, Placement placement) {
    final px = _pixels(point, placement);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = PatternLayerColors.notch;
    final path = Path()
      ..moveTo(px.dx - 4, px.dy)
      ..lineTo(px.dx, px.dy + 7)
      ..moveTo(px.dx + 4, px.dy)
      ..lineTo(px.dx, px.dy + 7);
    canvas.drawPath(path, paint);
  }

  void _drawLabel(Canvas canvas, ResolvedPanel resolved) {
    // Already in pixels: _boundsOf maps every point through the viewport.
    final bounds = _boundsOf(resolved.panel.stitchLine, resolved.placement);

    final painter = TextPainter(
      text: TextSpan(
        text: resolved.label,
        style: const TextStyle(
          fontSize: 11,
          height: 1.35,
          color: PatternLayerColors.text,
          fontWeight: FontWeight.w600,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 220);

    // Sit inside the panel when the label fits there, so it cannot be mistaken
    // for a neighbour's; thin panels such as belts and plackets hang it below.
    final fitsInside =
        bounds.width >= painter.width + 24 &&
        bounds.height >= painter.height + 24;
    final paper = _pageRect(resolved.page);
    final centredX = bounds.center.dx - painter.width / 2;
    final below = bounds.bottom + 10;
    final above = bounds.top - 10 - painter.height;
    final double y = fitsInside
        ? bounds.center.dy - painter.height / 2
        // Hang it below, unless that runs off the sheet, then go above.
        : (below + painter.height + 4 <= paper.bottom ? below : above);
    // Keep the whole plate on the paper so the sheet edge never cuts a label.
    final minX = paper.left + 6;
    final maxX = paper.right - painter.width - 6;
    final origin = Offset(maxX < minX ? minX : centredX.clamp(minX, maxX), y);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          origin.dx - 6,
          origin.dy - 4,
          painter.width + 12,
          painter.height + 8,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = PatternLayerColors.sheet.withValues(alpha: 0.82),
    );
    painter.paint(canvas, origin);
  }

  /// Pixel-space bounds of a ring, used to place its label.
  Rect _boundsOf(List<Point2> points, Placement placement) {
    if (points.isEmpty) {
      return Rect.zero;
    }
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final point in points) {
      final px = _pixels(point, placement);
      minX = px.dx < minX ? px.dx : minX;
      minY = px.dy < minY ? px.dy : minY;
      maxX = px.dx > maxX ? px.dx : maxX;
      maxY = px.dy > maxY ? px.dy : maxY;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  @override
  bool shouldRepaint(covariant PatternPainter oldDelegate) {
    return oldDelegate.panels != panels ||
        oldDelegate.viewport != viewport ||
        oldDelegate.layers != layers ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.selectedCopy != selectedCopy ||
        oldDelegate.selectedVertex != selectedVertex ||
        oldDelegate.table != table ||
        oldDelegate.colors != colors ||
        oldDelegate.visiblePage != visiblePage;
  }
}
