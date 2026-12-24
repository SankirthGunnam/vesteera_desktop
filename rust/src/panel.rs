//! Panel construction: turns a drafted stitch line into a cuttable panel.

use crate::geometry::{offset_polygon, point_on_ring, polyline_length, Point2};

/// A notch marker: position `t` in 0..=1 along the stitch line plus an identifier.
#[derive(Clone, Debug, PartialEq)]
pub struct Notch {
    pub t: f64,
    pub id: String,
}

/// Grainline direction drawn on the panel.
#[derive(Clone, Debug, PartialEq)]
pub struct GrainLine {
    pub start: Point2,
    pub end: Point2,
}

/// What the drafter provides for one panel.
#[derive(Clone, Debug, PartialEq)]
pub struct PanelInput {
    pub id: String,
    pub name: String,
    /// Closed stitch line in millimetres.
    pub stitch_line: Vec<Point2>,
    /// Seam allowance added outward, in millimetres.
    pub seam_allowance_mm: f64,
    pub notches: Vec<Notch>,
    pub grainline: Option<GrainLine>,
    pub fold_line: Option<Vec<Point2>>,
    pub label: Option<String>,
    pub cut_count: u32,
    pub mirror: bool,
}

/// A production-ready panel: the stitch line plus its generated cut line.
#[derive(Clone, Debug, PartialEq)]
pub struct Panel2D {
    pub id: String,
    pub name: String,
    pub stitch_line: Vec<Point2>,
    pub cut_line: Vec<Point2>,
    pub notches: Vec<Notch>,
    pub grainline: Option<GrainLine>,
    pub fold_line: Option<Vec<Point2>>,
    pub label: Option<String>,
    pub cut_count: u32,
    pub mirror: bool,
    pub stitch_length_mm: f64,
    pub cut_length_mm: f64,
}

impl Panel2D {
    /// Default label block when the drafter has not written one.
    ///
    /// A mirrored panel is cut as a pair, so mirroring raises the piece count to
    /// two and is reported on the same line rather than as a second instruction.
    pub fn display_label(&self) -> String {
        match &self.label {
            Some(text) if !text.is_empty() => text.clone(),
            _ => {
                let pieces = if self.mirror {
                    self.cut_count.max(2)
                } else {
                    self.cut_count
                };

                let mut lines = vec![self.name.clone()];
                if pieces > 1 {
                    let mut cutting = format!("Cut {pieces}");
                    if self.mirror {
                        cutting.push_str(" (mirrored)");
                    }
                    lines.push(cutting);
                }
                lines.join("\n")
            }
        }
    }
}

/// Build a panel from drafted geometry, generating the seam allowance.
pub fn build_panel(input: PanelInput) -> Panel2D {
    let stitch_line = input.stitch_line.clone();
    let cut_line = offset_polygon(&stitch_line, input.seam_allowance_mm);

    let stitch_length_mm = closed_length(&stitch_line);
    let cut_length_mm = closed_length(&cut_line);

    Panel2D {
        id: input.id,
        name: input.name,
        stitch_line,
        cut_line,
        notches: input.notches,
        grainline: input.grainline,
        fold_line: input.fold_line,
        label: input.label,
        cut_count: input.cut_count,
        mirror: input.mirror,
        stitch_length_mm,
        cut_length_mm,
    }
}

/// Length around a closed ring.
fn closed_length(points: &[Point2]) -> f64 {
    if points.len() < 2 {
        return 0.0;
    }
    let mut ring = points.to_vec();
    ring.push(points[0]);
    polyline_length(&ring)
}

/// Resolve a notch parameter to a point on the stitch line.
///
/// `t` runs 0..=1 around the full seam perimeter, so a quarter position on a
/// 500 mm seam sits 125 mm along it.
pub fn notch_point(panel: &Panel2D, t: f64) -> Option<Point2> {
    point_on_ring(&panel.stitch_line, t)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_input(allowance: f64) -> PanelInput {
        PanelInput {
            id: "panel-1".to_string(),
            name: "Front bodice".to_string(),
            stitch_line: vec![
                Point2::new(0.0, 0.0),
                Point2::new(100.0, 0.0),
                Point2::new(100.0, 150.0),
                Point2::new(0.0, 150.0),
            ],
            seam_allowance_mm: allowance,
            notches: vec![Notch {
                t: 0.25,
                id: "hip".to_string(),
            }],
            grainline: Some(GrainLine {
                start: Point2::new(50.0, 20.0),
                end: Point2::new(50.0, 130.0),
            }),
            fold_line: None,
            label: None,
            cut_count: 2,
            mirror: true,
        }
    }

    #[test]
    fn build_panel_keeps_the_stitch_line_and_grows_the_cut_line() {
        let panel = build_panel(sample_input(10.0));
        assert_eq!(panel.stitch_line.len(), 4);
        assert_eq!(panel.cut_line.len(), 4);
        assert!((panel.stitch_length_mm - 500.0).abs() < 1e-6);
        // 120 x 170 allowance ring.
        assert!((panel.cut_length_mm - 580.0).abs() < 1e-6);
    }

    #[test]
    fn zero_allowance_makes_the_cut_line_match_the_stitch_line() {
        let panel = build_panel(sample_input(0.0));
        assert!((panel.cut_length_mm - panel.stitch_length_mm).abs() < 1e-6);
    }

    #[test]
    fn notches_resolve_onto_the_stitch_line() {
        let panel = build_panel(sample_input(10.0));
        let point = notch_point(&panel, panel.notches[0].t).unwrap();
        // Quarter of a 500 mm perimeter is 125 mm along, i.e. the right edge.
        assert!((point.x - 100.0).abs() < 1e-6);
        assert!((point.y - 25.0).abs() < 1e-6);
    }

    #[test]
    fn default_label_reports_cut_count_and_mirroring() {
        let panel = build_panel(sample_input(10.0));
        let label = panel.display_label();
        assert!(label.contains("Front bodice"));
        assert!(label.contains("Cut 2"));
        assert!(label.contains("mirrored"));
    }
}