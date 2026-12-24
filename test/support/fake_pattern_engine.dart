import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/domain/piece_transform.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/table.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';

/// A stand-in for the Rust engine so the studio can be tested without loading
/// the native library.
///
/// The allowance here is a bounding-box expansion, not a true offset: these
/// tests cover app behaviour, and the real geometry is tested in Rust.
class FakePatternEngine implements PatternEngine {
  FakePatternEngine({
    this.fitsOnBed = true,
    this.gcode,
    this.piecesPerPage = 1000,
  });

  final bool fitsOnBed;

  /// What [buildPageGcode] returns. By default a comment naming the page,
  /// which has no moves.
  final String? gcode;

  /// How many pieces the fake puts on a page before starting the next, so
  /// tests can reach the multi-page flow without real packing.
  final int piecesPerPage;

  /// The table size the last layout or export was made for.
  double? lastTableWidth;
  double? lastTableHeight;

  int buildCalls = 0;

  /// The bed the last G-code plan was made for.
  MachineProfile? lastMachine;

  /// Seam allowance used the last time each panel id was built.
  final Map<String, double> allowanceById = <String, double>{};

  @override
  Panel2D buildPanel(PanelInput input) {
    buildCalls++;
    allowanceById[input.id] = input.seamAllowanceMm;
    final cutLine = _expand(input.stitchLine, input.seamAllowanceMm);
    return Panel2D(
      id: input.id,
      name: input.name,
      stitchLine: input.stitchLine,
      cutLine: cutLine,
      notches: input.notches,
      grainline: input.grainline,
      foldLine: input.foldLine,
      label: input.label,
      cutCount: input.cutCount,
      mirror: input.mirror,
      stitchLengthMm: _perimeter(input.stitchLine),
      cutLengthMm: _perimeter(cutLine),
    );
  }

  @override
  TableLayout tableLayout(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  }) {
    lastTableWidth = tableWidthMm;
    lastTableHeight = tableHeightMm;

    // One piece per copy, stacked down the page. Mirrored panels make a pair.
    final pieces = <PlacedPiece>[];
    var slot = 0;
    for (var index = 0; index < panels.length; index++) {
      final panel = panels[index];
      final total = panel.mirror
          ? (panel.cutCount < 2 ? 2 : panel.cutCount)
          : (panel.cutCount < 1 ? 1 : panel.cutCount);
      final bounds = _bounds(panel.stitchLine);
      final height = bounds.yMax - bounds.yMin;
      for (var copy = 0; copy < total; copy++) {
        final page = slot ~/ piecesPerPage;
        final row = slot % piecesPerPage;
        final mirrored = panel.mirror && copy.isOdd;
        final offsetY = row * (height + 50) - bounds.yMin;
        final raw = PlacedPiece(
          panel: panel,
          panelIndex: index,
          copyIndex: copy,
          copyTotal: total,
          mirrored: mirrored,
          rotated: false,
          sheet: page,
          offsetX: -bounds.xMin,
          offsetY: offsetY,
          bounds: bounds,
          fits: fitsOnBed,
        );
        final placed = placePanel(panel, raw);
        pieces.add(
          PlacedPiece(
            panel: Panel2D(
              id: placed.id,
              name: placed.name,
              stitchLine: placed.stitchLine,
              cutLine: placed.cutLine,
              notches: placed.notches,
              grainline: placed.grainline,
              foldLine: placed.foldLine,
              label: total > 1
                  ? '${panel.name}\n${copy + 1} of $total'
                  : panel.label,
              cutCount: 1,
              mirror: false,
              stitchLengthMm: placed.stitchLengthMm,
              cutLengthMm: placed.cutLengthMm,
            ),
            panelIndex: index,
            copyIndex: copy,
            copyTotal: total,
            mirrored: mirrored,
            rotated: false,
            sheet: page,
            offsetX: raw.offsetX,
            offsetY: raw.offsetY,
            bounds: _bounds(placed.stitchLine),
            fits: fitsOnBed,
          ),
        );
        slot++;
      }
    }

    return TableLayout(
      pieces: pieces,
      sheetCount: slot == 0 ? 1 : ((slot - 1) ~/ piecesPerPage) + 1,
      widthMm: tableWidthMm,
      heightMm: tableHeightMm,
    );
  }

  @override
  String exportSvg(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  }) {
    lastTableWidth = tableWidthMm;
    lastTableHeight = tableHeightMm;
    return 'svg:${panels.length}';
  }

  @override
  String exportDxf(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  }) {
    lastTableWidth = tableWidthMm;
    lastTableHeight = tableHeightMm;
    return 'dxf:${panels.length}';
  }

  @override
  List<Point2> notchPoints(Panel2D panel) => [
    for (final notch in panel.notches) _pointAlong(panel.stitchLine, notch.t),
  ];

  @override
  String panelLabel(Panel2D panel) => panel.label ?? panel.name;

  /// The job options the last plan was made with.
  JobOptions? lastOptions;

  @override
  ToolpathPlan planPage(
    List<Panel2D> panels, {
    required int page,
    required MachineProfile machine,
    MaterialProfile material = defaultMaterial,
    JobOptions options = defaultJobOptions,
  }) {
    lastMachine = machine;
    lastOptions = options;
    return ToolpathPlan(
      toolpaths: const [],
      totalLengthMm: 1200,
      estimatedTimeMin: 0.6,
      fitsOnBed: fitsOnBed,
      issues: fitsOnBed
          ? const <String>[]
          : const [
              'Front bodice is 420 x 600 mm, larger than the 300 x 200 mm cutting table',
            ],
    );
  }

  @override
  String buildPageGcode(
    List<Panel2D> panels, {
    required int page,
    required MachineProfile machine,
    MaterialProfile material = defaultMaterial,
    JobOptions options = defaultJobOptions,
  }) => gcode ?? '; fake gcode page ${page + 1}';

  @override
  DraftRequest sampleDraftRequest(GarmentKind garment) => DraftRequest(
    garment: garment,
    bustMm: 920,
    waistMm: 720,
    hipMm: 960,
    shoulderMm: 380,
    blouseLengthMm: 380,
    bustLevelMm: 250,
    sleeveLengthMm: 250,
    sleeveRoundMm: 280,
    frontNeckMm: 0,
    backNeckMm: 0,
    armholeDepthMm: 0,
    skirtLengthMm: 1050,
    kaliCount: 12,
    gheraMm: 3600,
    waistEaseMm: 40,
    panelCount: 8,
    beltWidthMm: 75,
    kameezLengthMm: 1020,
    acrossBackMm: 350,
    slitLengthMm: 0,
  );

  @override
  List<PanelInput> generateGarment(DraftRequest request) {
    if (request.bustMm <= 0 && request.garment == GarmentKind.sareeBlouse) {
      throw StateError('Bust must be greater than zero');
    }
    return [
      DraftController.blankPanel(
        name: 'Generated ${request.garment.name}',
        xOffset: 0,
      ),
    ];
  }

  static List<Point2> _expand(List<Point2> ring, double amount) {
    final bounds = _bounds(ring);
    return [
      Point2(x: bounds.xMin - amount, y: bounds.yMin - amount),
      Point2(x: bounds.xMax + amount, y: bounds.yMin - amount),
      Point2(x: bounds.xMax + amount, y: bounds.yMax + amount),
      Point2(x: bounds.xMin - amount, y: bounds.yMax + amount),
    ];
  }

  static Bounds _bounds(List<Point2> ring) {
    var xMin = double.infinity;
    var yMin = double.infinity;
    var xMax = -double.infinity;
    var yMax = -double.infinity;
    for (final point in ring) {
      if (point.x < xMin) xMin = point.x;
      if (point.y < yMin) yMin = point.y;
      if (point.x > xMax) xMax = point.x;
      if (point.y > yMax) yMax = point.y;
    }
    if (xMin > xMax) {
      return const Bounds(xMin: 0, yMin: 0, xMax: 0, yMax: 0);
    }
    return Bounds(xMin: xMin, yMin: yMin, xMax: xMax, yMax: yMax);
  }

  static double _perimeter(List<Point2> ring) {
    if (ring.length < 2) {
      return 0;
    }
    var total = 0.0;
    for (var i = 0; i < ring.length; i++) {
      final a = ring[i];
      final b = ring[(i + 1) % ring.length];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      total += (dx * dx + dy * dy).abs();
    }
    return total == 0 ? 0 : total;
  }

  static Point2 _pointAlong(List<Point2> ring, double t) {
    if (ring.isEmpty) {
      return const Point2(x: 0, y: 0);
    }
    final index = (t.clamp(0.0, 1.0) * (ring.length - 1)).floor();
    return ring[index];
  }
}
