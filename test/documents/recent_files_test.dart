import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/recent_files.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';

class MemoryStore implements RecentStore {
  MemoryStore([this.entries = const []]);
  List<RecentEntry> entries;
  int saves = 0;
  @override
  Future<List<RecentEntry>> load() async => entries;
  @override
  Future<void> save(List<RecentEntry> e) async {
    entries = List.of(e);
    saves++;
  }
}

MeasurementDocument doc(String name) => MeasurementDocument(
  customerName: name,
  request: const DraftRequest(
    garment: GarmentKind.lehenga,
    bustMm: 1,
    waistMm: 1,
    hipMm: 1,
    shoulderMm: 1,
    blouseLengthMm: 1,
    bustLevelMm: 1,
    sleeveLengthMm: 1,
    sleeveRoundMm: 1,
    frontNeckMm: 1,
    backNeckMm: 1,
    armholeDepthMm: 1,
    skirtLengthMm: 1,
    kaliCount: 1,
    gheraMm: 1,
    waistEaseMm: 1,
    panelCount: 1,
    beltWidthMm: 1,
    kameezLengthMm: 1,
    acrossBackMm: 1,
    slitLengthMm: 1,
  ),
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('vest_rec'));
  tearDown(() async => dir.delete(recursive: true));

  Future<SavedDocument> saved(String name) async {
    final path = '${dir.path}/$name.vesteera';
    File(path).writeAsStringSync('{}');
    return SavedDocument(path: path, document: doc(name));
  }

  test('newest first, dedupe moves to top and refreshes', () async {
    final r = await PersistentRecentFiles.load(MemoryStore());
    final a = await saved('a');
    final b = await saved('b');
    await r.record(a);
    await r.record(b);
    expect(r.entries.map((e) => e.customerName), ['b', 'a']);
    await r.record(SavedDocument(path: a.path, document: doc('A renamed')));
    expect(r.entries.map((e) => e.customerName), ['A renamed', 'b']);
    expect(r.entries.first.garmentLabel, 'Lehenga');
  });

  test('caps at 12 and notifies', () async {
    final r = await PersistentRecentFiles.load(MemoryStore());
    var notified = 0;
    r.addListener(() => notified++);
    for (var i = 0; i < 15; i++) {
      await r.record(await saved('c$i'));
    }
    expect(r.entries.length, RecentFiles.maxEntries);
    expect(r.entries.first.customerName, 'c14');
    expect(r.entries.last.customerName, 'c3');
    expect(notified, 15);
  });

  test('forget removes one entry but not the file', () async {
    final store = MemoryStore();
    final r = await PersistentRecentFiles.load(store);
    final a = await saved('a');
    await r.record(a);
    await r.forget(a.path);
    expect(r.entries, isEmpty);
    expect(store.entries, isEmpty);
    expect(File(a.path).existsSync(), isTrue);
    await r.forget('/not/there'); // no throw
  });

  test('pruneMissing drops deleted files and counts them', () async {
    final r = await PersistentRecentFiles.load(MemoryStore());
    final a = await saved('a');
    final b = await saved('b');
    await r.record(a);
    await r.record(b);
    File(a.path).deleteSync();
    expect(await r.pruneMissing(), 1);
    expect(r.entries.single.customerName, 'b');
    expect(await r.pruneMissing(), 0);
  });

  test('load prunes missing files and persists the result', () async {
    final a = await saved('a');
    final store = MemoryStore([
      RecentEntry(
        path: a.path,
        customerName: 'a',
        garmentLabel: 'Lehenga',
        savedAt: DateTime.utc(2026, 1, 1),
      ),
      RecentEntry(
        path: '${dir.path}/gone.vesteera',
        customerName: 'gone',
        garmentLabel: 'Lehenga',
        savedAt: DateTime.utc(2026, 1, 2),
      ),
    ]);
    final r = await PersistentRecentFiles.load(store);
    expect(r.entries.map((e) => e.customerName), ['a']);
    expect(store.entries.length, 1);
  });

  test('FileRecentStore persists across instances', () async {
    final file = File('${dir.path}/sub/recent.json');
    final r1 = await PersistentRecentFiles.load(FileRecentStore(file));
    await r1.record(await saved('a'));
    await r1.record(await saved('b'));
    final r2 = await PersistentRecentFiles.load(FileRecentStore(file));
    expect(r2.entries.map((e) => e.customerName), ['b', 'a']);
  });

  test('damaged store file yields an empty list', () async {
    final file = File('${dir.path}/recent.json')..writeAsStringSync('{{{nope');
    expect(await FileRecentStore(file).load(), isEmpty);
    file.writeAsStringSync('{"entries": 5}');
    expect(await FileRecentStore(file).load(), isEmpty);
    file.writeAsStringSync('{"entries": [{"path": 3}]}');
    expect(await FileRecentStore(file).load(), isEmpty);
    expect(
      (await PersistentRecentFiles.load(FileRecentStore(file))).entries,
      isEmpty,
    );
  });

  test('save failure is swallowed', () async {
    final blocker = File('${dir.path}/blocker')..writeAsStringSync('x');
    // parent "directory" is a file, so the save must fail quietly
    final store = FileRecentStore(File('${blocker.path}/recent.json'));
    await store.save([]);
  });

  test('standard store file name', () {
    expect(FileRecentStore.standard().file.path, endsWith('recent.json'));
  });
}
