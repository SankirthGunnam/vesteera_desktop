import 'dart:async' show scheduleMicrotask;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/measure/measure_form.dart';
import 'package:vesteera_desktop/measure/measure_widgets.dart'
    show DashedBorderPainter;
import 'package:vesteera_desktop/measure/style_cards.dart';
import 'package:vesteera_desktop/measure/style_glyph.dart';
import 'package:vesteera_desktop/measure/style_tiles.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart' show GarmentKind;
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_extras.dart';
import 'package:vesteera_desktop/styles/style_search.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// What the plate should draw while the pointer or keyboard is on an option
/// (or a named style) that is not chosen yet.
class StylePreview {
  const StylePreview(this.ids, {this.axisId, this.option, this.title});

  /// axis id -> option id, laid over the chosen style.
  final Map<String, String> ids;
  final String? axisId;
  final StyleOption? option;

  /// "Katori blouse" for a named style, else the option's label.
  final String? title;
}

enum MeasureStep { measurements, style }

// ---------------------------------------------------------------------------
// Step switch
// ---------------------------------------------------------------------------

/// "Measurements | Style": two segments, 36 px, with the count of fields the
/// style added and the current style as a mono chip.
class StepSwitch extends StatelessWidget {
  const StepSwitch({
    super.key,
    required this.form,
    required this.step,
    required this.onChanged,
  });

  final MeasureFormState form;
  final MeasureStep step;
  final ValueChanged<MeasureStep> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final added = form.addedByStyle.length;
    Widget segment(MeasureStep s, Widget child) {
      final on = step == s;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            key: ValueKey('step-${s.name}'),
            onTap: () => onChanged(s),
            borderRadius: BorderRadius.circular(Corners.sm),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: on ? c.raised : Colors.transparent,
                borderRadius: BorderRadius.circular(Corners.sm),
                border: on ? Border.all(color: c.controlBorder) : null,
              ),
              alignment: Alignment.center,
              child: child,
            ),
          ),
        ),
      );
    }

    TextStyle label(bool on) => TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: on ? c.textPrimary : c.textSecondary,
    );

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          segment(
            MeasureStep.measurements,
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Measurements',
                    style: label(step == MeasureStep.measurements),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${form.progress}/${form.totalCount}',
                    key: const ValueKey('step-measure-count'),
                    style: StudioText.num(
                      11.5,
                      weight: FontWeight.w400,
                      color: c.textTertiary,
                    ),
                  ),
                  if (added > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      key: const ValueKey('step-added-badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: VesteeraPalette.primary,
                        borderRadius: BorderRadius.circular(Corners.pill),
                      ),
                      child: Text(
                        '+$added',
                        style: StudioText.num(11, color: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 2),
          segment(
            MeasureStep.style,
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Style', style: label(step == MeasureStep.style)),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      form.styleSummary,
                      key: const ValueKey('step-style-chip'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StudioText.num(
                        11.5,
                        weight: FontWeight.w400,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Named style card
// ---------------------------------------------------------------------------

/// A named style: pattern-sheet thumbnail, name, one line, how much of it
/// shapes the pattern. Yellow outline = it is the current style.
class StylePresetCard extends StatefulWidget {
  const StylePresetCard({
    super.key,
    required this.preset,
    required this.current,
    required this.onTap,
    required this.onActive,
    this.dimmed = false,
  });

  final StylePreset preset;
  final bool current;
  final VoidCallback onTap;
  final ValueChanged<bool> onActive;
  final bool dimmed;

  @override
  State<StylePresetCard> createState() => _StylePresetCardState();
}

class _StylePresetCardState extends State<StylePresetCard> {
  final FocusNode _node = FocusNode(debugLabel: 'preset');
  bool _hover = false;
  bool _focus = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(() {
      if (_node.hasFocus != _focus) {
        setState(() => _focus = _node.hasFocus);
        widget.onActive(_hover || _focus);
      }
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final p = widget.preset;
    final state = presetState(p);
    final tag = state.soon > 0
        ? (
            Icons.schedule,
            '${state.soon} ${state.soon == 1 ? 'part' : 'parts'} soon',
          )
        : (state.notes > 0
              ? (Icons.description_outlined, '${state.notes} note only')
              : null);
    final dashed = state.soon > 0;
    final border = widget.current
        ? c.accent
        : (_hover ? c.controlBorder : c.border);
    Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(Corners.md - 1),
          ),
          child: StyleThumb(garment: p.garment, choices: p.choices),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                p.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: c.textSecondary,
                ),
              ),
              if (tag != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(tag.$1, size: 12, color: c.textTertiary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        tag.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.textTertiary),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
    body = DecoratedBox(
      decoration: BoxDecoration(
        color: dashed && !widget.current ? Colors.transparent : c.raised,
        borderRadius: BorderRadius.circular(Corners.md),
        border: dashed && !widget.current
            ? null
            : Border.all(color: border, width: widget.current ? 1.5 : 1),
      ),
      child: body,
    );
    if (dashed && !widget.current) {
      body = CustomPaint(
        foregroundPainter: DashedBorderPainter(
          color: _hover ? c.textTertiary : c.controlBorder,
          radius: Corners.md,
        ),
        child: body,
      );
    }
    return Semantics(
      container: true,
      button: true,
      selected: widget.current,
      label:
          '${p.label}. ${p.description}'
          '${tag == null ? '' : ' ${tag.$2}.'}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          setState(() => _hover = true);
          widget.onActive(true);
        },
        onExit: (_) {
          setState(() => _hover = false);
          widget.onActive(_focus);
        },
        child: Focus(
          focusNode: _node,
          onKeyEvent: (n, e) {
            if (e is KeyDownEvent &&
                (e.logicalKey == LogicalKeyboardKey.enter ||
                    e.logicalKey == LogicalKeyboardKey.space)) {
              widget.onTap();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: GestureDetector(
            key: ValueKey('preset-${p.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _node.requestFocus();
              widget.onTap();
            },
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Corners.md + 2),
                border: Border.all(
                  color: _focus ? c.primaryInk : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Opacity(opacity: widget.dimmed ? 0.35 : 1, child: body),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The step
// ---------------------------------------------------------------------------

/// The Style step of the guided screen: search, named styles, then one tile
/// grid per choice. Everything is shown; only what the drafter can do today
/// is selectable as a shape, notes are saved on the file, the rest is
/// "Coming soon".
class StyleStep extends StatefulWidget {
  const StyleStep({
    super.key,
    required this.form,
    required this.preview,
    required this.onGoMeasurements,
    this.enabled = true,
  });

  final MeasureFormState form;
  final ValueNotifier<StylePreview?> preview;
  final VoidCallback onGoMeasurements;
  final bool enabled;

  @override
  State<StyleStep> createState() => _StyleStepState();
}

class _StyleStepState extends State<StyleStep> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _searchFocus = FocusNode(debugLabel: 'style-search');
  final FocusNode _root = FocusNode(debugLabel: 'style-step');
  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _sections = {};
  final Set<String> _expanded = {};
  bool _allPresets = false;
  String _tab = 'named';

  MeasureFormState get form => widget.form;

  GarmentStyles get _styles =>
      StyleCatalogue.instance.forGarment(form.selection.garment);

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    _scroll.addListener(_spy);
  }

  /// Underlines the tab of the section at the top of the pane.
  void _spy() {
    if (_query.text.trim().isNotEmpty || !_scroll.hasClients) return;
    final box = _scroll.position.context.storageContext.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    var current = 'named';
    for (final e in _sections.entries) {
      final ctx = e.value.currentContext;
      final r = ctx?.findRenderObject();
      if (r is! RenderBox || !r.attached) continue;
      if (r.localToGlobal(Offset.zero).dy <= top + 24) current = e.key;
    }
    if (current != _tab) setState(() => _tab = current);
  }

  @override
  void dispose() {
    // Clear the plate preview once the tree is no longer locked.
    final preview = widget.preview;
    scheduleMicrotask(() {
      try {
        preview.value = null;
      } catch (_) {}
    });
    _query.dispose();
    _searchFocus.dispose();
    _root.dispose();
    _scroll.removeListener(_spy);
    _scroll.dispose();
    super.dispose();
  }

  GlobalKey _sectionKey(String id) => _sections.putIfAbsent(id, GlobalKey.new);

  void _scrollTo(String id) {
    setState(() => _tab = id);
    final ctx = _sectionKey(id).currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 160),
        alignment: 0,
      );
    }
  }

  void _setPreview(StylePreview? p) {
    if (widget.preview.value != p) widget.preview.value = p;
  }

  void _optionActive(StyleOption o, bool on) {
    if (on) {
      _setPreview(
        StylePreview(
          {o.axisId: o.id},
          axisId: o.axisId,
          option: o,
          title: o.label,
        ),
      );
    } else {
      final cur = widget.preview.value;
      if (cur?.axisId == o.axisId && cur?.option?.id == o.id) _setPreview(null);
    }
  }

  void _pick(StyleOption o) {
    if (!widget.enabled || !o.selectable) return;
    form.setStyle(o.axisId, o.id);
  }

  void _applyPreset(StylePreset p) {
    if (!widget.enabled) return;
    form.applyPreset(p);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final mod =
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed;
    if (mod && k == LogicalKeyboardKey.keyZ && !_searchFocus.hasFocus) {
      if (form.canUndoStyle) {
        form.undoStyleChange();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (k == LogicalKeyboardKey.slash && !_searchFocus.hasFocus) {
      _searchFocus.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Focus(
      focusNode: _root,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: form,
        builder: (context, _) {
          final searching = _query.text.trim().isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(c, searching),
              Divider(height: 1, color: c.border),
              Expanded(
                child: SingleChildScrollView(
                  key: const ValueKey('style-scroll'),
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: searching ? _results(c) : _browse(c),
                ),
              ),
              Divider(height: 1, color: c.border),
              _footer(c),
            ],
          );
        },
      ),
    );
  }

  Widget _header(StudioColors c, bool searching) {
    final axes = _styles.axes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Focus(
            onKeyEvent: (n, e) {
              if (e is KeyDownEvent &&
                  e.logicalKey == LogicalKeyboardKey.escape &&
                  _query.text.isNotEmpty) {
                _query.clear();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: TextField(
              key: const ValueKey('style-search'),
              controller: _query,
              focusNode: _searchFocus,
              enabled: widget.enabled,
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search styles (katori, boat neck, anarkali...)',
                hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
                prefixIcon: Icon(Icons.search, size: 18, color: c.textTertiary),
                prefixIconConstraints: const BoxConstraints(minWidth: 36),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        key: const ValueKey('style-search-clear'),
                        iconSize: 16,
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: _query.clear,
                      ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                filled: true,
                fillColor: c.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Corners.md),
                  borderSide: BorderSide(color: c.controlBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(Corners.md),
                  borderSide: BorderSide(color: c.controlBorder),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: searching
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Searching names and also-called words',
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _TabButton(
                          id: 'named',
                          label: 'Named styles',
                          on: _tab == 'named',
                          dot: false,
                          onTap: _scrollTo,
                        ),
                        for (final a in axes)
                          _TabButton(
                            id: a.id,
                            label: a.label,
                            on: _tab == a.id,
                            dot: form.selection.optionIdFor(a.id) != null,
                            onTap: _scrollTo,
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _footer(StudioColors c) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 20, 6),
    child: Row(
      children: [
        TextButton.icon(
          key: const ValueKey('style-back'),
          onPressed: widget.onGoMeasurements,
          icon: Icon(Icons.chevron_left, size: 18, color: c.primaryInk),
          label: Text(
            'Measurements',
            style: TextStyle(color: c.primaryInk, fontSize: 12.5),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            kStyleFooterLine,
            key: const ValueKey('style-footer'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: c.textTertiary,
            ),
          ),
        ),
      ],
    ),
  );

  // ---- browse mode ----

  Widget _browse(StudioColors c) {
    final styles = _styles;
    final label = form.spec.label;
    final presets = styles.presets;
    final shown = _allPresets || presets.length <= 8
        ? presets
        : presets.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$label: ${styles.axisCount} style choices, '
          '${styles.optionCount} options, ${styles.presetCount} named styles',
          key: const ValueKey('style-facts'),
          style: TextStyle(fontSize: 12, color: c.textTertiary),
        ),
        const SizedBox(height: 8),
        _KeyCounts(styles: styles),
        const SizedBox(height: 18),
        Column(
          key: _sectionKey('named'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Start from a named style',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Sets several choices at once. Everything stays editable.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (presets.isEmpty)
              Text(
                'No named styles for ${label.toLowerCase()} yet.',
                style: TextStyle(fontSize: 12.5, color: c.textSecondary),
              )
            else ...[
              _banner(c),
              _presetGrid(shown),
              if (presets.length > shown.length ||
                  _allPresets && presets.length > 8)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                    key: const ValueKey('show-all-presets'),
                    onPressed: () => setState(() => _allPresets = !_allPresets),
                    child: Text(
                      _allPresets
                          ? 'Show fewer named styles'
                          : 'Show all ${presets.length} named styles',
                      style: TextStyle(color: c.primaryInk, fontSize: 12.5),
                    ),
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        for (final axis in styles.axes) ...[
          _axisSection(c, axis),
          const SizedBox(height: 22),
        ],
      ],
    );
  }

  Widget _presetGrid(List<StylePreset> presets) {
    final current = form.styleSummary;
    final active = _activeId();
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = ((w + 10) / (136 + 10)).floor().clamp(2, 8);
        final cell = (w - 10 * (cols - 1)) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final p in presets)
              SizedBox(
                width: cell.floorToDouble(),
                child: StylePresetCard(
                  preset: p,
                  current: active == p.id && current != 'default',
                  onTap: () => _applyPreset(p),
                  onActive: (on) => _presetActive(p, on),
                ),
              ),
          ],
        );
      },
    );
  }

  String? _activeId() {
    final name = form.styleSummary;
    for (final p in _styles.presets) {
      if (p.label == name) return p.id;
    }
    return null;
  }

  void _presetActive(StylePreset p, bool on) {
    if (on) {
      _setPreview(
        StylePreview({
          for (final e in p.choices.entries)
            if (StyleCatalogue.instance
                    .option(p.garment, e.key, e.value)
                    ?.selectable ??
                false)
              e.key: e.value,
        }, title: p.label),
      );
    } else if (widget.preview.value?.title == p.label &&
        widget.preview.value?.axisId == null) {
      _setPreview(null);
    }
  }

  Widget _banner(StudioColors c) {
    final change = form.lastStyleChange;
    if (change == null) return const SizedBox.shrink();
    final styles = _styles;
    final n = change.set.length;
    return Container(
      key: const ValueKey('style-banner'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check, size: 16, color: c.textPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${change.title} set $n ${n == 1 ? 'choice' : 'choices'}',
                  key: const ValueKey('style-banner-title'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in change.set.entries)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Corners.sm),
                          border: Border.all(color: c.controlBorder),
                        ),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${styles.axis(e.key)?.label ?? e.key}: ',
                                style: TextStyle(color: c.textSecondary),
                              ),
                              TextSpan(
                                text:
                                    styles
                                        .axis(e.key)
                                        ?.option(e.value)
                                        ?.label ??
                                    e.value,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                  ],
                ),
                if (change.notSet.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    key: const ValueKey('style-banner-notset'),
                    'Not set, coming soon: '
                    '${[for (final o in change.notSet) '${styles.axis(o.axisId)?.label ?? o.axisId}: ${o.label}'].join('; ')}. '
                    'Your current choice for ${change.notSet.length == 1 ? 'that part was' : 'those parts was'} kept.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            key: const ValueKey('style-undo'),
            onPressed: form.undoStyleChange,
            icon: const Icon(Icons.undo, size: 16),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Undo'),
                const SizedBox(width: 8),
                Text(
                  '⌘Z',
                  style: StudioText.num(
                    11,
                    weight: FontWeight.w400,
                    color: c.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _axisSection(StudioColors c, StyleAxis axis) {
    final selected = form.selection.optionIdFor(axis.id);
    final shape = axis.options
        .where((o) => o.availability == StyleAvailability.draftsToday)
        .length;
    final chosen = selected == null ? null : axis.option(selected);
    final needs = chosen == null
        ? const <String>[]
        : [
            for (final k in chosen.addsMeasurements)
              if (!kStyleParameterKeys.contains(k)) styleMeasureLabel(k),
          ];
    return Column(
      key: _sectionKey(axis.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              axis.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${axis.options.length} options · $shape shape the pattern',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StudioText.num(
                  11,
                  weight: FontWeight.w400,
                  color: c.textTertiary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        StyleAxisGrid(
          key: ValueKey('grid-${axis.id}'),
          axis: axis,
          selectedId: selected,
          onPick: _pick,
          onActive: _optionActive,
          expanded: _expanded,
          onToggleGroup: (k) => setState(
            () =>
                _expanded.contains(k) ? _expanded.remove(k) : _expanded.add(k),
          ),
        ),
        _Readout(axis: axis, preview: widget.preview, chosen: chosen),
        if (needs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Added to Measurements: ${needs.join(', ')}. ',
                  key: ValueKey('handoff-${axis.id}'),
                  style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                ),
                InkWell(
                  onTap: widget.onGoMeasurements,
                  child: Text(
                    'Go to Measurements',
                    style: TextStyle(fontSize: 11.5, color: c.primaryInk),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ---- search results ----

  Widget _results(StudioColors c) {
    final q = _query.text.trim();
    final garment = form.selection.garment;
    final r = searchStyles(garment, q);
    final styles = _styles;
    final byAxis = <StyleAxis, List<StyleOption>>{};
    for (final h in r.here.options) {
      byAxis.putIfAbsent(h.axis, () => []).add(h.option);
    }
    final total = r.here.presets.length + r.here.options.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          total == 0
              ? 'Nothing in ${form.spec.label.toLowerCase()} matches '
                    '"$q".'
              : '$total ${total == 1 ? 'match' : 'matches'} for "$q" in '
                    '${form.spec.label.toLowerCase()}',
          key: const ValueKey('style-result-head'),
          style: TextStyle(fontSize: 12, color: c.textTertiary),
        ),
        const SizedBox(height: 12),
        if (r.here.presets.isNotEmpty) ...[
          Text(
            'Named styles',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          _banner(c),
          _presetGrid(r.here.presets),
          const SizedBox(height: 18),
        ],
        for (final e in byAxis.entries) ...[
          Text(
            e.key.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          StyleAxisGrid(
            key: ValueKey('result-${e.key.id}'),
            axis: StyleAxis(
              id: e.key.id,
              label: e.key.label,
              garment: garment,
              options: e.value,
            ),
            selectedId: form.selection.optionIdFor(e.key.id),
            onPick: _pick,
            onActive: _optionActive,
            expanded: _expanded,
            onToggleGroup: (_) {},
            openAll: true,
          ),
          _Readout(
            axis: styles.axis(e.key.id)!,
            preview: widget.preview,
            chosen: form.selection.optionIdFor(e.key.id) == null
                ? null
                : e.key.option(form.selection.optionIdFor(e.key.id)!),
          ),
          const SizedBox(height: 14),
        ],
        for (final other in r.elsewhere) _elsewhere(c, other),
      ],
    );
  }

  Widget _elsewhere(StudioColors c, StyleElsewhere other) {
    final kind = kindOfStyleGarment(other.garment);
    final names = [
      for (final p in other.presets) p.label,
      for (final h in other.options) h.option.label,
    ];
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' and ${names.length - 3} more' : '';
    return Container(
      key: ValueKey('elsewhere-${other.garment.key}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$shown$more ${names.length == 1 ? 'is a' : 'are'} '
            '${other.garment.label} '
            '${names.length == 1 ? 'style' : 'styles'}.'
            '${kind == null ? ' Those are listed but not drafted yet.' : ''}',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: c.textPrimary,
            ),
          ),
          if (kind != null)
            TextButton(
              key: ValueKey('open-${other.garment.key}'),
              onPressed: () {
                form.setGarment(kind);
                _query.clear();
              },
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                'Open ${other.garment.label} styles',
                style: TextStyle(color: c.primaryInk, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}

/// The drafter kind that has a measurement form for a style garment.
GarmentKind? kindOfStyleGarment(StyleGarment g) => switch (g) {
  StyleGarment.sareeBlouse => GarmentKind.sareeBlouse,
  StyleGarment.lehenga => GarmentKind.lehenga,
  StyleGarment.petticoat => GarmentKind.petticoat,
  StyleGarment.kameez => GarmentKind.kameez,
  StyleGarment.salwarBottoms => null,
};

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.id,
    required this.label,
    required this.on,
    required this.dot,
    required this.onTap,
  });

  final String id;
  final String label;
  final bool on;
  final bool dot;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return InkWell(
      key: ValueKey('style-tab-$id'),
      onTap: () => onTap(id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: on ? c.accent : Colors.transparent,
              width: 1.5,
            ),
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                color: on ? c.textPrimary : c.textSecondary,
              ),
            ),
            if (dot) ...[
              const SizedBox(width: 5),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: c.primaryInk,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KeyCounts extends StatelessWidget {
  const _KeyCounts({required this.styles});
  final GarmentStyles styles;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget item(StyleAvailability a) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${styles.countWhere(a)}',
          style: StudioText.num(12, color: c.textPrimary),
        ),
        const SizedBox(width: 5),
        AvailabilityTag(a),
      ],
    );
    return Wrap(
      key: const ValueKey('style-key-counts'),
      spacing: 16,
      runSpacing: 4,
      children: [
        item(StyleAvailability.draftsToday),
        item(StyleAvailability.savesAsNote),
        item(StyleAvailability.comingSoon),
      ],
    );
  }
}

/// The 46 px line under an axis: what the option under the pointer (or the
/// chosen one) is, what it changes and what it needs.
class _Readout extends StatelessWidget {
  const _Readout({required this.axis, required this.preview, this.chosen});

  final StyleAxis axis;
  final ValueNotifier<StylePreview?> preview;
  final StyleOption? chosen;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return ValueListenableBuilder<StylePreview?>(
      valueListenable: preview,
      builder: (context, p, _) {
        final o = p?.axisId == axis.id ? p!.option : chosen;
        return Container(
          key: ValueKey('readout-${axis.id}'),
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.only(top: 6),
          alignment: Alignment.topLeft,
          child: o == null
              ? Text(
                  'Default: the standard ${axis.label.toLowerCase()} for this '
                  'garment. Hover or arrow over a tile to read it.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: c.textTertiary,
                  ),
                )
              : Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${o.label}. ',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      if (o.aliases.isNotEmpty)
                        TextSpan(text: 'Also called ${o.aliases.join(', ')}. '),
                      TextSpan(text: '${availabilityExplain(o)} '),
                      if (o.addsMeasurements
                          .where((k) => !kStyleParameterKeys.contains(k))
                          .isNotEmpty)
                        TextSpan(
                          text:
                              'Needs ${[for (final k in o.addsMeasurements)
                                if (!kStyleParameterKeys.contains(k)) styleMeasureLabel(k).toLowerCase()].join(', ')}.',
                        ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: c.textSecondary,
                  ),
                ),
        );
      },
    );
  }
}
