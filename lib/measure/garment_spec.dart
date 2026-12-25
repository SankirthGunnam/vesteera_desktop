import 'package:vesteera_desktop/src/rust/drafting.dart';

/// Pure-Dart description of what the guided measurement form asks, per
/// garment: fields, tips, ranges, style choices and size templates.
///
/// Source of truth for the saree blouse: docs/domain/decisions.md (entry
/// "Saree blouse measurement form redesign"), measurements.md and sizing.md.
/// Tips are VERBATIM from decisions.md; numbers inside them are converted when
/// the form is in cm (see `convertInchesInText` in measure_form.dart).

const double mmPerInch = 25.4;

enum FieldGroup { essential, advanced }

/// A length is typed in inches or cm; a count is a plain whole number.
enum FieldKind { length, count }

/// A range in inches and in centimetres. The cm values are printed in
/// measurements.md and are not always an exact conversion, so both are kept.
class FieldRange {
  const FieldRange(this.minIn, this.maxIn, this.minCm, this.maxCm);

  final double minIn;
  final double maxIn;
  final double minCm;
  final double maxCm;

  bool containsMm(double mm) {
    final inches = mm / mmPerInch;
    return inches >= minIn - 1e-6 && inches <= maxIn + 1e-6;
  }

  /// "24-42 in" or "61-107 cm".
  String describe({required bool inches}) => inches
      ? '${_trim(minIn)}-${_trim(maxIn)} in'
      : '${_trim(minCm)}-${_trim(maxCm)} cm';

  double midpointMm() => (minIn + maxIn) / 2 * mmPerInch;
}

String _trim(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// One measurement the tailor can type.
class MeasureFieldSpec {
  const MeasureFieldSpec({
    required this.key,
    required this.requestField,
    required this.label,
    required this.tip,
    required this.group,
    required this.sane,
    required this.hard,
    String? shortLabel,
    this.kind = FieldKind.length,
    this.emptyNote,
    this.defaultMm,
    this.zeroMeansFormula = false,
    this.placeholderTip = false,
  }) : shortLabel = shortLabel ?? label;

  /// Stable id, also what the plate highlights (e.g. `bust_round`).
  final String key;

  /// The [DraftRequest] field this fills (e.g. `bustMm`).
  final String requestField;

  /// The tailor's word for it, e.g. `Shoulder (full)`.
  final String label;

  /// Label for the summary table, e.g. `Shoulder`.
  final String shortLabel;

  /// How to take it. Inches in the text are converted when shown in cm.
  final String tip;

  final FieldGroup group;
  final FieldKind kind;

  /// Inside this there is no warning.
  final FieldRange sane;

  /// Outside this the value cannot be right: blocks drafting.
  final FieldRange hard;

  /// Status line when empty ("Formula: back plus 1 in"). Optional fields only.
  final String? emptyNote;

  /// Value used for the request when the field is left empty (counts, eases).
  /// Never counted as measured.
  final double? defaultMm;

  /// `0` is a valid typed value meaning "use the drafting formula".
  final bool zeroMeansFormula;

  /// The tip is a stand-in until the garment has been researched.
  final bool placeholderTip;

  bool get isEssential => group == FieldGroup.essential;
  bool get isCount => kind == FieldKind.count;
}

class StyleOption {
  const StyleOption(this.id, this.label, {this.depthMm});

  final String id;
  final String label;

  /// For neck shapes: the usual depth, shown as a hint on the empty neck
  /// depth field. Never filled in silently.
  final double? depthMm;
}

/// One dropdown of the Style card. A domain catalogue replaces these
/// placeholder lists later: build [StyleAxis] lists and pass them to
/// [GarmentSpec.styleAxes].
class StyleAxis {
  const StyleAxis({
    required this.id,
    required this.label,
    required this.options,
    this.depthFieldKey,
  });

  final String id;
  final String label;
  final List<StyleOption> options;

  /// The field whose empty-state hint comes from the chosen option's depth.
  final String? depthFieldKey;

  StyleOption get defaultOption => options.first;

  StyleOption optionById(String? id) =>
      options.firstWhere((o) => o.id == id, orElse: () => defaultOption);
}

class GarmentSpec {
  const GarmentSpec({
    required this.garment,
    required this.label,
    required this.fields,
    this.styleAxes = const [],
    this.sizeChart,
    this.provisional = false,
    this.provisionalNote,
    this.styleNote = 'Separate from the body numbers',
  });

  final GarmentKind garment;
  final String label;
  final List<MeasureFieldSpec> fields;

  /// Extension point for the style catalogue.
  final List<StyleAxis> styleAxes;

  /// Size -> field key -> millimetres. Null = no size templates.
  final Map<int, Map<String, double>>? sizeChart;

  /// The field set is a stand-in and the tab says so.
  final bool provisional;
  final String? provisionalNote;
  final String styleNote;

  List<MeasureFieldSpec> get essentials => [
    for (final f in fields)
      if (f.isEssential) f,
  ];
  List<MeasureFieldSpec> get advanced => [
    for (final f in fields)
      if (!f.isEssential) f,
  ];
  int get essentialCount => essentials.length;

  MeasureFieldSpec? field(String key) {
    for (final f in fields) {
      if (f.key == key) return f;
    }
    return null;
  }

  StyleAxis? axis(String id) {
    for (final a in styleAxes) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool get hasSizes => sizeChart != null;

  List<int> get sizes => (sizeChart?.keys.toList() ?? <int>[])..sort();

  /// Template values (mm) for [size]. Odd sizes between two chart sizes are
  /// interpolated half-way; outside the chart returns null.
  Map<String, double>? sizeValues(num size) {
    final chart = sizeChart;
    if (chart == null) return null;
    final sizes = this.sizes;
    if (size < sizes.first || size > sizes.last) return null;
    final lower = sizes.lastWhere((s) => s <= size);
    final upper = sizes.firstWhere((s) => s >= size);
    if (lower == upper) return Map.of(chart[lower]!);
    final t = (size - lower) / (upper - lower);
    final a = chart[lower]!;
    final b = chart[upper]!;
    return {
      for (final key in a.keys)
        if (b.containsKey(key)) key: a[key]! + (b[key]! - a[key]!) * t,
    };
  }

  static GarmentSpec of(GarmentKind garment) => switch (garment) {
    GarmentKind.sareeBlouse => sareeBlouse,
    GarmentKind.lehenga => lehenga,
    GarmentKind.petticoat => petticoat,
    GarmentKind.kameez => kameez,
  };

  static final List<GarmentSpec> all = [
    sareeBlouse,
    lehenga,
    petticoat,
    kameez,
  ];

  // -------------------------------------------------------------------------
  // Saree blouse (docs/domain/decisions.md; measurements.md; sizing.md)
  // -------------------------------------------------------------------------

  static final GarmentSpec sareeBlouse = GarmentSpec(
    garment: GarmentKind.sareeBlouse,
    label: 'Saree blouse',
    fields: _blouseFields,
    styleAxes: _blouseStyle,
    sizeChart: _blouseSizeChart,
  );

  static const List<MeasureFieldSpec> _blouseFields = [
    MeasureFieldSpec(
      key: 'bust_round',
      requestField: 'bustMm',
      label: 'Bust round',
      tip:
          'Tape level round the fullest bust and back, over the bra she will '
          'wear. Snug, not tight.',
      group: FieldGroup.essential,
      sane: FieldRange(28, 46, 71, 117),
      hard: FieldRange(20, 70, 51, 178),
    ),
    MeasureFieldSpec(
      key: 'waist_round',
      requestField: 'waistMm',
      label: 'Waist round',
      tip:
          'Natural waist where the blouse will end: bend sideways, tape in the '
          'crease. Do not pull in.',
      group: FieldGroup.essential,
      sane: FieldRange(24, 42, 61, 107),
      hard: FieldRange(18, 70, 46, 178),
    ),
    MeasureFieldSpec(
      key: 'shoulder',
      requestField: 'shoulderMm',
      label: 'Shoulder (full)',
      shortLabel: 'Shoulder',
      tip:
          'Across the back from one shoulder tip to the other. Stand relaxed; '
          'someone else measures.',
      group: FieldGroup.essential,
      sane: FieldRange(12, 16.5, 30, 42),
      hard: FieldRange(8, 22, 20, 56),
    ),
    MeasureFieldSpec(
      key: 'blouse_length',
      requestField: 'blouseLengthMm',
      label: 'Blouse length (back)',
      shortLabel: 'Blouse length',
      tip:
          'From the shoulder-neck point straight down the back to where the '
          'blouse should end.',
      group: FieldGroup.essential,
      sane: FieldRange(12, 20, 30, 51),
      hard: FieldRange(8, 36, 20, 91),
    ),
    MeasureFieldSpec(
      key: 'sleeve_length',
      requestField: 'sleeveLengthMm',
      label: 'Sleeve length',
      tip:
          'From the shoulder tip down the arm, slightly bent, to where the '
          'sleeve should end.',
      group: FieldGroup.essential,
      sane: FieldRange(0, 22, 0, 56),
      hard: FieldRange(0, 26, 0, 66),
    ),
    MeasureFieldSpec(
      key: 'sleeve_round',
      requestField: 'sleeveRoundMm',
      label: 'Sleeve round',
      tip: 'Round the fullest upper arm, loose enough for two fingers.',
      group: FieldGroup.essential,
      sane: FieldRange(9, 16, 23, 41),
      hard: FieldRange(6, 24, 15, 61),
    ),
    MeasureFieldSpec(
      key: 'armhole_round',
      requestField: 'armholeRoundMm',
      label: 'Armhole round',
      tip:
          'Tape all the way round the arm opening: over the shoulder, under '
          'the armpit, back up.',
      group: FieldGroup.essential,
      sane: FieldRange(14, 20, 36, 51),
      hard: FieldRange(10, 26, 25, 66),
    ),
    MeasureFieldSpec(
      key: 'shoulder_to_apex',
      requestField: 'bustLevelMm',
      label: 'Shoulder to apex',
      tip:
          'From the shoulder-neck point straight down over the fullest bust '
          'point.',
      group: FieldGroup.essential,
      sane: FieldRange(8, 11.5, 20, 29),
      hard: FieldRange(6, 15, 15, 38),
    ),
    MeasureFieldSpec(
      key: 'front_neck',
      requestField: 'frontNeckMm',
      label: 'Front neck depth',
      tip:
          'From the shoulder-neck point straight down the front to where the '
          'neckline bottom will be.',
      group: FieldGroup.essential,
      sane: FieldRange(3, 10, 8, 25),
      hard: FieldRange(1, 14, 2.5, 36),
    ),
    MeasureFieldSpec(
      key: 'back_neck',
      requestField: 'backNeckMm',
      label: 'Back neck depth',
      tip:
          'From the shoulder-neck point straight down the back to the bottom '
          'of the back neckline.',
      group: FieldGroup.essential,
      sane: FieldRange(1, 10, 2.5, 25),
      hard: FieldRange(0.5, 14, 1, 36),
    ),
    // ---- More measurements (optional; blank means formula) ----
    MeasureFieldSpec(
      key: 'upper_chest',
      requestField: 'upperChestMm',
      label: 'Upper chest round',
      tip:
          'Round the chest above the bust, just under the armpits, level at '
          'the back.',
      group: FieldGroup.advanced,
      sane: FieldRange(26, 44, 66, 112),
      hard: FieldRange(18, 66, 46, 168),
      emptyNote: 'Formula: bust minus 2 in',
    ),
    MeasureFieldSpec(
      key: 'front_length',
      requestField: 'frontLengthMm',
      label: 'Front length',
      tip:
          'From the shoulder-neck point over the bust point down to the front '
          'hem.',
      group: FieldGroup.advanced,
      sane: FieldRange(12, 22, 30, 56),
      hard: FieldRange(8, 36, 20, 91),
      emptyNote: 'Formula: back plus 1 in',
    ),
    MeasureFieldSpec(
      key: 'apex_to_apex',
      requestField: 'apexDistanceMm',
      label: 'Apex to apex',
      tip: 'Distance between the two bust points, straight across.',
      group: FieldGroup.advanced,
      sane: FieldRange(6, 9, 15, 23),
      hard: FieldRange(4, 11, 10, 28),
      emptyNote: 'Formula: by bust size',
    ),
    MeasureFieldSpec(
      key: 'across_back',
      requestField: 'acrossBackMm',
      label: 'Across back',
      tip:
          'Across the back from armpit crease to armpit crease, about 6 in '
          'below the neck.',
      group: FieldGroup.advanced,
      // Not in the ranges table; a judgement. The drafting core records but
      // does not use it for the blouse yet.
      sane: FieldRange(11, 17, 28, 43),
      hard: FieldRange(7, 24, 18, 61),
      emptyNote: 'Formula: from shoulder',
    ),
    MeasureFieldSpec(
      key: 'underbust',
      requestField: 'underbustMm',
      label: 'Underbust round',
      tip: 'Round the ribcage directly under the bust. Snug.',
      group: FieldGroup.advanced,
      sane: FieldRange(24, 40, 61, 102),
      hard: FieldRange(18, 64, 46, 163),
      emptyNote: 'Only for princess and padded',
    ),
    MeasureFieldSpec(
      key: 'elbow_round',
      requestField: 'elbowRoundMm',
      label: 'Elbow round',
      tip:
          'Round the arm at the elbow, arm slightly bent. Needed for 3/4 and '
          'full sleeves.',
      group: FieldGroup.advanced,
      sane: FieldRange(9, 14, 23, 36),
      hard: FieldRange(6, 20, 15, 51),
      emptyNote: 'Only for 3/4 and full sleeves',
    ),
    MeasureFieldSpec(
      key: 'sleeve_end_round',
      requestField: 'sleeveEndRoundMm',
      label: 'Sleeve end round',
      tip:
          'Round the arm where the sleeve will end, plus the loose room '
          'wanted.',
      group: FieldGroup.advanced,
      sane: FieldRange(9, 16, 23, 41),
      hard: FieldRange(6, 24, 15, 61),
      emptyNote: 'Formula: sleeve round',
    ),
  ];

  /// Placeholder style lists; the domain catalogue replaces them later.
  static const List<StyleAxis> _blouseStyle = [
    StyleAxis(
      id: 'front_neck',
      label: 'Front neck',
      depthFieldKey: 'front_neck',
      options: [
        StyleOption('round', 'Round', depthMm: 127),
        StyleOption('v', 'V', depthMm: 177.8),
        StyleOption('square', 'Square', depthMm: 127),
        StyleOption('boat', 'Boat', depthMm: 76.2),
        StyleOption('high', 'High', depthMm: 50.8),
      ],
    ),
    StyleAxis(
      id: 'back_neck',
      label: 'Back neck',
      depthFieldKey: 'back_neck',
      options: [
        StyleOption('deep_u', 'Deep U', depthMm: 152.4),
        StyleOption('round', 'Round', depthMm: 101.6),
        StyleOption('v', 'V', depthMm: 152.4),
        StyleOption('dori', 'Dori', depthMm: 177.8),
        StyleOption('cut_out', 'Cut-out', depthMm: 177.8),
      ],
    ),
    StyleAxis(
      id: 'sleeve',
      label: 'Sleeve',
      options: [
        StyleOption('short', 'Short'),
        StyleOption('sleeveless', 'Sleeveless'),
        StyleOption('elbow', 'Elbow'),
        StyleOption('three_quarter', '3/4'),
        StyleOption('full', 'Full'),
        StyleOption('puff', 'Puff'),
      ],
    ),
    StyleAxis(
      id: 'closure',
      label: 'Closure',
      options: [
        StyleOption('front_hooks', 'Front hooks'),
        StyleOption('back_hooks', 'Back hooks'),
        StyleOption('back_zip', 'Back zip'),
      ],
    ),
    StyleAxis(
      id: 'construction',
      label: 'Construction',
      options: [
        StyleOption('darted', 'Darted'),
        StyleOption('princess', 'Princess cut'),
        StyleOption('katori', 'Katori / padded'),
      ],
    ),
  ];

  /// sizing.md template table (body inches). Never armhole round or neck
  /// depths. Values converted to mm once.
  static final Map<int, Map<String, double>> _blouseSizeChart = () {
    const sizes = [30, 32, 34, 36, 38, 40, 42, 44];
    const rows = <String, List<double>>{
      'bust_round': [29, 31, 33, 35, 37, 39, 41, 43],
      'upper_chest': [27, 29, 31, 33, 35, 37, 39, 41],
      'waist_round': [22, 24, 26, 28, 30, 32, 34, 36],
      'shoulder': [12, 12.5, 13, 13.5, 14, 14.5, 15, 15.5],
      'blouse_length': [13.5, 14, 14, 14.5, 15, 15, 15.5, 16],
      'sleeve_length': [6, 6, 6.5, 6.5, 7, 7, 7.5, 7.5],
      'sleeve_round': [10, 10.5, 11.5, 12.5, 13, 13.5, 14, 15],
      'shoulder_to_apex': [8, 8.5, 9, 9.5, 10, 10.5, 11, 11.5],
      'apex_to_apex': [6.5, 6.5, 7, 7, 7.5, 8, 8, 8.5],
    };
    return {
      for (var i = 0; i < sizes.length; i++)
        sizes[i]: {
          for (final row in rows.entries) row.key: row.value[i] * mmPerInch,
        },
    };
  }();

  /// Fields only filled when "More measurements" is open.
  static const Set<String> blouseSizeAdvancedKeys = {
    'upper_chest',
    'apex_to_apex',
  };

  // -------------------------------------------------------------------------
  // Provisional garments: today's DraftRequest fields, in tailor terms.
  // -------------------------------------------------------------------------

  static const FieldRange _waistSane = FieldRange(24, 42, 61, 107);
  static const FieldRange _waistHard = FieldRange(18, 70, 46, 178);
  static const FieldRange _hipSane = FieldRange(30, 52, 76, 132);
  static const FieldRange _hipHard = FieldRange(24, 80, 61, 203);

  static final GarmentSpec lehenga = GarmentSpec(
    garment: GarmentKind.lehenga,
    label: 'Lehenga',
    provisional: true,
    provisionalNote:
        'Provisional fields. Lehenga is not researched yet: names, tips and '
        'ranges will change.',
    fields: [
      const MeasureFieldSpec(
        key: 'waist_round',
        requestField: 'waistMm',
        label: 'Waist round',
        tip: 'Natural waist, where the skirt band will sit. Snug, not tight.',
        group: FieldGroup.essential,
        sane: _waistSane,
        hard: _waistHard,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'hip_round',
        requestField: 'hipMm',
        label: 'Hip round',
        tip: 'Tape level round the fullest part of the hips.',
        group: FieldGroup.essential,
        sane: _hipSane,
        hard: _hipHard,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'lehenga_length',
        requestField: 'skirtLengthMm',
        label: 'Lehenga length',
        tip:
            'From the natural waist straight down to the floor, in the heels '
            'she will wear.',
        group: FieldGroup.essential,
        sane: FieldRange(34, 46, 86, 117),
        hard: FieldRange(12, 60, 30, 152),
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'ghera',
        requestField: 'gheraMm',
        label: 'Ghera (hem round)',
        tip: 'The full circle round the bottom hem. More ghera, more flare.',
        group: FieldGroup.essential,
        sane: FieldRange(100, 300, 254, 762),
        hard: FieldRange(40, 800, 102, 2032),
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'kali_count',
        requestField: 'kaliCount',
        label: 'Kali count',
        tip: 'How many panels (kalis) the skirt is cut in.',
        group: FieldGroup.essential,
        kind: FieldKind.count,
        sane: FieldRange(6, 24, 6, 24),
        hard: FieldRange(1, 99, 1, 99),
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'waist_ease',
        requestField: 'waistEaseMm',
        label: 'Waist ease',
        tip: 'Extra room added to the waist so the skirt sits comfortably.',
        group: FieldGroup.advanced,
        sane: FieldRange(0, 3, 0, 8),
        hard: FieldRange(0, 6, 0, 15),
        emptyNote: 'Default 1.6 in',
        defaultMm: 40,
        zeroMeansFormula: true,
        placeholderTip: true,
      ),
    ],
    styleNote: 'Placeholder',
    styleAxes: const [
      StyleAxis(
        id: 'silhouette',
        label: 'Silhouette',
        options: [
          StyleOption('panelled', 'Panelled'),
          StyleOption('circular', 'Circular'),
          StyleOption('a_line', 'A-line'),
        ],
      ),
      StyleAxis(
        id: 'waist_closure',
        label: 'Waist closure',
        options: [
          StyleOption('drawstring', 'Drawstring'),
          StyleOption('hooks', 'Hooks'),
          StyleOption('elastic', 'Elastic'),
        ],
      ),
      StyleAxis(
        id: 'underskirt',
        label: 'Underskirt',
        options: [
          StyleOption('can_can', 'Can-can'),
          StyleOption('lining', 'Lining only'),
        ],
      ),
    ],
  );

  static final GarmentSpec petticoat = GarmentSpec(
    garment: GarmentKind.petticoat,
    label: 'Petticoat',
    provisional: true,
    provisionalNote:
        'Provisional fields. Petticoat is not researched yet: names, tips and '
        'ranges will change.',
    fields: [
      const MeasureFieldSpec(
        key: 'waist_round',
        requestField: 'waistMm',
        label: 'Waist round',
        tip: 'Natural waist, where the petticoat band will sit.',
        group: FieldGroup.essential,
        sane: _waistSane,
        hard: _waistHard,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'hip_round',
        requestField: 'hipMm',
        label: 'Hip round',
        tip: 'Tape level round the fullest part of the hips.',
        group: FieldGroup.essential,
        sane: _hipSane,
        hard: _hipHard,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'petticoat_length',
        requestField: 'skirtLengthMm',
        label: 'Petticoat length',
        tip:
            'From the natural waist straight down to where the petticoat '
            'should end.',
        group: FieldGroup.essential,
        sane: FieldRange(30, 44, 76, 112),
        hard: FieldRange(12, 60, 30, 152),
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'panel_count',
        requestField: 'panelCount',
        label: 'Panel count',
        tip: 'How many panels the petticoat is cut in.',
        group: FieldGroup.essential,
        kind: FieldKind.count,
        sane: FieldRange(4, 12, 4, 12),
        hard: FieldRange(1, 99, 1, 99),
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'waist_ease',
        requestField: 'waistEaseMm',
        label: 'Waist ease',
        tip: 'Extra room added to the waist so the band sits comfortably.',
        group: FieldGroup.advanced,
        sane: FieldRange(0, 3, 0, 8),
        hard: FieldRange(0, 6, 0, 15),
        emptyNote: 'Default 1.6 in',
        defaultMm: 40,
        zeroMeansFormula: true,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'belt_width',
        requestField: 'beltWidthMm',
        label: 'Belt width',
        tip: 'Height of the waist band.',
        group: FieldGroup.advanced,
        sane: FieldRange(1, 4, 2.5, 10),
        hard: FieldRange(0.5, 8, 1, 20),
        emptyNote: 'Default 3 in',
        defaultMm: 75,
        placeholderTip: true,
      ),
    ],
  );

  static final GarmentSpec kameez = GarmentSpec(
    garment: GarmentKind.kameez,
    label: 'Kameez',
    provisional: true,
    provisionalNote:
        'Provisional fields. Kameez is not researched yet: names, tips and '
        'ranges will change.',
    fields: [
      const MeasureFieldSpec(
        key: 'bust_round',
        requestField: 'bustMm',
        label: 'Bust round',
        tip:
            'Tape level round the fullest bust and back, over the bra she '
            'will wear. Snug, not tight.',
        group: FieldGroup.essential,
        sane: FieldRange(28, 46, 71, 117),
        hard: FieldRange(20, 70, 51, 178),
      ),
      const MeasureFieldSpec(
        key: 'waist_round',
        requestField: 'waistMm',
        label: 'Waist round',
        tip:
            'Natural waist: bend sideways, tape in the crease. Do not pull '
            'in.',
        group: FieldGroup.essential,
        sane: _waistSane,
        hard: _waistHard,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'hip_round',
        requestField: 'hipMm',
        label: 'Hip round',
        tip: 'Tape level round the fullest part of the hips.',
        group: FieldGroup.essential,
        sane: _hipSane,
        hard: _hipHard,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'across_back',
        requestField: 'acrossBackMm',
        label: 'Across back',
        tip:
            'Across the back from armpit crease to armpit crease, about 6 in '
            'below the neck.',
        group: FieldGroup.essential,
        sane: FieldRange(11, 17, 28, 43),
        hard: FieldRange(7, 24, 18, 61),
      ),
      const MeasureFieldSpec(
        key: 'kameez_length',
        requestField: 'kameezLengthMm',
        label: 'Kameez length',
        tip:
            'From the shoulder-neck point straight down to where the kameez '
            'should end.',
        group: FieldGroup.essential,
        sane: FieldRange(28, 50, 71, 127),
        hard: FieldRange(14, 70, 36, 178),
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'sleeve_length',
        requestField: 'sleeveLengthMm',
        label: 'Sleeve length',
        tip:
            'From the shoulder tip down the arm, slightly bent, to where the '
            'sleeve should end.',
        group: FieldGroup.essential,
        sane: FieldRange(0, 26, 0, 66),
        hard: FieldRange(0, 30, 0, 76),
      ),
      const MeasureFieldSpec(
        key: 'sleeve_round',
        requestField: 'sleeveRoundMm',
        label: 'Sleeve round',
        tip: 'Round the fullest upper arm, loose enough for two fingers.',
        group: FieldGroup.essential,
        sane: FieldRange(9, 16, 23, 41),
        hard: FieldRange(6, 24, 15, 61),
      ),
      const MeasureFieldSpec(
        key: 'front_neck',
        requestField: 'frontNeckMm',
        label: 'Front neck depth',
        tip:
            'From the shoulder-neck point straight down the front to where '
            'the neckline bottom will be.',
        group: FieldGroup.advanced,
        sane: FieldRange(3, 10, 8, 25),
        hard: FieldRange(1, 14, 2.5, 36),
        emptyNote: 'Formula: bust / 8',
        zeroMeansFormula: true,
      ),
      const MeasureFieldSpec(
        key: 'back_neck',
        requestField: 'backNeckMm',
        label: 'Back neck depth',
        tip:
            'From the shoulder-neck point straight down the back to the '
            'bottom of the back neckline.',
        group: FieldGroup.advanced,
        sane: FieldRange(1, 10, 2.5, 25),
        hard: FieldRange(0.5, 14, 1, 36),
        emptyNote: 'Formula: bust / 12',
        zeroMeansFormula: true,
      ),
      const MeasureFieldSpec(
        key: 'armhole_depth',
        requestField: 'armholeDepthMm',
        label: 'Armhole depth',
        tip: 'From the shoulder-neck point straight down to the underarm.',
        group: FieldGroup.advanced,
        sane: FieldRange(6, 10, 15, 25),
        hard: FieldRange(3, 14, 8, 36),
        emptyNote: 'Formula: from bust',
        zeroMeansFormula: true,
        placeholderTip: true,
      ),
      const MeasureFieldSpec(
        key: 'side_slit',
        requestField: 'slitLengthMm',
        label: 'Side slit',
        tip: 'How high the side seam is left open above the hem.',
        group: FieldGroup.advanced,
        sane: FieldRange(0, 14, 0, 36),
        hard: FieldRange(0, 30, 0, 76),
        emptyNote: 'Formula: from length',
        zeroMeansFormula: true,
        placeholderTip: true,
      ),
    ],
  );
}
