//! GRBL laser G-code generation, mirroring the Vesteera server's safety rules.

use std::fmt::Write as _;

use crate::geometry::{offset_polygon, point_on_ring, polyline_length, Point2};
use crate::panel::Panel2D;
use crate::table::layout_on_table;

/// What a toolpath is for; the ordering below keeps small islands alive.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ToolpathIntent {
    Etch,
    Score,
    Hole,
    Cut,
}

impl ToolpathIntent {
    /// Lower runs first: markings, then holes, then the outside contour.
    pub fn priority(self) -> u8 {
        match self {
            ToolpathIntent::Etch => 0,
            ToolpathIntent::Score => 1,
            ToolpathIntent::Hole => 2,
            ToolpathIntent::Cut => 3,
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            ToolpathIntent::Etch => "etch",
            ToolpathIntent::Score => "score",
            ToolpathIntent::Hole => "hole",
            ToolpathIntent::Cut => "cut",
        }
    }
}

/// One continuous laser movement.
#[derive(Clone, Debug, PartialEq)]
pub struct Toolpath {
    pub intent: ToolpathIntent,
    pub points: Vec<Point2>,
    pub closed: bool,
}

/// Laser bed limits.
#[derive(Clone, Debug, PartialEq)]
pub struct MachineProfile {
    pub bed_width_mm: f64,
    pub bed_height_mm: f64,
    /// Informational: `bottom_left` or `top_left`.
    pub origin_corner: String,
    /// GRBL `$30` PWM maximum.
    pub pwm_max: u32,
}

impl Default for MachineProfile {
    fn default() -> Self {
        Self {
            bed_width_mm: 900.0,
            bed_height_mm: 600.0,
            origin_corner: "bottom_left".to_string(),
            pwm_max: 1000,
        }
    }
}

/// Cutting parameters for the material loaded in the machine.
#[derive(Clone, Debug, PartialEq)]
pub struct MaterialProfile {
    pub kerf_mm: f64,
    pub feed_cut_mm_min: f64,
    pub feed_score_mm_min: f64,
    pub power_cut: u32,
    pub power_score: u32,
}

impl Default for MaterialProfile {
    fn default() -> Self {
        Self {
            kerf_mm: 0.15,
            feed_cut_mm_min: 1200.0,
            feed_score_mm_min: 2000.0,
            power_cut: 800,
            power_score: 200,
        }
    }
}

/// Everything the UI needs to show before writing a job file.
#[derive(Clone, Debug, PartialEq)]
pub struct ToolpathPlan {
    pub toolpaths: Vec<Toolpath>,
    pub total_length_mm: f64,
    pub estimated_time_min: f64,
    pub fits_on_bed: bool,
    pub issues: Vec<String>,
}

/// Radius of the punched notch drill.
const NOTCH_RADIUS_MM: f64 = 1.5;

/// Compensate for material removed by the beam: the cut runs half a kerf wide.
fn apply_kerf(points: &[Point2], kerf_mm: f64) -> Vec<Point2> {
    if kerf_mm <= 0.0 {
        return points.to_vec();
    }
    let compensated = offset_polygon(points, kerf_mm / 2.0);
    if compensated.len() < 3 {
        points.to_vec()
    } else {
        compensated
    }
}

/// What goes into a cutting job besides the outer contour.
///
/// The contour (the seam-allowance edge) is always cut. Everything else on the
/// drawing, such as the stitch line and the labels, is for the drafter and is
/// never sent to the laser. These two are optional extras.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct JobOptions {
    /// Lightly score the grainline and fold line onto the material.
    pub score_marks: bool,
    /// Punch a small hole at each notch.
    pub punch_notches: bool,
}

impl Default for JobOptions {
    fn default() -> Self {
        Self {
            score_marks: false,
            punch_notches: false,
        }
    }
}

/// Build the toolpaths for one panel: markings, then notches, then the contour.
pub fn extract_toolpaths(panel: &Panel2D, material: &MaterialProfile) -> Vec<Toolpath> {
    extract_toolpaths_with(
        panel,
        material,
        JobOptions {
            score_marks: true,
            punch_notches: true,
        },
    )
}

/// Like [`extract_toolpaths`], but only the extras `options` asks for.
pub fn extract_toolpaths_with(
    panel: &Panel2D,
    material: &MaterialProfile,
    options: JobOptions,
) -> Vec<Toolpath> {
    let mut toolpaths = Vec::new();

    if let (true, Some(grain)) = (options.score_marks, &panel.grainline) {
        toolpaths.push(Toolpath {
            intent: ToolpathIntent::Score,
            points: vec![grain.start, grain.end],
            closed: false,
        });
    }

    if let (true, Some(fold)) = (options.score_marks, &panel.fold_line) {
        if fold.len() >= 2 {
            toolpaths.push(Toolpath {
                intent: ToolpathIntent::Score,
                points: fold.clone(),
                closed: false,
            });
        }
    }

    for notch in panel.notches.iter().filter(|_| options.punch_notches) {
        if let Some(point) = point_on_ring(&panel.stitch_line, notch.t) {
            let segments = 16;
            let circle = (0..=segments)
                .map(|i| {
                    let angle = std::f64::consts::TAU * i as f64 / segments as f64;
                    Point2::new(
                        point.x + NOTCH_RADIUS_MM * angle.cos(),
                        point.y + NOTCH_RADIUS_MM * angle.sin(),
                    )
                })
                .collect();
            toolpaths.push(Toolpath {
                intent: ToolpathIntent::Hole,
                points: circle,
                closed: false,
            });
        }
    }

    toolpaths.push(Toolpath {
        intent: ToolpathIntent::Cut,
        points: apply_kerf(&panel.cut_line, material.kerf_mm),
        closed: true,
    });

    order_toolpaths(toolpaths)
}

/// Sort toolpaths so inner features are cut before the outer contour.
pub fn order_toolpaths(mut toolpaths: Vec<Toolpath>) -> Vec<Toolpath> {
    toolpaths.sort_by_key(|tp| tp.intent.priority());
    toolpaths
}

/// Check that every toolpath lands on the bed.
pub fn check_bounds(toolpaths: &[Toolpath], machine: &MachineProfile) -> (bool, Vec<String>) {
    let mut issues = Vec::new();
    let mut x_min = f64::MAX;
    let mut y_min = f64::MAX;
    let mut x_max = f64::MIN;
    let mut y_max = f64::MIN;

    for point in toolpaths.iter().flat_map(|tp| tp.points.iter()) {
        x_min = x_min.min(point.x);
        y_min = y_min.min(point.y);
        x_max = x_max.max(point.x);
        y_max = y_max.max(point.y);
    }

    if x_min > x_max {
        issues.push("no toolpath geometry to cut".to_string());
        return (false, issues);
    }

    if x_min < 0.0 {
        issues.push(format!("X minimum {x_min:.2} is negative"));
    }
    if y_min < 0.0 {
        issues.push(format!("Y minimum {y_min:.2} is negative"));
    }
    if x_max > machine.bed_width_mm {
        issues.push(format!(
            "X maximum {x_max:.2} exceeds bed width {:.2}",
            machine.bed_width_mm
        ));
    }
    if y_max > machine.bed_height_mm {
        issues.push(format!(
            "Y maximum {y_max:.2} exceeds bed height {:.2}",
            machine.bed_height_mm
        ));
    }

    (issues.is_empty(), issues)
}

fn power_and_feed(intent: ToolpathIntent, material: &MaterialProfile) -> (f64, u32) {
    match intent {
        ToolpathIntent::Cut | ToolpathIntent::Hole => {
            (material.feed_cut_mm_min, material.power_cut)
        }
        ToolpathIntent::Score | ToolpathIntent::Etch => {
            (material.feed_score_mm_min, material.power_score)
        }
    }
}

/// Emit GRBL G-code. The laser is always switched off before any rapid move.
pub fn generate_gcode(
    toolpaths: &[Toolpath],
    machine: &MachineProfile,
    material: &MaterialProfile,
) -> String {
    let mut out = String::new();

    out.push_str("; Vesteera pattern G-code\n");
    out.push_str("; Generated for GRBL laser ($32=1)\n");
    out.push_str("G21 ; millimeters\n");
    out.push_str("G90 ; absolute positioning\n");
    let _ = writeln!(out, "; bed {:.0} x {:.0} mm", machine.bed_width_mm, machine.bed_height_mm);
    out.push_str("M5 ; laser off\n");
    out.push_str("G0 X0 Y0 ; home\n\n");

    for (index, toolpath) in toolpaths.iter().enumerate() {
        let Some(start) = toolpath.points.first().copied() else {
            continue;
        };
        let (feed, power) = power_and_feed(toolpath.intent, material);

        let _ = writeln!(out, "; Toolpath {}: {}", index + 1, toolpath.intent.label());
        out.push_str("M5 ; laser off\n");
        let _ = writeln!(out, "G0 X{:.4} Y{:.4} ; rapid to start", start.x, start.y);
        let _ = writeln!(out, "M3 S{} ; laser on at power {}", power, power);
        let _ = writeln!(out, "G1 F{:.0} ; set feed rate", feed);

        for point in &toolpath.points[1..] {
            let _ = writeln!(out, "G1 X{:.4} Y{:.4}", point.x, point.y);
        }

        if toolpath.closed {
            let _ = writeln!(out, "G1 X{:.4} Y{:.4} ; close path", start.x, start.y);
        }

        out.push_str("M5 ; laser off\n\n");
    }

    out.push_str("M5 ; laser off\n");
    out.push_str("G0 X0 Y0 ; return to origin\n");
    out.push_str("M2 ; end program\n");
    out
}

/// Move a job so its lowest corner sits on the bed origin.
///
/// Panels are drafted around their own origin, so their allowance ring can run
/// into negative coordinates. A job file has to be machine-relative.
fn normalize_to_origin(toolpaths: &mut [Toolpath]) {
    let mut x_min = f64::MAX;
    let mut y_min = f64::MAX;

    for point in toolpaths.iter().flat_map(|tp| tp.points.iter()) {
        x_min = x_min.min(point.x);
        y_min = y_min.min(point.y);
    }

    if !x_min.is_finite() || !y_min.is_finite() {
        return;
    }

    for toolpath in toolpaths.iter_mut() {
        for point in toolpath.points.iter_mut() {
            point.x -= x_min;
            point.y -= y_min;
        }
    }
}

/// Plan a panel's toolpaths and report length, time, and bed fit.
///
/// The plan is expressed in bed coordinates, with the panel's lowest corner at
/// the origin, so `fits_on_bed` reflects what the machine will actually do.
pub fn plan_toolpaths(
    panel: &Panel2D,
    machine: &MachineProfile,
    material: &MaterialProfile,
) -> ToolpathPlan {
    let mut toolpaths = extract_toolpaths(panel, material);
    normalize_to_origin(&mut toolpaths);

    let total_length_mm: f64 = toolpaths
        .iter()
        .map(|tp| {
            let mut points = tp.points.clone();
            if tp.closed {
                if let Some(first) = points.first().copied() {
                    points.push(first);
                }
            }
            polyline_length(&points)
        })
        .sum();

    let average_feed = (material.feed_cut_mm_min + material.feed_score_mm_min) / 2.0;
    let estimated_time_min = if average_feed > 0.0 {
        total_length_mm / average_feed
    } else {
        0.0
    };

    let (fits_on_bed, issues) = check_bounds(&toolpaths, machine);

    ToolpathPlan {
        toolpaths,
        total_length_mm,
        estimated_time_min,
        fits_on_bed,
        issues,
    }
}

/// Plan the laser job for one cutting table: every piece placed on it.
///
/// The machine bed is the cutting table, so pieces are laid out on tables of
/// that size and `sheet` picks which table's job this is. Toolpaths are in bed
/// coordinates (origin at the bottom-left, Y up), so the cut comes out the same
/// way up as it looks on screen. All markings run before any contour.
pub fn plan_sheet(
    panels: &[Panel2D],
    machine: &MachineProfile,
    material: &MaterialProfile,
    options: JobOptions,
    sheet: u32,
) -> ToolpathPlan {
    let layout = layout_on_table(panels, machine.bed_width_mm, machine.bed_height_mm);
    let mut toolpaths = Vec::new();
    let mut issues = Vec::new();

    for piece in layout.pieces.iter().filter(|piece| piece.sheet == sheet) {
        if !piece.fits {
            issues.push(format!(
                "{} is {:.0} x {:.0} mm, larger than the {:.0} x {:.0} mm cutting table",
                piece.panel.name,
                piece.bounds.width(),
                piece.bounds.height(),
                machine.bed_width_mm,
                machine.bed_height_mm
            ));
        }
        toolpaths.extend(extract_toolpaths_with(&piece.panel, material, options));
    }

    let mut toolpaths = order_toolpaths(toolpaths);
    for toolpath in &mut toolpaths {
        for point in &mut toolpath.points {
            point.y = machine.bed_height_mm - point.y;
        }
    }

    let total_length_mm: f64 = toolpaths
        .iter()
        .map(|tp| {
            let mut points = tp.points.clone();
            if tp.closed {
                if let Some(first) = points.first().copied() {
                    points.push(first);
                }
            }
            polyline_length(&points)
        })
        .sum();

    let average_feed = (material.feed_cut_mm_min + material.feed_score_mm_min) / 2.0;
    let estimated_time_min = if average_feed > 0.0 {
        total_length_mm / average_feed
    } else {
        0.0
    };

    let (bounds_ok, bounds_issues) = check_bounds(&toolpaths, machine);
    // A table with nothing on it is reported once, not as an overflow.
    let fits_on_bed = issues.is_empty() && bounds_ok;
    if !bounds_ok && issues.is_empty() {
        issues.extend(bounds_issues);
    }

    ToolpathPlan {
        toolpaths,
        total_length_mm,
        estimated_time_min,
        fits_on_bed,
        issues,
    }
}

/// Plan and emit the job file for one cutting table.
pub fn generate_gcode_for_sheet(
    panels: &[Panel2D],
    machine: MachineProfile,
    material: MaterialProfile,
    options: JobOptions,
    sheet: u32,
) -> String {
    let plan = plan_sheet(panels, &machine, &material, options, sheet);
    generate_gcode(&plan.toolpaths, &machine, &material)
}

/// Convenience wrapper: plan and emit a job file for one panel.
pub fn generate_gcode_for_panel(
    panel: &Panel2D,
    machine: MachineProfile,
    material: MaterialProfile,
) -> String {
    let plan = plan_toolpaths(panel, &machine, &material);
    generate_gcode(&plan.toolpaths, &machine, &material)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::geometry::{polygon_area, Point2};
    use crate::panel::{build_panel, GrainLine, PanelInput};

    fn panel(width: f64, height: f64) -> Panel2D {
        build_panel(PanelInput {
            id: "p".to_string(),
            name: "Panel".to_string(),
            stitch_line: vec![
                Point2::new(0.0, 0.0),
                Point2::new(width, 0.0),
                Point2::new(width, height),
                Point2::new(0.0, height),
            ],
            seam_allowance_mm: 10.0,
            notches: vec![],
            grainline: Some(GrainLine {
                start: Point2::new(width / 2.0, 20.0),
                end: Point2::new(width / 2.0, height - 20.0),
            }),
            fold_line: None,
            label: None,
            cut_count: 1,
            mirror: false,
        })
    }

    #[test]
    fn header_sets_millimetres_and_absolute_mode() {
        let gcode = generate_gcode_for_panel(&panel(100.0, 100.0), MachineProfile::default(), MaterialProfile::default());
        assert!(gcode.contains("G21 ; millimeters"));
        assert!(gcode.contains("G90 ; absolute positioning"));
    }

    #[test]
    fn laser_is_off_before_the_first_rapid_move() {
        let gcode = generate_gcode_for_panel(&panel(100.0, 100.0), MachineProfile::default(), MaterialProfile::default());
        let first_m5 = gcode.find("M5").expect("laser-off command missing");
        let first_g0 = gcode.find("G0").expect("rapid move missing");
        assert!(first_m5 < first_g0, "laser must be off before any G0: {}", gcode);
    }

    #[test]
    fn program_ends_with_laser_off_and_m2() {
        let gcode = generate_gcode_for_panel(&panel(100.0, 100.0), MachineProfile::default(), MaterialProfile::default());
        let trimmed = gcode.trim_end();
        assert!(trimmed.ends_with("M2 ; end program"), "got: {trimmed}");
        assert!(trimmed.contains("M5 ; laser off\nG0 X0 Y0 ; return to origin"));
    }

    #[test]
    fn closed_contours_return_to_their_start_point() {
        let gcode = generate_gcode_for_panel(&panel(100.0, 100.0), MachineProfile::default(), MaterialProfile::default());
        assert!(gcode.contains("; close path"));
    }

    #[test]
    fn toolpaths_are_ordered_before_the_outside_contour() {
        let machine = MachineProfile::default();
        let material = MaterialProfile::default();
        let plan = plan_toolpaths(&panel(100.0, 100.0), &machine, &material);
        let priorities: Vec<u8> = plan.toolpaths.iter().map(|tp| tp.intent.priority()).collect();
        let mut sorted = priorities.clone();
        sorted.sort_unstable();
        assert_eq!(priorities, sorted);
        assert_eq!(plan.toolpaths.last().unwrap().intent, ToolpathIntent::Cut);
    }

    #[test]
    fn kerf_expands_the_cut_contour_outward() {
        let material = MaterialProfile {
            kerf_mm: 1.0,
            ..MaterialProfile::default()
        };
        let source = panel(100.0, 100.0);
        let plan = plan_toolpaths(&source, &MachineProfile::default(), &material);
        let cut = plan.toolpaths.last().unwrap();
        // Cut line is 120 x 120 at 10 mm allowance; half a kerf per side adds 1 mm.
        assert!((polygon_area(&cut.points) - 121.0 * 121.0).abs() < 1e-6);
    }

    #[test]
    fn zero_kerf_leaves_the_contour_untouched() {
        let material = MaterialProfile {
            kerf_mm: 0.0,
            ..MaterialProfile::default()
        };
        let source = panel(100.0, 100.0);
        let plan = plan_toolpaths(&source, &MachineProfile::default(), &material);
        let cut = plan.toolpaths.last().unwrap();
        assert_eq!(cut.points.len(), source.cut_line.len());
        assert!((polygon_area(&cut.points) - polygon_area(&source.cut_line)).abs() < 1e-6);
    }

    #[test]
    fn oversized_panels_are_reported_rather_than_silently_cut() {
        let plan = plan_toolpaths(&panel(1000.0, 700.0), &MachineProfile::default(), &MaterialProfile::default());
        assert!(!plan.fits_on_bed);
        assert!(plan.issues.iter().any(|i| i.contains("bed width")));
    }

    #[test]
    fn planning_reports_length_and_time() {
        let plan = plan_toolpaths(&panel(100.0, 100.0), &MachineProfile::default(), &MaterialProfile::default());
        assert!(plan.total_length_mm > 0.0);
        assert!(plan.estimated_time_min > 0.0);
        assert!(plan.fits_on_bed);
    }

    #[test]
    fn a_sheet_job_cuts_every_piece_on_that_table() {
        let machine = MachineProfile {
            bed_width_mm: 600.0,
            bed_height_mm: 400.0,
            origin_corner: "bottom_left".to_string(),
            pwm_max: 1000,
        };
        let mut two = panel(100.0, 100.0);
        two.cut_count = 2;
        let plan = plan_sheet(&[two], &machine, &MaterialProfile::default(), JobOptions::default(), 0);

        assert!(plan.fits_on_bed, "{:?}", plan.issues);
        let cuts = plan
            .toolpaths
            .iter()
            .filter(|tp| tp.intent == ToolpathIntent::Cut)
            .count();
        assert_eq!(cuts, 2, "one contour per copy");
    }

    #[test]
    fn the_sheet_job_is_in_bed_coordinates_with_y_up() {
        let machine = MachineProfile {
            bed_width_mm: 300.0,
            bed_height_mm: 200.0,
            origin_corner: "bottom_left".to_string(),
            pwm_max: 1000,
        };
        let plan = plan_sheet(&[panel(100.0, 100.0)], &machine, &MaterialProfile::default(), JobOptions::default(), 0);
        for point in plan.toolpaths.iter().flat_map(|tp| tp.points.iter()) {
            assert!(point.x >= 0.0 && point.x <= 300.0);
            assert!(point.y >= 0.0 && point.y <= 200.0);
        }
    }

    #[test]
    fn a_piece_bigger_than_the_table_is_named_in_the_issues() {
        let machine = MachineProfile::default();
        let plan = plan_sheet(&[panel(1000.0, 800.0)], &machine, &MaterialProfile::default(), JobOptions::default(), 0);
        assert!(!plan.fits_on_bed);
        assert!(plan.issues.iter().any(|i| i.contains("larger than the 900 x 600 mm cutting table")));
    }

    #[test]
    fn a_later_table_holds_what_did_not_fit_on_the_first() {
        let machine = MachineProfile {
            bed_width_mm: 300.0,
            bed_height_mm: 200.0,
            origin_corner: "bottom_left".to_string(),
            pwm_max: 1000,
        };
        let mut many = panel(120.0, 90.0);
        many.cut_count = 6;
        let first = plan_sheet(&[many.clone()], &machine, &MaterialProfile::default(), JobOptions::default(), 0);
        let second = plan_sheet(&[many], &machine, &MaterialProfile::default(), JobOptions::default(), 1);
        assert!(first.fits_on_bed && second.fits_on_bed);
        assert!(!second.toolpaths.is_empty(), "the overflow lands on a second table");
    }

    #[test]
    fn by_default_a_sheet_job_is_only_the_outer_contour() {
        let machine = MachineProfile {
            bed_width_mm: 600.0,
            bed_height_mm: 400.0,
            origin_corner: "bottom_left".to_string(),
            pwm_max: 1000,
        };
        // The sample panel has a grainline; notches/fold are covered below.
        let plan = plan_sheet(
            &[panel(100.0, 100.0)],
            &machine,
            &MaterialProfile::default(),
            JobOptions::default(),
            0,
        );
        assert!(plan.toolpaths.iter().all(|tp| tp.intent == ToolpathIntent::Cut));
    }

    #[test]
    fn marks_and_punches_are_added_only_when_asked_for() {
        let machine = MachineProfile {
            bed_width_mm: 600.0,
            bed_height_mm: 400.0,
            origin_corner: "bottom_left".to_string(),
            pwm_max: 1000,
        };
        let mut marked = panel(100.0, 100.0);
        marked.notches.push(crate::panel::Notch {
            t: 0.25,
            id: "n".to_string(),
        });
        let with = plan_sheet(
            &[marked],
            &machine,
            &MaterialProfile::default(),
            JobOptions {
                score_marks: true,
                punch_notches: true,
            },
            0,
        );
        assert!(with.toolpaths.iter().any(|tp| tp.intent == ToolpathIntent::Score));
        assert!(with.toolpaths.iter().any(|tp| tp.intent == ToolpathIntent::Hole));
    }
}
