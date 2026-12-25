import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/measure/garment_spec.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';

void main() {
  final blouse = GarmentSpec.sareeBlouse;

  test('the saree blouse has 10 essentials and 7 optional measurements', () {
    expect(blouse.essentials, hasLength(10));
    expect(blouse.advanced, hasLength(7));
    expect(blouse.provisional, isFalse);
    expect({for (final f in blouse.fields) f.key}, hasLength(17));
  });

  test('tips are verbatim from the domain decision', () {
    expect(
      blouse.field('bust_round')!.tip,
      'Tape level round the fullest bust and back, over the bra she will '
      'wear. Snug, not tight.',
    );
    expect(
      blouse.field('shoulder_to_apex')!.tip,
      'From the shoulder-neck point straight down over the fullest bust '
      'point.',
    );
    expect(
      blouse.field('across_back')!.tip,
      'Across the back from armpit crease to armpit crease, about 6 in below '
      'the neck.',
    );
    for (final f in blouse.fields) {
      expect(f.tip.length, lessThanOrEqualTo(140), reason: f.key);
    }
  });

  test('every sane range sits inside its hard range', () {
    for (final spec in GarmentSpec.all) {
      for (final f in spec.fields) {
        expect(f.sane.minIn, greaterThanOrEqualTo(f.hard.minIn), reason: f.key);
        expect(f.sane.maxIn, lessThanOrEqualTo(f.hard.maxIn), reason: f.key);
      }
    }
  });

  test('size chart never fills armhole round or neck depths', () {
    for (final size in blouse.sizes) {
      final keys = blouse.sizeChart![size]!.keys;
      expect(keys, isNot(contains('armhole_round')));
      expect(keys, isNot(contains('front_neck')));
      expect(keys, isNot(contains('back_neck')));
    }
    expect(blouse.sizes, [30, 32, 34, 36, 38, 40, 42, 44]);
  });

  test('size 36 matches sizing.md', () {
    final v = blouse.sizeChart![36]!;
    double inch(String k) => v[k]! / 25.4;
    expect(inch('bust_round'), closeTo(35, 1e-9));
    expect(inch('upper_chest'), closeTo(33, 1e-9));
    expect(inch('waist_round'), closeTo(28, 1e-9));
    expect(inch('shoulder'), closeTo(13.5, 1e-9));
    expect(inch('blouse_length'), closeTo(14.5, 1e-9));
    expect(inch('sleeve_length'), closeTo(6.5, 1e-9));
    expect(inch('sleeve_round'), closeTo(12.5, 1e-9));
    expect(inch('shoulder_to_apex'), closeTo(9.5, 1e-9));
    expect(inch('apex_to_apex'), closeTo(7, 1e-9));
  });

  test('hard ranges match the drafting core', () {
    expect(blouse.field('bust_round')!.hard.describe(inches: true), '20-70 in');
    expect(
      blouse.field('bust_round')!.hard.describe(inches: false),
      '51-178 cm',
    );
    expect(blouse.field('back_neck')!.hard.describe(inches: true), '0.5-14 in');
  });

  test('other garments are provisional and use today\'s request fields', () {
    expect(GarmentSpec.lehenga.provisional, isTrue);
    expect(GarmentSpec.lehenga.essentialCount, 5);
    expect(GarmentSpec.petticoat.provisional, isTrue);
    expect(GarmentSpec.kameez.provisional, isTrue);
    expect(GarmentSpec.of(GarmentKind.kameez).essentialCount, 7);
    expect(GarmentSpec.lehenga.hasSizes, isFalse);
  });

  test('style axes are the extension point for the catalogue', () {
    expect(blouse.styleAxes.map((a) => a.id), [
      'front_neck',
      'back_neck',
      'sleeve',
      'closure',
      'construction',
    ]);
    expect(blouse.axis('sleeve')!.optionById('nope').id, 'short');
  });
}
