import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/bed_size_dialog.dart';
import 'package:vesteera_desktop/widgets/settings_widgets.dart';

/// Chooses a folder; returns null when cancelled. Tests replace
/// [settingsDirectoryPicker].
typedef DirectoryPicker = Future<String?> Function(String? initial);

Future<String?> _defaultPicker(String? initial) =>
    getDirectoryPath(initialDirectory: initial);

DirectoryPicker settingsDirectoryPicker = _defaultPicker;

/// Settings section: sub-list on the left, one page of setting rows on the right.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.studio,
    required this.library,
    required this.machine,
    this.initialPage = 'studio',
  });

  final StudioSettings studio;
  final CustomerLibrary library;
  final MachineSettings machine;

  /// 'studio' | 'units' | 'table' | 'laser' | 'data' (the left sub-list).
  final String initialPage;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

const _pages = [
  ('studio', 'Studio profile'),
  ('units', 'Units'),
  ('table', 'Cutting table'),
  ('laser', 'Laser machine'),
  ('data', 'Data & backup'),
];

class _SettingsScreenState extends State<SettingsScreen> {
  late String _page = _pages.any((p) => p.$1 == widget.initialPage)
      ? widget.initialPage
      : 'studio';

  @override
  void didUpdateWidget(SettingsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialPage != widget.initialPage &&
        _pages.any((p) => p.$1 == widget.initialPage)) {
      _page = widget.initialPage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.studio,
        widget.library,
        widget.machine,
      ]),
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 220,
            child: ListView(
              padding: const EdgeInsets.all(Space.md),
              children: [
                for (final p in _pages)
                  _NavItem(
                    label: p.$2,
                    selected: p.$1 == _page,
                    onTap: () => setState(() => _page = p.$1),
                  ),
              ],
            ),
          ),
          VerticalDivider(width: 1, color: colors.border),
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Space.xl),
                  child: _buildPage(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    switch (_page) {
      case 'units':
        return _UnitsPage(studio: widget.studio);
      case 'table':
        return _TablePage(machine: widget.machine);
      case 'laser':
        return _LaserPage(machine: widget.machine);
      case 'data':
        return _DataPage(studio: widget.studio, library: widget.library);
      default:
        return _ProfilePage(studio: widget.studio);
    }
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? colors.raised : Colors.transparent,
        borderRadius: BorderRadius.circular(Corners.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(Corners.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: 10,
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? colors.primaryInk : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text field that saves (trimmed) on Enter or when focus leaves.
class _SaveField extends StatefulWidget {
  const _SaveField({
    super.key,
    required this.value,
    required this.hint,
    required this.onSave,
  });

  final String value;
  final String hint;
  final Future<void> Function(String) onSave;

  @override
  State<_SaveField> createState() => _SaveFieldState();
}

class _SaveFieldState extends State<_SaveField> {
  late final _controller = TextEditingController(text: widget.value);
  final _focus = FocusNode();
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(_SaveField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _commit() async {
    final text = _controller.text.trim();
    if (text == widget.value) return;
    _controller.text = text;
    await widget.onSave(text);
    if (mounted) setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_saved)
          Padding(
            padding: const EdgeInsets.only(right: Space.sm),
            child: Text(
              'Saved',
              style: TextStyle(fontSize: 12, color: colors.textTertiary),
            ),
          ),
        SizedBox(
          width: 260,
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            onChanged: (_) {
              if (_saved) setState(() => _saved = false);
            },
            onSubmitted: (_) => _commit(),
            decoration: InputDecoration(hintText: widget.hint, isDense: true),
          ),
        ),
      ],
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({required this.studio});

  final StudioSettings studio;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHeader(
        title: 'Studio profile',
        subtitle: 'Shown in the side rail and on the dashboard.',
      ),
      const SizedBox(height: Space.lg),
      SettingRow(
        label: 'Shop name',
        helper: 'For example, Lakshmi Tailors.',
        control: _SaveField(
          key: const ValueKey('shopName'),
          value: studio.shopName,
          hint: 'Shop name',
          onSave: studio.setShopName,
        ),
      ),
      SettingRow(
        label: 'Place',
        helper: 'Area and city, shown under the shop name.',
        last: true,
        control: _SaveField(
          key: const ValueKey('place'),
          value: studio.place,
          hint: 'Place',
          onSave: studio.setPlace,
        ),
      ),
    ],
  );
}

class _UnitsPage extends StatelessWidget {
  const _UnitsPage({required this.studio});

  final StudioSettings studio;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHeader(title: 'Units'),
      const SizedBox(height: Space.lg),
      SettingRow(
        label: 'Measurement units',
        helper:
            'Only sets what new measurement forms start with. You can '
            'switch any form to cm or inches while you work.',
        last: true,
        control: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('cm')),
            ButtonSegment(value: true, label: Text('inches')),
          ],
          selected: {studio.defaultInches},
          onSelectionChanged: (s) => studio.setDefaultInches(s.first),
        ),
      ),
    ],
  );
}

String _mm(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

class _TablePage extends StatelessWidget {
  const _TablePage({required this.machine});

  final MachineSettings machine;

  @override
  Widget build(BuildContext context) {
    final m = machine.machine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Cutting table'),
        const SizedBox(height: Space.lg),
        SettingRow(
          label: 'Table size',
          helper: 'Width × height of the usable table, in millimetres.',
          last: true,
          control: Wrap(
            spacing: Space.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${_mm(m.bedWidthMm)} × ${_mm(m.bedHeightMm)} mm',
                style: StudioText.num(
                  15,
                  color: StudioColors.of(context).textPrimary,
                ),
              ),
              OutlinedButton(
                onPressed: () => showBedSizeDialog(context, machine),
                child: const Text('Change'),
              ),
            ],
          ),
        ),
        const Explainer(
          'Pieces are laid out on pages of this size. What does not fit '
          'continues on page 2, and so on.',
        ),
      ],
    );
  }
}

class _LaserPage extends StatelessWidget {
  const _LaserPage({required this.machine});

  final MachineSettings machine;

  @override
  Widget build(BuildContext context) {
    final m = machine.machine;
    final colors = StudioColors.of(context);
    final corner = m.originCorner.replaceAll('_', ' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Laser machine'),
        const SizedBox(height: Space.lg),
        SettingRow(
          label: 'Connection',
          helper:
              'GRBL laser over USB or Bluetooth. Not connected until you '
              'send a job.',
          control: Text(
            'Connect from a laser job',
            style: TextStyle(color: colors.textSecondary, fontSize: 13.5),
          ),
        ),
        SettingRow(
          label: 'Origin corner',
          helper: 'Where the laser starts counting from (read only).',
          last: true,
          control: Text(
            corner,
            style: StudioText.num(14, color: colors.textPrimary),
          ),
        ),
        const Explainer(
          'For now you connect the laser inside the studio, on the laser job '
          'page, once a pattern is ready to cut.',
        ),
      ],
    );
  }
}

class _DataPage extends StatelessWidget {
  const _DataPage({required this.studio, required this.library});

  final StudioSettings studio;
  final CustomerLibrary library;

  Future<void> _change() async {
    final picked = await settingsDirectoryPicker(studio.libraryFolder);
    if (picked == null || picked.isEmpty) return;
    await studio.setLibraryFolder(picked);
    await library.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final scanning = library.scanning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Data & backup'),
        const SizedBox(height: Space.lg),
        SettingRow(
          label: 'Data folder',
          helper: studio.libraryFolder,
          control: OutlinedButton(
            onPressed: _change,
            child: const Text('Change...'),
          ),
        ),
        SettingRow(
          label: 'In this folder',
          control: Text(
            '${library.customers.length} customers · ${library.fileCount} files',
            style: StudioText.num(13.5, color: colors.textPrimary),
          ),
        ),
        SettingRow(
          label: 'Check for changes',
          helper: 'Pick up files you copied in or removed outside the app.',
          last: true,
          control: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (scanning)
                const Padding(
                  padding: EdgeInsets.only(right: Space.md),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              OutlinedButton(
                onPressed: scanning ? null : library.refresh,
                child: Text(scanning ? 'Scanning...' : 'Rescan folder'),
              ),
            ],
          ),
        ),
        const Explainer(
          'Every customer file is a plain .vesteera file in this folder. '
          'Copy the folder to back it up, or to move to another computer.',
        ),
      ],
    );
  }
}
