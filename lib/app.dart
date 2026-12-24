import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// The desktop studio application.
class VesteeraApp extends StatelessWidget {
  const VesteeraApp({super.key, required this.engine});

  final PatternEngine engine;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vesteera Studio',
      debugShowCheckedModeBanner: false,
      theme: buildVesteeraTheme(Brightness.light),
      darkTheme: buildVesteeraTheme(Brightness.dark),
      home: MeasureScreen(engine: engine),
    );
  }
}