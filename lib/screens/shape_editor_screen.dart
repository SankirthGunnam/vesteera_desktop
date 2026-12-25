import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/shape_preview.dart';

/// Draw a closed motif by placing points, then save it to the gallery.
class ShapeEditorScreen extends StatefulWidget {
  const ShapeEditorScreen({super.key, required this.library, this.initial});

  final ShapeLibrary library;
  final CustomShape? initial;

  @override
  State<ShapeEditorScreen> createState() => _ShapeEditorScreenState();
}

class _ShapeEditorScreenState extends State<ShapeEditorScreen> {
  late final _name = TextEditingController(
    text: widget.initial?.name ?? 'Custom shape',
  );
  late List<Point2> _points = [...?widget.initial?.points];
  int? _drag;
  String? _error;
  bool _saving = false;

  static const _board = 240.0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Point2 _toBoard(Offset local, Size size) {
    final x = (local.dx / size.width) * _board;
    final y = (local.dy / size.height) * _board;
    return Point2(x: x.clamp(0, _board), y: y.clamp(0, _board));
  }

  int? _hit(Point2 p) {
    var best = -1;
    var bestD = 8.0;
    for (var i = 0; i < _points.length; i++) {
      final dx = _points[i].x - p.x;
      final dy = _points[i].y - p.y;
      final d = dx * dx + dy * dy;
      if (d < bestD * bestD) {
        bestD = d;
        best = i;
      }
    }
    return best < 0 ? null : best;
  }

  Future<void> _save() async {
    final ring = closeRing(_points);
    if (!isUsableOutline(ring)) {
      setState(() => _error = 'Place at least three points to close a shape.');
      return;
    }
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give the shape a name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final initial = widget.initial;
      final shape = CustomShape(
        id: initial == null || initial.builtin ? '' : initial.id,
        name: name,
        source: ShapeSource.drawn,
        points: normalizeOrigin(ring),
        updatedAt: now,
      );
      final saved = await widget.library.save(shape);
      if (mounted) Navigator.of(context).pop(saved);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save the shape. $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(widget.initial == null ? 'New shape' : 'Edit shape'),
        actions: [
          TextButton(
            onPressed: _points.isEmpty
                ? null
                : () => setState(() {
                    _points = [..._points]..removeLast();
                    _error = null;
                  }),
            child: const Text('Undo point'),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: const ValueKey('shape-editor-save'),
            onPressed: _saving ? null : _save,
            child: const Text('Save to gallery'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: PatternLayerColors.sheet,
                  borderRadius: BorderRadius.circular(Corners.lg),
                  border: Border.all(color: colors.border),
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final size = Size(box.maxWidth, box.maxHeight);
                    return GestureDetector(
                      key: const ValueKey('shape-editor-canvas'),
                      onTapDown: (d) {
                        final p = _toBoard(d.localPosition, size);
                        if (_hit(p) != null) return;
                        setState(() {
                          _points = [..._points, p];
                          _error = null;
                        });
                      },
                      onPanStart: (d) {
                        _drag = _hit(_toBoard(d.localPosition, size));
                      },
                      onPanUpdate: (d) {
                        final i = _drag;
                        if (i == null) return;
                        final p = _toBoard(d.localPosition, size);
                        setState(() {
                          _points = [..._points]..[i] = p;
                        });
                      },
                      onPanEnd: (_) => _drag = null,
                      child: CustomPaint(
                        painter: _EditorPainter(_points),
                        child: const SizedBox.expand(),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: Space.lg),
            SizedBox(
              width: 260,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Click the sheet to place points. Drag a point to move it. '
                    'The last point joins the first when you save.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  TextField(
                    key: const ValueKey('shape-editor-name'),
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  const SizedBox(height: Space.md),
                  Text(
                    '${_points.length} points',
                    style: StudioText.num(13, color: colors.textSecondary),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: Space.sm),
                    Text(
                      _error!,
                      style: TextStyle(color: colors.error, fontSize: 13),
                    ),
                  ],
                  const Spacer(),
                  if (_points.length >= 3)
                    SizedBox(
                      height: 160,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: PatternLayerColors.sheet,
                          borderRadius: BorderRadius.circular(Corners.md),
                        ),
                        child: ShapePreview(points: _points),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorPainter extends CustomPainter {
  _EditorPainter(this.points);

  final List<Point2> points;
  static const _board = 240.0;

  @override
  void paint(Canvas canvas, Size size) {
    Offset map(Point2 p) =>
        Offset(p.x / _board * size.width, p.y / _board * size.height);
    if (points.isEmpty) return;
    final path = Path()..moveTo(map(points.first).dx, map(points.first).dy);
    for (var i = 1; i < points.length; i++) {
      final o = map(points[i]);
      path.lineTo(o.dx, o.dy);
    }
    if (points.length >= 3) path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = PatternLayerColors.stitch
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    final fill = Paint()..color = PatternLayerColors.stitch;
    for (final p in points) {
      canvas.drawCircle(map(p), 4, fill);
    }
  }

  @override
  bool shouldRepaint(_EditorPainter old) => old.points != points;
}
