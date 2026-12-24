import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/app.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializePatternEngine();
  final machine = await MachineSettings.load(FileMachineStore.standard());
  runApp(
    VesteeraApp(engine: const RustPatternEngine(), machineSettings: machine),
  );
}
