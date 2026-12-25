import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/laser/grbl_machine.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/laser_machine_panel.dart';

import 'support/fake_grbl.dart';

void main() {
  test('connects through the finder and unlocks the controller', () async {
    final transport = FakeGrblTransport();
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.scan();
    await machine.connect();

    expect(machine.connected, isTrue);
    expect(machine.status, contains('USB laser'));
    expect(transport.written, contains('\$X'));
    machine.dispose();
  });

  test('jog sends a relative GRBL move', () async {
    final transport = FakeGrblTransport();
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.connect();
    await machine.jog(dx: 10, dy: 0);

    expect(transport.written.any((line) => line.contains('\$J=G91')), isTrue);
    machine.dispose();
  });

  test('a missing machine stays disconnected', () async {
    final machine = GrblMachine(finder: FakeGrblFinder());
    await machine.connect();
    expect(machine.connected, isFalse);
    expect(machine.status, contains('No USB GRBL device found'));
    machine.dispose();
  });

  test('choose device waits for a selected port', () async {
    final transport = FakeGrblTransport();
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.scan();
    machine.setAutoConnect(false);
    await machine.connect();
    expect(machine.connected, isFalse);
    expect(machine.status, contains('Choose a device'));

    machine.selectPort('COM11');
    await machine.connect();
    expect(machine.connected, isTrue);
    machine.dispose();
  });

  test('a streamed job waits for each GRBL ok', () async {
    final transport = FakeGrblTransport();
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.connect();
    await machine.runJob('G21\nG0 X1 Y1\nM5\n');
    expect(machine.sending, isFalse);
    expect(machine.lastError, isNull);
    expect(transport.written.any((line) => line.contains('G0 X1 Y1')), isTrue);
    machine.dispose();
  });

  test('M2 may answer after the queued moves finish', () async {
    final transport = FakeGrblTransport()
      ..m2AckDelay = const Duration(milliseconds: 40);
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.connect();
    await machine.runJob('G21\nG0 X1 Y1\nM2\n');
    expect(machine.lastError, isNull);
    expect(machine.sentLines, 3);
    expect(transport.written.any((line) => line.endsWith('M2')), isTrue);
    machine.dispose();
  });

  test('connect raises factory GRBL rates and turns laser mode on', () async {
    final transport = FakeGrblTransport()
      ..settings = const [
        '\$22=0',
        '\$32=0',
        '\$110=500.000',
        '\$111=500.000',
        '\$120=10.000',
        '\$121=10.000',
        '\$130=200.000',
        '\$131=200.000',
      ];
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.connect();
    expect(transport.written, contains('\$32=1'));
    expect(transport.written, contains('\$110=3000'));
    expect(transport.written, contains('\$111=3000'));
    expect(transport.written, contains('\$120=150'));
    expect(transport.written, contains('\$121=150'));
    expect(transport.written, contains('\$130=900'));
    expect(transport.written, contains('\$131=600'));
    expect(machine.laserMode, isTrue);
    expect(machine.jogFeedMmMin, 3000);
    machine.dispose();
  });

  test('a chosen table size replaces the travel stored on the board', () async {
    final transport = FakeGrblTransport()
      ..settings = const ['\$32=1', '\$130=900.000', '\$131=600.000'];
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.setTableSize(1150, 1300);
    await machine.connect();
    expect(transport.written, contains('\$130=1150'));
    expect(transport.written, contains('\$131=1300'));
    transport.written.clear();
    await machine.setTableSize(1000, 1200);
    expect(transport.written, ['\$130=1000', '\$131=1200']);
    machine.dispose();
  });

  test('without a chosen size, calibrated board travel is kept', () async {
    final transport = FakeGrblTransport()
      ..settings = const ['\$32=1', '\$130=1150.000', '\$131=1300.000'];
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.connect();
    expect(transport.written.where((line) => line.startsWith('\$13')), isEmpty);
    machine.dispose();
  });

  test('status Ln is the line the controller is running', () async {
    final transport = FakeGrblTransport();
    final machine = GrblMachine(
      finder: FakeGrblFinder(devices: const [fakeUno], transport: transport),
    );
    await machine.connect();
    transport.emit('<Run|MPos:645.080,405.470,0.000|Ln:9>');
    await Future<void>.delayed(Duration.zero);
    expect(machine.executingLine, 9);
    expect(machine.machineX, closeTo(645.08, 0.001));
    expect(machine.machineY, closeTo(405.47, 0.001));
    machine.dispose();
  });

  testWidgets('jog icons sit in the centre of their buttons', (tester) async {
    final machine = GrblMachine(
      finder: FakeGrblFinder(
        devices: const [fakeUno],
        transport: FakeGrblTransport(),
      ),
    );
    await machine.connect();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildVesteeraTheme(Brightness.dark),
        home: Scaffold(
          body: LaserMachinePanel(
            machine: machine,
            canCut: false,
            onCut: () {},
            onFrame: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    for (final tooltip in const [
      'Jog X- Y+',
      'Jog Y+',
      'Jog X+ Y+',
      'Jog X-',
      'Home',
      'Jog X+',
      'Jog X- Y-',
      'Jog Y-',
      'Jog X+ Y-',
    ]) {
      final button = find.byTooltip(tooltip);
      final icon = find.descendant(of: button, matching: find.byType(Icon));
      final buttonCenter = tester.getCenter(button);
      final iconCenter = tester.getCenter(icon);
      expect(
        (buttonCenter - iconCenter).distance,
        lessThan(0.5),
        reason: '$tooltip icon is off-centre',
      );
    }
    machine.dispose();
  });
}
