import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:vesteera_desktop/documents/contract.dart';

/// Asks where to save; returns the chosen path or `null` when cancelled.
typedef SavePicker = Future<String?> Function({
  required String suggestedName,
  required XTypeGroup typeGroup,
  String? initialDirectory,
});

/// Asks which file to open; returns the chosen path or `null` when cancelled.
typedef OpenPicker = Future<String?> Function({required XTypeGroup typeGroup});

/// Reads and writes `.vesteera` files.
class FileDocumentService implements DocumentService {
  FileDocumentService({SavePicker? savePicker, OpenPicker? openPicker})
    : _savePicker = savePicker ?? _systemSavePicker,
      _openPicker = openPicker ?? _systemOpenPicker;

  static const String extension = 'vesteera';
  static const XTypeGroup typeGroup = XTypeGroup(
    label: 'Vesteera measurements',
    extensions: [extension],
  );

  final SavePicker _savePicker;
  final OpenPicker _openPicker;

  static Future<String?> _systemSavePicker({
    required String suggestedName,
    required XTypeGroup typeGroup,
    String? initialDirectory,
  }) async {
    final location = await getSaveLocation(
      initialDirectory: initialDirectory,
      suggestedName: suggestedName,
      acceptedTypeGroups: [typeGroup],
    );
    return location?.path;
  }

  static Future<String?> _systemOpenPicker({
    required XTypeGroup typeGroup,
  }) async {
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    return file?.path;
  }

  /// "Anita Rao - Saree blouse.vesteera", safe for every filesystem.
  static String suggestFileName(MeasurementDocument document) {
    final customer = sanitize(document.customerName);
    final base =
        '${customer.isEmpty ? 'Untitled' : customer} - '
        '${document.garmentLabel}';
    return '$base.$extension';
  }

  /// Strips characters filesystems reject and tidies whitespace.
  static String sanitize(String name) {
    var s = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    s = s.replaceAll(RegExp(r'^\.+|[. ]+$'), '').trim();
    if (s.length > 80) {
      s = s.substring(0, 80).trim();
    }
    return s;
  }

  @override
  Future<void> write(String path, MeasurementDocument document) async {
    final target = File(path);
    final text =
        '${const JsonEncoder.withIndent('  ').convert(document.toJson())}\n';
    try {
      await target.parent.create(recursive: true);
      await _writeAtomically(target, text);
    } on FileSystemException {
      // The macOS sandbox only grants access to the exact file chosen in the
      // Save dialog, not to a temporary sibling beside it. Write the chosen
      // file directly instead.
      try {
        await target.writeAsString(text, flush: true);
      } on FileSystemException catch (e) {
        throw FileSystemException(
          'Could not save the file. Check the folder is writable and the '
          'disk is not full.',
          path,
          e.osError,
        );
      }
    }
  }

  /// Writes to a temporary file next to [target] and renames it over, so a
  /// crash never leaves a half-written customer file.
  static Future<void> _writeAtomically(File target, String text) async {
    final temp = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temp.writeAsString(text, flush: true);
      await temp.rename(target.path);
    } finally {
      try {
        if (await temp.exists()) {
          await temp.delete();
        }
      } catch (_) {}
    }
  }

  @override
  Future<MeasurementDocument> read(String path) async {
    final String text;
    try {
      text = utf8.decode(await File(path).readAsBytes());
    } on FileSystemException catch (e) {
      throw FileSystemException(
        'Could not open this file. It may have been moved, deleted or is not '
        'readable.',
        path,
        e.osError,
      );
    } on FormatException {
      throw const FormatException('This is not a Vesteera file');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const FormatException('This is not a Vesteera file');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('This is not a Vesteera file');
    }
    return MeasurementDocument.fromJson(decoded);
  }

  @override
  Future<SavedDocument?> saveAs(
    MeasurementDocument document, {
    String? suggestedName,
    String? initialDirectory,
  }) async {
    // First save goes straight into the studio folder (created if missing),
    // with no dialog. If that fails, fall back to asking where to save.
    if (initialDirectory != null && initialDirectory.isNotEmpty) {
      try {
        final folder = Directory(initialDirectory);
        await folder.create(recursive: true);
        final path = _uniquePath(
          folder.path,
          suggestedName ?? suggestFileName(document),
        );
        await write(path, document);
        return SavedDocument(path: path, document: document);
      } on FileSystemException {
        // Fall through to the Save dialog.
      }
    }
    final chosen = await _savePicker(
      suggestedName: suggestedName ?? suggestFileName(document),
      typeGroup: typeGroup,
      initialDirectory: initialDirectory,
    );
    if (chosen == null) {
      return null;
    }
    final path = chosen.toLowerCase().endsWith('.$extension')
        ? chosen
        : '$chosen.$extension';
    await write(path, document);
    return SavedDocument(path: path, document: document);
  }

  /// `<folder>/<name>.vesteera`, with " (2)", " (3)"... if it already exists.
  String _uniquePath(String folder, String suggested) {
    var base = sanitize(suggested);
    if (base.toLowerCase().endsWith('.$extension')) {
      base = base.substring(0, base.length - extension.length - 1);
    }
    if (base.isEmpty) {
      base = 'Untitled';
    }
    var path = '$folder/$base.$extension';
    for (var n = 2; File(path).existsSync(); n++) {
      path = '$folder/$base ($n).$extension';
    }
    return path;
  }

  @override
  Future<SavedDocument?> openWithDialog() async {
    final path = await _openPicker(typeGroup: typeGroup);
    if (path == null) {
      return null;
    }
    return SavedDocument(path: path, document: await read(path));
  }
}
