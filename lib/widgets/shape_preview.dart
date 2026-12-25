import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Draws a stitch-line outline on the pattern sheet film.
class ShapePreview extends StatelessWidget {
  const ShapePreview({super.key, required this.points, this.padding = 10});

  final List<Point2> points;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ShapePainter(points, padding),
      child: const SizedBox.expand(),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.points, this.padding);

  final List<Point2> points;
  final double padding;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final b = boundsOf(points);
    final w = b.width == 0 ? 1.0 : b.width;
    final h = b.height == 0 ? 1.0 : b.height;
    final sx = (size.width - padding * 2) / w;
    final sy = (size.height - padding * 2) / h;
    final s = sx < sy ? sx : sy;
    final ox = (size.width - w * s) / 2 - b.minX * s;
    final oy = (size.height - h * s) / 2 - b.minY * s;
    Offset map(Point2 p) => Offset(p.x * s + ox, p.y * s + oy);

    final path = Path()..moveTo(map(points.first).dx, map(points.first).dy);
    for (var i = 1; i < points.length; i++) {
      final o = map(points[i]);
      path.lineTo(o.dx, o.dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = PatternLayerColors.stitch.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = PatternLayerColors.stitch
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.points != points || old.padding != padding;
}
