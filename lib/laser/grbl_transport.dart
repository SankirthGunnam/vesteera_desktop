/// How the tailor wants to reach the laser.
enum GrblLink { usb, bluetooth }

/// A serial device the laser page can show in the connection list.
class GrblDevice {
  const GrblDevice({
    required this.portName,
    required this.title,
    required this.link,
    this.baud,
    this.grbl = false,
    this.busy = false,
    this.detail,
  });

  final String portName;
  final String title;
  final GrblLink link;
  final int? baud;
  final bool grbl;
  final bool busy;
  final String? detail;

  String get label =>
      link == GrblLink.bluetooth ? 'Bluetooth laser' : 'USB laser';

  String get subtitle {
    final parts = <String>[
      link == GrblLink.bluetooth ? 'Bluetooth' : 'USB',
      portName,
      if (baud != null) '$baud baud',
      if (busy) 'in use' else if (grbl) 'GRBL' else 'no GRBL reply',
    ];
    return parts.join(' · ');
  }
}

/// A byte pipe to a GRBL controller.
///
/// USB and classic Bluetooth, including an HC-05 paired in Windows, both
/// appear as serial ports, so the studio talks to either through this pipe.
abstract class GrblTransport {
  /// Short label for the tailor, such as "USB laser" or "Bluetooth laser".
  String get label;

  Stream<String> get lines;

  Future<void> open();

  Future<void> close();

  Future<void> writeLine(String line);

  Future<void> writeBytes(List<int> bytes);
}

/// Lists serial devices and opens the one the tailor asked for.
abstract class GrblFinder {
  Future<List<GrblDevice>> scan({GrblLink? link});

  Future<GrblDevice?> probe(GrblDevice device);

  GrblTransport open(GrblDevice device);
}
