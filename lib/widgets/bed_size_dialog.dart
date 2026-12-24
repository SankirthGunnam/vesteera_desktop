import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Lets the tailor say how big their cutting table is.
///
/// Every shop's table is different. The layout, the "does it fit" checks, the
/// exports and the laser preview all follow this size.
Future<void> showBedSizeDialog(BuildContext context, MachineSettings settings) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BedSizeDialog(settings: settings),
  );
}

class _BedSizeDialog extends StatefulWidget {
  const _BedSizeDialog({required this.settings});

  final MachineSettings settings;

  @override
  State<_BedSizeDialog> createState() => _BedSizeDialogState();
}

class _BedSizeDialogState extends State<_BedSizeDialog> {
  /// Common laser bed sizes, as width x height in millimetres.
  static const _presets = [
    (300.0, 200.0),
    (400.0, 400.0),
    (600.0, 400.0),
    (900.0, 600.0),
  ];

  late final _width = TextEditingController(
    text: _fmt(widget.settings.machine.bedWidthMm),
  );
  late final _height = TextEditingController(
    text: _fmt(widget.settings.machine.bedHeightMm),
  );
  String? _problem;

  static String _fmt(double mm) =>
      mm == mm.roundToDouble() ? mm.round().toString() : mm.toString();

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final problem = await widget.settings.setBed(
      widthMm: double.tryParse(_width.text.trim()) ?? double.nan,
      heightMm: double.tryParse(_height.text.trim()) ?? double.nan,
    );
    if (!mounted) {
      return;
    }
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop();
  }

  void _usePreset((double, double) size) {
    setState(() {
      _width.text = _fmt(size.$1);
      _height.text = _fmt(size.$2);
      _problem = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);

    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        side: BorderSide(color: colors.border),
      ),
      title: const Text(
        'Cutting table size',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The usable size of the table you cut on, which is also the laser bed. '
              'Pieces are laid out to fit it. What does not fit continues on page 2, '
              'and so on.',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: Space.md),
            Row(
              children: [
                Expanded(child: _field('Width', _width)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                  child: Text(
                    '×',
                    style: TextStyle(color: colors.textTertiary),
                  ),
                ),
                Expanded(child: _field('Height', _height)),
              ],
            ),
            const SizedBox(height: Space.md),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                for (final size in _presets)
                  ActionChip(
                    label: Text(
                      '${_fmt(size.$1)} × ${_fmt(size.$2)}',
                      style: StudioText.num(12, color: colors.textPrimary),
                    ),
                    onPressed: () => _usePreset(size),
                  ),
              ],
            ),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, size: 16, color: colors.error),
                    const SizedBox(width: Space.xs),
                    Expanded(
                      child: Text(
                        _problem!,
                        style: TextStyle(color: colors.error, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.settings.isDefault
              ? null
              : () async {
                  await widget.settings.reset();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
          child: const Text('Reset to default'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _apply, child: const Text('Save')),
      ],
    );
  }

  Widget _field(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.end,
      style: StudioText.num(15),
      onSubmitted: (_) => _apply(),
      decoration: InputDecoration(labelText: label, suffixText: 'mm'),
    );
  }
}
