import 'dart:io';

/// Writes exported pattern files next to the drafter's documents.
///
/// A native save dialog needs a platform plugin; until then exports land in a
/// predictable folder and the UI reports the path.
abstract final class ExportService {
  static Directory get directory {
    final home =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    final base = home ?? Directory.current.path;
    return Directory('$base${Platform.pathSeparator}Documents${Platform.pathSeparator}Vesteera');
  }

  static Future<File> save(String fileName, String contents) async {
    final target = directory;
    await target.create(recursive: true);
    final file = File('${target.path}${Platform.pathSeparator}$fileName');
    await file.writeAsString(contents);
    return file;
  }
}