//! DXF export for CAD/CAM, using the same layer names and sheet layout as SVG.

use crate::geometry::{point_on_ring, Point2};
use crate::table::{layout_on_table, SHEET_GAP_MM};
use crate::panel::Panel2D;

/// Layer name, ACI colour, and linetype, matching the mobile exporter.
const LAYERS: [(&str, i32, &str); 6] = [
    ("STITCH", 5, "CONTINUOUS"),
    ("ALLOWANCE", 1, "CONTINUOUS"),
    ("NOTCH", 7, "CONTINUOUS"),
    ("GRAIN", 8, "DASHED"),
    ("FOLD", 6, "DASHDOT"),
    ("TEXT", 7, "CONTINUOUS"),
];

fn pair(out: &mut String, code: i32, value: &str) {
    out.push_str(&code.to_string());
    out.push('\n');
    out.push_str(value);
    out.push('\n');
}

fn num(out: &mut String, code: i32, value: f64) {
    pair(out, code, &format!("{value:.6}"));
}

fn write_header(out: &mut String) {
    pair(out, 0, "SECTION");
    pair(out, 2, "HEADER");
    pair(out, 9, "$ACADVER");
    pair(out, 1, "AC1015");
    pair(out, 9, "$INSUNITS");
    pair(out, 70, "4");
    pair(out, 9, "$MEASUREMENT");
    pair(out, 70, "1");
    pair(out, 0, "ENDSEC");
}

fn write_tables(out: &mut String) {
    pair(out, 0, "SECTION");
    pair(out, 2, "TABLES");

    pair(out, 0, "TABLE");
    pair(out, 2, "LTYPE");
    pair(out, 70, "3");

    pair(out, 0, "LTYPE");
    pair(out, 2, "CONTINUOUS");
    pair(out, 70, "0");
    pair(out, 3, "Solid line");
    pair(out, 72, "65");
    pair(out, 73, "0");
    num(out, 40, 0.0);

    pair(out, 0, "LTYPE");
    pair(out, 2, "DASHED");
    pair(out, 70, "0");
    pair(out, 3, "Dashed");
    pair(out, 72, "65");
    pair(out, 73, "2");
    num(out, 40, 0.75);
    num(out, 49, 0.5);
    num(out, 49, -0.25);

    pair(out, 0, "LTYPE");
    pair(out, 2, "DASHDOT");
    pair(out, 70, "0");
    pair(out, 3, "Dash dot");
    pair(out, 72, "65");
    pair(out, 73, "4");
    num(out, 40, 1.0);
    num(out, 49, 0.5);
    num(out, 49, -0.25);
    num(out, 49, 0.0);
    num(out, 49, -0.25);

    pair(out, 0, "ENDTAB");

    pair(out, 0, "TABLE");
    pair(out, 2, "LAYER");
    pair(out, 70, &LAYERS.len().to_string());
    for (name, color, linetype) in LAYERS {
        pair(out, 0, "LAYER");
        pair(out, 2, name);
        pair(out, 70, "0");
        pair(out, 62, &color.to_string());
        pair(out, 6, linetype);
    }
    pair(out, 0, "ENDTAB");

    pair(out, 0, "ENDSEC");
}

fn write_closed_polyline(out: &mut String, layer: &str, points: &[Point2]) {
    if points.len() < 2 {
        return;
    }
    pair(out, 0, "LWPOLYLINE");
    pair(out, 8, layer);
    pair(out, 90, &points.len().to_string());
    pair(out, 70, "1");
    for point in points {
        num(out, 10, point.x);
        num(out, 20, point.y);
    }
}

fn write_line(out: &mut String, layer: &str, start: Point2, end: Point2) {
    pair(out, 0, "LINE");
    pair(out, 8, layer);
    num(out, 10, start.x);
    num(out, 20, start.y);
    num(out, 30, 0.0);
    num(out, 11, end.x);
    num(out, 21, end.y);
    num(out, 31, 0.0);
}

fn write_centered_text(out: &mut String, layer: &str, position: Point2, height: f64, text: &str) {
    pair(out, 0, "TEXT");
    pair(out, 8, layer);
    num(out, 10, position.x);
    num(out, 20, position.y);
    num(out, 30, 0.0);
    num(out, 40, height);
    pair(out, 1, text);
    pair(out, 72, "1");
    num(out, 11, position.x);
    num(out, 21, position.y);
    num(out, 31, 0.0);
    pair(out, 73, "2");
}

fn shifted(points: &[Point2], offset_x: f64, offset_y: f64) -> Vec<Point2> {
    points
        .iter()
        .map(|p| Point2::new(p.x + offset_x, p.y + offset_y))
        .collect()
}

/// Export every piece to one millimetre-accurate DXF document.
///
/// Pieces are laid out on tables of `table_width_mm` x `table_height_mm`, with
/// further tables stacked below the first, matching the SVG and the laser job.
pub fn export_dxf(panels: &[Panel2D], table_width_mm: f64, table_height_mm: f64) -> String {
    let layout = layout_on_table(panels, table_width_mm, table_height_mm);
    let mut out = String::new();

    write_header(&mut out);
    write_tables(&mut out);

    pair(&mut out, 0, "SECTION");
    pair(&mut out, 2, "ENTITIES");

    for sheet in 0..layout.sheet_count {
        let sheet_y = sheet as f64 * (table_height_mm + SHEET_GAP_MM);
        let outline = [
            Point2::new(0.0, sheet_y),
            Point2::new(table_width_mm, sheet_y),
            Point2::new(table_width_mm, sheet_y + table_height_mm),
            Point2::new(0.0, sheet_y + table_height_mm),
        ];
        write_closed_polyline(&mut out, "TEXT", &outline);
    }

    for piece in &layout.pieces {
        let panel = &piece.panel;
        let (offset_x, offset_y) = (0.0, piece.sheet as f64 * (table_height_mm + SHEET_GAP_MM));
        let placement = &piece.bounds;

        write_closed_polyline(&mut out, "STITCH", &shifted(&panel.stitch_line, offset_x, offset_y));
        write_closed_polyline(&mut out, "ALLOWANCE", &shifted(&panel.cut_line, offset_x, offset_y));

        for notch in &panel.notches {
            if let Some(point) = point_on_ring(&panel.stitch_line, notch.t) {
                let x = point.x + offset_x;
                let y = point.y + offset_y;
                let size = 3.0;
                write_line(&mut out, "NOTCH", Point2::new(x - size / 2.0, y), Point2::new(x, y + size));
                write_line(&mut out, "NOTCH", Point2::new(x, y + size), Point2::new(x + size / 2.0, y));
            }
        }

        if let Some(grain) = &panel.grainline {
            let start = Point2::new(grain.start.x + offset_x, grain.start.y + offset_y);
            let end = Point2::new(grain.end.x + offset_x, grain.end.y + offset_y);
            write_line(&mut out, "GRAIN", start, end);

            // Barbed arrowhead at each end, pointing outward along the grain.
            let dx = end.x - start.x;
            let dy = end.y - start.y;
            let length = (dx * dx + dy * dy).sqrt().max(1e-10);
            let (ux, uy) = (dx / length, dy / length);
            let head = 5.0;
            let (px, py) = (-uy * head * 0.5, ux * head * 0.5);

            for (tip, dir_x, dir_y) in [(start, -ux, -uy), (end, ux, uy)] {
                let back = Point2::new(tip.x - dir_x * head, tip.y - dir_y * head);
                write_line(&mut out, "GRAIN", tip, Point2::new(back.x + px, back.y + py));
                write_line(&mut out, "GRAIN", tip, Point2::new(back.x - px, back.y - py));
            }
        }

        if let Some(fold) = &panel.fold_line {
            for pair_of in fold.windows(2) {
                write_line(
                    &mut out,
                    "FOLD",
                    Point2::new(pair_of[0].x + offset_x, pair_of[0].y + offset_y),
                    Point2::new(pair_of[1].x + offset_x, pair_of[1].y + offset_y),
                );
            }
        }

        let label = panel.display_label();
        if !label.is_empty() {
            let text_x = placement.center_x();
            let text_y = offset_y + (placement.y_min + placement.y_max) / 2.0;
            for (line_index, line) in label.lines().enumerate() {
                write_centered_text(
                    &mut out,
                    "TEXT",
                    Point2::new(text_x, text_y - line_index as f64 * 4.0),
                    3.0,
                    line,
                );
            }
        }
    }

    pair(&mut out, 0, "ENDSEC");
    pair(&mut out, 0, "EOF");
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::geometry::Point2;
    use crate::panel::{build_panel, Notch, PanelInput};

    fn panel() -> Panel2D {
        build_panel(PanelInput {
            id: "back".to_string(),
            name: "Back panel".to_string(),
            stitch_line: vec![
                Point2::new(0.0, 0.0),
                Point2::new(150.0, 0.0),
                Point2::new(150.0, 250.0),
                Point2::new(0.0, 250.0),
            ],
            seam_allowance_mm: 12.0,
            notches: vec![Notch {
                t: 0.5,
                id: "balance".to_string(),
            }],
            grainline: None,
            fold_line: None,
            label: None,
            cut_count: 1,
            mirror: false,
        })
    }

    #[test]
    fn dxf_declares_millimetre_units() {
        let dxf = export_dxf(&[panel()], 600.0, 400.0);
        assert!(dxf.contains("$INSUNITS"));
        // INSUNITS group 70 value 4 means millimetres.
        assert!(dxf.contains("70\n4\n"));
        assert!(dxf.contains("AC1015"));
    }

    #[test]
    fn dxf_defines_every_layer_used_by_entities() {
        let dxf = export_dxf(&[panel()], 600.0, 400.0);
        for (name, _, _) in LAYERS {
            assert!(dxf.contains(&format!("LAYER\n2\n{name}\n")), "layer {name} missing");
        }
    }

    #[test]
    fn dxf_terminates_with_eof() {
        let dxf = export_dxf(&[panel()], 600.0, 400.0);
        assert!(dxf.trim_end().ends_with("0\nEOF"));
    }

    #[test]
    fn dxf_writes_stitch_and_allowance_outlines() {
        let dxf = export_dxf(&[panel()], 600.0, 400.0);
        assert!(dxf.contains("LWPOLYLINE\n8\nSTITCH"));
        assert!(dxf.contains("LWPOLYLINE\n8\nALLOWANCE"));
    }

    #[test]
    fn linetypes_referenced_by_layers_are_defined() {
        let dxf = export_dxf(&[panel()], 600.0, 400.0);
        assert!(dxf.contains("LTYPE\n2\nDASHED"));
        assert!(dxf.contains("LTYPE\n2\nDASHDOT"));
        assert!(dxf.contains("LTYPE\n2\nCONTINUOUS"));
    }
}