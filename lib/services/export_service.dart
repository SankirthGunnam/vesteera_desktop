import 'dart:io';

import 'package:file_selector/file_selector.dart';

/// Asks for a save location and writes the exported pattern there.
///
/// Returns the written file, or `null` when the drafter cancels the dialog.
abstract final class ExportService {
  static Future<File?> save({
    required String suggestedName,
    required String contents,
    required String typeLabel,
    required List<String> extensions,
  }) async {
    final location = await getSaveLocation(
      suggestedName: suggestedName,
      acceptedTypeGroups: [
        XTypeGroup(label: typeLabel, extensions: extensions),
      ],
    );
    if (location == null) {
      return null;
    }

    final file = File(location.path);
    await file.writeAsString(contents);
    return file;
  }
}
