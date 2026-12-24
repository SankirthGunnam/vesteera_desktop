import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';

/// Where the cutting bed's size is remembered between launches.
abstract interface class MachineStore {
  Future<MachineProfile?> load();

  Future<void> save(MachineProfile machine);
}

/// Keeps the bed in a small JSON file in the user's config folder.
class FileMachineStore implements MachineStore {
  FileMachineStore(this.file);

  /// The per-user location for each desktop platform.
  factory FileMachineStore.standard() {
    final env = Platform.environment;
    final String base;
    if (Platform.isMacOS) {
      base = '${env['HOME']}/Library/Application Support/Vesteera';
    } else if (Platform.isWindows) {
      base = '${env['APPDATA']}\\Vesteera';
    } else {
      base = '${env['XDG_CONFIG_HOME'] ?? '${env['HOME']}/.config'}/vesteera';
    }
    return FileMachineStore(File('$base${Platform.pathSeparator}machine.json'));
  }

  final File file;

  @override
  Future<MachineProfile?> load() async {
    try {
      if (!await file.exists()) {
        return null;
      }
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final width = (json['bedWidthMm'] as num?)?.toDouble();
      final height = (json['bedHeightMm'] as num?)?.toDouble();
      if (MachineSettings.validateBed(width, height) != null) {
        return null;
      }
      return MachineProfile(
        bedWidthMm: width!,
        bedHeightMm: height!,
        originCorner:
            json['originCorner'] as String? ?? defaultMachine.originCorner,
        pwmMax: (json['pwmMax'] as num?)?.toInt() ?? defaultMachine.pwmMax,
      );
    } catch (_) {
      // A damaged file must never stop the studio opening.
      return null;
    }
  }

  @override
  Future<void> save(MachineProfile machine) async {
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'bedWidthMm': machine.bedWidthMm,
        'bedHeightMm': machine.bedHeightMm,
        'originCorner': machine.originCorner,
        'pwmMax': machine.pwmMax,
      }),
    );
  }
}

/// The laser bed the tailor cuts on. It differs from shop to shop, so it is a
/// setting, not a constant; every "does it fit" check reads it from here.
class MachineSettings extends ChangeNotifier {
  MachineSettings({this._machine = defaultMachine, this._store});

  /// Loads the saved bed, falling back to the default when there is none.
  static Future<MachineSettings> load(MachineStore store) async {
    return MachineSettings(
      machine: await store.load() ?? defaultMachine,
      store: store,
    );
  }

  /// Smallest and largest bed accepted, in millimetres.
  static const minBedMm = 20.0;
  static const maxBedMm = 5000.0;

  final MachineStore? _store;
  MachineProfile _machine;

  MachineProfile get machine => _machine;

  bool get isDefault =>
      _machine.bedWidthMm == defaultMachine.bedWidthMm &&
      _machine.bedHeightMm == defaultMachine.bedHeightMm;

  /// Why a bed size is not acceptable, or null when it is.
  static String? validateBed(double? widthMm, double? heightMm) {
    if (widthMm == null || heightMm == null) {
      return 'Enter both width and height as numbers';
    }
    for (final value in [widthMm, heightMm]) {
      if (value < minBedMm || value > maxBedMm || value.isNaN) {
        return 'Each side must be between ${minBedMm.round()} and '
            '${maxBedMm.round()} mm';
      }
    }
    return null;
  }

  /// Applies a new bed. Returns the problem when the size is not acceptable
  /// and leaves the current bed untouched.
  Future<String?> setBed({
    required double widthMm,
    required double heightMm,
  }) async {
    final problem = validateBed(widthMm, heightMm);
    if (problem != null) {
      return problem;
    }
    _machine = MachineProfile(
      bedWidthMm: widthMm,
      bedHeightMm: heightMm,
      originCorner: _machine.originCorner,
      pwmMax: _machine.pwmMax,
    );
    notifyListeners();
    try {
      await _store?.save(_machine);
    } catch (error) {
      // The new size still applies for this session.
      debugPrint('Could not save the bed size: $error');
    }
    return null;
  }

  Future<void> reset() => setBed(
    widthMm: defaultMachine.bedWidthMm,
    heightMm: defaultMachine.bedHeightMm,
  );
}

/// Makes the [MachineSettings] available to every screen below it.
class MachineScope extends InheritedNotifier<MachineSettings> {
  const MachineScope({
    super.key,
    required MachineSettings settings,
    required super.child,
  }) : super(notifier: settings);

  /// The settings in scope, or `null` when there is no scope (as in a test
  /// that pumps a single screen). This does not subscribe the caller: listen to
  /// the returned object, which is safe to do from `initState`.
  static MachineSettings? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MachineScope>()?.notifier;
}
