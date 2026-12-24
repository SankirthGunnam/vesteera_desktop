import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/render/sheet_viewport.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Paints the drafting sheet: paper, grid, panels, and the selected outline.
///
/// Everything is painted in pixels; millimetre coordinates are converted once
/// through [viewport], so stroke widths and text stay legible at any zoom.
class PatternPainter extends CustomPainter {
  const PatternPainter({
    required this.panels,
    required this.viewport,
    required this.layers,
    required this.selectedIndex,
    required this.sheet,
    required this.colors,
  });

  final List<ResolvedPanel> panels;
  final SheetViewport viewport;
  final LayerVisibility layers;
  final int? selectedIndex;
  final SheetLayout sheet;
  final StudioColors colors;

  Offset _pixels(Point2 point) => viewport.toPixels(Offset(point.x, point.y));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.raised);

    final sheetRect = Rect.fromPoints(
      viewport.toPixels(const Offset(0, 0)),
      viewport.toPixels(Offset(sheet.widthMm, sheet.heightMm)),
    );

    canvas.drawRect(sheetRect, Paint()..color = PatternLayerColors.sheet);
    _paintGrid(canvas, size, sheetRect);
    canvas.drawRect(
      sheetRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.border,
    );

    canvas.save();
    canvas.clipRect(sheetRect);
    for (var index = 0; index < panels.length; index++) {
      _paintPanel(canvas, panels[index], index == selectedIndex);
    }
    canvas.restore();
  }

  /// Mild grid in millimetres, coarsened when zoomed out so it stays readable.
  void _paintGrid(Canvas canvas, Size size, Rect sheetRect) {
    final minorStep = viewport.scale * 10 >= 6 ? 10.0 : 50.0;
    final majorStep = minorStep * 5;
    final visible = viewport.visibleMillimetres(size).intersect(
      Rect.fromLTWH(0, 0, sheet.widthMm, sheet.heightMm),
    );
    if (visible.isEmpty) {
      return;
    }

    final minorPaint = Paint()
      ..color = colors.border.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    final majorPaint = Paint()
      ..color = colors.border
      ..strokeWidth = 1;

    for (var x = visible.left - visible.left % minorStep; x <= visible.right; x += minorStep) {
      if (x < 0 || x > sheet.widthMm) {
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

    for (var y = visible.top - visible.top % minorStep; y <= visible.bottom; y += minorStep) {
      if (y < 0 || y > sheet.heightMm) {
        continue;
      }
      final py = viewport.toPixels(Offset(0, y)).dy;
      final isMajor = (y % majorStep).abs() < 1e-6;
      canvas.drawLine(
        Offset(sheetRect.left, py),
        Offset(sheetRect.right, py),
        isMajor ? majorPaint : minorPaint,
      );
    }
  }

  void _paintPanel(Canvas canvas, ResolvedPanel resolved, bool selected) {
    final panel = resolved.panel;

    if (layers.isVisible(PatternLayer.allowance)) {
      canvas.drawPath(
        _closedPath(panel.cutLine),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = PatternLayerColors.allowance,
      );
    }

    if (layers.isVisible(PatternLayer.stitch)) {
      canvas.drawPath(
        _closedPath(panel.stitchLine),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = PatternLayerColors.stitch,
      );
    }

    final foldLine = panel.foldLine;
    if (layers.isVisible(PatternLayer.fold) && foldLine != null && foldLine.length >= 2) {
      _drawDashedPolyline(
        canvas,
        foldLine,
        PatternLayerColors.fold,
        const [6, 4, 2, 4],
      );
    }

    if (layers.isVisible(PatternLayer.grainline)) {
      final grain = panel.grainline;
      if (grain != null) {
        _drawGrainline(canvas, grain.start, grain.end);
      }
    }

    if (layers.isVisible(PatternLayer.notches)) {
      for (final point in resolved.notchPoints) {
        _drawNotch(canvas, point);
      }
    }

    if (layers.isVisible(PatternLayer.labels) && resolved.label.isNotEmpty) {
      _drawLabel(canvas, resolved);
    }

    if (selected) {
      canvas.drawPath(
        _closedPath(panel.stitchLine),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = colors.accent,
      );
      final handlePaint = Paint()..color = colors.accent;
      for (final point in panel.stitchLine) {
        final px = _pixels(point);
        canvas.drawRect(Rect.fromCenter(center: px, width: 6, height: 6), handlePaint);
      }
    }
  }

  Path _closedPath(List<Point2> points) {
    final path = Path();
    if (points.isEmpty) {
      return path;
    }
    final first = _pixels(points.first);
    path.moveTo(first.dx, first.dy);
    for (final point in points.skip(1)) {
      final px = _pixels(point);
      path.lineTo(px.dx, px.dy);
    }
    path.close();
    return path;
  }

  /// Dashes are drawn manually so the pattern reads the same at every zoom.
  void _drawDashedPolyline(
    Canvas canvas,
    List<Point2> points,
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
      final start = _pixels(points[i]);
      final end = _pixels(points[i + 1]);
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

  void _drawGrainline(Canvas canvas, Point2 start, Point2 end) {
    final from = _pixels(start);
    final to = _pixels(end);
    _drawDashedPolyline(canvas, [start, end], PatternLayerColors.grain, const [5, 5]);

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

  void _drawNotch(Canvas canvas, Point2 point) {
    final px = _pixels(point);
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
    final bounds = _boundsOf(resolved.panel.stitchLine);
    final position = viewport.toPixels(Offset(bounds.center.dx, bounds.bottom));

    final painter = TextPainter(
      text: TextSpan(
        text: resolved.label,
        style: TextStyle(
          fontSize: 11,
          height: 1.35,
          color: PatternLayerColors.text,
          fontWeight: FontWeight.w600,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 220);

    final origin = Offset(
      position.dx - painter.width / 2,
      position.dy + 10,
    );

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
  Rect _boundsOf(List<Point2> points) {
    if (points.isEmpty) {
      return Rect.zero;
    }
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = -double.infinity;
    var maxY = -double.infinity;
    for (final point in points) {
      final px = _pixels(point);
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
        oldDelegate.sheet != sheet ||
        oldDelegate.colors != colors;
  }
}