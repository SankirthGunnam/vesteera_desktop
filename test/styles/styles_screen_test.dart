import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/measure/style_glyph.dart';
import 'package:vesteera_desktop/screens/garments_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

final _png = Platform.environment['STYLE_PNG'] == '1';

void main() {
  tearDown(() => StyleArtwork.debugData = null);

  Future<List<(GarmentKind, StyleSelection)>> pump(
    WidgetTester t, {
    Size size = const Size(1440, 900),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final started = <(GarmentKind, StyleSelection)>[];
    await t.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: Scaffold(
          body: GarmentsScreen(
            onStartGarment: (_) {},
            onStartWithStyle: (g, s) => started.add((g, s)),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const ValueKey('garments-tab-styles')));
    await t.pumpAndSettle();
    return started;
  }

  Future<void> show(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  testWidgets('the Styles tab shows the catalogue totals and counts', (
    t,
  ) async {
    await pump(t);
    final c = StyleCatalogue.instance;
    expect(
      find.text(
        '${c.totalAxes} style choices, ${c.totalOptionsUnique} options, '
        '${c.totalPresets} named styles',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Saree blouse / choli: 8 style choices, 67 options, 19 named styles',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an option opens its details and starts a measurement', (
    t,
  ) async {
    final started = await pump(t);
    final tile = find.byKey(const ValueKey('style-tile-sleeve_length-elbow'));
    await show(t, tile);
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('styles-inspector')), findsOneWidget);
    expect(find.text('Elbow'), findsWidgets);
    expect(find.text('Shapes the pattern'), findsWidgets);

    await t.tap(find.byKey(const ValueKey('start-with-style')));
    await t.pumpAndSettle();
    expect(started.single.$1, GarmentKind.sareeBlouse);
    expect(started.single.$2.choices, {'sleeve_length': 'elbow'});
  });

  testWidgets('a coming-soon option can be read but not started', (t) async {
    final started = await pump(t);
    final more = find.byKey(
      const ValueKey('style-group-front_neck|Structured & cut-outs'),
    );
    await show(t, more);
    await t.tap(more);
    await t.pumpAndSettle();
    final tile = find.byKey(const ValueKey('style-tile-front_neck-halter'));
    await show(t, tile);
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('inspector-state')), findsOneWidget);
    expect(find.text('Coming soon'), findsWidgets);
    final button = t.widget<FilledButton>(
      find.byKey(const ValueKey('start-with-style')),
    );
    expect(button.onPressed, isNull);
    expect(find.byKey(const ValueKey('start-disabled-note')), findsOneWidget);
    expect(started, isEmpty);
  });

  testWidgets('a named style applies all its choices', (t) async {
    final started = await pump(t);
    final card = find.byKey(const ValueKey('preset-half_katori_blouse'));
    await show(t, card);
    await t.tap(card);
    await t.pumpAndSettle();
    expect(find.text('What it sets'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('start-with-style')));
    await t.pumpAndSettle();
    expect(started.single.$2.optionIdFor('construction'), 'half_katori');
  });

  testWidgets('garment switch, search and filter', (t) async {
    await pump(t);
    await t.tap(find.byKey(const ValueKey('styles-garment-kameez')));
    await t.pumpAndSettle();
    expect(find.textContaining('Kameez / kurta:'), findsOneWidget);

    await t.enterText(find.byKey(const ValueKey('styles-search')), 'katori');
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('styles-elsewhere-saree_blouse')),
      findsOneWidget,
    );
    await t.tap(find.text('Open Saree blouse / choli styles'));
    await t.pumpAndSettle();
    expect(find.textContaining('Saree blouse / choli:'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('styles-filter-soon')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('salwar bottoms are listed but cannot start', (t) async {
    final started = await pump(t);
    await t.tap(find.byKey(const ValueKey('styles-garment-salwar_bottoms')));
    await t.pumpAndSettle();
    final tile = find.byKey(const ValueKey('style-tile-type-palazzo'));
    await show(t, tile);
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(
      t
          .widget<FilledButton>(find.byKey(const ValueKey('start-with-style')))
          .onPressed,
      isNull,
    );
    expect(started, isEmpty);
  });

  testWidgets('arrow keys move over tiles without picking', (t) async {
    await pump(t);
    final tile = find.byKey(const ValueKey('style-tile-front_neck-round'));
    await show(t, tile);
    await t.tap(tile);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus!.debugLabel,
      contains('front_neck'),
    );
  });

  for (final size in const [Size(1440, 900), Size(1100, 700), Size(900, 600)]) {
    testWidgets('no overflow on the Styles tab at $size', (t) async {
      await pump(t, size: size);
      final card = find.byKey(const ValueKey('preset-half_katori_blouse'));
      await show(t, card);
      await t.tap(card);
      await t.pumpAndSettle();
      for (final g in StyleGarment.values) {
        final chip = find.byKey(ValueKey('styles-garment-${g.key}'));
        await show(t, chip);
        await t.tap(chip);
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('PNGs', skip: !_png, (t) async {
    StyleArtwork.debugData = File('assets/illustrations/measure_plate.json')
        .readAsStringSync();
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
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.only(left: 232),
              child: GarmentsScreen(onStartGarment: (_) {}),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const ValueKey('garments-tab-styles')));
    await t.pumpAndSettle();
    final tile = find.byKey(const ValueKey('preset-katori_blouse'));
    await t.ensureVisible(tile);
    await t.tap(tile);
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const ValueKey('styles-scroll')),
      const Offset(0, 5000),
    );
    await t.pumpAndSettle();
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await t.runAsync(() => b.toImage(pixelRatio: 1));
    final bytes = await t.runAsync(
      () => img!.toByteData(format: ui.ImageByteFormat.png),
    );
    File('/private/tmp/claude-501/s/313854168748/scratchpad/style_browse.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
