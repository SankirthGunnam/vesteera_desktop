import 'package:vesteera_desktop/src/rust/api/drafting.dart' as drafting;
import 'package:vesteera_desktop/src/rust/api/pattern.dart' as rust;
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/frb_generated.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/layout.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// The drafting operations the studio needs.
///
/// The studio depends on this interface rather than the generated bindings
/// directly, so screens can be built and tested without loading the Rust
/// library.
abstract interface class PatternEngine {
  Panel2D buildPanel(PanelInput input);

  SheetLayout layoutPanels(List<Panel2D> panels);

  String exportSvg(List<Panel2D> panels);

  String exportDxf(List<Panel2D> panels);

  /// Notch positions resolved onto the stitch line.
  List<Point2> notchPoints(Panel2D panel);

  /// The cut-room label written on the sheet.
  String panelLabel(Panel2D panel);

  ToolpathPlan planGcode(
    Panel2D panel, {
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  });

  String buildGcode(
    Panel2D panel, {
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  });

  /// Starting measurements for [garment], in millimetres.
  DraftRequest sampleDraftRequest(GarmentKind garment);

  /// Draft stitch-line panels from the measurement form.
  List<PanelInput> generateGarment(DraftRequest request);
}

/// Laser defaults matching the Vesteera server's GRBL profile.
const MachineProfile defaultMachine = MachineProfile(
  bedWidthMm: 300,
  bedHeightMm: 200,
  originCorner: 'bottom_left',
  pwmMax: 1000,
);

const MaterialProfile defaultMaterial = MaterialProfile(
  kerfMm: 0.15,
  feedCutMmMin: 1200,
  feedScoreMmMin: 2000,
  powerCut: 800,
  powerScore: 200,
);

/// Loads the Rust library. Call once, before the first panel is built.
Future<void> initializePatternEngine() => RustLib.init();

/// Production engine: every call crosses into Rust.
class RustPatternEngine implements PatternEngine {
  const RustPatternEngine();

  @override
  Panel2D buildPanel(PanelInput input) => rust.buildPanel(input: input);

  @override
  SheetLayout layoutPanels(List<Panel2D> panels) => rust.sheetLayout(panels: panels);

  @override
  String exportSvg(List<Panel2D> panels) => rust.exportSvg(panels: panels);

  @override
  String exportDxf(List<Panel2D> panels) => rust.exportDxf(panels: panels);

  @override
  List<Point2> notchPoints(Panel2D panel) => rust.notchPoints(panel: panel);

  @override
  String panelLabel(Panel2D panel) => rust.panelLabel(panel: panel);

  @override
  ToolpathPlan planGcode(
    Panel2D panel, {
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  }) => rust.planToolpaths(panel: panel, machine: machine, material: material);

  @override
  String buildGcode(
    Panel2D panel, {
    MachineProfile machine = defaultMachine,
    MaterialProfile material = defaultMaterial,
  }) => rust.generateGcode(panel: panel, machine: machine, material: material);

  @override
  DraftRequest sampleDraftRequest(GarmentKind garment) =>
      drafting.sampleDraftRequest(garment: garment);

  @override
  List<PanelInput> generateGarment(DraftRequest request) =>
      drafting.generateGarment(request: request);
}