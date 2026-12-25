import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/documents/contract.dart';

/// A [RecentFiles] that lives in memory, for widget tests.
class InMemoryRecentFiles extends ChangeNotifier implements RecentFiles {
  InMemoryRecentFiles([List<RecentEntry> initial = const []])
    : _entries = List.of(initial);

  final List<RecentEntry> _entries;

  @override
  List<RecentEntry> get entries => List.unmodifiable(_entries);

  @override
  Future<void> record(SavedDocument saved) async {
    _entries.removeWhere((e) => e.path == saved.path);
    _entries.insert(
      0,
      RecentEntry(
        path: saved.path,
        customerName: saved.document.customerName,
        garmentLabel: saved.document.garmentLabel,
        savedAt: saved.document.updatedAt,
      ),
    );
    notifyListeners();
  }

  @override
  Future<void> forget(String path) async {
    _entries.removeWhere((e) => e.path == path);
    notifyListeners();
  }

  @override
  Future<int> pruneMissing() async => 0;
}

/// A [DocumentService] that keeps "files" in a map and never shows a dialog.
class FakeDocumentService implements DocumentService {
  FakeDocumentService({this.nextSavePath, this.nextOpenPath});

  /// What the next "Save as" dialog returns; `null` = the user cancels.
  String? nextSavePath;

  /// What the next "Open" dialog picks; `null` = the user cancels.
  String? nextOpenPath;

  final Map<String, MeasurementDocument> files = {};
  int writes = 0;

  /// The `initialDirectory` the last "Save as" asked for.
  String? lastInitialDirectory;

  @override
  Future<void> write(String path, MeasurementDocument document) async {
    writes++;
    files[path] = document;
  }

  @override
  Future<MeasurementDocument> read(String path) async {
    final doc = files[path];
    if (doc == null) {
      throw const FormatException('That file could not be found.');
    }
    return doc;
  }

  @override
  Future<SavedDocument?> saveAs(
    MeasurementDocument document, {
    String? suggestedName,
    String? initialDirectory,
  }) async {
    lastInitialDirectory = initialDirectory;
    final path = nextSavePath;
    if (path == null) {
      return null;
    }
    await write(path, document);
    return SavedDocument(path: path, document: document);
  }

  @override
  Future<SavedDocument?> openWithDialog() async {
    final path = nextOpenPath;
    if (path == null) {
      return null;
    }
    return SavedDocument(path: path, document: await read(path));
  }
}
