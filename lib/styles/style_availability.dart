import 'style_catalogue.dart';

/// What the Rust drafter (rust/src/drafting/*.rs) really honours, per
/// garment -> axis -> option ids. Update this table when Rust grows; nothing
/// else needs to change. Checked 2026-12-25 against the drafter:
///
/// * The DraftRequest has NUMBERS only (neck depths, sleeve/blouse/skirt/kameez
///   length, kali count, ghera, panel count, slit length). It carries no
///   style enums, so a neck SHAPE, sleeve SHAPE or silhouette is not drafted.
/// * Blouse base draft = NIMI yoke blouse with four darts (a half katori),
///   one front-neck curve (round) and one back-neck curve, a straight tapered
///   sleeve and a front placket panel. Sleeve length 0 is an error.
/// * Lehenga = identical kali panels + waistband. Petticoat = N panels
///   (min 6) + drawstring belt. Kameez = front, back, sleeve with an optional
///   side slit; no neck shape, no hem shape. Salwar bottoms: no drafter.
const Map<StyleGarment, Map<String, Set<String>>> kDraftsToday = {
  StyleGarment.sareeBlouse: {
    // Base draft is the yoke blouse with darts (half katori). 'darted' is NOT
    // listed: it would be the same draft without the yoke.
    'construction': {'half_katori'},
    'padding': {'none'},
    // Depth is a number; the curve is always round/scoop.
    'front_neck': {'round'},
    'back_neck': {'round'},
    // Sleeve length number drives the sleeve; sleeveless (0) is rejected.
    'sleeve_length': {'cap', 'short', 'elbow', 'three_quarter', 'full'},
    'sleeve_shape': {'straight'},
    // A front placket panel is always produced.
    'closure': {'front_hook'},
    // blouse_length_mm drives crop/regular/long.
    'length': {'crop', 'regular', 'long'},
  },
  StyleGarment.lehenga: {
    // Kali count + ghera are the only silhouette inputs.
    'silhouette': {'panelled_kalidar'},
    'waist_position': {'natural'},
    // skirt_length_mm.
    'length': {'floor', 'ankle', 'short_calf'},
    'trail': {'none'},
  },
  StyleGarment.petticoat: {
    // panel_count (min 6) is honoured.
    'silhouette': {'six_kali', 'eight_kali'},
    'closure': {'drawstring'},
    'length': {'ankle', 'floor'},
    'side_slit': {'none'},
  },
  StyleGarment.kameez: {
    // kameez_length_mm drives every length.
    'length': {
      'short_hip',
      'tunic',
      'above_knee',
      'knee',
      'calf',
      'ankle',
      'floor',
    },
    'front_neck': {'round'},
    'sleeve_length': {'cap', 'short', 'elbow', 'three_quarter', 'full'},
    'sleeve_shape': {'straight'},
    // slit_length_mm moves the side slit; a front slit is not drafted and
    // "no slit" cannot be expressed (0 means "use the formula").
    'side_slit': {'side_slit', 'high_slit'},
    'hem_shape': {'straight'},
    'opening': {'pullover'},
    'layering': {'none'},
  },
  StyleGarment.salwarBottoms: {},
};

/// Single rule for availability. Geometry (class A) options that are not in
/// [kDraftsToday] are comingSoon; parameter/finish options are savesAsNote.
StyleAvailability availabilityFor(StyleOption option, StyleGarment garment) {
  if (kDraftsToday[garment]?[option.axisId]?.contains(option.id) ?? false) {
    return StyleAvailability.draftsToday;
  }
  return option.impact == StyleImpact.geometry
      ? StyleAvailability.comingSoon
      : StyleAvailability.savesAsNote;
}

/// Geometry options the drafter really builds (guards the table in tests).
const Set<String> kImplementedGeometry = {
  'sareeBlouse/construction/half_katori',
  'lehenga/silhouette/panelled_kalidar',
};
