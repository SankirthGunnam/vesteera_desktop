import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/shape_editor_screen.dart';
import 'package:vesteera_desktop/screens/shapes_gallery.dart';
import 'package:vesteera_desktop/screens/styles_screen.dart';
import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/shapes/shape_import.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/settings_widgets.dart';

class _Info {
  const _Info(this.kind, this.name, this.blurb, this.measures, this.panels);

  final GarmentKind kind;
  final String name;
  final String blurb;
  final List<String> measures;
  final List<String> panels;
}

const _garments = [
  _Info(
    GarmentKind.sareeBlouse,
    'Saree blouse',
    'A fitted blouse with darts, a shaped neck and a set-in sleeve.',
    [
      'Bust',
      'Waist',
      'Shoulder',
      'Blouse length',
      'Bust level',
      'Sleeve length',
      'Sleeve round',
      'Front neck depth',
      'Back neck depth',
      'Armhole depth',
    ],
    ['Front', 'Back', 'Sleeve', 'Belt', 'Placket'],
  ),
  _Info(
    GarmentKind.lehenga,
    'Lehenga',
    'A flared skirt cut in kalis, finished with a waistband.',
    ['Waist', 'Hip', 'Lehenga length', 'Waist ease', 'Kali count'],
    ['Kali', 'Waistband'],
  ),
  _Info(
    GarmentKind.petticoat,
    'Petticoat',
    'A plain underskirt panelled to the waist with a belt.',
    [
      'Waist',
      'Hip',
      'Petticoat length',
      'Waist ease',
      'Belt width',
      'Panel count',
    ],
    ['Petticoat panel', 'Belt'],
  ),
  _Info(
    GarmentKind.kameez,
    'Kameez',
    'A long tunic with side slits and a set-in sleeve.',
    [
      'Bust',
      'Waist',
      'Hip',
      'Across back',
      'Kameez length',
      'Sleeve length',
      'Sleeve round',
      'Front neck depth',
      'Back neck depth',
      'Armhole depth',
      'Side slit',
    ],
    ['Front', 'Back', 'Sleeve'],
  ),
];

enum GarmentsTab { patterns, styles, shapes }

/// "Garments & patterns": what each garment drafts and needs, the style
/// catalogue, and the motif gallery for pieces stitched onto a dress.
class GarmentsScreen extends StatefulWidget {
  const GarmentsScreen({
    super.key,
    required this.onStartGarment,
    this.onStartWithStyle,
    this.onOpenShape,
    this.shapes,
    this.pickShapeFile,
    this.importShapeFile,
    this.initialTab = GarmentsTab.patterns,
  });

  final void Function(GarmentKind garment) onStartGarment;

  /// A new measurement with a style already chosen. When null the Styles tab
  /// starts the plain garment.
  final void Function(GarmentKind garment, StyleSelection style)?
  onStartWithStyle;

  /// Opens a gallery shape in the studio. When null, a tap opens the editor.
  final void Function(CustomShape shape)? onOpenShape;

  /// Saved motifs. When null the gallery keeps shapes for this session only.
  final ShapeLibrary? shapes;

  final ShapeOpenPicker? pickShapeFile;
  final Future<ImportedShape> Function(String path)? importShapeFile;
  final GarmentsTab initialTab;

  @override
  State<GarmentsScreen> createState() => _GarmentsScreenState();
}

class _GarmentsScreenState extends State<GarmentsScreen> {
  late GarmentsTab _tab = widget.initialTab;
  late final MemoryShapeLibrary _ownedLibrary = MemoryShapeLibrary();

  ShapeLibrary get _shapes => widget.shapes ?? _ownedLibrary;

  @override
  void dispose() {
    if (widget.shapes == null) {
      _ownedLibrary.dispose();
    }
    super.dispose();
  }

  Future<void> _openShape(CustomShape shape) async {
    final open = widget.onOpenShape;
    if (open != null) {
      open(shape);
      return;
    }
    await Navigator.of(context).push<CustomShape>(
      MaterialPageRoute(
        builder: (_) => ShapeEditorScreen(library: _shapes, initial: shape),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    Widget tab(GarmentsTab t, String label) {
      final on = _tab == t;
      return InkWell(
        key: ValueKey('garments-tab-${t.name}'),
        onTap: () => setState(() => _tab = t),
        borderRadius: BorderRadius.circular(Corners.md),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? colors.raised : Colors.transparent,
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(color: on ? colors.accent : colors.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: on ? FontWeight.w600 : FontWeight.w500,
              color: on ? colors.textPrimary : colors.textSecondary,
            ),
          ),
        ),
      );
    }

    final switcher = Row(
      children: [
        tab(GarmentsTab.patterns, 'Patterns'),
        const SizedBox(width: 8),
        tab(GarmentsTab.styles, 'Styles'),
        const SizedBox(width: 8),
        tab(GarmentsTab.shapes, 'Shapes'),
      ],
    );
    if (_tab == GarmentsTab.styles || _tab == GarmentsTab.shapes) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Space.xl, Space.lg, Space.xl, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            switcher,
            const SizedBox(height: Space.md),
            Expanded(
              child: _tab == GarmentsTab.styles
                  ? StylesScreen(
                      onStart:
                          widget.onStartWithStyle ??
                          (g, _) => widget.onStartGarment(g),
                    )
                  : ShapesGallery(
                      library: _shapes,
                      onOpenShape: _openShape,
                      pickFile: widget.pickShapeFile,
                      importFile: widget.importShapeFile,
                    ),
            ),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          switcher,
          const SizedBox(height: Space.md),
          const SectionHeader(
            title: 'Garments & patterns',
            subtitle:
                'Pick a garment to take measurements and draft its pattern, '
                'or open Shapes for motifs to stitch onto a dress.',
          ),
          const SizedBox(height: Space.lg),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 900 ? 2 : 1;
              final w = (c.maxWidth - (cols - 1) * Space.md) / cols;
              return Wrap(
                spacing: Space.md,
                runSpacing: Space.md,
                children: [
                  for (final g in _garments)
                    SizedBox(
                      width: w,
                      child: _GarmentCard(
                        info: g,
                        onStart: () => widget.onStartGarment(g.kind),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GarmentCard extends StatelessWidget {
  const _GarmentCard({required this.info, required this.onStart});

  final _Info info;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final small = TextStyle(
      fontSize: 12.5,
      height: 1.5,
      color: colors.textSecondary,
    );
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(Corners.lg),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 84,
            height: 104,
            decoration: BoxDecoration(
              color: PatternLayerColors.sheet,
              borderRadius: BorderRadius.circular(Corners.md),
            ),
            child: CustomPaint(painter: _GlyphPainter(info.kind)),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(info.blurb, style: small),
                const SizedBox(height: Space.sm),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Needs  ',
                        style: TextStyle(color: colors.textTertiary),
                      ),
                      TextSpan(text: info.measures.join(', ')),
                    ],
                  ),
                  style: small,
                ),
                const SizedBox(height: Space.xs),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Makes  ',
                        style: TextStyle(color: colors.textTertiary),
                      ),
                      TextSpan(text: info.panels.join(', ')),
                    ],
                  ),
                  style: small,
                ),
                const SizedBox(height: Space.md),
                FilledButton(
                  key: ValueKey('start-${info.kind.name}'),
                  onPressed: onStart,
                  child: const Text('Start'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.kind);

  final GarmentKind kind;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = PatternLayerColors.stitch
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;
    final w = s.width, h = s.height;
    Offset o(double x, double y) => Offset(w * x, h * y);
    final path = Path();
    switch (kind) {
      case GarmentKind.sareeBlouse:
        path
          ..moveTo(w * .18, h * .2)
          ..lineTo(w * .36, h * .14)
          ..quadraticBezierTo(w * .5, h * .34, w * .64, h * .14)
          ..lineTo(w * .82, h * .2)
          ..lineTo(w * .9, h * .4)
          ..lineTo(w * .76, h * .45)
          ..lineTo(w * .74, h * .78)
          ..lineTo(w * .26, h * .78)
          ..lineTo(w * .24, h * .45)
          ..lineTo(w * .1, h * .4)
          ..close();
      case GarmentKind.lehenga:
        path
          ..moveTo(w * .36, h * .15)
          ..lineTo(w * .64, h * .15)
          ..lineTo(w * .64, h * .25)
          ..lineTo(w * .88, h * .85)
          ..quadraticBezierTo(w * .5, h * .93, w * .12, h * .85)
          ..lineTo(w * .36, h * .25)
          ..close();
        canvas.drawLine(o(.5, .25), o(.5, .89), p);
      case GarmentKind.petticoat:
        path
          ..moveTo(w * .34, h * .2)
          ..lineTo(w * .66, h * .2)
          ..lineTo(w * .74, h * .82)
          ..lineTo(w * .26, h * .82)
          ..close();
        canvas.drawLine(o(.35, .3), o(.65, .3), p);
      case GarmentKind.kameez:
        path
          ..moveTo(w * .32, h * .1)
          ..quadraticBezierTo(w * .5, h * .22, w * .68, h * .1)
          ..lineTo(w * .86, h * .2)
          ..lineTo(w * .92, h * .42)
          ..lineTo(w * .78, h * .46)
          ..lineTo(w * .74, h * .9)
          ..lineTo(w * .26, h * .9)
          ..lineTo(w * .22, h * .46)
          ..lineTo(w * .08, h * .42)
          ..lineTo(w * .14, h * .2)
          ..close();
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.kind != kind;
}
