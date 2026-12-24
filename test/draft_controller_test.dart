import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';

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

  test(
    'exports delegate to the engine with every panel and the table size',
    () {
      final controller = DraftController(engine);
      expect(controller.exportSvg(), 'svg:2');
      expect(controller.exportDxf(), 'dxf:2');
      expect(engine.lastTableWidth, controller.machine.bedWidthMm);
    },
  );

  test('a page job is planned and built for the chosen page', () {
    final controller = DraftController(engine);
    expect(controller.planPage(0).fitsOnBed, isTrue);
    expect(controller.buildPageGcode(1), contains('page 2'));
  });

  test('only the contour is cut unless marks or punches are asked for', () {
    final controller = DraftController(engine);
    controller.planPage(0);
    expect(engine.lastOptions!.scoreMarks, isFalse);
    expect(engine.lastOptions!.punchNotches, isFalse);

    controller.jobOptions = const JobOptions(
      scoreMarks: true,
      punchNotches: false,
    );
    controller.planPage(0);
    expect(engine.lastOptions!.scoreMarks, isTrue);
  });

  test('an oversized piece surfaces the table issues', () {
    final controller = DraftController(FakePatternEngine(fitsOnBed: false));
    expect(controller.planPage(0).fitsOnBed, isFalse);
    expect(controller.oversizePanels, isNotEmpty);
  });

  test('every copy and mirrored side is a separate piece', () {
    final controller = DraftController(engine);
    final panels = controller.panels.length;
    expect(controller.resolved.length, greaterThanOrEqualTo(panels));
    for (var i = 0; i < panels; i++) {
      final copies = controller.resolved
          .where((r) => r.panelIndex == i)
          .toList();
      expect(copies, hasLength(copies.first.copyTotal));
      expect(
        [for (final c in copies) c.copyIndex],
        [for (var k = 0; k < copies.length; k++) k],
      );
    }
  });

  test('pieces spill onto more pages when the table is full', () {
    final controller = DraftController(FakePatternEngine(piecesPerPage: 1));
    expect(controller.pageCount, controller.resolved.length);
    expect(controller.piecesOnPage(0), hasLength(1));
    expect(controller.tableView.pageCount, controller.pageCount);
  });

  test('a new table size lays the pieces out again', () async {
    final settings = MachineSettings();
    final controller = DraftController(engine, settings: settings);
    await settings.setBed(widthMm: 900, heightMm: 600);
    expect(controller.layout.widthMm, 900);
    expect(controller.layout.heightMm, 600);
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
    expect(controller.layout, isNot(same(frozen)));
  });

  group('undo and redo', () {
    test('undo restores a moved vertex and redo moves it again', () {
      final controller = DraftController(engine);
      final original = controller.selectedInput!.stitchLine[2];

      controller.selectVertex(2);
      controller.moveSelectedVertex(2, const Point2(x: 7, y: 8));
      expect(controller.canUndo, isTrue);

      controller.undo();
      expect(controller.selectedInput!.stitchLine[2], original);
      expect(controller.canRedo, isTrue);

      controller.redo();
      expect(controller.selectedInput!.stitchLine[2], const Point2(x: 7, y: 8));
    });

    test('a whole drag is one undo step', () {
      final controller = DraftController(engine);
      final original = controller.selectedInput!.stitchLine[1];

      controller.beginGeometryEdit();
      for (var x = 1; x <= 20; x++) {
        controller.moveSelectedVertex(1, Point2(x: x * 10.0, y: 5));
      }
      controller.endGeometryEdit();

      controller.undo();
      expect(controller.selectedInput!.stitchLine[1], original);
      expect(controller.canUndo, isFalse);
    });

    test('a drag that changes nothing leaves no undo step', () {
      final controller = DraftController(engine);
      controller.beginGeometryEdit();
      controller.endGeometryEdit();
      expect(controller.canUndo, isFalse);
    });

    test('a slider gesture grouped with beginEditGroup is one step', () {
      final controller = DraftController(engine);
      controller.beginEditGroup();
      for (final value in [11.0, 12.0, 13.0, 14.0]) {
        controller.setSeamAllowance(value);
      }
      controller.endEditGroup();

      controller.undo();
      expect(controller.selectedInput!.seamAllowanceMm, 10);
      expect(controller.canUndo, isFalse);
    });

    test('deleting a panel can be undone', () {
      final controller = DraftController(engine);
      controller.removeSelected();
      expect(controller.panels, hasLength(1));

      controller.undo();
      expect(controller.panels, hasLength(2));
      expect(controller.selectedPanel!.name, 'Front bodice');
    });

    test('a new edit after undo clears redo', () {
      final controller = DraftController(engine);
      controller.setSeamAllowance(20);
      controller.undo();
      expect(controller.canRedo, isTrue);

      controller.setSeamAllowance(25);
      expect(controller.canRedo, isFalse);
    });

    test('generating a new document starts a fresh history', () {
      final controller = DraftController(engine);
      controller.setSeamAllowance(20);
      controller.replacePanels(DraftController.defaultPanels());
      expect(controller.canUndo, isFalse);
    });
  });

  group('vertex selection', () {
    test('adding or deleting a panel clears a stale vertex selection', () {
      final controller = DraftController(engine);
      controller.selectVertex(3);
      expect(controller.selectedVertex, 3);

      controller.addPanel();
      expect(controller.selectedVertex, isNull);

      controller.selectVertex(1);
      controller.removeSelected();
      expect(controller.selectedVertex, isNull);
    });

    test('undo clears the vertex selection', () {
      final controller = DraftController(engine);
      controller.selectVertex(0);
      controller.moveSelectedVertex(0, const Point2(x: 1, y: 1));
      controller.undo();
      expect(controller.selectedVertex, isNull);
    });

    test('nudging moves the selected vertex by the given millimetres', () {
      final controller = DraftController(engine);
      controller.selectVertex(0);
      final before = controller.selectedInput!.stitchLine[0];

      controller.nudgeSelectedVertex(1, -10);

      final after = controller.selectedInput!.stitchLine[0];
      expect(after.x, before.x + 1);
      expect(after.y, before.y - 10);
    });

    test('nudging with no vertex selected does nothing', () {
      final controller = DraftController(engine);
      controller.nudgeSelectedVertex(5, 5);
      expect(controller.canUndo, isFalse);
    });
  });
}
