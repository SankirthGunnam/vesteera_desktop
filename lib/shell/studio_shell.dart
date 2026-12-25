import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vesteera_desktop/screens/customers_screen.dart';
import 'package:vesteera_desktop/screens/garments_screen.dart';
import 'package:vesteera_desktop/screens/home_screen.dart';
import 'package:vesteera_desktop/screens/settings_screen.dart';
import 'package:vesteera_desktop/screens/table_screen.dart';
import 'package:vesteera_desktop/shell/app_flow.dart';
import 'package:vesteera_desktop/shell/format.dart';
import 'package:vesteera_desktop/shell/global_search.dart';
import 'package:vesteera_desktop/shell/studio_rail.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/studio/contract.dart';
import 'package:vesteera_desktop/theme/vesteera_theme.dart';

/// The studio: left rail, top bar with search and the two main actions, and the
/// section being worked in. Needs a [Navigator] above it.
class StudioShell extends StatefulWidget {
  const StudioShell({
    super.key,
    required this.flow,
    required this.library,
    required this.studio,
    required this.machine,
    this.initialSection = StudioSection.home,
  });

  final AppFlow flow;
  final CustomerLibrary library;
  final StudioSettings studio;
  final MachineSettings machine;
  final StudioSection initialSection;

  @override
  State<StudioShell> createState() => _StudioShellState();
}

class _StudioShellState extends State<StudioShell> {
  late StudioSection _section = widget.initialSection;

  /// Bumped to rebuild a section with new initial arguments.
  int _nonce = 0;
  String? _customerId;
  String _settingsPage = 'studio';

  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searchOpen = false;
  bool _pickMode = false;
  int _highlighted = 0;

  @override
  void initState() {
    super.initState();
    widget.flow.hub.recent.addListener(_onRecentChanged);
    _searchFocus.addListener(_onSearchFocus);
  }

  @override
  void dispose() {
    widget.flow.hub.recent.removeListener(_onRecentChanged);
    _searchFocus.removeListener(_onSearchFocus);
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onRecentChanged() => unawaited(widget.library.refresh());

  void _onSearchFocus() {
    if (_searchFocus.hasFocus && !_searchOpen) {
      setState(() => _searchOpen = true);
    }
  }

  void _go(StudioSection section, {String? settingsPage}) {
    setState(() {
      _section = section;
      if (section != StudioSection.customers) _customerId = null;
      if (settingsPage != null) {
        _settingsPage = settingsPage;
        _nonce++;
      }
    });
  }

  // --- search -------------------------------------------------------------

  void _openSearch({bool pick = false}) {
    setState(() {
      _searchOpen = true;
      _pickMode = pick;
      _highlighted = 0;
    });
    _searchFocus.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  void _closeSearch() {
    if (!_searchOpen && _searchController.text.isEmpty) return;
    setState(() {
      _searchOpen = false;
      _pickMode = false;
      _highlighted = 0;
      _searchController.clear();
    });
    _searchFocus.unfocus();
  }

  List<Customer> get _results =>
      searchResults(widget.library, _searchController.text);

  void _pickResult(Customer customer) {
    final pick = _pickMode;
    _closeSearch();
    if (pick) {
      unawaited(
        widget.flow.newGarmentFor(
          context,
          customer,
          onShowInCustomers: () => _go(StudioSection.customers),
        ),
      );
    } else {
      setState(() {
        _section = StudioSection.customers;
        _customerId = customer.id;
        _nonce++;
      });
    }
  }

  KeyEventResult _onSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _closeSearch();
      return KeyEventResult.handled;
    }
    if (!_searchOpen) return KeyEventResult.ignored;
    final results = _results;
    if (key == LogicalKeyboardKey.arrowDown && results.isNotEmpty) {
      setState(() => _highlighted = (_highlighted + 1) % results.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp && results.isNotEmpty) {
      setState(
        () =>
            _highlighted = (_highlighted - 1 + results.length) % results.length,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (results.isNotEmpty) {
        _pickResult(results[_highlighted.clamp(0, results.length - 1)]);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // --- actions ------------------------------------------------------------

  void _newMeasurement() => unawaited(widget.flow.newMeasurement(context));
  void _openFile() => unawaited(widget.flow.openFile(context));

  void _openLibraryFile(LibraryFile file) => unawaited(
    widget.flow.openLibraryFile(
      context,
      file,
      onShowInCustomers: () => _go(StudioSection.customers),
    ),
  );

  Map<ShortcutActivator, VoidCallback> get _bindings {
    final map = <ShortcutActivator, VoidCallback>{};
    void both(LogicalKeyboardKey key, VoidCallback action) {
      map[SingleActivator(key, meta: true)] = action;
      map[SingleActivator(key, control: true)] = action;
    }

    both(LogicalKeyboardKey.digit1, () => _go(StudioSection.home));
    both(LogicalKeyboardKey.digit2, () => _go(StudioSection.customers));
    both(LogicalKeyboardKey.digit3, () => _go(StudioSection.garments));
    both(LogicalKeyboardKey.digit4, () => _go(StudioSection.table));
    both(LogicalKeyboardKey.comma, () => _go(StudioSection.settings));
    both(LogicalKeyboardKey.keyK, _openSearch);
    both(LogicalKeyboardKey.keyN, _newMeasurement);
    both(LogicalKeyboardKey.keyO, _openFile);
    return map;
  }

  // --- build --------------------------------------------------------------

  Widget _content() {
    final flow = widget.flow;
    void showInCustomers() => _go(StudioSection.customers);
    return switch (_section) {
      StudioSection.home => HomeScreen(
        library: widget.library,
        studio: widget.studio,
        machine: widget.machine,
        onStartGarment: (g) => unawaited(flow.startGarment(context, g)),
        onStartFromCustomer: () => _openSearch(pick: true),
        onOpenFile: _openLibraryFile,
        onAllCustomers: () => _go(StudioSection.customers),
        onOpenTable: () => _go(StudioSection.table),
        onOpenSettings: () => _go(StudioSection.settings),
      ),
      StudioSection.customers => CustomersScreen(
        key: ValueKey('customers-$_nonce'),
        library: widget.library,
        onOpenFile: _openLibraryFile,
        onNewGarment: (c) => unawaited(
          flow.newGarmentFor(context, c, onShowInCustomers: showInCustomers),
        ),
        onRemeasure: (c) => unawaited(
          flow.remeasure(context, c, onShowInCustomers: showInCustomers),
        ),
        onChooseFolder: () => _go(StudioSection.settings, settingsPage: 'data'),
        initialCustomerId: _customerId,
      ),
      StudioSection.garments => GarmentsScreen(
        onStartGarment: (g) => unawaited(flow.startGarment(context, g)),
        onStartWithStyle: (g, style) =>
            unawaited(flow.startGarment(context, g, style: style)),
        shapes: flow.shapes,
        onOpenShape: (shape) => unawaited(flow.openShape(context, shape)),
      ),
      StudioSection.table => TableScreen(
        machine: widget.machine,
        onOpenLaserSettings: () =>
            _go(StudioSection.settings, settingsPage: 'laser'),
      ),
      StudioSection.settings => SettingsScreen(
        key: ValueKey('settings-$_nonce'),
        studio: widget.studio,
        library: widget.library,
        machine: widget.machine,
        initialPage: _settingsPage,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: _bindings,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: VesteeraDarkPalette.background,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final collapsed = constraints.maxWidth < railCollapseBelow;
              final pad = collapsed ? 24.0 : 32.0;
              return Row(
                children: [
                  StudioRail(
                    section: _section,
                    onSelect: _go,
                    collapsed: collapsed,
                    studio: widget.studio,
                    library: widget.library,
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        Column(
                          children: [
                            _TopBar(
                              padding: pad,
                              controller: _searchController,
                              focusNode: _searchFocus,
                              pickMode: _pickMode,
                              onKey: _onSearchKey,
                              onChanged: (_) =>
                                  setState(() => _highlighted = 0),
                              onTapField: () {
                                if (!_searchOpen) _openSearch();
                              },
                              onTapOutside: _closeSearch,
                              onOpenFile: _openFile,
                              onNew: _newMeasurement,
                            ),
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 120),
                                child: KeyedSubtree(
                                  key: ValueKey('$_section-$_nonce'),
                                  child: _content(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_searchOpen)
                          Positioned(
                            left: pad,
                            top: 50,
                            width: 440,
                            child: TextFieldTapRegion(
                              child: ListenableBuilder(
                                listenable: widget.library,
                                builder: (context, _) {
                                  final results = _results;
                                  return SearchPanel(
                                    query: _searchController.text,
                                    results: results,
                                    highlighted: results.isEmpty
                                        ? 0
                                        : _highlighted.clamp(
                                            0,
                                            results.length - 1,
                                          ),
                                    pickMode: _pickMode,
                                    onPick: _pickResult,
                                    onHover: (i) =>
                                        setState(() => _highlighted = i),
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.padding,
    required this.controller,
    required this.focusNode,
    required this.pickMode,
    required this.onKey,
    required this.onChanged,
    required this.onTapField,
    required this.onTapOutside,
    required this.onOpenFile,
    required this.onNew,
  });

  final double padding;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool pickMode;
  final FocusOnKeyEventCallback onKey;
  final ValueChanged<String> onChanged;
  final VoidCallback onTapField;
  final VoidCallback onTapOutside;
  final VoidCallback onOpenFile;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final hintStyle = const TextStyle(
      fontSize: 13,
      color: VesteeraDarkPalette.textTertiary,
    );
    return Container(
      height: 56,
      padding: EdgeInsets.symmetric(horizontal: padding),
      decoration: const BoxDecoration(
        color: VesteeraDarkPalette.surface,
        border: Border(bottom: BorderSide(color: VesteeraDarkPalette.border)),
      ),
      child: Row(
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AnimatedBuilder(
                animation: focusNode,
                builder: (context, child) => Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: VesteeraDarkPalette.background,
                    borderRadius: BorderRadius.circular(Corners.sm),
                    border: Border.all(
                      color: focusNode.hasFocus
                          ? VesteeraPalette.primaryInk
                          : VesteeraDarkPalette.controlBorder,
                      width: focusNode.hasFocus ? 2 : 1,
                    ),
                  ),
                  child: child,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search,
                      size: 18,
                      color: VesteeraDarkPalette.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Focus(
                        canRequestFocus: false,
                        skipTraversal: true,
                        onKeyEvent: onKey,
                        child: TextField(
                          key: const ValueKey('global-search'),
                          controller: controller,
                          focusNode: focusNode,
                          onChanged: onChanged,
                          onTap: onTapField,
                          onTapOutside: (_) => onTapOutside(),
                          style: const TextStyle(
                            fontSize: 13,
                            color: VesteeraDarkPalette.textPrimary,
                          ),
                          decoration: InputDecoration.collapsed(
                            hintText: pickMode
                                ? 'Pick a customer by name or phone…'
                                : 'Search customers by name or phone…',
                            hintStyle: hintStyle,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      '${modifierLabel}K',
                      style: StudioText.num(
                        11,
                        color: VesteeraDarkPalette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          OutlinedButton.icon(
            key: const ValueKey('open-file'),
            onPressed: onOpenFile,
            icon: const Icon(Icons.folder_open_outlined, size: 18),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Open file...'),
                const SizedBox(width: 8),
                Text(
                  '${modifierLabel}O',
                  style: StudioText.num(
                    11,
                    color: VesteeraDarkPalette.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            key: const ValueKey('new-measurement'),
            onPressed: onNew,
            icon: const Icon(Icons.add, size: 18),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('New measurement'),
                const SizedBox(width: 8),
                Text(
                  '${modifierLabel}N',
                  style: StudioText.num(11, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
