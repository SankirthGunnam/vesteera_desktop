//! 1:1 SVG export using the Vesteera production layer stack.

use std::fmt::Write as _;

use crate::geometry::{point_on_ring, Point2};
use crate::table::{layout_on_table, SHEET_GAP_MM};
use crate::panel::Panel2D;

/// SVG path data for a polyline, optionally closed.
fn path_data(points: &[Point2], closed: bool) -> String {
    if points.is_empty() {
        return String::new();
    }
    let mut d = format!("M {:.4} {:.4}", points[0].x, points[0].y);
    for point in &points[1..] {
        let _ = write!(d, " L {:.4} {:.4}", point.x, point.y);
    }
    if closed {
        d.push_str(" Z");
    }
    d
}

/// V-shaped notch marker, matching the cut-room convention.
fn notch_symbol(x: f64, y: f64) -> String {
    let size = 3.0;
    format!(
        r#"<path class="notch" d="M {:.4} {:.4} l {:.4} {:.4} m {:.4} {:.4} l {:.4} {:.4}"/>"#,
        x,
        y,
        -size / 2.0,
        size,
        size / 2.0,
        -size,
        size / 2.0,
        size
    )
}

/// Dashed grainline with an arrowhead at each end.
fn grainline_group(start: Point2, end: Point2) -> String {
    let dx = end.x - start.x;
    let dy = end.y - start.y;
    let length = (dx * dx + dy * dy).sqrt().max(1e-10);
    let (ux, uy) = (dx / length, dy / length);
    let head = 5.0;
    let (px, py) = (-uy * head * 0.5, ux * head * 0.5);

    let mut out = String::new();
    let _ = write!(
        out,
        r#"<line class="grain" x1="{:.4}" y1="{:.4}" x2="{:.4}" y2="{:.4}"/>"#,
        start.x, start.y, end.x, end.y
    );

    // One barbed arrowhead at each end, pointing outward along the grain.
    for (tip, dir_x, dir_y) in [(start, -ux, -uy), (end, ux, uy)] {
        let back_x = tip.x - dir_x * head;
        let back_y = tip.y - dir_y * head;
        let _ = write!(
            out,
            r#"<path class="grain" d="M {:.4} {:.4} L {:.4} {:.4} M {:.4} {:.4} L {:.4} {:.4}"/>"#,
            tip.x,
            tip.y,
            back_x + px,
            back_y + py,
            tip.x,
            tip.y,
            back_x - px,
            back_y - py
        );
    }

    format!(r#"<g id="layer-grain">{}</g>"#, out)
}

/// Escape the five characters that are not safe in XML text content.
fn escape(text: &str) -> String {
    text.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&apos;")
}

/// Export every piece to a 1:1 SVG, one table outline per sheet, stacked.
///
/// Pieces are laid out on tables of `table_width_mm` x `table_height_mm`, so
/// the file shows exactly what the studio and the laser job show.
pub fn export_svg(panels: &[Panel2D], table_width_mm: f64, table_height_mm: f64) -> String {
    let layout = layout_on_table(panels, table_width_mm, table_height_mm);
    let sheets = layout.sheet_count as f64;
    let total_height = sheets * table_height_mm + (sheets - 1.0) * SHEET_GAP_MM;
    let mut out = String::new();

    let _ = write!(
        out,
        r#"<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="{:.2}mm" height="{:.2}mm" viewBox="0 0 {:.2} {:.2}">
<defs><style>
.table {{ fill: none; stroke: #888888; stroke-width: 0.5; }}
.stitch {{ fill: none; stroke: blue; stroke-width: 0.3; }}
.allowance {{ fill: none; stroke: red; stroke-width: 0.3; }}
.notch {{ stroke: black; stroke-width: 0.2; fill: none; }}
.grain {{ stroke: black; stroke-width: 0.5; stroke-dasharray: 5,5; fill: none; }}
.fold {{ stroke: magenta; stroke-width: 0.3; stroke-dasharray: 6,3,2,3; fill: none; }}
.text {{ font-family: Arial, sans-serif; font-size: 10px; fill: black; }}
</style></defs>
"#,
        table_width_mm, total_height, table_width_mm, total_height
    );

    for sheet in 0..layout.sheet_count {
        let sheet_y = sheet as f64 * (table_height_mm + SHEET_GAP_MM);
        let _ = writeln!(
            out,
            r#"<g id="table-{}" transform="translate(0, {:.4})"><rect class="table" x="0" y="0" width="{:.4}" height="{:.4}"/>"#,
            sheet + 1,
            sheet_y,
            table_width_mm,
            table_height_mm
        );

        for piece in layout.pieces.iter().filter(|piece| piece.sheet == sheet) {
            let panel = &piece.panel;
            let _ = write!(
                out,
                r#"<g id="piece-{}-{}">"#,
                escape(&panel.id),
                piece.copy_index + 1
            );

            let _ = write!(
                out,
                r#"<g id="layer-allowance"><path class="allowance" d="{}"/></g>"#,
                path_data(&panel.cut_line, true)
            );
            let _ = write!(
                out,
                r#"<g id="layer-stitch"><path class="stitch" d="{}"/></g>"#,
                path_data(&panel.stitch_line, true)
            );

            if !panel.notches.is_empty() {
                let mut notches = String::from(r#"<g id="layer-notches">"#);
                for notch in &panel.notches {
                    if let Some(point) = point_on_ring(&panel.stitch_line, notch.t) {
                        notches.push_str(&notch_symbol(point.x, point.y));
                    }
                }
                notches.push_str("</g>");
                out.push_str(&notches);
            }

            if let Some(grain) = &panel.grainline {
                out.push_str(&grainline_group(grain.start, grain.end));
            }

            if let Some(fold) = &panel.fold_line {
                let _ = write!(
                    out,
                    r#"<g id="layer-fold"><path class="fold" d="{}"/></g>"#,
                    path_data(fold, false)
                );
            }

            // Each piece carries its own label, written across its middle.
            let label = panel.display_label();
            if !label.is_empty() {
                let label_x = piece.bounds.center_x();
                let lines: Vec<&str> = label.lines().collect();
                let first_y = (piece.bounds.y_min + piece.bounds.y_max) / 2.0
                    - (lines.len().saturating_sub(1)) as f64 * 6.0;
                let mut text = String::from(r#"<g id="layer-text">"#);
                for (line_index, line) in lines.iter().enumerate() {
                    let _ = write!(
                        text,
                        r#"<text class="text" x="{:.2}" y="{:.2}" text-anchor="middle">{}</text>"#,
                        label_x,
                        first_y + line_index as f64 * 12.0,
                        escape(line)
                    );
                }
                text.push_str("</g>");
                out.push_str(&text);
            }

            out.push_str("</g>\n");
        }

        out.push_str("</g>\n");
    }

    out.push_str("</svg>\n");
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::geometry::Point2;
    use crate::panel::{build_panel, GrainLine, Notch, PanelInput};

    fn panel() -> Panel2D {
        build_panel(PanelInput {
            id: "front".to_string(),
            name: "Front bodice".to_string(),
            stitch_line: vec![
                Point2::new(0.0, 0.0),
                Point2::new(200.0, 0.0),
                Point2::new(200.0, 300.0),
                Point2::new(0.0, 300.0),
            ],
            seam_allowance_mm: 10.0,
            notches: vec![Notch {
                t: 0.1,
                id: "waist".to_string(),
            }],
            grainline: Some(GrainLine {
                start: Point2::new(100.0, 30.0),
                end: Point2::new(100.0, 270.0),
            }),
            fold_line: None,
            label: Some("Front bodice\nCut 2".to_string()),
            cut_count: 2,
            mirror: true,
        })
    }

    #[test]
    fn svg_declares_millimetre_units_and_a_matching_view_box() {
        let svg = export_svg(&[panel()], 600.0, 400.0);
        // The file is exactly one table wide.
        assert!(svg.contains(r#"width="600.00mm""#), "table width missing: {}", svg);
        assert!(svg.contains("viewBox=\"0 0 600.00 400.00\""));
    }

    #[test]
    fn svg_carries_every_production_layer() {
        let svg = export_svg(&[panel()], 600.0, 400.0);
        for layer in [
            "layer-stitch",
            "layer-allowance",
            "layer-notches",
            "layer-grain",
            "layer-text",
        ] {
            assert!(svg.contains(layer), "missing {} in {}", layer, svg);
        }
    }

    #[test]
    fn every_copy_is_drawn_as_its_own_piece() {
        let svg = export_svg(&[panel()], 900.0, 600.0);
        // A mirrored panel with a cut count of 2 is a left and a right.
        assert!(svg.contains(r#"id="piece-front-1""#));
        assert!(svg.contains(r#"id="piece-front-2""#));
    }

    #[test]
    fn a_full_table_continues_on_another_one() {
        let svg = export_svg(&[panel()], 300.0, 400.0);
        assert!(svg.contains(r#"id="table-1""#));
        assert!(svg.contains(r#"id="table-2""#));
        // Two tables stacked with a gap between them.
        assert!(svg.contains("viewBox=\"0 0 300.00 860.00\""));
    }

    #[test]
    fn label_lines_are_emitted_separately() {
        let svg = export_svg(&[panel()], 600.0, 400.0);
        assert!(svg.contains(">Front bodice<"));
        assert!(svg.contains(">Cut 2<"));
    }

    #[test]
    fn markup_in_labels_is_escaped() {
        let mut source = panel();
        source.label = Some("Width < 50 & 100".to_string());
        let svg = export_svg(&[source], 600.0, 400.0);
        assert!(svg.contains("Width &lt; 50 &amp; 100"));
        assert!(!svg.contains("Width < 50"));
    }

    #[test]
    fn empty_export_is_still_a_valid_svg() {
        let svg = export_svg(&[], 300.0, 200.0);
        assert!(svg.trim_start().starts_with("<?xml"));
        assert!(svg.trim_end().ends_with("</svg>"));
    }
}
