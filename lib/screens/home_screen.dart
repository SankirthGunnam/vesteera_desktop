import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/garment_icon.dart';
import 'package:vesteera_desktop/widgets/pattern_thumbnail.dart';

/// Required measurement fields per garment, counted from the forms in
/// `measure_screen.dart` (optional "Style" fields are not counted).
const Map<GarmentKind, int> garmentMeasurementCount = {
  GarmentKind.sareeBlouse: 7,
  GarmentKind.lehenga: 6,
  GarmentKind.petticoat: 6,
  GarmentKind.kameez: 7,
};

const Map<GarmentKind, String> _garmentName = {
  GarmentKind.sareeBlouse: 'Saree blouse',
  GarmentKind.lehenga: 'Lehenga',
  GarmentKind.petticoat: 'Petticoat',
  GarmentKind.kameez: 'Kameez',
};

const Map<GarmentKind, String> _garmentHint = {
  GarmentKind.sareeBlouse: 'plus neck and armhole if you want',
  GarmentKind.lehenga: 'kali count and ghera',
  GarmentKind.petticoat: 'panel count and belt',
  GarmentKind.kameez: 'sleeve and side slit',
};

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];
const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December', //
];
const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
  'Sunday', //
];

String _clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'am' : 'pm'}';
}

/// "Just now", "5 min ago", "Today, 6:42 pm", "Yesterday, 6:42 pm",
/// "22 Dec", "22 Dec 2025" (another year).
String relativeSavedLabel(DateTime savedAt, DateTime now) {
  savedAt = savedAt.toLocal();
  final diff = now.difference(savedAt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(savedAt.year, savedAt.month, savedAt.day);
  final days = today.difference(day).inDays;
  if (days == 0) return 'Today, ${_clock(savedAt)}';
  if (days == 1) return 'Yesterday, ${_clock(savedAt)}';
  final base = '${savedAt.day} ${_months[savedAt.month - 1]}';
  return savedAt.year == now.year ? base : '$base ${savedAt.year}';
}

/// Millimetres shown as centimetres with one decimal; '—' when not set.
String formatCm(double? mm) =>
    (mm == null || mm <= 0) ? '—' : (mm / 10).toStringAsFixed(1);

String formatLongDate(DateTime d) =>
    '${_days[d.weekday - 1]} ${d.day} ${_monthsLong[d.month - 1]} ${d.year}';

/// Keeps both ends of a long path: `/Users/me/…/Vesteera`.
String middleEllipsis(String s, [int max = 30]) {
  if (s.length <= max) return s;
  final keep = max - 1;
  final head = (keep * 0.4).ceil();
  return '${s.substring(0, head)}…${s.substring(s.length - (keep - head))}';
}

/// Home section: the front desk of the studio.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.library,
    required this.studio,
    required this.onStartGarment,
    required this.onStartFromCustomer,
    required this.onOpenFile,
    required this.onAllCustomers,
    required this.onOpenTable,
    required this.onOpenSettings,
    this.machine,
    this.clock,
  });

  final CustomerLibrary library;
  final StudioSettings studio;

  /// Cutting table size for the status strip (null in tests = default).
  final MachineSettings? machine;

  /// A garment tile was chosen: start a new measurement for a NEW customer.
  final void Function(GarmentKind garment) onStartGarment;

  /// "Saved customer" tile: pick an existing customer and start a garment.
  final VoidCallback onStartFromCustomer;

  /// Continue-card or recent-row activated: open this file.
  final LibraryOpen onOpenFile;
  final VoidCallback onAllCustomers;
  final VoidCallback onOpenTable;
  final VoidCallback onOpenSettings;

  /// Defaults to [DateTime.now].
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([library, studio, ?machine]),
      builder: (context, _) {
        final colors = StudioColors.of(context);
        final now = (clock ?? DateTime.now)();
        final customers = library.customers;
        return ColoredBox(
          color: colors.background,
          child: LayoutBuilder(
            builder: (context, box) {
              final pad = box.maxWidth < 1000 ? 24.0 : 32.0;
              return SingleChildScrollView(
                padding: EdgeInsets.all(pad),
                child: customers.isEmpty
                    ? _empty(colors, box.maxWidth - pad * 2)
                    : _populated(
                        colors,
                        customers,
                        now,
                        box.maxWidth - pad * 2,
                      ),
              );
            },
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- populated

  Widget _populated(
    StudioColors c,
    List<Customer> customers,
    DateTime now,
    double width,
  ) {
    final shop = studio.shopName.trim();
    final recent = customers.take(5).toList();
    final weekAgo = now.subtract(const Duration(days: 7));
    final thisWeek = customers
        .expand((x) => x.files)
        .where((f) => f.updatedAt.isAfter(weekAgo))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shop.isEmpty ? 'Your studio' : shop,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.12,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${customers.length} ${customers.length == 1 ? 'customer' : 'customers'}'
                    ' · ${library.fileCount} ${library.fileCount == 1 ? 'file' : 'files'}',
                    style: TextStyle(fontSize: 13, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.md),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                formatLongDate(now),
                style: StudioText.num(12.5, color: c.textTertiary),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        _heading(c, 'Start a garment'),
        const SizedBox(height: 12),
        _garmentTiles(c, width),
        const SizedBox(height: Space.lg + 4),
        _heading(c, 'Continue where you left off'),
        const SizedBox(height: 12),
        _cards(c, customers.take(3).toList(), now, width),
        const SizedBox(height: Space.lg + 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            _heading(c, 'Recent'),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$thisWeek ${thisWeek == 1 ? 'file' : 'files'} this week',
                style: StudioText.num(11.5, color: c.textTertiary),
              ),
            ),
            _Link(label: 'All customers', onTap: onAllCustomers),
          ],
        ),
        const SizedBox(height: 12),
        _table(c, recent, now, width),
        const SizedBox(height: Space.lg),
        _statusStrip(c, customers, now, width),
        const SizedBox(height: Space.sm),
      ],
    );
  }

  Widget _heading(StudioColors c, String text) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: c.textPrimary,
    ),
  );

  // ------------------------------------------------------------ garment tiles

  Widget _garmentTiles(StudioColors c, double width) {
    final tiles = <Widget>[
      for (final g in GarmentKind.values)
        _GarmentTile(
          garment: g,
          name: _garmentName[g]!,
          caption: '${garmentMeasurementCount[g]} measurements',
          onTap: () => onStartGarment(g),
        ),
      _SavedCustomerTile(onTap: onStartFromCustomer),
    ];
    if (width >= 700) {
      return Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: tiles[i]),
          ],
        ],
      );
    }
    final w = (width - 12) / 2;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [for (final t in tiles) SizedBox(width: w, child: t)],
    );
  }

  // ------------------------------------------------------------------- cards

  Widget _cards(
    StudioColors c,
    List<Customer> list,
    DateTime now,
    double width,
  ) {
    final narrow = width < 640;
    final thumbW = (narrow ? width : (width - 32) / 3) - 2;
    Widget card(int i) => _ContinueCard(
      thumbWidth: thumbW,
      customer: list[i],
      now: now,
      resume: i == 0,
      onTap: () => onOpenFile(list[i].latest),
    );
    if (narrow) {
      return Column(
        children: [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            card(i),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: i < list.length ? card(i) : const SizedBox()),
        ],
      ],
    );
  }

  // ------------------------------------------------------------------- table

  Widget _table(
    StudioColors c,
    List<Customer> rows,
    DateTime now,
    double width,
  ) {
    Widget head(String t, {double? w, bool right = false, int flex = 0}) {
      final text = Text(
        t,
        maxLines: 1,
        textAlign: right ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: c.textTertiary,
        ),
      );
      return w != null
          ? SizedBox(width: w, child: text)
          : Expanded(flex: flex, child: text);
    }

    final table = Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Corners.md),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                head('Customer', flex: 3),
                head('Garment', flex: 3),
                head('Bust cm', w: 72, right: true),
                head('Waist cm', w: 72, right: true),
                head('Length cm', w: 76, right: true),
                const SizedBox(width: 16),
                head('State', w: 140),
                head('Saved', w: 128, right: true),
              ],
            ),
          ),
          for (var i = 0; i < rows.length; i++)
            _RecentRow(
              customer: rows[i],
              now: now,
              last: i == rows.length - 1,
              onTap: () => onOpenFile(rows[i].latest),
            ),
        ],
      ),
    );
    if (width >= 760) return table;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(width: 760, child: table),
    );
  }

  // ------------------------------------------------------------ status strip

  Widget _statusStrip(
    StudioColors c,
    List<Customer> customers,
    DateTime now,
    double width,
  ) {
    final bed = (machine?.machine ?? defaultMachine);
    String mm(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
    final lastMonth = _monthsLong[(now.month + 10) % 12];
    final diff = library.savedThisMonth - library.savedLastMonth;
    final compare = diff == 0
        ? 'Same as $lastMonth'
        : '${diff.abs()} ${diff > 0 ? 'more' : 'fewer'} than $lastMonth';
    final n = library.savedThisMonth;
    final cells = <Widget>[
      _StatusCell(
        label: 'Cutting table',
        value: '${mm(bed.bedWidthMm)} × ${mm(bed.bedHeightMm)} mm',
        detail: [
          Text('One page ·', style: _detail(c)),
          _Link(label: 'Change', onTap: onOpenTable, size: 11.5),
        ],
      ),
      _StatusCell(
        label: 'Laser machine',
        value: 'GRBL, not connected',
        detail: [
          Text('Set up in', style: _detail(c)),
          _Link(label: 'Cutting table & laser', onTap: onOpenTable, size: 11.5),
        ],
      ),
      _StatusCell(
        label: 'Data folder',
        value: middleEllipsis(library.folder, 26),
        detail: [
          Text(
            '${customers.length} ${customers.length == 1 ? 'customer' : 'customers'}'
            ' · ${library.fileCount} ${library.fileCount == 1 ? 'file' : 'files'} ·',
            style: _detail(c),
          ),
          _Link(label: 'Open settings', onTap: onOpenSettings, size: 11.5),
        ],
      ),
      _StatusCell(
        label: 'Saved this month',
        value: '$n ${n == 1 ? 'file' : 'files'}',
        detail: [Text(compare, style: _detail(c))],
      ),
    ];
    final box = BoxDecoration(
      color: c.surface,
      border: Border.all(color: c.border),
      borderRadius: BorderRadius.circular(Corners.md),
    );
    if (width < 720) {
      return Container(
        decoration: box,
        child: Column(
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) Divider(height: 1, color: c.border),
              cells[i],
            ],
          ],
        ),
      );
    }
    return Container(
      decoration: box,
      foregroundDecoration: null,
      child: CustomPaint(
        foregroundPainter: _Dividers(c.border, cells.length),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final cell in cells) Expanded(child: cell)],
        ),
      ),
    );
  }

  TextStyle _detail(StudioColors c) =>
      TextStyle(fontSize: 11.5, color: c.textSecondary);

  // ------------------------------------------------------------------- empty

  Widget _empty(StudioColors c, double width) {
    final unreadable = library.unreadable.length;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: EdgeInsets.only(top: width > 700 ? 56 : 8, bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your studio is ready',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Measure a customer once and Vesteera keeps the file. Next time '
                'she walks in, you search her name and carry on from there.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: c.textSecondary,
                ),
              ),
              if (unreadable > 0) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.error_outline, size: 16, color: c.error),
                    const SizedBox(width: 8),
                    Text(
                      '$unreadable ${unreadable == 1 ? 'file' : 'files'} could not be read',
                      style: TextStyle(fontSize: 13, color: c.error),
                    ),
                    const SizedBox(width: 8),
                    _Link(label: 'See which', onTap: onAllCustomers),
                  ],
                ),
              ],
              const SizedBox(height: 32),
              Text(
                'Take the first measurement',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, box) {
                  final cols = box.maxWidth >= 560 ? 2 : 1;
                  final w = (box.maxWidth - 12 * (cols - 1)) / cols;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final g in GarmentKind.values)
                        SizedBox(
                          width: w,
                          child: _GarmentTile(
                            garment: g,
                            name: _garmentName[g]!,
                            caption:
                                '${garmentMeasurementCount[g]} measurements, ${_garmentHint[g]}',
                            height: 80,
                            onTap: () => onStartGarment(g),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  _Link(
                    label: 'Open a customer file',
                    icon: Icons.folder_open_outlined,
                    onTap: onAllCustomers,
                  ),
                  _Link(
                    label: 'Choose data folder',
                    icon: Icons.drive_folder_upload_outlined,
                    onTap: onOpenSettings,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Parts
// ===========================================================================

/// A hover / focus / Enter-to-activate surface.
class _Pressable extends StatelessWidget {
  const _Pressable({
    required this.onTap,
    required this.builder,
    this.semanticLabel,
  });

  final VoidCallback onTap;
  final Widget Function(BuildContext, bool hover, bool focus) builder;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => _PressableState(
    onTap: onTap,
    builder: builder,
    semanticLabel: semanticLabel,
  );
}

class _PressableState extends StatefulWidget {
  const _PressableState({
    required this.onTap,
    required this.builder,
    this.semanticLabel,
  });

  final VoidCallback onTap;
  final Widget Function(BuildContext, bool, bool) builder;
  final String? semanticLabel;

  @override
  State<_PressableState> createState() => _PressableStateState();
}

class _PressableStateState extends State<_PressableState> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: widget.builder(context, _hover, _focus),
        ),
      ),
    );
  }
}

BoxDecoration _surfaceBox(
  StudioColors c, {
  required bool hover,
  required bool focus,
  double radius = Corners.md,
}) => BoxDecoration(
  color: hover ? c.raised : c.surface,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(
    color: focus ? c.primaryInk : (hover ? c.controlBorder : c.border),
    width: focus ? 2 : 1,
  ),
);

class _Link extends StatelessWidget {
  const _Link({
    required this.label,
    required this.onTap,
    this.icon,
    this.size = 13,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return _Pressable(
      onTap: onTap,
      builder: (context, hover, focus) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Corners.sm),
          border: focus ? Border.all(color: c.primaryInk, width: 2) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: size + 3, color: c.primaryInk),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: size,
                  fontWeight: FontWeight.w500,
                  color: c.primaryInk,
                  decoration: hover ? TextDecoration.underline : null,
                  decorationColor: c.primaryInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GarmentTile extends StatelessWidget {
  const _GarmentTile({
    required this.garment,
    required this.name,
    required this.caption,
    required this.onTap,
    this.height = 64,
  });

  final GarmentKind garment;
  final String name;
  final String caption;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return _Pressable(
      onTap: onTap,
      semanticLabel: 'Start $name',
      builder: (context, hover, focus) => AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: _surfaceBox(c, hover: hover, focus: focus),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: PatternLayerColors.sheet,
                borderRadius: BorderRadius.circular(Corners.sm),
              ),
              alignment: Alignment.center,
              child: GarmentGlyph(
                garment: garment,
                color: PatternLayerColors.stitch,
                size: 32,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedCustomerTile extends StatelessWidget {
  const _SavedCustomerTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return _Pressable(
      onTap: onTap,
      semanticLabel: 'Saved customer, reuse body measurements',
      builder: (context, hover, focus) => CustomPaint(
        foregroundPainter: _DashedBorder(
          focus ? c.primaryInk : (hover ? c.controlBorder : c.controlBorder),
          focus ? 2 : 1,
        ),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: hover ? c.raised : Colors.transparent,
            borderRadius: BorderRadius.circular(Corners.md),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.background,
                  borderRadius: BorderRadius.circular(Corners.sm),
                  border: Border.all(color: c.border),
                ),
                child: Icon(
                  Icons.people_outline,
                  size: 20,
                  color: c.primaryInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saved customer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Reuse body measurements',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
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
}

class _Dividers extends CustomPainter {
  const _Dividers(this.color, this.count);

  final Color color;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (var i = 1; i < count; i++) {
      final x = (size.width * i / count).floorToDouble();
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_Dividers old) => old.color != color || old.count != count;
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color, this.width);

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(Corners.md),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, (d + 4).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.width != width;
}

class _StateChip extends StatelessWidget {
  const _StateChip(this.file);

  final LibraryFile file;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final text = file.hasPanels
        ? 'Pattern drafted · ${file.panels!.length} ${file.panels!.length == 1 ? 'panel' : 'panels'}'
        : 'Measurements only';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.background,
        border: Border.all(color: c.controlBorder),
        borderRadius: BorderRadius.circular(Corners.sm),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: c.textPrimary,
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.customer,
    required this.now,
    required this.resume,
    required this.onTap,
    required this.thumbWidth,
  });

  final double thumbWidth;
  final Customer customer;
  final DateTime now;
  final bool resume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final f = customer.latest;
    final when = relativeSavedLabel(f.updatedAt, now);
    final saved = 'saved ${when[0].toLowerCase()}${when.substring(1)}';
    return _Pressable(
      onTap: onTap,
      semanticLabel: 'Open ${customer.name}, ${f.garmentLabel}',
      builder: (context, hover, focus) => AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: _surfaceBox(c, hover: hover, focus: focus),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                PatternThumbnail(file: f, width: thumbWidth, height: 80),
                Positioned(left: 10, top: 10, child: _StateChip(f)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          customer.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      if (resume)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Resume',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: c.primaryInk,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: c.primaryInk,
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${f.garmentLabel} · $saved',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _Metric('Bust', f.bustMm),
                      _Metric('Waist', f.waistMm),
                      _Metric('Length', f.lengthMm, last: true),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.mm, {this.last = false});

  final String label;
  final double? mm;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final v = formatCm(mm);
    return Expanded(
      child: Container(
        padding: EdgeInsets.only(left: label == 'Bust' ? 0 : 12),
        decoration: label == 'Bust'
            ? null
            : BoxDecoration(
                border: Border(left: BorderSide(color: c.border)),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: c.textTertiary),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(v, style: StudioText.num(15, color: c.textPrimary)),
                  if (mm != null && mm! > 0) ...[
                    const SizedBox(width: 3),
                    Text(
                      'cm',
                      style: StudioText.num(11.5, color: c.textTertiary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.customer,
    required this.now,
    required this.last,
    required this.onTap,
  });

  final Customer customer;
  final DateTime now;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final f = customer.latest;
    Widget num(double? mm, double w) => SizedBox(
      width: w,
      child: Text(
        formatCm(mm),
        textAlign: TextAlign.right,
        style: StudioText.num(
          12.5,
          color: mm == null || mm <= 0 ? c.textTertiary : c.textPrimary,
        ),
      ),
    );
    return _Pressable(
      onTap: onTap,
      semanticLabel: 'Open ${customer.name}, ${f.garmentLabel}',
      builder: (context, hover, focus) => AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: hover ? c.raised : Colors.transparent,
          border: Border(
            bottom: last ? BorderSide.none : BorderSide(color: c.border),
          ),
        ),
        foregroundDecoration: focus
            ? BoxDecoration(border: Border.all(color: c.primaryInk, width: 2))
            : null,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: BorderRadius.circular(Corners.sm),
                      border: Border.all(color: c.border),
                    ),
                    child: Text(
                      customer.initials,
                      style: StudioText.num(10.5, color: c.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                customer.garmentSummary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: c.textPrimary),
              ),
            ),
            num(f.bustMm, 72),
            num(f.waistMm, 72),
            num(f.lengthMm, 76),
            const SizedBox(width: 16),
            SizedBox(
              width: 140,
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: f.hasPanels ? c.primaryInk : null,
                      border: f.hasPanels
                          ? null
                          : Border.all(color: c.textTertiary, width: 1.2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f.hasPanels ? 'Pattern drafted' : 'Measurements only',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: f.hasPanels ? c.textPrimary : c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 128,
              child: Text(
                relativeSavedLabel(f.updatedAt, now),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12.5, color: c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final List<Widget> detail;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StudioText.num(13, color: c.textPrimary),
          ),
          const SizedBox(height: 3),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            children: detail,
          ),
        ],
      ),
    );
  }
}
