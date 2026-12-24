//! Drafting operations the studio calls from Dart.
//!
//! Everything here is synchronous: panel building and export are fast enough to
//! run inline while the drafter drags a point, which keeps the canvas free of
//! async state.

use crate::dxf::export_dxf as write_dxf;
use crate::gcode::{
    generate_gcode_for_panel, plan_toolpaths as plan_job, MachineProfile, MaterialProfile,
    ToolpathPlan,
};
use crate::layout::{layout_panels, panel_bounds as bounds_of, Bounds, SheetLayout};
use crate::geometry::Point2;
use crate::panel::{build_panel as build, notch_point, Panel2D, PanelInput};
use crate::svg::export_svg as write_svg;

/// Build a panel, generating its seam-allowance cut line from the stitch line.
#[flutter_rust_bridge::frb(sync)]
pub fn build_panel(input: PanelInput) -> Panel2D {
    build(input)
}

/// Extent of a panel in millimetres.
#[flutter_rust_bridge::frb(sync)]
pub fn panel_bounds(panel: Panel2D) -> Bounds {
    bounds_of(&panel)
}

/// Sheet layout for a set of panels, used to size and centre the canvas.
#[flutter_rust_bridge::frb(sync)]
pub fn sheet_layout(panels: Vec<Panel2D>) -> SheetLayout {
    layout_panels(&panels)
}

/// Notch positions resolved onto the stitch line, in millimetres.
///
/// The canvas needs the resolved points, and notch parameters are measured
/// around the seam perimeter, so this stays in Rust rather than being re-derived
/// in Dart.
#[flutter_rust_bridge::frb(sync)]
pub fn notch_points(panel: Panel2D) -> Vec<Point2> {
    panel
        .notches
        .iter()
        .filter_map(|notch| notch_point(&panel, notch.t))
        .collect()
}

/// The cut-room label written on the sheet, e.g. "Front bodice\nCut 2".
#[flutter_rust_bridge::frb(sync)]
pub fn panel_label(panel: Panel2D) -> String {
    panel.display_label()
}

/// Write the 1:1 SVG sheet with the production layer stack.
#[flutter_rust_bridge::frb(sync)]
pub fn export_svg(panels: Vec<Panel2D>) -> String {
    write_svg(&panels)
}

/// Write the millimetre DXF sheet with the production layer stack.
#[flutter_rust_bridge::frb(sync)]
pub fn export_dxf(panels: Vec<Panel2D>) -> String {
    write_dxf(&panels)
}

/// Plan laser toolpaths for a panel in bed coordinates.
#[flutter_rust_bridge::frb(sync)]
pub fn plan_toolpaths(
    panel: Panel2D,
    machine: MachineProfile,
    material: MaterialProfile,
) -> ToolpathPlan {
    plan_job(&panel, &machine, &material)
}

/// Emit a GRBL job file for a panel.
#[flutter_rust_bridge::frb(sync)]
pub fn generate_gcode(
    panel: Panel2D,
    machine: MachineProfile,
    material: MaterialProfile,
) -> String {
    generate_gcode_for_panel(&panel, machine, material)
}