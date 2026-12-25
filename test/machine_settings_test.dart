import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/screens/studio_screen.dart';
import 'package:vesteera_desktop/state/draft_controller.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_pattern_engine.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vesteera_machine_test');
  });

  tearDown(() => dir.delete(recursive: true));

  FileMachineStore store() =>
      FileMachineStore(File('${dir.path}/machine.json'));

  test('starts on the default bed', () {
    final settings = MachineSettings();
    expect(settings.machine.bedWidthMm, defaultMachine.bedWidthMm);
    expect(settings.isDefault, isTrue);
  });

  test('a saved bed comes back after a restart', () async {
    final first = await MachineSettings.load(store());
    expect(await first.setBed(widthMm: 600, heightMm: 400), isNull);

    final second = await MachineSettings.load(store());
    expect(second.machine.bedWidthMm, 600);
    expect(second.machine.bedHeightMm, 400);
    expect(second.isDefault, isFalse);
  });

  test('a damaged settings file falls back to the default bed', () async {
    await File('${dir.path}/machine.json').writeAsString('{ not json');
    final settings = await MachineSettings.load(store());
    expect(settings.isDefault, isTrue);
  });

  test('a saved file with an impossible bed is ignored', () async {
    await File('${dir.path}/machine.json')
        .writeAsString('{"bedWidthMm": -5, "bedHeightMm": 200}');
    expect((await MachineSettings.load(store())).isDefault, isTrue);
  });

  test('an unacceptable size is refused and the bed is left alone', () async {
    final settings = MachineSettings();
    var notified = 0;
    settings.addListener(() => notified++);

    expect(await settings.setBed(widthMm: 0, heightMm: 200), isNotNull);
    expect(await settings.setBed(widthMm: 300, heightMm: 99999), isNotNull);
    expect(
      await settings.setBed(widthMm: double.nan, heightMm: 200),
      isNotNull,
    );
    expect(settings.isDefault, isTrue);
    expect(notified, 0);
  });

  test('the controller plans against the current bed', () async {
    final engine = FakePatternEngine();
    final settings = MachineSettings();
    final controller = DraftController(engine, settings: settings);
    var notified = 0;
    controller.addListener(() => notified++);

    controller.planPage(0);
    expect(engine.lastMachine!.bedWidthMm, 900);
    expect(engine.lastTableWidth, 900);

    await settings.setBed(widthMm: 900, heightMm: 600);
    expect(notified, greaterThan(0));
    // The pieces were laid out again for the new table.
    expect(engine.lastTableWidth, 900);
    expect(engine.lastTableHeight, 600);
    expect(controller.layout.widthMm, 900);
    controller.planPage(0);
    expect(engine.lastMachine!.bedWidthMm, 900);
    expect(engine.lastMachine!.bedHeightMm, 600);
  });

  testWidgets('the table size can be changed from the studio', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final engine = FakePatternEngine();
    final settings = MachineSettings(store: store());
    await tester.pumpWidget(
      MachineScope(
        settings: settings,
        child: MaterialApp(
          theme: buildVesteeraTheme(Brightness.dark),
          home: StudioScreen(engine: engine),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Change table size'));
    await tester.tap(find.text('Change table size'));
    await tester.pumpAndSettle();

    expect(find.text('Cutting table size'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Width'), '1200');
    await tester.enterText(find.widgetWithText(TextField, 'Height'), '800');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(settings.machine.bedWidthMm, 1200);
    expect(settings.machine.bedHeightMm, 800);
    // Saved to disk so the next launch uses it. The write is real I/O, so take
    // turns between real time (for the disk) and pumping (for the fake clock
    // the save continues on) until it lands.
    MachineSettings? reloaded;
    for (var i = 0; i < 100; i++) {
      reloaded = await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return MachineSettings.load(store());
      });
      if (reloaded!.machine.bedWidthMm == 1200) {
        break;
      }
      await tester.pump();
    }
    expect(reloaded!.machine.bedWidthMm, 1200);
    expect(reloaded.machine.bedHeightMm, 800);
  });

  testWidgets('the dialog explains a size that cannot work', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: StudioScreen(engine: FakePatternEngine()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Change table size'));
    await tester.tap(find.text('Change table size'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Width'), '5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('between 20 and 5000 mm'), findsOneWidget);
    expect(find.text('Cutting table size'), findsOneWidget);
  });
}
