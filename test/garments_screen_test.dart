import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/screens/garments_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

void main() {
  for (final size in const [Size(1440, 900), Size(1100, 700), Size(900, 600)]) {
    testWidgets('start buttons fire, no overflow at $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final started = <GarmentKind>[];
      await t.pumpWidget(
        MaterialApp(
          theme: buildVesteeraTheme(Brightness.dark),
          home: Scaffold(body: GarmentsScreen(onStartGarment: started.add)),
        ),
      );
      for (final k in GarmentKind.values) {
        final f = find.byKey(ValueKey('start-${k.name}'));
        await t.ensureVisible(f);
        await t.tap(f);
      }
      expect(started, GarmentKind.values);
      expect(t.takeException(), isNull);
    });
  }
}
