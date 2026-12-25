import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/shell/format.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/pattern_thumbnail.dart';

/// What the tailor chose in the "New measurement" dialog.
class GarmentChoice {
  const GarmentChoice(this.garment, [this.customer]);

  final GarmentKind garment;

  /// Set when an existing customer was picked in the dialog's right column (or
  /// the dialog was opened for them): the new file reuses their identity.
  final Customer? customer;
}

class _GarmentInfo {
  const _GarmentInfo(
    this.kind,
    this.name,
    this.count,
    this.needs,
    this.optional,
  );

  final GarmentKind kind;
  final String name;
  final int count;
  final String needs;
  final String optional;
}

const _garments = [
  _GarmentInfo(
    GarmentKind.sareeBlouse,
    'Saree blouse',
    7,
    'Bust, waist, shoulder, blouse length, bust level, sleeve length and round',
    'front and back neck depth, armhole depth',
  ),
  _GarmentInfo(
    GarmentKind.lehenga,
    'Lehenga',
    6,
    'Waist, hip, lehenga length, ghera, waist ease, kali count',
    'none',
  ),
  _GarmentInfo(
    GarmentKind.petticoat,
    'Petticoat',
    6,
    'Waist, hip, petticoat length, waist ease, belt width, panel count',
    'none',
  ),
  _GarmentInfo(
    GarmentKind.kameez,
    'Kameez',
    8,
    'Bust, waist, hip, across back, kameez length, sleeve length and round, side slit',
    'neck depths, armhole depth',
  ),
];

/// Shows the "New measurement" dialog. Returns `null` when cancelled.
///
/// With [customer] the dialog is for an existing person: only the garment is
/// chosen. Otherwise [library] fills the "Start from a saved customer" column.
Future<GarmentChoice?> showGarmentPicker(
  BuildContext context, {
  CustomerLibrary? library,
  Customer? customer,
}) => showDialog<GarmentChoice>(
  context: context,
  barrierColor: const Color(0xC70C1015),
  builder: (context) =>
      GarmentPickerDialog(library: library, customer: customer),
);

class GarmentPickerDialog extends StatefulWidget {
  const GarmentPickerDialog({super.key, this.library, this.customer});

  final CustomerLibrary? library;
  final Customer? customer;

  @override
  State<GarmentPickerDialog> createState() => _GarmentPickerDialogState();
}

class _GarmentPickerDialogState extends State<GarmentPickerDialog> {
  GarmentKind _selected = GarmentKind.sareeBlouse;
  Customer? _customer;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _confirm() =>
      Navigator.of(context).pop(GarmentChoice(_selected, _customer));

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_searchFocus.hasFocus) return KeyEventResult.ignored;
    final index = {
      LogicalKeyboardKey.digit1: 0,
      LogicalKeyboardKey.digit2: 1,
      LogicalKeyboardKey.digit3: 2,
      LogicalKeyboardKey.digit4: 3,
    }[event.logicalKey];
    if (index != null) {
      setState(() => _selected = _garments[index].kind);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _confirm();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final showCustomers = widget.customer == null && library != null;
    final title = widget.customer == null
        ? 'New measurement'
        : 'New garment for ${widget.customer!.name}';
    return Dialog(
      backgroundColor: VesteeraDarkPalette.surface,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.lg),
        side: const BorderSide(color: VesteeraDarkPalette.controlBorder),
      ),
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const KeyCap('Esc'),
                  ],
                ),
              ),
              const Divider(height: 1),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: showCustomers ? 11 : 1,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _cards(context),
                      ),
                    ),
                    if (showCustomers) ...[
                      const VerticalDivider(width: 1),
                      Expanded(
                        flex: 9,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: _customerColumn(context, library),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'New measurements are saved to the data folder as soon as you press Save.',
                        style: _muted(context),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      key: const ValueKey('picker-start'),
                      onPressed: _confirm,
                      child: const Text('Start measuring'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle? _muted(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: VesteeraDarkPalette.textSecondary);

  Widget _cards(BuildContext context) {
    Widget card(int i) => Expanded(
      child: _GarmentCard(
        info: _garments[i],
        number: i + 1,
        selected: _selected == _garments[i].kind,
        onTap: () => setState(() => _selected = _garments[i].kind),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [card(0), const SizedBox(width: 12), card(1)],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [card(2), const SizedBox(width: 12), card(3)],
          ),
        ),
      ],
    );
  }

  Widget _customerColumn(BuildContext context, CustomerLibrary library) {
    final query = _search.text;
    final found = library.search(query);
    final shown = found.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Start from a saved customer',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Body measurements carry over. You pick the garment and add what is new.',
          style: _muted(context),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 36,
          child: TextField(
            key: const ValueKey('picker-search'),
            controller: _search,
            focusNode: _searchFocus,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search ${library.customers.length} customers',
              prefixIcon: const Icon(Icons.search, size: 18),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('No customer matches', style: _muted(context)),
          ),
        for (final c in shown)
          _PickRow(
            key: ValueKey('picker-customer-${c.id}'),
            customer: c,
            selected: _customer?.id == c.id,
            onTap: () => setState(() {
              _customer = _customer?.id == c.id ? null : c;
            }),
          ),
      ],
    );
  }
}

/// A small keyboard hint chip.
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      border: Border.all(color: VesteeraDarkPalette.controlBorder),
      borderRadius: BorderRadius.circular(Corners.sm),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: VesteeraDarkPalette.textSecondary,
      ),
    ),
  );
}

class _GarmentCard extends StatelessWidget {
  const _GarmentCard({
    required this.info,
    required this.number,
    required this.selected,
    required this.onTap,
  });

  final _GarmentInfo info;
  final int number;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumb = LibraryFile(
      path: '',
      customerId: '',
      customerName: '',
      phone: '',
      garment: info.kind,
      garmentLabel: info.name,
      updatedAt: DateTime(2000),
    );
    return Material(
      color: VesteeraDarkPalette.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        side: BorderSide(
          color: selected ? VesteeraPalette.accent : VesteeraDarkPalette.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('garment-card-${info.kind.name}'),
        onTap: onTap,
        hoverColor: VesteeraDarkPalette.raised,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Corners.sm),
                    child: PatternThumbnail(file: thumb, width: 64, height: 48),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          info.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${info.count} measurements',
                          style: StudioText.num(
                            11.5,
                            color: VesteeraDarkPalette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  KeyCap('$number'),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                info.needs,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: VesteeraDarkPalette.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Optional: ${info.optional}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: VesteeraDarkPalette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    super.key,
    required this.customer,
    required this.selected,
    required this.onTap,
  });

  final Customer customer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      canRequestFocus: false,
      hoverColor: VesteeraDarkPalette.raised,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: const BorderSide(color: VesteeraDarkPalette.border),
            left: BorderSide(
              color: selected ? VesteeraPalette.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: [
            Avatar(customer.initials),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name.isEmpty ? 'Untitled' : customer.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${customer.garmentSummary} · ${shortDay(customer.updatedAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: VesteeraDarkPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check : Icons.chevron_right,
              size: 18,
              color: selected
                  ? VesteeraPalette.accent
                  : VesteeraDarkPalette.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// A 26 px square monogram.
class Avatar extends StatelessWidget {
  const Avatar(this.initials, {super.key, this.size = 26});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: VesteeraDarkPalette.raised,
      border: Border.all(color: VesteeraDarkPalette.border),
      borderRadius: BorderRadius.circular(Corners.sm),
    ),
    child: Text(
      initials,
      style: StudioText.num(
        size * 0.4,
        color: VesteeraDarkPalette.textSecondary,
      ),
    ),
  );
}
