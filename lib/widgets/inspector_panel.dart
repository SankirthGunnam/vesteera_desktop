import 'package:material_ui/material_ui.dart';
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
  Panel2D? _planFor;
  ToolpathPlan? _plan;

  /// Toolpath planning is only needed when the panel actually changes, not on
  /// every rebuild caused by zooming or selecting a layer.
  ToolpathPlan? _planForPanel(Panel2D panel) {
    if (!identical(_planFor, panel)) {
      _planFor = panel;
      _plan = widget.controller.planSelectedGcode();
    }
    return _plan;
  }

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

    final plan = _planForPanel(panel);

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
                  onChanged: controller.setSeamAllowance,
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
              Text('Cut count', style: TextStyle(fontSize: 13, color: colors.textPrimary)),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: input.cutCount > 1
                    ? () => controller.setCutCount(input.cutCount - 1)
                    : null,
                icon: const Icon(Icons.remove_circle_outline, size: 18),
              ),
              Text('${input.cutCount}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
            title: Text('Mirror pair', style: TextStyle(fontSize: 13, color: colors.textPrimary)),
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
          if (controller.selectedVertex == null)
            Text(
              'Select a stitch-line handle to edit its millimetre position.',
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey(
                      'vx-${panel.id}-${controller.selectedVertex}-${input.stitchLine[controller.selectedVertex!].x}',
                    ),
                    initialValue: input.stitchLine[controller.selectedVertex!].x
                        .toStringAsFixed(1),
                    decoration: const InputDecoration(
                      labelText: 'X mm',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onFieldSubmitted: (raw) {
                      final value = double.tryParse(raw.trim());
                      if (value != null) {
                        controller.setSelectedVertex(x: value);
                      }
                    },
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: TextFormField(
                    key: ValueKey(
                      'vy-${panel.id}-${controller.selectedVertex}-${input.stitchLine[controller.selectedVertex!].y}',
                    ),
                    initialValue: input.stitchLine[controller.selectedVertex!].y
                        .toStringAsFixed(1),
                    decoration: const InputDecoration(
                      labelText: 'Y mm',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onFieldSubmitted: (raw) {
                      final value = double.tryParse(raw.trim());
                      if (value != null) {
                        controller.setSelectedVertex(y: value);
                      }
                    },
                  ),
                ),
              ],
            ),

          const SizedBox(height: Space.md),
          const _SectionTitle('Measurements'),
          _StatRow(label: 'Stitch length', value: '${panel.stitchLengthMm.toStringAsFixed(1)} mm'),
          _StatRow(label: 'Cut length', value: '${panel.cutLengthMm.toStringAsFixed(1)} mm'),
          _StatRow(label: 'Vertices', value: '${panel.stitchLine.length}'),
          _StatRow(label: 'Notches', value: '${panel.notches.length}'),

          const SizedBox(height: Space.md),
          const _SectionTitle('Laser job'),
          if (plan == null)
            Text('No toolpaths', style: TextStyle(fontSize: 12, color: colors.textSecondary))
          else ...[
            Row(
              children: [
                Icon(
                  plan.fitsOnBed ? Icons.check_circle_outline : Icons.error_outline,
                  size: 16,
                  color: plan.fitsOnBed ? VesteeraPalette.success : VesteeraPalette.error,
                ),
                const SizedBox(width: Space.xs),
                Expanded(
                  child: Text(
                    plan.fitsOnBed ? 'Fits the 300 x 200 mm bed' : 'Does not fit the bed',
                    style: TextStyle(fontSize: 12, color: colors.textPrimary),
                  ),
                ),
              ],
            ),
            if (!plan.fitsOnBed)
              for (final issue in plan.issues)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    issue,
                    style: const TextStyle(fontSize: 11, color: VesteeraPalette.error),
                  ),
                ),
            const SizedBox(height: Space.sm),
            _StatRow(label: 'Toolpaths', value: '${plan.toolpaths.length}'),
            _StatRow(label: 'Path length', value: '${plan.totalLengthMm.toStringAsFixed(0)} mm'),
            _StatRow(
              label: 'Est. cut time',
              value: '${plan.estimatedTimeMin.toStringAsFixed(1)} min',
            ),
          ],
        ],
      ),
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
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: StudioColors.of(context).textSecondary,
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
            child: Text(label, style: TextStyle(fontSize: 12, color: colors.textSecondary)),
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