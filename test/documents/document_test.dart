import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/documents/document_service.dart';
import 'package:vesteera_desktop/domain/draft_request_ops.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

DraftRequest request([GarmentKind g = GarmentKind.sareeBlouse]) => DraftRequest(
  garment: g,
  bustMm: 914.4,
  waistMm: 762,
  hipMm: 0,
  shoulderMm: 355.6,
  blouseLengthMm: 360,
  bustLevelMm: 250,
  sleeveLengthMm: 0,
  sleeveRoundMm: 0,
  frontNeckMm: 90,
  backNeckMm: 100,
  armholeDepthMm: 0,
  skirtLengthMm: 0,
  kaliCount: 6,
  gheraMm: 0,
  waistEaseMm: 0,
  panelCount: 0,
  beltWidthMm: 0,
  kameezLengthMm: 0,
  acrossBackMm: 0,
  slitLengthMm: 0,
);

const panel = PanelInput(
  id: 'front',
  name: 'Front',
  stitchLine: [
    Point2(x: 0, y: 0),
    Point2(x: 100.25, y: -3.5),
    Point2(x: 80, y: 200),
  ],
  seamAllowanceMm: 15,
  notches: [
    Notch(t: 0.25, id: 'a'),
    Notch(t: 0.75, id: 'b'),
  ],
  grainline: GrainLine(start: Point2(x: 10, y: 10), end: Point2(x: 10, y: 90)),
  foldLine: [Point2(x: 0, y: 0), Point2(x: 0, y: 200)],
  label: 'CF - cut on fold',
  cutCount: 2,
  mirror: true,
);

MeasurementDocument doc({List<PanelInput>? panels}) => MeasurementDocument(
  customerName: 'Anita Rao',
  notes: 'Silk, loose fit',
  request: request(),
  inches: true,
  panels: panels,
  createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
  updatedAt: DateTime.utc(2026, 2, 3, 4, 5, 6),
);

MeasurementDocument roundTrip(MeasurementDocument d) =>
    MeasurementDocument.fromJson(
      jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>,
    );

Map<String, dynamic> valid() => doc().toJson();

void expectDamaged(Map<String, dynamic> json, [String? text]) {
  expect(
    () => MeasurementDocument.fromJson(json),
    throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        text == null ? isNotEmpty : contains(text),
      ),
    ),
  );
}

// Panels hold Lists, which compare by identity, so compare their JSON.
String _json(List<PanelInput> ps) =>
    jsonEncode(doc(panels: ps).toJson()['panels']);

void main() {
  group('MeasurementDocument json', () {
    test('round-trips without panels', () {
      final back = roundTrip(doc());
      expect(back.request, request());
      expect(back.customerName, 'Anita Rao');
      expect(back.notes, 'Silk, loose fit');
      expect(back.inches, isTrue);
      expect(back.panels, isNull);
      expect(back.createdAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
      expect(back.updatedAt, DateTime.utc(2026, 2, 3, 4, 5, 6));
      expect(back.toJson()['version'], 1);
    });

    test('round-trips customerId and phone', () {
      final d = doc().copyWith(customerId: 'abc123', phone: '+91 98450 12345');
      expect(d.toJson()['customerId'], 'abc123');
      final back = roundTrip(d);
      expect(back.customerId, 'abc123');
      expect(back.phone, '+91 98450 12345');
    });

    test('older version-1 files without customerId or phone still load', () {
      final old = valid()
        ..remove('customerId')
        ..remove('phone');
      final back = MeasurementDocument.fromJson(old);
      expect(back.customerId, '');
      expect(back.phone, '');
      expect(back.customerName, 'Anita Rao');
    });

    test('optional blouse fields stay absent when null and load as null', () {
      final json = doc().toJson();
      for (final key in [
        'armholeRoundMm',
        'upperChestMm',
        'frontLengthMm',
        'apexDistanceMm',
        'elbowRoundMm',
        'sleeveEndRoundMm',
        'underbustMm',
      ]) {
        expect(json.containsKey(key), isFalse, reason: key);
      }
      final back = MeasurementDocument.fromJson(json);
      expect(back.request.armholeRoundMm, isNull);
      expect(back.request.underbustMm, isNull);
    });

    test('optional blouse fields round-trip and are validated', () {
      final withFields = doc().copyWith(
        request: request().copyWith(
          armholeRoundMm: 430,
          upperChestMm: 840,
          frontLengthMm: 385,
          apexDistanceMm: 190,
          elbowRoundMm: 250,
          sleeveEndRoundMm: 240,
          underbustMm: 760,
        ),
      );
      final back = roundTrip(withFields);
      expect(back.request.armholeRoundMm, 430);
      expect(back.request.upperChestMm, 840);
      expect(back.request.frontLengthMm, 385);
      expect(back.request.apexDistanceMm, 190);
      expect(back.request.elbowRoundMm, 250);
      expect(back.request.sleeveEndRoundMm, 240);
      expect(back.request.underbustMm, 760);
      expectDamaged({...valid(), 'armholeRoundMm': -3}, 'negative');
      expectDamaged({...valid(), 'upperChestMm': 'wide'}, 'not a number');
    });

    test('round-trips panels losslessly', () {
      final back = roundTrip(doc(panels: [panel, panel]));
      expect(_json(back.panels!), _json([panel, panel]));
    });

    test('round-trips a panel with all optionals absent', () {
      const bare = PanelInput(
        id: 'x',
        name: 'X',
        stitchLine: [],
        seamAllowanceMm: 0,
        notches: [],
        cutCount: 1,
        mirror: false,
      );
      expect(_json(roundTrip(doc(panels: [bare])).panels!), _json([bare]));
    });

    test('every garment survives', () {
      for (final g in GarmentKind.values) {
        final d = MeasurementDocument(
          customerName: '',
          request: request(g),
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        );
        expect(roundTrip(d).request.garment, g);
      }
    });

    test('garmentLabel', () {
      expect(
        [
          for (final g in GarmentKind.values)
            MeasurementDocument(
              customerName: '',
              request: request(g),
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ).garmentLabel,
        ],
        ['Saree blouse', 'Lehenga', 'Petticoat', 'Kameez'],
      );
    });

    test('copyWith keeps, replaces and clears', () {
      final d = doc(panels: [panel]);
      expect(d.copyWith(customerName: 'B').customerName, 'B');
      expect(d.copyWith(notes: 'n').panels, [panel]);
      expect(d.copyWith(clearPanels: true).panels, isNull);
      expect(d.copyWith(panels: const []).panels, isEmpty);
      final t = DateTime.utc(2027);
      expect(d.copyWith(updatedAt: t).updatedAt, t);
      expect(d.copyWith(updatedAt: t).createdAt, d.createdAt);
    });

    test('rejects bad versions', () {
      expectDamaged({'hello': 1}, 'not a Vesteera file');
      expectDamaged({...valid(), 'version': 'one'}, 'not a Vesteera file');
      expectDamaged({...valid(), 'version': 0}, 'not a Vesteera file');
      expectDamaged({...valid(), 'version': 2}, 'newer version');
    });

    test('rejects missing and wrong-typed fields', () {
      for (final key in valid().keys.where((k) => k != 'version')) {
        if (key != 'customerId' && key != 'phone') {
          expectDamaged({...valid()}..remove(key), 'damaged');
        }
        expectDamaged({...valid(), key: <String>[]}, 'damaged');
      }
      expectDamaged({...valid(), 'kaliCount': 1.5}, 'damaged');
      expectDamaged({...valid(), 'createdAt': 'yesterday'}, 'damaged');
    });

    test('rejects unknown garment', () {
      expectDamaged({...valid(), 'garment': 'tuxedo'}, 'garment');
    });

    test('rejects NaN, infinite and negative numbers', () {
      expectDamaged({...valid(), 'bustMm': double.nan}, 'damaged');
      expectDamaged({...valid(), 'bustMm': double.infinity}, 'damaged');
      expectDamaged({...valid(), 'bustMm': -1}, 'negative');
      expectDamaged({...valid(), 'kaliCount': -2}, 'negative');
    });

    test('rejects damaged panels', () {
      expectDamaged({...valid(), 'panels': 'x'}, 'damaged');
      expectDamaged({
        ...valid(),
        'panels': [5],
      }, 'damaged');
      final p = Map<String, dynamic>.from(panel.toJsonForTest());
      expectDamaged({
        ...valid(),
        'panels': [
          {...p, 'stitchLine': 'no'},
        ],
      }, 'damaged');
      expectDamaged({
        ...valid(),
        'panels': [
          {
            ...p,
            'stitchLine': [
              {'x': 1},
            ],
          },
        ],
      }, 'damaged');
      expectDamaged({
        ...valid(),
        'panels': [
          {...p}..remove('mirror'),
        ],
      }, 'damaged');
      expectDamaged({
        ...valid(),
        'panels': [
          {
            ...p,
            'notches': [
              {'t': 'a', 'id': 'x'},
            ],
          },
        ],
      }, 'damaged');
    });
  });

  group('FileDocumentService', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('vest_doc'));
    tearDown(() async => dir.delete(recursive: true));

    test('write then read, atomically, creating parent dirs', () async {
      final svc = FileDocumentService();
      final path = '${dir.path}/a/b/x.vesteera';
      await svc.write(path, doc(panels: [panel]));
      expect(_json((await svc.read(path)).panels!), _json([panel]));
      expect(Directory('${dir.path}/a/b').listSync().map((e) => e.path), [
        path,
      ]);
      expect(File(path).readAsStringSync(), contains('\n  "version": 1'));
      // overwrite leaves no temp file either
      await svc.write(path, doc());
      expect(Directory('${dir.path}/a/b').listSync().length, 1);
    });

    test('read: missing file => FileSystemException', () async {
      await expectLater(
        FileDocumentService().read('${dir.path}/nope.vesteera'),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('read: bad content => FormatException', () async {
      final f = File('${dir.path}/bad.vesteera')..writeAsStringSync('{oops');
      await expectLater(
        FileDocumentService().read(f.path),
        throwsA(isA<FormatException>()),
      );
      f.writeAsStringSync('[1,2]');
      await expectLater(
        FileDocumentService().read(f.path),
        throwsA(isA<FormatException>()),
      );
      f.writeAsBytesSync([0xff, 0xfe, 0x00]);
      await expectLater(
        FileDocumentService().read(f.path),
        throwsA(isA<FormatException>()),
      );
    });

    test('suggested name is sanitised', () {
      expect(
        FileDocumentService.suggestFileName(doc()),
        'Anita Rao - Saree blouse.vesteera',
      );
      expect(
        FileDocumentService.suggestFileName(
          doc().copyWith(customerName: ' A/B:C*?"<>|\\ D. '),
        ),
        'A B C D - Saree blouse.vesteera',
      );
      expect(
        FileDocumentService.suggestFileName(doc().copyWith(customerName: '  ')),
        'Untitled - Saree blouse.vesteera',
      );
    });

    test('saveAs saves straight into a missing studio folder', () async {
      final studio = '${dir.path}/Vesteera';
      expect(Directory(studio).existsSync(), isFalse);
      var asked = false;
      final svc = FileDocumentService(
        savePicker:
            ({
              required suggestedName,
              required typeGroup,
              initialDirectory,
            }) async {
              asked = true;
              return null;
            },
      );
      final first = await svc.saveAs(
        doc(),
        suggestedName: 'Damu',
        initialDirectory: studio,
      );
      final second = await svc.saveAs(
        doc(),
        suggestedName: 'Damu',
        initialDirectory: studio,
      );
      expect(asked, isFalse);
      expect(first!.path, '$studio/Damu.vesteera');
      expect(second!.path, '$studio/Damu (2).vesteera');
      expect(File(first.path).existsSync(), isTrue);
    });

    test('saveAs asks where to save when the folder is unusable', () async {
      final blocker = File('${dir.path}/file')..writeAsStringSync('x');
      var asked = false;
      final svc = FileDocumentService(
        savePicker:
            ({
              required suggestedName,
              required typeGroup,
              initialDirectory,
            }) async {
              asked = true;
              return '${dir.path}/chosen';
            },
      );
      final saved = await svc.saveAs(
        doc(),
        initialDirectory: '${blocker.path}/Vesteera',
      );
      expect(asked, isTrue);
      expect(saved!.path, '${dir.path}/chosen.vesteera');
    });

    test('saveAs passes the suggestion and appends the extension', () async {
      String? asked;
      final svc = FileDocumentService(
        savePicker:
            ({
              required suggestedName,
              required typeGroup,
              initialDirectory,
            }) async {
              asked = suggestedName;
              expect(typeGroup.label, 'Vesteera measurements');
              expect(typeGroup.extensions, ['vesteera']);
              return '${dir.path}/chosen';
            },
      );
      final saved = await svc.saveAs(doc());
      expect(asked, 'Anita Rao - Saree blouse.vesteera');
      expect(saved!.path, '${dir.path}/chosen.vesteera');
      expect(File(saved.path).existsSync(), isTrue);

      final svc2 = FileDocumentService(
        savePicker:
            ({
              required suggestedName,
              required typeGroup,
              initialDirectory,
            }) async {
              asked = suggestedName;
              return '${dir.path}/two.VESTEERA';
            },
      );
      final s2 = await svc2.saveAs(doc(), suggestedName: 'mine.vesteera');
      expect(asked, 'mine.vesteera');
      expect(s2!.path, '${dir.path}/two.VESTEERA');
    });

    test('saveAs passes the initial directory to the picker', () async {
      String? dirAsked;
      final svc = FileDocumentService(
        savePicker:
            ({
              required suggestedName,
              required typeGroup,
              initialDirectory,
            }) async {
              dirAsked = initialDirectory;
              return '${dir.path}/d.vesteera';
            },
      );
      await svc.saveAs(doc(), initialDirectory: '/some/folder');
      expect(dirAsked, '/some/folder');
      await svc.saveAs(doc());
      expect(dirAsked, isNull);
    });

    test('cancelled dialogs return null', () async {
      final svc = FileDocumentService(
        savePicker: ({
          required suggestedName,
          required typeGroup,
          initialDirectory,
        }) async => null,
        openPicker: ({required typeGroup}) async => null,
      );
      expect(await svc.saveAs(doc()), isNull);
      expect(await svc.openWithDialog(), isNull);
    });

    test('openWithDialog reads the chosen file', () async {
      final path = '${dir.path}/o.vesteera';
      await FileDocumentService().write(path, doc());
      final svc = FileDocumentService(
        openPicker: ({required typeGroup}) async => path,
      );
      final opened = await svc.openWithDialog();
      expect(opened!.path, path);
      expect(opened.document.customerName, 'Anita Rao');
    });
  });
}

extension on PanelInput {
  Map<String, dynamic> toJsonForTest() =>
      (doc(panels: [this]).toJson()['panels'] as List).first
          as Map<String, dynamic>;
}
