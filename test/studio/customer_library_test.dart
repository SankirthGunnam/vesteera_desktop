import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/document_service.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/studio/customer_library.dart';
import 'package:vesteera_desktop/studio/studio_settings.dart';

DraftRequest req(
  GarmentKind g, {
  double bust = 900,
  double length = 360,
  double skirt = 0,
  double kameez = 0,
}) => DraftRequest(
  garment: g,
  bustMm: bust,
  waistMm: 760,
  hipMm: 0,
  shoulderMm: 350,
  blouseLengthMm: g == GarmentKind.sareeBlouse ? length : 0,
  bustLevelMm: 250,
  sleeveLengthMm: 0,
  sleeveRoundMm: 0,
  frontNeckMm: 90,
  backNeckMm: 100,
  armholeDepthMm: 0,
  skirtLengthMm: skirt,
  kaliCount: 6,
  gheraMm: 0,
  waistEaseMm: 0,
  panelCount: 0,
  beltWidthMm: 0,
  kameezLengthMm: kameez,
  acrossBackMm: 0,
  slitLengthMm: 0,
);

MeasurementDocument mk(
  String name, {
  String id = '',
  String phone = '',
  DateTime? at,
  GarmentKind g = GarmentKind.sareeBlouse,
  DraftRequest? request,
}) => MeasurementDocument(
  customerId: id,
  phone: phone,
  customerName: name,
  request: request ?? req(g),
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: at ?? DateTime.utc(2026, 5, 10, 12),
);

void main() {
  late Directory dir;
  final service = FileDocumentService();
  final now = DateTime(2026, 5, 20, 10);

  setUp(() => dir = Directory.systemTemp.createTempSync('lib_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> put(String rel, MeasurementDocument d) =>
      service.write('${dir.path}/$rel', d);

  FolderCustomerLibrary open([PersistentStudioSettings? s]) =>
      FolderCustomerLibrary(
        s ?? PersistentStudioSettings.inMemory(libraryFolder: dir.path),
        clock: () => now,
      );

  test('groups files by customerId, newest first', () async {
    await put(
      'a1.vesteera',
      mk('Anita Rao', id: 'A', at: DateTime(2026, 5, 1)),
    );
    await put(
      'a2.vesteera',
      mk('Anita R.', id: 'A', at: DateTime(2026, 5, 9), g: GarmentKind.lehenga),
    );
    await put('b.vesteera', mk('Bina', id: 'B', at: DateTime(2026, 5, 15)));
    final lib = open();
    await lib.refresh();
    expect(lib.customers.map((c) => c.id), ['B', 'A']);
    final a = lib.customers[1];
    expect(a.files.map((f) => f.fileName), ['a2.vesteera', 'a1.vesteera']);
    expect(a.name, 'Anita R.'); // from the most recent file
    expect(a.garmentSummary, 'Lehenga +1');
    expect(lib.fileCount, 3);
    expect(lib.scanning, isFalse);
  });

  test(
    'legacy files without an id each appear as their own customer',
    () async {
      await put('x.vesteera', mk('Same Name'));
      await put('y.vesteera', mk('Same Name'));
      final lib = open();
      await lib.refresh();
      expect(lib.customers, hasLength(2));
      expect(lib.customers.first.id, startsWith('file:'));
    },
  );

  test('headline measurements by garment', () async {
    await put('b.vesteera', mk('B', id: '1'));
    await put(
      'l.vesteera',
      mk('L', id: '2', request: req(GarmentKind.lehenga, skirt: 1000)),
    );
    await put(
      'k.vesteera',
      mk('K', id: '3', request: req(GarmentKind.kameez, kameez: 1100, bust: 0)),
    );
    final lib = open();
    await lib.refresh();
    LibraryFile f(String id) =>
        lib.customers.firstWhere((c) => c.id == id).latest;
    expect(f('1').bustMm, 900);
    expect(f('1').lengthMm, 360);
    expect(f('1').hipMm, isNull);
    expect(f('1').waistMm, 760);
    expect(f('2').bustMm, isNull);
    expect(f('2').lengthMm, 1000);
    expect(f('3').bustMm, isNull);
    expect(f('3').lengthMm, 1100);
  });

  test('unreadable files are reported, not hidden or fatal', () async {
    await put('ok.vesteera', mk('Ok', id: 'O'));
    File('${dir.path}/bad.vesteera').writeAsStringSync('not json');
    final lib = open();
    await lib.refresh();
    expect(lib.fileCount, 1);
    expect(lib.customers, hasLength(1));
    expect(lib.unreadable, hasLength(1));
    expect(lib.unreadable.single.error, contains('not a Vesteera file'));
    expect(lib.unreadable.single.customerId, '');
  });

  test('a missing folder is an empty library and is not created', () async {
    final missing = '${dir.path}/nope';
    final lib = open(PersistentStudioSettings.inMemory(libraryFolder: missing));
    await lib.refresh();
    expect(lib.customers, isEmpty);
    expect(lib.unreadable, isEmpty);
    expect(Directory(missing).existsSync(), isFalse);
  });

  test('scans subfolders to depth 3 only and ignores other files', () async {
    await put('d1/ok.vesteera', mk('One', id: '1'));
    await put('d1/d2/d3/ok.vesteera', mk('Three', id: '3'));
    await put('d1/d2/d3/d4/ok.vesteera', mk('Four', id: '4'));
    File('${dir.path}/notes.txt').writeAsStringSync('hi');
    final lib = open();
    await lib.refresh();
    expect(lib.customers.map((c) => c.id).toSet(), {'1', '3'});
  });

  test('month stats use updatedAt against the clock month', () async {
    await put('a.vesteera', mk('A', id: '1', at: DateTime(2026, 5, 2)));
    await put('b.vesteera', mk('B', id: '2', at: DateTime(2026, 5, 19)));
    await put('c.vesteera', mk('C', id: '3', at: DateTime(2026, 4, 30)));
    await put('d.vesteera', mk('D', id: '4', at: DateTime(2026, 3, 30)));
    final lib = open();
    await lib.refresh();
    expect(lib.savedThisMonth, 2);
    expect(lib.savedLastMonth, 1);
  });

  test('last month wraps over the new year', () async {
    await put('a.vesteera', mk('A', id: '1', at: DateTime(2025, 12, 31)));
    final lib = FolderCustomerLibrary(
      PersistentStudioSettings.inMemory(libraryFolder: dir.path),
      clock: () => DateTime(2026, 1, 5),
    );
    await lib.refresh();
    expect(lib.savedLastMonth, 1);
    expect(lib.savedThisMonth, 0);
  });

  test('noteSaved upserts immediately and notifies', () async {
    final lib = open();
    await lib.refresh();
    var n = 0;
    lib.addListener(() => n++);
    final file = FolderCustomerLibrary.libraryFileFrom(
      '${dir.path}/n.vesteera',
      mk('New', id: 'N', phone: '1'),
    );
    lib.noteSaved(file);
    expect(n, 1);
    expect(lib.customers.single.name, 'New');
    lib.noteSaved(
      FolderCustomerLibrary.libraryFileFrom(
        '${dir.path}/n.vesteera',
        mk('Renamed', id: 'N'),
      ),
    );
    expect(lib.customers.single.name, 'Renamed');
    expect(lib.fileCount, 1);
  });

  test('refresh after a folder change rescans the new folder', () async {
    await put('a.vesteera', mk('A', id: '1'));
    final other = Directory.systemTemp.createTempSync('lib_other');
    addTearDown(() => other.deleteSync(recursive: true));
    await service.write('${other.path}/z.vesteera', mk('Zed', id: '9'));
    final settings = PersistentStudioSettings.inMemory(libraryFolder: dir.path);
    final lib = open(settings);
    await lib.refresh();
    expect(lib.customers.single.id, '1');
    await settings.setLibraryFolder(other.path);
    expect(lib.folder, other.path);
    await lib.refresh();
    expect(lib.customers.single.id, '9');
    lib.dispose();
  });

  test('folder change rescans by itself', () async {
    final other = Directory.systemTemp.createTempSync('lib_other');
    addTearDown(() => other.deleteSync(recursive: true));
    await service.write('${other.path}/z.vesteera', mk('Zed', id: '9'));
    final settings = PersistentStudioSettings.inMemory(libraryFolder: dir.path);
    final lib = open(settings);
    await lib.refresh();
    await settings.setLibraryFolder(other.path);
    expect(lib.scanning, isTrue);
    while (lib.scanning) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(lib.customers.single.id, '9');
  });

  test('concurrent refreshes: latest wins, scanning ends false', () async {
    await put('a.vesteera', mk('A', id: '1'));
    final lib = open();
    final first = lib.refresh();
    await put('b.vesteera', mk('B', id: '2'));
    final second = lib.refresh();
    await Future.wait([first, second]);
    expect(lib.scanning, isFalse);
    expect(lib.customers, hasLength(2));
    await Future.wait([lib.refresh(), lib.refresh(), lib.refresh()]);
    expect(lib.customers, hasLength(2));
  });

  test('refresh notifies at start and end', () async {
    final lib = open();
    final states = <bool>[];
    lib.addListener(() => states.add(lib.scanning));
    await lib.refresh();
    expect(states, [true, false]);
  });

  group('search', () {
    late FolderCustomerLibrary lib;
    setUp(() async {
      await put(
        'a.vesteera',
        mk(
          'Anita Rao',
          id: '1',
          phone: '98450 12345',
          at: DateTime(2026, 5, 1),
        ),
      );
      await put(
        'b.vesteera',
        mk(
          'Anita Sharma',
          id: '2',
          phone: '+91 70000-11111',
          at: DateTime(2026, 5, 2),
        ),
      );
      await put(
        'c.vesteera',
        mk(
          'Kavya Reddy',
          id: '3',
          phone: '(040) 5550 1234',
          at: DateTime(2026, 5, 3),
        ),
      );
      await put(
        'd.vesteera',
        mk('No Phone', id: '4', at: DateTime(2026, 5, 4)),
      );
      lib = open();
      await lib.refresh();
    });

    List<String> names(String q) => lib.search(q).map((c) => c.name).toList();

    final table = <String, List<String>>{
      '': ['No Phone', 'Kavya Reddy', 'Anita Sharma', 'Anita Rao'],
      '   ': ['No Phone', 'Kavya Reddy', 'Anita Sharma', 'Anita Rao'],
      'kavya': ['Kavya Reddy'],
      'KAV': ['Kavya Reddy'],
      'kav': ['Kavya Reddy'],
      'anita': ['Anita Sharma', 'Anita Rao'],
      'rao': ['Anita Rao'],
      'REDDY': ['Kavya Reddy'],
      'anita r': ['Anita Rao'],
      'anita sh': ['Anita Sharma'],
      'rao anita': ['Anita Rao'],
      'nit': ['Anita Sharma', 'Anita Rao'],
      'ha': <String>[],
      '98450': ['Anita Rao'],
      '9845012345': ['Anita Rao'],
      '12345': ['Anita Rao'],
      '+91 98450': ['Anita Rao'],
      '+91 98450 12345': ['Anita Rao'],
      '98450 12345': ['Anita Rao'],
      '98450-12345': ['Anita Rao'],
      '+919845012345': [],
      '70000': ['Anita Sharma'],
      '+91 70000 11111': ['Anita Sharma'],
      '917000011111': ['Anita Sharma'],
      '040': ['Kavya Reddy'],
      '5550': ['Kavya Reddy'],
      'anita 98450': ['Anita Rao'],
      'anita 70000': ['Anita Sharma'],
      'rao 70000': [],
      'kavya 98450': [],
      'zzz': [],
      '99999': [],
      'abc123': [],
      'phone': ['No Phone'],
      '+': ['No Phone', 'Kavya Reddy', 'Anita Sharma', 'Anita Rao'],
    };
    for (final e in table.entries) {
      test('"${e.key}"', () => expect(names(e.key), e.value));
    }

    test('duplicate names with different phones are told apart', () async {
      await put(
        'e.vesteera',
        mk(
          'Anita Rao',
          id: '5',
          phone: '90000 00000',
          at: DateTime(2026, 5, 6),
        ),
      );
      await lib.refresh();
      expect(lib.search('anita rao').map((c) => c.id), ['5', '1']);
      expect(lib.search('anita rao 90000').map((c) => c.id), ['5']);
      expect(lib.search('anita rao 98450').map((c) => c.id), ['1']);
    });
  });
}
