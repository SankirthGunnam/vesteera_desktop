import 'style_catalogue.dart';
import 'style_selection.dart';

/// Hand-off from a style choice to the measurement form: the catalogue names a
/// measurement key (docs/domain/styles.md); the form either already has that
/// field (under its own key) or gets a plain optional field.

/// Catalogue measurement key -> the form's field key, where the names differ.
const Map<String, String> kStyleKeyToFormKey = {
  'apex_distance': 'apex_to_apex',
  'back_neck_depth': 'back_neck',
  'hip': 'hip_round',
  'slit_length': 'side_slit',
};

/// Words for keys that do not read well when just un-underscored.
const Map<String, String> kStyleMeasureLabels = {
  'apex_distance': 'Apex to apex',
  'neck_round': 'Neck round',
  'neck_width': 'Neck width',
  'back_neck_depth': 'Back neck depth',
  'back_depth': 'Back depth',
  'back_length': 'Back length',
  'open_width': 'Open back width',
  'cutout_size': 'Cut-out size',
  'strap_width': 'Strap width',
  'yoke_depth': 'Yoke depth',
  'chest_to_hem': 'Chest to hem',
  'cuff_round': 'Cuff round',
  'hem_width': 'Hem width',
  'hem_width_per_panel': 'Hem width per panel',
  'hem_flare': 'Hem flare',
  'hip_depth': 'Hip depth',
  'peplum_length': 'Peplum length',
  'placket_width': 'Placket width',
  'puff_amount': 'Puff amount',
  'sleeve_end_flare': 'Sleeve end flare',
  'trail_length': 'Trail length',
  'waist_to_floor': 'Waist to floor',
  'waist_to_hip': 'Waist to hip',
  'waist_to_knee': 'Waist to knee',
  'knee_length': 'Knee length',
  'heel_height': 'Heel height',
  'crotch_depth': 'Crotch depth',
  'shoulder_to_apex': 'Shoulder to apex',
};

/// Settings that are not body measurements (a ratio, an angle, a width the
/// tailor decides). They are not asked for on the measurement form.
const Set<String> kStyleParameterKeys = {
  'gather_ratio',
  'flare_angle',
  'placket_width',
  'hem_flare',
  'puff_amount',
  'sleeve_end_flare',
  'pleat_count',
  'tier_count',
  'trail_length',
  'peplum_length',
  'cutout_size',
  'strap_width',
  'open_width',
  'hem_width',
  'hem_width_per_panel',
  'yoke_depth',
};

String styleMeasureLabel(String key) {
  final label = kStyleMeasureLabels[key];
  if (label != null) return label;
  final words = key.replaceAll('_', ' ');
  return words.isEmpty ? key : words[0].toUpperCase() + words.substring(1);
}

/// What one chosen option asks the tailor to measure.
class StyleMeasureNeed {
  const StyleMeasureNeed(this.catalogueKey, this.formKey, this.forOptions);

  /// The key as the catalogue writes it (`apex_distance`).
  final String catalogueKey;

  /// The key the form stores it under (`apex_to_apex`).
  final String formKey;

  /// Labels of the chosen options that need it ("Half katori").
  final List<String> forOptions;

  String get label => styleMeasureLabel(catalogueKey);
}

/// Measurements the chosen options need, in first-needed order. Parameters
/// (angles and ratios) are left out: they are not body measurements.
List<StyleMeasureNeed> styleMeasureNeeds(StyleSelection selection) {
  final order = <String>[];
  final byKey = <String, List<String>>{};
  for (final o in selection.chosenOptions(StyleCatalogue.instance)) {
    for (final key in o.addsMeasurements) {
      if (kStyleParameterKeys.contains(key)) continue;
      final list = byKey.putIfAbsent(key, () {
        order.add(key);
        return [];
      });
      if (!list.contains(o.label)) list.add(o.label);
    }
  }
  return [
    for (final k in order)
      StyleMeasureNeed(k, kStyleKeyToFormKey[k] ?? k, byKey[k]!),
  ];
}
