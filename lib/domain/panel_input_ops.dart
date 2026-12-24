import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// Field-by-field copies for the generated [PanelInput] type, which has no
/// `copyWith` of its own.
extension PanelInputOps on PanelInput {
  PanelInput copyWith({
    String? id,
    String? name,
    List<Point2>? stitchLine,
    double? seamAllowanceMm,
    List<Notch>? notches,
    GrainLine? grainline,
    List<Point2>? foldLine,
    String? label,
    int? cutCount,
    bool? mirror,
  }) {
    return PanelInput(
      id: id ?? this.id,
      name: name ?? this.name,
      stitchLine: stitchLine ?? this.stitchLine,
      seamAllowanceMm: seamAllowanceMm ?? this.seamAllowanceMm,
      notches: notches ?? this.notches,
      grainline: grainline ?? this.grainline,
      foldLine: foldLine ?? this.foldLine,
      label: label ?? this.label,
      cutCount: cutCount ?? this.cutCount,
      mirror: mirror ?? this.mirror,
    );
  }

  /// Replace one stitch-line vertex. Out-of-range indexes leave the panel alone.
  PanelInput withVertex(int index, Point2 point) {
    if (index < 0 || index >= stitchLine.length) {
      return this;
    }
    final next = List<Point2>.of(stitchLine);
    next[index] = point;
    return copyWith(stitchLine: next);
  }
}
