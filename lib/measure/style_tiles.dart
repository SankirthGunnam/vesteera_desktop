import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/measure/measure_widgets.dart'
    show DashedBorderPainter;
import 'package:vesteera_desktop/measure/style_glyph.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_extras.dart';
import 'package:vesteera_desktop/styles/style_search.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// Axes drawn as picture tiles; the rest are short text chips.
const Set<String> kTileAxes = {
  'construction',
  'front_neck',
  'back_neck',
  'sleeve_length',
  'sleeve_shape',
  'silhouette',
  'type',
};

bool isTileAxis(StyleAxis axis) => kTileAxes.contains(axis.id);

/// The small mark for an availability: page = note, clock = soon.
class AvailabilityMark extends StatelessWidget {
  const AvailabilityMark(this.availability, {super.key, this.size = 13});
  final StyleAvailability availability;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return switch (availability) {
      StyleAvailability.draftsToday => Icon(
        Icons.check_circle_outline,
        size: size,
        color: c.textSecondary,
      ),
      StyleAvailability.savesAsNote => Icon(
        Icons.description_outlined,
        size: size,
        color: c.textSecondary,
      ),
      StyleAvailability.comingSoon => Icon(
        Icons.schedule,
        size: size,
        color: c.textTertiary,
      ),
    };
  }
}

/// "Shapes the pattern" / "Saved as a note" / "Coming soon" with its mark.
class AvailabilityTag extends StatelessWidget {
  const AvailabilityTag(this.availability, {super.key, this.fontSize = 11.5});
  final StyleAvailability availability;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AvailabilityMark(availability, size: fontSize + 1.5),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            availabilityLabel(availability),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              color: availability == StyleAvailability.comingSoon
                  ? c.textTertiary
                  : c.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

String _caption(StyleOption o) {
  switch (o.availability) {
    case StyleAvailability.comingSoon:
      return 'Coming soon';
    case StyleAvailability.savesAsNote:
      return 'Note only';
    case StyleAvailability.draftsToday:
      final needs = o.addsMeasurements
          .where((k) => !kStyleParameterKeys.contains(k))
          .toList();
      if (needs.isEmpty) return '';
      if (needs.length == 1) {
        return '+ ${styleMeasureLabel(needs.first).toLowerCase()}';
      }
      return '+${needs.length} measures';
  }
}

/// One option: a picture tile, or a text chip. Selected = yellow outline and
/// check. Coming soon = dashed, not pickable, but still focusable so it can be
/// read.
class StyleOptionTile extends StatefulWidget {
  const StyleOptionTile({
    super.key,
    required this.option,
    required this.selected,
    required this.focusNode,
    required this.onPick,
    required this.onActive,
    this.chip = false,
    this.dimmed = false,
    this.readOnly = false,
    this.axisCaption,
  });

  final StyleOption option;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onPick;

  /// Hover or keyboard focus started (true) or ended (false).
  final ValueChanged<bool> onActive;
  final bool chip;
  final bool dimmed;

  /// Browse page: tiles are read-only (pick = open details).
  final bool readOnly;

  /// Search results show the axis name under the label.
  final String? axisCaption;

  static const tileWidth = 92.0;
  static const tileHeight = 118.0;

  @override
  State<StyleOptionTile> createState() => _StyleOptionTileState();
}

class _StyleOptionTileState extends State<StyleOptionTile> {
  bool _hover = false;
  bool _focus = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(StyleOptionTile old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    final f = widget.focusNode.hasFocus;
    if (f == _focus) return;
    setState(() => _focus = f);
    _report();
  }

  void _report() => widget.onActive(_hover || _focus);

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final o = widget.option;
    final soon = !o.selectable;
    final selected = widget.selected;
    final caption = _caption(o);
    final borderColor = selected
        ? c.accent
        : (_hover ? c.controlBorder : c.border);
    final label = widget.axisCaption == null ? o.label : o.label;
    final semantics =
        '$label, ${availabilityLabel(o.availability)}'
        '${caption.startsWith('+') ? ', $caption' : ''}'
        '${widget.axisCaption == null ? '' : ', ${widget.axisCaption}'}';

    Widget core;
    if (widget.chip) {
      core = Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: soon ? Colors.transparent : c.raised,
          borderRadius: BorderRadius.circular(Corners.md),
          border: soon
              ? null
              : Border.all(color: borderColor, width: selected ? 1.5 : 1),
        ),
        foregroundDecoration: soon ? null : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              Icon(Icons.check, size: 14, color: c.accent),
              const SizedBox(width: 6),
            ],
            Text(
              o.label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: soon ? c.textTertiary : c.textPrimary,
              ),
            ),
            if (o.availability != StyleAvailability.draftsToday) ...[
              const SizedBox(width: 6),
              AvailabilityMark(o.availability, size: 12),
            ],
          ],
        ),
      );
      if (soon) {
        core = CustomPaint(
          foregroundPainter: DashedBorderPainter(
            color: c.controlBorder,
            radius: Corners.md,
          ),
          child: core,
        );
      }
    } else {
      core = SizedBox(
        width: StyleOptionTile.tileWidth,
        height: StyleOptionTile.tileHeight,
        child: Stack(
          children: [
            Positioned.fill(
              child: soon
                  ? CustomPaint(
                      foregroundPainter: DashedBorderPainter(
                        color: c.controlBorder,
                        radius: Corners.md,
                      ),
                      child: const SizedBox.expand(),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.raised,
                        borderRadius: BorderRadius.circular(Corners.md),
                        border: Border.all(
                          color: borderColor,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
              child: Column(
                children: [
                  StyleGlyph(
                    axisId: o.axisId,
                    optionId: o.id,
                    label: o.label,
                    width: 78,
                    height: 52,
                    faded: soon,
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 32,
                    child: Center(
                      child: Text(
                        o.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          color: soon ? c.textSecondary : c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 14,
                    child: Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StudioText.num(
                        10.5,
                        weight: FontWeight.w400,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Positioned(
                left: 4,
                top: 4,
                child: Container(
                  key: ValueKey('check-${o.axisId}-${o.id}'),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 11,
                    color: Color(0xFF14181E),
                  ),
                ),
              ),
            if (o.availability != StyleAvailability.draftsToday)
              Positioned(
                right: 5,
                top: 5,
                child: AvailabilityMark(o.availability, size: 13),
              ),
          ],
        ),
      );
    }

    final ring = _focus
        ? Border.all(color: c.primaryInk, width: 2)
        : Border.all(color: Colors.transparent, width: 2);
    final tile = Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Corners.md + 2),
        border: ring,
      ),
      child: Opacity(opacity: widget.dimmed ? 0.35 : 1, child: core),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: !widget.readOnly,
      enabled: widget.readOnly || o.selectable,
      label: semantics,
      excludeSemantics: true,
      onTap: widget.onPick,
      child: MouseRegion(
        cursor: (soon && !widget.readOnly)
            ? SystemMouseCursors.forbidden
            : SystemMouseCursors.click,
        onEnter: (_) {
          _hover = true;
          _report();
          setState(() {});
        },
        onExit: (_) {
          _hover = false;
          _report();
          setState(() {});
        },
        child: Focus(
          focusNode: widget.focusNode,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            key: ValueKey('style-tile-${o.axisId}-${o.id}'),
            onTap: () {
              widget.focusNode.requestFocus();
              widget.onPick();
            },
            child: tile,
          ),
        ),
      ),
    );
  }
}

/// How the keys move around a grid of options.
KeyEventResult gridKey(
  KeyEvent event, {
  required int index,
  required int count,
  required int columns,
  required ValueChanged<int> move,
  required VoidCallback pick,
}) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return KeyEventResult.ignored;
  }
  final k = event.logicalKey;
  int? to;
  if (k == LogicalKeyboardKey.arrowRight) {
    to = index + 1;
  } else if (k == LogicalKeyboardKey.arrowLeft) {
    to = index - 1;
  } else if (k == LogicalKeyboardKey.arrowDown) {
    to = index + columns;
  } else if (k == LogicalKeyboardKey.arrowUp) {
    to = index - columns;
  } else if (k == LogicalKeyboardKey.home) {
    to = 0;
  } else if (k == LogicalKeyboardKey.end) {
    to = count - 1;
  } else if (k == LogicalKeyboardKey.enter ||
      k == LogicalKeyboardKey.numpadEnter ||
      k == LogicalKeyboardKey.space) {
    if (event is KeyDownEvent) pick();
    return KeyEventResult.handled;
  }
  if (to == null) return KeyEventResult.ignored;
  if (to >= 0 && to < count) move(to);
  return KeyEventResult.handled;
}

/// All the options of one axis: picture tiles or chips, in groups for long
/// lists (the first group open, the rest behind a "N more options" row).
/// Arrows move (and preview), Enter or Space picks, Tab leaves the grid.
class StyleAxisGrid extends StatefulWidget {
  const StyleAxisGrid({
    super.key,
    required this.axis,
    required this.selectedId,
    required this.onPick,
    required this.onActive,
    required this.expanded,
    required this.onToggleGroup,
    this.openAll = false,
    this.matchIds,
    this.readOnly = false,
    this.showAxisCaption = false,
  });

  final StyleAxis axis;
  final String? selectedId;
  final ValueChanged<StyleOption> onPick;

  /// Hover or focus on/off for one option (drives the plate preview).
  final void Function(StyleOption option, bool active) onActive;
  final Set<String> expanded;
  final ValueChanged<String> onToggleGroup;

  /// Search: every group open.
  final bool openAll;

  /// Browse filter: ids that match; the others dim. Null = all match.
  final Set<String>? matchIds;
  final bool readOnly;
  final bool showAxisCaption;

  @override
  State<StyleAxisGrid> createState() => _StyleAxisGridState();
}

class _StyleAxisGridState extends State<StyleAxisGrid> {
  final Map<String, FocusNode> _nodes = {};
  List<StyleOption> _flat = const [];
  int _columns = 1;
  String? _current;

  FocusNode _node(StyleOption o) => _nodes.putIfAbsent(o.id, () {
    final n = FocusNode(debugLabel: 'style-${widget.axis.id}-${o.id}');
    n.addListener(() {
      if (n.hasFocus) _current = o.id;
    });
    return n;
  });

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  String _key(String group) => '${widget.axis.id}|$group';

  bool _isOpen(String group, int index) {
    if (index == 0 || widget.openAll) return true;
    if (widget.expanded.contains(_key(group))) return true;
    final sel = widget.selectedId;
    return sel != null && widget.axis.option(sel)?.group == group;
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final axis = widget.axis;
    final chips = !isTileAxis(axis);
    final groups = axis.groups;
    final sections = <(String?, List<StyleOption>)>[
      if (groups.isEmpty)
        (null, axis.options)
      else
        for (final g in groups)
          (
            g,
            [
              for (final o in axis.options)
                if (o.group == g) o,
            ],
          ),
    ];
    final visible = <StyleOption>[];
    for (var i = 0; i < sections.length; i++) {
      final g = sections[i].$1;
      if (g == null || _isOpen(g, i)) visible.addAll(sections[i].$2);
    }
    _flat = visible;
    final rove = _current != null && visible.any((o) => o.id == _current)
        ? _current
        : (widget.selectedId != null &&
                  visible.any((o) => o.id == widget.selectedId)
              ? widget.selectedId
              : (visible.isEmpty ? null : visible.first.id));

    Widget tileFor(StyleOption o) {
      final node = _node(o);
      node.skipTraversal = o.id != rove;
      node.onKeyEvent = (n, e) {
        final i = _flat.indexWhere((x) => x.id == o.id);
        return gridKey(
          e,
          index: i,
          count: _flat.length,
          columns: chips ? 1 : _columns,
          move: (to) => _node(_flat[to]).requestFocus(),
          pick: () => widget.onPick(o),
        );
      };
      return StyleOptionTile(
        option: o,
        selected: widget.selectedId == o.id,
        focusNode: node,
        chip: chips,
        readOnly: widget.readOnly,
        dimmed: widget.matchIds != null && !widget.matchIds!.contains(o.id),
        onPick: () => widget.onPick(o),
        onActive: (on) => widget.onActive(o, on),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!chips) {
          _columns =
              ((constraints.maxWidth + 6) / (StyleOptionTile.tileWidth + 4 + 6))
                  .floor()
                  .clamp(1, 30);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < sections.length; i++) ...[
              if (sections[i].$1 != null) ...[
                _groupHeader(c, sections[i].$1!, sections[i].$2, i),
                const SizedBox(height: 6),
              ],
              if (sections[i].$1 == null || _isOpen(sections[i].$1!, i))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final o in sections[i].$2) tileFor(o)],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _groupHeader(
    StudioColors c,
    String group,
    List<StyleOption> options,
    int index,
  ) {
    final open = _isOpen(group, index);
    final shape = options
        .where((o) => o.availability == StyleAvailability.draftsToday)
        .length;
    final note = options
        .where((o) => o.availability == StyleAvailability.savesAsNote)
        .length;
    final soon = options
        .where((o) => o.availability == StyleAvailability.comingSoon)
        .length;
    final parts = [
      if (shape > 0) '$shape shape the pattern',
      if (note > 0) '$note saved as notes',
      if (soon > 0) '$soon coming soon',
    ].join(' · ');
    final first = index == 0;
    final head = Row(
      children: [
        if (!first)
          Icon(
            open ? Icons.expand_more : Icons.chevron_right,
            size: 16,
            color: c.textSecondary,
          ),
        if (!first) const SizedBox(width: 4),
        Flexible(
          child: Text(
            group,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          first ? '${options.length}' : '${options.length} more options',
          style: StudioText.num(
            11,
            weight: FontWeight.w400,
            color: c.textTertiary,
          ),
        ),
        const SizedBox(width: 10),
        if (!first || parts.isNotEmpty)
          Flexible(
            child: Text(
              parts,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.textTertiary),
            ),
          ),
      ],
    );
    if (first || widget.openAll) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: head,
      );
    }
    return InkWell(
      key: ValueKey('style-group-${_key(group)}'),
      onTap: () => widget.onToggleGroup(_key(group)),
      borderRadius: BorderRadius.circular(Corners.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: head,
      ),
    );
  }
}
