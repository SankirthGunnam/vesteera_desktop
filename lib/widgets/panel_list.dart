import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// The panels in the document, with add and delete actions.
class PanelList extends StatelessWidget {
  const PanelList({super.key, required this.controller});

  final DraftController controller;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final panels = controller.panels;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, Space.sm),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Panels',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Add panel',
                visualDensity: VisualDensity.compact,
                onPressed: controller.addPanel,
                icon: const Icon(Icons.add, size: 18),
              ),
              IconButton(
                tooltip: 'Delete selected panel',
                visualDensity: VisualDensity.compact,
                onPressed: controller.hasPanels
                    ? controller.removeSelected
                    : null,
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
            ],
          ),
        ),
        Expanded(
          child: panels.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.md),
                    child: Text(
                      'No panels yet.\nAdd one to start drafting.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: colors.textSecondary),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                  itemCount: panels.length,
                  itemBuilder: (context, index) {
                    final panel = panels[index];
                    final selected = controller.selectedIndex == index;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Material(
                        color: selected ? colors.raised : Colors.transparent,
                        borderRadius: BorderRadius.circular(Corners.sm),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Corners.sm),
                          onTap: () => controller.select(index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.sm,
                              vertical: Space.sm,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 3,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? colors.accent
                                        : colors.border,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: Space.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        panel.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${panel.cutLengthMm.toStringAsFixed(0)} mm cut',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (panel.cutCount > 1)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: VesteeraPalette.accent,
                                      borderRadius: BorderRadius.circular(Corners.pill),
                                    ),
                                    child: Text(
                                      'x${panel.cutCount}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: VesteeraPalette.textPrimary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        const Divider(height: 1),
        const Padding(
          padding: EdgeInsets.all(Space.md),
          child: Text(
            'Millimetres, 1:1 scale',
            style: TextStyle(fontSize: 11, color: VesteeraPalette.textTertiary),
          ),
        ),
      ],
    );
  }
}