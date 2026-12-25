import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/documents/contract.dart';

/// Where the recent list is remembered between launches.
abstract interface class RecentStore {
  Future<List<RecentEntry>> load();
  Future<void> save(List<RecentEntry> entries);
}

/// Keeps `recent.json` in the per-user app folder, next to `machine.json`.
class FileRecentStore implements RecentStore {
  FileRecentStore(this.file);

  factory FileRecentStore.standard() {
    final env = Platform.environment;
    final String base;
    if (Platform.isMacOS) {
      base = '${env['HOME']}/Library/Application Support/Vesteera';
    } else if (Platform.isWindows) {
      base = '${env['APPDATA']}\\Vesteera';
    } else {
      base = '${env['XDG_CONFIG_HOME'] ?? '${env['HOME']}/.config'}/vesteera';
    }
    return FileRecentStore(File('$base${Platform.pathSeparator}recent.json'));
  }

  final File file;

  @override
  Future<List<RecentEntry>> load() async {
    try {
      if (!await file.exists()) {
        return const [];
      }
      final json = jsonDecode(await file.readAsString());
      final raw = json is Map ? json['entries'] : null;
      if (raw is! List) {
        return const [];
      }
      final entries = <RecentEntry>[];
      for (final item in raw) {
        try {
          entries.add(
            RecentEntry.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        } catch (_) {
          // Skip a single bad row; keep the rest.
        }
      }
      return entries;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> save(List<RecentEntry> entries) async {
    try {
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        jsonEncode({
          'version': 1,
          'entries': [for (final e in entries) e.toJson()],
        }),
        flush: true,
      );
      await temp.rename(file.path);
    } catch (e) {
      debugPrint('Could not save the recent files list: $e');
    }
  }
}

/// The recent list, kept in memory and mirrored to a [RecentStore].
class PersistentRecentFiles extends ChangeNotifier implements RecentFiles {
  PersistentRecentFiles._(this._store, List<RecentEntry> entries)
    : _entries = List.of(entries);

  /// Loads the stored list and drops entries whose files are gone.
  static Future<PersistentRecentFiles> load(RecentStore store) async {
    final loaded = await store.load();
    final seen = <String>{};
    final entries = [
      for (final e in loaded)
        if (seen.add(e.path)) e,
    ]..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    final recents = PersistentRecentFiles._(
      store,
      entries.take(RecentFiles.maxEntries).toList(),
    );
    await recents.pruneMissing();
    return recents;
  }

  final RecentStore _store;
  List<RecentEntry> _entries;

  @override
  List<RecentEntry> get entries => List.unmodifiable(_entries);

  @override
  Future<void> record(SavedDocument saved) async {
    final entry = RecentEntry(
      path: saved.path,
      customerName: saved.document.customerName,
      garmentLabel: saved.document.garmentLabel,
      savedAt: DateTime.now().toUtc(),
    );
    _entries = [
      entry,
      ..._entries.where((e) => e.path != saved.path),
    ].take(RecentFiles.maxEntries).toList();
    notifyListeners();
    await _store.save(_entries);
  }

  @override
  Future<void> forget(String path) async {
    final kept = _entries.where((e) => e.path != path).toList();
    if (kept.length == _entries.length) {
      return;
    }
    _entries = kept;
    notifyListeners();
    await _store.save(_entries);
  }

  @override
  Future<int> pruneMissing() async {
    final kept = <RecentEntry>[];
    for (final e in _entries) {
      if (await File(e.path).exists()) {
        kept.add(e);
      }
    }
    final removed = _entries.length - kept.length;
    if (removed > 0) {
      _entries = kept;
      notifyListeners();
      await _store.save(_entries);
    }
    return removed;
  }
}
