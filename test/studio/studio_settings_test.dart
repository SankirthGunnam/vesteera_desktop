import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/studio/studio_settings.dart';

class _MemStore implements StudioSettingsStore {
  _MemStore([this.data]);
  Map<String, dynamic>? data;
  int saves = 0;
  bool failSave = false;

  @override
  Future<Map<String, dynamic>?> load() async => data;

  @override
  Future<void> save(Map<String, dynamic> values) async {
    if (failSave) throw const FileSystemException('disk full');
    saves++;
    data = values;
  }
}

void main() {
  test('defaults when nothing is saved', () async {
    final s = await PersistentStudioSettings.load(
      _MemStore(),
      defaultFolder: '/x/Vesteera',
    );
    expect(s.shopName, '');
    expect(s.place, '');
    expect(s.defaultInches, isFalse);
    expect(s.libraryFolder, '/x/Vesteera');
  });

  test('default folder is under Documents/Vesteera', () {
    final s = PersistentStudioSettings.inMemory();
    expect(s.libraryFolder, contains('Documents'));
    expect(s.libraryFolder, endsWith('Vesteera'));
  });

  test('setters trim, persist and notify only on change', () async {
    final store = _MemStore();
    final s = await PersistentStudioSettings.load(store, defaultFolder: '/a');
    var notified = 0;
    s.addListener(() => notified++);

    await s.setShopName('  Lakshmi Tailors ');
    expect(s.shopName, 'Lakshmi Tailors');
    await s.setShopName('Lakshmi Tailors');
    await s.setPlace('Hyderabad');
    await s.setDefaultInches(true);
    await s.setDefaultInches(true);
    await s.setLibraryFolder(' /b ');
    await s.setLibraryFolder('/b');
    await s.setLibraryFolder('   ');
    expect(notified, 4);
    expect(store.saves, 4);
    expect(store.data, {
      'shopName': 'Lakshmi Tailors',
      'place': 'Hyderabad',
      'defaultInches': true,
      'libraryFolder': '/b',
    });

    final again = await PersistentStudioSettings.load(store);
    expect(again.shopName, 'Lakshmi Tailors');
    expect(again.defaultInches, isTrue);
    expect(again.libraryFolder, '/b');
  });

  test('a failing save keeps the value for the session', () async {
    final store = _MemStore()..failSave = true;
    final s = await PersistentStudioSettings.load(store, defaultFolder: '/a');
    await s.setShopName('Kept');
    expect(s.shopName, 'Kept');
  });

  test('wrong-typed saved values fall back to defaults', () async {
    final s = await PersistentStudioSettings.load(
      _MemStore({'shopName': 3, 'defaultInches': 'yes', 'libraryFolder': ''}),
      defaultFolder: '/d',
    );
    expect(s.shopName, '');
    expect(s.defaultInches, isFalse);
    expect(s.libraryFolder, '/d');
  });

  group('FileStudioSettingsStore', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('studio_set'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('round trips, creating the folder, no temp files left', () async {
      final file = File('${dir.path}/nested/studio.json');
      final store = FileStudioSettingsStore(file);
      expect(await store.load(), isNull);
      await store.save({'shopName': 'A'});
      expect((await store.load())!['shopName'], 'A');
      expect(file.parent.listSync().map((e) => e.path), [file.path]);
    });

    test('a damaged file loads as defaults', () async {
      final file = File('${dir.path}/studio.json')..writeAsStringSync('{oops');
      expect(await FileStudioSettingsStore(file).load(), isNull);
      file.writeAsStringSync('[1,2]');
      expect(await FileStudioSettingsStore(file).load(), isNull);
      final s = await PersistentStudioSettings.load(
        FileStudioSettingsStore(file),
        defaultFolder: '/z',
      );
      expect(s.libraryFolder, '/z');
    });

    test('standard() points at studio.json', () {
      expect(
        FileStudioSettingsStore.standard().file.path,
        endsWith('studio.json'),
      );
    });
  });
}
