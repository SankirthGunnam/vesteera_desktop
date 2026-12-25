import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/measure/style_glyph.dart';
import 'package:vesteera_desktop/measure/style_step.dart';
import 'package:vesteera_desktop/measure/style_tiles.dart';
import 'package:vesteera_desktop/measure/style_cards.dart'
    show kStyleFooterLine;
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_extras.dart';
import 'package:vesteera_desktop/styles/style_search.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_icon.dart';

enum _Filter { all, shape, note, soon }

/// "Styles": every style the studio knows, by garment. Read only: looking
/// here never touches a customer. "Start with this style" opens a new
/// measurement for the garment with the style already chosen.
class StylesScreen extends StatefulWidget {
  const StylesScreen({
    super.key,
    required this.onStart,
    this.initialGarment = StyleGarment.sareeBlouse,
  });

  /// A new measurement for [GarmentKind] with the style applied.
  final void Function(GarmentKind garment, StyleSelection style) onStart;
  final StyleGarment initialGarment;

  @override
  State<StylesScreen> createState() => _StylesScreenState();
}

class _StylesScreenState extends State<StylesScreen> {
  late StyleGarment _garment = widget.initialGarment;
  final TextEditingController _query = TextEditingController();
  final Set<String> _expanded = {};
  _Filter _filter = _Filter.all;
  StyleOption? _option;
  StylePreset? _preset;
  bool _allPresets = false;
  // Browse tiles have no keyboard-pick meaning beyond opening details.

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  GarmentStyles get _styles => StyleCatalogue.instance.forGarment(_garment);

  void _setGarment(StyleGarment g) => setState(() {
    _garment = g;
    _option = null;
    _preset = null;
    _allPresets = false;
    _expanded.clear();
  });

  bool _matchesFilter(StyleAvailability a) => switch (_filter) {
    _Filter.all => true,
    _Filter.shape => a == StyleAvailability.draftsToday,
    _Filter.note => a == StyleAvailability.savesAsNote,
    _Filter.soon => a == StyleAvailability.comingSoon,
  };

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final cat = StyleCatalogue.instance;
    final inspector = _option != null || _preset != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('styles-scroll'),
            padding: const EdgeInsets.only(right: Space.md, bottom: Space.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Styles',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Every style we know, by garment. Looking here does not '
                  'touch any customer.',
                  style: TextStyle(fontSize: 13.5, color: c.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  '${cat.totalAxes} style choices, '
                  '${cat.totalOptionsUnique} options, '
                  '${cat.totalPresets} named styles',
                  key: const ValueKey('styles-totals'),
                  style: TextStyle(fontSize: 12, color: c.textTertiary),
                ),
                const SizedBox(height: Space.md),
                _garmentChips(c),
                const SizedBox(height: Space.sm),
                Text(
                  '${_garment.label}: ${_styles.axisCount} style choices, '
                  '${_styles.optionCount} options, '
                  '${_styles.presetCount} named styles',
                  key: const ValueKey('styles-facts'),
                  style: TextStyle(fontSize: 12, color: c.textTertiary),
                ),
                const SizedBox(height: Space.md),
                _searchRow(c),
                const SizedBox(height: Space.md),
                ..._body(c),
              ],
            ),
          ),
        ),
        if (inspector) _inspector(c),
      ],
    );
  }

  Widget _garmentChips(StudioColors c) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final g in StyleGarment.values)
          _GarmentChip(
            key: ValueKey('styles-garment-${g.key}'),
            garment: g,
            on: g == _garment,
            onTap: () => _setGarment(g),
          ),
      ],
    );
  }

  Widget _searchRow(StudioColors c) {
    Widget chip(_Filter f, String label, int n) {
      final on = _filter == f;
      return InkWell(
        key: ValueKey('styles-filter-${f.name}'),
        onTap: () => setState(() => _filter = f),
        borderRadius: BorderRadius.circular(Corners.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: c.raised,
            borderRadius: BorderRadius.circular(Corners.md),
            border: Border.all(
              color: on ? c.accent : c.controlBorder,
              width: on ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$n',
                style: StudioText.num(
                  11.5,
                  weight: FontWeight.w400,
                  color: c.textTertiary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final s = _styles;
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 320,
          child: TextField(
            key: const ValueKey('styles-search'),
            controller: _query,
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search styles (katori, boat neck, anarkali...)',
              hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
              prefixIcon: Icon(Icons.search, size: 18, color: c.textTertiary),
              prefixIconConstraints: const BoxConstraints(minWidth: 36),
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
        chip(_Filter.all, 'All', s.optionCount),
        chip(
          _Filter.shape,
          availabilityLabel(StyleAvailability.draftsToday),
          s.countWhere(StyleAvailability.draftsToday),
        ),
        chip(
          _Filter.note,
          availabilityLabel(StyleAvailability.savesAsNote),
          s.countWhere(StyleAvailability.savesAsNote),
        ),
        chip(
          _Filter.soon,
          availabilityLabel(StyleAvailability.comingSoon),
          s.countWhere(StyleAvailability.comingSoon),
        ),
      ],
    );
  }

  List<Widget> _body(StudioColors c) {
    final styles = _styles;
    final q = _query.text.trim();
    final r = q.isEmpty ? null : searchStyles(_garment, q);
    final hitIds = <String, Set<String>>{
      if (r != null)
        for (final h in r.here.options) h.axis.id: {...?hitIdsOf(r, h.axis.id)},
    };
    final presetHit = r == null ? null : {for (final p in r.here.presets) p.id};
    final presets = styles.presets;
    final shown = _allPresets || presets.length <= 10
        ? presets
        : presets.take(10).toList();

    Set<String>? matchFor(StyleAxis axis) {
      final byFilter = _filter == _Filter.all
          ? null
          : {
              for (final o in axis.options)
                if (_matchesFilter(o.availability)) o.id,
            };
      final bySearch = r == null ? null : (hitIds[axis.id] ?? <String>{});
      if (byFilter == null) return bySearch;
      if (bySearch == null) return byFilter;
      return byFilter.intersection(bySearch);
    }

    return [
      if (r != null && r.elsewhere.isNotEmpty)
        for (final other in r.elsewhere) ...[
          _Elsewhere(other: other, onOpen: () => _setGarment(other.garment)),
          const SizedBox(height: 8),
        ],
      if (r != null && r.here.isEmpty && r.elsewhere.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.md),
          child: Text(
            'Nothing matches "$q".',
            key: const ValueKey('styles-none'),
            style: TextStyle(fontSize: 12.5, color: c.textSecondary),
          ),
        ),
      Row(
        children: [
          Text(
            'Named styles',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              '${presets.length} in ${_garment.label}. Choose one to see what '
              'it sets.',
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
          'No named styles for ${_garment.label.toLowerCase()} yet.',
          style: TextStyle(fontSize: 12.5, color: c.textSecondary),
        )
      else
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final cols = ((w + 12) / (150 + 12)).floor().clamp(2, 8);
            final cell = ((w - 12 * (cols - 1)) / cols).floorToDouble();
            bool dim(StylePreset p) {
              if (presetHit != null && !presetHit.contains(p.id)) return true;
              final st = presetState(p);
              return switch (_filter) {
                _Filter.all => false,
                _Filter.shape => !st.allShape,
                _Filter.note => st.notes == 0,
                _Filter.soon => st.soon == 0,
              };
            }

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in shown)
                  SizedBox(
                    width: cell,
                    child: StylePresetCard(
                      preset: p,
                      current: _preset?.id == p.id,
                      dimmed: dim(p),
                      onActive: (_) {},
                      onTap: () => setState(() {
                        _preset = p;
                        _option = null;
                      }),
                    ),
                  ),
              ],
            );
          },
        ),
      if (presets.length > 10)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextButton(
            key: const ValueKey('styles-show-all'),
            onPressed: () => setState(() => _allPresets = !_allPresets),
            child: Text(
              _allPresets
                  ? 'Show fewer named styles'
                  : 'Show all ${presets.length} named styles',
              style: TextStyle(color: c.primaryInk, fontSize: 12.5),
            ),
          ),
        ),
      const SizedBox(height: Space.lg),
      for (final axis in styles.axes) ...[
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
                '${axis.options.length} options · '
                '${axis.options.where((o) => o.availability == StyleAvailability.draftsToday).length} '
                'shape the pattern',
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
          key: ValueKey('styles-grid-${_garment.key}-${axis.id}'),
          axis: axis,
          selectedId: _option?.axisId == axis.id ? _option!.id : null,
          readOnly: true,
          matchIds: matchFor(axis),
          openAll: r != null || _filter != _Filter.all,
          expanded: _expanded,
          onToggleGroup: (k) => setState(
            () =>
                _expanded.contains(k) ? _expanded.remove(k) : _expanded.add(k),
          ),
          onActive: (_, _) {},
          onPick: (o) => setState(() {
            _option = o;
            _preset = null;
          }),
        ),
        const SizedBox(height: Space.lg),
      ],
      Text(
        kStyleFooterLine,
        style: TextStyle(fontSize: 11.5, color: c.textTertiary),
      ),
    ];
  }

  /// Ids of the search hits in [axisId].
  static Set<String>? hitIdsOf(StyleSearchAll r, String axisId) => {
    for (final h in r.here.options)
      if (h.axis.id == axisId) h.option.id,
  };

  // ---- inspector ----

  Widget _inspector(StudioColors c) {
    final o = _option;
    final p = _preset;
    final kind = kindOfStyleGarment(_garment);
    final StyleAvailability? availability;
    final String name;
    final String lead;
    final List<Widget> sections;
    StyleSelection? start;
    if (o != null) {
      availability = o.availability;
      name = o.label;
      final axisLabel = _styles.axis(o.axisId)?.label ?? o.axisId;
      lead =
          '$axisLabel'
          '${o.aliases.isEmpty ? '' : '. Also called ${o.aliases.join(', ')}'}.';
      final needs = [
        for (final k in o.addsMeasurements)
          if (!kStyleParameterKeys.contains(k)) styleMeasureLabel(k),
      ];
      final inPresets = [
        for (final x in _styles.presets)
          if (x.choices[o.axisId] == o.id) x.label,
      ];
      sections = [
        _kv(c, 'Changes', switch (o.impact) {
          StyleImpact.geometry => 'The cut lines',
          StyleImpact.parameter => 'A small setting',
          StyleImpact.finish => 'The finish',
        }),
        _kv(
          c,
          'Needs',
          needs.isEmpty ? 'No extra measurements' : needs.join(', '),
        ),
        _kv(
          c,
          'In named styles',
          inPresets.isEmpty ? 'None' : inPresets.join(', '),
        ),
      ];
      if (o.selectable) {
        start = StyleSelection(_garment)..set(o.axisId, o.id);
      }
    } else {
      availability = null;
      name = p!.label;
      lead = p.description;
      final st = presetState(p);
      sections = [
        _kv(
          c,
          'Parts',
          st.allShape
              ? 'Every part shapes the pattern'
              : [
                  if (st.notes > 0) '${st.notes} saved as notes',
                  if (st.soon > 0) '${st.soon} coming soon',
                ].join(', '),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            'What it sets',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
        ),
        for (final e in p.choices.entries)
          _kv(
            c,
            _styles.axis(e.key)?.label ?? e.key,
            _styles.axis(e.key)?.option(e.value)?.label ?? e.value,
            tag: _styles.axis(e.key)?.option(e.value)?.availability,
          ),
      ];
      start = StyleSelection(_garment)..apply(p);
    }
    final canStart = kind != null && start != null && !start.isEmpty;
    return Container(
      key: const ValueKey('styles-inspector'),
      width: 344,
      margin: const EdgeInsets.only(left: Space.sm),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Corners.lg),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      key: const ValueKey('styles-close'),
                      iconSize: 18,
                      tooltip: 'Close',
                      onPressed: () => setState(() {
                        _option = null;
                        _preset = null;
                      }),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  if (o != null)
                    Container(
                      height: 150,
                      decoration: BoxDecoration(
                        color: c.raised,
                        borderRadius: BorderRadius.circular(Corners.md),
                      ),
                      alignment: Alignment.center,
                      child: StyleGlyph(
                        axisId: o.axisId,
                        optionId: o.id,
                        label: o.label,
                        width: 220,
                        height: 130,
                        faded: !o.selectable,
                      ),
                    )
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(Corners.md),
                      child: StyleThumb(
                        garment: _garment,
                        choices: p!.choices,
                        height: 150,
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    name,
                    key: const ValueKey('inspector-name'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lead,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: c.textSecondary,
                    ),
                  ),
                  if (availability != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const ValueKey('inspector-state'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Corners.md),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AvailabilityTag(availability, fontSize: 12.5),
                          const SizedBox(height: 4),
                          Text(
                            availabilityExplain(o!),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ...sections,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                  key: const ValueKey('start-with-style'),
                  onPressed: canStart
                      ? () => widget.onStart(kind, start!)
                      : null,
                  child: const Text('Start with this style'),
                ),
                if (canStart && p != null && presetState(p).soon > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      key: const ValueKey('start-notset-note'),
                      'Not set, coming soon: '
                      '${[for (final e in p.choices.entries)
                        if (!(_styles.axis(e.key)?.option(e.value)?.selectable ?? true)) '${_styles.axis(e.key)?.label}: ${_styles.axis(e.key)?.option(e.value)?.label}'].join('; ')}.',
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                  ),
                if (!canStart)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      kind == null
                          ? 'Salwar-family bottoms are listed but not drafted '
                                'yet.'
                          : 'Coming soon: it cannot be chosen yet.',
                      key: const ValueKey('start-disabled-note'),
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(StudioColors c, String k, String v, {StyleAvailability? tag}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 104,
              child: Text(
                k,
                style: TextStyle(fontSize: 12.5, color: c.textTertiary),
              ),
            ),
            Expanded(
              child: Text(
                v,
                style: TextStyle(fontSize: 12.5, color: c.textPrimary),
              ),
            ),
            if (tag != null && tag != StyleAvailability.draftsToday)
              AvailabilityMark(tag, size: 13),
          ],
        ),
      );
}

class _GarmentChip extends StatelessWidget {
  const _GarmentChip({
    super.key,
    required this.garment,
    required this.on,
    required this.onTap,
  });

  final StyleGarment garment;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final kind = kindOfStyleGarment(garment);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Corners.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(Corners.md),
          border: Border.all(
            color: on ? c.accent : c.controlBorder,
            width: on ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (kind != null) ...[
              GarmentGlyph(garment: kind, color: c.textPrimary, size: 18),
              const SizedBox(width: 8),
            ],
            Text(
              garment.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Elsewhere extends StatelessWidget {
  const _Elsewhere({required this.other, required this.onOpen});
  final StyleElsewhere other;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final names = [
      for (final p in other.presets) p.label,
      for (final h in other.options) h.option.label,
    ];
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' and ${names.length - 3} more' : '';
    return Container(
      key: ValueKey('styles-elsewhere-${other.garment.key}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$shown$more ${names.length == 1 ? 'is a' : 'are'} '
              '${other.garment.label} '
              '${names.length == 1 ? 'style' : 'styles'}.',
              style: TextStyle(fontSize: 12.5, color: c.textPrimary),
            ),
          ),
          TextButton(
            onPressed: onOpen,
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
