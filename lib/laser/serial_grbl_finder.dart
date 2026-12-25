import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_libserialport/flutter_libserialport.dart';
import 'package:vesteera_desktop/laser/grbl_transport.dart';

/// USB GRBL boards usually speak 115200. An HC-05 often ships at 9600.
const usbGrblBaudRates = [115200, 57600, 9600];
const bluetoothGrblBaudRates = [115200, 9600, 38400, 57600];

/// Lists USB and classic-Bluetooth serial ports and checks which ones answer
/// as GRBL.
class SerialGrblFinder implements GrblFinder {
  const SerialGrblFinder();

  @override
  Future<List<GrblDevice>> scan({GrblLink? link}) async {
    final devices = <GrblDevice>[];
    for (final name in SerialPort.availablePorts) {
      SerialPort? port;
      try {
        port = SerialPort(name);
        final deviceLink = _linkFor(port);
        if (link != null && deviceLink != link) {
          continue;
        }
        devices.add(
          await _probePort(
            portName: name,
            title: _titleFor(port, name),
            link: deviceLink,
          ),
        );
      } catch (_) {
        devices.add(
          GrblDevice(
            portName: name,
            title: name,
            link: link ?? GrblLink.usb,
            detail: 'Could not read this port.',
          ),
        );
      } finally {
        port?.dispose();
      }
    }
    devices.sort((a, b) {
      final arduino = (b.title.toLowerCase().contains('arduino') ? 1 : 0)
          .compareTo(a.title.toLowerCase().contains('arduino') ? 1 : 0);
      if (arduino != 0) {
        return arduino;
      }
      final grbl = (b.grbl ? 1 : 0).compareTo(a.grbl ? 1 : 0);
      if (grbl != 0) {
        return grbl;
      }
      return a.portName.compareTo(b.portName);
    });
    return devices;
  }

  @override
  Future<GrblDevice?> probe(GrblDevice device) async {
    return _probePort(
      portName: device.portName,
      title: device.title,
      link: device.link,
    );
  }

  @override
  GrblTransport open(GrblDevice device) {
    final baud =
        device.baud ??
        (device.link == GrblLink.bluetooth
            ? bluetoothGrblBaudRates.first
            : usbGrblBaudRates.first);
    return SerialGrblTransport(
      portName: device.portName,
      baud: baud,
      label: device.label,
    );
  }

  Future<GrblDevice> _probePort({
    required String portName,
    required String title,
    required GrblLink link,
  }) async {
    final bauds = link == GrblLink.bluetooth
        ? bluetoothGrblBaudRates
        : usbGrblBaudRates;
    String? lastDetail;
    for (final baud in bauds) {
      final transport = SerialGrblTransport(
        portName: portName,
        baud: baud,
        label: link == GrblLink.bluetooth ? 'Bluetooth laser' : 'USB laser',
      );
      final result = await transport.probe();
      if (result.busy) {
        return GrblDevice(
          portName: portName,
          title: title,
          link: link,
          busy: true,
          detail: result.detail ?? 'This port is in use. Close LaserGRBL or the other app, then scan again.',
        );
      }
      if (result.grbl) {
        return GrblDevice(
          portName: portName,
          title: title,
          link: link,
          baud: baud,
          grbl: true,
        );
      }
      lastDetail = result.detail;
    }
    return GrblDevice(
      portName: portName,
      title: title,
      link: link,
      detail: lastDetail,
    );
  }

  GrblLink _linkFor(SerialPort port) {
    if (port.transport == SerialPortTransport.bluetooth) {
      return GrblLink.bluetooth;
    }
    final text =
        '${port.description ?? ''} ${port.manufacturer ?? ''} ${port.name ?? ''}'
            .toLowerCase();
    if (text.contains('bluetooth')) {
      return GrblLink.bluetooth;
    }
    return GrblLink.usb;
  }

  String _titleFor(SerialPort port, String fallback) {
    final description = port.description?.trim();
    if (description != null && description.isNotEmpty) {
      return description;
    }
    final product = port.productName?.trim();
    if (product != null && product.isNotEmpty) {
      return product;
    }
    return fallback;
  }
}

class GrblProbeResult {
  const GrblProbeResult({required this.grbl, this.busy = false, this.detail});

  final bool grbl;
  final bool busy;
  final String? detail;
}

/// A GRBL controller on one serial port.
class SerialGrblTransport implements GrblTransport {
  SerialGrblTransport({
    required this.portName,
    required this.baud,
    required this.label,
  });

  final String portName;
  final int baud;

  @override
  final String label;

  SerialPort? _port;
  SerialPortReader? _reader;
  StreamSubscription<Uint8List>? _bytes;
  final _lines = StreamController<String>.broadcast();
  final _buffer = StringBuffer();

  @override
  Stream<String> get lines => _lines.stream;

  @override
  Future<void> open() async {
    if (_port != null) {
      return;
    }
    final port = SerialPort(portName);
    if (!port.openReadWrite()) {
      final detail = SerialPort.lastError?.message;
      port.dispose();
      throw StateError(
        detail == null || detail.isEmpty
            ? 'Could not open the laser connection. Close LaserGRBL if it is using the board.'
            : 'Could not open the laser connection: $detail',
      );
    }
    try {
      _applyConfig(port, baud);
    } catch (_) {
      _releasePort(port);
      rethrow;
    }

    _port = port;
    // Opening the port resets an Uno. Wait for GRBL before the live reader
    // starts, otherwise Connect races the boot banner and drops the session.
    final ready = await _waitUntilGrbl(port);
    if (!ready) {
      _port = null;
      _releasePort(port);
      throw StateError(
        'The board opened, but GRBL did not answer. Close LaserGRBL if it is using the port, then connect again.',
      );
    }
    _reader = SerialPortReader(port);
    _bytes = _reader!.stream.listen(_onBytes, onError: _lines.addError);
  }

  Future<bool> _waitUntilGrbl(SerialPort port) async {
    var text = await _readFor(port, const Duration(milliseconds: 2200));
    if (_textLooksLikeGrbl(text)) {
      return true;
    }
    port.write(Uint8List.fromList(const [0x0D, 0x0A]), timeout: 200);
    text += await _readFor(port, const Duration(milliseconds: 800));
    return _textLooksLikeGrbl(text);
  }

  /// Probe without starting the reader isolate. Opening the port resets an
  /// Arduino Uno, so the wait has to cover GRBL's boot banner.
  Future<GrblProbeResult> probe() async {
    SerialPort? port;
    try {
      port = SerialPort(portName);
      if (!port.openReadWrite()) {
        final detail = SerialPort.lastError?.message;
        return GrblProbeResult(
          grbl: false,
          busy: true,
          detail: detail == null || detail.isEmpty
              ? 'This port is in use. Close LaserGRBL or the other app, then scan again.'
              : detail,
        );
      }
      _applyConfig(port, baud);
      var text = await _readFor(port, const Duration(milliseconds: 2200));
      if (_textLooksLikeGrbl(text)) {
        return const GrblProbeResult(grbl: true);
      }
      port.write(Uint8List.fromList(const [0x0D, 0x0A]), timeout: 200);
      text += await _readFor(port, const Duration(milliseconds: 800));
      if (_textLooksLikeGrbl(text)) {
        return const GrblProbeResult(grbl: true);
      }
      return const GrblProbeResult(grbl: false);
    } catch (error) {
      return GrblProbeResult(grbl: false, detail: '$error');
    } finally {
      if (port != null) {
        _releasePort(port);
      }
    }
  }

  Future<String> _readFor(SerialPort port, Duration timeout) async {
    final deadline = DateTime.now().add(timeout);
    final buffer = StringBuffer();
    while (DateTime.now().isBefore(deadline)) {
      final waiting = port.bytesAvailable;
      if (waiting > 0) {
        final data = port.read(waiting, timeout: 80);
        buffer.write(utf8.decode(data, allowMalformed: true));
        if (_textLooksLikeGrbl(buffer.toString())) {
          break;
        }
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
    }
    return buffer.toString();
  }

  @override
  Future<void> close() async {
    await _bytes?.cancel();
    _bytes = null;
    _reader?.close();
    _reader = null;
    // The reader isolate waits up to 500 ms in sp_wait. Freeing the port
    // before that returns corrupts the Windows debug heap.
    await Future<void>.delayed(const Duration(milliseconds: 550));
    final port = _port;
    _port = null;
    if (port != null) {
      _releasePort(port);
    }
  }

  @override
  Future<void> writeLine(String line) => writeBytes(utf8.encode('$line\n'));

  @override
  Future<void> writeBytes(List<int> bytes) async {
    final port = _port;
    if (port == null) {
      throw StateError('The laser is not connected.');
    }
    final data = Uint8List.fromList(bytes);
    var offset = 0;
    while (offset < data.length) {
      final wrote = port.write(
        offset == 0 ? data : data.sublist(offset),
        timeout: 500,
      );
      if (wrote <= 0) {
        throw StateError('The laser connection stopped accepting data.');
      }
      offset += wrote;
    }
  }

  void _onBytes(Uint8List data) {
    _buffer.write(utf8.decode(data, allowMalformed: true));
    var text = _buffer.toString();
    while (true) {
      final split = text.indexOf('\n');
      if (split < 0) {
        break;
      }
      final line = text.substring(0, split).replaceAll('\r', '').trim();
      text = text.substring(split + 1);
      if (line.isNotEmpty) {
        _lines.add(line);
      }
    }
    _buffer
      ..clear()
      ..write(text);
  }
}

/// Hands [config] to [port]. The port owns it afterwards and frees it in
/// [SerialPort.dispose]. Disposing the config here as well double-frees it
/// on Windows.
void _applyConfig(SerialPort port, int baud) {
  final config = SerialPortConfig()
    ..baudRate = baud
    ..bits = 8
    ..stopBits = 1
    ..parity = SerialPortParity.none
    ..setFlowControl(SerialPortFlowControl.none);
  try {
    port.config = config;
  } catch (_) {
    config.dispose();
    rethrow;
  }
}

void _releasePort(SerialPort port) {
  try {
    if (port.isOpen) {
      port.close();
    }
  } catch (_) {}
  try {
    port.dispose();
  } catch (_) {}
}

bool _textLooksLikeGrbl(String text) {
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    if (_looksLikeGrbl(raw.trim())) {
      return true;
    }
  }
  return false;
}

bool _looksLikeGrbl(String line) {
  final lower = line.toLowerCase();
  return lower.contains('grbl') ||
      lower.startsWith('<') ||
      lower == 'ok' ||
      lower.startsWith('error');
}
