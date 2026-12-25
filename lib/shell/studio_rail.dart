import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/shell/format.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Rail width, expanded and collapsed (icons only).
const double railWide = 232;
const double railNarrow = 64;

/// Below this window width the rail collapses to icons.
const double railCollapseBelow = 1260;

/// The left rail: mark, studio slot, sections, settings and the data folder.
class StudioRail extends StatelessWidget {
  const StudioRail({
    super.key,
    required this.section,
    required this.onSelect,
    required this.collapsed,
    required this.studio,
    required this.library,
  });

  final StudioSection section;
  final ValueChanged<StudioSection> onSelect;
  final bool collapsed;
  final StudioSettings studio;
  final CustomerLibrary library;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([studio, library]),
      builder: (context, _) {
        final count = library.customers.length;
        return Container(
          key: const ValueKey('studio-rail'),
          width: collapsed ? railNarrow : railWide,
          decoration: const BoxDecoration(
            color: VesteeraDarkPalette.surface,
            border: Border(
              right: BorderSide(color: VesteeraDarkPalette.border),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Brand(collapsed: collapsed),
              _StudioSlot(
                collapsed: collapsed,
                studio: studio,
                onTap: () => onSelect(StudioSection.settings),
              ),
              const SizedBox(height: 8),
              RailItem(
                key: const ValueKey('nav-home'),
                icon: Icons.home_outlined,
                label: 'Home',
                hint: '${modifierLabel}1',
                selected: section == StudioSection.home,
                collapsed: collapsed,
                onTap: () => onSelect(StudioSection.home),
              ),
              RailItem(
                key: const ValueKey('nav-customers'),
                icon: Icons.people_outline,
                label: 'Customers',
                hint: '${modifierLabel}2',
                badge: '$count',
                selected: section == StudioSection.customers,
                collapsed: collapsed,
                onTap: () => onSelect(StudioSection.customers),
              ),
              RailItem(
                key: const ValueKey('nav-garments'),
                icon: Icons.checkroom_outlined,
                label: 'Garments & patterns',
                hint: '${modifierLabel}3',
                selected: section == StudioSection.garments,
                collapsed: collapsed,
                onTap: () => onSelect(StudioSection.garments),
              ),
              RailItem(
                key: const ValueKey('nav-table'),
                icon: Icons.grid_on_outlined,
                label: 'Cutting table & laser',
                hint: '${modifierLabel}4',
                selected: section == StudioSection.table,
                collapsed: collapsed,
                onTap: () => onSelect(StudioSection.table),
              ),
              const Spacer(),
              RailItem(
                key: const ValueKey('nav-settings'),
                icon: Icons.tune,
                label: 'Settings',
                hint: '$modifierLabel,',
                selected: section == StudioSection.settings,
                collapsed: collapsed,
                onTap: () => onSelect(StudioSection.settings),
              ),
              const SizedBox(height: 8),
              _Footer(collapsed: collapsed, library: library, count: count),
            ],
          ),
        );
      },
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 16),
      child: Row(
        mainAxisAlignment: collapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: VesteeraPalette.primary,
              borderRadius: BorderRadius.circular(Corners.md),
            ),
            child: const Text(
              'V',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          if (!collapsed) ...[
            const SizedBox(width: 10),
            const Text(
              'Vesteera',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: VesteeraDarkPalette.textPrimary,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _StudioSlot extends StatelessWidget {
  const _StudioSlot({
    required this.collapsed,
    required this.studio,
    required this.onTap,
  });

  final bool collapsed;
  final StudioSettings studio;
  final VoidCallback onTap;

  String get _initials {
    final parts = studio.shopName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '+';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final name = studio.shopName.trim();
    final unset = name.isEmpty;
    final monogram = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: VesteeraDarkPalette.raised,
        border: Border.all(color: VesteeraDarkPalette.border),
        borderRadius: BorderRadius.circular(Corners.sm),
      ),
      child: Text(
        _initials,
        style: StudioText.num(11, color: VesteeraDarkPalette.textSecondary),
      ),
    );
    final Widget body = collapsed
        ? Center(child: monogram)
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                monogram,
                const SizedBox(width: 10),
                Expanded(
                  child: unset
                      ? const Text(
                          'Name your studio',
                          style: TextStyle(
                            fontSize: 13,
                            color: VesteeraDarkPalette.textSecondary,
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: VesteeraDarkPalette.textPrimary,
                              ),
                            ),
                            if (studio.place.trim().isNotEmpty)
                              Text(
                                studio.place.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: VesteeraDarkPalette.textTertiary,
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );
    final slot = Tooltip(
      message: unset ? 'Name your studio' : name,
      child: InkWell(
        key: const ValueKey('studio-slot'),
        borderRadius: BorderRadius.circular(Corners.md),
        hoverColor: VesteeraDarkPalette.raised,
        onTap: onTap,
        child: CustomPaint(
          painter: _SlotBorder(dashed: unset),
          child: SizedBox(height: collapsed ? 44 : 50, child: body),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12),
      child: slot,
    );
  }
}

class _SlotBorder extends CustomPainter {
  _SlotBorder({required this.dashed});

  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = dashed
          ? VesteeraDarkPalette.controlBorder
          : VesteeraDarkPalette.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(Corners.md),
    );
    if (!dashed) {
      canvas.drawRRect(rrect, paint);
      return;
    }
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
        d += 8;
      }
    }
  }

  @override
  bool shouldRepaint(_SlotBorder old) => old.dashed != dashed;
}

/// One entry of the rail. 36 high, icon + label + a right-hand hint.
class RailItem extends StatelessWidget {
  const RailItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.onTap,
    this.hint,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  /// Keyboard shortcut, shown dim on the right.
  final String? hint;

  /// A live count that replaces the hint (Customers).
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected
        ? VesteeraPalette.accent
        : VesteeraDarkPalette.textSecondary;
    final textColor = selected
        ? VesteeraDarkPalette.textPrimary
        : VesteeraDarkPalette.textSecondary;
    final right = badge ?? hint;
    final content = collapsed
        ? Center(child: Icon(icon, size: 18, color: iconColor))
        : Row(
            children: [
              const SizedBox(width: 10),
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
              ),
              if (right != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    right,
                    style: StudioText.num(
                      11,
                      color: VesteeraDarkPalette.textTertiary,
                    ),
                  ),
                ),
            ],
          );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: collapsed ? 10 : 12,
        vertical: 1,
      ),
      child: Tooltip(
        message: collapsed ? '$label${hint == null ? '' : '  $hint'}' : '',
        waitDuration: const Duration(milliseconds: 400),
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: Material(
            color: selected ? VesteeraDarkPalette.raised : Colors.transparent,
            borderRadius: BorderRadius.circular(Corners.sm),
            child: InkWell(
              borderRadius: BorderRadius.circular(Corners.sm),
              hoverColor: VesteeraDarkPalette.raised,
              onTap: onTap,
              child: SizedBox(height: collapsed ? 44 : 36, child: content),
            ),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.collapsed,
    required this.library,
    required this.count,
  });

  final bool collapsed;
  final CustomerLibrary library;
  final int count;

  @override
  Widget build(BuildContext context) {
    final path = middleEllipsis(library.folder, max: 28);
    final label =
        '$count ${count == 1 ? 'customer' : 'customers'} on this computer';
    return Tooltip(
      message: '$label\n${library.folder}',
      child: Container(
        height: collapsed ? 52 : 64,
        alignment: collapsed ? Alignment.center : Alignment.centerLeft,
        padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 16),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: VesteeraDarkPalette.border)),
        ),
        child: collapsed
            ? const Icon(
                Icons.folder_outlined,
                size: 18,
                color: VesteeraDarkPalette.textTertiary,
              )
            : Row(
                children: [
                  const Icon(
                    Icons.folder_outlined,
                    size: 16,
                    color: VesteeraDarkPalette.textTertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          key: const ValueKey('rail-footer-count'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: VesteeraDarkPalette.textTertiary,
                          ),
                        ),
                        Text(
                          path,
                          key: const ValueKey('rail-footer-path'),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: VesteeraDarkPalette.textTertiary,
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
