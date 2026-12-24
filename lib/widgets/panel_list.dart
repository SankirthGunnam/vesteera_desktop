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
          padding: const EdgeInsets.fromLTRB(
            Space.md,
            Space.md,
            Space.md,
            Space.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Panels',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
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
                tooltip: 'Delete selected panel (Ctrl/Cmd+Backspace)',
                visualDensity: VisualDensity.compact,
                onPressed: controller.hasPanels
                    ? () => deleteSelectedWithUndo(context, controller)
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
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.textSecondary,
                      ),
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
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Corners.sm),
                          side: BorderSide(
                            color: selected
                                ? colors.accent
                                : Colors.transparent,
                          ),
                        ),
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
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                      color: colors.border,
                                      borderRadius: BorderRadius.circular(
                                        Corners.pill,
                                      ),
                                    ),
                                    child: Text(
                                      'x${panel.cutCount}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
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
        Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Text(
            'Millimetres, 1:1 scale',
            style: TextStyle(fontSize: 11, color: colors.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// Delete the selected panel and offer to bring it back.
void deleteSelectedWithUndo(BuildContext context, DraftController controller) {
  final name = controller.selectedInput?.name;
  if (name == null) {
    return;
  }
  controller.removeSelected();
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Deleted "$name"'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Undo', onPressed: controller.undo),
      ),
    );
}
