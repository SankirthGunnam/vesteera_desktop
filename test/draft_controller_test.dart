import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';

import 'support/fake_pattern_engine.dart';

void main() {
  late FakePatternEngine engine;

  setUp(() => engine = FakePatternEngine());

  test('starts with a front and back bodice, front selected', () {
    final controller = DraftController(engine);
    expect(controller.panels, hasLength(2));
    expect(controller.selectedIndex, 0);
    expect(controller.panels.first.name, 'Front bodice');
    expect(controller.hasPanels, isTrue);
  });

  test('resolves notch points and labels for every panel', () {
    final controller = DraftController(engine);
    expect(controller.resolved, hasLength(2));
    expect(controller.resolved.first.label, 'Front bodice');
  });

  test('changing the seam allowance rebuilds through the engine', () {
    final controller = DraftController(engine);
    final before = controller.selectedPanel!;

    controller.setSeamAllowance(15);

    expect(engine.allowanceById['panel-front-bodice'], 15);
    expect(engine.buildCalls, greaterThan(2));
    final after = controller.selectedPanel!;
    expect(after.cutLengthMm, greaterThan(before.cutLengthMm));
  });

  test('seam allowance is clamped to a workable range', () {
    final controller = DraftController(engine);
    controller.setSeamAllowance(999);
    expect(controller.selectedInput!.seamAllowanceMm, 50);
    controller.setSeamAllowance(-10);
    expect(controller.selectedInput!.seamAllowanceMm, 0);
  });

  test('cut count is clamped to at least one', () {
    final controller = DraftController(engine);
    controller.setCutCount(0);
    expect(controller.selectedInput!.cutCount, 1);
    controller.setCutCount(4);
    expect(controller.selectedInput!.cutCount, 4);
  });

  test('renaming ignores blank input', () {
    final controller = DraftController(engine);
    controller.rename('   ');
    expect(controller.selectedPanel!.name, 'Front bodice');
    controller.rename('Yoke');
    expect(controller.selectedPanel!.name, 'Yoke');
  });

  test('adding a panel appends and selects it', () {
    final controller = DraftController(engine);
    controller.addPanel();
    expect(controller.panels, hasLength(3));
    expect(controller.selectedIndex, 2);
    expect(controller.selectedPanel!.name, 'Panel 3');
  });

  test('deleting the last panel leaves an empty document', () {
    final controller = DraftController(engine);
    controller.removeSelected();
    expect(controller.panels, hasLength(1));
    controller.removeSelected();
    expect(controller.panels, isEmpty);
    expect(controller.selectedIndex, isNull);
    expect(controller.hasPanels, isFalse);
  });

  test('layers toggle independently of the document', () {
    final controller = DraftController(engine);
    expect(controller.layers.isVisible(PatternLayer.notches), isTrue);
    controller.toggleLayer(PatternLayer.notches);
    expect(controller.layers.isVisible(PatternLayer.notches), isFalse);
    expect(controller.panels, hasLength(2));
  });

  test('exports delegate to the engine with every panel', () {
    final controller = DraftController(engine);
    expect(controller.exportSvg(), 'svg:2');
    expect(controller.exportDxf(), 'dxf:2');
  });

  test('gcode planning reports the selected panel', () {
    final controller = DraftController(engine);
    final plan = controller.planSelectedGcode();
    expect(plan, isNotNull);
    expect(plan!.fitsOnBed, isTrue);
    expect(controller.buildSelectedGcode(), contains('panel-front-bodice'));
  });

  test('an oversized panel surfaces the bed issues', () {
    final controller = DraftController(FakePatternEngine(fitsOnBed: false));
    final plan = controller.planSelectedGcode()!;
    expect(plan.fitsOnBed, isFalse);
    expect(plan.issues, isNotEmpty);
  });

  test('resolved panels carry the sheet placement used by export', () {
    final controller = DraftController(engine);
    expect(controller.resolved, hasLength(2));
    expect(controller.resolved.first.placement, controller.layout.placements.first);
    expect(controller.resolved.last.placement, controller.layout.placements.last);
  });

  test('moving a vertex rebuilds the panel through the engine', () {
    final controller = DraftController(engine);
    final before = controller.selectedPanel!.stitchLengthMm;

    controller.moveSelectedVertex(1, const Point2(x: 200, y: 0));

    expect(controller.selectedInput!.stitchLine[1], const Point2(x: 200, y: 0));
    expect(controller.selectedPanel!.stitchLengthMm, isNot(before));
    expect(engine.buildCalls, greaterThan(2));
  });

  test('typed vertex coordinates personalize a generated point', () {
    final controller = DraftController(engine);
    controller.selectVertex(0);
    controller.setSelectedVertex(x: 12, y: 34);
    expect(controller.selectedInput!.stitchLine.first.x, 12);
    expect(controller.selectedInput!.stitchLine.first.y, 34);
  });

  test('a vertex drag freezes the sheet layout until the drag ends', () {
    final controller = DraftController(engine);
    final frozen = controller.layout;

    controller.beginGeometryEdit();
    controller.moveSelectedVertex(2, const Point2(x: 800, y: 900));
    expect(controller.layout, frozen);

    controller.endGeometryEdit();
    expect(controller.layout.heightMm, isNot(frozen.heightMm));
  });
}