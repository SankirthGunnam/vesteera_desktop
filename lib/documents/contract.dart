// SHARED CONTRACT for the save / recent files / dashboard feature.
//
// Three people build against this file at once. Do NOT change a signature here
// without telling the others; add to it only if you must. Implementations live
// in the other files of lib/documents/ (see each class comment).
import 'package:flutter/foundation.dart' show Listenable;
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart' show StyleGarment;
import 'package:vesteera_desktop/styles/style_selection.dart';

/// One customer's saved work: their measurements and, once they have drafted
/// and adjusted the pattern, the panels as edited. Stored as a `.vesteera`
/// JSON file the tailor can keep, copy and reopen.
///
/// Implemented in `measurement_document.dart`.
class MeasurementDocument {
  const MeasurementDocument({
    required this.customerName,
    required this.request,
    required this.createdAt,
    required this.updatedAt,
    this.inches = false,
    this.notes = '',
    this.panels,
    this.customerId = '',
    this.phone = '',
    this.style,
    this.styleMeasurements = const {},
  });

  /// Stable, automatically generated id shared by all of one customer's files
  /// (see `newCustomerId()` in lib/studio/ids.dart). Empty only for files saved
  /// before ids existed; whoever saves such a document assigns one.
  final String customerId;

  /// The customer's phone number exactly as typed (may be empty).
  final String phone;

  /// Who the measurements are for. May be empty; the UI shows "Untitled".
  final String customerName;

  /// Free-text notes (fabric, fit preferences...).
  final String notes;

  /// All measurements, in millimetres. Includes the garment kind.
  final DraftRequest request;

  /// Whether the tailor prefers to see and type inches.
  final bool inches;

  /// The panels as last edited in the studio. `null` until the pattern has been
  /// drafted and saved from the studio; then reopening resumes exactly there.
  final List<PanelInput>? panels;

  /// The style choices (neck, sleeve, construction...) saved with this
  /// garment. `null` when none were made; written to the file only then.
  final StyleSelection? style;

  /// Millimetres the style asked for that the drafter has no request field
  /// for (neck round, cut-out size...), by catalogue key. Saved with [style].
  final Map<String, double> styleMeasurements;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// "Saree blouse", "Lehenga", "Petticoat" or "Kameez".
  String get garmentLabel => _garmentLabel(request.garment);

  MeasurementDocument copyWith({
    String? customerName,
    String? notes,
    DraftRequest? request,
    bool? inches,
    List<PanelInput>? panels,
    bool clearPanels = false,
    DateTime? updatedAt,
    String? customerId,
    String? phone,
    StyleSelection? style,
    bool clearStyle = false,
    Map<String, double>? styleMeasurements,
  }) => MeasurementDocument(
    customerId: customerId ?? this.customerId,
    phone: phone ?? this.phone,
    customerName: customerName ?? this.customerName,
    notes: notes ?? this.notes,
    request: request ?? this.request,
    inches: inches ?? this.inches,
    panels: clearPanels ? null : (panels ?? this.panels),
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    style: clearStyle ? null : (style ?? this.style),
    styleMeasurements: clearStyle
        ? const {}
        : (styleMeasurements ?? this.styleMeasurements),
  );

  /// Versioned (`"version": 1`) so later versions can still read old files.
  Map<String, dynamic> toJson() {
    final r = request;
    return {
      'version': _formatVersion,
      'customerId': customerId,
      'phone': phone,
      'customerName': customerName,
      'notes': notes,
      'inches': inches,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'garment': r.garment.name,
      'bustMm': r.bustMm,
      'waistMm': r.waistMm,
      'hipMm': r.hipMm,
      'shoulderMm': r.shoulderMm,
      'blouseLengthMm': r.blouseLengthMm,
      'bustLevelMm': r.bustLevelMm,
      'sleeveLengthMm': r.sleeveLengthMm,
      'sleeveRoundMm': r.sleeveRoundMm,
      'frontNeckMm': r.frontNeckMm,
      'backNeckMm': r.backNeckMm,
      'armholeDepthMm': r.armholeDepthMm,
      'skirtLengthMm': r.skirtLengthMm,
      'kaliCount': r.kaliCount,
      'gheraMm': r.gheraMm,
      'waistEaseMm': r.waistEaseMm,
      'panelCount': r.panelCount,
      'beltWidthMm': r.beltWidthMm,
      'kameezLengthMm': r.kameezLengthMm,
      'acrossBackMm': r.acrossBackMm,
      'slitLengthMm': r.slitLengthMm,
      if (r.armholeRoundMm != null) 'armholeRoundMm': r.armholeRoundMm,
      if (r.upperChestMm != null) 'upperChestMm': r.upperChestMm,
      if (r.frontLengthMm != null) 'frontLengthMm': r.frontLengthMm,
      if (r.apexDistanceMm != null) 'apexDistanceMm': r.apexDistanceMm,
      if (r.elbowRoundMm != null) 'elbowRoundMm': r.elbowRoundMm,
      if (r.sleeveEndRoundMm != null) 'sleeveEndRoundMm': r.sleeveEndRoundMm,
      if (r.underbustMm != null) 'underbustMm': r.underbustMm,
      if (panels != null) 'panels': [for (final p in panels!) _panelToJson(p)],
      if (style != null && (!style!.isEmpty || styleMeasurements.isNotEmpty))
        'style': {
          ...style!.toJson(),
          if (styleMeasurements.isNotEmpty) 'measurements': styleMeasurements,
        },
    };
  }

  /// Throws [FormatException] with a plain-language message for a file that is
  /// not a Vesteera document, is damaged, or is from a newer version.
  factory MeasurementDocument.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version == null) {
      throw const FormatException('This is not a Vesteera file');
    }
    if (version is! int) {
      throw const FormatException('This is not a Vesteera file');
    }
    if (version > _formatVersion) {
      throw const FormatException(
        'This file was made by a newer version of Vesteera',
      );
    }
    if (version < 1) {
      throw const FormatException('This is not a Vesteera file');
    }
    final r = _Reader(json, '');
    final garmentName = r.string('garment');
    final garment = GarmentKind.values
        .where((g) => g.name == garmentName)
        .firstOrNull;
    if (garment == null) {
      throw FormatException(
        'This file is damaged: unknown garment "$garmentName"',
      );
    }
    final request = DraftRequest(
      garment: garment,
      bustMm: r.mm('bustMm'),
      waistMm: r.mm('waistMm'),
      hipMm: r.mm('hipMm'),
      shoulderMm: r.mm('shoulderMm'),
      blouseLengthMm: r.mm('blouseLengthMm'),
      bustLevelMm: r.mm('bustLevelMm'),
      sleeveLengthMm: r.mm('sleeveLengthMm'),
      sleeveRoundMm: r.mm('sleeveRoundMm'),
      frontNeckMm: r.mm('frontNeckMm'),
      backNeckMm: r.mm('backNeckMm'),
      armholeDepthMm: r.mm('armholeDepthMm'),
      skirtLengthMm: r.mm('skirtLengthMm'),
      kaliCount: r.count('kaliCount'),
      gheraMm: r.mm('gheraMm'),
      waistEaseMm: r.mm('waistEaseMm'),
      panelCount: r.count('panelCount'),
      beltWidthMm: r.mm('beltWidthMm'),
      kameezLengthMm: r.mm('kameezLengthMm'),
      acrossBackMm: r.mm('acrossBackMm'),
      slitLengthMm: r.mm('slitLengthMm'),
      armholeRoundMm: r.optionalMm('armholeRoundMm'),
      upperChestMm: r.optionalMm('upperChestMm'),
      frontLengthMm: r.optionalMm('frontLengthMm'),
      apexDistanceMm: r.optionalMm('apexDistanceMm'),
      elbowRoundMm: r.optionalMm('elbowRoundMm'),
      sleeveEndRoundMm: r.optionalMm('sleeveEndRoundMm'),
      underbustMm: r.optionalMm('underbustMm'),
    );
    final rawPanels = json['panels'];
    List<PanelInput>? panels;
    if (rawPanels != null) {
      if (rawPanels is! List) {
        throw const FormatException(
          'This file is damaged: "panels" is not a list',
        );
      }
      panels = [
        for (var i = 0; i < rawPanels.length; i++)
          _panelFromJson(rawPanels[i], 'panels[$i]'),
      ];
    }
    return MeasurementDocument(
      customerId: r.optionalString('customerId'),
      phone: r.optionalString('phone'),
      customerName: r.string('customerName'),
      notes: r.string('notes'),
      inches: r.boolean('inches'),
      request: request,
      panels: panels,
      style: _styleFromJson(json['style'], garment),
      styleMeasurements: _styleMeasurementsFromJson(json['style']),
      createdAt: r.date('createdAt'),
      updatedAt: r.date('updatedAt'),
    );
  }
}

const int _formatVersion = 1;

/// Tolerant: anything unreadable (or for another garment) is simply no style.
StyleSelection? _styleFromJson(Object? raw, GarmentKind garment) {
  try {
    final s = StyleSelection.fromJson(raw);
    if (s == null) return null;
    return s.garment == StyleGarment.of(garment) ? s : null;
  } catch (_) {
    return null;
  }
}

Map<String, double> _styleMeasurementsFromJson(Object? raw) {
  if (raw is! Map) return const {};
  final m = raw['measurements'];
  if (m is! Map) return const {};
  return {
    for (final e in m.entries)
      if (e.value is num && (e.value as num) > 0)
        '${e.key}': (e.value as num).toDouble(),
  };
}

String _garmentLabel(GarmentKind kind) => switch (kind) {
  GarmentKind.sareeBlouse => 'Saree blouse',
  GarmentKind.lehenga => 'Lehenga',
  GarmentKind.petticoat => 'Petticoat',
  GarmentKind.kameez => 'Kameez',
};

FormatException _damaged(String what) =>
    FormatException('This file is damaged: $what');

Map<String, dynamic> _pointToJson(Point2 p) => {'x': p.x, 'y': p.y};

Map<String, dynamic> _panelToJson(PanelInput p) => {
  'id': p.id,
  'name': p.name,
  'stitchLine': [for (final pt in p.stitchLine) _pointToJson(pt)],
  'seamAllowanceMm': p.seamAllowanceMm,
  'notches': [
    for (final n in p.notches) {'t': n.t, 'id': n.id},
  ],
  if (p.grainline != null)
    'grainline': {
      'start': _pointToJson(p.grainline!.start),
      'end': _pointToJson(p.grainline!.end),
    },
  if (p.foldLine != null)
    'foldLine': [for (final pt in p.foldLine!) _pointToJson(pt)],
  if (p.label != null) 'label': p.label,
  'cutCount': p.cutCount,
  'mirror': p.mirror,
};

PanelInput _panelFromJson(Object? raw, String where) {
  if (raw is! Map) throw _damaged('$where is not an object');
  final r = _Reader(Map<String, dynamic>.from(raw), '$where.');
  final grain = r.obj('grainline');
  final fold = r.list('foldLine', optional: true);
  final label = r.map.containsKey('label') && r.map['label'] != null
      ? r.string('label')
      : null;
  return PanelInput(
    id: r.string('id'),
    name: r.string('name'),
    stitchLine: _points(r.list('stitchLine')!, '$where.stitchLine'),
    seamAllowanceMm: r.mm('seamAllowanceMm'),
    notches: [
      for (final n in r.list('notches')!)
        () {
          if (n is! Map) throw _damaged('$where.notches has a bad entry');
          final nr = _Reader(Map<String, dynamic>.from(n), '$where.notch.');
          return Notch(t: nr.finite('t'), id: nr.string('id'));
        }(),
    ],
    grainline: grain == null
        ? null
        : GrainLine(
            start: _point(grain['start'], '$where.grainline.start'),
            end: _point(grain['end'], '$where.grainline.end'),
          ),
    foldLine: fold == null ? null : _points(fold, '$where.foldLine'),
    label: label,
    cutCount: r.count('cutCount'),
    mirror: r.boolean('mirror'),
  );
}

List<Point2> _points(List raw, String where) => [
  for (final p in raw) _point(p, where),
];

Point2 _point(Object? raw, String where) {
  if (raw is! Map) throw _damaged('$where is not a point');
  final r = _Reader(Map<String, dynamic>.from(raw), '$where.');
  return Point2(x: r.finite('x'), y: r.finite('y'));
}

/// Typed, error-friendly access to one JSON object.
class _Reader {
  _Reader(this.map, this.prefix);

  final Map<String, dynamic> map;
  final String prefix;

  Never _bad(String key, String why) => throw _damaged('"$prefix$key" $why');

  String string(String key) {
    final v = map[key];
    if (v is! String) _bad(key, v == null ? 'is missing' : 'is not text');
    return v;
  }

  /// Text that older files do not have: '' when absent.
  String optionalString(String key) {
    final v = map[key];
    if (v == null) return '';
    if (v is! String) _bad(key, 'is not text');
    return v;
  }

  bool boolean(String key) {
    final v = map[key];
    if (v is! bool) _bad(key, v == null ? 'is missing' : 'is not true/false');
    return v;
  }

  double finite(String key) {
    final v = map[key];
    if (v is! num) _bad(key, v == null ? 'is missing' : 'is not a number');
    final d = v.toDouble();
    if (!d.isFinite) _bad(key, 'is not a valid number');
    return d;
  }

  /// A non-negative length in millimetres.
  double mm(String key) {
    final d = finite(key);
    if (d < 0) _bad(key, 'is negative');
    return d;
  }

  /// A length that older files do not have: `null` when absent.
  double? optionalMm(String key) => map[key] == null ? null : mm(key);

  int count(String key) {
    final v = map[key];
    if (v is! int) {
      _bad(key, v == null ? 'is missing' : 'is not a whole number');
    }
    if (v < 0) _bad(key, 'is negative');
    return v;
  }

  DateTime date(String key) {
    final v = map[key];
    if (v is! String) _bad(key, v == null ? 'is missing' : 'is not a date');
    final d = DateTime.tryParse(v);
    if (d == null) _bad(key, 'is not a valid date');
    return d.toUtc();
  }

  /// A nested object; `null` when absent.
  Map<String, dynamic>? obj(String key) {
    final v = map[key];
    if (v == null) return null;
    if (v is! Map) _bad(key, 'is not an object');
    return Map<String, dynamic>.from(v);
  }

  List? list(String key, {bool optional = false}) {
    final v = map[key];
    if (v == null && optional) return null;
    if (v is! List) _bad(key, v == null ? 'is missing' : 'is not a list');
    return v;
  }
}

/// A document that has been written to disk.
class SavedDocument {
  const SavedDocument({required this.path, required this.document});

  final String path;
  final MeasurementDocument document;
}

/// Reads and writes `.vesteera` files, with the system open/save dialogs.
///
/// Implemented in `document_service.dart`. Writes must be atomic (write a temp
/// file, then rename) so a crash never leaves a half-written customer file.
abstract interface class DocumentService {
  /// Writes [document] to [path].
  Future<void> write(String path, MeasurementDocument document);

  /// Reads a document. Throws [FormatException] (bad content) or
  /// [FileSystemException] (missing / unreadable) with a message fit to show.
  Future<MeasurementDocument> read(String path);

  /// Shows the "Save as" dialog, writes, and returns where. `null` = cancelled.
  Future<SavedDocument?> saveAs(
    MeasurementDocument document, {
    String? suggestedName,
    String? initialDirectory,
  });

  /// Shows the "Open" dialog and reads the chosen file. `null` = cancelled.
  Future<SavedDocument?> openWithDialog();
}

/// One row of the recent list.
class RecentEntry {
  const RecentEntry({
    required this.path,
    required this.customerName,
    required this.garmentLabel,
    required this.savedAt,
  });

  final String path;
  final String customerName;
  final String garmentLabel;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
    'path': path,
    'customerName': customerName,
    'garmentLabel': garmentLabel,
    'savedAt': savedAt.toUtc().toIso8601String(),
  };

  /// Throws [FormatException] when a field is missing or the wrong type.
  factory RecentEntry.fromJson(Map<String, dynamic> json) {
    final r = _Reader(json, '');
    return RecentEntry(
      path: r.string('path'),
      customerName: r.string('customerName'),
      garmentLabel: r.string('garmentLabel'),
      savedAt: r.date('savedAt'),
    );
  }
}

/// The most recently saved or opened files, newest first, remembered between
/// launches. Implemented in `recent_files.dart`.
///
/// Rules: at most [maxEntries]; adding an existing path moves it to the top and
/// refreshes its details; [load] drops entries whose file no longer exists;
/// a damaged store file yields an empty list, never an error.
abstract interface class RecentFiles implements Listenable {
  static const int maxEntries = 12;

  List<RecentEntry> get entries;

  /// Records that [saved] was just saved or opened.
  Future<void> record(SavedDocument saved);

  /// Forgets one entry (does not delete the file).
  Future<void> forget(String path);

  /// Removes entries whose files are gone. Returns how many were removed.
  Future<int> pruneMissing();
}
