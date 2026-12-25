import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/widgets/garment_plate.dart';

Widget _host(Widget child, {double w = 640, double h = 400}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(width: w, height: h, child: child),
    ),
  ),
);

const _small = {
  'grid': [240, 300],
  'views': {
    'front': {
      'outline': {'d': 'M10 10 L100 10 L100 100 Z'},
      'details': [
        {'d': 'M20 20 Q40 30 60 20'},
      ],
      'centreDashed': [
        {'d': 'M50 10 L50 90'},
      ],
      'hooks': [
        [0.5, 0.5],
      ],
    },
    'back': {
      'outline': {'d': 'M10 10 C20 20 30 30 40 40'},
      'details': [],
      'centreDashed': [],
      'hooks': [],
    },
  },
  'states': {
    'blouse': {
      'bust': {
        'view': 'front',
        'solid': {'d': 'M20 50 Q60 60 100 50'},
        'dashed': {'d': 'M20 50 Q60 40 100 50'},
        'dots': [
          [0.1, 0.2],
        ],
        'pill': [0.5, 0.5],
      },
    },
  },
  'variants': {
    'neck': {
      'round': {
        'replaces': ['details[0]'],
        'view': 'front',
        'paths': [
          {'d': 'M1 1 L5 5'},
        ],
      },
    },
  },
};

void main() {
  tearDown(() => GarmentPlate.debugData = null);

  testWidgets('renders small injected data with focus and variants', (t) async {
    GarmentPlate.debugData = _small;
    await t.pumpWidget(
      _host(
        const GarmentPlate(
          garment: GarmentKind.sareeBlouse,
          focusKey: 'bust',
          valueLabel: '36.0 in',
          styleIds: {'neck': 'round'},
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(
      find.bySemanticsLabel('Garment diagram. Focused measurement: bust'),
      findsOneWidget,
    );
  });

  testWidgets('null and unknown focusKey are fine', (t) async {
    GarmentPlate.debugData = _small;
    await t.pumpWidget(
      _host(const GarmentPlate(garment: GarmentKind.sareeBlouse)),
    );
    await t.pumpWidget(
      _host(
        const GarmentPlate(garment: GarmentKind.sareeBlouse, focusKey: 'nope'),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.bySemanticsLabel('Garment diagram'), findsOneWidget);
  });

  testWidgets('every state in the real JSON renders', (t) async {
    final json = jsonDecode(
      File('assets/illustrations/measure_plate.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    GarmentPlate.debugData = json;
    final states = json['states'] as Map<String, dynamic>;
    for (final e in states.entries) {
      final kind = e.key == 'lehenga'
          ? GarmentKind.lehenga
          : GarmentKind.sareeBlouse;
      for (final k in (e.value as Map).keys) {
        await t.pumpWidget(
          _host(
            GarmentPlate(
              garment: kind,
              focusKey: k as String,
              valueLabel: '12.5 in',
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: '${e.key}/$k');
      }
    }
  });

  testWidgets('loading placeholder on first frame', (t) async {
    await t.pumpWidget(
      _host(const GarmentPlate(garment: GarmentKind.sareeBlouse)),
    );
    expect(t.takeException(), isNull);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('bad path data shows unavailable text', (t) async {
    GarmentPlate.debugData = {
      'views': {
        'front': {
          'outline': {'d': 'M x y'},
        },
      },
    };
    await t.pumpWidget(
      _host(const GarmentPlate(garment: GarmentKind.sareeBlouse)),
    );
    expect(find.text('Illustration unavailable'), findsOneWidget);
  });

  testWidgets('petticoat shows coming soon', (t) async {
    GarmentPlate.debugData = _small;
    await t.pumpWidget(
      _host(const GarmentPlate(garment: GarmentKind.petticoat)),
    );
    expect(find.text('Diagram coming soon'), findsOneWidget);
  });
}
