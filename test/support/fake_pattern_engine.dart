import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';

/// A stand-in for the Rust engine so the studio can be tested without loading
/// the native library.
///
/// The allowance here is a bounding-box expansion, not a true offset: these
/// tests cover app behaviour, and the real geometry is tested in Rust.
class FakePatternEngine implements PatternEngine {
  FakePatternEngine({this.fitsOnBed = true});

  final bool fitsOnBed;

  int buildCalls = 0;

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
  SheetLayout layoutPanels(List<Panel2D> panels) {
    final placements = <Placement>[];
    var y = 0.0;
    var width = 100.0;
    for (final panel in panels) {
      final bounds = _bounds(panel.stitchLine);
      placements.add(
        Placement(offsetX: 0, offsetY: y, bounds: bounds),
      );
      y += (bounds.yMax - bounds.yMin) + 50;
      final panelWidth = bounds.xMax - bounds.xMin;
      if (panelWidth > width) {
        width = panelWidth;
      }
    }
    return SheetLayout(
      placements: placements,
      widthMm: width,
      heightMm: y == 0 ? 800 : y,
    );
  }

  @override
  String exportSvg(List<Panel2D> panels) => 'svg:${panels.length}';

  @override
  String exportDxf(List<Panel2D> panels) => 'dxf:${panels.length}';

  @override
  List<Point2> notchPoints(Panel2D panel) => [
    for (final notch in panel.notches)
      _pointAlong(panel.stitchLine, notch.t),
  ];

  @override
  String panelLabel(Panel2D panel) => panel.label ?? panel.name;

  @override
  ToolpathPlan planGcode(
    Panel2D panel, {
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  }) => ToolpathPlan(
    toolpaths: const [],
    totalLengthMm: 1200,
    estimatedTimeMin: 0.6,
    fitsOnBed: fitsOnBed,
    issues: fitsOnBed
        ? const <String>[]
        : const ['X maximum 420.00 exceeds bed width 300.00'],
  );

  @override
  String buildGcode(
    Panel2D panel, {
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  }) => '; fake gcode for ${panel.id}';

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
      DraftController.blankPanel(name: 'Generated ${request.garment.name}', xOffset: 0),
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