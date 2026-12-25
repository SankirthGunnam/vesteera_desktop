import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/shell/app_flow.dart';
import 'package:vesteera_desktop/shell/studio_shell.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

export 'package:vesteera_desktop/shell/app_flow.dart';

/// The desktop studio application.
class VesteeraApp extends StatelessWidget {
  const VesteeraApp({
    super.key,
    required this.engine,
    this.machineSettings,
    this.documents,
  });

  final PatternEngine engine;

  /// The laser bed. When omitted the default bed is used and nothing is saved.
  final MachineSettings? machineSettings;

  /// Where customers' work is saved, plus the customer library and studio
  /// settings. When omitted (or without a library and studio settings) the app
  /// opens straight on a blank measurement form.
  final DocumentsHub? documents;

  @override
  Widget build(BuildContext context) {
    final hub = documents;
    final library = hub?.library;
    final studio = hub?.studio;
    final machine = machineSettings ?? MachineSettings();
    final Widget home;
    if (hub != null && library != null && studio != null) {
      final flow = AppFlow(engine: engine, hub: hub);
      home = StudioShell(
        flow: flow,
        library: library,
        studio: studio,
        machine: machine,
      );
    } else {
      home = MeasureScreen(engine: engine);
    }
    Widget app = MaterialApp(
      title: 'Vesteera Studio',
      debugShowCheckedModeBanner: false,
      theme: buildVesteeraTheme(Brightness.light),
      darkTheme: buildVesteeraTheme(Brightness.dark),
      // The studio is designed dark (a lit sheet on a dark bench); there is no
      // light UI theme yet, so do not follow the system setting.
      themeMode: ThemeMode.dark,
      home: home,
    );
    if (hub != null) {
      app = DocumentsScope(hub: hub, child: app);
    }
    return MachineScope(settings: machine, child: app);
  }
}
