import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vesteera_desktop/shapes/shape_geometry.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';

/// Traces the outer outline of a PNG, JPEG or WebP and scales it so the
/// longest side is [longestMm].
///
/// Dark ink on a light ground, a light shape on a dark ground, and a shape
/// with transparency are all accepted. The tailor then sets the real size.
Future<List<Point2>> traceImageOutline(
  Uint8List bytes, {
  double longestMm = 80,
}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) {
      throw const FormatException('That image could not be read.');
    }
    return traceRgbaOutline(
      data.buffer.asUint8List(),
      image.width,
      image.height,
      longestMm: longestMm,
    );
  } finally {
    image.dispose();
  }
}

/// Same as [traceImageOutline], from already-decoded RGBA pixels.
List<Point2> traceRgbaOutline(
  Uint8List rgba,
  int width,
  int height, {
  double longestMm = 80,
}) {
  if (width < 2 || height < 2 || rgba.length < width * height * 4) {
    throw const FormatException('That image is too small to trace.');
  }
  final mask = _foregroundMask(rgba, width, height);
  final contour = _mooreContour(mask, width, height);
  if (contour.length < 8) {
    throw const FormatException(
      'No outline was found. Use a dark drawing on a light ground, '
      'or a PNG with a transparent background.',
    );
  }
  final simplified = simplifyRing(contour, 1.4);
  if (!isUsableOutline(simplified)) {
    throw const FormatException(
      'The traced outline is too small or broken. Try a clearer picture.',
    );
  }
  return scaleLongestSide(simplified, longestMm);
}

List<bool> _foregroundMask(Uint8List rgba, int width, int height) {
  var transparent = 0;
  var opaque = 0;
  var lumSum = 0.0;
  for (var i = 0; i < width * height; i++) {
    final a = rgba[i * 4 + 3];
    if (a < 16) {
      transparent++;
    } else {
      opaque++;
      lumSum += _luma(rgba, i);
    }
  }
  final useAlpha = transparent > width * height * 0.08 && opaque > 8;
  final mean = opaque == 0 ? 255.0 : lumSum / opaque;
  // Dark drawing on light paper is the common case.
  final darkIsInk = mean > 127;
  final mask = List<bool>.filled(width * height, false);
  for (var i = 0; i < width * height; i++) {
    final a = rgba[i * 4 + 3];
    if (useAlpha) {
      mask[i] = a >= 24;
    } else if (a < 16) {
      mask[i] = false;
    } else {
      final y = _luma(rgba, i);
      mask[i] = darkIsInk ? y < mean - 18 : y > mean + 18;
    }
  }
  return mask;
}

double _luma(Uint8List rgba, int i) {
  final o = i * 4;
  return 0.2126 * rgba[o] + 0.7152 * rgba[o + 1] + 0.0722 * rgba[o + 2];
}

/// Moore-neighbour tracing of the first outer contour, clockwise.
List<Point2> _mooreContour(List<bool> mask, int width, int height) {
  int idx(int x, int y) => y * width + x;
  bool on(int x, int y) =>
      x >= 0 && y >= 0 && x < width && y < height && mask[idx(x, y)];

  var startX = -1;
  var startY = -1;
  outer:
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (on(x, y) && !on(x - 1, y)) {
        startX = x;
        startY = y;
        break outer;
      }
    }
  }
  if (startX < 0) return const [];

  const dx = [1, 1, 0, -1, -1, -1, 0, 1];
  const dy = [0, 1, 1, 1, 0, -1, -1, -1];

  final contour = <Point2>[];
  var x = startX;
  var y = startY;
  var dir = 0; // entered from the west, search from the north-west
  final limit = width * height * 2;
  for (var step = 0; step < limit; step++) {
    contour.add(Point2(x: x.toDouble(), y: y.toDouble()));
    var found = false;
    // Start looking from the neighbour behind the previous direction.
    var search = (dir + 6) % 8;
    for (var k = 0; k < 8; k++) {
      final nd = (search + k) % 8;
      final nx = x + dx[nd];
      final ny = y + dy[nd];
      if (on(nx, ny)) {
        x = nx;
        y = ny;
        dir = nd;
        found = true;
        break;
      }
    }
    if (!found) break;
    if (x == startX && y == startY && contour.length > 2) break;
  }
  return contour;
}
