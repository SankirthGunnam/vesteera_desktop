import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/shapes/builtin_shapes.dart';
import 'package:vesteera_desktop/shapes/custom_shape.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/studio/ids.dart';

/// The tailor's motif gallery: built-in templates plus saved custom shapes.
abstract interface class ShapeLibrary implements Listenable {
  List<CustomShape> get shapes;

  Future<void> refresh();

  Future<CustomShape> save(CustomShape shape, {Uint8List? imageBytes});

  Future<void> delete(String id);
}

/// In-memory gallery for tests and for screens pumped without a folder.
class MemoryShapeLibrary extends ChangeNotifier implements ShapeLibrary {
  MemoryShapeLibrary({List<CustomShape>? saved}) : _saved = [...?saved] {
    _rebuild();
  }

  final List<CustomShape> _saved;
  List<CustomShape> _shapes = const [];

  @override
  List<CustomShape> get shapes => _shapes;

  void _rebuild() {
    _shapes = [...builtinShapes(), ..._saved];
  }

  @override
  Future<void> refresh() async {}

  @override
  Future<CustomShape> save(CustomShape shape, {Uint8List? imageBytes}) async {
    final stored = shape.builtin || shape.id.isEmpty
        ? shape.copyWith(
            id: newCustomerId(),
            builtin: false,
            source: shape.source == ShapeSource.builtin
                ? ShapeSource.drawn
                : shape.source,
            updatedAt: DateTime.now(),
          )
        : shape.copyWith(updatedAt: DateTime.now(), builtin: false);
    _saved.removeWhere((s) => s.id == stored.id);
    _saved.add(stored);
    _rebuild();
    notifyListeners();
    return stored;
  }

  @override
  Future<void> delete(String id) async {
    if (id.startsWith('builtin-')) return;
    _saved.removeWhere((s) => s.id == id);
    _rebuild();
    notifyListeners();
  }
}

/// Saves custom shapes as JSON under `<library folder>/shapes`.
class FolderShapeLibrary extends ChangeNotifier implements ShapeLibrary {
  FolderShapeLibrary(this._settings) {
    _watched = _settings.libraryFolder;
    _settings.addListener(_settingsChanged);
  }

  final StudioSettings _settings;
  late String _watched;
  List<CustomShape> _custom = const [];
  List<CustomShape> _shapes = builtinShapes();
  bool _disposed = false;

  Directory get folder =>
      Directory('${_settings.libraryFolder}${Platform.pathSeparator}shapes');

  @override
  List<CustomShape> get shapes => _shapes;

  void _settingsChanged() {
    if (_settings.libraryFolder == _watched) return;
    _watched = _settings.libraryFolder;
    refresh();
  }

  @override
  Future<void> refresh() async {
    final dir = folder;
    final loaded = <CustomShape>[];
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        if (entity is! File || !entity.path.endsWith('.shape.json')) continue;
        try {
          final json =
              jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
          final shape = CustomShape.fromJson(json);
          if (shape.id.isEmpty) continue;
          loaded.add(shape);
        } catch (_) {
          // A damaged motif must not hide the rest of the gallery.
        }
      }
    }
    loaded.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (_disposed) return;
    _custom = loaded;
    _shapes = [...builtinShapes(), ..._custom];
    notifyListeners();
  }

  @override
  Future<CustomShape> save(CustomShape shape, {Uint8List? imageBytes}) async {
    await folder.create(recursive: true);
    var stored = shape.builtin
        ? shape.copyWith(
            id: newCustomerId(),
            builtin: false,
            source: shape.source == ShapeSource.builtin
                ? ShapeSource.drawn
                : shape.source,
            updatedAt: DateTime.now(),
          )
        : shape.copyWith(
            id: shape.id.isEmpty ? newCustomerId() : shape.id,
            builtin: false,
            updatedAt: DateTime.now(),
          );
    if (imageBytes != null) {
      final imageName = '${stored.id}.png';
      await File('${folder.path}${Platform.pathSeparator}$imageName')
          .writeAsBytes(imageBytes, flush: true);
      stored = stored.copyWith(imageFile: imageName);
    }
    final file = File(
      '${folder.path}${Platform.pathSeparator}${stored.id}.shape.json',
    );
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(stored.toJson())}\n',
      flush: true,
    );
    await refresh();
    return stored;
  }

  @override
  Future<void> delete(String id) async {
    if (id.startsWith('builtin-')) return;
    final json = File('${folder.path}${Platform.pathSeparator}$id.shape.json');
    if (await json.exists()) await json.delete();
    final png = File('${folder.path}${Platform.pathSeparator}$id.png');
    if (await png.exists()) await png.delete();
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.removeListener(_settingsChanged);
    super.dispose();
  }
}
