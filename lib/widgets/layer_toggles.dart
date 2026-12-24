import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Show/hide switches for the production layers.
class LayerToggles extends StatelessWidget {
  const LayerToggles({super.key, required this.controller});

  final DraftController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, Space.sm),
          child: Text(
            'Layers',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: StudioColors.of(context).textSecondary,
            ),
          ),
        ),
        for (final layer in PatternLayer.values)
          _LayerRow(
            layer: layer,
            visible: controller.layers.isVisible(layer),
            onChanged: () => controller.toggleLayer(layer),
          ),
      ],
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    required this.layer,
    required this.visible,
    required this.onChanged,
  });

  final PatternLayer layer;
  final bool visible;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return InkWell(
      onTap: onChanged,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: visible,
                onChanged: (_) => onChanged(),
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: Space.sm),
            Container(
              width: 14,
              height: 3,
              decoration: BoxDecoration(
                color: _swatch(layer),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Text(
                layer.label,
                style: TextStyle(fontSize: 13, color: colors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _swatch(PatternLayer layer) {
    switch (layer) {
      case PatternLayer.stitch:
        return PatternLayerColors.stitch;
      case PatternLayer.allowance:
        return PatternLayerColors.allowance;
      case PatternLayer.notches:
        return PatternLayerColors.notch;
      case PatternLayer.grainline:
        return PatternLayerColors.grain;
      case PatternLayer.fold:
        return PatternLayerColors.fold;
      case PatternLayer.labels:
        return PatternLayerColors.text;
    }
  }
}