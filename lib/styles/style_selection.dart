import 'style_catalogue.dart';

/// One customer's style choices for a garment: axis id -> option id.
class StyleSelection {
  StyleSelection(this.garment, [Map<String, String>? choices])
    : _choices = {...?choices};

  final StyleGarment garment;
  final Map<String, String> _choices;

  Map<String, String> get choices => Map.unmodifiable(_choices);
  bool get isEmpty => _choices.isEmpty;
  String? optionIdFor(String axisId) => _choices[axisId];

  /// Overwrites the preset's axes; other axes are kept. Options that are not
  /// selectable yet (coming soon) are skipped and returned so the UI can say so.
  List<StyleOption> apply(StylePreset preset) {
    final skipped = <StyleOption>[];
    if (preset.garment != garment) return skipped;
    for (final e in preset.choices.entries) {
      final o = StyleCatalogue.instance.option(garment, e.key, e.value);
      if (o == null) continue;
      if (o.selectable) {
        _choices[e.key] = e.value;
      } else {
        skipped.add(o);
      }
    }
    return skipped;
  }

  /// Sets one choice. Unknown or not-yet-selectable options are ignored.
  void set(String axisId, String optionId) {
    final o = StyleCatalogue.instance.option(garment, axisId, optionId);
    if (o == null || !o.selectable) return;
    _choices[axisId] = optionId;
  }

  void clear([String? axisId]) =>
      axisId == null ? _choices.clear() : _choices.remove(axisId);

  Map<String, Object?> toJson() => {'garment': garment.key, 'choices': choices};

  /// Tolerant: unknown garment -> null, unknown axis/option ids are dropped.
  static StyleSelection? fromJson(Object? json) {
    if (json is! Map) return null;
    final garment = StyleGarment.fromKey('${json['garment']}');
    if (garment == null) return null;
    final sel = StyleSelection(garment);
    final raw = json['choices'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final o = StyleCatalogue.instance.option(
          garment,
          '${e.key}',
          '${e.value}',
        );
        if (o != null) sel._choices['${e.key}'] = '${e.value}';
      }
    }
    return sel;
  }

  /// Selected options, in catalogue axis order.
  List<StyleOption> chosenOptions(StyleCatalogue catalogue) => [
    for (final a in catalogue.forGarment(garment).axes)
      if (_choices[a.id] case final id?) ?a.option(id),
  ];

  /// Union of the measurement keys the chosen options need.
  Set<String> extraMeasurements(StyleCatalogue catalogue) => {
    for (final o in chosenOptions(catalogue)) ...o.addsMeasurements,
  };

  /// Plain-language lines for choices that are only saved as a note and so do
  /// not shape the pattern yet.
  List<String> notes(StyleCatalogue catalogue) {
    final g = catalogue.forGarment(garment);
    return [
      for (final a in g.axes)
        if (_choices[a.id] case final id?)
          if (a.option(id) case final o?)
            if (o.availability != StyleAvailability.draftsToday)
              if (o.availability == StyleAvailability.savesAsNote)
                '${a.label}: ${o.label} is saved as a note; the pattern uses '
                    'the standard draft.'
              else
                '${a.label}: ${o.label} is not available yet; the pattern uses '
                    'the standard draft.',
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is StyleSelection &&
      other.garment == garment &&
      other._choices.length == _choices.length &&
      other._choices.entries.every((e) => other._choices[e.key] == e.value);

  @override
  int get hashCode => Object.hash(garment, _choices.length);
}
