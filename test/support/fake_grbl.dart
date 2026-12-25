import 'dart:async';

import 'package:vesteera_desktop/laser/grbl_transport.dart';

class FakeGrblTransport implements GrblTransport {
  final _lines = StreamController<String>.broadcast();
  final written = <String>[];

  @override
  String get label => 'USB laser';

  @override
  Stream<String> get lines => _lines.stream;

  @override
  Future<void> open() async {
    _lines.add('Grbl 1.1h [\'\$\' for help]');
  }

  @override
  Future<void> close() async {}

  /// When set, `M2` answers only after this delay, matching GRBL holding the
  /// end-of-program `ok` until the queued moves finish.
  Duration m2AckDelay = Duration.zero;

  /// Settings lines emitted for `$$`, in GRBL order.
  List<String> settings = const [];

  @override
  Future<void> writeLine(String line) async {
    written.add(line);
    if (line == '\$\$') {
      for (final setting in settings) {
        _lines.add(setting);
      }
    }
    final command = line.replaceFirst(RegExp(r'^N\d+\s+'), '');
    if (command == 'M2' && m2AckDelay > Duration.zero) {
      await Future<void>.delayed(m2AckDelay);
    }
    _lines.add('ok');
  }

  @override
  Future<void> writeBytes(List<int> bytes) async {
    written.add(String.fromCharCodes(bytes));
  }

  void emit(String line) => _lines.add(line);
}

class FakeGrblFinder implements GrblFinder {
  FakeGrblFinder({this.devices = const [], this.transport});

  final List<GrblDevice> devices;
  final GrblTransport? transport;

  @override
  Future<List<GrblDevice>> scan({GrblLink? link}) async {
    return [
      for (final device in devices)
        if (link == null || device.link == link) device,
    ];
  }

  @override
  Future<GrblDevice?> probe(GrblDevice device) async => device;

  @override
  GrblTransport open(GrblDevice device) {
    final next = transport;
    if (next == null) {
      throw StateError('No fake transport');
    }
    return next;
  }
}

const fakeUno = GrblDevice(
  portName: 'COM11',
  title: 'Arduino Uno',
  link: GrblLink.usb,
  baud: 115200,
  grbl: true,
);
