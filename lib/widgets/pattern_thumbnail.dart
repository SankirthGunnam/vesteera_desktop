import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_icon.dart';

/// A small piece of "sheet film" showing a customer's drafted pattern panels
/// (stitch line blue, allowance red), or a generic garment silhouette when the
/// file is measurements-only.
class PatternThumbnail extends StatelessWidget {
  const PatternThumbnail({
    super.key,
    required this.file,
    this.width = 280,
    this.height = 80,
    this.semanticLabel,
  });

  final LibraryFile file;
  final double width;
  final double height;
  final String? semanticLabel;

  /// Most panels drawn; the rest are skipped.
  static const maxPanels = 6;

  /// Convenience for places that only know the garment (garment picker tiles).
  static GarmentKind kindOf(LibraryFile file) => file.garment;

  @override
  Widget build(BuildContext context) {
    final panels = file.hasPanels
        ? file.panels!.take(maxPanels).toList(growable: false)
        : const <PanelInput>[];
    final label =
        semanticLabel ??
        (panels.isEmpty
            ? 'No pattern yet for ${file.garmentLabel}'
            : '${file.garmentLabel} pattern, ${panels.length} '
                  '${panels.length == 1 ? 'panel' : 'panels'}');
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: height,
          child: CustomPaint(
            painter: PatternThumbnailPainter(
              panels: panels,
              garment: file.garment,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pure function of [panels] and [garment].
class PatternThumbnailPainter extends CustomPainter {
  const PatternThumbnailPainter({required this.panels, required this.garment});

  final List<PanelInput> panels;
  final GarmentKind garment;

  static const _margin = 10.0;
  static const _grid = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = PatternLayerColors.sheet,
    );
    final grid = Paint()
      ..color = PatternLayerColors.gridMinor
      ..strokeWidth = 1;
    for (var x = _grid; x < size.width; x += _grid) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = _grid; y < size.height; y += _grid) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final shapes = <_Shape>[
      for (final p in panels.take(PatternThumbnail.maxPanels)) ?_Shape.of(p),
    ];
    if (shapes.isEmpty) {
      final box = math.max(
        0.0,
        math.min(size.width, size.height) - _margin * 2,
      );
      canvas.translate((size.width - box) / 2, (size.height - box) / 2);
      GarmentGlyphPainter(
        garment,
        PatternLayerColors.stitch,
      ).paint(canvas, Size.square(box));
      canvas.restore();
      return;
    }

    final maxH = shapes.map((s) => s.bounds.height).reduce(math.max);
    final gap = maxH * 0.08;
    final totalW =
        shapes.fold<double>(0, (a, s) => a + s.bounds.width) +
        gap * (shapes.length - 1);
    final availW = math.max(1.0, size.width - _margin * 2);
    final availH = math.max(1.0, size.height - _margin * 2);
    final scale = math.min(availW / totalW, availH / maxH);
    var x = (size.width - totalW * scale) / 2;
    final top = (size.height - maxH * scale) / 2;

    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round
      ..color = PatternLayerColors.stitch;
    final cut = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round
      ..color = PatternLayerColors.allowance;
    for (final s in shapes) {
      final origin = Offset(
        x - s.bounds.left * scale,
        top + (maxH - s.bounds.height) / 2 * scale - s.bounds.top * scale,
      );
      Path map(List<Offset> pts) {
        final path = Path();
        for (var i = 0; i < pts.length; i++) {
          final o = origin + pts[i] * scale;
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        return path..close();
      }

      if (s.allowance != null) canvas.drawPath(map(s.allowance!), cut);
      canvas.drawPath(map(s.stitch), stitch);
      x += (s.bounds.width + gap) * scale;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PatternThumbnailPainter old) =>
      !identical(old.panels, panels) && !_samePanels(old.panels, panels) ||
      old.garment != garment;

  static bool _samePanels(List<PanelInput> a, List<PanelInput> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i]) && a[i] != b[i]) return false;
    }
    return true;
  }
}

class _Shape {
  _Shape(this.stitch, this.allowance, this.bounds);

  final List<Offset> stitch;
  final List<Offset>? allowance;
  final Rect bounds;

  static _Shape? of(PanelInput p) {
    final pts = _dedupe([
      for (final Point2 q in p.stitchLine) Offset(q.x, q.y),
    ]);
    if (pts.length < 3) return null;
    final outer = p.seamAllowanceMm > 0
        ? _offset(pts, p.seamAllowanceMm)
        : null;
    var bounds = _bounds(pts);
    if (outer != null) bounds = bounds.expandToInclude(_bounds(outer));
    if (bounds.width <= 0 || bounds.height <= 0) return null;
    return _Shape(pts, outer, bounds);
  }

  static Rect _bounds(List<Offset> pts) {
    var r = Rect.fromLTRB(pts[0].dx, pts[0].dy, pts[0].dx, pts[0].dy);
    for (final p in pts) {
      r = r.expandToInclude(Rect.fromLTRB(p.dx, p.dy, p.dx, p.dy));
    }
    return r;
  }

  static List<Offset> _dedupe(List<Offset> pts) {
    final out = <Offset>[];
    for (final p in pts) {
      if (out.isEmpty || (out.last - p).distance > 1e-6) out.add(p);
    }
    if (out.length > 1 && (out.first - out.last).distance <= 1e-6) {
      out.removeLast();
    }
    return out;
  }

  /// Mitre-offsets a closed polygon outward by [d], with the mitre capped.
  static List<Offset>? _offset(List<Offset> pts, double d) {
    var area = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    if (area == 0) return null;
    final sign = area > 0 ? 1.0 : -1.0;
    final n = pts.length;
    Offset normal(Offset a, Offset b) {
      final e = b - a;
      final len = e.distance;
      if (len == 0) return Offset.zero;
      return Offset(e.dy, -e.dx) / len * sign;
    }

    return [
      for (var i = 0; i < n; i++)
        () {
          final n1 = normal(pts[(i + n - 1) % n], pts[i]);
          final n2 = normal(pts[i], pts[(i + 1) % n]);
          var m = n1 + n2;
          final k = 1 + (n1.dx * n2.dx + n1.dy * n2.dy);
          if (k < 0.3 || m.distance == 0) return pts[i] + n1 * d;
          m = m / k;
          final len = m.distance;
          if (len > 2.5) m = m / len * 2.5;
          return pts[i] + m * d;
        }(),
    ];
  }
}
