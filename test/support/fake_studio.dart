import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';

/// Sample people for widget tests and screens: Indian tailoring context.
LibraryFile sampleFile({
  String id = 'c1',
  String name = 'Kavya Reddy',
  String phone = '+91 98450 12345',
  GarmentKind garment = GarmentKind.sareeBlouse,
  String garmentLabel = 'Saree blouse',
  DateTime? updatedAt,
  String notes = 'Raw silk, deep back neck',
  bool drafted = false,
  double? bust = 920,
  double? waist = 720,
  double? length = 380,
  String? error,
  String path = '/lib/kavya.vesteera',
}) => LibraryFile(
  path: path,
  customerId: id,
  customerName: name,
  phone: phone,
  garment: garment,
  garmentLabel: garmentLabel,
  updatedAt: updatedAt ?? DateTime(2026, 12, 24, 18, 42),
  notes: notes,
  panels: null,
  bustMm: bust,
  waistMm: waist,
  lengthMm: length,
  error: error,
);

/// A [CustomerLibrary] over a fixed list, with the real search rules so
/// screen tests behave like the app.
class FakeCustomerLibrary extends ChangeNotifier implements CustomerLibrary {
  FakeCustomerLibrary(
    List<LibraryFile> files, {
    this.folder = '/Users/test/Documents/Vesteera',
    this.unreadable = const [],
  }) : _files = List.of(files);

  final List<LibraryFile> _files;

  @override
  final String folder;
  @override
  final List<LibraryFile> unreadable;
  @override
  bool scanning = false;
  int refreshes = 0;

  @override
  List<Customer> get customers {
    final byId = <String, List<LibraryFile>>{};
    for (final f in _files) {
      byId.putIfAbsent(f.customerId, () => []).add(f);
    }
    final list = [
      for (final e in byId.entries)
        Customer(
          id: e.key,
          name: (e.value..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)))
              .first
              .customerName,
          phone: e.value.first.phone,
          files: e.value,
        ),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  int get fileCount => _files.length;
  @override
  int get savedThisMonth => _files.length;
  @override
  int get savedLastMonth => 0;

  @override
  Future<void> refresh() async {
    refreshes++;
    notifyListeners();
  }

  @override
  List<Customer> search(String query) {
    final tokens = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty);
    if (tokens.isEmpty) return customers;
    return [
      for (final c in customers)
        if (tokens.every((t) => _matches(c, t))) c,
    ];
  }

  bool _matches(Customer c, String token) {
    final digits = token.replaceAll(RegExp(r'[^0-9]'), '');
    final phoneDigits = c.phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty &&
        digits.length == token.replaceAll(RegExp(r'[+\-()]'), '').length) {
      return phoneDigits.contains(digits);
    }
    return c.name
            .toLowerCase()
            .split(RegExp(r'\s+'))
            .any((w) => w.contains(token)) ||
        c.name.toLowerCase().contains(token);
  }

  @override
  void noteSaved(LibraryFile file) {
    _files.removeWhere((f) => f.path == file.path);
    _files.add(file);
    notifyListeners();
  }
}

class FakeStudioSettings extends ChangeNotifier implements StudioSettings {
  FakeStudioSettings({
    this.shopName = 'Lakshmi Tailors',
    this.place = 'Banjara Hills, Hyderabad',
    this.defaultInches = false,
    this.libraryFolder = '/Users/test/Documents/Vesteera',
  });

  @override
  String shopName;
  @override
  String place;
  @override
  bool defaultInches;
  @override
  String libraryFolder;

  @override
  Future<void> setShopName(String value) async {
    shopName = value;
    notifyListeners();
  }

  @override
  Future<void> setPlace(String value) async {
    place = value;
    notifyListeners();
  }

  @override
  Future<void> setDefaultInches(bool value) async {
    defaultInches = value;
    notifyListeners();
  }

  @override
  Future<void> setLibraryFolder(String value) async {
    libraryFolder = value;
    notifyListeners();
  }
}
