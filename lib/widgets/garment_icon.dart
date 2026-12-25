import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';

/// A tiny line silhouette of a garment, drawn in a 100 x 100 design space.
/// Used on the garment tiles and as the stand-in for files with no panels yet.
class GarmentGlyph extends StatelessWidget {
  const GarmentGlyph({
    super.key,
    required this.garment,
    required this.color,
    this.size = 32,
    this.strokeWidth = 1,
  });

  final GarmentKind garment;
  final Color color;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: GarmentGlyphPainter(garment, color, strokeWidth),
    ),
  );
}

class GarmentGlyphPainter extends CustomPainter {
  const GarmentGlyphPainter(this.garment, this.color, [this.strokeWidth = 1]);

  final GarmentKind garment;
  final Color color;
  final double strokeWidth;

  /// Paths in a 100 x 100 box.
  static List<Path> pathsFor(GarmentKind kind) {
    switch (kind) {
      case GarmentKind.sareeBlouse:
        return [
          Path()
            ..moveTo(38, 14)
            ..quadraticBezierTo(50, 30, 62, 14)
            ..lineTo(80, 20)
            ..lineTo(94, 40)
            ..lineTo(83, 47)
            ..lineTo(76, 40)
            ..quadraticBezierTo(72, 62, 73, 84)
            ..lineTo(27, 84)
            ..quadraticBezierTo(28, 62, 24, 40)
            ..lineTo(17, 47)
            ..lineTo(6, 40)
            ..lineTo(20, 20)
            ..close(),
        ];
      case GarmentKind.lehenga:
        return [
          Path()
            ..moveTo(35, 12)
            ..lineTo(65, 12)
            ..lineTo(65, 20)
            ..quadraticBezierTo(80, 55, 94, 86)
            ..quadraticBezierTo(50, 94, 6, 86)
            ..quadraticBezierTo(20, 55, 35, 20)
            ..close(),
          Path()
            ..moveTo(35, 20)
            ..lineTo(65, 20),
        ];
      case GarmentKind.petticoat:
        return [
          Path()
            ..moveTo(36, 14)
            ..lineTo(64, 14)
            ..lineTo(64, 22)
            ..quadraticBezierTo(72, 55, 82, 86)
            ..quadraticBezierTo(50, 91, 18, 86)
            ..quadraticBezierTo(28, 55, 36, 22)
            ..close(),
          Path()
            ..moveTo(36, 22)
            ..lineTo(64, 22),
        ];
      case GarmentKind.kameez:
        return [
          Path()
            ..moveTo(40, 8)
            ..quadraticBezierTo(50, 20, 60, 8)
            ..lineTo(78, 14)
            ..lineTo(92, 34)
            ..lineTo(82, 40)
            ..lineTo(74, 32)
            ..quadraticBezierTo(70, 50, 74, 64)
            ..lineTo(78, 94)
            ..lineTo(22, 94)
            ..lineTo(26, 64)
            ..quadraticBezierTo(30, 50, 26, 32)
            ..lineTo(18, 40)
            ..lineTo(8, 34)
            ..lineTo(22, 14)
            ..close(),
          Path()
            ..moveTo(26, 64)
            ..lineTo(26, 94),
        ];
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = strokeWidth * 100 / side
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (final p in pathsFor(garment)) {
      canvas.drawPath(p, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GarmentGlyphPainter old) =>
      old.garment != garment ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}
