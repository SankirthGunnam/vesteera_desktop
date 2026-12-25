import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/screens/table_screen.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

void main() {
  for (final size in const [Size(1440, 900), Size(1100, 700), Size(900, 600)]) {
    testWidgets('presets apply and link fires at $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final machine = MachineSettings();
      var opened = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: buildVesteeraTheme(Brightness.dark),
          home: Scaffold(
            body: TableScreen(
              machine: machine,
              onOpenLaserSettings: () => opened++,
            ),
          ),
        ),
      );
      await t.tap(find.text('300 × 200'));
      await t.pump();
      expect(machine.machine.bedWidthMm, 300);
      expect(machine.machine.bedHeightMm, 200);
      await t.ensureVisible(find.text("Laser machine settings"));
      await t.tap(find.text("Laser machine settings"));
      expect(opened, 1);
      expect(find.text('300 × 200 mm'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
