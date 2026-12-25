import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/app.dart';
import 'package:vesteera_desktop/documents/document_service.dart';
import 'package:vesteera_desktop/documents/documents_scope.dart';
import 'package:vesteera_desktop/documents/recent_files.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/shapes/shape_library.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/studio/customer_library.dart';
import 'package:vesteera_desktop/studio/studio_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializePatternEngine();
  final machine = await MachineSettings.load(FileMachineStore.standard());
  final recent = await PersistentRecentFiles.load(FileRecentStore.standard());
  final studio = await PersistentStudioSettings.load(
    FileStudioSettingsStore.standard(),
  );
  final library = FolderCustomerLibrary(studio);
  final shapes = FolderShapeLibrary(studio);
  // Scan in the background: the window opens at once and fills in.
  unawaited(library.refresh());
  unawaited(shapes.refresh());
  runApp(
    VesteeraApp(
      engine: const RustPatternEngine(),
      machineSettings: machine,
      documents: DocumentsHub(
        service: FileDocumentService(),
        recent: recent,
        library: library,
        studio: studio,
        shapes: shapes,
      ),
    ),
  );
}
