import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// Where a gallery shape came from.
enum ShapeSource { builtin, drawn, uploaded }

/// One cuttable appliqué or motif: a closed stitch line the tailor can
/// stitch onto a dress after it is cut.
class CustomShape {
  const CustomShape({
    required this.id,
    required this.name,
    required this.source,
    required this.points,
    required this.updatedAt,
    this.imageFile,
    this.builtin = false,
  });

  final String id;
  final String name;
  final ShapeSource source;

  /// Closed stitch line in millimetres, origin at the bounding-box corner.
  final List<Point2> points;
  final DateTime updatedAt;

  /// Optional reference image stored beside the shape file.
  final String? imageFile;

  /// Built-in templates stay in the gallery even if the tailor never saved
  /// a copy. Saving an edit writes a new custom shape.
  final bool builtin;

  ShapeBounds get bounds => boundsOf(points);

  CustomShape copyWith({
    String? id,
    String? name,
    ShapeSource? source,
    List<Point2>? points,
    DateTime? updatedAt,
    String? imageFile,
    bool? builtin,
  }) {
    return CustomShape(
      id: id ?? this.id,
      name: name ?? this.name,
      source: source ?? this.source,
      points: points ?? this.points,
      updatedAt: updatedAt ?? this.updatedAt,
      imageFile: imageFile ?? this.imageFile,
      builtin: builtin ?? this.builtin,
    );
  }

  /// A panel the studio, table layout and laser job can cut.
  ///
  /// Appliqués are usually finished with a small turn-under, so the default
  /// allowance is 6 mm rather than a garment seam.
  PanelInput toPanel({double seamAllowanceMm = 6}) {
    final ring = normalizeOrigin(closeRing(points));
    final b = boundsOf(ring);
    final cx = (b.minX + b.maxX) / 2;
    final inset = b.height > 16 ? 6.0 : b.height * 0.2;
    return PanelInput(
      id: id,
      name: name,
      stitchLine: ring,
      seamAllowanceMm: seamAllowanceMm,
      notches: const [],
      grainline: GrainLine(
        start: Point2(x: cx, y: b.minY + inset),
        end: Point2(x: cx, y: b.maxY - inset),
      ),
      label: name,
      cutCount: 1,
      mirror: false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'source': source.name,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (imageFile != null) 'imageFile': imageFile,
    'points': [
      for (final p in points) [p.x, p.y],
    ],
  };

  static CustomShape fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'];
    if (rawPoints is! List || rawPoints.length < 3) {
      throw const FormatException('This shape file has no outline.');
    }
    final points = <Point2>[];
    for (final item in rawPoints) {
      if (item is! List || item.length < 2) {
        throw const FormatException('This shape file has a damaged outline.');
      }
      points.add(
        Point2(x: (item[0] as num).toDouble(), y: (item[1] as num).toDouble()),
      );
    }
    final sourceName = json['source'] as String? ?? 'drawn';
    final source = ShapeSource.values.firstWhere(
      (s) => s.name == sourceName,
      orElse: () => ShapeSource.drawn,
    );
    return CustomShape(
      id: json['id'] as String? ?? '',
      name: (json['name'] as String? ?? 'Shape').trim(),
      source: source,
      points: closeRing(points),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      imageFile: json['imageFile'] as String?,
    );
  }
}
