import 'package:flutter/foundation.dart';
import 'package:vesteera_desktop/domain/panel_input_ops.dart';
import 'package:vesteera_desktop/domain/resolved_panel.dart';
import 'package:vesteera_desktop/engine/pattern_engine.dart';
import 'package:vesteera_desktop/render/hit_testing.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';
import 'package:vesteera_desktop/state/layer_visibility.dart';

/// The drafting document: the panels being edited, which one is selected, and
/// which layers are shown.
///
/// Every geometry change goes back through the engine, so the panels held here
/// always match what will be exported.
class DraftController extends ChangeNotifier {
  DraftController(this._engine, {List<PanelInput>? panels}) {
    _inputs = (panels == null || panels.isEmpty)
        ? defaultPanels()
        : List<PanelInput>.of(panels);
    _selectedIndex = _inputs.isEmpty ? null : 0;
    _rebuild();
  }

  final PatternEngine _engine;

  late List<PanelInput> _inputs;
  late List<Panel2D> _panels;
  late SheetLayout _layout;
  late List<ResolvedPanel> _resolved;
  int? _selectedIndex;
  int? _selectedVertex;
  LayerVisibility _layers = LayerVisibility.all;

  /// While a vertex is being dragged the sheet layout stays put, so the
  /// handle remains under the pointer even as the panel bounds change.
  bool _layoutFrozen = false;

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

  /// Panels with their notch positions and labels resolved for painting.
  List<ResolvedPanel> get resolved => List.unmodifiable(_resolved);
  SheetLayout get layout => _layout;
  int? get selectedIndex => _selectedIndex;
  int? get selectedVertex => _selectedVertex;
  LayerVisibility get layers => _layers;
  bool get hasPanels => _panels.isNotEmpty;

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

  void select(int? index) {
    if (index != null && (index < 0 || index >= _inputs.length)) {
      return;
    }
    if (_selectedIndex == index) {
      return;
    }
    _selectedIndex = index;
    _selectedVertex = null;
    notifyListeners();
  }

  void selectVertex(int? vertexIndex) {
    final input = selectedInput;
    if (vertexIndex != null &&
        (input == null || vertexIndex < 0 || vertexIndex >= input.stitchLine.length)) {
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
    _rebuild();
  }

  /// Replace the selected panel's input, then rebuild it through the engine.
  void updateSelected(PanelInput Function(PanelInput current) change) {
    final index = _selectedIndex;
    if (index == null) {
      return;
    }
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
    final index = _inputs.length;
    _inputs.add(
      blankPanel(
        name: 'Panel ${index + 1}',
        xOffset: 0,
      ),
    );
    _selectedIndex = _inputs.length - 1;
    _rebuild();
  }

  /// Keep the current sheet placement until [endGeometryEdit].
  void beginGeometryEdit() {
    _layoutFrozen = true;
  }

  /// Recompute the sheet layout after a drag finishes.
  void endGeometryEdit() {
    if (!_layoutFrozen) {
      return;
    }
    _layoutFrozen = false;
    _layout = _engine.layoutPanels(_panels);
    _resolved = _resolve(_panels, _layout);
    notifyListeners();
  }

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

  void removeSelected() {
    final index = _selectedIndex;
    if (index == null) {
      return;
    }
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

  String exportSvg() => _engine.exportSvg(_panels);

  String exportDxf() => _engine.exportDxf(_panels);

  /// Laser plan for the selected panel, or null when nothing is selected.
  ToolpathPlan? planSelectedGcode({
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  }) {
    final panel = selectedPanel;
    if (panel == null) {
      return null;
    }
    return _engine.planGcode(panel, machine: machine, material: material);
  }

  String? buildSelectedGcode({
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  }) {
    final panel = selectedPanel;
    if (panel == null) {
      return null;
    }
    return _engine.buildGcode(panel, machine: machine, material: material);
  }

  void _rebuild() {
    _panels = _inputs.map(_engine.buildPanel).toList(growable: false);
    if (!_layoutFrozen) {
      _layout = _engine.layoutPanels(_panels);
    }
    _resolved = _resolve(_panels, _layout);
    notifyListeners();
  }

  List<ResolvedPanel> _resolve(List<Panel2D> panels, SheetLayout layout) {
    return [
      for (var i = 0; i < panels.length; i++)
        ResolvedPanel(
          panel: panels[i],
          notchPoints: _engine.notchPoints(panels[i]),
          label: _engine.panelLabel(panels[i]),
          placement: i < layout.placements.length
              ? layout.placements[i]
              : fallbackPlacement(),
        ),
    ];
  }
}