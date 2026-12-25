import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/documents/contract.dart';
import 'package:vesteera_desktop/measure/measure_form.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_extras.dart';
import 'package:vesteera_desktop/styles/style_search.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';

import '../support/fake_pattern_engine.dart';

void main() {
  final cat = StyleCatalogue.instance;
  final blouse = StyleGarment.sareeBlouse;

  group('selection -> plate ids', () {
    test(
      'catalogue ids go straight to the plate; preview overlays one axis',
      () {
        final s = StyleSelection(blouse)
          ..set('front_neck', 'round')
          ..set('sleeve_length', 'elbow');
        expect(plateIdsFor(s), {
          'front_neck': 'round',
          'sleeve_length': 'elbow',
        });
        expect(
          plateIdsFor(s, previewAxis: 'sleeve_length', previewOption: 'full'),
          {'front_neck': 'round', 'sleeve_length': 'full'},
        );
        // The selection itself is untouched by a preview.
        expect(s.optionIdFor('sleeve_length'), 'elbow');
      },
    );

    test('a note-only option is reported for the plate tag', () {
      final s = StyleSelection(blouse)..set('sleeve_shape', 'bell');
      final note = plateNoteOption(s);
      expect(note?.id, 'bell');
      expect(note?.availability, StyleAvailability.savesAsNote);
      expect(
        plateNoteOption(StyleSelection(blouse)..set('front_neck', 'round')),
        isNull,
      );
      // Preview of a coming-soon option is reported too.
      expect(
        plateNoteOption(
          StyleSelection(blouse),
          previewAxis: 'front_neck',
          previewOption: 'halter',
        )?.id,
        'halter',
      );
    });
  });

  group('availability tags', () {
    test('labels are the plain words', () {
      expect(
        availabilityLabel(StyleAvailability.draftsToday),
        'Shapes the pattern',
      );
      expect(
        availabilityLabel(StyleAvailability.savesAsNote),
        'Saved as a note',
      );
      expect(availabilityLabel(StyleAvailability.comingSoon), 'Coming soon');
    });

    test('coming-soon options are not selectable', () {
      final s = StyleSelection(blouse)..set('construction', 'full_katori');
      expect(s.isEmpty, isTrue);
      final skipped = StyleSelection(blouse)
          .apply(cat.forGarment(blouse).preset('katori_blouse')!);
      expect(skipped.map((o) => o.id), contains('full_katori'));
    });

    test('preset state counts notes and soon parts', () {
      final p = cat.forGarment(blouse).preset('katori_blouse')!;
      expect(presetState(p).soon, greaterThan(0));
      expect(presetState(p).allShape, isFalse);
    });
  });

  group('search', () {
    test('finds presets and aliases for this garment', () {
      final r = searchStyles(blouse, 'katori');
      expect(r.here.presets, isNotEmpty);
      expect(r.here.options.any((h) => h.option.id == 'half_katori'), isTrue);
    });

    test('a hit for another garment says which garment', () {
      final r = searchStyles(blouse, 'anarkali');
      final kameez = r.elsewhere.where((e) => e.garment == StyleGarment.kameez);
      expect(kameez, isNotEmpty);
      expect(
        r.here.presets.where((p) => p.label.toLowerCase().contains('anarkali')),
        isEmpty,
      );
    });

    test('no match anywhere is empty', () {
      expect(searchStyles(blouse, 'zzzqq').isEmpty, isTrue);
    });
  });

  group('extra measurements hand-off', () {
    test('padded cups add underbust and apex to apex', () {
      final s = StyleSelection(blouse)..set('padding', 'padded_cups');
      expect(
        s.extraMeasurements(cat),
        containsAll(['underbust', 'apex_distance']),
      );
      final needs = styleMeasureNeeds(s);
      expect(
        needs.map((n) => n.formKey),
        containsAll(['underbust', 'apex_to_apex']),
      );
      expect(needs.first.forOptions, ['Padded (cups)']);
    });

    test('the form turns them into fields and counts them', () {
      final form = MeasureFormState();
      expect(form.totalCount, 10);
      form.setStyle('padding', 'padded_cups');
      final keys = form.styleExtras.map((x) => x.key);
      expect(keys, containsAll(['underbust', 'apex_to_apex']));
      // Both exist in the garment's own advanced list: moved up, not new.
      expect(form.styleExtras.every((x) => !x.isNew), isTrue);
      final added = form.addedByStyle.length;
      expect(added, greaterThanOrEqualTo(2));
      expect(form.totalCount, 10 + added);
      form.setText('underbust', '30');
      expect(form.progress, 1);
      // Style never blocks drafting: only essentials do.
      expect(form.missingEssentials.length, 10);
      for (final f in form.spec.essentials) {
        form.setTyped(f.key, form.spec.field(f.key)!.sane.midpointMm());
      }
      expect(form.canDraft, isTrue);
      expect(form.progress, 11);
    });

    test('a measurement the garment has no field for becomes a plain one', () {
      final form = MeasureFormState();
      form.setStyle('front_neck', 'high_neck');
      final generic = form.styleExtras.where((x) => x.isNew).toList();
      expect(generic, isNotEmpty);
      final g = generic.first;
      expect(form.fieldSpec(g.key), isNotNull);
      expect(g.spec.group.name, 'advanced');
      form.setText(g.key, '14');
      expect(form.mmOf(g.key), closeTo(14 * 25.4, 1e-9));
      expect(
        form.styleMeasurements[g.need.catalogueKey],
        closeTo(14 * 25.4, 1e-9),
      );
      // The request has nothing for it.
      expect(form.buildRequest().bustMm, 0);
    });

    test('parameters are not asked as measurements', () {
      final s = StyleSelection(blouse)..set('construction', 'half_katori');
      expect(s.extraMeasurements(cat), contains('yoke_depth'));
      expect(styleMeasureNeeds(s), isEmpty);
    });

    test('the one honoured style number: petticoat kali count', () {
      final form = MeasureFormState(garment: GarmentKind.petticoat);
      expect(form.buildRequest().panelCount, 8);
      form.setStyle('silhouette', 'six_kali');
      expect(form.buildRequest().panelCount, 6);
      form.setText('panel_count', '10');
      expect(form.buildRequest().panelCount, 10);
    });
  });

  group('document', () {
    final base = MeasurementDocument(
      customerName: 'Asha',
      request: FakePatternEngine().sampleDraftRequest(GarmentKind.sareeBlouse),
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
    );

    test('no style: no key in the file', () {
      expect(base.toJson().containsKey('style'), isFalse);
      expect(MeasurementDocument.fromJson(base.toJson()).style, isNull);
    });

    test('an empty selection is not written', () {
      final d = base.copyWith(style: StyleSelection(blouse));
      expect(d.toJson().containsKey('style'), isFalse);
    });

    test('style round trips with its numbers', () {
      final s = StyleSelection(blouse)
        ..set('front_neck', 'round')
        ..set('construction', 'half_katori');
      final d = base.copyWith(
        style: s,
        styleMeasurements: {'neck_round': 300.0},
      );
      final json = d.toJson();
      expect(json['style'], {
        'garment': 'saree_blouse',
        'choices': {'front_neck': 'round', 'construction': 'half_katori'},
        'measurements': {'neck_round': 300.0},
      });
      final back = MeasurementDocument.fromJson(json);
      expect(back.style, s);
      expect(back.styleMeasurements, {'neck_round': 300.0});
    });

    test('reading is tolerant', () {
      for (final bad in <Object?>[
        'x',
        42,
        {'garment': 'nope', 'choices': {}},
        {
          'garment': 'lehenga',
          'choices': {'silhouette': 'panelled_kalidar'},
        },
      ]) {
        final json = base.toJson()..['style'] = bad;
        expect(
          MeasurementDocument.fromJson(json).style,
          isNull,
          reason: '$bad',
        );
      }
      final json = base.toJson()
        ..['style'] = {
          'garment': 'saree_blouse',
          'choices': {
            'front_neck': 'round',
            'front_neck_x': 'a',
            'back_neck': 'nope',
          },
          'measurements': {'a': -1, 'b': 'x', 'neck_round': 100},
        };
      final back = MeasurementDocument.fromJson(json);
      expect(back.style!.choices, {'front_neck': 'round'});
      expect(back.styleMeasurements, {'neck_round': 100.0});
    });

    test('the form restores from, and writes to, a document', () {
      final form = MeasureFormState()
        ..setStyle('construction', 'half_katori')
        ..setStyle('front_neck', 'high_neck');
      final neck = form.styleExtras.firstWhere((x) => x.isNew);
      form.setText(neck.key, '13');
      final doc = form.toDocument(base);
      expect(doc.style!.choices['construction'], 'half_katori');
      final reopened = MeasureFormState.fromDocument(
        MeasurementDocument.fromJson(doc.toJson()),
      );
      expect(reopened.selection, form.selection);
      expect(reopened.mmOf(neck.key), closeTo(13 * 25.4, 1e-9));
      expect(reopened.styleSummary, form.styleSummary);
    });

    test('clearing the style clears the saved key', () {
      final form = MeasureFormState()..setStyle('construction', 'half_katori');
      final withStyle = form.toDocument(base);
      form.clearStyleAxis('construction');
      final cleared = form.toDocument(withStyle);
      expect(cleared.style, isNull);
      expect(cleared.toJson().containsKey('style'), isFalse);
    });
  });

  group('named styles', () {
    test('apply, undo, summary', () {
      final form = MeasureFormState();
      expect(form.styleSummary, 'default');
      final p = cat.forGarment(blouse).preset('half_katori_blouse')!;
      final change = form.applyPreset(p);
      expect(change.set, isNotEmpty);
      expect(form.styleSummary, p.label);
      expect(form.canUndoStyle, isTrue);
      form.undoStyleChange();
      expect(form.selection.isEmpty, isTrue);
      expect(form.styleSummary, 'default');
    });

    test('a later pick on another axis ends "named"', () {
      final form = MeasureFormState();
      final p = cat.forGarment(blouse).preset('half_katori_blouse')!;
      form.applyPreset(p);
      form.setStyle('sleeve_length', 'elbow');
      expect(form.styleSummary, isNot(p.label));
      expect(form.canUndoStyle, isFalse);
    });
  });
}
