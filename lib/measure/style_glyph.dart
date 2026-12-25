import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_icon.dart';
import 'package:vesteera_desktop/widgets/garment_plate.dart';

/// Drawings for style tiles and named-style thumbnails.
///
/// They come from the same artwork the plate draws (measure_plate.json, read
/// through [PlateData]): the tile for "Boat" is the plate's boat neck, so tile,
/// thumbnail and plate always agree. Options the artwork has no drawing for
/// (see [StyleArtwork.hasDrawing]) get a plain monogram tile: these are
/// placeholders, not new artwork.
class StyleArtwork {
  StyleArtwork._();

  static PlateData? _data;
  static Future<PlateData?>? _loading;
  static final ValueNotifier<int> _loaded = ValueNotifier(0);

  /// Tells widgets the artwork arrived.
  static Listenable get changes => _loaded;

  static PlateData? get data => _data;

  /// Test hook: JSON text or a decoded map replaces the asset; null resets.
  static set debugData(Object? json) {
    _data = json == null ? null : PlateData.tryParse(json);
    _loading = json == null ? null : Future.value(_data);
    _loaded.value++;
  }

  /// Starts loading (once). Safe to call from build.
  static void ensureLoaded() {
    if (_data != null || _loading != null) return;
    _loading = () async {
      try {
        final text = await rootBundle.loadString(GarmentPlate.assetPath);
        _data = PlateData.tryParse(text);
      } catch (_) {
        _data = null;
      }
      _loaded.value++;
      return _data;
    }();
  }

  /// Catalogue axis -> composition axis of the artwork.
  static const _composeAxis = {
    'front_neck': 'front_neck',
    'back_neck': 'back_neck',
    'sleeve_length': 'sleeve',
    'sleeve_shape': 'sleeve',
    'construction': 'construction',
  };

  static const _defaultOption = {
    'front_neck': 'round',
    'back_neck': 'round',
    'sleeve_length': 'short',
    'sleeve_shape': 'straight',
    'construction': 'darted',
  };

  /// Whether the artwork really has a drawing for [optionId] of [axisId].
  static bool hasDrawing(String axisId, String optionId) {
    final d = _data;
    final compose = _composeAxis[axisId];
    if (d == null || compose == null) return false;
    if (optionId == _defaultOption[axisId]) return true;
    final ids = _idsFor(axisId, optionId);
    final v = d.resolveStyles(ids)[compose];
    final base = d.resolveStyles(
      _idsFor(axisId, _defaultOption[axisId]!),
    )[compose];
    return v != null && base != null && v['id'] != base['id'];
  }

  static Map<String, String> _idsFor(String axisId, String optionId) =>
      axisId == 'sleeve_shape'
      ? {'sleeve_length': 'short', 'sleeve_shape': optionId}
      : {axisId: optionId};

  /// Ids to draw one option alone on top of the default blouse.
  static Map<String, String> idsForOption(String axisId, String optionId) =>
      _idsFor(axisId, optionId);

  static String? composeAxisOf(String axisId) => _composeAxis[axisId];
}

class _Ink {
  const _Ink({
    required this.shell,
    required this.feature,
    required this.detail,
    required this.fill,
    required this.cut,
    required this.shellWidth,
    required this.featureWidth,
    required this.detailWidth,
  });

  final Color shell;
  final Color feature;
  final Color detail;
  final Color fill;
  final Color cut;
  final double shellWidth;
  final double featureWidth;
  final double detailWidth;

  /// Light line art on the dark tile (design: shell #8591A0, feature #E8ECF1).
  static const tile = _Ink(
    shell: Color(0xFF8591A0),
    feature: Color(0xFFE8ECF1),
    detail: Color(0xFF6B7684),
    fill: Color(0x00000000),
    cut: Color(0xFF1B2330),
    shellWidth: 1.2,
    featureWidth: 1.9,
    detailWidth: 1.0,
  );

  /// Dark line art on the pale film (plate and thumbnails).
  static const film = _Ink(
    shell: Color(0xFF3A4654),
    feature: Color(0xFF3A4654),
    detail: Color(0xFF6B7684),
    fill: Color(0x99FFFFFF),
    cut: Color(0xFFF3F4F0),
    shellWidth: 1.4,
    featureWidth: 1.4,
    detailWidth: 1.0,
  );
}

Path _entryPath(Map e, Size grid) {
  final d = e['d'];
  if (d is String) return parsePathData(d);
  final n = e['n'];
  if (n is String) {
    return parsePathData(n).transform(
      (Matrix4.identity()..scaleByDouble(grid.width, grid.height, 1, 1))
          .storage,
    );
  }
  return Path();
}

Paint _stroke(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..color = c
  ..strokeWidth = w;

/// Draws one blouse view from the artwork. [only] is the composition axis
/// that gets the feature ink (glyph mode); null draws everything in plate ink.
void _paintBlouseView(
  Canvas canvas,
  PlateData data,
  String viewKey,
  Map<String, String> ids,
  Float64List m, {
  required _Ink ink,
  String? only,
}) {
  final view = data.views[viewKey];
  if (view == null) return;
  final chosen = data.resolveStyles(ids);
  final glyph = only != null;
  final front = viewKey == 'front';
  Color pick(String axis) => glyph && only != axis ? ink.shell : ink.feature;
  double width(String axis) =>
      glyph && only != axis ? ink.shellWidth : ink.featureWidth;
  final detailP = _stroke(ink.detail, ink.detailWidth);
  final fill = Paint()..color = ink.fill;

  void closed(Path p, Color c, double w) {
    final t = p.transform(m);
    if (ink.fill.a > 0) canvas.drawPath(t, fill);
    canvas.drawPath(t, _stroke(c, w));
  }

  for (final p in view.shell) {
    closed(p, ink.shell, ink.shellWidth);
  }
  // Sleeves: glyph mode shows them only for the sleeve glyphs.
  final sleeve = chosen['sleeve'];
  if (sleeve != null && (!glyph || only == 'sleeve')) {
    for (final e in (sleeve['paths'] as List? ?? const [])) {
      final role = (e as Map)['role'];
      final p = _entryPath(e, data.grid);
      if (role == 'outline' || role == 'outline_r') {
        closed(p, pick('sleeve'), width('sleeve'));
      } else {
        canvas.drawPath(p.transform(m), detailP);
      }
    }
  }
  final neckAxis = front ? 'front_neck' : 'back_neck';
  final neck = chosen[neckAxis];
  if (neck != null) {
    final entries = (neck['paths'] as List? ?? const []).cast<Map>();
    for (final e in entries.where((e) => e['role'] == 'cut')) {
      final t = _entryPath(e, data.grid).transform(m);
      canvas.drawPath(t, Paint()..color = ink.cut);
      canvas.drawPath(t, _stroke(ink.cut, 3));
    }
    for (final e in entries.where((e) => e['role'] != 'cut')) {
      final role = e['role'];
      final t = _entryPath(e, data.grid).transform(m);
      if (role == 'outline' || role == 'outline_r') {
        canvas.drawPath(t, _stroke(pick(neckAxis), width(neckAxis)));
      } else {
        canvas.drawPath(t, detailP);
      }
    }
  }
  final keep = front ? const {4, 6} : const {3};
  for (var i = 0; i < view.details.length; i++) {
    if (keep.contains(i)) {
      canvas.drawPath(view.details[i].transform(m), detailP);
    }
  }
  if (!glyph) {
    for (final p in view.dashed) {
      canvas.drawPath(_dash(p.transform(m), 4, 4), detailP);
    }
    final g = data.grid;
    final mat = Matrix4.fromFloat64List(m);
    for (final h in view.hooks) {
      final c = MatrixUtils.transformPoint(
        mat,
        Offset(h.dx * g.width, h.dy * g.height),
      );
      canvas.drawCircle(c, 2.0, detailP);
    }
  }
  final cons = chosen['construction'];
  final list = cons?[front ? 'front' : 'back'];
  if (list is List && (!glyph || only == 'construction')) {
    for (final e in list) {
      canvas.drawPath(
        _entryPath(e as Map, data.grid).transform(m),
        glyph ? _stroke(ink.feature, ink.featureWidth) : detailP,
      );
    }
  }
}

Path _dash(Path source, double on, double off) {
  final out = Path();
  for (final metric in source.computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      out.addPath(
        metric.extractPath(d, math.min(d + on, metric.length)),
        Offset.zero,
      );
      d += on + off;
    }
  }
  return out;
}

Float64List _fit(Rect crop, Size box) {
  final s = math.min(box.width / crop.width, box.height / crop.height);
  final dx = (box.width - crop.width * s) / 2 - crop.left * s;
  final dy = (box.height - crop.height * s) / 2 - crop.top * s;
  return Float64List.fromList(
    (Matrix4.identity()
          ..translateByDouble(dx, dy, 0, 1)
          ..scaleByDouble(s, s, 1, 1))
        .storage,
  );
}

class _TileGlyphPainter extends CustomPainter {
  _TileGlyphPainter(this.data, this.axisId, this.optionId, this.fade);

  final PlateData data;
  final String axisId;
  final String optionId;
  final double fade;

  @override
  void paint(Canvas canvas, Size size) {
    final compose = StyleArtwork.composeAxisOf(axisId)!;
    final back = compose == 'back_neck';
    final viewKey = back ? 'back' : 'front';
    final crop = switch (compose) {
      'front_neck' || 'back_neck' => const Rect.fromLTWH(56, 30, 128, 100),
      'sleeve' => const Rect.fromLTWH(6, 36, 228, 190),
      _ => const Rect.fromLTWH(40, 38, 160, 172),
    };
    if (fade < 1) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(255, 255, 255, fade),
      );
    }
    _paintBlouseView(
      canvas,
      data,
      viewKey,
      StyleArtwork.idsForOption(axisId, optionId),
      _fit(crop, size),
      ink: _Ink.tile,
      only: compose,
    );
    if (fade < 1) canvas.restore();
  }

  @override
  bool shouldRepaint(_TileGlyphPainter old) =>
      old.data != data ||
      old.axisId != axisId ||
      old.optionId != optionId ||
      old.fade != fade;
}

/// The small picture on an option tile.
class StyleGlyph extends StatelessWidget {
  const StyleGlyph({
    super.key,
    required this.axisId,
    required this.optionId,
    required this.label,
    this.width = 78,
    this.height = 60,
    this.faded = false,
  });

  final String axisId;
  final String optionId;
  final String label;
  final double width;
  final double height;

  /// Coming-soon tiles draw at 75%.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    StyleArtwork.ensureLoaded();
    return ExcludeSemantics(
      child: ListenableBuilder(
        listenable: StyleArtwork.changes,
        builder: (context, _) {
          final data = StyleArtwork.data;
          if (data != null && StyleArtwork.hasDrawing(axisId, optionId)) {
            return CustomPaint(
              key: ValueKey('glyph-$axisId-$optionId'),
              size: Size(width, height),
              painter: _TileGlyphPainter(
                data,
                axisId,
                optionId,
                faded ? 0.75 : 1,
              ),
            );
          }
          return SizedBox(
            width: width,
            height: height,
            child: Center(
              child: _Monogram(label: label, faded: faded),
            ),
          );
        },
      ),
    );
  }
}

/// A plain monogram for options without artwork (placeholder).
class _Monogram extends StatelessWidget {
  const _Monogram({required this.label, required this.faded});
  final String label;
  final bool faded;

  static String lettersOf(String label) {
    final words = label
        .split(RegExp(r'[^A-Za-z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      final w = words.first;
      return w.length <= 2 ? w : w.substring(0, 2);
    }
    return '${words[0][0]}${words[1][0]}';
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(
          color: c.controlBorder.withValues(alpha: faded ? 0.6 : 1),
        ),
      ),
      child: Text(
        lettersOf(label),
        style: StudioText.num(
          13,
          weight: FontWeight.w500,
          color: faded ? c.textTertiary : c.textSecondary,
        ),
      ),
    );
  }
}

/// Where a glyph is a placeholder monogram (no artwork yet), for the report
/// and tests: every option of a plate-drawn axis not listed by the artwork.
bool glyphIsPlaceholder(StyleGarment garment, String axisId, String optionId) =>
    !StyleArtwork.hasDrawing(axisId, optionId);

// ---------------------------------------------------------------------------
// Thumbnails
// ---------------------------------------------------------------------------

class _PresetPainter extends CustomPainter {
  _PresetPainter(this.data, this.garment, this.ids);

  final PlateData? data;
  final StyleGarment garment;
  final Map<String, String> ids;

  @override
  void paint(Canvas canvas, Size size) {
    final d = data;
    final isBlouse = garment == StyleGarment.sareeBlouse;
    if (isBlouse && d != null && d.views.containsKey('front')) {
      final crop = d.views['front']!.crop;
      _paintBlouseView(
        canvas,
        d,
        'front',
        ids,
        _fit(crop.inflate(4), size),
        ink: _Ink.film,
      );
      return;
    }
    if ((garment == StyleGarment.lehenga ||
            garment == StyleGarment.petticoat) &&
        d != null &&
        d.views.containsKey('skirt')) {
      final v = d.views['skirt']!;
      final m = _fit(v.crop.inflate(6), size);
      final ink = _stroke(_Ink.film.shell, 1.4);
      final detail = _stroke(_Ink.film.detail, 1.0);
      for (final p in v.outline) {
        canvas.drawPath(p.transform(m), Paint()..color = _Ink.film.fill);
        canvas.drawPath(p.transform(m), ink);
      }
      for (final p in v.details) {
        canvas.drawPath(p.transform(m), detail);
      }
      return;
    }
    final kind = switch (garment) {
      StyleGarment.kameez => GarmentKind.kameez,
      StyleGarment.lehenga => GarmentKind.lehenga,
      StyleGarment.petticoat => GarmentKind.petticoat,
      _ => GarmentKind.sareeBlouse,
    };
    final s = math.min(size.width, size.height);
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s / 100);
    final p = _stroke(_Ink.film.shell, 1.4 * 100 / s);
    for (final path in GarmentGlyphPainter.pathsFor(kind)) {
      canvas.drawPath(path, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PresetPainter old) =>
      old.data != data || old.garment != garment || old.ids != ids;
}

/// The pattern-sheet picture of a named style: the plate's composer on the
/// film colour. Skirts and kurtas show the plain garment outline (placeholder).
class StyleThumb extends StatelessWidget {
  const StyleThumb({
    super.key,
    required this.garment,
    required this.choices,
    this.height = 88,
  });

  final StyleGarment garment;
  final Map<String, String> choices;
  final double height;

  @override
  Widget build(BuildContext context) {
    StyleArtwork.ensureLoaded();
    return ExcludeSemantics(
      child: Container(
        height: height,
        width: double.infinity,
        color: PatternLayerColors.sheet,
        child: ListenableBuilder(
          listenable: StyleArtwork.changes,
          builder: (context, _) => CustomPaint(
            painter: _PresetPainter(StyleArtwork.data, garment, choices),
          ),
        ),
      ),
    );
  }
}
