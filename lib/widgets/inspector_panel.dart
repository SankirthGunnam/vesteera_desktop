import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/widgets/bed_size_dialog.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Edits the selected panel and reports what will be cut.
class InspectorPanel extends StatefulWidget {
  const InspectorPanel({super.key, required this.controller});

  final DraftController controller;

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final input = controller.selectedInput;
    final panel = controller.selectedPanel;
    final colors = StudioColors.of(context);

    if (input == null || panel == null) {
      return Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(
          'Select a panel to edit it.',
          style: TextStyle(fontSize: 13, color: colors.textSecondary),
        ),
      );
    }

    // A vertex index can outlive the panel it was chosen on; never trust it.
    final selectedVertex = controller.selectedVertex;
    final vertex =
        selectedVertex != null &&
            selectedVertex >= 0 &&
            selectedVertex < input.stitchLine.length
        ? selectedVertex
        : null;

    return Padding(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const _SectionTitle('Panel'),
          TextFormField(
            key: ValueKey('name-${panel.id}'),
            initialValue: input.name,
            decoration: const InputDecoration(
              labelText: 'Name',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onFieldSubmitted: controller.rename,
          ),
          const SizedBox(height: Space.md),

          const _SectionTitle('Seam allowance'),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: input.seamAllowanceMm.clamp(0.0, 30.0),
                  max: 30,
                  divisions: 120,
                  label: '${input.seamAllowanceMm.toStringAsFixed(1)} mm',
                  onChangeStart: (_) => controller.beginEditGroup(),
                  onChanged: controller.setSeamAllowance,
                  onChangeEnd: (_) => controller.endEditGroup(),
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  '${input.seamAllowanceMm.toStringAsFixed(1)} mm',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),

          const _SectionTitle('Cutting'),
          Row(
            children: [
              Text(
                'Cut count',
                style: TextStyle(fontSize: 13, color: colors.textPrimary),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: input.cutCount > 1
                    ? () => controller.setCutCount(input.cutCount - 1)
                    : null,
                icon: const Icon(Icons.remove_circle_outline, size: 18),
              ),
              Text(
                '${input.cutCount}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => controller.setCutCount(input.cutCount + 1),
                icon: const Icon(Icons.add_circle_outline, size: 18),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              'Mirror pair',
              style: TextStyle(fontSize: 13, color: colors.textPrimary),
            ),
            value: input.mirror,
            onChanged: controller.setMirror,
          ),

          const SizedBox(height: Space.sm),
          const _SectionTitle('Personalize'),
          Text(
            'Drag a handle on the canvas, or type a vertex position. Use this when an armhole or neck does not match the customer.',
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: Space.sm),
          if (vertex == null)
            Text(
              'Select a stitch-line handle to edit its millimetre position.',
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _MmField(
                    key: ValueKey(
                      'vx-${panel.id}-${controller.selectedVertex}',
                    ),
                    label: 'X mm',
                    value: input.stitchLine[vertex].x,
                    onCommit: (value) => controller.setSelectedVertex(x: value),
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: _MmField(
                    key: ValueKey(
                      'vy-${panel.id}-${controller.selectedVertex}',
                    ),
                    label: 'Y mm',
                    value: input.stitchLine[vertex].y,
                    onCommit: (value) => controller.setSelectedVertex(y: value),
                  ),
                ),
              ],
            ),

          const SizedBox(height: Space.md),
          const _SectionTitle('Measurements'),
          _StatRow(
            label: 'Stitch length',
            value: '${panel.stitchLengthMm.toStringAsFixed(1)} mm',
          ),
          _StatRow(
            label: 'Cut length',
            value: '${panel.cutLengthMm.toStringAsFixed(1)} mm',
          ),
          _StatRow(label: 'Vertices', value: '${panel.stitchLine.length}'),
          _StatRow(label: 'Notches', value: '${panel.notches.length}'),

          const SizedBox(height: Space.md),
          const _SectionTitle('Cutting table'),
          ..._tableSection(context, controller, panel, colors),
        ],
      ),
    );
  }

  /// What the table means for this panel: how many pieces it makes, where they
  /// land, and whether each one is small enough to cut.
  List<Widget> _tableSection(
    BuildContext context,
    DraftController controller,
    Panel2D panel,
    StudioColors colors,
  ) {
    final machine = controller.machine;
    final index = controller.selectedIndex;
    final mine = controller.layout.pieces
        .where((piece) => piece.panelIndex == index)
        .toList();
    final tooBig = index != null && controller.oversizePanels.contains(index);
    final firstPage = mine.isEmpty
        ? 0
        : mine.map((p) => p.sheet).reduce((a, b) => a < b ? a : b);
    final lastPage = mine.isEmpty
        ? 0
        : mine.map((p) => p.sheet).reduce((a, b) => a > b ? a : b);
    final where = firstPage == lastPage
        ? 'page ${firstPage + 1}'
        : 'pages ${firstPage + 1} to ${lastPage + 1}';
    final table = '${_mm(machine.bedWidthMm)} x ${_mm(machine.bedHeightMm)} mm';

    return [
      Row(
        children: [
          Icon(
            tooBig ? Icons.error_outline : Icons.check_circle_outline,
            size: 16,
            color: tooBig ? colors.error : VesteeraPalette.success,
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Text(
              tooBig ? 'Too big for the table' : 'Fits the $table table',
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
          ),
        ],
      ),
      if (tooBig)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _bedAdvice(panel, machine),
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: colors.textSecondary,
            ),
          ),
        ),
      const SizedBox(height: Space.sm),
      _StatRow(
        label: 'Pieces',
        value: mine.length == 1 ? '1' : '${mine.length}',
      ),
      _StatRow(label: 'Cut on', value: where),
      _StatRow(
        label: 'Whole garment',
        value:
            '${controller.layout.pieces.length} on ${controller.pageCount} '
            '${controller.pageCount == 1 ? 'page' : 'pages'}',
      ),
      const SizedBox(height: Space.xs),
      Wrap(
        spacing: Space.sm,
        children: [
          TextButton(
            onPressed: () => showBedSizeDialog(context, controller.settings),
            child: const Text('Change table size'),
          ),
        ],
      ),
    ];
  }
}

String _mm(double value) => value.toStringAsFixed(0);

/// Say what is too big and what to do about it, in the cutting room's terms.
String _bedAdvice(Panel2D panel, MachineProfile machine) {
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (final point in panel.cutLine) {
    if (point.x < minX) minX = point.x;
    if (point.x > maxX) maxX = point.x;
    if (point.y < minY) minY = point.y;
    if (point.y > maxY) maxY = point.y;
  }
  final bed = '${_mm(machine.bedWidthMm)} x ${_mm(machine.bedHeightMm)} mm';
  if (minX.isInfinite) {
    return 'This panel is larger than the $bed cutting table. '
        'Export SVG or DXF to cut it elsewhere.';
  }
  return 'This panel is ${_mm(maxX - minX)} x ${_mm(maxY - minY)} mm; '
      'the cutting table is $bed, even turned on its side. Make the table size '
      'bigger, export SVG or DXF to cut it on a larger machine, or split the panel.';
}

/// A millimetre field that commits on Enter and when it loses focus, so a
/// typed value is never silently dropped.
class _MmField extends StatefulWidget {
  const _MmField({
    super.key,
    required this.label,
    required this.value,
    required this.onCommit,
  });

  final String label;
  final double value;
  final ValueChanged<double> onCommit;

  @override
  State<_MmField> createState() => _MmFieldState();
}

class _MmFieldState extends State<_MmField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value.toStringAsFixed(1),
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) {
        _commit();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _MmField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Follow drags and nudges, but never overwrite what the user is typing.
    if (!_focus.hasFocus && oldWidget.value != widget.value) {
      _text.text = widget.value.toStringAsFixed(1);
    }
  }

  void _commit() {
    final parsed = double.tryParse(_text.text.trim());
    if (parsed == null) {
      _text.text = widget.value.toStringAsFixed(1);
      return;
    }
    if ((parsed - widget.value).abs() > 0.0001) {
      widget.onCommit(parsed);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _text,
      focusNode: _focus,
      decoration: InputDecoration(
        labelText: widget.label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      onSubmitted: (_) => _commit(),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: StudioColors.of(context).textPrimary,
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
