import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/screens/settings_screen.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

import 'support/fake_studio.dart';

void main() {
  late FakeStudioSettings studio;
  late FakeCustomerLibrary library;
  late MachineSettings machine;

  Future<void> pump(
    WidgetTester t, {
    String page = 'studio',
    Size size = const Size(1440, 900),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    studio = FakeStudioSettings();
    library = FakeCustomerLibrary([sampleFile()]);
    machine = MachineSettings();
    await t.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: Scaffold(
          body: SettingsScreen(
            studio: studio,
            library: library,
            machine: machine,
            initialPage: page,
          ),
        ),
      ),
    );
  }

  testWidgets('shop name saves trimmed on Enter', (t) async {
    await pump(t);
    await t.enterText(
      find.byKey(const ValueKey('shopName')),
      '  Anita Boutique ',
    );
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(studio.shopName, 'Anita Boutique');
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('units toggle sets inches', (t) async {
    await pump(t, page: 'units');
    await t.tap(find.text('inches'));
    await t.pump();
    expect(studio.defaultInches, true);
  });

  testWidgets('folder change uses picker and refreshes', (t) async {
    await pump(t, page: 'data');
    settingsDirectoryPicker = (_) async => '/new/folder';
    await t.tap(find.text('Change...'));
    await t.pump();
    expect(studio.libraryFolder, '/new/folder');
    expect(library.refreshes, 1);
    await t.tap(find.text('Rescan folder'));
    await t.pump();
    expect(library.refreshes, 2);
  });

  testWidgets('every page fits at 1100x700 and 900x600', (t) async {
    for (final size in const [Size(1100, 700), Size(900, 600)]) {
      for (final page in ['studio', 'units', 'table', 'laser', 'data']) {
        await pump(t, page: page, size: size);
        expect(t.takeException(), isNull, reason: '$page $size');
      }
    }
  });
}
