import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/measure_screen.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_pattern_engine.dart';

class _FailingEngine extends FakePatternEngine {
  _FailingEngine(this.message);
  final String message;

  @override
  List<PanelInput> generateGarment(DraftRequest request) =>
      throw StateError(message);
}

const _essentials = <String, String>{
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

void main() {
  Future<void> pumpForm(
    WidgetTester tester, {
    FakePatternEngine? engine,
    Size size = const Size(1440, 900),
    GarmentKind? startGarment,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: MeasureScreen(
          engine: engine ?? FakePatternEngine(),
          startGarment: startGarment,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.byKey(ValueKey('field-$key'));

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(field(key), text);
    await tester.pump();
  }

  Future<void> typeEssentials(WidgetTester tester) async {
    for (final e in _essentials.entries) {
      await type(tester, e.key, e.value);
    }
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<TextField>(field(key)).controller!.text;

  bool hasFocus(WidgetTester tester, String key) =>
      tester.widget<TextField>(field(key)).focusNode!.hasFocus;

  FilledButton getPattern(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const ValueKey('get-pattern')));

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    // Scroll the form back to the top first: ensureVisible alone leaves the
    // target flush against the clipped top edge.
    final form = find.byKey(const ValueKey('form-scroll'));
    await tester.drag(form, const Offset(0, 2000), warnIfMissed: false);
    await tester.pump();
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a new form is blank and Get pattern is disabled', (
    tester,
  ) async {
    await pumpForm(tester);

    for (final key in _essentials.keys) {
      expect(textOf(tester, key), '', reason: key);
    }
    expect(find.text('0 of 10'), findsOneWidget);
    expect(find.textContaining('Still needed:'), findsOneWidget);
    expect(getPattern(tester).onPressed, isNull);
    expect(find.text('Saree blouse'), findsOneWidget);
    expect(find.text('Lehenga'), findsOneWidget);
    // No sample numbers anywhere in the form.
    expect(find.text('36.2'), findsNothing);
  });

  testWidgets('typing the ten essentials enables Get pattern', (tester) async {
    await pumpForm(tester);

    var count = 0;
    for (final e in _essentials.entries) {
      await type(tester, e.key, e.value);
      count++;
      expect(find.text('$count of 10'), findsOneWidget);
      if (count < 10) expect(getPattern(tester).onPressed, isNull);
    }
    expect(getPattern(tester).onPressed, isNotNull);
    expect(find.textContaining('Ready to draft.'), findsOneWidget);
    // No style chosen: the bar does not invent one.
    expect(find.textContaining('Round, Deep U'), findsNothing);

    await tapAt(tester, find.byKey(const ValueKey('get-pattern')));
    expect(find.text('Vesteera Studio'), findsOneWidget);
    expect(find.text('Generated sareeBlouse'), findsWidgets);
  });

  testWidgets('a disabled Get pattern jumps to the first gap and says why', (
    tester,
  ) async {
    await pumpForm(tester);
    await type(tester, 'bust_round', '36');

    await tester.tap(find.byKey(const ValueKey('get-pattern')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('notice-banner')), findsOneWidget);
    expect(find.textContaining('Still needed: Waist round'), findsOneWidget);
    expect(hasFocus(tester, 'waist_round'), isTrue);
    expect(find.text('Vesteera Studio'), findsNothing);
  });

  testWidgets('Enter moves to the next field and Shift+Enter back', (
    tester,
  ) async {
    await pumpForm(tester);

    await tester.tap(field('bust_round'));
    await tester.pump();
    expect(hasFocus(tester, 'bust_round'), isTrue);

    await tester.enterText(field('bust_round'), '36');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(hasFocus(tester, 'waist_round'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(hasFocus(tester, 'shoulder'), isTrue);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(hasFocus(tester, 'waist_round'), isTrue);
  });

  testWidgets('the focused field drives the tip card', (tester) async {
    await pumpForm(tester);
    await tester.tap(field('waist_round'));
    await tester.pump();

    expect(find.byKey(const ValueKey('tip-label')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('tip-label'))).data,
      'Waist round',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('tip-text'))).data,
      startsWith('Natural waist where the blouse will end'),
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('tip-usual'))).data,
      'usual 24-42 in',
    );
  });

  testWidgets('Up and Down nudge a quarter inch and the echo follows', (
    tester,
  ) async {
    await pumpForm(tester);
    await type(tester, 'waist_round', '29');
    await tester.tap(field('waist_round'));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(textOf(tester, 'waist_round'), '29.25');
    expect(find.text('= 743 mm'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(textOf(tester, 'waist_round'), '28.75');
  });

  testWidgets('the size picker fills starting values, not counted', (
    tester,
  ) async {
    await pumpForm(tester);
    await type(tester, 'waist_round', '31');

    await tapAt(tester, find.byKey(const ValueKey('size-36')));

    expect(textOf(tester, 'bust_round'), '35.0');
    expect(textOf(tester, 'waist_round'), '31'); // typed stays
    expect(textOf(tester, 'shoulder'), '13.5');
    expect(textOf(tester, 'armhole_round'), '');
    expect(textOf(tester, 'front_neck'), '');
    expect(find.text('from Size 36'), findsNWidgets(6));
    expect(find.text('1 of 10'), findsOneWidget);
    expect(
      find.text(
        'Starting values for a typical Size 36. Measure your customer.',
      ),
      findsOneWidget,
    );
    expect(getPattern(tester).onPressed, isNull);

    // Enter on a from-size value confirms it.
    await tester.tap(field('bust_round'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('2 of 10'), findsOneWidget);
    expect(find.text('from Size 36'), findsNWidgets(5));

    // A new size replaces size values but keeps typed and confirmed ones.
    await tapAt(tester, find.byKey(const ValueKey('size-40')));
    expect(textOf(tester, 'bust_round'), '35.0');
    expect(textOf(tester, 'waist_round'), '31.0');
    expect(textOf(tester, 'shoulder'), '14.5');

    await tapAt(tester, find.byKey(const ValueKey('remove-size')));
    expect(textOf(tester, 'shoulder'), '');
    expect(textOf(tester, 'bust_round'), '35.0');
    expect(find.text('2 of 10'), findsOneWidget);
  });

  testWidgets('the unit toggle converts values, tips and messages', (
    tester,
  ) async {
    await pumpForm(tester);
    await type(tester, 'bust_round', '36');
    await tester.tap(field('bust_round'));
    await tester.pump();

    await tapAt(tester, find.byKey(const ValueKey('units-cm')));
    expect(textOf(tester, 'bust_round'), '91.4');
    expect(find.text('cm'), findsWidgets);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('tip-usual'))).data,
      'usual 71-117 cm',
    );

    await type(tester, 'bust_round', '300');
    expect(find.text('That cannot be right (51-178 cm).'), findsOneWidget);

    await tapAt(tester, find.byKey(const ValueKey('units-in')));
    expect(find.text('in'), findsWidgets);
  });

  testWidgets('an impossible value shows the plain error and blocks', (
    tester,
  ) async {
    await pumpForm(tester);
    await typeEssentials(tester);
    await type(tester, 'bust_round', '91');

    expect(find.text('That cannot be right (20-70 in).'), findsOneWidget);
    expect(find.text('9 of 10'), findsOneWidget);
    expect(find.textContaining('Fix 1 value:'), findsOneWidget);
    expect(getPattern(tester).onPressed, isNull);

    await type(tester, 'bust_round', '46');
    await type(tester, 'waist_round', '44');
    expect(find.text('Unusual. Usual 24-42 in.'), findsOneWidget);

    await type(tester, 'waist_round', '30');
    await type(tester, 'bust_round', '36');
    expect(getPattern(tester).onPressed, isNotNull); // warnings never block
  });

  testWidgets('More measurements opens the seven optional fields', (
    tester,
  ) async {
    await pumpForm(tester);
    expect(field('upper_chest'), findsNothing);
    expect(find.text('7 optional'), findsOneWidget);

    await tapAt(tester, find.byKey(const ValueKey('more-measurements')));
    for (final key in [
      'upper_chest',
      'front_length',
      'apex_to_apex',
      'across_back',
      'underbust',
      'elbow_round',
      'sleeve_end_round',
    ]) {
      expect(field(key), findsOneWidget, reason: key);
    }

    await type(tester, 'upper_chest', '33');
    expect(find.text('7 optional · 1 added'), findsOneWidget);
    expect(find.text('0 of 10'), findsOneWidget); // optional never counts
    expect(
      find.textContaining('Also: Upper chest round 33.0 in'),
      findsOneWidget,
    );
  });

  testWidgets('the core error lands on the field and in a banner', (
    tester,
  ) async {
    await pumpForm(
      tester,
      engine: _FailingEngine(
        'Sleeve round (upper arm) of 30.0 in (76.2 cm) cannot be right. It '
        'must be between 6 and 24 inches (15 and 61 cm).',
      ),
    );
    await typeEssentials(tester);
    await tapAt(tester, find.byKey(const ValueKey('get-pattern')));

    expect(find.byKey(const ValueKey('core-error-banner')), findsOneWidget);
    expect(
      find.textContaining('cannot be right. It must be between 6'),
      findsWidgets,
    );
    expect(find.text('Go to Sleeve round'), findsOneWidget);
    expect(hasFocus(tester, 'sleeve_round'), isTrue);
    expect(find.text('Vesteera Studio'), findsNothing);

    // Editing clears it.
    await type(tester, 'sleeve_round', '12');
    expect(find.byKey(const ValueKey('core-error-banner')), findsNothing);
  });

  testWidgets('an unmapped core error shows only the banner', (tester) async {
    await pumpForm(tester, engine: _FailingEngine('Something odd happened'));
    await typeEssentials(tester);
    await tapAt(tester, find.byKey(const ValueKey('get-pattern')));

    expect(find.byKey(const ValueKey('core-error-banner')), findsOneWidget);
    expect(find.text('Something odd happened'), findsOneWidget);
    expect(find.byKey(const ValueKey('core-error-go')), findsNothing);
  });

  testWidgets('Clear measurements empties the form and Undo brings it back', (
    tester,
  ) async {
    await pumpForm(tester);
    await typeEssentials(tester);

    await tapAt(tester, find.byKey(const ValueKey('clear-button')));
    expect(find.text('0 of 10'), findsOneWidget);
    expect(textOf(tester, 'bust_round'), '');

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('10 of 10'), findsOneWidget);
    expect(textOf(tester, 'bust_round'), '36.0');
  });

  testWidgets('style never fills a measurement', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.byKey(const ValueKey('step-style')));
    await tester.pumpAndSettle();
    final round = find.byKey(const ValueKey('style-tile-front_neck-round'));
    await tester.ensureVisible(round);
    await tester.tap(round);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('step-measurements')));
    await tester.pumpAndSettle();

    expect(textOf(tester, 'front_neck'), ''); // never filled silently
    expect(find.text('Style default 5.0 in. Not filled.'), findsOneWidget);
  });

  testWidgets('Lehenga and the other tabs keep their own values', (
    tester,
  ) async {
    await pumpForm(tester);
    await type(tester, 'bust_round', '36');

    await tapAt(tester, find.byKey(const ValueKey('tab-lehenga')));
    expect(find.textContaining('Provisional fields'), findsOneWidget);
    expect(find.text('Kali count'), findsWidgets);
    expect(find.text('Ghera (hem round)'), findsWidgets);
    expect(find.text('0 of 5'), findsOneWidget);
    expect(find.textContaining('No size templates'), findsOneWidget);
    await type(tester, 'waist_round', '28');
    expect(find.text('1 of 5'), findsOneWidget);

    await tapAt(tester, find.byKey(const ValueKey('tab-sareeBlouse')));
    expect(textOf(tester, 'bust_round'), '36.0');
    expect(textOf(tester, 'waist_round'), '');

    await tapAt(tester, find.byKey(const ValueKey('tab-petticoat')));
    expect(find.text('Petticoat length'), findsWidgets);
    await tapAt(tester, find.byKey(const ValueKey('tab-kameez')));
    expect(find.text('Kameez length'), findsWidgets);
  });

  testWidgets('the default lehenga form can draft once filled', (tester) async {
    await pumpForm(tester, startGarment: GarmentKind.lehenga);
    await type(tester, 'waist_round', '28');
    await type(tester, 'hip_round', '38');
    await type(tester, 'lehenga_length', '41');
    await type(tester, 'ghera', '140');
    await type(tester, 'kali_count', '12');
    expect(find.text('5 of 5'), findsOneWidget);

    await tapAt(tester, find.byKey(const ValueKey('get-pattern')));
    expect(find.text('Generated lehenga'), findsWidgets);
  });

  for (final size in const [Size(1100, 700), Size(900, 600), Size(1440, 900)]) {
    testWidgets('lays out without overflow at ${size.width.toInt()}x'
        '${size.height.toInt()}', (tester) async {
      await pumpForm(tester, size: size);
      await tapAt(tester, find.byKey(const ValueKey('size-36')));
      await tapAt(tester, find.byKey(const ValueKey('more-measurements')));
      expect(tester.takeException(), isNull);

      await tester.tap(field('front_neck'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('tip-card')), findsOneWidget);
    });
  }
}
