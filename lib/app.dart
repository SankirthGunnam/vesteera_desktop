import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// The desktop studio application.
class VesteeraApp extends StatelessWidget {
  const VesteeraApp({super.key, required this.engine, this.machineSettings});

  final PatternEngine engine;

  /// The laser bed. When omitted the default bed is used and nothing is saved.
  final MachineSettings? machineSettings;

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'Vesteera Studio',
      debugShowCheckedModeBanner: false,
      theme: buildVesteeraTheme(Brightness.light),
      darkTheme: buildVesteeraTheme(Brightness.dark),
      // The studio is designed dark (a lit sheet on a dark bench); there is no
      // light UI theme yet, so do not follow the system setting.
      themeMode: ThemeMode.dark,
      home: MeasureScreen(engine: engine),
    );
    final settings = machineSettings;
    return settings == null
        ? app
        : MachineScope(settings: settings, child: app);
  }
}
