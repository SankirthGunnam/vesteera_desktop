// ignore_for_file: prefer_initializing_formals
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/measure/garment_spec.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart' as cat;
import 'package:vesteera_desktop/styles/style_catalogue.dart'
    show StyleCatalogue, StyleGarment, StylePreset;
import 'package:vesteera_desktop/styles/style_extras.dart';
import 'package:vesteera_desktop/styles/style_search.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';

/// Where a field's number came from.
enum FieldSource {
  /// Nothing yet.
  empty,

  /// The tailor typed it (or confirmed a size value with Enter). Counted.
  typed,

  /// A starting value from the size picker. Used for drafting, not counted
  /// as measured until typed or confirmed.
  fromSize,
}

class FieldValue {
  const FieldValue(this.mm, this.source);
  static const empty = FieldValue(null, FieldSource.empty);

  /// Millimetres (a plain number for count fields).
  final double? mm;
  final FieldSource source;

  bool get isEmpty => mm == null;
}

enum IssueSeverity { warning, error }

/// A problem with one field. Warnings never block; errors block Get pattern.
class FieldIssue {
  const FieldIssue(this.severity, this.message);
  final IssueSeverity severity;
  final String message;

  bool get isError => severity == IssueSeverity.error;
}

/// A failure reported by the drafting core, mapped to a field when possible.
class CoreError {
  const CoreError(this.message, this.fieldKey);
  final String message;
  final String? fieldKey;
}

/// Copy of the form's numbers for "Clear measurements" -> Undo.
class FormSnapshot {
  const FormSnapshot._(this._garment, this._values, this._size);
  final GarmentKind _garment;
  final Map<String, FieldValue> _values;
  final num? _size;
}

/// A measurement the chosen style asks for.
class StyleExtraField {
  const StyleExtraField({
    required this.need,
    required this.spec,
    required this.isNew,
  });

  final StyleMeasureNeed need;

  /// The field as the form shows it (the garment's own, or a plain optional
  /// one made for the style).
  final MeasureFieldSpec spec;

  /// True when the garment's form had no such field and one was added.
  final bool isNew;

  String get key => spec.key;

  /// Already asked for on the main list (so the style does not add it).
  bool get alreadyEssential => !isNew && spec.isEssential;

  /// Was under More measurements and is moved up.
  bool get movedUp => !isNew && !spec.isEssential;

  /// "for Half katori".
  String get forLabel => 'for ${need.forOptions.join(', ')}';
}

/// What a named style (or an undo) did, for the banner under the grid.
class StyleChange {
  const StyleChange({
    required this.title,
    required this.before,
    required this.set,
    required this.notSet,
    this.presetId,
  });

  final String title;

  /// Every choice before the change, for Undo.
  final Map<String, String> before;

  /// axis id -> option id the change set.
  final Map<String, String> set;

  /// Options of the named style that could not be chosen (coming soon).
  final List<cat.StyleOption> notSet;
  final String? presetId;
}

/// The guided measurement form's state: pure Dart, no widgets.
///
/// Values are stored in millimetres with a [FieldSource]; units are only a
/// display setting. Each garment keeps its own values while you switch tabs.
class MeasureFormState extends ChangeNotifier {
  MeasureFormState({
    GarmentKind garment = GarmentKind.sareeBlouse,
    bool inches = true,
  }) : _garment = garment,
       _inches = inches;

  /// Builds the form from a saved or drafted request. Every non-zero value
  /// reopens as `typed`. When [sample] is given (a draft that was seeded with
  /// the engine's sample numbers) values equal to the sample are treated as
  /// not yet measured, so a new customer's form starts blank.
  factory MeasureFormState.fromRequest(
    DraftRequest request, {
    bool inches = true,
    DraftRequest? sample,
  }) {
    final form = MeasureFormState(garment: request.garment, inches: inches);
    final spec = GarmentSpec.of(request.garment);
    final map = _toMap(request);
    final sampleMap = sample == null ? null : _toMap(sample);
    final values = form._valuesFor(request.garment);
    for (final f in spec.fields) {
      final v = map[f.requestField];
      if (v == null) continue;
      final isSample = sampleMap != null && sampleMap[f.requestField] == v;
      final zeroIsReal = v == 0 && f.defaultMm != null;
      if (isSample || (v == 0 && !zeroIsReal) || v < 0) continue;
      values[f.key] = FieldValue(v, FieldSource.typed);
    }
    form._passthrough[request.garment] = sample != null
        ? _blankRequest(request.garment)
        : request;
    return form;
  }

  factory MeasureFormState.fromDocument(
    MeasurementDocument document, {
    DraftRequest? sample,
  }) {
    final form = MeasureFormState.fromRequest(
      document.request,
      inches: document.inches,
      sample: sample,
    );
    final style = document.style;
    if (style != null) {
      form._selection[document.request.garment] = StyleSelection(
        style.garment,
        style.choices,
      );
      final values = form._valuesFor(document.request.garment);
      for (final x in form.styleExtras) {
        final mm = document.styleMeasurements[x.need.catalogueKey];
        if (x.isNew && mm != null) {
          values[x.key] = FieldValue(mm, FieldSource.typed);
        }
      }
    }
    return form;
  }

  // ---- state ----

  GarmentKind _garment;
  bool _inches;
  bool _advancedOpen = false;
  final Map<GarmentKind, Map<String, FieldValue>> _values = {};
  final Map<GarmentKind, DraftRequest> _passthrough = {};
  final Map<GarmentKind, StyleSelection> _selection = {};
  final Map<GarmentKind, StyleChange> _lastChange = {};
  final Map<GarmentKind, String> _appliedPreset = {};
  final Map<GarmentKind, num?> _size = {};
  final Set<String> _badText = {};
  CoreError? _coreError;

  Map<String, FieldValue> _valuesFor(GarmentKind g) =>
      _values.putIfAbsent(g, () => {});

  GarmentKind get garment => _garment;
  GarmentSpec get spec => GarmentSpec.of(_garment);
  bool get inches => _inches;
  bool get advancedOpen => _advancedOpen;

  /// The size picked on the size tape, if any.
  num? get selectedSize => _size[_garment];

  CoreError? get coreError => _coreError;

  void setGarment(GarmentKind garment) {
    if (garment == _garment) return;
    _garment = garment;
    _badText.clear();
    _coreError = null;
    notifyListeners();
  }

  void setInches(bool value) {
    if (value == _inches) return;
    _inches = value;
    notifyListeners();
  }

  void setAdvancedOpen(bool value) {
    if (value == _advancedOpen) return;
    _advancedOpen = value;
    notifyListeners();
  }

  // ---- values ----

  FieldValue valueOf(String key) =>
      _valuesFor(_garment)[key] ?? FieldValue.empty;

  double? mmOf(String key) => valueOf(key).mm;

  FieldSource sourceOf(String key) => valueOf(key).source;

  void _set(String key, FieldValue value) {
    final values = _valuesFor(_garment);
    if (value.isEmpty) {
      values.remove(key);
    } else {
      values[key] = value;
    }
    _coreError = null;
  }

  /// The tailor typed [mm] (null clears the field).
  void setTyped(String key, double? mm) {
    _badText.remove(key);
    _set(
      key,
      mm == null ? FieldValue.empty : FieldValue(mm, FieldSource.typed),
    );
    notifyListeners();
  }

  /// The tailor typed [text] in the current unit. Blank clears the field; text
  /// that is not a number marks the field as an error.
  void setText(String key, String text) {
    final f = fieldSpec(key);
    if (f == null) return;
    if (text.trim().isEmpty) {
      setTyped(key, null);
      return;
    }
    final parsed = parseLength(text);
    if (parsed == null || parsed < 0) {
      _set(key, FieldValue.empty);
      _badText.add(key);
      notifyListeners();
      return;
    }
    if (f.isCount) {
      setTyped(key, parsed.roundToDouble());
    } else {
      setTyped(key, _inches ? parsed * mmPerInch : parsed * 10);
    }
  }

  /// Enter on a "from Size" value: it is now the tailor's measurement.
  void confirm(String key) {
    final v = valueOf(key);
    if (v.source != FieldSource.fromSize) return;
    _set(key, FieldValue(v.mm, FieldSource.typed));
    notifyListeners();
  }

  /// Up (+1) / Down (-1): a quarter inch, or half a cm. From empty it starts
  /// at the middle of the usual range.
  void nudge(String key, int direction) {
    final f = fieldSpec(key);
    if (f == null) return;
    final current = mmOf(key);
    double next;
    if (f.isCount) {
      next = current == null
          ? ((f.sane.minIn + f.sane.maxIn) / 2).roundToDouble()
          : math.max(1, current + direction);
    } else {
      final unit = _inches ? mmPerInch / 4 : 5.0;
      if (current == null) {
        next = (f.sane.midpointMm() / unit).round() * unit;
      } else {
        final steps = current / unit;
        final snapped = direction > 0
            ? (steps + 1e-6).floor() + 1
            : (steps - 1e-6).ceil() - 1;
        next = math.max(0, snapped * unit).toDouble();
      }
    }
    setTyped(key, next);
  }

  // ---- display ----

  /// A length in the current unit: inches to one decimal (two when it lands
  /// on a quarter inch), cm to one decimal. Counts are whole numbers.
  String formatMm(double mm, {String? key}) {
    if (key != null && (fieldSpec(key)?.isCount ?? false)) {
      return mm.round().toString();
    }
    if (!_inches) return (mm / 10).toStringAsFixed(1);
    final v = mm / mmPerInch;
    final quarter = (v * 4).round() / 4;
    final onQuarter = (v - quarter).abs() < 0.005;
    final oneDecimal = (quarter * 10 - (quarter * 10).round()).abs() < 1e-9;
    if (onQuarter && !oneDecimal) return quarter.toStringAsFixed(2);
    return v.toStringAsFixed(1);
  }

  /// The text of a field, '' when empty.
  String textOf(String key) {
    final mm = mmOf(key);
    return mm == null ? '' : formatMm(mm, key: key);
  }

  /// "= 914 mm", or null when empty or a count.
  String? echoOf(String key) {
    final f = fieldSpec(key);
    final mm = mmOf(key);
    if (f == null || f.isCount || mm == null) return null;
    return '= ${mm.round()} mm';
  }

  String get unitLabel => _inches ? 'in' : 'cm';

  /// The field's tip with any inch numbers converted to the current unit.
  String tipFor(MeasureFieldSpec f) => convertInchesInText(f.tip, _inches);

  String emptyNoteFor(MeasureFieldSpec f) =>
      convertInchesInText(f.emptyNote ?? '', _inches);

  /// "usual 14-20 in" in the current unit (counts: "usual 6-24").
  String usualFor(MeasureFieldSpec f) => f.isCount
      ? 'usual ${f.sane.minIn.round()}-${f.sane.maxIn.round()}'
      : 'usual ${f.sane.describe(inches: _inches)}';

  /// The style default shown on an empty neck depth field, e.g. "5.0 in".
  String? styleDefaultFor(MeasureFieldSpec f) {
    for (final axis in spec.styleAxes) {
      if (axis.depthFieldKey != f.key) continue;
      final depth = axis.optionById(styleIds[axis.id]).depthMm;
      if (depth == null) return null;
      return '${formatMm(depth)} $unitLabel';
    }
    return null;
  }

  // ---- validation ----

  FieldIssue? issueOf(String key) {
    final f = fieldSpec(key);
    if (f == null) return null;
    if (_badText.contains(key)) {
      return const FieldIssue(
        IssueSeverity.error,
        'Numbers only, like 36 or 36.5.',
      );
    }
    final mm = mmOf(key);
    final core = _coreError;
    if (core != null && core.fieldKey == key) {
      return FieldIssue(IssueSeverity.error, core.message);
    }
    if (mm == null) return null;
    if (f.isCount) {
      if (mm < f.hard.minIn || mm > f.hard.maxIn) {
        return FieldIssue(
          IssueSeverity.error,
          'Use a whole number from ${f.hard.minIn.round()} to '
          '${f.hard.maxIn.round()}.',
        );
      }
      if (mm < f.sane.minIn || mm > f.sane.maxIn) {
        return FieldIssue(
          IssueSeverity.warning,
          'Unusual. Usual ${f.sane.minIn.round()}-${f.sane.maxIn.round()}.',
        );
      }
      return null;
    }
    if (!(f.zeroMeansFormula && mm == 0) && !f.hard.containsMm(mm)) {
      return FieldIssue(
        IssueSeverity.error,
        'That cannot be right (${f.hard.describe(inches: _inches)}).',
      );
    }
    final cross = _crossIssue(key, mm);
    if (cross != null) return cross;
    if (!(f.zeroMeansFormula && mm == 0) && !f.sane.containsMm(mm)) {
      return FieldIssue(
        IssueSeverity.warning,
        'Unusual. Usual ${f.sane.describe(inches: _inches)}.',
      );
    }
    return null;
  }

  /// Cross-field sanity from docs/domain/measurements.md. Warnings, except a
  /// neck cut deeper than the bust point which is an error.
  FieldIssue? _crossIssue(String key, double mm) {
    if (_garment != GarmentKind.sareeBlouse) return null;
    double? v(String k) => mmOf(k);
    final bust = v('bust_round');
    final apex = v('shoulder_to_apex');
    String inch(double x) => '${formatMm(x)} $unitLabel';
    const warn = IssueSeverity.warning;
    switch (key) {
      case 'upper_chest':
        if (bust != null) {
          final diff = (bust - mm) / mmPerInch;
          if (diff < 0 || diff > 4) {
            return FieldIssue(
              warn,
              'Usually ${_inches ? '0-4 in' : '0-10 cm'} less than bust.',
            );
          }
        }
      case 'waist_round':
        if (bust != null) {
          final diff = (bust - mm) / mmPerInch;
          if (diff < -1 || diff > 12) {
            return const FieldIssue(
              warn,
              'Looks off next to the bust. Check both.',
            );
          }
        }
      case 'shoulder':
        if (bust != null) {
          final ratio = mm / bust;
          if (ratio < 0.30 || ratio > 0.45) {
            return const FieldIssue(
              warn,
              'Looks off for this bust. Check the shoulder.',
            );
          }
        }
      case 'armhole_round':
        if (bust != null) {
          final ratio = mm / bust;
          if (ratio < 0.38 || ratio > 0.56) {
            return const FieldIssue(
              warn,
              'Looks off for this bust. Check the armhole.',
            );
          }
        }
      case 'sleeve_round':
        final armhole = v('armhole_round');
        if (armhole != null && mm > 0.8 * armhole) {
          return const FieldIssue(
            warn,
            'Close to the armhole round. Check both.',
          );
        }
      case 'sleeve_length':
        if (mm / mmPerInch > 12 && v('elbow_round') == null) {
          return const FieldIssue(
            warn,
            'Long sleeve: add Elbow round under More measurements.',
          );
        }
      case 'front_neck':
        if (apex != null) {
          if (mm >= apex) {
            return FieldIssue(
              IssueSeverity.error,
              'Deeper than the bust point (apex ${inch(apex)}).',
            );
          }
          if (mm >= apex - 2 * mmPerInch) {
            return FieldIssue(
              warn,
              'Near the bust point (apex ${inch(apex)}).',
            );
          }
        }
      case 'blouse_length':
        final armhole = v('armhole_round');
        final depth = armhole != null
            ? armhole * 0.4
            : (bust != null ? bust / 6 + 12.7 : null);
        if (depth != null && mm < depth + 3 * mmPerInch) {
          return const FieldIssue(warn, 'Short for this armhole. Check it.');
        }
      case 'front_length':
        final back = v('blouse_length');
        if (back != null && mm < back) {
          return const FieldIssue(
            warn,
            'Front is usually longer than the back.',
          );
        }
      case 'apex_to_apex':
        if (bust != null && mm > bust / 4) {
          return const FieldIssue(warn, 'Wide for this bust. Check it.');
        }
    }
    return null;
  }

  /// Keys with a hard error, in field order.
  List<String> get errorKeys => [
    for (final f in allFields)
      if (issueOf(f.key)?.isError ?? false) f.key,
  ];

  // ---- progress ----

  int get essentialCount => spec.essentialCount;

  bool _counts(MeasureFieldSpec f) =>
      valueOf(f.key).source == FieldSource.typed &&
      !(issueOf(f.key)?.isError ?? false);

  /// Measured essentials plus measured fields the style added.
  int get progress =>
      spec.essentials.where(_counts).length +
      [for (final x in addedByStyle) x.spec].where(_counts).length;

  /// Everything the bar counts: the essentials and the fields the style added.
  int get totalCount => essentialCount + addedByStyle.length;

  /// Typed essentials of any garment tab (for the tab counts).
  int typedCount(GarmentKind g) =>
      GarmentSpec.of(g).essentials
          .where((f) => _valuesFor(g)[f.key]?.source == FieldSource.typed)
          .length;

  /// Essentials not yet measured: empty, still from a size, or in error.
  List<MeasureFieldSpec> get missingEssentials => [
    for (final f in spec.essentials)
      if (!_counts(f) && !(issueOf(f.key)?.isError ?? false)) f,
  ];

  /// Essentials whose value is in error.
  List<MeasureFieldSpec> get errorFields => [
    for (final f in allFields)
      if (issueOf(f.key)?.isError ?? false) f,
  ];

  /// Whether Get pattern may run: every essential measured, nothing in error.
  bool get canDraft => missingEssentials.isEmpty && errorFields.isEmpty;

  /// Optional fields that have a value (the ones the style moved up are
  /// counted with the style, not here).
  List<MeasureFieldSpec> get addedAdvanced => [
    for (final f in spec.advanced)
      if (!valueOf(f.key).isEmpty && !_isExtraKey(f.key)) f,
  ];

  int get fromSizeCount => spec.fields
      .where((f) => valueOf(f.key).source == FieldSource.fromSize)
      .length;

  // ---- size picker ----

  /// Fills starting values for [size], replacing earlier size values but never
  /// a typed one. Armhole round and neck depths are never in the chart.
  void applySize(num size) {
    final chart = spec.sizeValues(size);
    if (chart == null) return;
    _removeSizeValues();
    final values = _valuesFor(_garment);
    for (final entry in chart.entries) {
      final f = spec.field(entry.key);
      if (f == null) continue;
      if (!f.isEssential && !_advancedOpen) continue;
      if (values[entry.key]?.source == FieldSource.typed) continue;
      values[entry.key] = FieldValue(entry.value, FieldSource.fromSize);
    }
    _size[_garment] = size;
    _coreError = null;
    notifyListeners();
  }

  /// Removes the starting values; typed ones stay.
  void removeSize() {
    _removeSizeValues();
    _size[_garment] = null;
    _coreError = null;
    notifyListeners();
  }

  void _removeSizeValues() {
    _valuesFor(_garment)
        .removeWhere((_, v) => v.source == FieldSource.fromSize);
  }

  // ---- style ----

  /// This garment's catalogue choices (empty until something is chosen).
  StyleSelection get selection => _selection.putIfAbsent(
    _garment,
    () => StyleSelection(StyleGarment.of(_garment)),
  );

  /// Chosen option id per axis, in catalogue ids: what the plate draws.
  Map<String, String> get styleIds => selection.choices;

  /// The selection for the saved file, or null when nothing was chosen.
  StyleSelection? get styleForDocument => selection.isEmpty
      ? null
      : StyleSelection(selection.garment, selection.choices);

  /// Style numbers that have no request field, by catalogue key, millimetres.
  Map<String, double> get styleMeasurements {
    final out = <String, double>{};
    for (final x in styleExtras) {
      final mm = mmOf(x.key);
      if (x.isNew && mm != null) out[x.need.catalogueKey] = mm;
    }
    return out;
  }

  /// Chooses [optionId] for [axisId]. Options not drafted yet are ignored.
  void setStyle(String axisId, String optionId) {
    final before = selection.optionIdFor(axisId);
    selection.set(axisId, optionId);
    if (selection.optionIdFor(axisId) == before) return;
    _lastChange.remove(_garment);
    _appliedPreset.remove(_garment);
    _coreError = null;
    notifyListeners();
  }

  /// Removes one axis choice (back to the default).
  void clearStyleAxis(String axisId) {
    if (selection.optionIdFor(axisId) == null) return;
    selection.clear(axisId);
    _lastChange.remove(_garment);
    _appliedPreset.remove(_garment);
    notifyListeners();
  }

  /// Applies a named style and remembers how to undo it.
  StyleChange applyPreset(StylePreset preset) {
    final before = selection.choices;
    final skipped = selection.apply(preset);
    final change = StyleChange(
      title: preset.label,
      before: before,
      set: {
        for (final e in preset.choices.entries)
          if (selection.optionIdFor(e.key) == e.value) e.key: e.value,
      },
      notSet: skipped,
      presetId: preset.id,
    );
    _lastChange[_garment] = change;
    _appliedPreset[_garment] = preset.id;
    notifyListeners();
    return change;
  }

  /// The last named style applied to this garment, for the banner and Undo.
  StyleChange? get lastStyleChange => _lastChange[_garment];

  bool get canUndoStyle => _lastChange[_garment] != null;

  void undoStyleChange() {
    final change = _lastChange[_garment];
    if (change == null) return;
    selection.clear();
    for (final e in change.before.entries) {
      selection.set(e.key, e.value);
    }
    _lastChange.remove(_garment);
    _appliedPreset.remove(_garment);
    notifyListeners();
  }

  void dismissStyleChange() {
    if (_lastChange.remove(_garment) != null) notifyListeners();
  }

  /// Replaces the whole selection (a style picked on the Styles page).
  void setSelection(StyleSelection value) {
    if (value.garment != StyleGarment.of(_garment)) return;
    selection.clear();
    for (final e in value.choices.entries) {
      selection.set(e.key, e.value);
    }
    _lastChange.remove(_garment);
    notifyListeners();
  }

  /// "default", the named style, or "3 changed".
  String get styleSummary {
    if (selection.isEmpty) return 'default';
    final id = _appliedPreset[_garment];
    final p = id == null
        ? null
        : StyleCatalogue.instance.forGarment(selection.garment).preset(id);
    if (p != null && _presetStillHolds(p)) return p.label;
    final named = activePreset(selection);
    if (named != null) return named.label;
    return '${selection.choices.length} changed';
  }

  bool _presetStillHolds(StylePreset p) {
    final c = StyleCatalogue.instance;
    for (final e in p.choices.entries) {
      final o = c.option(p.garment, e.key, e.value);
      if (o == null || !o.selectable) continue;
      if (selection.optionIdFor(e.key) != e.value) return false;
    }
    return true;
  }

  /// "Round" for an axis, or "" when it is at its default.
  String styleLabel(String axisId) {
    final id = selection.optionIdFor(axisId);
    if (id == null) return '';
    return StyleCatalogue.instance
            .option(selection.garment, axisId, id)
            ?.label ??
        '';
  }

  /// Panel count the style chose (six or eight kali), used only when the
  /// field was left empty. The one style number the drafter really takes.
  double? styleDefaultMm(String fieldKey) {
    if (_garment != GarmentKind.petticoat || fieldKey != 'panel_count') {
      return null;
    }
    return switch (selection.optionIdFor('silhouette')) {
      'six_kali' => 6,
      'eight_kali' => 8,
      _ => null,
    };
  }

  // ---- fields the style added ----

  /// Measurements the chosen options need, as form fields: the garment's own
  /// where it has one, else a plain optional field.
  List<StyleExtraField> get styleExtras {
    final needs = styleMeasureNeeds(selection);
    if (needs.isEmpty) return const [];
    final out = <StyleExtraField>[];
    for (final n in needs) {
      final own = spec.field(n.formKey);
      if (own != null) {
        out.add(StyleExtraField(need: n, spec: own, isNew: false));
      } else {
        out.add(
          StyleExtraField(
            need: n,
            spec: _genericField(n.catalogueKey, n.label, n.forOptions),
            isNew: true,
          ),
        );
      }
    }
    return out;
  }

  /// Extras that are not already essentials: what the style "adds".
  List<StyleExtraField> get addedByStyle => [
    for (final x in styleExtras)
      if (!x.alreadyEssential) x,
  ];

  bool _isExtraKey(String key) => styleExtras.any((x) => x.key == key);

  /// The garment's field or one the style added.
  MeasureFieldSpec? fieldSpec(String key) {
    final own = spec.field(key);
    if (own != null) return own;
    for (final x in styleExtras) {
      if (x.key == key) return x.spec;
    }
    return null;
  }

  /// The garment's fields and those the style added.
  List<MeasureFieldSpec> get allFields => [
    ...spec.fields,
    for (final x in styleExtras)
      if (x.isNew) x.spec,
  ];

  static MeasureFieldSpec _genericField(
    String key,
    String label,
    List<String> forOptions,
  ) {
    return MeasureFieldSpec(
      key: key,
      requestField: '',
      label: label,
      tip:
          'Added by your style choice (${forOptions.join(', ')}). Take it the '
          "way you usually do. It is saved on the customer's file; the "
          'pattern does not use it yet.',
      group: FieldGroup.advanced,
      sane: const FieldRange(0.5, 60, 1, 150),
      hard: const FieldRange(0.1, 100, 0.2, 250),
      emptyNote: 'For ${forOptions.join(', ')}',
    );
  }

  // ---- clear / undo ----

  /// Empties every number of this garment (units, style and garment stay).
  FormSnapshot clear() {
    final snapshot = FormSnapshot._(
      _garment,
      Map.of(_valuesFor(_garment)),
      _size[_garment],
    );
    _valuesFor(_garment).clear();
    _size[_garment] = null;
    _badText.clear();
    _coreError = null;
    notifyListeners();
    return snapshot;
  }

  void restore(FormSnapshot snapshot) {
    _garment = snapshot._garment;
    _valuesFor(_garment)
      ..clear()
      ..addAll(snapshot._values);
    _size[_garment] = snapshot._size;
    notifyListeners();
  }

  // ---- core errors ----

  /// Records a drafting failure. Maps it to a field when the text names one.
  CoreError setCoreError(String message) {
    final cleaned = cleanCoreMessage(message);
    final error = CoreError(cleaned, fieldKeyForMessage(spec, cleaned));
    _coreError = error;
    notifyListeners();
    return error;
  }

  void clearCoreError() {
    if (_coreError == null) return;
    _coreError = null;
    notifyListeners();
  }

  // ---- request ----

  /// The request for the current garment. Empty optional fields are null,
  /// empty required ones are 0 (or their documented default). Neck depths are
  /// only ever what was typed: styles never fill them silently.
  DraftRequest buildRequest() {
    final g = _garment;
    final map = _toMap(_passthrough[g] ?? _blankRequest(g));
    for (final f in spec.fields) {
      final mm = mmOf(f.key);
      if (mm != null) {
        map[f.requestField] = mm;
      } else if (_nullableFields.contains(f.requestField)) {
        map[f.requestField] = null;
      } else if (styleDefaultMm(f.key) case final d?) {
        map[f.requestField] = d;
      } else if (f.defaultMm != null) {
        map[f.requestField] = f.defaultMm;
      } else if (!f.isCount) {
        map[f.requestField] = 0;
      }
    }
    return _fromMap(g, map);
  }

  MeasurementDocument toDocument(MeasurementDocument base) {
    final style = styleForDocument;
    return base.copyWith(
      request: buildRequest(),
      inches: _inches,
      style: style,
      clearStyle: style == null,
      styleMeasurements: styleMeasurements,
    );
  }
}

// ---------------------------------------------------------------------------
// Parsing and unit text
// ---------------------------------------------------------------------------

/// Parses `36`, `36.5`, `36,5`, `1/2` and `36 1/2`. Null when not a number.
double? parseLength(String raw) {
  final text = raw.trim().replaceAll(',', '.');
  if (text.isEmpty) return null;
  final mixed = RegExp(r'^(\d+)\s+(\d+)\s*/\s*(\d+)$').firstMatch(text);
  if (mixed != null) {
    final den = int.parse(mixed.group(3)!);
    if (den == 0) return null;
    return int.parse(mixed.group(1)!) + int.parse(mixed.group(2)!) / den;
  }
  final fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(text);
  if (fraction != null) {
    final den = int.parse(fraction.group(2)!);
    if (den == 0) return null;
    return int.parse(fraction.group(1)!) / den;
  }
  if (!RegExp(r'^\d*\.?\d+$|^\d+\.$').hasMatch(text)) return null;
  return double.tryParse(text);
}

/// Replaces "6 in" with "15 cm" (nearest half cm) when [inches] is false.
String convertInchesInText(String text, bool inches) {
  if (inches || text.isEmpty) return text;
  return text.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?) in\b'), (m) {
    final cm = double.parse(m.group(1)!) * 2.54;
    final half = (cm * 2).round() / 2;
    final shown = half == half.roundToDouble()
        ? half.toStringAsFixed(0)
        : half.toString();
    return '$shown cm';
  });
}

/// Strips wrapper text the bridge puts around a Rust error.
String cleanCoreMessage(String raw) {
  var text = raw.trim();
  for (final prefix in const [
    'AnyhowException(',
    'Exception: ',
    'Bad state: ',
    'PanicException(',
  ]) {
    if (text.startsWith(prefix)) {
      text = text.substring(prefix.length);
      if (prefix.endsWith('(') && text.endsWith(')')) {
        text = text.substring(0, text.length - 1);
      }
    }
  }
  return text.trim();
}

String _base(String label) => label.split('(').first.trim().toLowerCase();

/// Which field a drafting error is about: the one the sentence starts with,
/// else the first one named after "Check ...".
String? fieldKeyForMessage(GarmentSpec spec, String message) {
  final lower = message.toLowerCase();
  final fields = [...spec.fields]
    ..sort((a, b) => _base(b.label).length.compareTo(_base(a.label).length));
  for (final f in fields) {
    if (lower.startsWith(_base(f.label))) return f.key;
  }
  final check = lower.indexOf('check ');
  if (check >= 0) {
    final tail = lower.substring(check + 6);
    String? best;
    var bestAt = 1 << 30;
    for (final f in spec.fields) {
      final at = tail.indexOf(_base(f.label));
      if (at >= 0 && at < bestAt) {
        best = f.key;
        bestAt = at;
      }
    }
    return best;
  }
  return null;
}

// ---------------------------------------------------------------------------
// DraftRequest <-> map
// ---------------------------------------------------------------------------

/// Request fields the core takes as optional (null = derive by formula).
const Set<String> _nullableFields = {
  'armholeRoundMm',
  'upperChestMm',
  'frontLengthMm',
  'apexDistanceMm',
  'elbowRoundMm',
  'sleeveEndRoundMm',
  'underbustMm',
};

DraftRequest _blankRequest(GarmentKind garment) => DraftRequest(
  garment: garment,
  bustMm: 0,
  waistMm: 0,
  hipMm: 0,
  shoulderMm: 0,
  blouseLengthMm: 0,
  bustLevelMm: 0,
  sleeveLengthMm: 0,
  sleeveRoundMm: 0,
  frontNeckMm: 0,
  backNeckMm: 0,
  armholeDepthMm: 0,
  skirtLengthMm: 0,
  kaliCount: 12,
  gheraMm: 0,
  waistEaseMm: 40,
  panelCount: 8,
  beltWidthMm: 75,
  kameezLengthMm: 0,
  acrossBackMm: 0,
  slitLengthMm: 0,
);

Map<String, double?> _toMap(DraftRequest r) => {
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
  'kaliCount': r.kaliCount.toDouble(),
  'gheraMm': r.gheraMm,
  'waistEaseMm': r.waistEaseMm,
  'panelCount': r.panelCount.toDouble(),
  'beltWidthMm': r.beltWidthMm,
  'kameezLengthMm': r.kameezLengthMm,
  'acrossBackMm': r.acrossBackMm,
  'slitLengthMm': r.slitLengthMm,
  'armholeRoundMm': r.armholeRoundMm,
  'upperChestMm': r.upperChestMm,
  'frontLengthMm': r.frontLengthMm,
  'apexDistanceMm': r.apexDistanceMm,
  'elbowRoundMm': r.elbowRoundMm,
  'sleeveEndRoundMm': r.sleeveEndRoundMm,
  'underbustMm': r.underbustMm,
};

DraftRequest _fromMap(GarmentKind garment, Map<String, double?> m) =>
    DraftRequest(
      garment: garment,
      bustMm: m['bustMm'] ?? 0,
      waistMm: m['waistMm'] ?? 0,
      hipMm: m['hipMm'] ?? 0,
      shoulderMm: m['shoulderMm'] ?? 0,
      blouseLengthMm: m['blouseLengthMm'] ?? 0,
      bustLevelMm: m['bustLevelMm'] ?? 0,
      sleeveLengthMm: m['sleeveLengthMm'] ?? 0,
      sleeveRoundMm: m['sleeveRoundMm'] ?? 0,
      frontNeckMm: m['frontNeckMm'] ?? 0,
      backNeckMm: m['backNeckMm'] ?? 0,
      armholeDepthMm: m['armholeDepthMm'] ?? 0,
      skirtLengthMm: m['skirtLengthMm'] ?? 0,
      kaliCount: (m['kaliCount'] ?? 12).round(),
      gheraMm: m['gheraMm'] ?? 0,
      waistEaseMm: m['waistEaseMm'] ?? 0,
      panelCount: (m['panelCount'] ?? 8).round(),
      beltWidthMm: m['beltWidthMm'] ?? 0,
      kameezLengthMm: m['kameezLengthMm'] ?? 0,
      acrossBackMm: m['acrossBackMm'] ?? 0,
      slitLengthMm: m['slitLengthMm'] ?? 0,
      armholeRoundMm: m['armholeRoundMm'],
      upperChestMm: m['upperChestMm'],
      frontLengthMm: m['frontLengthMm'],
      apexDistanceMm: m['apexDistanceMm'],
      elbowRoundMm: m['elbowRoundMm'],
      sleeveEndRoundMm: m['sleeveEndRoundMm'],
      underbustMm: m['underbustMm'],
    );
