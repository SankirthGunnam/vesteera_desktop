import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';
import 'package:vesteera_desktop/widgets/customer_drawer.dart';
import 'package:vesteera_desktop/widgets/customer_table.dart';

/// Customers section (database table + detail drawer).
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    required this.library,
    required this.onOpenFile,
    required this.onNewGarment,
    required this.onRemeasure,
    required this.onChooseFolder,
    this.initialQuery = '',
    this.initialCustomerId,
  });

  final CustomerLibrary library;

  /// Open one file in the studio (or measurement form if it has no panels).
  final LibraryOpen onOpenFile;

  /// "New garment": start a new garment for this existing customer (same id,
  /// name, phone; body measurements pre-filled from their latest file).
  final void Function(Customer customer) onNewGarment;

  /// "Re-measure": open the measurement form on this customer's latest file
  /// to update the numbers (same id).
  final void Function(Customer customer) onRemeasure;

  /// Empty/unreadable state link "Choose data folder".
  final VoidCallback onChooseFolder;

  final String initialQuery;
  final String? initialCustomerId;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

const List<String> _garmentLabels = [
  'Saree blouse',
  'Lehenga',
  'Petticoat',
  'Kameez',
];

class _CustomersScreenState extends State<CustomersScreen> {
  late final TextEditingController _query = TextEditingController(
    text: widget.initialQuery,
  );
  final FocusNode _filterFocus = FocusNode(debugLabel: 'customers-filter');
  final FocusNode _tableFocus = FocusNode(debugLabel: 'customers-table');
  final ScrollController _scroll = ScrollController();
  double _viewport = 0;

  String? _garment;
  CustomerSort _sort = CustomerSort.lastSaved;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialCustomerId;
    if (_selectedId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final i = _displayed().indexWhere((c) => c.id == _selectedId);
        if (i >= 0) _reveal(i);
      });
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _filterFocus.dispose();
    _tableFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Customer> _queryMatches() {
    final lib = widget.library;
    final q = _query.text.trim();
    if (q.isEmpty) return lib.customers;
    final ids = lib.search(q).map((c) => c.id).toSet();
    final lower = q.toLowerCase();
    return [
      for (final c in lib.customers)
        if (ids.contains(c.id) || c.notes.toLowerCase().contains(lower)) c,
    ];
  }

  List<Customer> _displayed() {
    var list = _queryMatches();
    if (_garment != null) {
      list = [
        for (final c in list)
          if (c.files.any((f) => f.garmentLabel == _garment)) c,
      ];
    }
    return sortCustomers(list, _sort);
  }

  void _reveal(int index) {
    if (!_scroll.hasClients) return;
    final top = index * kCustomerRowHeight;
    final bottom = top + kCustomerRowHeight;
    final pos = _scroll.position;
    double? target;
    if (top < pos.pixels) {
      target = top;
    } else if (bottom > pos.pixels + _viewport) {
      target = bottom - _viewport;
    }
    if (target != null) {
      _scroll.jumpTo(target.clamp(0.0, pos.maxScrollExtent));
    }
  }

  void _select(Customer c, {bool focus = true}) {
    setState(() => _selectedId = c.id);
    if (focus) _tableFocus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && !_filterFocus.hasFocus) {
      if (_selectedId != null) {
        setState(() => _selectedId = null);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (!_tableFocus.hasPrimaryFocus) return KeyEventResult.ignored;
    final list = _displayed();
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (list.isEmpty) return KeyEventResult.handled;
      final cur = list.indexWhere((c) => c.id == _selectedId);
      final next = cur < 0
          ? 0
          : (cur + (key == LogicalKeyboardKey.arrowDown ? 1 : -1)).clamp(
              0,
              list.length - 1,
            );
      setState(() => _selectedId = list[next].id);
      _reveal(next);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final c = list.where((c) => c.id == _selectedId).firstOrNull;
      if (c != null) {
        widget.onOpenFile(c.latest);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _toggleSort(CustomerSort asc, CustomerSort desc, CustomerSort first) {
    setState(() {
      _sort = _sort == first ? (first == asc ? desc : asc) : first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 1260;
    final pad = wide ? 32.0 : 24.0;

    return ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final lib = widget.library;
        final all = lib.customers;
        final matches = _queryMatches();
        final shown = _displayed();
        final selected = all.where((c) => c.id == _selectedId).firstOrNull;
        final unreadable = lib.unreadable;
        final hasFilter = _query.text.trim().isNotEmpty || _garment != null;

        int count(String? label) => label == null
            ? matches.length
            : matches
                  .where((c) => c.files.any((f) => f.garmentLabel == label))
                  .length;

        return Focus(
          onKeyEvent: _onKey,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pad, pad, pad, pad - 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                        customers: all.length,
                        files: lib.fileCount,
                        sort: _sort,
                        controller: _query,
                        focusNode: _filterFocus,
                        onChanged: () => setState(() {}),
                      ),
                      const SizedBox(height: Space.md),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _GarmentChip(
                                  label: 'All',
                                  count: count(null),
                                  selected: _garment == null,
                                  onTap: () => setState(() => _garment = null),
                                ),
                                for (final g in _garmentLabels)
                                  _GarmentChip(
                                    label: g,
                                    count: count(g),
                                    selected: _garment == g,
                                    onTap: () => setState(
                                      () => _garment = _garment == g ? null : g,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Space.md),
                          _SortMenu(
                            sort: _sort,
                            onSelected: (s) => setState(() => _sort = s),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.md),
                      if (unreadable.isNotEmpty) ...[
                        _UnreadableBanner(files: unreadable),
                        const SizedBox(height: Space.md),
                      ],
                      Expanded(
                        child: all.isEmpty
                            ? _EmptyState(
                                folder: lib.folder,
                                onChooseFolder: widget.onChooseFolder,
                              )
                            : shown.isEmpty
                            ? _NoResults(
                                query: _query.text.trim(),
                                garment: _garment,
                                onClear: () => setState(() {
                                  _query.clear();
                                  _garment = null;
                                }),
                              )
                            : Focus(
                                focusNode: _tableFocus,
                                child: ListenableBuilder(
                                  listenable: _tableFocus,
                                  builder: (context, _) => CustomerTable(
                                    customers: shown,
                                    selectedId: _selectedId,
                                    sort: _sort,
                                    focused: _tableFocus.hasFocus,
                                    controller: _scroll,
                                    compact: !wide,
                                    onViewport: (h) => _viewport = h,
                                    onSelect: _select,
                                    onOpen: (c) => widget.onOpenFile(c.latest),
                                    onSortName: () => _toggleSort(
                                      CustomerSort.nameAsc,
                                      CustomerSort.nameDesc,
                                      CustomerSort.nameAsc,
                                    ),
                                    onSortDate: () => _toggleSort(
                                      CustomerSort.oldest,
                                      CustomerSort.lastSaved,
                                      CustomerSort.lastSaved,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      if (hasFilter && shown.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.sm),
                          child: Text(
                            'Showing ${shown.length} of ${all.length}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (selected != null)
                CustomerDrawer(
                  key: const ValueKey('customer-drawer'),
                  customer: selected,
                  onOpenFile: widget.onOpenFile,
                  onNewGarment: widget.onNewGarment,
                  onRemeasure: widget.onRemeasure,
                  onClose: () => setState(() => _selectedId = null),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.customers,
    required this.files,
    required this.sort,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final int customers;
  final int files;
  final CustomerSort sort;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final order = switch (sort) {
      CustomerSort.lastSaved => 'newest first',
      CustomerSort.oldest => 'oldest first',
      CustomerSort.nameAsc => 'A to Z',
      CustomerSort.nameDesc => 'Z to A',
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Customers',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$customers ${customers == 1 ? 'customer' : 'customers'} · '
                '$files ${files == 1 ? 'file' : 'files'}, $order',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.md),
        SizedBox(
          width: 280,
          height: 36,
          child: TextField(
            key: const ValueKey('customer-filter'),
            controller: controller,
            focusNode: focusNode,
            onChanged: (_) => onChanged(),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Filter by name, phone or note',
              hintStyle: TextStyle(fontSize: 13, color: colors.textTertiary),
              prefixIcon: Icon(
                Icons.search,
                size: 18,
                color: colors.textTertiary,
              ),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear filter',
                      iconSize: 16,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        onChanged();
                      },
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
            ),
          ),
        ),
      ],
    );
  }
}

class _GarmentChip extends StatelessWidget {
  const _GarmentChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Semantics(
      button: true,
      toggled: selected,
      label: '$label, $count customers',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('chip-$label'),
          borderRadius: BorderRadius.circular(Corners.sm),
          onTap: onTap,
          focusColor: colors.primaryInk.withValues(alpha: 0.18),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Corners.sm),
              border: Border.all(
                color: selected ? colors.accent : colors.controlBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(Icons.check, size: 14, color: colors.accent),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.textPrimary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: StudioText.num(12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.sort, required this.onSelected});

  final CustomerSort sort;
  final ValueChanged<CustomerSort> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return PopupMenuButton<CustomerSort>(
      key: const ValueKey('sort-menu'),
      tooltip: 'Sort customers',
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final s in CustomerSort.values)
          PopupMenuItem(
            value: s,
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: s == sort
                      ? Icon(Icons.check, size: 16, color: colors.accent)
                      : null,
                ),
                Text(s.menuLabel, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Corners.sm),
          border: Border.all(color: colors.controlBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sort',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(width: 8),
            Text(
              sort.menuLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 16, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _UnreadableBanner extends StatefulWidget {
  const _UnreadableBanner({required this.files});

  final List<LibraryFile> files;

  @override
  State<_UnreadableBanner> createState() => _UnreadableBannerState();
}

class _UnreadableBannerState extends State<_UnreadableBanner> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final n = widget.files.length;
    return Container(
      key: const ValueKey('unreadable-banner'),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.error.withValues(alpha: 0.12),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(Corners.md),
        border: Border.all(color: colors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(Corners.md),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 18, color: colors.error),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$n ${n == 1 ? 'file' : 'files'} could not be opened',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.error,
                      ),
                    ),
                  ),
                  Text(
                    _open ? 'Hide' : 'Show',
                    style: TextStyle(fontSize: 12.5, color: colors.error),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: colors.error,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(40, 0, 12, 10),
                children: [
                  for (final f in widget.files)
                    Tooltip(
                      message: f.path,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: f.fileName,
                                style: StudioText.num(
                                  12.5,
                                  color: colors.textPrimary,
                                ),
                              ),
                              TextSpan(
                                text: '  ${f.error ?? 'Could not be read'}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: colors.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.folder, required this.onChooseFolder});

  final String folder;
  final VoidCallback onChooseFolder;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline, size: 36, color: colors.textTertiary),
            const SizedBox(height: Space.md),
            Text(
              'No customers yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: Space.sm),
            Text(
              'Customers appear here after you save a measurement. '
              'Looking in $folder',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(height: Space.md),
            OutlinedButton(
              onPressed: onChooseFolder,
              child: const Text('Choose data folder'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({
    required this.query,
    required this.garment,
    required this.onClear,
  });

  final String query;
  final String? garment;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = StudioColors.of(context);
    final text = query.isNotEmpty
        ? "No customers match '$query'"
        : 'No customers have a ${garment?.toLowerCase()} file';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off, size: 32, color: colors.textTertiary),
          const SizedBox(height: Space.md),
          Text(
            text,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(
            'Try a different name, or the last digits of the phone number.',
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
          const SizedBox(height: Space.md),
          OutlinedButton(onPressed: onClear, child: const Text('Clear filter')),
        ],
      ),
    );
  }
}
