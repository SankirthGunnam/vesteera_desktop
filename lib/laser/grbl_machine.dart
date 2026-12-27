import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/laser/grbl_transport.dart';
import 'package:vesteera_desktop/laser/serial_grbl_finder.dart';

/// Live GRBL session: connect, jog, home, power, and stream a job.
///
/// Scanning and connecting wait for the tailor. Auto-connect picks the first
/// GRBL reply; Choose device uses the row selected in the list.
class GrblMachine extends ChangeNotifier {
  GrblMachine({GrblFinder? finder})
    : _finder = finder ?? const SerialGrblFinder();

  final GrblFinder _finder;

  GrblTransport? _transport;
  StreamSubscription<String>? _incoming;
  Timer? _statusTimer;
  final _acks = StreamController<String>.broadcast();

  bool connecting = false;
  bool connected = false;
  bool scanning = false;
  bool autoConnect = true;
  GrblLink link = GrblLink.usb;
  List<GrblDevice> devices = const [];
  String? selectedPort;
  String status = 'Not connected';
  String state = 'Disconnected';
  double machineX = 0;
  double machineY = 0;
  int power = 0;
  int pwmMax = 1000;
  double jogStepMm = 10;
  double jogFeedMmMin = 3000;
  bool sending = false;
  bool paused = false;
  int sentLines = 0;
  int totalLines = 0;
  int currentLineIndex = -1;

  /// GRBL line number now executing, from the `Ln:` status field. Zero until
  /// the controller reports one. This lags [sentLines] because GRBL answers
  /// `ok` when a line is queued, not when the head has run it.
  int executingLine = 0;
  bool homingEnabled = false;
  bool laserMode = false;
  double maxRateXMmMin = 0;
  double maxRateYMmMin = 0;
  double accelXMmS2 = 0;
  double accelYMmS2 = 0;
  double maxTravelXMm = 0;
  double maxTravelYMm = 0;
  String? lastError;
  final _ackWaiters = <Completer<String>>[];
  bool _readingSettings = false;
  bool _sawControllerSettings = false;

  /// Fresh GRBL is limited to 500 mm/min and 10 mm/s², which crawls on a
  /// cutting table. These are the rates written when the board still has
  /// those factory defaults.
  static const laserRateMmMin = 3000.0;
  static const laserAccelMmS2 = 150.0;
  static const defaultTableWidthMm = 900.0;
  static const defaultTableHeightMm = 600.0;
  static const commandAckTimeout = Duration(seconds: 30);

  /// GRBL holds the `ok` for `M2` until every queued move has finished, and a
  /// full planner delays later `ok`s until a block completes. A page can run
  /// for many minutes, so job lines cannot use the short command timeout.
  static const jobAckTimeout = Duration(minutes: 30);

  double _tableWidthMm = defaultTableWidthMm;
  double _tableHeightMm = defaultTableHeightMm;
  bool _tableSizeChosen = false;

  /// The shop's own table. Once chosen it replaces the travel limits stored on
  /// the board, now if connected and idle, otherwise on the next connect.
  Future<void> setTableSize(double widthMm, double heightMm) async {
    _tableWidthMm = widthMm;
    _tableHeightMm = heightMm;
    _tableSizeChosen = true;
    if (connected && !sending) {
      await _applyTravel();
    }
  }

  /// Without a chosen size only the factory 200 mm travel is raised.
  bool _needsTravel(double current, double wanted) =>
      current > 0 &&
      (current <= 200 || (_tableSizeChosen && (current - wanted).abs() >= 0.5));

  Future<void> _applyTravel() async {
    if (!_sawControllerSettings) {
      return;
    }
    if (_needsTravel(maxTravelXMm, _tableWidthMm)) {
      await writeLine('\$130=${_tableWidthMm.round()}', waitForAck: true);
      maxTravelXMm = _tableWidthMm;
    }
    if (_needsTravel(maxTravelYMm, _tableHeightMm)) {
      await writeLine('\$131=${_tableHeightMm.round()}', waitForAck: true);
      maxTravelYMm = _tableHeightMm;
    }
  }

  List<GrblDevice> get visibleDevices => [
    for (final device in devices)
      if (device.link == link) device,
  ];

  GrblDevice? get selectedDevice {
    final port = selectedPort;
    if (port == null) {
      return null;
    }
    for (final device in visibleDevices) {
      if (device.portName == port) {
        return device;
      }
    }
    return null;
  }

  void setAutoConnect(bool value) {
    autoConnect = value;
    notifyListeners();
  }

  void setLink(GrblLink value) {
    if (link == value) {
      return;
    }
    link = value;
    selectedPort = null;
    notifyListeners();
  }

  void selectPort(String portName) {
    selectedPort = portName;
    autoConnect = false;
    notifyListeners();
  }

  Future<void> scan() async {
    if (scanning || connecting || connected) {
      return;
    }
    scanning = true;
    lastError = null;
    status = link == GrblLink.bluetooth
        ? 'Scanning Bluetooth ports...'
        : 'Scanning USB ports...';
    notifyListeners();
    try {
      devices = await _finder.scan(link: link);
      if (_disposed) {
        return;
      }
      if (selectedPort != null &&
          visibleDevices.every((device) => device.portName != selectedPort)) {
        selectedPort = null;
      }
      scanning = false;
      status = visibleDevices.isEmpty
          ? (link == GrblLink.bluetooth
                ? 'No Bluetooth ports found. Pair the HC-05 in Windows, then scan again.'
                : 'No USB serial devices found. Plug in the Arduino, then scan again.')
          : 'Not connected';
      notifyListeners();
    } catch (error) {
      scanning = false;
      status = 'Could not scan for devices.';
      lastError = '$error';
      notifyListeners();
    }
  }

  Future<void> connect() async {
    if (connecting || connected || scanning) {
      return;
    }
    connecting = true;
    lastError = null;
    status = 'Connecting...';
    notifyListeners();
    try {
      if (devices.isEmpty) {
        devices = await _finder.scan(link: link);
      }
      final device = await _deviceForConnect();
      if (_disposed) {
        return;
      }
      if (device == null) {
        connecting = false;
        status = autoConnect
            ? (link == GrblLink.bluetooth
                  ? 'No Bluetooth GRBL device found. Pair the HC-05, then try again.'
                  : 'No USB GRBL device found. Plug in the Arduino, then try again.')
            : 'Choose a device from the list, then connect.';
        notifyListeners();
        return;
      }
      if (device.busy) {
        connecting = false;
        status = 'Could not connect to the laser.';
        lastError = device.detail ?? 'This port is in use. Close LaserGRBL or the other app, then try again.';
        notifyListeners();
        return;
      }
      final ready = device.grbl && device.baud != null
          ? device
          : await _finder.probe(device);
      if (_disposed) {
        return;
      }
      if (ready == null || ready.busy || !ready.grbl || ready.baud == null) {
        connecting = false;
        status = 'Could not connect to the laser.';
        lastError =
            ready?.detail ??
            '${device.title} on ${device.portName} did not answer as GRBL.';
        notifyListeners();
        return;
      }
      _replaceDevice(ready);
      selectedPort = ready.portName;
      final transport = _finder.open(ready);
      await transport.open();
      _transport = transport;
      _incoming = transport.lines.listen(
        _onLine,
        onError: (Object error) {
          lastError = '$error';
          notifyListeners();
        },
      );
      connected = true;
      connecting = false;
      status = 'Connected over ${transport.label}';
      notifyListeners();
      await writeLine('\$X', waitForAck: true);
      await _readSettings();
      await _applyLaserDefaults();
      _statusTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
        unawaited(writeBytes(const [0x3F]));
      });
    } catch (error) {
      connecting = false;
      connected = false;
      status = 'Could not connect to the laser.';
      lastError = '$error';
      notifyListeners();
    }
  }

  Future<GrblDevice?> _deviceForConnect() async {
    if (!autoConnect) {
      return selectedDevice;
    }
    GrblDevice? fallback;
    for (final device in visibleDevices) {
      if (!device.grbl || device.busy) {
        continue;
      }
      final title = device.title.toLowerCase();
      if (title.contains('mega') ||
          title.contains('uno') ||
          title.contains('arduino')) {
        return device;
      }
      fallback ??= device;
    }
    return fallback;
  }

  void _replaceDevice(GrblDevice next) {
    devices = [
      for (final device in devices)
        if (device.portName == next.portName) next else device,
    ];
  }

  Future<void> disconnect() async {
    await stop();
    _statusTimer?.cancel();
    _statusTimer = null;
    await _incoming?.cancel();
    _incoming = null;
    await _transport?.close();
    _transport = null;
    connected = false;
    state = 'Disconnected';
    status = 'Not connected';
    currentLineIndex = -1;
    _failAckWaiters('Disconnected');
    notifyListeners();
  }

  Future<void> home() async {
    if (homingEnabled) {
      await writeLine('\$H', waitForAck: true);
      return;
    }
    // Default GRBL after a fresh flash has $22=0, and $H then answers error:5.
    await writeLine('G90', waitForAck: true);
    await writeLine('G0 X0 Y0', waitForAck: true);
  }

  Future<void> _readSettings() async {
    _readingSettings = true;
    _sawControllerSettings = false;
    try {
      await writeLine('\$\$', waitForAck: true);
    } finally {
      _readingSettings = false;
    }
  }

  /// Stock GRBL after a fresh flash is a slow spindle controller: laser mode
  /// off, 500 mm/min, 10 mm/s², 200 mm travel. Raise those when they are still
  /// the factory values so jog and Cut can use the cutting table.
  Future<void> _applyLaserDefaults() async {
    if (!_sawControllerSettings) {
      return;
    }
    if (!laserMode) {
      await writeLine('\$32=1', waitForAck: true);
      laserMode = true;
    }
    if (maxRateXMmMin > 0 && maxRateXMmMin <= 500) {
      await writeLine('\$110=${laserRateMmMin.round()}', waitForAck: true);
      maxRateXMmMin = laserRateMmMin;
    }
    if (maxRateYMmMin > 0 && maxRateYMmMin <= 500) {
      await writeLine('\$111=${laserRateMmMin.round()}', waitForAck: true);
      maxRateYMmMin = laserRateMmMin;
    }
    if (accelXMmS2 > 0 && accelXMmS2 <= 10) {
      await writeLine('\$120=${laserAccelMmS2.round()}', waitForAck: true);
      accelXMmS2 = laserAccelMmS2;
    }
    if (accelYMmS2 > 0 && accelYMmS2 <= 10) {
      await writeLine('\$121=${laserAccelMmS2.round()}', waitForAck: true);
      accelYMmS2 = laserAccelMmS2;
    }
    await _applyTravel();
    final rate = [
      if (maxRateXMmMin > 0) maxRateXMmMin,
      if (maxRateYMmMin > 0) maxRateYMmMin,
    ];
    if (rate.isNotEmpty) {
      jogFeedMmMin = rate.reduce((a, b) => a < b ? a : b);
    }
    notifyListeners();
  }

  Future<void> unlock() async {
    final reply = await writeLine('\$X', waitForAck: true);
    if (reply == 'ok') {
      lastError = null;
      notifyListeners();
    }
  }

  Future<void> setOrigin() => writeLine('G92 X0 Y0');

  void setJogStep(double stepMm) {
    jogStepMm = stepMm;
    notifyListeners();
  }

  void previewPower(int next) {
    power = next.clamp(0, pwmMax);
    notifyListeners();
  }

  Future<void> jog({required double dx, required double dy}) {
    final x = dx == 0 ? '' : ' X${dx.toStringAsFixed(3)}';
    final y = dy == 0 ? '' : ' Y${dy.toStringAsFixed(3)}';
    return writeLine('\$J=G91 G21$x$y F${jogFeedMmMin.round()}');
  }

  Future<void> cancelJog() => writeBytes(const [0x85]);

  Future<void> setPower(int next) async {
    power = next.clamp(0, pwmMax);
    notifyListeners();
    if (power == 0) {
      await writeLine('M5');
    } else {
      await writeLine('M3 S$power');
    }
  }

  Future<void> laserOff() => setPower(0);

  Future<void> frameJob({
    required double minX,
    required double minY,
    required double maxX,
    required double maxY,
  }) async {
    await writeLine('M5');
    await writeLine('G90');
    await writeLine(
      'G0 X${minX.toStringAsFixed(3)} Y${minY.toStringAsFixed(3)}',
    );
    await writeLine(
      'G0 X${maxX.toStringAsFixed(3)} Y${minY.toStringAsFixed(3)}',
    );
    await writeLine(
      'G0 X${maxX.toStringAsFixed(3)} Y${maxY.toStringAsFixed(3)}',
    );
    await writeLine(
      'G0 X${minX.toStringAsFixed(3)} Y${maxY.toStringAsFixed(3)}',
    );
    await writeLine(
      'G0 X${minX.toStringAsFixed(3)} Y${minY.toStringAsFixed(3)}',
    );
  }

  Future<void> runJob(String gcode) async {
    if (!connected || sending) {
      return;
    }
    final lines = gcode
        .split('\n')
        .map((line) => line.split(';').first.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    sending = true;
    paused = false;
    sentLines = 0;
    totalLines = lines.length;
    executingLine = 0;
    lastError = null;
    notifyListeners();
    try {
      for (var index = 0; index < lines.length; index++) {
        final line = lines[index];
        if (!sending) {
          break;
        }
        while (paused && sending) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
        }
        if (!sending) {
          break;
        }
        currentLineIndex = index;
        notifyListeners();
        // N lets GRBL report Ln: for the line the head is actually running.
        final reply = await writeLine(
          'N${index + 1} $line',
          waitForAck: true,
          timeout: jobAckTimeout,
        );
        if (reply != null && reply.startsWith('error')) {
          await stop();
          break;
        }
        sentLines++;
        notifyListeners();
      }
      if (sending && lastError == null) {
        await _waitUntilIdle();
      }
    } on TimeoutException {
      lastError = 'The laser stopped answering, so the job was halted.';
      await stop();
    } catch (error) {
      lastError = '$error';
    } finally {
      sending = false;
      paused = false;
      currentLineIndex = -1;
      executingLine = 0;
      notifyListeners();
    }
  }

  Future<void> _waitUntilIdle() async {
    // Tests and a controller that has not reported yet stay Disconnected.
    if (state == 'Disconnected') {
      return;
    }
    final deadline = DateTime.now().add(jobAckTimeout);
    while (sending && DateTime.now().isBefore(deadline)) {
      if (!paused && state == 'Idle') {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }

  Future<void> pause() async {
    if (!sending) {
      return;
    }
    paused = true;
    await writeBytes(const [0x21]); // !
    notifyListeners();
  }

  Future<void> resume() async {
    if (!sending) {
      return;
    }
    paused = false;
    await writeBytes(const [0x7E]); // ~
    notifyListeners();
  }

  Future<void> stop() async {
    sending = false;
    paused = false;
    if (connected) {
      await writeBytes(const [0x21]);
      await writeLine('\$X', waitForAck: true);
      await writeLine('M5');
      await writeBytes(const [0x18]);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await writeLine('\$X');
    }
    notifyListeners();
  }

  Future<String?> writeLine(
    String line, {
    bool waitForAck = false,
    Duration timeout = commandAckTimeout,
  }) async {
    final transport = _transport;
    if (transport == null) {
      return null;
    }
    // Listen before writing. GRBL can answer before this method resumes, and a
    // broadcast stream drops that reply if nobody is waiting yet.
    final waiter = waitForAck ? Completer<String>() : null;
    if (waiter != null) {
      _ackWaiters.add(waiter);
    }
    await transport.writeLine(line);
    if (waiter == null) {
      return null;
    }
    try {
      final reply = await waiter.future.timeout(timeout);
      if (reply.startsWith('error')) {
        lastError = describeGrblError(reply);
        notifyListeners();
      }
      return reply;
    } on TimeoutException {
      _ackWaiters.remove(waiter);
      rethrow;
    }
  }

  void _failAckWaiters(String reason) {
    for (final waiter in _ackWaiters) {
      if (!waiter.isCompleted) {
        waiter.completeError(StateError(reason));
      }
    }
    _ackWaiters.clear();
  }

  Future<void> writeBytes(List<int> bytes) async {
    await _transport?.writeBytes(bytes);
  }

  void _onLine(String line) {
    if (_disposed) {
      return;
    }
    if (line.startsWith('<') && line.endsWith('>')) {
      _readStatus(line);
      return;
    }
    if (_readingSettings) {
      _readSetting(line);
    }
    if (line == 'ok' || line.startsWith('error')) {
      if (_ackWaiters.isNotEmpty) {
        final waiter = _ackWaiters.removeAt(0);
        if (!waiter.isCompleted) {
          waiter.complete(line);
        }
      } else if (!_acks.isClosed) {
        _acks.add(line);
      }
      if (line.startsWith('error')) {
        lastError = describeGrblError(line);
      }
    }
    notifyListeners();
  }

  void _readSetting(String line) {
    final split = line.indexOf('=');
    if (!line.startsWith('\$') || split < 0) {
      return;
    }
    _sawControllerSettings = true;
    final key = line.substring(1, split);
    final value = line.substring(split + 1).trim();
    switch (key) {
      case '22':
        homingEnabled = value != '0';
      case '32':
        laserMode = value != '0';
      case '110':
        maxRateXMmMin = double.tryParse(value) ?? maxRateXMmMin;
      case '111':
        maxRateYMmMin = double.tryParse(value) ?? maxRateYMmMin;
      case '120':
        accelXMmS2 = double.tryParse(value) ?? accelXMmS2;
      case '121':
        accelYMmS2 = double.tryParse(value) ?? accelYMmS2;
      case '130':
        maxTravelXMm = double.tryParse(value) ?? maxTravelXMm;
      case '131':
        maxTravelYMm = double.tryParse(value) ?? maxTravelYMm;
    }
  }

  void _readStatus(String line) {
    if (_disposed) {
      return;
    }
    final body = line.substring(1, line.length - 1);
    final parts = body.split('|');
    if (parts.isEmpty) {
      return;
    }
    state = parts.first;
    for (final part in parts.skip(1)) {
      if (part.startsWith('MPos:') || part.startsWith('WPos:')) {
        final xyz = part.substring(5).split(',');
        if (xyz.length >= 2) {
          machineX = double.tryParse(xyz[0]) ?? machineX;
          machineY = double.tryParse(xyz[1]) ?? machineY;
        }
      } else if (part.startsWith('Ln:')) {
        executingLine = int.tryParse(part.substring(3)) ?? executingLine;
      }
    }
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void notifyListeners() {
    if (_disposed) {
      return;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _statusTimer?.cancel();
    _statusTimer = null;
    unawaited(_incoming?.cancel());
    _incoming = null;
    unawaited(_transport?.close());
    _transport = null;
    _failAckWaiters('Disposed');
    if (!_acks.isClosed) {
      unawaited(_acks.close());
    }
    super.dispose();
  }
}

String describeGrblError(String line) {
  const meanings = {
    'error:1': 'GRBL expected a command letter.',
    'error:2': 'GRBL could not read a number.',
    'error:3': 'GRBL did not recognise that command.',
    'error:5': 'Homing is off in GRBL settings.',
    'error:9': 'GRBL is locked. Unlock the controller.',
  };
  final meaning = meanings[line.trim()];
  return meaning == null ? line : '$line  $meaning';
}
