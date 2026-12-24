import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Show/hide chips for the production layers, laid out as one compact row so
/// they can float over the canvas instead of taking a column of the inspector.
class LayerToggles extends StatelessWidget {
  const LayerToggles({super.key, required this.controller});

  final DraftController controller;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: colors.border),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.xs,
        runSpacing: Space.xs,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.xs),
            child: Text(
              'Layers',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
          for (final layer in PatternLayer.values)
            _LayerChip(
              layer: layer,
              visible: controller.layers.isVisible(layer),
              onChanged: () => controller.toggleLayer(layer),
            ),
        ],
      ),
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({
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
    return Tooltip(
      message: visible ? 'Hide ${layer.label}' : 'Show ${layer.label}',
      child: InkWell(
        borderRadius: BorderRadius.circular(Corners.pill),
        onTap: onChanged,
        child: Opacity(
          opacity: visible ? 1 : 0.45,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.sm,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Corners.pill),
              border: Border.all(
                color: visible ? colors.textSecondary : colors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Swatch sits on paper so dark layers stay visible on a dark UI.
                Container(
                  width: 16,
                  height: 10,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PatternLayerColors.sheet,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Container(
                    width: 11,
                    height: 3,
                    decoration: BoxDecoration(
                      color: _swatch(layer),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    layer.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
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
