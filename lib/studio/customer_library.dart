import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/document_service.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';

typedef DocumentReader = Future<MeasurementDocument> Function(String path);

/// The customer database: every `.vesteera` file under the library folder,
/// grouped by customer.
class FolderCustomerLibrary extends ChangeNotifier implements CustomerLibrary {
  FolderCustomerLibrary(
    this._settings, {
    DocumentReader? reader,
    DateTime Function()? clock,
  }) : _reader = reader ?? FileDocumentService().read,
       _clock = clock ?? DateTime.now {
    _watchedFolder = _settings.libraryFolder;
    _settings.addListener(_settingsChanged);
  }

  /// How deep below the library folder files are looked for.
  static const int maxDepth = 3;
  static const int _readConcurrency = 8;

  final StudioSettings _settings;
  final DocumentReader _reader;
  final DateTime Function() _clock;

  late String _watchedFolder;
  int _generation = 0;
  bool _scanning = false;
  bool _disposed = false;

  List<LibraryFile> _files = const [];
  List<LibraryFile> _unreadable = const [];
  List<Customer> _customers = const [];

  @override
  String get folder => _settings.libraryFolder;

  @override
  bool get scanning => _scanning;

  @override
  List<Customer> get customers => _customers;

  @override
  List<LibraryFile> get unreadable => _unreadable;

  @override
  int get fileCount => _files.length;

  @override
  int get savedThisMonth => _countInMonth(0);

  @override
  int get savedLastMonth => _countInMonth(-1);

  int _countInMonth(int offset) {
    final now = _clock().toLocal();
    final target = DateTime(now.year, now.month + offset);
    return _files.where((f) {
      final t = f.updatedAt.toLocal();
      return t.year == target.year && t.month == target.month;
    }).length;
  }

  void _settingsChanged() {
    if (_settings.libraryFolder != _watchedFolder) {
      _watchedFolder = _settings.libraryFolder;
      unawaited(refresh());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.removeListener(_settingsChanged);
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  Future<void> refresh() async {
    final generation = ++_generation;
    final root = _settings.libraryFolder;
    _scanning = true;
    _notify();
    var readable = <LibraryFile>[];
    var broken = <LibraryFile>[];
    try {
      final paths = await _findFiles(root);
      final results = List<LibraryFile?>.filled(paths.length, null);
      var next = 0;
      Future<void> worker() async {
        while (true) {
          if (generation != _generation) return;
          final i = next++;
          if (i >= paths.length) return;
          results[i] = await _load(paths[i]);
        }
      }

      await Future.wait([for (var w = 0; w < _readConcurrency; w++) worker()]);
      if (generation != _generation) return; // a newer scan owns the result
      for (final r in results) {
        if (r == null) continue;
        (r.isReadable ? readable : broken).add(r);
      }
    } catch (error) {
      if (generation != _generation) return;
      debugPrint('Could not scan the library folder: $error');
      readable = [];
      broken = [];
    }
    _files = readable;
    _unreadable = broken..sort((a, b) => a.path.compareTo(b.path));
    _rebuild();
    _scanning = false;
    _notify();
  }

  Future<List<String>> _findFiles(String root) async {
    final found = <String>[];
    Future<void> walk(Directory dir, int depth) async {
      final List<FileSystemEntity> entries;
      try {
        entries = await dir.list(followLinks: false).toList();
      } on FileSystemException {
        return;
      }
      entries.sort((a, b) => a.path.compareTo(b.path));
      for (final e in entries) {
        if (e is File) {
          final name = e.path.split(RegExp(r'[\\/]')).last;
          if (name.toLowerCase().endsWith('.vesteera') &&
              !name.startsWith('.')) {
            found.add(e.path);
          }
        } else if (e is Directory && depth < maxDepth) {
          await walk(e, depth + 1);
        }
      }
    }

    final dir = Directory(root);
    if (!await dir.exists()) return found;
    await walk(dir, 0);
    return found;
  }

  Future<LibraryFile> _load(String path) async {
    try {
      return libraryFileFrom(path, await _reader(path));
    } on FormatException catch (e) {
      return _broken(path, e.message);
    } on FileSystemException catch (e) {
      return _broken(path, e.message);
    } catch (e) {
      return _broken(path, 'This file could not be read');
    }
  }

  LibraryFile _broken(String path, String message) => LibraryFile(
    path: path,
    customerId: '',
    customerName: '',
    phone: '',
    garment: GarmentKind.sareeBlouse,
    garmentLabel: '',
    updatedAt: _modified(path),
    error: message,
  );

  static DateTime _modified(String path) {
    try {
      return File(path).lastModifiedSync();
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  /// Builds the library's view of one document.
  static LibraryFile libraryFileFrom(String path, MeasurementDocument doc) {
    final r = doc.request;
    double? pos(double v) => v > 0 ? v : null;
    final (double? bust, double? length) = switch (r.garment) {
      GarmentKind.sareeBlouse => (pos(r.bustMm), pos(r.blouseLengthMm)),
      GarmentKind.lehenga => (null, pos(r.skirtLengthMm)),
      GarmentKind.petticoat => (pos(r.bustMm), pos(r.skirtLengthMm)),
      GarmentKind.kameez => (pos(r.bustMm), pos(r.kameezLengthMm)),
    };
    return LibraryFile(
      path: path,
      customerId: doc.customerId.isEmpty ? 'file:$path' : doc.customerId,
      customerName: doc.customerName,
      phone: doc.phone,
      garment: r.garment,
      garmentLabel: doc.garmentLabel,
      updatedAt: doc.updatedAt.toLocal(),
      notes: doc.notes,
      panels: doc.panels,
      bustMm: bust,
      waistMm: pos(r.waistMm),
      hipMm: pos(r.hipMm),
      lengthMm: length,
    );
  }

  void _rebuild() {
    final byCustomer = <String, List<LibraryFile>>{};
    for (final f in _files) {
      byCustomer.putIfAbsent(f.customerId, () => []).add(f);
    }
    final list = <Customer>[];
    for (final entry in byCustomer.entries) {
      final files = entry.value
        ..sort((a, b) {
          final c = b.updatedAt.compareTo(a.updatedAt);
          return c != 0 ? c : a.path.compareTo(b.path);
        });
      list.add(
        Customer(
          id: entry.key,
          name: files.first.customerName,
          phone: files.first.phone,
          files: List.unmodifiable(files),
        ),
      );
    }
    list.sort((a, b) {
      final c = b.updatedAt.compareTo(a.updatedAt);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    _customers = List.unmodifiable(list);
  }

  @override
  void noteSaved(LibraryFile file) {
    _files = [
      for (final f in _files)
        if (f.path != file.path) f,
      file,
    ];
    _unreadable = [
      for (final f in _unreadable)
        if (f.path != file.path) f,
    ];
    _rebuild();
    _notify();
  }

  @override
  List<Customer> search(String query) {
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return _customers;

    final nameTokens = <String>[];
    final digitTokens = <String>[];
    var startsWithPlus = false;
    for (final t in tokens) {
      if (RegExp(r'^[0-9+\-()]+$').hasMatch(t)) {
        final digits = t.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isEmpty) continue; // a stray "+" or "-"
        if (digitTokens.isEmpty && t.startsWith('+')) startsWithPlus = true;
        digitTokens.add(digits);
      } else {
        nameTokens.add(t);
      }
    }
    final typed = digitTokens.join();
    // "+91 98450 12345" when the phone was saved without its country code.
    final withoutCountry = startsWithPlus && digitTokens.length > 1
        ? digitTokens.skip(1).join()
        : null;

    bool matches(Customer c) {
      final name = c.name.toLowerCase();
      final words = name.split(RegExp(r'\s+'));
      for (final t in nameTokens) {
        // Short tokens must start a word ("r" finds Rao, not Sharma); longer
        // ones may match anywhere in the name.
        final ok = t.length >= 3
            ? name.contains(t)
            : words.any((w) => w.startsWith(t));
        if (!ok) return false;
      }
      if (typed.isNotEmpty) {
        final phone = c.phone.replaceAll(RegExp(r'[^0-9]'), '');
        if (!phone.contains(typed) &&
            !(withoutCountry != null && phone.contains(withoutCountry))) {
          return false;
        }
      }
      return true;
    }

    return List.unmodifiable(_customers.where(matches));
  }
}
