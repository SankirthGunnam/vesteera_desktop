import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/measure/garment_spec.dart';
import 'package:vesteera_desktop/measure/measure_form.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';

import '../support/fake_pattern_engine.dart';

const _essentialsIn = <String, String>{
  'bust_round': '36',
  'waist_round': '29',
  'shoulder': '14',
  'blouse_length': '15',
  'sleeve_length': '6.5',
  'sleeve_round': '12.5',
  'armhole_round': '16.5',
  'shoulder_to_apex': '9.5',
  'front_neck': '5',
  'back_neck': '4',
};

MeasureFormState filled() {
  final form = MeasureFormState();
  _essentialsIn.forEach(form.setText);
  return form;
}

void main() {
  group('parsing and conversion', () {
    test('parseLength understands decimals and fractions', () {
      expect(parseLength('36'), 36);
      expect(parseLength('36.5'), 36.5);
      expect(parseLength('36,5'), 36.5);
      expect(parseLength('36 1/2'), 36.5);
      expect(parseLength('1/4'), 0.25);
      expect(parseLength(' 7 3/4 '), 7.75);
      expect(parseLength('abc'), isNull);
      expect(parseLength('3..2'), isNull);
      expect(parseLength('1/0'), isNull);
      expect(parseLength(''), isNull);
    });

    test('inches are stored exactly in millimetres', () {
      final form = MeasureFormState()..setText('bust_round', '36');
      expect(form.mmOf('bust_round'), closeTo(914.4, 1e-9));
      expect(form.echoOf('bust_round'), '= 914 mm');
      expect(form.textOf('bust_round'), '36.0');
    });

    test('cm is stored as 10 mm per cm', () {
      final form = MeasureFormState(inches: false)
        ..setText('bust_round', '91.5');
      expect(form.mmOf('bust_round'), closeTo(915, 1e-9));
      expect(form.textOf('bust_round'), '91.5');
    });

    test('display rounds inches to one decimal, quarters keep two', () {
      final form = MeasureFormState()..setText('bust_round', '36.04');
      expect(form.textOf('bust_round'), '36.0');
      form.setText('bust_round', '36.25');
      expect(form.textOf('bust_round'), '36.25');
      form.setText('bust_round', '36.75');
      expect(form.textOf('bust_round'), '36.75');
    });

    test('toggling units keeps the millimetres', () {
      final form = MeasureFormState()..setText('bust_round', '36');
      final mm = form.mmOf('bust_round');
      form.setInches(false);
      expect(form.mmOf('bust_round'), mm);
      expect(form.textOf('bust_round'), '91.4');
      form.setInches(true);
      expect(form.textOf('bust_round'), '36.0');
    });

    test('nudge moves a quarter inch, and half a cm', () {
      final form = MeasureFormState()..setText('waist_round', '29');
      form.nudge('waist_round', 1);
      expect(form.mmOf('waist_round'), closeTo(29.25 * 25.4, 1e-9));
      form.nudge('waist_round', -1);
      form.nudge('waist_round', -1);
      expect(form.mmOf('waist_round'), closeTo(28.75 * 25.4, 1e-9));
      form.setInches(false);
      form.setTyped('waist_round', 700);
      form.nudge('waist_round', 1);
      expect(form.mmOf('waist_round'), 705);
    });

    test('nudging an off-grid value snaps to the next quarter', () {
      final form = MeasureFormState()..setText('waist_round', '29.1');
      form.nudge('waist_round', 1);
      expect(form.mmOf('waist_round'), closeTo(29.25 * 25.4, 1e-9));
    });

    test('nudging an empty field starts mid-range and counts as typed', () {
      final form = MeasureFormState()..nudge('bust_round', 1);
      expect(form.sourceOf('bust_round'), FieldSource.typed);
      expect(form.mmOf('bust_round')! / 25.4, closeTo(37, 0.01));
    });

    test('tips convert their inch numbers in cm mode', () {
      expect(
        convertInchesInText('about 6 in below the neck', true),
        'about 6 in below the neck',
      );
      expect(
        convertInchesInText('about 6 in below the neck', false),
        'about 15 cm below the neck',
      );
      expect(
        convertInchesInText('Formula: back plus 1 in', false),
        'Formula: back plus 2.5 cm',
      );
      expect(
        convertInchesInText('Round the fullest upper arm', false),
        'Round the fullest upper arm',
      );
      final form = MeasureFormState();
      final across = GarmentSpec.sareeBlouse.field('across_back')!;
      expect(form.tipFor(across), contains('6 in'));
      form.setInches(false);
      expect(form.tipFor(across), contains('15 cm'));
      expect(form.tipFor(across), isNot(contains(' in ')));
    });
  });

  group('ranges and warnings', () {
    test('a value inside the usual range has no issue', () {
      final form = MeasureFormState()..setText('waist_round', '30');
      expect(form.issueOf('waist_round'), isNull);
    });

    test('outside the usual range warns and does not block', () {
      final form = MeasureFormState()..setText('waist_round', '44');
      final issue = form.issueOf('waist_round')!;
      expect(issue.severity, IssueSeverity.warning);
      expect(issue.message, 'Unusual. Usual 24-42 in.');
      expect(form.errorFields, isEmpty);
    });

    test('outside the hard range is an error in inches and cm', () {
      final form = MeasureFormState()..setText('bust_round', '91');
      expect(form.issueOf('bust_round')!.isError, isTrue);
      expect(
        form.issueOf('bust_round')!.message,
        'That cannot be right (20-70 in).',
      );
      form.setInches(false);
      expect(
        form.issueOf('bust_round')!.message,
        'That cannot be right (51-178 cm).',
      );
    });

    test('hard range edges are accepted', () {
      final form = MeasureFormState()..setText('bust_round', '20');
      expect(form.issueOf('bust_round')!.isError, isFalse);
      form.setText('bust_round', '70');
      expect(form.issueOf('bust_round')!.isError, isFalse);
      form.setText('bust_round', '19.9');
      expect(form.issueOf('bust_round')!.isError, isTrue);
    });

    test('text that is not a number is an error in plain words', () {
      final form = MeasureFormState()..setText('bust_round', 'abc');
      expect(form.issueOf('bust_round')!.message, contains('Numbers only'));
      expect(form.mmOf('bust_round'), isNull);
      form.setText('bust_round', '');
      expect(form.issueOf('bust_round'), isNull);
    });

    test('cross-checks: upper chest, waist, shoulder, armhole', () {
      final form = MeasureFormState()
        ..setText('bust_round', '36')
        ..setText('upper_chest', '40');
      expect(form.issueOf('upper_chest')!.severity, IssueSeverity.warning);
      form.setText('waist_round', '44');
      expect(form.issueOf('waist_round')!.severity, IssueSeverity.warning);
      form.setText('shoulder', '20');
      expect(form.issueOf('shoulder')!.severity, IssueSeverity.warning);
      form.setText('armhole_round', '12');
      expect(form.issueOf('armhole_round')!.severity, IssueSeverity.warning);
    });

    test('a neck near the bust point warns; deeper than it is an error', () {
      final form = MeasureFormState()
        ..setText('shoulder_to_apex', '9.5')
        ..setText('front_neck', '8');
      expect(
        form.issueOf('front_neck')!.message,
        'Near the bust point (apex 9.5 in).',
      );
      expect(form.issueOf('front_neck')!.isError, isFalse);
      form.setText('front_neck', '10');
      expect(form.issueOf('front_neck')!.isError, isTrue);
      expect(form.canDraft, isFalse);
    });

    test('a long sleeve without an elbow round nudges', () {
      final form = MeasureFormState()..setText('sleeve_length', '14');
      expect(form.issueOf('sleeve_length')!.message, contains('Elbow round'));
      form.setText('elbow_round', '10');
      expect(form.issueOf('sleeve_length'), isNull);
    });

    test('front length shorter than back warns', () {
      final form = MeasureFormState()
        ..setText('blouse_length', '15')
        ..setText('front_length', '14');
      expect(form.issueOf('front_length')!.severity, IssueSeverity.warning);
    });
  });

  group('progress', () {
    test('a blank form has 0 of 10 and cannot draft', () {
      final form = MeasureFormState();
      expect(form.progress, 0);
      expect(form.essentialCount, 10);
      expect(form.missingEssentials, hasLength(10));
      expect(form.canDraft, isFalse);
      expect(form.buildRequest().bustMm, 0);
    });

    test('typed essentials count; the ten make it ready', () {
      final form = filled();
      expect(form.progress, 10);
      expect(form.missingEssentials, isEmpty);
      expect(form.canDraft, isTrue);
    });

    test('values from a size are not counted until typed or confirmed', () {
      final form = MeasureFormState()..applySize(36);
      expect(form.progress, 0);
      expect(form.fromSizeCount, 7);
      expect(form.missingEssentials, hasLength(10));
      form.confirm('bust_round');
      expect(form.progress, 1);
      expect(form.sourceOf('bust_round'), FieldSource.typed);
      form.setText('waist_round', '28');
      expect(form.progress, 2);
      expect(form.canDraft, isFalse);
    });

    test(
      'a size plus armhole and both necks can reach ready after confirms',
      () {
        final form = MeasureFormState()..applySize(36);
        for (final f in GarmentSpec.sareeBlouse.essentials) {
          if (form.sourceOf(f.key) == FieldSource.fromSize) form.confirm(f.key);
        }
        expect(form.progress, 7);
        form
          ..setText('armhole_round', '16.5')
          ..setText('front_neck', '5')
          ..setText('back_neck', '4');
        expect(form.canDraft, isTrue);
      },
    );

    test('an error value is not counted as measured', () {
      final form = filled()..setText('bust_round', '91');
      expect(form.progress, 9);
      expect(form.errorFields.map((f) => f.key), ['bust_round']);
      expect(form.canDraft, isFalse);
    });

    test('advanced fields never count toward the ten', () {
      final form = MeasureFormState()..setText('upper_chest', '33');
      expect(form.progress, 0);
      expect(form.addedAdvanced.map((f) => f.key), ['upper_chest']);
    });
  });

  group('size picker', () {
    test('fills only the chart fields and never armhole or neck depths', () {
      final form = MeasureFormState()..applySize(36);
      for (final k in [
        'bust_round',
        'waist_round',
        'shoulder',
        'blouse_length',
        'sleeve_length',
        'sleeve_round',
        'shoulder_to_apex',
      ]) {
        expect(form.sourceOf(k), FieldSource.fromSize, reason: k);
      }
      for (final k in ['armhole_round', 'front_neck', 'back_neck']) {
        expect(form.valueOf(k).isEmpty, isTrue, reason: k);
      }
      expect(form.mmOf('bust_round'), closeTo(35 * 25.4, 1e-9));
      expect(form.mmOf('waist_round'), closeTo(28 * 25.4, 1e-9));
      // Optional fields only when More measurements is open.
      expect(form.valueOf('upper_chest').isEmpty, isTrue);
    });

    test('also fills upper chest and apex to apex when advanced is open', () {
      final form = MeasureFormState()
        ..setAdvancedOpen(true)
        ..applySize(36);
      expect(form.mmOf('upper_chest'), closeTo(33 * 25.4, 1e-9));
      expect(form.mmOf('apex_to_apex'), closeTo(7 * 25.4, 1e-9));
    });

    test('never overwrites a typed value, even when the size changes', () {
      final form = MeasureFormState()
        ..setText('waist_round', '31')
        ..applySize(36);
      expect(form.sourceOf('waist_round'), FieldSource.typed);
      expect(form.mmOf('waist_round'), closeTo(31 * 25.4, 1e-9));
      form.applySize(40);
      expect(form.mmOf('waist_round'), closeTo(31 * 25.4, 1e-9));
      expect(form.mmOf('bust_round'), closeTo(39 * 25.4, 1e-9));
      expect(form.sourceOf('bust_round'), FieldSource.fromSize);
      expect(form.selectedSize, 40);
    });

    test('remove keeps typed and drops size values', () {
      final form = MeasureFormState()
        ..applySize(36)
        ..setText('waist_round', '31')
        ..removeSize();
      expect(form.selectedSize, isNull);
      expect(form.valueOf('bust_round').isEmpty, isTrue);
      expect(form.mmOf('waist_round'), closeTo(31 * 25.4, 1e-9));
    });

    test('odd sizes interpolate half-way', () {
      final spec = GarmentSpec.sareeBlouse;
      final odd = spec.sizeValues(37)!['bust_round']!;
      final lo = spec.sizeValues(36)!['bust_round']!;
      final hi = spec.sizeValues(38)!['bust_round']!;
      expect(odd, closeTo((lo + hi) / 2, 1e-9));
      expect(spec.sizeValues(28), isNull);
    });

    test('editing a size value makes it typed', () {
      final form = MeasureFormState()
        ..applySize(36)
        ..setText('bust_round', '36');
      expect(form.sourceOf('bust_round'), FieldSource.typed);
    });
  });

  group('clear and undo', () {
    test('clear empties numbers, keeps units and garment; restore undoes', () {
      final form = filled()..setInches(false);
      final snapshot = form.clear();
      expect(form.progress, 0);
      expect(form.inches, isFalse);
      expect(form.garment, GarmentKind.sareeBlouse);
      form.restore(snapshot);
      expect(form.progress, 10);
    });

    test('each garment keeps its own values', () {
      final form = filled()..setGarment(GarmentKind.lehenga);
      expect(form.progress, 0);
      form.setText('waist_round', '28');
      form.setGarment(GarmentKind.sareeBlouse);
      expect(form.progress, 10);
      expect(form.typedCount(GarmentKind.lehenga), 1);
    });
  });

  group('buildRequest', () {
    test('empty optional fields are null and typed ones carry through', () {
      final form = filled()..setText('upper_chest', '33');
      final r = form.buildRequest();
      expect(r.garment, GarmentKind.sareeBlouse);
      expect(r.bustMm, closeTo(36 * 25.4, 1e-9));
      expect(r.bustLevelMm, closeTo(9.5 * 25.4, 1e-9));
      expect(r.armholeRoundMm, closeTo(16.5 * 25.4, 1e-9));
      expect(r.upperChestMm, closeTo(33 * 25.4, 1e-9));
      expect(r.frontLengthMm, isNull);
      expect(r.apexDistanceMm, isNull);
      expect(r.elbowRoundMm, isNull);
      expect(r.sleeveEndRoundMm, isNull);
      expect(r.underbustMm, isNull);
    });

    test('neck depths are only what was typed, never a style default', () {
      final form = MeasureFormState()..setStyle('front_neck', 'v');
      final r = form.buildRequest();
      expect(r.frontNeckMm, 0);
      expect(r.backNeckMm, 0);
      expect(form.styleDefaultFor(form.spec.field('front_neck')!), '7.0 in');
      expect(form.valueOf('front_neck').isEmpty, isTrue);
    });

    test('size values are used in the request', () {
      final form = MeasureFormState()..applySize(36);
      expect(form.buildRequest().waistMm, closeTo(28 * 25.4, 1e-9));
    });

    test('lehenga and petticoat defaults and counts', () {
      final form = MeasureFormState(garment: GarmentKind.lehenga)
        ..setText('waist_round', '28')
        ..setText('kali_count', '16');
      final r = form.buildRequest();
      expect(r.garment, GarmentKind.lehenga);
      expect(r.kaliCount, 16);
      expect(r.waistEaseMm, 40);
      expect(form.spec.essentialCount, 5);
    });
  });

  group('documents', () {
    DraftRequest sample() =>
        FakePatternEngine().sampleDraftRequest(GarmentKind.sareeBlouse);

    MeasurementDocument docFrom(DraftRequest r, {bool inches = false}) =>
        MeasurementDocument(
          customerName: 'Kavya',
          request: r,
          inches: inches,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        );

    test('a saved request reopens with its values marked typed', () {
      final saved = (filled()..setText('upper_chest', '33')).buildRequest();
      final form = MeasureFormState.fromDocument(docFrom(saved, inches: true));
      expect(form.inches, isTrue);
      expect(form.progress, 10);
      expect(form.sourceOf('upper_chest'), FieldSource.typed);
      expect(form.valueOf('elbow_round').isEmpty, isTrue);
      expect(form.buildRequest(), saved);
    });

    test('a size-filled form saves and reopens as typed', () {
      final saved = (MeasureFormState()..applySize(36)).buildRequest();
      final form = MeasureFormState.fromRequest(saved);
      expect(form.sourceOf('bust_round'), FieldSource.typed);
      expect(form.fromSizeCount, 0);
    });

    test('values equal to the engine sample start blank for a draft', () {
      final form = MeasureFormState.fromRequest(sample(), sample: sample());
      expect(form.progress, 0);
      expect(form.valueOf('bust_round').isEmpty, isTrue);
      expect(form.buildRequest().hipMm, 0);
    });

    test('kept body numbers of a draft are typed, the rest stays blank', () {
      final base = sample();
      final request = DraftRequest(
        garment: base.garment,
        bustMm: 950,
        waistMm: base.waistMm,
        hipMm: base.hipMm,
        shoulderMm: base.shoulderMm,
        blouseLengthMm: base.blouseLengthMm,
        bustLevelMm: base.bustLevelMm,
        sleeveLengthMm: base.sleeveLengthMm,
        sleeveRoundMm: base.sleeveRoundMm,
        frontNeckMm: base.frontNeckMm,
        backNeckMm: base.backNeckMm,
        armholeDepthMm: base.armholeDepthMm,
        skirtLengthMm: base.skirtLengthMm,
        kaliCount: base.kaliCount,
        gheraMm: base.gheraMm,
        waistEaseMm: base.waistEaseMm,
        panelCount: base.panelCount,
        beltWidthMm: base.beltWidthMm,
        kameezLengthMm: base.kameezLengthMm,
        acrossBackMm: base.acrossBackMm,
        slitLengthMm: base.slitLengthMm,
      );
      final form = MeasureFormState.fromRequest(request, sample: base);
      expect(form.mmOf('bust_round'), 950);
      expect(form.progress, 1);
    });

    test('toDocument carries request and units', () {
      final form = filled()..setInches(false);
      final doc = form.toDocument(docFrom(sample()));
      expect(doc.inches, isFalse);
      expect(doc.request.bustMm, closeTo(36 * 25.4, 1e-9));
      expect(doc.customerName, 'Kavya');
    });
  });

  group('core errors', () {
    test('a range error maps to its field by label', () {
      final form = filled();
      final e = form.setCoreError(
        'Sleeve round (upper arm) of 30.0 in (76.2 cm) cannot be right. It '
        'must be between 6 and 24 inches (15 and 61 cm).',
      );
      expect(e.fieldKey, 'sleeve_round');
      expect(form.issueOf('sleeve_round')!.isError, isTrue);
      expect(form.canDraft, isFalse);
    });

    test('a "Check ..." sentence maps to the first field it names', () {
      final form = filled();
      expect(
        form
            .setCoreError(
              'Blouse length is too short for this armhole: no room. Check '
              'the blouse length and armhole round.',
            )
            .fieldKey,
        'blouse_length',
      );
      expect(
        fieldKeyForMessage(
          GarmentSpec.sareeBlouse,
          'No room. Check armhole round and blouse length.',
        ),
        'armhole_round',
      );
    });

    test('unknown text has no field; edits clear the error', () {
      final form = filled();
      expect(form.setCoreError('AnyhowException(boom)').message, 'boom');
      expect(form.coreError!.fieldKey, isNull);
      form.setText('bust_round', '37');
      expect(form.coreError, isNull);
    });
  });
}
