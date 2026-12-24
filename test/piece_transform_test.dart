import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/domain/piece_transform.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/src/rust/table.dart';

Panel2D _panel() => Panel2D(
  id: 'p',
  name: 'P',
  stitchLine: const [
    Point2(x: 0, y: 0),
    Point2(x: 40, y: 0),
    Point2(x: 40, y: 60),
    Point2(x: 0, y: 60),
  ],
  cutLine: const [
    Point2(x: -5, y: -5),
    Point2(x: 45, y: -5),
    Point2(x: 45, y: 65),
    Point2(x: -5, y: 65),
  ],
  notches: const [Notch(t: 0.1, id: 'n')],
  grainline: const GrainLine(
    start: Point2(x: 20, y: 5),
    end: Point2(x: 20, y: 55),
  ),
  foldLine: null,
  label: null,
  cutCount: 2,
  mirror: true,
  stitchLengthMm: 200,
  cutLengthMm: 240,
);

PlacedPiece _piece({
  bool mirrored = false,
  bool rotated = false,
  double dx = 30,
  double dy = 70,
}) => PlacedPiece(
  panel: _panel(),
  panelIndex: 0,
  copyIndex: 0,
  copyTotal: 2,
  mirrored: mirrored,
  rotated: rotated,
  sheet: 0,
  offsetX: dx,
  offsetY: dy,
  bounds: const Bounds(xMin: 0, yMin: 0, xMax: 0, yMax: 0),
  fits: true,
);

void main() {
  test('a plain piece is only shifted', () {
    final placed = placePanel(_panel(), _piece());
    expect(placed.stitchLine.first, const Point2(x: 30, y: 70));
    expect(placed.stitchLine[2], const Point2(x: 70, y: 130));
    expect(placed.cutCount, 1);
    expect(placed.mirror, isFalse);
  });

  test(
    'a mirrored piece flips left to right and keeps its first vertex first',
    () {
      final placed = placePanel(_panel(), _piece(mirrored: true));
      expect(placed.stitchLine.first, const Point2(x: 30, y: 70));
      // The old second vertex (40, 0) is now last, at x = -40.
      expect(placed.stitchLine.last, const Point2(x: -10, y: 70));
      // Notch positions run the other way round the ring.
      expect(placed.notches.single.t, closeTo(0.9, 1e-9));
    },
  );

  test('a rotated piece turns a quarter turn clockwise on screen', () {
    final placed = placePanel(_panel(), _piece(rotated: true, dx: 100, dy: 0));
    // (40, 0) turns to (0, 40), then shifts by the offset.
    expect(placed.stitchLine[1], const Point2(x: 100, y: 40));
    expect(placed.grainline!.start, const Point2(x: 95, y: 20));
  });

  test(
    'a point on the table maps back to the pattern, for every orientation',
    () {
      for (final mirrored in [false, true]) {
        for (final rotated in [false, true]) {
          final piece = _piece(mirrored: mirrored, rotated: rotated);
          final original = _panel().stitchLine[2];
          final onTable = placePanel(_panel(), piece).stitchLine[2];
          final back = panelPointFor(piece, Offset(onTable.x, onTable.y));
          expect(
            back.x,
            closeTo(original.x, 1e-9),
            reason: 'mirrored=$mirrored rotated=$rotated',
          );
          expect(
            back.y,
            closeTo(original.y, 1e-9),
            reason: 'mirrored=$mirrored rotated=$rotated',
          );
        }
      }
    },
  );
}
