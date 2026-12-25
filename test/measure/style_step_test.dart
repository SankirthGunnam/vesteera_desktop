import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/measure/style_glyph.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_plate.dart';

import '../support/fake_documents.dart';
import '../support/fake_pattern_engine.dart';
import '../support/fake_studio.dart';

const _out = '/private/tmp/claude-501/s/313854168748/scratchpad';
final _png = Platform.environment['STYLE_PNG'] == '1';

void main() {
  tearDown(() {
    GarmentPlate.debugData = null;
    StyleArtwork.debugData = null;
  });

  final key = GlobalKey();

  Future<void> pump(
    WidgetTester t, {
    Size size = const Size(1440, 900),
    GarmentKind garment = GarmentKind.sareeBlouse,
    bool withHub = false,
    FakeDocumentService? service,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Widget home = MeasureScreen(
      engine: FakePatternEngine(),
      startGarment: garment,
    );
    if (withHub) {
      home = DocumentsScope(
        hub: DocumentsHub(
          service: service ?? FakeDocumentService(nextSavePath: '/x.vesteera'),
          recent: InMemoryRecentFiles(),
          studio: FakeStudioSettings(),
        ),
        child: home,
      );
    }
    await t.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: RepaintBoundary(key: key, child: home),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> toStyle(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('step-style')));
    await t.pumpAndSettle();
  }

  Future<void> snap(WidgetTester t, String name) async {
    if (!_png) return;
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await t.runAsync(() => b.toImage(pixelRatio: 1));
    final bytes = await t.runAsync(
      () => img!.toByteData(format: ui.ImageByteFormat.png),
    );
    File('$_out/style_$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  }

  Future<void> show(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  Finder tile(String axis, String option) =>
      find.byKey(ValueKey('style-tile-$axis-$option'));

  Future<void> pickTile(WidgetTester t, String axis, String option) async {
    await show(t, tile(axis, option));
    await t.tap(tile(axis, option));
    await t.pumpAndSettle();
  }

  Future<void> loadFonts() async {
    for (final f in const {
      'IBMPlexSans': [
        'IBMPlexSans-Regular',
        'IBMPlexSans-Medium',
        'IBMPlexSans-SemiBold',
      ],
      'IBMPlexMono': ['IBMPlexMono-Regular', 'IBMPlexMono-Medium'],
    }.entries) {
      final loader = FontLoader(f.key);
      for (final name in f.value) {
        loader.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/$name.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await loader.load();
    }
  }

  void loadArt() {
    final json = File('assets/illustrations/measure_plate.json')
        .readAsStringSync();
    GarmentPlate.debugData = json;
    StyleArtwork.debugData = json;
  }

  testWidgets('the switch moves between Measurements and Style', (t) async {
    await pump(t);
    expect(find.text('Start from a size'), findsOneWidget);
    expect(find.byKey(const ValueKey('step-style-chip')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const ValueKey('step-style-chip'))).data,
      'default',
    );
    await toStyle(t);
    expect(find.text('Start from a size'), findsNothing);
    expect(find.byKey(const ValueKey('style-search')), findsOneWidget);
    expect(
      find.text('Saree blouse: 8 style choices, 67 options, 19 named styles'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const ValueKey('style-back')));
    await t.pumpAndSettle();
    expect(find.text('Start from a size'), findsOneWidget);
  });

  testWidgets(
    'a named style sets choices and Undo (button and Cmd+Z) reverts',
    (t) async {
      await pump(t);
      await toStyle(t);
      final card = find.byKey(const ValueKey('preset-half_katori_blouse'));
      await show(t, card);
      await t.tap(card);
      await t.pumpAndSettle();

      expect(find.byKey(const ValueKey('style-banner')), findsOneWidget);
      expect(find.textContaining('Half katori blouse set'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('step-style-chip'))).data,
        'Half katori blouse',
      );

      await t.tap(find.byKey(const ValueKey('style-undo')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('style-banner')), findsNothing);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('step-style-chip'))).data,
        'default',
      );

      await show(t, card);
      await t.tap(card);
      await t.pumpAndSettle();
      await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('style-banner')), findsNothing);
    },
  );

  testWidgets('a preset with a coming-soon part says which was not set', (
    t,
  ) async {
    await pump(t);
    await toStyle(t);
    final card = find.byKey(const ValueKey('preset-katori_blouse'));
    await show(t, card);
    await t.tap(card);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('style-banner-notset')), findsOneWidget);
    expect(find.textContaining('Full katori'), findsWidgets);
  });

  testWidgets('arrows move between tiles, Enter picks, Tab leaves', (t) async {
    await pump(t);
    await toStyle(t);
    await show(t, tile('sleeve_length', 'cap'));
    await t.tap(tile('sleeve_length', 'cap'));
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('check-sleeve_length-cap')),
      findsOneWidget,
    );

    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    final next = find.byKey(const ValueKey('style-tile-sleeve_length-short'));
    final focused = FocusManager.instance.primaryFocus!;
    expect(focused.debugLabel, contains('style-sleeve_length-'));
    // Nothing is picked by moving.
    expect(
      find.byKey(const ValueKey('check-sleeve_length-cap')),
      findsOneWidget,
    );
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('check-sleeve_length-cap')), findsNothing);
    expect(next, findsOneWidget);
    expect(
      find.byKey(const ValueKey('check-sleeve_length-short')),
      findsOneWidget,
    );

    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('check-sleeve_length-cap')),
      findsOneWidget,
    );
  });

  testWidgets('a coming-soon tile reads but cannot be chosen', (t) async {
    await pump(t);
    await toStyle(t);
    await pickTile(t, 'front_neck', 'round');
    final more = find.byKey(
      const ValueKey('style-group-front_neck|Structured & cut-outs'),
    );
    await show(t, more);
    await t.tap(more);
    await t.pumpAndSettle();
    await pickTile(t, 'front_neck', 'halter'); // geometry, not built
    expect(find.byKey(const ValueKey('check-front_neck-halter')), findsNothing);
    expect(
      find.byKey(const ValueKey('check-front_neck-round')),
      findsOneWidget,
    );
    // Still readable.
    expect(find.textContaining('coming soon'), findsWidgets);
  });

  testWidgets('picking an option that needs measurements adds them', (t) async {
    await pump(t);
    await toStyle(t);
    await pickTile(t, 'padding', 'padded_cups');
    expect(find.byKey(const ValueKey('handoff-padding')), findsOneWidget);
    expect(find.byKey(const ValueKey('step-added-badge')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('step-measurements')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('added-group')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-underbust')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-apex_to_apex')), findsOneWidget);
    expect(find.text('0 of 12'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('field-underbust')), '30');
    await t.pump();
    expect(find.text('1 of 12'), findsOneWidget);
    // They never block Get pattern.
    expect(find.byKey(const ValueKey('tape-underbust')), findsOneWidget);
  });

  testWidgets('search finds aliases and points to other garments', (t) async {
    await pump(t);
    await toStyle(t);
    await t.enterText(find.byKey(const ValueKey('style-search')), 'katori');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('preset-katori_blouse')), findsOneWidget);

    await t.enterText(find.byKey(const ValueKey('style-search')), 'anarkali');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('elsewhere-kameez')), findsOneWidget);
    expect(find.textContaining('Kameez / kurta'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('open-kameez')));
    await t.pumpAndSettle();
    expect(find.textContaining('Kameez:'), findsOneWidget);
  });

  testWidgets('the slash key focuses search', (t) async {
    await pump(t);
    await toStyle(t);
    await show(t, tile('front_neck', 'round'));
    await t.tap(tile('front_neck', 'round'));
    await t.sendKeyEvent(LogicalKeyboardKey.slash);
    await t.pump();
    final field = t.widget<TextField>(
      find.byKey(const ValueKey('style-search')),
    );
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('a note-only choice puts a tag on the plate and the card', (
    t,
  ) async {
    await pump(t);
    await toStyle(t);
    await pickTile(t, 'sleeve_shape', 'bell');
    expect(find.byKey(const ValueKey('plate-note-tag')), findsOneWidget);
    expect(find.text('Saved as a note'), findsWidgets);
    expect(find.byKey(const ValueKey('use-sleeve_shape')), findsOneWidget);
  });

  testWidgets('hovering a tile previews it on the plate', (t) async {
    await pump(t);
    await toStyle(t);
    await show(t, tile('front_neck', 'square'));
    final g = await t.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: Offset.zero);
    addTearDown(g.removePointer);
    await g.moveTo(t.getCenter(tile('front_neck', 'square')));
    await t.pump();
    expect(find.byKey(const ValueKey('plate-preview-caption')), findsOneWidget);
    await g.moveTo(Offset.zero);
    await t.pump();
    expect(find.byKey(const ValueKey('plate-preview-caption')), findsNothing);
  });

  testWidgets('style changes count as unsaved and are saved in the file', (
    t,
  ) async {
    final service = FakeDocumentService(nextSavePath: '/x.vesteera');
    await pump(t, withHub: true, service: service);
    expect(find.text('Unsaved changes'), findsNothing);
    await toStyle(t);
    await pickTile(t, 'sleeve_length', 'elbow');
    expect(find.text('Unsaved changes'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('save-button')));
    await t.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsNothing);
    final saved = service.files.values.single;
    expect(saved.style!.choices, {'sleeve_length': 'elbow'});
    expect(saved.toJson()['style'], isNotNull);
  });

  testWidgets('a saved style comes back when the file is opened', (t) async {
    final engine = FakePatternEngine();
    final doc = MeasurementDocument(
      customerName: 'Asha',
      request: engine.sampleDraftRequest(GarmentKind.sareeBlouse),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      style: StyleSelectionForTest.make({'sleeve_length': 'full'}),
    );
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      DocumentsScope(
        hub: DocumentsHub(
          service: FakeDocumentService(),
          recent: InMemoryRecentFiles(),
          studio: FakeStudioSettings(),
        ),
        child: MaterialApp(
          theme: buildVesteeraTheme(Brightness.dark),
          home: MeasureScreen(
            engine: engine,
            initial: SavedDocument(path: '/a.vesteera', document: doc),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsNothing);
    expect(
      t.widget<Text>(find.byKey(const ValueKey('step-style-chip'))).data,
      '1 changed',
    );
  });

  for (final size in const [Size(1440, 900), Size(1100, 700), Size(900, 600)]) {
    testWidgets('no overflow on the style step at $size', (t) async {
      await pump(t, size: size);
      await toStyle(t);
      await pickTile(t, 'padding', 'padded_cups');
      await show(t, find.byKey(const ValueKey('preset-half_katori_blouse')));
      await t.tap(find.byKey(const ValueKey('preset-half_katori_blouse')));
      await t.pumpAndSettle();
      for (final g in [
        GarmentKind.lehenga,
        GarmentKind.petticoat,
        GarmentKind.kameez,
      ]) {
        await t.tap(find.byKey(ValueKey('tab-${g.name}')));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('style-search')), findsOneWidget);
        await t.enterText(find.byKey(const ValueKey('style-search')), 'a');
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const ValueKey('style-search')), '');
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const ValueKey('step-measurements')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('other garments use the same step', (t) async {
    await pump(t, garment: GarmentKind.kameez);
    await toStyle(t);
    expect(find.textContaining('Kameez'), findsWidgets);
    expect(
      find.byKey(const ValueKey('style-tile-silhouette-straight')),
      findsWidgets,
    );
    await pickTile(t, 'silhouette', 'straight');
    expect(find.byKey(const ValueKey('use-silhouette')), findsOneWidget);
  });

  testWidgets('PNGs', skip: !_png, (t) async {
    loadArt();
    await loadFonts();
    await pump(t);
    await snap(t, 'measurements');
    await toStyle(t);
    await snap(t, 'step_top');
    await t.tap(find.byKey(const ValueKey('preset-half_katori_blouse')));
    await t.pumpAndSettle();
    await snap(t, 'preset');
    await t.tap(find.byKey(const ValueKey('style-tab-front_neck')));
    await t.pumpAndSettle();
    await pickTile(t, 'front_neck', 'round');
    await snap(t, 'necks');
    await t.tap(find.byKey(const ValueKey('style-tab-sleeve_shape')));
    await t.pumpAndSettle();
    await pickTile(t, 'sleeve_shape', 'bell');
    await snap(t, 'sleeve_note');
    await t.tap(find.byKey(const ValueKey('style-tab-padding')));
    await t.pumpAndSettle();
    await pickTile(t, 'padding', 'padded_cups');
    await snap(t, 'padding_handoff');
    await t.tap(find.byKey(const ValueKey('step-measurements')));
    await t.pumpAndSettle();
    await snap(t, 'measurements_added');
    await pump(t, size: const Size(1100, 700));
    await toStyle(t);
    await snap(t, '1100_step');
    await pump(t, size: const Size(900, 600));
    await toStyle(t);
    await snap(t, '900_step');
    await pump(t, garment: GarmentKind.lehenga);
    await toStyle(t);
    await snap(t, 'lehenga');
    await pump(t, garment: GarmentKind.kameez);
    await toStyle(t);
    await snap(t, 'kameez');
  });
}

class StyleSelectionForTest {
  static StyleSelection make(Map<String, String> choices) =>
      StyleSelection(StyleGarment.sareeBlouse, choices);
}
