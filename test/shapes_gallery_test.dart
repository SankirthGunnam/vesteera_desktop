import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/garments_screen.dart';
import 'package:vesteera_desktop/shapes/shape_import.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/shapes/svg_import.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

void main() {
  Future<void> pump(
    WidgetTester t, {
    ShapeLibrary? library,
    String? uploadPath,
    Future<ImportedShape> Function(String path)? importFile,
  }) async {
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: Scaffold(
          body: GarmentsScreen(
            onStartGarment: (_) {},
            shapes: library,
            pickShapeFile: uploadPath == null ? null : () async => uploadPath,
            importShapeFile: importFile,
          ),
        ),
      ),
    );
  }

  testWidgets('the Shapes tab shows the motif gallery and upload actions', (
    t,
  ) async {
    await pump(t, library: MemoryShapeLibrary());
    await t.tap(find.byKey(const ValueKey('garments-tab-shapes')));
    await t.pumpAndSettle();
    expect(find.text('Shapes'), findsWidgets);
    expect(find.text('New shape'), findsOneWidget);
    expect(find.text('Upload shape or PNG'), findsOneWidget);
    expect(find.text('Circle'), findsOneWidget);
    expect(find.text('Paisley'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping a template opens that shape', (t) async {
    String? opened;
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: Scaffold(
          body: GarmentsScreen(
            onStartGarment: (_) {},
            shapes: MemoryShapeLibrary(),
            onOpenShape: (shape) => opened = shape.name,
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const ValueKey('garments-tab-shapes')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('shape-builtin-circle')));
    await t.pump();
    expect(opened, 'Circle');
  });

  testWidgets('search filters the gallery', (t) async {
    await pump(t, library: MemoryShapeLibrary());
    await t.tap(find.byKey(const ValueKey('garments-tab-shapes')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('shape-search')), 'pais');
    await t.pumpAndSettle();
    expect(find.text('Paisley'), findsOneWidget);
    expect(find.text('Circle'), findsNothing);
  });

  testWidgets('uploading an SVG adds it to the gallery', (t) async {
    const svg = '<svg><polygon points="10,10 80,20 50,90 12,70"/></svg>';
    final library = MemoryShapeLibrary();
    await pump(
      t,
      library: library,
      uploadPath: 'leaf.svg',
      importFile: (_) async =>
          ImportedShape(name: 'leaf', points: importSvgOutline(svg)),
    );
    await t.tap(find.byKey(const ValueKey('garments-tab-shapes')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('shape-upload')));
    await t.pump();
    await t.pump();
    expect(find.text('Add this shape'), findsOneWidget);
    await t.tap(find.text('Add to gallery'));
    await t.pump();
    expect(library.shapes.any((s) => s.name == 'leaf' && !s.builtin), isTrue);
    expect(find.text('leaf'), findsOneWidget);
  });
}
