import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/studio/contract.dart';

/// Where the studio preferences are remembered between launches.
abstract interface class StudioSettingsStore {
  /// The saved values, or null when there are none (or the file is damaged).
  Future<Map<String, dynamic>?> load();

  Future<void> save(Map<String, dynamic> values);
}

/// Keeps the preferences in `studio.json` in the user's config folder.
class FileStudioSettingsStore implements StudioSettingsStore {
  FileStudioSettingsStore(this.file);

  /// Same per-user folder as `machine.json`.
  factory FileStudioSettingsStore.standard() {
    final env = Platform.environment;
    final String base;
    if (Platform.isMacOS) {
      base = '${env['HOME']}/Library/Application Support/Vesteera';
    } else if (Platform.isWindows) {
      base = '${env['APPDATA']}\\Vesteera';
    } else {
      base = '${env['XDG_CONFIG_HOME'] ?? '${env['HOME']}/.config'}/vesteera';
    }
    return FileStudioSettingsStore(
      File('$base${Platform.pathSeparator}studio.json'),
    );
  }

  final File file;

  @override
  Future<Map<String, dynamic>?> load() async {
    try {
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      // A damaged file must never stop the studio opening.
      return null;
    }
  }

  @override
  Future<void> save(Map<String, dynamic> values) async {
    await file.parent.create(recursive: true);
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temp.writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(values)}\n',
        flush: true,
      );
      await temp.rename(file.path);
    } finally {
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {}
    }
  }
}

/// `<Documents>/Vesteera` for the current user.
String defaultLibraryFolder() {
  final env = Platform.environment;
  if (Platform.isWindows) {
    return '${env['USERPROFILE'] ?? ''}\\Documents\\Vesteera';
  }
  return '${realHome(env['HOME'] ?? '')}/Documents/Vesteera';
}

/// The sandboxed macOS app sees a container directory as `HOME`
/// (`~/Library/Containers/<id>/Data`). The person's real home is the part
/// before `/Library/Containers/`.
String realHome(String home) {
  const marker = '/Library/Containers/';
  final i = home.indexOf(marker);
  return i > 0 ? home.substring(0, i) : home;
}

/// A library folder saved by an earlier build inside the hidden app
/// container is replaced by the real default.
bool isContainerPath(String path) => path.contains('/Library/Containers/');

/// The studio preferences, optionally persisted through a store.
class PersistentStudioSettings extends ChangeNotifier
    implements StudioSettings {
  PersistentStudioSettings.inMemory({
    String shopName = '',
    String place = '',
    bool defaultInches = false,
    String? libraryFolder,
  }) : _store = null,
       _shopName = shopName.trim(),
       _place = place.trim(),
       // ignore: prefer_initializing_formals
       _defaultInches = defaultInches,
       _libraryFolder = _folderOrDefault(libraryFolder, null);

  PersistentStudioSettings._(
    this._store,
    this._shopName,
    this._place,
    this._defaultInches,
    this._libraryFolder,
  );

  /// Loads the saved values; anything missing or damaged falls back to defaults.
  static Future<PersistentStudioSettings> load(
    StudioSettingsStore store, {
    String? defaultFolder,
  }) async {
    Map<String, dynamic>? saved;
    try {
      saved = await store.load();
    } catch (_) {
      saved = null;
    }
    String text(String key) {
      final v = saved?[key];
      return v is String ? v.trim() : '';
    }

    final inches = saved?['defaultInches'];
    return PersistentStudioSettings._(
      store,
      text('shopName'),
      text('place'),
      inches is bool ? inches : false,
      _folderOrDefault(text('libraryFolder'), defaultFolder),
    );
  }

  static String _folderOrDefault(String? value, String? fallback) {
    final v = value?.trim() ?? '';
    if (v.isNotEmpty && !isContainerPath(v)) return v;
    final f = fallback?.trim() ?? '';
    return f.isNotEmpty ? f : defaultLibraryFolder();
  }

  final StudioSettingsStore? _store;
  String _shopName;
  String _place;
  bool _defaultInches;
  String _libraryFolder;

  @override
  String get shopName => _shopName;
  @override
  String get place => _place;
  @override
  bool get defaultInches => _defaultInches;
  @override
  String get libraryFolder => _libraryFolder;

  @override
  Future<void> setShopName(String value) async {
    final v = value.trim();
    if (v == _shopName) return;
    _shopName = v;
    await _commit();
  }

  @override
  Future<void> setPlace(String value) async {
    final v = value.trim();
    if (v == _place) return;
    _place = v;
    await _commit();
  }

  @override
  Future<void> setDefaultInches(bool value) async {
    if (value == _defaultInches) return;
    _defaultInches = value;
    await _commit();
  }

  /// An empty value is ignored (a library needs a folder).
  @override
  Future<void> setLibraryFolder(String value) async {
    final v = value.trim();
    if (v.isEmpty || v == _libraryFolder) return;
    _libraryFolder = v;
    await _commit();
  }

  Future<void> _commit() async {
    notifyListeners();
    try {
      await _store?.save({
        'shopName': _shopName,
        'place': _place,
        'defaultInches': _defaultInches,
        'libraryFolder': _libraryFolder,
      });
    } catch (error) {
      debugPrint('Could not save the studio settings: $error');
    }
  }
}
