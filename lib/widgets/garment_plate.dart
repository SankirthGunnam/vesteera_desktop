import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../src/rust/drafting.dart';

const _film = Color(0xFFF3F4F0);
const _blue = Color(0xFF0057A8);
const _ink = Color(0xFF3A4654);
const _detailInk = Color(0xFF6A7584);
const _caption = Color(0xFF4A5666);

/// The "drafting film" plate: front/back (or skirt) line drawing with the
/// focused measurement highlighted. Driven entirely by
/// assets/illustrations/measure_plate.json (see [PlateData]).
class GarmentPlate extends StatelessWidget {
  const GarmentPlate({
    super.key,
    required this.garment,
    this.focusKey,
    this.valueLabel,
    this.styleIds = const {},
  });

  final GarmentKind garment;
  final String? focusKey;
  final String? valueLabel;
  final Map<String, String> styleIds;

  static const assetPath = 'assets/illustrations/measure_plate.json';

  static PlateData? _cached;
  static Future<PlateData?>? _loading;
  static PlateData? _override;
  static bool _overrideSet = false;

  /// Test hook: a JSON `String` or decoded `Map` replaces the asset. Bad data
  /// yields the "Illustration unavailable" state. Set `null` to reset.
  static set debugData(Object? json) {
    if (json == null) {
      _overrideSet = false;
      _override = null;
      return;
    }
    _overrideSet = true;
    _override = PlateData.tryParse(json);
  }

  static Future<PlateData?> _load() {
    return _loading ??= () async {
      try {
        final text = await rootBundle.loadString(assetPath);
        _cached = PlateData.tryParse(text);
      } catch (_) {
        _cached = null;
      }
      return _cached;
    }();
  }

  static String? _stateGroup(GarmentKind g) => switch (g) {
    GarmentKind.sareeBlouse => 'blouse',
    GarmentKind.lehenga => 'lehenga',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    if (_stateGroup(garment) == null) {
      return const _Frame(child: _Message('Diagram coming soon'));
    }
    if (_overrideSet) return _withData(context, _override);
    if (_cached != null) return _withData(context, _cached);
    return FutureBuilder<PlateData?>(
      future: _load(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _Frame(
            child: SizedBox.expand(key: ValueKey('plate-loading')),
          );
        }
        return _withData(context, snap.data);
      },
    );
  }

  Widget _withData(BuildContext context, PlateData? data) {
    if (data == null) {
      return const _Frame(child: _Message('Illustration unavailable'));
    }
    final group = _stateGroup(garment)!;
    final viewKeys = data.viewsFor(group);
    if (viewKeys.isEmpty) {
      return const _Frame(child: _Message('Diagram coming soon'));
    }
    final state = focusKey == null
        ? null
        : (data.state(group, focusKey!) ??
              data.state(group, _artworkKeys[focusKey!] ?? '') ??
              data.state(group, 'k${_artworkKeys[focusKey!] ?? ''}'));
    final label = state == null ? null : (state.label ?? focusKey);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final active = <String>{
      ...styleIds.values,
      for (final e in styleIds.entries) '${e.key}.${e.value}',
    };
    return Semantics(
      container: true,
      image: true,
      label: label == null
          ? 'Garment diagram'
          : 'Garment diagram. Focused measurement: $label',
      excludeSemantics: true,
      child: _Frame(
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth.isFinite ? c.maxWidth : 640.0;
            final h = c.maxHeight.isFinite ? c.maxHeight : w * 0.62;
            return AnimatedSwitcher(
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 120),
              child: SizedBox(
                key: ValueKey(
                  '${state == null ? '' : focusKey}|$valueLabel|'
                  '${active.join(',')}|$w|$h',
                ),
                width: w,
                height: h,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _PlatePainter(
                      data: data,
                      viewKeys: viewKeys,
                      state: state,
                      valueLabel: valueLabel,
                      variantIds: active,
                      styleIds: styleIds,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _FilmPainter(),
      child: ClipRect(child: child),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'IBMPlexSans',
          fontSize: 13,
          color: _caption,
          decoration: TextDecoration.none,
        ),
      ),
    ),
  );
}

class _FilmPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _film);
    final minor = Paint()
      ..color = const Color(0xFFDDE0D8).withValues(alpha: 0.6)
      ..strokeWidth = 1;
    final major = Paint()
      ..color = const Color(0xFFCDD1C7).withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 20) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        x % 100 == 0 ? major : minor,
      );
    }
    for (var y = 0.0; y <= size.height; y += 20) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        y % 100 == 0 ? major : minor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ---------------------------------------------------------------- data ----

class PlateState {
  PlateState(
    this.view,
    this.solid,
    this.dashed,
    this.ghost,
    this.dots,
    this.pill,
    this.label,
  );
  final String view;
  final Path? solid, dashed, ghost;
  final List<Offset> dots; // normalised
  final Offset? pill; // normalised
  final String? label;
}

class PlateStroke {
  PlateStroke(this.path, this.kind);
  final Path path;
  final String kind; // outline | detail | dashed
}

class PlateView {
  PlateView({
    required this.outline,
    required this.details,
    required this.dashed,
    required this.hooks,
    required this.crop,
    required this.raw,
    this.shell = const [],
  });
  final List<Path> shell; // torso without neck cut or sleeves (composition)
  final List<Path> outline;
  final List<Path> details;
  final List<Path> dashed;
  final List<Offset> hooks; // normalised
  final Rect crop; // author grid units
  final Map<String, dynamic> raw;
}

/// Parsed illustration JSON. Paths are kept in the author grid (e.g. 240x300).
class PlateData {
  PlateData._(this.grid, this.views, this._states, this._variants, this.groups);

  final Size grid;
  final Map<String, PlateView> views;
  final Map<String, Map<String, PlateState>> _states;
  final Map<String, Map<String, dynamic>> _variants;

  /// Composable style variants by axis (front_neck, back_neck, sleeve,
  /// construction), each keyed by the designer's variant id.
  final Map<String, Map<String, Map<String, dynamic>>> groups;

  /// Returns null (never throws) for bad input.
  static PlateData? tryParse(Object? json) {
    try {
      final m = json is String ? jsonDecode(json) : json;
      return _parse(m as Map);
    } catch (_) {
      return null;
    }
  }

  static PlateData _parse(Map m) {
    final g = (m['grid'] as List?)?.map((e) => (e as num).toDouble()).toList();
    final grid = Size(g?[0] ?? 240, g?[1] ?? 300);
    final views = <String, PlateView>{};
    for (final e in (m['views'] as Map).entries) {
      final v = (e.value as Map).cast<String, dynamic>();
      final key = e.key as String;
      Rect crop = Rect.fromLTWH(0, 0, grid.width, grid.height);
      final c = v['crop'];
      if (c is List && c.length == 4) {
        final n = c.map((x) => (x as num).toDouble()).toList();
        crop = Rect.fromLTWH(n[0], n[1], n[2], n[3]);
      } else if (key == 'front' || key == 'back') {
        crop = const Rect.fromLTWH(8, 4, 224, 246); // JSON without a crop key
      }
      views[key] = PlateView(
        outline: _paths(v['outline'], grid),
        details: _paths(v['details'], grid),
        dashed: _paths(v['centreDashed'], grid),
        hooks: [
          for (final h in (v['hooks'] as List? ?? const []))
            Offset(
              ((h as List)[0] as num).toDouble(),
              (h[1] as num).toDouble(),
            ),
        ],
        crop: crop,
        raw: v,
        shell: _paths(v['shell'], grid),
      );
    }
    final states = <String, Map<String, PlateState>>{};
    for (final g in ((m['states'] as Map?) ?? const {}).entries) {
      final inner = <String, PlateState>{};
      for (final s in (g.value as Map).entries) {
        final v = (s.value as Map);
        Path? p(String k) {
          final l = _paths(v[k], grid);
          if (l.isEmpty) return null;
          final out = Path();
          for (final x in l) {
            out.addPath(x, Offset.zero);
          }
          return out;
        }

        final pill = v['pill'] as List?;
        inner[s.key as String] = PlateState(
          v['view'] as String? ?? 'front',
          p('solid'),
          p('dashed'),
          p('ghost'),
          [
            for (final d in (v['dots'] as List? ?? const []))
              Offset(
                ((d as List)[0] as num).toDouble(),
                (d[1] as num).toDouble(),
              ),
          ],
          pill == null
              ? null
              : Offset(
                  (pill[0] as num).toDouble(),
                  (pill[1] as num).toDouble(),
                ),
          v['label'] as String?,
        );
      }
      states[g.key as String] = inner;
    }
    final variants = <String, Map<String, dynamic>>{};
    _collectVariants(m['variants'], variants);
    final groups = <String, Map<String, Map<String, dynamic>>>{};
    final vm = m['variants'];
    if (vm is Map) {
      for (final axis in _composeAxes) {
        final l = vm[axis];
        if (l is! List) continue;
        groups[axis] = {
          for (final e in l)
            if (e is Map && e['id'] is String)
              e['id'] as String: e.cast<String, dynamic>(),
        };
      }
    }
    return PlateData._(grid, views, states, variants, groups);
  }

  static const _composeAxes = [
    'front_neck',
    'back_neck',
    'sleeve',
    'construction',
  ];

  static const _variantKeys = {
    'replaces',
    'paths',
    'details',
    'outline',
    'd',
    'n',
    'views',
    'view',
    'dashed',
    'centreDashed',
    'extra',
  };

  static void _collectVariants(
    Object? o,
    Map<String, Map<String, dynamic>> out, [
    String? id,
  ]) {
    if (o is List) {
      for (final e in o) {
        if (e is Map && e['id'] is String) {
          out[e['id'] as String] = e.cast<String, dynamic>();
        }
      }
    } else if (o is Map) {
      if (id != null && o.keys.any(_variantKeys.contains)) {
        out[id] = o.cast<String, dynamic>();
        return;
      }
      for (final e in o.entries) {
        _collectVariants(e.value, out, e.key as String);
      }
    }
  }

  /// Style-catalogue axis -> composition axis.
  static const _axisOfStyle = {
    'front_neck': 'front_neck',
    'back_neck': 'back_neck',
    'sleeve_length': 'sleeve',
    'construction': 'construction',
  };

  /// Style-catalogue option id -> designer variant id (when they differ).
  static const _aliases = {
    'front_neck': {
      'u_oval': 'round',
      'deep_v': 'v',
      'high_neck': 'high_collar',
    },
    'back_neck': {
      'v': 'deep_v',
      'deep_square': 'square',
      'round_dori': 'keyhole_dori',
      'keyhole_back': 'keyhole_dori',
    },
    'sleeve': {'strappy': 'sleeveless'},
    'construction': {'half_katori': 'katori', 'full_katori': 'katori'},
  };

  static const _defaults = {
    'front_neck': 'round',
    'back_neck': 'round',
    'sleeve': 'short',
    'construction': 'darted',
  };

  /// True when [styleIds] names any axis this data can compose.
  bool canCompose(Map<String, String> styleIds, String viewKey) {
    final v = views[viewKey];
    if (v == null || v.shell.isEmpty || groups.isEmpty) return false;
    return styleIds.keys.any(_axisOfStyle.containsKey);
  }

  /// The variant to draw per composition axis (unknown ids use the default).
  Map<String, Map<String, dynamic>> resolveStyles(Map<String, String> ids) {
    final out = <String, Map<String, dynamic>>{};
    for (final axis in _composeAxes) {
      final group = groups[axis];
      if (group == null) continue;
      final styleAxis = _axisOfStyle.entries
          .firstWhere((e) => e.value == axis)
          .key;
      var id = ids[styleAxis];
      if (axis == 'sleeve') {
        final shape = ids['sleeve_shape'];
        if ((id == 'short' || id == 'cap') &&
            (shape == 'puff' || shape == 'balloon')) {
          id = 'puff';
        } else if (shape == 'bell' && id != 'sleeveless' && id != 'strappy') {
          id = 'bell';
        }
      }
      id = _aliases[axis]?[id] ?? id;
      final v = group[id] ?? group[_defaults[axis]];
      if (v != null) out[axis] = v;
    }
    return out;
  }

  List<String> viewsFor(String group) {
    final order = group == 'blouse' ? ['front', 'back', 'sleeve'] : [];
    final states = _states[group];
    final used = <String>{
      for (final s in (states ?? const <String, PlateState>{}).values) s.view,
    };
    if (group == 'blouse') {
      return [
        for (final k in order)
          if (views.containsKey(k) && (k != 'sleeve' || used.contains(k))) k,
      ];
    }
    final out = [
      for (final k in views.keys)
        if (used.contains(k)) k,
    ];
    return out;
  }

  PlateState? state(String group, String key) => _states[group]?[key];

  /// Variant strokes for [viewKey]; sets [replaced] with region names to skip.
  List<PlateStroke> variantStrokes(
    Iterable<String> ids,
    String viewKey,
    Set<String> replaced,
  ) {
    final out = <PlateStroke>[];
    for (final id in ids) {
      final v = _variants[id];
      if (v == null) continue;
      Map? scope;
      final vs = v['views'];
      if (vs is Map) {
        scope = vs[viewKey] as Map?;
      } else {
        final only = v['view'];
        final ok =
            only == null ||
            only == viewKey ||
            (only is List && only.contains(viewKey)) ||
            only == 'all';
        if (ok && (viewKey == 'front' || viewKey == 'back' || only != null)) {
          scope = v;
        }
      }
      if (scope == null) continue;
      final rep = scope['replaces'] ?? v['replaces'];
      if (rep is String) replaced.add(rep);
      if (rep is List) replaced.addAll(rep.whereType<String>());
      try {
        for (final k in ['outline', 'details', 'paths', 'extra', 'd', 'n']) {
          if (scope.containsKey(k)) {
            final src = k == 'd' || k == 'n' ? {k: scope[k]} : scope[k];
            for (final p in _paths(src, grid)) {
              out.add(PlateStroke(p, k == 'outline' ? 'outline' : 'detail'));
            }
          }
        }
        for (final k in ['dashed', 'centreDashed']) {
          for (final p in _paths(scope[k], grid)) {
            out.add(PlateStroke(p, 'dashed'));
          }
        }
      } catch (_) {}
    }
    return out;
  }
}

List<Path> _paths(Object? o, Size grid) {
  if (o == null) return const [];
  if (o is String) return [parsePathData(o)];
  if (o is List) return [for (final e in o) ..._paths(e, grid)];
  if (o is Map) {
    final d = o['d'];
    if (d is String) return [parsePathData(d)];
    final n = o['n'];
    if (n is String) {
      return [
        parsePathData(n).transform(
          (Matrix4.identity()..scaleByDouble(grid.width, grid.height, 1, 1))
              .storage,
        ),
      ];
    }
  }
  return const [];
}

/// Parses absolute `M L C Q Z` path data. Throws [FormatException] otherwise.
Path parsePathData(String d) {
  final tokens = RegExp(r'[MLCQZmlcqz]|-?\d*\.?\d+(?:[eE][-+]?\d+)?')
      .allMatches(d)
      .map((m) => m.group(0)!)
      .toList();
  // Reject stray characters (anything that is not a token or separator).
  if (d
      .replaceAll(
        RegExp(r'[MLCQZmlcqz]|-?\d*\.?\d+(?:[eE][-+]?\d+)?|[\s,]'),
        '',
      )
      .isNotEmpty) {
    throw FormatException('Bad path data: $d');
  }
  final path = Path();
  var i = 0;
  double num_() {
    if (i >= tokens.length) throw FormatException('Truncated path: $d');
    final v = double.tryParse(tokens[i++]);
    if (v == null) throw FormatException('Expected number in: $d');
    return v;
  }

  String? cmd;
  while (i < tokens.length) {
    final t = tokens[i];
    if (RegExp(r'^[A-Za-z]$').hasMatch(t)) {
      cmd = t;
      i++;
      if (cmd == 'Z' || cmd == 'z') {
        path.close();
        continue;
      }
    } else if (cmd == null || cmd == 'Z') {
      throw FormatException('Missing command in: $d');
    }
    switch (cmd) {
      case 'M':
        path.moveTo(num_(), num_());
        cmd = 'L';
      case 'L':
        path.lineTo(num_(), num_());
      case 'C':
        path.cubicTo(num_(), num_(), num_(), num_(), num_(), num_());
      case 'Q':
        path.quadraticBezierTo(num_(), num_(), num_(), num_());
      default:
        throw FormatException('Unsupported command $cmd in: $d');
    }
  }
  return path;
}

// -------------------------------------------------------------- painter ----

class _PlatePainter extends CustomPainter {
  _PlatePainter({
    required this.data,
    required this.viewKeys,
    required this.state,
    required this.valueLabel,
    required this.variantIds,
    this.styleIds = const {},
  });

  final PlateData data;
  final List<String> viewKeys;
  final PlateState? state;
  final String? valueLabel;
  final Set<String> variantIds;
  final Map<String, String> styleIds;

  static const _captionH = 26.0;
  static const _margin = 20.0;
  static const _gap = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final n = viewKeys.length;
    final availW = size.width - 2 * _margin - (n - 1) * _gap;
    final availH = size.height - 2 * _margin - _captionH;
    if (availW <= 0 || availH <= 0) return;
    final crops = [for (final k in viewKeys) data.views[k]!.crop];
    // One scale for all views so they stay comparable.
    final sumW = crops.fold<double>(0, (a, r) => a + r.width);
    final maxH = crops.fold<double>(0, (a, r) => math.max(a, r.height));
    final s = math.min(availW / sumW, availH / maxH);
    final totalW = sumW * s + (n - 1) * _gap;
    var x = (size.width - totalW) / 2;
    final top = (size.height - (maxH * s + _captionH)) / 2;

    for (var i = 0; i < n; i++) {
      final key = viewKeys[i];
      final view = data.views[key]!;
      final crop = view.crop;
      final origin = Offset(x, top + (maxH - crop.height) * s / 2);
      final m = Matrix4.identity()
        ..translateByDouble(origin.dx, origin.dy, 0, 1)
        ..scaleByDouble(s, s, 1, 1)
        ..translateByDouble(-crop.left, -crop.top, 0, 1);
      final storage = Float64List.fromList(m.storage);
      final focused = state != null && state!.view == key;
      final dim = state != null && !focused;
      final rect = Rect.fromLTWH(
        origin.dx,
        origin.dy,
        crop.width * s,
        crop.height * s,
      );

      if (dim) {
        canvas.saveLayer(
          rect.inflate(20),
          Paint()..color = const Color(0x99FFFFFF),
        );
      }
      _drawView(canvas, key, view, storage);
      if (dim) canvas.restore();

      if (focused) _drawHighlight(canvas, view, storage, origin, s, size);
      _drawCaption(
        canvas,
        key,
        Offset(rect.center.dx, top + maxH * s + 8),
        focused,
      );
      x += crop.width * s + _gap;
    }
  }

  void _drawView(Canvas canvas, String key, PlateView view, Float64List m) {
    if (data.canCompose(styleIds, key)) {
      _drawComposed(canvas, key, view, m);
      return;
    }
    final replaced = <String>{};
    final extra = data.variantStrokes(variantIds, key, replaced);
    bool skip(String region, [int? i]) =>
        replaced.contains(region) ||
        (i != null &&
            (replaced.contains('$region[$i]') ||
                replaced.contains('$region.$i')));

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = const Color(0x99FFFFFF);
    final outlineP = stroke
      ..color = _ink
      ..strokeWidth = 1.5;
    final detailP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _detailInk
      ..strokeWidth = 1.0;

    final outlines = [
      if (!skip('outline')) ...view.outline,
      for (final e in extra)
        if (e.kind == 'outline') e.path,
    ];
    for (final p in outlines) {
      final t = p.transform(m);
      canvas.drawPath(t, fill);
      canvas.drawPath(t, outlineP);
    }
    for (var i = 0; i < view.details.length; i++) {
      if (skip('details', i)) continue;
      canvas.drawPath(view.details[i].transform(m), detailP);
    }
    if (!skip('centreDashed')) {
      for (final p in view.dashed) {
        canvas.drawPath(_dash(p.transform(m), 4, 4), detailP);
      }
    }
    if (!skip('hooks')) {
      final g = data.grid;
      for (final h in view.hooks) {
        final c = MatrixUtils.transformPoint(
          Matrix4.fromFloat64List(m),
          Offset(h.dx * g.width, h.dy * g.height),
        );
        canvas.drawCircle(c, 2.4, detailP);
      }
    }
    for (final e in extra) {
      if (e.kind == 'outline') continue;
      final t = e.path.transform(m);
      canvas.drawPath(e.kind == 'dashed' ? _dash(t, 4, 4) : t, detailP);
    }
  }

  /// Designer's composition: shell, sleeves, neck cut + outline, then
  /// details and construction. The base `outline` is not drawn.
  void _drawComposed(Canvas canvas, String key, PlateView view, Float64List m) {
    final chosen = data.resolveStyles(styleIds);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = _ink
      ..strokeWidth = 1.5;
    final detailP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = _detailInk
      ..strokeWidth = 1.0;
    final white = Paint()..color = const Color(0x99FFFFFF);
    final sheet = Paint()..color = _film;
    final erase = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = _film
      ..strokeWidth = 3;

    void closed(Path p) {
      final t = p.transform(m);
      canvas.drawPath(t, white);
      canvas.drawPath(t, ink);
    }

    for (final p in view.shell) {
      closed(p);
    }
    final front = key == 'front';
    final sleeve = chosen['sleeve'];
    if (sleeve != null) {
      for (final e in (sleeve['paths'] as List? ?? const [])) {
        final role = (e as Map)['role'];
        final paths = _paths(e, data.grid);
        for (final p in paths) {
          if (role == 'outline' || role == 'outline_r') {
            closed(p);
          } else {
            canvas.drawPath(p.transform(m), detailP);
          }
        }
      }
    }
    final neck = chosen[front ? 'front_neck' : 'back_neck'];
    if (neck != null) {
      final entries = (neck['paths'] as List? ?? const []).cast<Map>();
      for (final e in entries.where((e) => e['role'] == 'cut')) {
        for (final p in _paths(e, data.grid)) {
          final t = p.transform(m);
          canvas.drawPath(t, sheet);
          canvas.drawPath(t, erase);
        }
      }
      for (final e in entries.where((e) => e['role'] != 'cut')) {
        final role = e['role'];
        for (final p in _paths(e, data.grid)) {
          final t = p.transform(m);
          if (role == 'outline' || role == 'outline_r') {
            canvas.drawPath(t, ink);
          } else {
            canvas.drawPath(t, detailP);
          }
        }
      }
    }
    // Base details that no variant owns: waist binding and apex crosses.
    final keep = front ? const {4, 6} : const {3};
    for (var i = 0; i < view.details.length; i++) {
      if (keep.contains(i)) {
        canvas.drawPath(view.details[i].transform(m), detailP);
      }
    }
    for (final p in view.dashed) {
      canvas.drawPath(_dash(p.transform(m), 4, 4), detailP);
    }
    final g = data.grid;
    for (final h in view.hooks) {
      final c = MatrixUtils.transformPoint(
        Matrix4.fromFloat64List(m),
        Offset(h.dx * g.width, h.dy * g.height),
      );
      canvas.drawCircle(c, 2.4, detailP);
    }
    final cons = chosen['construction'];
    final list = cons?[front ? 'front' : 'back'];
    if (list is List) {
      for (final e in list) {
        for (final p in _paths(e, data.grid)) {
          canvas.drawPath(p.transform(m), detailP);
        }
      }
    }
  }

  void _drawHighlight(
    Canvas canvas,
    PlateView view,
    Float64List m,
    Offset origin,
    double s,
    Size size,
  ) {
    final st = state!;
    final g = data.grid;
    final mat = Matrix4.fromFloat64List(m);
    Offset pt(Offset n) => MatrixUtils.transformPoint(
      mat,
      Offset(n.dx * g.width, n.dy * g.height),
    );

    Paint line(double w, [Color c = _blue]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w
      ..color = c;

    if (st.ghost != null) {
      canvas.drawPath(
        _dash(st.ghost!.transform(m), 5, 4),
        line(1.0, _detailInk),
      );
    }
    if (st.solid != null) {
      final p = st.solid!.transform(m);
      canvas.drawPath(p, line(9, _blue.withValues(alpha: 0.16)));
      canvas.drawPath(p, line(2.4));
    }
    if (st.dashed != null) {
      canvas.drawPath(_dash(st.dashed!.transform(m), 5, 4), line(2.4));
    }
    final dot = Paint()..color = _blue;
    for (final d in st.dots) {
      canvas.drawCircle(pt(d), 3.2, dot);
    }
    if (valueLabel != null && st.pill != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: valueLabel,
          style: const TextStyle(
            fontFamily: 'IBMPlexMono',
            fontWeight: FontWeight.w500,
            fontSize: 12.5,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 56);
      var c = pt(st.pill!);
      c = Offset(
        c.dx.clamp(32.0, math.max(32.0, size.width - 32)),
        c.dy.clamp(12.0, math.max(12.0, size.height - 12)),
      );
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: 64, height: 24),
        const Radius.circular(4),
      );
      canvas.drawRRect(r, Paint()..color = _blue);
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _drawCaption(Canvas canvas, String key, Offset topCentre, bool focused) {
    final label = key.isEmpty ? key : key[0].toUpperCase() + key.substring(1);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'IBMPlexSans',
          fontWeight: focused ? FontWeight.w600 : FontWeight.w400,
          fontSize: 12,
          color: focused ? _blue : _caption,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, topCentre - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(covariant _PlatePainter old) =>
      old.data != data ||
      old.state != state ||
      old.valueLabel != valueLabel ||
      old.variantIds != variantIds ||
      old.styleIds != styleIds;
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

/// Field keys used by the measurement form -> names used in the artwork file.
const Map<String, String> _artworkKeys = {
  'bust_round': 'bust',
  'waist_round': 'waist',
  'blouse_length': 'length',
  'sleeve_length': 'sleeve',
  'sleeve_round': 'sround',
  'armhole_round': 'armhole',
  'shoulder_to_apex': 'apex',
  'front_neck': 'fneck',
  'back_neck': 'bneck',
  'upper_chest': 'upper',
  'front_length': 'flen',
  'apex_to_apex': 'a2a',
  'across_back': 'xback',
  'underbust': 'under',
  'elbow_round': 'elbow',
  'sleeve_end_round': 'send',
  'hip_round': 'khip',
  'lehenga_length': 'klen',
  'ghera': 'kghera',
  'kali_count': 'kdepth',
};
