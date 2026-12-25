import 'style_catalogue.dart';
import 'style_selection.dart';

/// Search over the catalogue for one garment, plus what other garments hold.
class StyleSearchAll {
  const StyleSearchAll(this.here, this.elsewhere);

  /// Hits for the garment being edited.
  final StyleSearchResult here;

  /// Hits for other garments, nearest first. Each says which garment.
  final List<StyleElsewhere> elsewhere;

  bool get isEmpty => here.isEmpty && elsewhere.isEmpty;
}

class StyleElsewhere {
  const StyleElsewhere(this.garment, this.presets, this.options);
  final StyleGarment garment;
  final List<StylePreset> presets;
  final List<StyleHit> options;

  /// "Anarkali is a Kameez / kurta style."
  String get firstName =>
      presets.isNotEmpty ? presets.first.label : options.first.option.label;
}

StyleSearchAll searchStyles(StyleGarment garment, String query) {
  final c = StyleCatalogue.instance;
  final here = c.search(garment, query);
  final other = <StyleElsewhere>[];
  for (final g in StyleGarment.values) {
    if (g == garment) continue;
    final r = c.search(g, query);
    if (r.isEmpty) continue;
    other.add(StyleElsewhere(g, r.presets, r.options));
  }
  return StyleSearchAll(here, other);
}

/// The plate ids for a selection, with an optional preview of one option.
/// Catalogue ids go straight to GarmentPlate; ids without a drawing there keep
/// the default drawing.
Map<String, String> plateIdsFor(
  StyleSelection selection, {
  String? previewAxis,
  String? previewOption,
}) => {
  ...selection.choices,
  if (previewAxis != null && previewOption != null) previewAxis: previewOption,
};

/// The first option (preview first, else the choices) that is only saved as a
/// note, so the plate can say its drawing is the standard one.
StyleOption? plateNoteOption(
  StyleSelection selection, {
  String? previewAxis,
  String? previewOption,
}) {
  final c = StyleCatalogue.instance;
  if (previewAxis != null && previewOption != null) {
    final o = c.option(selection.garment, previewAxis, previewOption);
    if (o != null && o.availability != StyleAvailability.draftsToday) return o;
  }
  for (final o in selection.chosenOptions(c)) {
    if (o.availability == StyleAvailability.savesAsNote) return o;
  }
  return null;
}

/// Short tag text for an availability, as shown everywhere in the UI.
String availabilityLabel(StyleAvailability a) => switch (a) {
  StyleAvailability.draftsToday => 'Shapes the pattern',
  StyleAvailability.savesAsNote => 'Saved as a note',
  StyleAvailability.comingSoon => 'Coming soon',
};

/// What the tag means, in a sentence for the readout.
String availabilityExplain(StyleOption o) => switch (o.availability) {
  StyleAvailability.draftsToday =>
    '${o.label} shapes the pattern: the drafter uses it.',
  StyleAvailability.savesAsNote =>
    '${o.label} is saved as a note on the customer\'s file. The pattern '
        'stays the base draft until the shape is built.',
  StyleAvailability.comingSoon =>
    '${o.label} is coming soon. The drafter does not cut it yet, so it '
        'cannot be chosen.',
};

/// Preset states for its card: how many of its parts are notes or not set.
class PresetState {
  const PresetState(this.notes, this.soon);
  final int notes;
  final int soon;
  bool get allShape => notes == 0 && soon == 0;
}

PresetState presetState(StylePreset p) {
  var notes = 0, soon = 0;
  for (final e in p.choices.entries) {
    final o = StyleCatalogue.instance.option(p.garment, e.key, e.value);
    if (o == null) continue;
    switch (o.availability) {
      case StyleAvailability.draftsToday:
        break;
      case StyleAvailability.savesAsNote:
        notes++;
      case StyleAvailability.comingSoon:
        soon++;
    }
  }
  return PresetState(notes, soon);
}

/// The named style whose choices are all set (selectable ones), if any.
StylePreset? activePreset(StyleSelection selection) {
  if (selection.isEmpty) return null;
  final c = StyleCatalogue.instance;
  for (final p in c.forGarment(selection.garment).presets) {
    var any = false;
    var all = true;
    for (final e in p.choices.entries) {
      final o = c.option(p.garment, e.key, e.value);
      if (o == null || !o.selectable) continue;
      any = true;
      if (selection.optionIdFor(e.key) != e.value) {
        all = false;
        break;
      }
    }
    if (any && all) return p;
  }
  return null;
}
