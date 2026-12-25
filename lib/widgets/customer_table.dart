import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

const double kCustomerRowHeight = 42;

enum CustomerSort {
  lastSaved('Last saved'),
  nameAsc('Name A–Z'),
  nameDesc('Name Z–A'),
  oldest('Oldest first');

  const CustomerSort(this.menuLabel);
  final String menuLabel;
}

List<Customer> sortCustomers(List<Customer> list, CustomerSort sort) {
  final out = List<Customer>.of(list);
  int byName(Customer a, Customer b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());
  switch (sort) {
    case CustomerSort.lastSaved:
      out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    case CustomerSort.oldest:
      out.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    case CustomerSort.nameAsc:
      out.sort(byName);
    case CustomerSort.nameDesc:
      out.sort((a, b) => byName(b, a));
  }
  return out;
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
}

String formatDay(DateTime d, DateTime now) =>
    '${d.day} ${_months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';

int _dayDiff(DateTime d, DateTime now) => DateTime(
  now.year,
  now.month,
  now.day,
).difference(DateTime(d.year, d.month, d.day)).inDays;

/// Compact table form: "24 Dec, 6:42 pm" for today/yesterday, else "20 Dec".
String compactDate(DateTime d, [DateTime? now]) {
  now ??= DateTime.now();
  final diff = _dayDiff(d, now);
  return diff >= 0 && diff <= 1
      ? '${formatDay(d, now)}, ${formatTime(d)}'
      : formatDay(d, now);
}

/// "yesterday, 6:42 pm" / "today, 6:42 pm" / "24 Dec, 6:42 pm".
String relativeDate(DateTime d, [DateTime? now]) {
  now ??= DateTime.now();
  final diff = _dayDiff(d, now);
  final day = diff == 0
      ? 'today'
      : diff == 1
      ? 'yesterday'
      : formatDay(d, now);
  return '$day, ${formatTime(d)}';
}

String cm1(double? mm) => mm == null ? '—' : (mm / 10).toStringAsFixed(1);

class CustomerTable extends StatelessWidget {
  const CustomerTable({
    super.key,
    required this.customers,
    required this.selectedId,
    required this.sort,
    required this.focused,
    required this.controller,
    required this.compact,
    required this.onViewport,
    required this.onSelect,
    required this.onOpen,
    required this.onSortName,
    required this.onSortDate,
  });

  final List<Customer> customers;
  final String? selectedId;
  final CustomerSort sort;
  final bool focused;
  final ScrollController controller;

  /// True when the window is narrower than 1260 px: notes are hidden.
  final bool compact;
  final ValueChanged<double> onViewport;
  final void Function(Customer) onSelect;
  final void Function(Customer) onOpen;
  final VoidCallback onSortName;
  final VoidCallback onSortDate;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final cols = _Cols(
          garment: w >= 660,
          waist: w >= 660,
          bust: w >= 480,
          length: w >= 480,
          notes: !compact && w >= 700,
          phoneInline: w >= 760,
        );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (customers.length + 1) * kCustomerRowHeight + 2,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(Corners.lg),
                border: Border.all(
                  color: focused ? colors.primaryInk : colors.border,
                  width: focused ? 1.5 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _HeaderRow(
                    cols: cols,
                    sort: sort,
                    onSortName: onSortName,
                    onSortDate: onSortDate,
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, vp) {
                        onViewport(vp.maxHeight);
                        return ListView.builder(
                          controller: controller,
                          itemExtent: kCustomerRowHeight,
                          itemCount: customers.length,
                          itemBuilder: (context, i) {
                            final c = customers[i];
                            return _Row(
                              key: ValueKey('customer-row-${c.id}'),
                              customer: c,
                              cols: cols,
                              selected: c.id == selectedId,
                              onTap: () => onSelect(c),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Cols {
  const _Cols({
    required this.garment,
    required this.waist,
    required this.bust,
    required this.length,
    required this.notes,
    required this.phoneInline,
  });
  final bool garment, waist, bust, length, notes, phoneInline;
}

const double _wGarment = 132;
const double _wBust = 64;
const double _wWaist = 64;
const double _wLength = 72;
const double _wSaved = 132;

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.cols,
    required this.sort,
    required this.onSortName,
    required this.onSortDate,
  });

  final _Cols cols;
  final CustomerSort sort;
  final VoidCallback onSortName;
  final VoidCallback onSortDate;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final style = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: colors.textSecondary,
    );
    Widget label(String t, {TextAlign align = TextAlign.left}) =>
        Text(t, style: style, textAlign: align, maxLines: 1);
    Widget sortable(String t, bool active, bool down, VoidCallback onTap) =>
        InkWell(
          onTap: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  t,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(
                    color: active ? colors.textPrimary : null,
                    fontWeight: active ? FontWeight.w600 : null,
                  ),
                ),
              ),
              if (active) ...[
                const SizedBox(width: 4),
                Icon(
                  down ? Icons.arrow_downward : Icons.arrow_upward,
                  size: 12,
                  color: colors.textPrimary,
                ),
              ],
            ],
          ),
        );
    final nameActive =
        sort == CustomerSort.nameAsc || sort == CustomerSort.nameDesc;
    final dateActive =
        sort == CustomerSort.lastSaved || sort == CustomerSort.oldest;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Align(
              alignment: Alignment.centerLeft,
              child: sortable(
                'Name',
                nameActive,
                sort == CustomerSort.nameAsc,
                onSortName,
              ),
            ),
          ),
          if (cols.garment) SizedBox(width: _wGarment, child: label('Garment')),
          if (cols.bust)
            SizedBox(
              width: _wBust,
              child: label('Bust cm', align: TextAlign.right),
            ),
          if (cols.waist)
            SizedBox(
              width: _wWaist,
              child: label('Waist cm', align: TextAlign.right),
            ),
          if (cols.length)
            SizedBox(
              width: _wLength,
              child: label('Length cm', align: TextAlign.right),
            ),
          SizedBox(
            width: _wSaved,
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: sortable(
                  'Last saved',
                  dateActive,
                  sort == CustomerSort.lastSaved,
                  onSortDate,
                ),
              ),
            ),
          ),
          if (cols.notes)
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: label('Notes'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({
    super.key,
    required this.customer,
    required this.cols,
    required this.selected,
    required this.onTap,
  });

  final Customer customer;
  final _Cols cols;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final c = widget.customer;
    final f = c.latest;
    final cols = widget.cols;
    final now = DateTime.now();
    final num = StudioText.num(13, color: colors.textPrimary);
    Widget numCell(double w, double? mm) => SizedBox(
      width: w,
      child: Text(
        cm1(mm),
        textAlign: TextAlign.right,
        maxLines: 1,
        style: mm == null ? num.copyWith(color: colors.textTertiary) : num,
      ),
    );
    final nameStyle = TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      color: colors.textPrimary,
    );
    final phoneStyle = TextStyle(fontSize: 12, color: colors.textTertiary);

    final nameBlock = cols.phoneInline || c.phone.isEmpty
        ? Row(
            children: [
              Flexible(
                child: Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: nameStyle,
                ),
              ),
              if (c.phone.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    c.phone,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: phoneStyle,
                  ),
                ),
              ],
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nameStyle.copyWith(fontSize: 13, height: 1.1),
              ),
              Text(
                c.phone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: phoneStyle.copyWith(fontSize: 11, height: 1.1),
              ),
            ],
          );

    final summary = c.garmentSummary;
    final plus = summary.contains(' +') ? summary.lastIndexOf(' +') : -1;

    return Semantics(
      button: true,
      selected: widget.selected,
      label:
          '${c.name}, ${f.garmentLabel}, saved '
          '${relativeDate(f.updatedAt, now).split(',').first}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: _hover && !widget.selected ? colors.raised : null,
              borderRadius: widget.selected
                  ? BorderRadius.circular(Corners.md)
                  : null,
              border: widget.selected
                  ? Border.all(color: colors.accent, width: 1.5)
                  : Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.raised,
                          borderRadius: BorderRadius.circular(Corners.sm),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          c.initials,
                          style: StudioText.num(
                            10,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: nameBlock),
                    ],
                  ),
                ),
                if (cols.garment)
                  SizedBox(
                    width: _wGarment,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: plus < 0
                                ? summary
                                : summary.substring(0, plus),
                          ),
                          if (plus >= 0)
                            TextSpan(
                              text: summary.substring(plus),
                              style: TextStyle(color: colors.textTertiary),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: colors.textPrimary),
                    ),
                  ),
                if (cols.bust) numCell(_wBust, f.bustMm),
                if (cols.waist) numCell(_wWaist, f.waistMm),
                if (cols.length) numCell(_wLength, f.lengthMm),
                SizedBox(
                  width: _wSaved,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Text(
                      compactDate(f.updatedAt, now),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (cols.notes)
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        c.notes.replaceAll('\n', ' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
