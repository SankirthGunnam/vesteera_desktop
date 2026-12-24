import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/app.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializePatternEngine();
  runApp(const VesteeraApp(engine: RustPatternEngine()));
}