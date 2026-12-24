//! Shared 1:1 sheet layout, so SVG and DXF place panels identically.

use crate::panel::Panel2D;

/// Paper margin around the sheet, in millimetres.
pub const PADDING_MM: f64 = 20.0;
/// Gap between neighbouring panels.
pub const SPACING_MM: f64 = 50.0;
/// Size of the printed calibration square.
pub const CALIBRATION_MM: f64 = 100.0;
/// Panels per row.
pub const COLUMNS: usize = 2;
/// Vertical space above the first row, reserved for the calibration block.
pub const GRID_ORIGIN_Y: f64 = 160.0;
/// Extra space under each panel for its label block.
pub const LABEL_BLOCK_MM: f64 = 30.0;

/// Axis-aligned extent of a panel in pattern space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Bounds {
    pub x_min: f64,
    pub y_min: f64,
    pub x_max: f64,
    pub y_max: f64,
}

impl Bounds {
    pub fn width(&self) -> f64 {
        self.x_max - self.x_min
    }

    pub fn height(&self) -> f64 {
        self.y_max - self.y_min
    }

    pub fn center_x(&self) -> f64 {
        (self.x_min + self.x_max) / 2.0
    }
}

/// Where one panel sits on the sheet.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Placement {
    /// Translation applied to the panel's own coordinates.
    pub offset_x: f64,
    pub offset_y: f64,
    pub bounds: Bounds,
}

/// The whole sheet: one placement per panel plus the paper size.
#[derive(Clone, Debug, PartialEq)]
pub struct SheetLayout {
    pub placements: Vec<Placement>,
    pub width_mm: f64,
    pub height_mm: f64,
}

/// Extent of a panel, taken over both its stitch and cut lines.
pub fn panel_bounds(panel: &Panel2D) -> Bounds {
    let mut x_min = f64::MAX;
    let mut y_min = f64::MAX;
    let mut x_max = f64::MIN;
    let mut y_max = f64::MIN;

    for point in panel.stitch_line.iter().chain(panel.cut_line.iter()) {
        x_min = x_min.min(point.x);
        y_min = y_min.min(point.y);
        x_max = x_max.max(point.x);
        y_max = y_max.max(point.y);
    }

    if x_min > x_max {
        // Empty panel: collapse to the origin rather than returning inverted bounds.
        return Bounds {
            x_min: 0.0,
            y_min: 0.0,
            x_max: 0.0,
            y_max: 0.0,
        };
    }

    Bounds {
        x_min,
        y_min,
        x_max,
        y_max,
    }
}

/// Lay panels out in a two-column grid, top-left first.
pub fn layout_panels(panels: &[Panel2D]) -> SheetLayout {
    let mut placements = Vec::with_capacity(panels.len());
    let mut current_x = PADDING_MM;
    let mut current_y = GRID_ORIGIN_Y;
    let mut row_height: f64 = 0.0;
    let mut widest_right = PADDING_MM + CALIBRATION_MM;

    for (index, panel) in panels.iter().enumerate() {
        if index > 0 && index % COLUMNS == 0 {
            current_x = PADDING_MM;
            current_y += row_height + SPACING_MM;
            row_height = 0.0;
        }

        let bounds = panel_bounds(panel);
        let offset_x = current_x - bounds.x_min;
        let offset_y = current_y - bounds.y_min;

        placements.push(Placement {
            offset_x,
            offset_y,
            bounds,
        });

        current_x += bounds.width() + SPACING_MM;
        row_height = row_height.max(bounds.height());
        widest_right = widest_right.max(current_x - SPACING_MM);
    }

    let width_mm = (widest_right + PADDING_MM).max(PADDING_MM * 2.0 + CALIBRATION_MM);
    let height_mm = if placements.is_empty() {
        PADDING_MM * 2.0 + CALIBRATION_MM
    } else {
        current_y + row_height + LABEL_BLOCK_MM + PADDING_MM
    };

    SheetLayout {
        placements,
        width_mm,
        height_mm,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::geometry::Point2;
    use crate::panel::{build_panel, PanelInput};

    fn panel(id: &str, width: f64, height: f64) -> Panel2D {
        build_panel(PanelInput {
            id: id.to_string(),
            name: id.to_string(),
            stitch_line: vec![
                Point2::new(0.0, 0.0),
                Point2::new(width, 0.0),
                Point2::new(width, height),
                Point2::new(0.0, height),
            ],
            seam_allowance_mm: 10.0,
            notches: vec![],
            grainline: None,
            fold_line: None,
            label: None,
            cut_count: 1,
            mirror: false,
        })
    }

    #[test]
    fn first_panel_sits_at_the_padding_origin() {
        let layout = layout_panels(&[panel("a", 100.0, 100.0)]);
        let first = layout.placements[0];
        // Cut line starts 10 mm outside the stitch line, so the offset shifts it back.
        assert!((first.offset_x - (PADDING_MM + 10.0)).abs() < 1e-9);
        assert!((first.offset_y - (GRID_ORIGIN_Y + 10.0)).abs() < 1e-9);
    }

    #[test]
    fn panels_wrap_after_two_columns() {
        let layout = layout_panels(&[
            panel("a", 100.0, 100.0),
            panel("b", 100.0, 100.0),
            panel("c", 100.0, 100.0),
        ]);
        assert_eq!(layout.placements.len(), 3);
        let second_row_y = layout.placements[1].offset_y;
        assert!(layout.placements[2].offset_y > second_row_y);
        assert!((layout.placements[2].offset_x - layout.placements[0].offset_x).abs() < 1e-9);
    }

    #[test]
    fn sheet_is_always_large_enough_for_the_calibration_block() {
        let layout = layout_panels(&[]);
        assert!(layout.width_mm >= PADDING_MM * 2.0 + CALIBRATION_MM);
        assert!(layout.height_mm >= PADDING_MM * 2.0 + CALIBRATION_MM);
    }
}