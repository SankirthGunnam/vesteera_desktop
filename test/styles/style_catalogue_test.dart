import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/styles/style_availability.dart';
import 'package:vesteera_desktop/styles/style_catalogue.dart';
import 'package:vesteera_desktop/styles/style_selection.dart';

final cat = StyleCatalogue.instance;

void main() {
  test('counts match the styles.md appendix', () {
    // garment: (axes, options, presets)
    const expected = {
      StyleGarment.sareeBlouse: (8, 67, 19),
      StyleGarment.lehenga: (5, 25, 10),
      StyleGarment.petticoat: (4, 14, 5),
      StyleGarment.kameez: (9, 75, 16),
      StyleGarment.salwarBottoms: (3, 16, 0),
    };
    for (final e in expected.entries) {
      final g = cat.forGarment(e.key);
      // ignore: avoid_print
      print(
        '${e.key.key}: axes=${g.axisCount} options=${g.optionCount} '
        'presets=${g.presetCount} today=${g.countWhere(StyleAvailability.draftsToday)} '
        'note=${g.countWhere(StyleAvailability.savesAsNote)} '
        'soon=${g.countWhere(StyleAvailability.comingSoon)}',
      );
      expect(
        (g.axisCount, g.optionCount, g.presetCount),
        e.value,
        reason: '${e.key}',
      );
    }
    expect(cat.totalAxes, 29);
    expect(cat.totalOptionsListed, 197);
    expect(cat.totalOptionsUnique, 166);
    // ignore: avoid_print
    print(
      'unique today=${cat.totalWhere(StyleAvailability.draftsToday, unique: true)} '
      'note=${cat.totalWhere(StyleAvailability.savesAsNote, unique: true)} '
      'soon=${cat.totalWhere(StyleAvailability.comingSoon, unique: true)}',
    );
  });

  test('option counts per impact class match the appendix headline', () {
    int impact(StyleGarment g, StyleImpact i) => cat
        .forGarment(g)
        .axes
        .expand((a) => a.options)
        .where((o) => o.impact == i)
        .length;
    for (final g in StyleGarment.values) {
      final total = StyleImpact.values.fold(0, (n, i) => n + impact(g, i));
      expect(total, cat.forGarment(g).optionCount);
    }
    expect(impact(StyleGarment.sareeBlouse, StyleImpact.finish), 1);
  });

  test('ids are unique per axis and per garment axis list', () {
    for (final g in cat.all) {
      expect(g.axes.map((a) => a.id).toSet().length, g.axes.length);
      for (final a in g.axes) {
        expect(
          a.options.map((o) => o.id).toSet().length,
          a.options.length,
          reason: '${g.garment} ${a.id}',
        );
        for (final o in a.options) {
          expect(o.id, matches(RegExp(r'^[a-z0-9_]+$')));
          expect(o.axisId, a.id);
        }
      }
      expect(g.presets.map((p) => p.id).toSet().length, g.presets.length);
    }
  });

  test('every preset choice refers to an existing option', () {
    for (final g in cat.all) {
      for (final p in g.presets) {
        expect(p.garment, g.garment);
        for (final e in p.choices.entries) {
          expect(
            cat.option(g.garment, e.key, e.value),
            isNotNull,
            reason: '${g.garment} ${p.id} ${e.key}=${e.value}',
          );
        }
      }
    }
  });

  test('search finds aliases, labels and preset names', () {
    final s = StyleGarment.sareeBlouse;
    bool hasOpt(String q, String id) =>
        cat.search(s, q).options.any((h) => h.option.id == id);
    expect(hasOpt('katori', 'full_katori'), isTrue);
    expect(hasOpt('KATORI', 'half_katori'), isTrue);
    expect(
      cat.search(s, 'katori').presets.map((p) => p.id),
      containsAll(['katori_blouse', 'half_katori_blouse']),
    );
    expect(cat.search(s, 'sweetheart').options, isNotEmpty);
    expect(hasOpt('bateau', 'boat'), isTrue);
    expect(hasOpt('spag', 'strappy'), isTrue);
    expect(hasOpt('deep ro', 'u_oval'), isTrue); // word starts, any order
    expect(hasOpt('eep', 'u_oval'), isFalse); // mid-word does not match
    final k = cat.search(StyleGarment.kameez, 'anarkali');
    expect(k.options.any((h) => h.option.id == 'anarkali'), isTrue);
    expect(k.presets.map((p) => p.id), contains('anarkali_jacket'));
    expect(cat.search(s, '  ').isEmpty, isTrue);
    expect(cat.search(s, 'zzzz').isEmpty, isTrue);
  });

  test('availability table never marks unbuilt geometry as draftsToday', () {
    final today = <String>{};
    for (final g in cat.all) {
      for (final a in g.axes) {
        for (final o in a.options) {
          final key = '${g.garment.name}/${a.id}/${o.id}';
          expect(availabilityFor(o, g.garment), o.availability);
          if (o.availability == StyleAvailability.draftsToday) {
            today.add(key);
          }
          if (o.impact == StyleImpact.geometry &&
              o.availability == StyleAvailability.draftsToday) {
            expect(kImplementedGeometry, contains(key));
          }
          if (o.impact == StyleImpact.geometry &&
              !kImplementedGeometry.contains(key)) {
            expect(o.availability, StyleAvailability.comingSoon, reason: key);
          }
          if (o.impact != StyleImpact.geometry) {
            expect(o.availability, isNot(StyleAvailability.comingSoon));
          }
        }
      }
    }
    expect(kImplementedGeometry.every(today.contains), isTrue);
    // Every table entry names a real option.
    for (final e in kDraftsToday.entries) {
      for (final ax in e.value.entries) {
        for (final id in ax.value) {
          expect(
            cat.option(e.key, ax.key, id),
            isNotNull,
            reason: '${e.key} ${ax.key} $id',
          );
        }
      }
    }
    expect(
      cat
          .option(StyleGarment.sareeBlouse, 'front_neck', 'sweetheart')!
          .availability,
      StyleAvailability.savesAsNote,
    );
    expect(
      cat
          .option(StyleGarment.sareeBlouse, 'construction', 'princess')!
          .availability,
      StyleAvailability.comingSoon,
    );
  });

  test('kameez shares blouse necks and sleeves', () {
    final neck = cat.forGarment(StyleGarment.kameez).axis('front_neck')!;
    expect(neck.options.length, 17);
    expect(neck.sharedOptionCount, 15);
  });

  group('selection', () {
    test('json round trip and unknown id tolerance', () {
      final s = StyleSelection(StyleGarment.sareeBlouse)
        ..set('front_neck', 'round')
        ..set('sleeve_length', 'elbow')
        ..set('front_neck', 'sweetheart')
        ..set('front_neck', 'nope') // unknown: ignored
        ..set('construction', 'princess'); // coming soon: ignored
      expect(s.choices, {'front_neck': 'sweetheart', 'sleeve_length': 'elbow'});
      final back = StyleSelection.fromJson(s.toJson());
      expect(back, s);
      final tolerant = StyleSelection.fromJson({
        'garment': 'saree_blouse',
        'choices': {'front_neck': 'boat', 'zzz': 'x', 'back_neck': 'gone'},
      })!;
      expect(tolerant.choices, {'front_neck': 'boat'});
      expect(StyleSelection.fromJson({'garment': 'spaceship'}), isNull);
      expect(StyleSelection.fromJson('junk'), isNull);
    });

    test('apply preset skips coming-soon options and clear works', () {
      final s = StyleSelection(StyleGarment.sareeBlouse);
      final preset = cat
          .forGarment(StyleGarment.sareeBlouse)
          .preset('princess_blouse')!;
      final skipped = s.apply(preset);
      expect(skipped.map((o) => o.id), ['princess']);
      expect(s.optionIdFor('back_neck'), 'deep_u');
      s.clear('back_neck');
      expect(s.optionIdFor('back_neck'), isNull);
      s.clear();
      expect(s.isEmpty, isTrue);
    });

    test('extraMeasurements is the union of chosen adds', () {
      final s = StyleSelection(StyleGarment.sareeBlouse)
        ..set('construction', 'half_katori')
        ..set('back_neck', 'boat_back')
        ..set('sleeve_length', 'elbow')
        ..set('front_neck', 'boat');
      expect(s.extraMeasurements(cat), {
        'yoke_depth',
        'neck_width',
        'sleeve_round',
        'elbow_round',
      });
    });

    test('notes list only choices that do not shape the pattern', () {
      final s = StyleSelection(StyleGarment.sareeBlouse)
        ..set('front_neck', 'round') // drafts today
        ..set('back_neck', 'deep_u'); // note only
      final n = s.notes(cat);
      expect(n, hasLength(1));
      expect(n.single, contains('Deep U'));
      expect(n.single, contains('note'));
    });
  });
}
