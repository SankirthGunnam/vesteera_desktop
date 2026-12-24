import 'package:flutter/foundation.dart';

/// A toggleable production layer on the drafting sheet.
///
/// The names match the layer ids written by the SVG and DXF exporters, so a
/// hidden layer on screen corresponds to a layer in the file.
enum PatternLayer {
  stitch('Stitch line'),
  allowance('Seam allowance'),
  notches('Notches'),
  grainline('Grainline'),
  fold('Fold line'),
  labels('Labels');

  const PatternLayer(this.label);

  final String label;
}

/// Which layers are currently hidden.
@immutable
class LayerVisibility {
  const LayerVisibility({this.hidden = const {}});

  final Set<PatternLayer> hidden;

  bool isVisible(PatternLayer layer) => !hidden.contains(layer);

  LayerVisibility toggle(PatternLayer layer) {
    final next = Set<PatternLayer>.of(hidden);
    if (!next.remove(layer)) {
      next.add(layer);
    }
    return LayerVisibility(hidden: next);
  }

  /// Exporters always write every layer; this is a view-only concern.
  static const LayerVisibility all = LayerVisibility();
}
