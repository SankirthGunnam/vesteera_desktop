import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/customer_table.dart';
import 'package:vesteera_desktop/widgets/pattern_thumbnail.dart';

/// The 344 px detail drawer of the Customers section.
///
/// Shows what [LibraryFile] carries (bust, waist, hip, length). The full
/// grouped reading (shoulder, sleeve, neck depths) can be added to
/// [_Measurements] once the drawer is handed the draft request.
class CustomerDrawer extends StatelessWidget {
  const CustomerDrawer({
    super.key,
    required this.customer,
    required this.onOpenFile,
    required this.onNewGarment,
    required this.onRemeasure,
    required this.onClose,
  });

  final Customer customer;
  final LibraryOpen onOpenFile;
  final void Function(Customer) onNewGarment;
  final void Function(Customer) onRemeasure;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final f = customer.latest;
    final now = DateTime.now();
    final state = f.hasPanels
        ? 'Pattern drafted, ${f.panels!.length} '
              '${f.panels!.length == 1 ? 'panel' : 'panels'}'
        : 'Measurements only';
    return Container(
      width: 344,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(left: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(Space.md),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(Corners.md),
                  child: PatternThumbnail(file: f, width: 312, height: 92),
                ),
                const SizedBox(height: Space.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        customer.name,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close (Esc)',
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                if (customer.phone.isNotEmpty)
                  SelectableText(
                    customer.phone,
                    style: StudioText.num(13, color: colors.textSecondary),
                  ),
                const SizedBox(height: 4),
                Text(
                  '${f.garmentLabel} · $state',
                  style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
                ),
                Text(
                  'Saved ${relativeDate(f.updatedAt, now)}',
                  style: TextStyle(fontSize: 12.5, color: colors.textTertiary),
                ),
                _Measurements(file: f),
                if (f.notes.trim().isNotEmpty) ...[
                  const _Title('Notes'),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.background,
                      borderRadius: BorderRadius.circular(Corners.md),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      f.notes,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
                _Title('Files', trailing: '${customer.files.length}'),
                for (var i = 0; i < customer.files.length; i++)
                  _FileTile(
                    file: customer.files[i],
                    current: i == 0,
                    now: now,
                    onTap: () => onOpenFile(customer.files[i]),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(Space.md),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: () => onOpenFile(f),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Open in studio'),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(Corners.sm),
                        ),
                        child: const Text('⏎', style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onNewGarment(customer),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('New garment'),
                        style: _outlined,
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onRemeasure(customer),
                        icon: const Icon(Icons.straighten, size: 16),
                        label: const Text('Re-measure'),
                        style: _outlined,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static final ButtonStyle _outlined = OutlinedButton.styleFrom(
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Corners.sm),
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.trailing});
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.lg, bottom: Space.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: StudioText.num(12, color: colors.textTertiary),
            ),
        ],
      ),
    );
  }
}

class _Measurements extends StatelessWidget {
  const _Measurements({required this.file});
  final LibraryFile file;

  @override
  Widget build(BuildContext context) {
    final body = <(String, double?)>[
      ('Bust', file.bustMm),
      ('Waist', file.waistMm),
      ('Hip', file.hipMm),
    ].where((e) => e.$2 != null).toList();
    final lengths = <(String, double?)>[
      ('${file.garmentLabel} length', file.lengthMm),
    ].where((e) => e.$2 != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (body.isNotEmpty) ...[
          const _Title('Body'),
          for (final e in body) _MeasureRow(e.$1, e.$2!),
        ],
        if (lengths.isNotEmpty) ...[
          const _Title('Lengths'),
          for (final e in lengths) _MeasureRow(e.$1, e.$2!),
        ],
      ],
    );
  }
}

class _MeasureRow extends StatelessWidget {
  const _MeasureRow(this.label, this.mm);
  final String label;
  final double mm;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Container(
      height: 24,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
            ),
          ),
          Text(cm1(mm), style: StudioText.num(13, color: colors.textPrimary)),
          Text(' cm', style: StudioText.num(11, color: colors.textTertiary)),
          SizedBox(
            width: 72,
            child: Text(
              '${mm.round()} mm',
              textAlign: TextAlign.right,
              style: StudioText.num(11, color: colors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.file,
    required this.current,
    required this.now,
    required this.onTap,
  });

  final LibraryFile file;
  final bool current;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Corners.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.description_outlined,
              size: 18,
              color: colors.textTertiary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.garmentLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    '${relativeDate(file.updatedAt, now)} · '
                    '${file.hasPanels ? 'pattern drafted' : 'measurements only'}',
                    style: TextStyle(fontSize: 12, color: colors.textTertiary),
                  ),
                ],
              ),
            ),
            if (current)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Corners.sm),
                  border: Border.all(color: colors.controlBorder),
                ),
                child: Text(
                  'current',
                  style: TextStyle(fontSize: 11, color: colors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
