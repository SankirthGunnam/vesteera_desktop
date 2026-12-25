import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/bed_size_dialog.dart';
import 'package:vesteera_desktop/widgets/settings_widgets.dart';

const _presets = [
  (300.0, 200.0),
  (400.0, 400.0),
  (600.0, 400.0),
  (900.0, 600.0),
];

String _mm(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

/// "Cutting table & laser": a to-scale picture of the table, its size, presets.
class TableScreen extends StatelessWidget {
  const TableScreen({
    super.key,
    required this.machine,
    this.onOpenLaserSettings,
  });

  final MachineSettings machine;

  /// Link to Settings > Laser machine.
  final VoidCallback? onOpenLaserSettings;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return ListenableBuilder(
      listenable: machine,
      builder: (context, _) {
        final m = machine.machine;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Cutting table & laser'),
              const SizedBox(height: Space.lg),
              Container(
                height: 340,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(Corners.lg),
                  border: Border.all(color: colors.border),
                ),
                child: CustomPaint(
                  painter: _TablePainter(
                    widthMm: m.bedWidthMm,
                    heightMm: m.bedHeightMm,
                    origin: m.originCorner,
                    textColor: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: Space.md),
              Wrap(
                spacing: Space.md,
                runSpacing: Space.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${_mm(m.bedWidthMm)} × ${_mm(m.bedHeightMm)} mm',
                    style: StudioText.num(18, color: colors.textPrimary),
                  ),
                  FilledButton(
                    onPressed: () => showBedSizeDialog(context, machine),
                    child: const Text('Change size'),
                  ),
                  for (final size in _presets)
                    ChoiceChip(
                      label: Text(
                        '${_mm(size.$1)} × ${_mm(size.$2)}',
                        style: StudioText.num(12, color: colors.textPrimary),
                      ),
                      selected:
                          m.bedWidthMm == size.$1 && m.bedHeightMm == size.$2,
                      onSelected: (_) =>
                          machine.setBed(widthMm: size.$1, heightMm: size.$2),
                    ),
                ],
              ),
              const Explainer(
                'Pieces are laid out on pages of this size. What does not fit '
                'continues on page 2.',
              ),
              if (onOpenLaserSettings != null)
                Padding(
                  padding: const EdgeInsets.only(top: Space.sm),
                  child: TextButton(
                    onPressed: onOpenLaserSettings,
                    child: const Text('Laser machine settings'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TablePainter extends CustomPainter {
  _TablePainter({
    required this.widthMm,
    required this.heightMm,
    required this.origin,
    required this.textColor,
  });

  final double widthMm, heightMm;
  final String origin;
  final Color textColor;

  void _label(Canvas c, String t, Offset center) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: StudioText.num(12, color: textColor),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 36.0;
    final avail = Size(size.width - pad * 2, size.height - pad * 2);
    if (avail.width <= 0 || avail.height <= 0) return;
    final scale = (avail.width / widthMm)
        .clamp(0, avail.height / heightMm)
        .toDouble();
    final w = widthMm * scale, h = heightMm * scale;
    final rect = Rect.fromLTWH(
      (size.width - w) / 2,
      (size.height - h) / 2,
      w,
      h,
    );

    canvas.drawRect(rect, Paint()..color = PatternLayerColors.sheet);
    canvas.save();
    canvas.clipRect(rect);
    final minor = Paint()
      ..color = PatternLayerColors.gridMinor
      ..strokeWidth = 0.5;
    final major = Paint()
      ..color = PatternLayerColors.gridMajor
      ..strokeWidth = 0.8;
    // 10 mm lines only when they are at least 4 px apart.
    for (var mm = 0.0; mm <= widthMm; mm += 10) {
      final isMajor = mm % 50 == 0;
      if (!isMajor && 10 * scale < 4) continue;
      final x = rect.left + mm * scale;
      canvas.drawLine(
        Offset(x, rect.top),
        Offset(x, rect.bottom),
        isMajor ? major : minor,
      );
    }
    for (var mm = 0.0; mm <= heightMm; mm += 10) {
      final isMajor = mm % 50 == 0;
      if (!isMajor && 10 * scale < 4) continue;
      final y = rect.top + mm * scale;
      canvas.drawLine(
        Offset(rect.left, y),
        Offset(rect.right, y),
        isMajor ? major : minor,
      );
    }
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = PatternLayerColors.stitch,
    );

    final top = origin.startsWith('top');
    final marker = Offset(rect.left, top ? rect.top : rect.bottom);
    canvas.drawCircle(marker, 6, Paint()..color = PatternLayerColors.allowance);
    _label(canvas, 'origin', marker + Offset(26, top ? 14 : -14));

    _label(canvas, '${_mm(widthMm)} mm', Offset(rect.center.dx, rect.top - 16));
    canvas.save();
    canvas.translate(rect.right + 18, rect.center.dy);
    canvas.rotate(-1.5708);
    _label(canvas, '${_mm(heightMm)} mm', Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TablePainter o) =>
      o.widthMm != widthMm ||
      o.heightMm != heightMm ||
      o.origin != origin ||
      o.textColor != textColor;
}
