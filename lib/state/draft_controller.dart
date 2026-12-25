import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/domain/panel_input_ops.dart';
import 'package:vesteera_desktop/domain/piece_transform.dart';
import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/state/machine_settings.dart';
import 'package:vesteera_desktop/render/table_view.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/src/rust/table.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';

/// The drafting document: the panels being edited, which one is selected, and
/// which layers are shown.
///
/// Every geometry change goes back through the engine, so the panels held here
/// always match what will be exported.
class DraftController extends ChangeNotifier {
  DraftController(
    this._engine, {
    List<PanelInput>? panels,
    MachineSettings? settings,
  }) : settings = settings ?? MachineSettings() {
    // A new bed size changes whether panels fit, so listeners must refresh.
    this.settings.addListener(_onSettingsChanged);
    _inputs = (panels == null || panels.isEmpty)
        ? defaultPanels()
        : List<PanelInput>.of(panels);
    _selectedIndex = _inputs.isEmpty ? null : 0;
    _rebuild();
  }

  final PatternEngine _engine;

  /// The laser bed this document is checked against.
  final MachineSettings settings;

  MachineProfile get machine => settings.machine;

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  /// A new table size changes where every piece goes, so lay them out again.
  void _onSettingsChanged() {
    _layoutFrozen = false;
    _rebuild();
  }

  late List<PanelInput> _inputs;
  late List<Panel2D> _panels;
  late TableLayout _layout;
  JobOptions _jobOptions = defaultJobOptions;
  late List<ResolvedPanel> _resolved;
  int? _selectedIndex;
  int _selectedCopy = 0;
  int? _selectedVertex;
  LayerVisibility _layers = LayerVisibility.all;

  /// While a vertex is being dragged the sheet layout stays put, so the
  /// handle remains under the pointer even as the panel bounds change.
  bool _layoutFrozen = false;

  /// Undo history. Each entry is the document as it stood before an edit.
  final List<_Snapshot> _undoStack = [];
  final List<_Snapshot> _redoStack = [];
  static const int _maxHistory = 100;

  /// While an edit group is open (a slider drag or a vertex drag) the whole
  /// gesture is one undo step, recorded on its first real change.
  bool _grouping = false;
  _Snapshot? _groupSnapshot;

  /// A front/back bodice block to start from, drawn in millimetres.
  static List<PanelInput> defaultPanels() => [
    blankPanel(name: 'Front bodice', xOffset: 0, width: 420, height: 600),
    blankPanel(name: 'Back bodice', xOffset: 520, width: 420, height: 620),
  ];

  /// A rectangular panel with a grainline and one notch.
  static PanelInput blankPanel({
    required String name,
    required double xOffset,
    double width = 400,
    double height = 600,
    double seamAllowanceMm = 10,
    int cutCount = 1,
    bool mirror = false,
  }) {
    final stitchLine = [
      Point2(x: xOffset, y: 0),
      Point2(x: xOffset + width, y: 0),
      Point2(x: xOffset + width, y: height),
      Point2(x: xOffset, y: height),
    ];
    return PanelInput(
      id: 'panel-${name.toLowerCase().replaceAll(' ', '-')}',
      name: name,
      stitchLine: stitchLine,
      seamAllowanceMm: seamAllowanceMm,
      notches: const [],
      grainline: GrainLine(
        start: Point2(x: xOffset + width / 2, y: 40),
        end: Point2(x: xOffset + width / 2, y: height - 40),
      ),
      foldLine: null,
      label: null,
      cutCount: cutCount,
      mirror: mirror,
    );
  }

  List<PanelInput> get inputs => List.unmodifiable(_inputs);
  List<Panel2D> get panels => List.unmodifiable(_panels);

  /// Every physical piece, ready to paint: one per copy, and a left and a
  /// right for each mirrored panel.
  List<ResolvedPanel> get resolved => List.unmodifiable(_resolved);

  /// How the pieces sit on the cutting table.
  TableLayout get layout => _layout;

  /// The table as the canvas shows it: its pages stacked top to bottom.
  TableView get tableView => TableView(
    widthMm: _layout.widthMm,
    heightMm: _layout.heightMm,
    pageCount: _layout.sheetCount,
  );

  /// How many pages of the cutting table the pieces need. The tailor cuts page
  /// 1, then feeds page 2.
  int get pageCount => _layout.sheetCount;

  /// Pieces on [page] (from 0).
  Iterable<ResolvedPanel> piecesOnPage(int page) =>
      _resolved.where((piece) => piece.page == page);

  /// Panels with at least one piece too big for the table, by panel index.
  Set<int> get oversizePanels => {
    for (final piece in _layout.pieces)
      if (!piece.fits) piece.panelIndex,
  };

  /// What goes into the laser job besides the outer contour.
  JobOptions get jobOptions => _jobOptions;

  set jobOptions(JobOptions value) {
    if (value == _jobOptions) {
      return;
    }
    _jobOptions = value;
    notifyListeners();
  }

  int? get selectedIndex => _selectedIndex;

  /// The copy of the selected panel that shows handles; 0 when it is gone.
  int get selectedCopy {
    final index = _selectedIndex;
    if (index == null || _selectedCopy == 0) {
      return 0;
    }
    final exists = resolved.any(
      (p) => p.panelIndex == index && p.copyIndex == _selectedCopy,
    );
    return exists ? _selectedCopy : 0;
  }

  int? get selectedVertex => _selectedVertex;
  LayerVisibility get layers => _layers;
  bool get hasPanels => _panels.isNotEmpty;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  Panel2D? get selectedPanel {
    final index = _selectedIndex;
    if (index == null || index < 0 || index >= _panels.length) {
      return null;
    }
    return _panels[index];
  }

  PanelInput? get selectedInput {
    final index = _selectedIndex;
    if (index == null || index < 0 || index >= _inputs.length) {
      return null;
    }
    return _inputs[index];
  }

  void select(int? index, {int copy = 0}) {
    if (index != null && (index < 0 || index >= _inputs.length)) {
      return;
    }
    if (_selectedIndex == index && _selectedCopy == copy) {
      return;
    }
    _selectedIndex = index;
    _selectedCopy = copy;
    _selectedVertex = null;
    notifyListeners();
  }

  void selectVertex(int? vertexIndex) {
    final input = selectedInput;
    if (vertexIndex != null &&
        (input == null ||
            vertexIndex < 0 ||
            vertexIndex >= input.stitchLine.length)) {
      return;
    }
    if (_selectedVertex == vertexIndex) {
      return;
    }
    _selectedVertex = vertexIndex;
    notifyListeners();
  }

  /// Replace the whole document, used after generating from measurements.
  void replacePanels(List<PanelInput> panels) {
    _inputs = List<PanelInput>.of(panels);
    _selectedIndex = _inputs.isEmpty ? null : 0;
    _selectedVertex = null;
    _layoutFrozen = false;
    _undoStack.clear();
    _redoStack.clear();
    _rebuild();
  }

  /// Replace the selected panel's input, then rebuild it through the engine.
  void updateSelected(PanelInput Function(PanelInput current) change) {
    final index = _selectedIndex;
    if (index == null) {
      return;
    }
    _recordHistory();
    _inputs[index] = change(_inputs[index]);
    _rebuild();
  }

  void setSeamAllowance(double millimetres) {
    final clamped = millimetres.clamp(0.0, 50.0);
    updateSelected((current) => current.copyWith(seamAllowanceMm: clamped));
  }

  void rename(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    updateSelected((current) => current.copyWith(name: trimmed));
  }

  void setCutCount(int count) {
    final clamped = count.clamp(1, 99);
    updateSelected((current) => current.copyWith(cutCount: clamped));
  }

  void setMirror(bool mirror) {
    updateSelected((current) => current.copyWith(mirror: mirror));
  }

  void addPanel() {
    _recordHistory();
    final index = _inputs.length;
    _inputs.add(blankPanel(name: 'Panel ${index + 1}', xOffset: 0));
    _selectedIndex = _inputs.length - 1;
    _selectedVertex = null;
    _rebuild();
  }

  /// Start one undoable gesture, such as dragging a slider.
  void beginEditGroup() {
    _grouping = true;
    _groupSnapshot = _snapshot();
  }

  /// Close the gesture opened by [beginEditGroup].
  void endEditGroup() {
    _grouping = false;
    _groupSnapshot = null;
  }

  /// Keep the current sheet placement until [endGeometryEdit].
  void beginGeometryEdit() {
    _layoutFrozen = true;
    beginEditGroup();
  }

  /// Recompute the sheet layout after a drag finishes.
  void endGeometryEdit() {
    endEditGroup();
    if (!_layoutFrozen) {
      return;
    }
    _layoutFrozen = false;
    _layout = _computeLayout();
    _resolved = _resolve(_panels, _layout);
    notifyListeners();
  }

  TableLayout _computeLayout() => _engine.tableLayout(
    _panels,
    tableWidthMm: machine.bedWidthMm,
    tableHeightMm: machine.bedHeightMm,
  );

  /// Move one stitch-line vertex of the selected panel, in panel millimetres.
  void moveSelectedVertex(int vertexIndex, Point2 point) {
    final current = selectedInput;
    if (current == null) {
      return;
    }
    if (vertexIndex < 0 || vertexIndex >= current.stitchLine.length) {
      return;
    }
    if (current.stitchLine[vertexIndex] == point) {
      return;
    }
    _selectedVertex = vertexIndex;
    updateSelected((input) => input.withVertex(vertexIndex, point));
  }

  /// Set the selected vertex from typed millimetre coordinates.
  void setSelectedVertex({double? x, double? y}) {
    final input = selectedInput;
    final vertexIndex = _selectedVertex;
    if (input == null || vertexIndex == null) {
      return;
    }
    final current = input.stitchLine[vertexIndex];
    moveSelectedVertex(
      vertexIndex,
      Point2(x: x ?? current.x, y: y ?? current.y),
    );
  }

  /// Move the selected vertex by a small step, in panel millimetres.
  void nudgeSelectedVertex(double dx, double dy) {
    final input = selectedInput;
    final vertexIndex = _selectedVertex;
    if (input == null ||
        vertexIndex == null ||
        vertexIndex >= input.stitchLine.length) {
      return;
    }
    final current = input.stitchLine[vertexIndex];
    moveSelectedVertex(
      vertexIndex,
      Point2(x: current.x + dx, y: current.y + dy),
    );
  }

  void removeSelected() {
    final index = _selectedIndex;
    if (index == null) {
      return;
    }
    _recordHistory();
    _selectedVertex = null;
    _inputs.removeAt(index);
    if (_inputs.isEmpty) {
      _selectedIndex = null;
    } else {
      _selectedIndex = index.clamp(0, _inputs.length - 1);
    }
    _rebuild();
  }

  void toggleLayer(PatternLayer layer) {
    _layers = _layers.toggle(layer);
    notifyListeners();
  }

  String exportSvg() => _engine.exportSvg(
    _panels,
    tableWidthMm: machine.bedWidthMm,
    tableHeightMm: machine.bedHeightMm,
  );

  String exportDxf() => _engine.exportDxf(
    _panels,
    tableWidthMm: machine.bedWidthMm,
    tableHeightMm: machine.bedHeightMm,
  );

  /// The laser job for one page of the cutting table (from 0).
  ToolpathPlan planPage(
    int page, {
    MaterialProfile material = defaultMaterial,
  }) => _engine.planPage(
    _panels,
    page: page,
    machine: machine,
    material: material,
    options: _jobOptions,
  );

  /// The G-code for one page of the cutting table (from 0).
  String buildPageGcode(
    int page, {
    MaterialProfile material = defaultMaterial,
  }) => _engine.buildPageGcode(
    _panels,
    page: page,
    machine: machine,
    material: material,
    options: _jobOptions,
  );

  /// Step back one edit. Does nothing when there is nothing to undo.
  void undo() {
    if (_undoStack.isEmpty) {
      return;
    }
    _redoStack.add(_snapshot());
    _restore(_undoStack.removeLast());
  }

  /// Re-apply the edit most recently undone.
  void redo() {
    if (_redoStack.isEmpty) {
      return;
    }
    _undoStack.add(_snapshot());
    _restore(_redoStack.removeLast());
  }

  _Snapshot _snapshot() =>
      _Snapshot(List<PanelInput>.of(_inputs), _selectedIndex);

  void _recordHistory() {
    if (_grouping) {
      final pending = _groupSnapshot;
      if (pending == null) {
        return;
      }
      _groupSnapshot = null;
      _push(pending);
      return;
    }
    _push(_snapshot());
  }

  void _push(_Snapshot snapshot) {
    _undoStack.add(snapshot);
    if (_undoStack.length > _maxHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _restore(_Snapshot snapshot) {
    _inputs = List<PanelInput>.of(snapshot.inputs);
    _selectedIndex = snapshot.selectedIndex == null || _inputs.isEmpty
        ? null
        : snapshot.selectedIndex!.clamp(0, _inputs.length - 1);
    _selectedVertex = null;
    _layoutFrozen = false;
    _grouping = false;
    _groupSnapshot = null;
    _rebuild();
  }

  void _rebuild() {
    _panels = _inputs.map(_engine.buildPanel).toList(growable: false);
    if (!_layoutFrozen) {
      _layout = _computeLayout();
    }
    _resolved = _resolve(_panels, _layout);
    notifyListeners();
  }

  /// One [ResolvedPanel] per physical piece.
  ///
  /// While a handle is being dragged the layout is held still, so each piece is
  /// re-placed with its old position and turn rather than packed again; the
  /// handle then stays under the pointer.
  List<ResolvedPanel> _resolve(List<Panel2D> panels, TableLayout layout) {
    final view = TableView(
      widthMm: layout.widthMm,
      heightMm: layout.heightMm,
      pageCount: layout.sheetCount,
    );

    return [
      for (final piece in layout.pieces)
        if (piece.panelIndex < panels.length)
          _resolvePiece(
            _layoutFrozen
                ? placePanel(panels[piece.panelIndex], piece)
                : piece.panel,
            piece,
            view,
          ),
    ];
  }

  ResolvedPanel _resolvePiece(
    Panel2D panel,
    PlacedPiece piece,
    TableView view,
  ) {
    return ResolvedPanel(
      panel: panel,
      notchPoints: _engine.notchPoints(panel),
      label: _engine.panelLabel(panel),
      placement: Placement(
        offsetX: 0,
        offsetY: view.topOf(piece.sheet),
        bounds: piece.bounds,
      ),
      panelIndex: piece.panelIndex,
      copyIndex: piece.copyIndex,
      copyTotal: piece.copyTotal,
      page: piece.sheet,
      fits: piece.fits,
      piece: piece,
    );
  }
}

/// The document as it stood before an edit: what undo and redo swap back in.
class _Snapshot {
  const _Snapshot(this.inputs, this.selectedIndex);

  final List<PanelInput> inputs;
  final int? selectedIndex;
}
