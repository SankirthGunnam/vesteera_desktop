import '../src/rust/drafting.dart' show GarmentKind;
import 'style_availability.dart';
import 'style_data.dart';
import 'style_presets.dart';

/// Garments that have a style catalogue. The first four map to the Rust
/// [GarmentKind]; salwar-family bottoms are catalogued but not drafted yet.
enum StyleGarment {
  sareeBlouse('saree_blouse', 'Saree blouse / choli'),
  lehenga('lehenga', 'Lehenga'),
  petticoat('petticoat', 'Petticoat'),
  kameez('kameez', 'Kameez / kurta'),
  salwarBottoms('salwar_bottoms', 'Salwar-family bottoms');

  const StyleGarment(this.key, this.label);

  /// Stable id used in saved JSON and in docs/domain/styles.md.
  final String key;
  final String label;

  static StyleGarment of(GarmentKind kind) => switch (kind) {
    GarmentKind.sareeBlouse => sareeBlouse,
    GarmentKind.lehenga => lehenga,
    GarmentKind.petticoat => petticoat,
    GarmentKind.kameez => kameez,
  };

  static StyleGarment? fromKey(String key) {
    for (final g in values) {
      if (g.key == key) return g;
    }
    return null;
  }
}

/// How much the pattern changes: geometry = A, parameter = B, finish = C.
enum StyleImpact { geometry, parameter, finish }

/// What the app can honestly promise for an option today.
enum StyleAvailability {
  /// The Rust drafter shapes the pattern from this choice.
  draftsToday,

  /// Selectable and stored with the customer, but the pattern is the base draft.
  savesAsNote,

  /// Needs pattern geometry that is not built yet; shown, not selectable.
  comingSoon,
}

/// Raw catalogue row before availability is resolved (see style_data.dart).
class RawOption {
  const RawOption(
    this.id,
    this.label,
    this.impact, {
    this.aliases = const [],
    this.adds = const [],
  });
  final String id;
  final String label;
  final StyleImpact impact;
  final List<String> aliases;
  final List<String> adds;
}

class RawAxis {
  const RawAxis(this.id, this.label, this.options, {this.sharedFromBlouse = 0});
  final String id;
  final String label;
  final List<RawOption> options;

  /// Number of leading options inherited from the saree-blouse axis of the
  /// same id (kameez necks and sleeves), so unique totals do not double count.
  final int sharedFromBlouse;
}

class StyleOption {
  const StyleOption({
    required this.id,
    required this.axisId,
    required this.label,
    required this.impact,
    required this.availability,
    this.aliases = const [],
    this.addsMeasurements = const [],
    this.description,
    this.group,
  });

  final String id;
  final String axisId;
  final String label;
  final List<String> aliases;
  final StyleImpact impact;

  /// Measurement field keys (as named in docs/domain/styles.md) this option
  /// needs on the measure form.
  final List<String> addsMeasurements;
  final StyleAvailability availability;
  final String? description;

  /// Heading inside a long axis ("Simple shapes", "Structured & cut-outs").
  final String? group;

  bool get selectable => availability != StyleAvailability.comingSoon;
}

class StyleAxis {
  const StyleAxis({
    required this.id,
    required this.label,
    required this.garment,
    required this.options,
    this.multi = false,
    this.sharedOptionCount = 0,
  });

  final String id;
  final String label;
  final StyleGarment garment;
  final List<StyleOption> options;
  final bool multi;
  final int sharedOptionCount;

  /// Distinct group headings in order; empty when the axis is short.
  List<String> get groups => [
    for (final g in {
      for (final o in options)
        if (o.group != null) o.group!,
    })
      g,
  ];

  StyleOption? option(String id) {
    for (final o in options) {
      if (o.id == id) return o;
    }
    return null;
  }
}

class StylePreset {
  const StylePreset({
    required this.id,
    required this.label,
    required this.garment,
    required this.description,
    required this.choices,
  });

  final String id;
  final String label;
  final StyleGarment garment;
  final String description;
  final Map<String, String> choices;
}

class GarmentStyles {
  const GarmentStyles({
    required this.garment,
    required this.axes,
    required this.presets,
  });

  final StyleGarment garment;
  final List<StyleAxis> axes;
  final List<StylePreset> presets;

  int get axisCount => axes.length;
  int get optionCount => axes.fold(0, (n, a) => n + a.options.length);
  int get presetCount => presets.length;

  StyleAxis? axis(String id) {
    for (final a in axes) {
      if (a.id == id) return a;
    }
    return null;
  }

  StylePreset? preset(String id) {
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }

  int countWhere(StyleAvailability a) => axes.fold(
    0,
    (n, ax) => n + ax.options.where((o) => o.availability == a).length,
  );
}

/// The whole catalogue. Built once from const data; no parsing at runtime.
class StyleCatalogue {
  StyleCatalogue._(this._byGarment);

  static final StyleCatalogue instance = StyleCatalogue._(_build());

  final Map<StyleGarment, GarmentStyles> _byGarment;

  List<GarmentStyles> get all => _byGarment.values.toList();

  GarmentStyles forGarment(StyleGarment garment) => _byGarment[garment]!;

  GarmentStyles forKind(GarmentKind kind) => forGarment(StyleGarment.of(kind));

  StyleOption? option(StyleGarment garment, String axisId, String optionId) =>
      forGarment(garment).axis(axisId)?.option(optionId);

  /// Options and presets of [garment] whose label, alias or preset name has a
  /// word starting with each word of [query] (case-insensitive).
  StyleSearchResult search(StyleGarment garment, String query) {
    final words = _words(query);
    final g = forGarment(garment);
    if (words.isEmpty) return StyleSearchResult(const [], const []);
    bool hit(Iterable<String> texts) {
      final tokens = texts.expand(_words).toList();
      return words.every((w) => tokens.any((t) => t.startsWith(w)));
    }

    return StyleSearchResult(
      [
        for (final p in g.presets)
          if (hit([p.label, p.id.replaceAll('_', ' ')])) p,
      ],
      [
        for (final a in g.axes)
          for (final o in a.options)
            if (hit([o.label, ...o.aliases])) StyleHit(a, o),
      ],
    );
  }

  int axisCount(StyleGarment g) => forGarment(g).axisCount;
  int optionCount(StyleGarment g) => forGarment(g).optionCount;
  int presetCount(StyleGarment g) => forGarment(g).presetCount;

  int get totalAxes => _byGarment.values.fold(0, (n, g) => n + g.axisCount);
  int get totalOptionsListed =>
      _byGarment.values.fold(0, (n, g) => n + g.optionCount);

  /// Options counted once: kameez necks and sleeves reuse the blouse ones.
  int get totalOptionsUnique =>
      totalOptionsListed -
      _byGarment.values.fold(
        0,
        (n, g) => n + g.axes.fold(0, (m, a) => m + a.sharedOptionCount),
      );
  int get totalPresets =>
      _byGarment.values.fold(0, (n, g) => n + g.presetCount);

  int totalWhere(StyleAvailability a, {bool unique = false}) =>
      _byGarment.values.fold(0, (n, g) => n + g.countWhere(a)) -
      (unique
          ? _byGarment.values.fold(
              0,
              (n, g) =>
                  n +
                  g.axes.fold(
                    0,
                    (m, ax) =>
                        m +
                        ax.options
                            .take(ax.sharedOptionCount)
                            .where((o) => o.availability == a)
                            .length,
                  ),
            )
          : 0);

  static List<String> _words(String s) => s
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList();

  static Map<StyleGarment, GarmentStyles> _build() {
    return {
      for (final g in StyleGarment.values)
        g: GarmentStyles(
          garment: g,
          axes: [
            for (final raw in kRawStyleData[g]!)
              StyleAxis(
                id: raw.id,
                label: raw.label,
                garment: g,
                sharedOptionCount: raw.sharedFromBlouse,
                options: [
                  for (final o in raw.options)
                    _resolve(g, raw, o, raw.options.length > 8),
                ],
              ),
          ],
          presets: presetsFor(g),
        ),
    };
  }

  static StyleOption _resolve(
    StyleGarment g,
    RawAxis axis,
    RawOption o,
    bool longAxis,
  ) {
    final probe = StyleOption(
      id: o.id,
      axisId: axis.id,
      label: o.label,
      impact: o.impact,
      availability: StyleAvailability.savesAsNote,
    );
    return StyleOption(
      id: o.id,
      axisId: axis.id,
      label: o.label,
      aliases: o.aliases,
      impact: o.impact,
      addsMeasurements: o.adds,
      availability: availabilityFor(probe, g),
      group: !longAxis
          ? null
          : (o.impact == StyleImpact.parameter
                ? 'Simple shapes'
                : 'Structured & cut-outs'),
    );
  }
}

class StyleHit {
  const StyleHit(this.axis, this.option);
  final StyleAxis axis;
  final StyleOption option;
}

class StyleSearchResult {
  const StyleSearchResult(this.presets, this.options);
  final List<StylePreset> presets;
  final List<StyleHit> options;
  bool get isEmpty => presets.isEmpty && options.isEmpty;
}
