import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Maps pattern millimetres to canvas pixels.
///
/// Panels are drafted in millimetres; the canvas paints in pixels. Keeping both
/// directions in one immutable value avoids scattering conversions through the
/// painter and gesture handlers.
@immutable
class SheetViewport {
  const SheetViewport({
    required this.scale,
    required this.origin,
    this.minScale = 0.2,
    this.maxScale = 40.0,
  });

  /// Pixels per millimetre.
  final double scale;

  /// Canvas position of pattern coordinate (0, 0).
  final Offset origin;

  final double minScale;
  final double maxScale;

  static const double defaultZoomStep = 1.15;

  Offset toPixels(Offset millimetres) => origin + millimetres * scale;

  Offset toMillimetres(Offset pixels) => (pixels - origin) / scale;

  /// Fit [bounds] (in millimetres) into [canvas], leaving [padding] pixels.
  static SheetViewport fit({
    required Size canvas,
    required Rect bounds,
    double padding = 48.0,
  }) {
    final usableWidth = math.max(canvas.width - padding * 2, 1.0);
    final usableHeight = math.max(canvas.height - padding * 2, 1.0);

    final width = bounds.width <= 0 ? 1.0 : bounds.width;
    final height = bounds.height <= 0 ? 1.0 : bounds.height;

    final scale = math.min(usableWidth / width, usableHeight / height);

    // Centre what is left over, so a narrow sheet does not hug one edge.
    final spareX = (usableWidth - width * scale) / 2;
    final spareY = (usableHeight - height * scale) / 2;

    return SheetViewport(
      scale: scale,
      origin: Offset(
        padding + spareX - bounds.left * scale,
        padding + spareY - bounds.top * scale,
      ),
    );
  }

  /// Zoom around a canvas point, keeping the millimetre under it fixed.
  SheetViewport zoomedAt(Offset focalPixels, double factor) {
    final nextScale = (scale * factor).clamp(minScale, maxScale);
    if (nextScale == scale) {
      return this;
    }
    final anchor = toMillimetres(focalPixels);
    return SheetViewport(
      scale: nextScale,
      origin: focalPixels - anchor * nextScale,
      minScale: minScale,
      maxScale: maxScale,
    );
  }

  SheetViewport panBy(Offset deltaPixels) => SheetViewport(
    scale: scale,
    origin: origin + deltaPixels,
    minScale: minScale,
    maxScale: maxScale,
  );

  /// Millimetre rectangle currently visible on [canvas].
  Rect visibleMillimetres(Size canvas) {
    final topLeft = toMillimetres(Offset.zero);
    final bottomRight = toMillimetres(Offset(canvas.width, canvas.height));
    return Rect.fromPoints(topLeft, bottomRight);
  }

  @override
  bool operator ==(Object other) =>
      other is SheetViewport &&
      other.scale == scale &&
      other.origin == origin &&
      other.minScale == minScale &&
      other.maxScale == maxScale;

  @override
  int get hashCode => Object.hash(scale, origin, minScale, maxScale);
}
