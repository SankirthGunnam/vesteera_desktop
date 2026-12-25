import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_plate.dart';

import 'support/fake_pattern_engine.dart';

const _out = '/private/tmp/claude-501/s/313854168748/scratchpad';
final _enabled = Platform.environment['PLATE_PNG'] == '1';

Future<void> _snap(WidgetTester t, GlobalKey key, String name) async {
  final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await t.runAsync(() => b.toImage(pixelRatio: 2));
  final bytes = await t.runAsync(
    () => img!.toByteData(format: ui.ImageByteFormat.png),
  );
  File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  tearDown(() => GarmentPlate.debugData = null);

  testWidgets('plate PNGs', skip: !_enabled, (t) async {
    GarmentPlate.debugData = File('assets/illustrations/measure_plate.json')
        .readAsStringSync();
    final key = GlobalKey();
    Future<void> shot(
      String name, {
      GarmentKind g = GarmentKind.sareeBlouse,
      String? focus,
      Map<String, String> styles = const {
        'front_neck': 'round',
        'back_neck': 'deep_u',
        'sleeve_length': 'short',
        'construction': 'darted',
      },
    }) async {
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 900,
                height: 520,
                child: GarmentPlate(
                  garment: g,
                  focusKey: focus,
                  valueLabel: '36.0 in',
                  styleIds: styles,
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await _snap(t, key, 'plate_$name');
    }

    Map<String, String> with_(String k, String v) => {
      'front_neck': 'round',
      'back_neck': 'deep_u',
      'sleeve_length': 'short',
      'construction': 'darted',
      k: v,
    };
    await shot('nofocus');
    await shot('bust', focus: 'bust_round');
    await shot('fneck', focus: 'front_neck');
    for (final v in [
      'round',
      'v',
      'square',
      'sweetheart',
      'boat',
      'high_neck',
    ]) {
      await shot('front_$v', styles: with_('front_neck', v));
    }
    for (final v in [
      'round',
      'deep_u',
      'deep_v',
      'deep_square',
      'round_dori',
      'keyhole_back',
    ]) {
      await shot('back_$v', styles: with_('back_neck', v));
    }
    for (final v in [
      'sleeveless',
      'cap',
      'short',
      'elbow',
      'three_quarter',
      'full',
    ]) {
      await shot('sleeve_$v', styles: with_('sleeve_length', v));
    }
    for (final v in ['princess', 'full_katori']) {
      await shot('cons_$v', styles: with_('construction', v));
    }
    await shot('lehenga', g: GarmentKind.lehenga, focus: 'hip_round');
  });

  testWidgets('measure screen PNG', skip: !_enabled, (t) async {
    GarmentPlate.debugData = File('assets/illustrations/measure_plate.json')
        .readAsStringSync();
    final key = GlobalKey();
    for (final s in [
      const Size(1440, 900),
      const Size(1100, 700),
      const Size(900, 600),
    ]) {
      t.view.physicalSize = s;
      t.view.devicePixelRatio = 1;
      await t.pumpWidget(
        MaterialApp(
          theme: buildVesteeraTheme(Brightness.dark),
          home: RepaintBoundary(
            key: key,
            child: MeasureScreen(engine: FakePatternEngine()),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await _snap(t, key, 'screen_${s.width.toInt()}');
    }
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  });
}
