import 'package:vesteera_desktop/src/rust/api/drafting.dart' as drafting;
import 'package:vesteera_desktop/src/rust/api/pattern.dart' as rust;
import 'package:vesteera_desktop/src/rust/drafting.dart';
import 'package:vesteera_desktop/src/rust/frb_generated.dart';
import 'package:vesteera_desktop/src/rust/geometry.dart';
import 'package:vesteera_desktop/src/rust/gcode.dart';
import 'package:vesteera_desktop/src/rust/table.dart';
import 'package:vesteera_desktop/src/rust/panel.dart';

/// The drafting operations the studio needs.
///
/// The studio depends on this interface rather than the generated bindings
/// directly, so screens can be built and tested without loading the Rust
/// library.
abstract interface class PatternEngine {
  Panel2D buildPanel(PanelInput input);

  /// Every piece of every panel, placed on cutting tables of the given size.
  ///
  /// Each copy, and each side of a mirrored pair, is its own piece. What does
  /// not fit one page continues on the next.
  TableLayout tableLayout(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  });

  String exportSvg(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  });

  String exportDxf(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  });

  /// Notch positions resolved onto the stitch line.
  List<Point2> notchPoints(Panel2D panel);

  /// The cut-room label written on the sheet.
  String panelLabel(Panel2D panel);

  /// The laser job for one page of the cutting table. The machine bed is the
  /// cutting table, so [machine] also sets the page size.
  ToolpathPlan planPage(
    List<Panel2D> panels, {
    required int page,
    required MachineProfile machine,
    MaterialProfile material = defaultMaterial,
    JobOptions options = defaultJobOptions,
  });

  String buildPageGcode(
    List<Panel2D> panels, {
    required int page,
    required MachineProfile machine,
    MaterialProfile material = defaultMaterial,
    JobOptions options = defaultJobOptions,
  });

  /// Starting measurements for [garment], in millimetres.
  DraftRequest sampleDraftRequest(GarmentKind garment);

  /// Draft stitch-line panels from the measurement form.
  List<PanelInput> generateGarment(DraftRequest request);
}

/// Laser defaults matching the Vesteera server's GRBL profile.
const MachineProfile defaultMachine = MachineProfile(
  bedWidthMm: 900,
  bedHeightMm: 600,
  originCorner: 'bottom_left',
  pwmMax: 1000,
);

/// By default only the outer contour is cut. Scored marks and notch punches are
/// opt-in, so nothing reaches the material that the tailor did not choose.
const JobOptions defaultJobOptions = JobOptions(
  scoreMarks: false,
  punchNotches: false,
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
  TableLayout tableLayout(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  }) => rust.tableLayout(
    panels: panels,
    tableWidthMm: tableWidthMm,
    tableHeightMm: tableHeightMm,
  );

  @override
  String exportSvg(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  }) => rust.exportSvg(
    panels: panels,
    tableWidthMm: tableWidthMm,
    tableHeightMm: tableHeightMm,
  );

  @override
  String exportDxf(
    List<Panel2D> panels, {
    required double tableWidthMm,
    required double tableHeightMm,
  }) => rust.exportDxf(
    panels: panels,
    tableWidthMm: tableWidthMm,
    tableHeightMm: tableHeightMm,
  );

  @override
  List<Point2> notchPoints(Panel2D panel) => rust.notchPoints(panel: panel);

  @override
  String panelLabel(Panel2D panel) => rust.panelLabel(panel: panel);

  @override
  ToolpathPlan planPage(
    List<Panel2D> panels, {
    required int page,
    required MachineProfile machine,
    MaterialProfile material = defaultMaterial,
    JobOptions options = defaultJobOptions,
  }) => rust.planSheet(
    panels: panels,
    machine: machine,
    material: material,
    options: options,
    sheet: page,
  );

  @override
  String buildPageGcode(
    List<Panel2D> panels, {
    required int page,
    required MachineProfile machine,
    MaterialProfile material = defaultMaterial,
    JobOptions options = defaultJobOptions,
  }) => rust.generateSheetGcode(
    panels: panels,
    machine: machine,
    material: material,
    options: options,
    sheet: page,
  );

  @override
  DraftRequest sampleDraftRequest(GarmentKind garment) =>
      drafting.sampleDraftRequest(garment: garment);

  @override
  List<PanelInput> generateGarment(DraftRequest request) =>
      drafting.generateGarment(request: request);
}
