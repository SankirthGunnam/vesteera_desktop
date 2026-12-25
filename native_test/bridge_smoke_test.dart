import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/src/rust/api/drafting.dart';
import 'package:vesteera_desktop/src/rust/api/pattern.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/frb_generated.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// Drives the real Rust library through the generated bindings.
///
/// This lives outside `test/` because it needs the compiled native library,
/// which only exists after `cargo build` in `rust/`. Run it with:
///
///   flutter test native_test/bridge_smoke_test.dart
void main() {
  final libraryFile = File(
    Platform.isWindows
        ? 'rust/target/debug/rust_lib_vesteera_desktop.dll'
        : 'rust/target/debug/librust_lib_vesteera_desktop.so',
  );

  setUpAll(() async {
    expect(
      libraryFile.existsSync(),
      isTrue,
      reason: 'Run `cargo build` inside rust/ before this test.',
    );
    await RustLib.init(externalLibrary: ExternalLibrary.open(libraryFile.path));
  });

  PanelInput square({double allowance = 10}) => PanelInput(
    id: 'p1',
    name: 'Test panel',
    stitchLine: [
      Point2(x: 0, y: 0),
      Point2(x: 100, y: 0),
      Point2(x: 100, y: 100),
      Point2(x: 0, y: 100),
    ],
    seamAllowanceMm: allowance,
    notches: [Notch(t: 0.25, id: 'hip')],
    grainline: GrainLine(start: Point2(x: 50, y: 20), end: Point2(x: 50, y: 80)),
    foldLine: null,
    label: null,
    cutCount: 2,
    mirror: true,
  );

  test('builds a panel and generates its seam allowance', () {
    final panel = buildPanel(input: square());
    expect(panel.stitchLine.length, 4);
    expect(panel.cutLine.length, 4);
    // A 100 x 100 stitch square grows to 120 x 120 with a 10 mm allowance.
    expect(panel.stitchLengthMm, closeTo(400, 1e-6));
    expect(panel.cutLengthMm, closeTo(480, 1e-6));
  });

  test('zero allowance leaves the cut line on the stitch line', () {
    final panel = buildPanel(input: square(allowance: 0));
    expect(panel.cutLengthMm, closeTo(panel.stitchLengthMm, 1e-6));
  });

  test('resolves notch positions around the seam perimeter', () {
    final points = notchPoints(panel: buildPanel(input: square()));
    expect(points, hasLength(1));
    // A quarter of a 400 mm seam is 100 mm along: the end of the bottom edge.
    expect(points.first.x, closeTo(100, 1e-6));
    expect(points.first.y, closeTo(0, 1e-6));
  });

  test('labels report cut count and mirroring on one line', () {
    final label = panelLabel(panel: buildPanel(input: square()));
    final lines = label.split('\n');
    expect(lines.first, 'Test panel');
    // Mirroring must not print a second, contradictory cutting instruction.
    expect(lines, hasLength(2));
    expect(lines.last, 'Cut 2 (mirrored)');
  });

  test('writes a layered 1:1 SVG sheet', () {
    final svg = exportSvg(
      panels: [buildPanel(input: square())],
      tableWidthMm: defaultMachine.bedWidthMm,
      tableHeightMm: defaultMachine.bedHeightMm,
    );
    // The file is the cutting table, 1:1.
    expect(svg, contains('width="900.00mm"'));
    expect(svg, contains('viewBox="0 0 900.00 600.00"'));
    expect(svg, contains('layer-stitch'));
    expect(svg, contains('layer-allowance'));
    expect(svg, contains('class="table"'));
  });

  test('writes a millimetre DXF sheet', () {
    final dxf = exportDxf(
      panels: [buildPanel(input: square())],
      tableWidthMm: defaultMachine.bedWidthMm,
      tableHeightMm: defaultMachine.bedHeightMm,
    );
    expect(dxf, contains('LWPOLYLINE'));
    expect(dxf, contains(r'$INSUNITS'));
    expect(dxf.trimRight(), endsWith('EOF'));
  });

  test('plans laser toolpaths inside the bed', () {
    final panel = buildPanel(input: square());
    final plan = planToolpaths(
      panel: panel,
      machine: defaultMachine,
      material: defaultMaterial,
    );
    expect(plan.fitsOnBed, isTrue, reason: plan.issues.join('; '));
    expect(plan.toolpaths, isNotEmpty);
    expect(plan.totalLengthMm, greaterThan(0));
  });

  test('writes GRBL job files with a safe header and footer', () {
    final gcode = generateGcode(
      panel: buildPanel(input: square()),
      machine: defaultMachine,
      material: defaultMaterial,
    );
    expect(gcode, contains('G21 ; millimeters'));
    expect(gcode, contains('G90 ; absolute positioning'));
    expect(gcode.trimRight(), endsWith('M2 ; end program'));
    // The laser must be off before the first rapid move.
    expect(gcode.indexOf('M5'), lessThan(gcode.indexOf('G0')));
  });

  test('drafts a saree blouse from the sample measurements', () {
    final panels = generateGarment(
      request: sampleDraftRequest(garment: GarmentKind.sareeBlouse),
    );
    expect(panels.map((panel) => panel.name), contains('Blouse front'));
    expect(panels.first.stitchLine.length, greaterThan(8));
  });

  test('sheet layout covers every exported panel', () {
    final layout = sheetLayout(panels: [buildPanel(input: square())]);
    expect(layout.placements, hasLength(1));
    expect(layout.widthMm, greaterThan(0));
    expect(layout.heightMm, greaterThan(0));
  });
}