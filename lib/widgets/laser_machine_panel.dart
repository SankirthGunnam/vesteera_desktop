import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/laser/grbl_machine.dart';
import 'package:vesteera_desktop/laser/grbl_transport.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// LaserGRBL-style machine controls. The tailor picks USB or Bluetooth and
/// can override auto-connect by choosing a device from the scan list.
class LaserMachinePanel extends StatelessWidget {
  const LaserMachinePanel({
    super.key,
    required this.machine,
    required this.canCut,
    required this.onCut,
    required this.onFrame,
  });

  final GrblMachine machine;
  final bool canCut;
  final VoidCallback onCut;
  final VoidCallback onFrame;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return ListenableBuilder(
      listenable: machine,
      builder: (context, _) {
        final ready = machine.connected && !machine.sending;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'MACHINE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: Space.sm),
            Text(
              machine.status,
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
            ),
            const SizedBox(height: Space.xs),
            Text(
              machine.connected
                  ? '${machine.state}   X ${machine.machineX.toStringAsFixed(2)}  Y ${machine.machineY.toStringAsFixed(2)}'
                  : 'Connect starts only when you press Connect.',
              style: StudioText.num(12, color: colors.textSecondary),
            ),
            if (machine.lastError != null) ...[
              const SizedBox(height: Space.xs),
              Text(
                machine.lastError!,
                style: TextStyle(fontSize: 12, color: colors.error),
              ),
            ],
            if (!machine.connected) ...[
              const SizedBox(height: Space.sm),
              SegmentedButton<GrblLink>(
                segments: const [
                  ButtonSegment(
                    value: GrblLink.usb,
                    label: Text('USB'),
                    icon: Icon(Icons.usb, size: 16),
                  ),
                  ButtonSegment(
                    value: GrblLink.bluetooth,
                    label: Text('Bluetooth'),
                    icon: Icon(Icons.bluetooth, size: 16),
                  ),
                ],
                selected: {machine.link},
                onSelectionChanged: machine.scanning || machine.connecting
                    ? null
                    : (value) => machine.setLink(value.first),
              ),
              const SizedBox(height: Space.sm),
              RadioGroup<bool>(
                groupValue: machine.autoConnect,
                onChanged: (value) {
                  if (value == null || machine.scanning || machine.connecting) {
                    return;
                  }
                  machine.setAutoConnect(value);
                },
                child: Column(
                  children: [
                    RadioListTile<bool>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: const Text(
                        'Auto-connect',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    RadioListTile<bool>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: const Text(
                        'Choose device',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.xs),
              if (machine.visibleDevices.isEmpty)
                Text(
                  machine.link == GrblLink.bluetooth
                      ? 'Scan to list paired Bluetooth ports, including HC-05.'
                      : 'Scan to list USB boards.',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                )
              else
                Column(
                  children: [
                    for (final device in machine.visibleDevices)
                      _DeviceTile(
                        device: device,
                        selected: machine.selectedPort == device.portName,
                        enabled: !machine.scanning && !machine.connecting,
                        onTap: () => machine.selectPort(device.portName),
                      ),
                  ],
                ),
            ],
            const SizedBox(height: Space.sm),
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                if (!machine.connected)
                  OutlinedButton(
                    onPressed: machine.scanning || machine.connecting
                        ? null
                        : machine.scan,
                    child: Text(machine.scanning ? 'Scanning...' : 'Scan'),
                  ),
                FilledButton(
                  onPressed: machine.connecting || machine.scanning
                      ? null
                      : (machine.connected
                            ? machine.disconnect
                            : machine.connect),
                  child: Text(machine.connected ? 'Disconnect' : 'Connect'),
                ),
                OutlinedButton(
                  onPressed: ready ? machine.home : null,
                  child: const Text('Home'),
                ),
                OutlinedButton(
                  onPressed: ready ? machine.unlock : null,
                  child: const Text('Unlock'),
                ),
                OutlinedButton(
                  onPressed: ready ? machine.setOrigin : null,
                  child: const Text('Set origin'),
                ),
              ],
            ),
            const SizedBox(height: Space.md),
            Text(
              'Jog',
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
            const SizedBox(height: Space.xs),
            _JogPad(machine: machine, enabled: ready),
            const SizedBox(height: Space.sm),
            Wrap(
              spacing: Space.xs,
              children: [
                for (final step in const [0.1, 1.0, 10.0, 50.0])
                  ChoiceChip(
                    label: Text(
                      '${step == step.roundToDouble() ? step.round() : step} mm',
                    ),
                    selected: machine.jogStepMm == step,
                    onSelected: ready ? (_) => machine.setJogStep(step) : null,
                  ),
              ],
            ),
            const SizedBox(height: Space.md),
            Text(
              'Laser power  ${((machine.power / machine.pwmMax) * 100).round()}%',
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
            Slider(
              value: machine.power.toDouble(),
              max: machine.pwmMax.toDouble(),
              onChanged: machine.connected && !machine.sending
                  ? (value) => machine.previewPower(value.round())
                  : null,
              onChangeEnd: machine.connected && !machine.sending
                  ? (value) => machine.setPower(value.round())
                  : null,
            ),
            const SizedBox(height: Space.sm),
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                OutlinedButton(
                  onPressed: ready && canCut ? onFrame : null,
                  child: const Text('Frame'),
                ),
                FilledButton(
                  onPressed: ready && canCut ? onCut : null,
                  child: const Text('Cut'),
                ),
                OutlinedButton(
                  onPressed: machine.sending && !machine.paused
                      ? machine.pause
                      : null,
                  child: const Text('Pause'),
                ),
                OutlinedButton(
                  onPressed: machine.sending && machine.paused
                      ? machine.resume
                      : null,
                  child: const Text('Resume'),
                ),
                OutlinedButton(
                  onPressed: machine.sending ? machine.stop : null,
                  child: const Text('Stop'),
                ),
              ],
            ),
            if (machine.sending)
              Padding(
                padding: const EdgeInsets.only(top: Space.sm),
                child: Text(
                  machine.executingLine > 0
                      ? 'Running ${machine.executingLine} of ${machine.totalLines}'
                      : 'Sending ${machine.sentLines} of ${machine.totalLines}',
                  style: StudioText.num(12, color: colors.textSecondary),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final GrblDevice device;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xs),
      child: Material(
        color: selected ? colors.raised : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corners.sm),
          side: BorderSide(color: selected ? colors.accent : colors.border),
        ),
        child: ListTile(
          dense: true,
          enabled: enabled,
          onTap: onTap,
          title: Text(device.title, style: const TextStyle(fontSize: 13)),
          subtitle: Text(
            device.detail == null
                ? device.subtitle
                : '${device.subtitle}\n${device.detail}',
            style: TextStyle(fontSize: 11, color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _JogPad extends StatelessWidget {
  const _JogPad({required this.machine, required this.enabled});

  final GrblMachine machine;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);

    Widget button({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) {
      return Padding(
        padding: const EdgeInsets.all(3),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.standard,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          style: IconButton.styleFrom(
            foregroundColor: colors.primaryInk,
            disabledForegroundColor: colors.textTertiary,
            side: BorderSide(color: colors.controlBorder),
            shape: const CircleBorder(),
            minimumSize: const Size(40, 40),
            maximumSize: const Size(40, 40),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            alignment: Alignment.center,
          ),
          icon: Icon(icon, size: 20),
        ),
      );
    }

    Widget jog(IconData icon, String tooltip, double dx, double dy) {
      return button(
        icon: icon,
        tooltip: tooltip,
        onPressed: enabled
            ? () => machine.jog(
                dx: dx * machine.jogStepMm,
                dy: dy * machine.jogStepMm,
              )
            : null,
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            jog(Icons.north_west, 'Jog X- Y+', -1, 1),
            jog(Icons.keyboard_arrow_up, 'Jog Y+', 0, 1),
            jog(Icons.north_east, 'Jog X+ Y+', 1, 1),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            jog(Icons.keyboard_arrow_left, 'Jog X-', -1, 0),
            button(
              icon: Icons.home,
              tooltip: 'Home',
              onPressed: enabled ? machine.home : null,
            ),
            jog(Icons.keyboard_arrow_right, 'Jog X+', 1, 0),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            jog(Icons.south_west, 'Jog X- Y-', -1, -1),
            jog(Icons.keyboard_arrow_down, 'Jog Y-', 0, -1),
            jog(Icons.south_east, 'Jog X+ Y-', 1, -1),
          ],
        ),
      ],
    );
  }
}
