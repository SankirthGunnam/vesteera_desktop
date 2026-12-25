// SHARED CONTRACT for the studio shell build (Home, Customers, Settings...).
//
// Several people build against this file at once. Do NOT change a signature
// without the lead's say-so; additive changes only if unavoidable. Bodies marked
// `throw UnimplementedError()` are filled in by the data-layer agent in the
// file named in each comment. Design spec: docs/design/dashboard/direction.md,
// mock: docs/design/dashboard/mock.html, screenshots: .../previews/*.png.
import 'package:flutter/foundation.dart' show Listenable;
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// The top-level places in the left rail.
enum StudioSection { home, customers, garments, table, settings }

/// One `.vesteera` file as the library sees it (a customer has one file per
/// garment). Built by scanning the library folder. Unreadable files are kept
/// with [error] set so the UI can say what is wrong instead of hiding them.
class LibraryFile {
  const LibraryFile({
    required this.path,
    required this.customerId,
    required this.customerName,
    required this.phone,
    required this.garment,
    required this.garmentLabel,
    required this.updatedAt,
    this.notes = '',
    this.panels,
    this.bustMm,
    this.waistMm,
    this.hipMm,
    this.lengthMm,
    this.error,
  });

  /// Absolute path of the file.
  final String path;

  /// Stable, automatically generated id shared by all of one customer's files.
  /// Empty when [error] is set.
  final String customerId;
  final String customerName;

  /// As typed by the tailor (may contain spaces, +91, dashes). Empty if none.
  final String phone;
  final GarmentKind garment;
  final String garmentLabel;
  final DateTime updatedAt;
  final String notes;

  /// Saved panels, for drawing the thumbnail; null = measurements only.
  final List<PanelInput>? panels;

  /// Headline measurements in millimetres; null when 0/not applicable to this
  /// garment. [lengthMm] is blouse / skirt(ghera-length) / kameez length.
  final double? bustMm;
  final double? waistMm;
  final double? hipMm;
  final double? lengthMm;

  /// Plain-language reason the file could not be read, or null when fine.
  final String? error;

  bool get hasPanels => panels != null && panels!.isNotEmpty;
  bool get isReadable => error == null;
  String get fileName => path.split(RegExp(r'[\\/]')).last;
}

/// One person, with all their files (newest first). Built by grouping
/// [LibraryFile]s on `customerId`.
class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.files,
  });

  final String id;

  /// Name/phone/notes come from the most recently saved file.
  final String name;
  final String phone;
  final List<LibraryFile> files;

  LibraryFile get latest => files.first;
  DateTime get updatedAt => latest.updatedAt;
  String get notes => latest.notes;

  /// "Saree blouse +1" style summary used in table rows.
  String get garmentSummary => files.length == 1
      ? latest.garmentLabel
      : '${latest.garmentLabel} +${files.length - 1}';

  /// Two-letter initials for avatars ("Kavya Reddy" -> "KR").
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    final list = parts.toList();
    final first = list.first[0];
    final last = list.length > 1 ? list.last[0] : '';
    return (first + last).toUpperCase();
  }
}

/// The customer database: every `.vesteera` file under one folder.
///
/// Implemented in `lib/studio/customer_library.dart` (class `FolderCustomerLibrary`).
abstract interface class CustomerLibrary implements Listenable {
  /// The folder being scanned (from [StudioSettings.libraryFolder]).
  String get folder;

  /// True while a scan is running.
  bool get scanning;

  /// All customers, newest activity first. Excludes unreadable files.
  List<Customer> get customers;

  /// Files that exist but cannot be read (for the error row / banner).
  List<LibraryFile> get unreadable;

  /// Count of readable files.
  int get fileCount;

  /// Readable files saved this calendar month, and last month (for the status
  /// strip: "23 files, 8 more than November").
  int get savedThisMonth;
  int get savedLastMonth;

  /// Re-reads the folder. Called on launch, on folder change and after a save.
  Future<void> refresh();

  /// Finds customers by NAME, by PHONE, or BOTH together. Rules:
  /// - the query is split on whitespace into tokens; EVERY token must match;
  /// - a token matches the name if it is a case-insensitive substring of any
  ///   word-start of the name (so "rao" and "anita r" both find "Anita Rao");
  /// - a token made of digits (ignoring spaces, +, -, brackets) matches when it
  ///   is a substring of the phone's digits ("98450" finds 98450 12345, and
  ///   "+91 98450" finds it too, "9845012345" too);
  /// - empty query returns all [customers].
  /// Results keep the newest-first order.
  List<Customer> search(String query);

  /// Records that [file] was just written, without waiting for a full rescan
  /// (the full [refresh] may follow).
  void noteSaved(LibraryFile file);
}

/// Studio-wide preferences, kept in `studio.json` next to machine.json.
///
/// Implemented in `lib/studio/studio_settings.dart` (`PersistentStudioSettings`).
abstract interface class StudioSettings implements Listenable {
  /// Shop name shown in the rail ("Lakshmi Tailors"); empty = not set yet.
  String get shopName;

  /// Place / sub-title ("Banjara Hills, Hyderabad"); may be empty.
  String get place;

  /// Whether new measurement forms start in inches.
  bool get defaultInches;

  /// Where customer files are kept. Defaults to `<Documents>/Vesteera`
  /// (created on first save).
  String get libraryFolder;

  Future<void> setShopName(String value);
  Future<void> setPlace(String value);
  Future<void> setDefaultInches(bool value);

  /// Changing the folder does not move files; the library rescans.
  Future<void> setLibraryFolder(String value);
}

/// Everything the shell screens need. Built once in main.dart / tests.
/// (The agent owning `documents_scope.dart` adds `library` and `studio` to
/// DocumentsHub with exactly these names.)
typedef LibraryOpen = void Function(LibraryFile file);
