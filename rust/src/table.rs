//! Lay individual pattern pieces out on the cutting table.
//!
//! A panel with `cut_count` 12 is twelve pieces on the table, and a mirrored
//! panel is a left and a right. Each piece is placed on its own, in the size of
//! table the tailor actually cuts on, so the canvas, the SVG/DXF files and the
//! laser job all show the same arrangement.

use crate::geometry::Point2;
use crate::layout::{panel_bounds, Bounds};
use crate::panel::{GrainLine, Notch, Panel2D};

/// Clear border kept around the edge of the table.
pub const TABLE_MARGIN_MM: f64 = 5.0;
/// Clear gap kept between neighbouring pieces.
pub const PIECE_GAP_MM: f64 = 5.0;
/// Vertical gap between stacked tables when several are shown together.
pub const SHEET_GAP_MM: f64 = 60.0;

/// One physical piece to cut, placed on a table.
#[derive(Clone, Debug, PartialEq)]
pub struct PlacedPiece {
    /// The piece's geometry, already mirrored, rotated and moved into table
    /// coordinates (origin top-left of its table, millimetres). It always
    /// describes a single piece: `cut_count` is 1 and `mirror` is false.
    pub panel: Panel2D,
    /// Which drafted panel this is a copy of.
    pub panel_index: u32,
    /// Which copy of that panel, from 0.
    pub copy_index: u32,
    /// How many copies the panel has in total.
    pub copy_total: u32,
    /// True for the left-hand piece of a mirrored pair.
    pub mirrored: bool,
    /// True when the piece is turned a quarter turn to fit the table.
    pub rotated: bool,
    /// Which table it sits on, from 0.
    pub sheet: u32,
    /// Translation applied after mirroring and rotating, so that
    /// `table_point = rotate(mirror(panel_point)) + offset`.
    pub offset_x: f64,
    pub offset_y: f64,
    /// Extent of the piece on its table.
    pub bounds: Bounds,
    /// False when the piece is bigger than the table in either orientation.
    pub fits: bool,
}

/// Every piece of a garment, placed on one or more tables.
#[derive(Clone, Debug, PartialEq)]
pub struct TableLayout {
    pub pieces: Vec<PlacedPiece>,
    /// Number of tables used, at least 1.
    pub sheet_count: u32,
    /// Size of one table.
    pub width_mm: f64,
    pub height_mm: f64,
}

/// How many separate pieces a panel makes. A mirrored panel is cut as a pair.
pub fn piece_count(panel: &Panel2D) -> u32 {
    if panel.mirror {
        panel.cut_count.max(2)
    } else {
        panel.cut_count.max(1)
    }
}

/// `p` mirrored left-to-right about the pattern's own x axis.
fn mirror_point(p: Point2) -> Point2 {
    Point2::new(-p.x, p.y)
}

/// A quarter turn clockwise as seen on screen (y grows downwards).
fn rotate_point(p: Point2) -> Point2 {
    Point2::new(-p.y, p.x)
}

/// Undo [`rotate_point`].
pub fn unrotate_point(p: Point2) -> Point2 {
    Point2::new(p.y, -p.x)
}

/// Mirror a closed ring, keeping its first vertex first so notch positions
/// (fractions of the perimeter from that vertex) can be flipped with `1 - t`.
fn mirror_ring(points: &[Point2]) -> Vec<Point2> {
    let mut out = Vec::with_capacity(points.len());
    if let Some(first) = points.first() {
        out.push(mirror_point(*first));
        out.extend(points[1..].iter().rev().map(|p| mirror_point(*p)));
    }
    out
}

/// The panel as one piece, before it is moved onto the table.
fn orient(panel: &Panel2D, mirrored: bool, rotated: bool) -> Panel2D {
    let mut out = panel.clone();

    if mirrored {
        out.stitch_line = mirror_ring(&panel.stitch_line);
        out.cut_line = mirror_ring(&panel.cut_line);
        out.notches = panel
            .notches
            .iter()
            .map(|n| Notch {
                t: (1.0 - n.t).rem_euclid(1.0),
                id: n.id.clone(),
            })
            .collect();
        out.grainline = panel.grainline.as_ref().map(|g| GrainLine {
            start: mirror_point(g.start),
            end: mirror_point(g.end),
        });
        out.fold_line = panel
            .fold_line
            .as_ref()
            .map(|line| line.iter().map(|p| mirror_point(*p)).collect());
    }

    if rotated {
        let turn = |points: &[Point2]| points.iter().map(|p| rotate_point(*p)).collect::<Vec<_>>();
        out.stitch_line = turn(&out.stitch_line);
        out.cut_line = turn(&out.cut_line);
        out.grainline = out.grainline.as_ref().map(|g| GrainLine {
            start: rotate_point(g.start),
            end: rotate_point(g.end),
        });
        out.fold_line = out.fold_line.as_ref().map(|line| turn(line));
    }

    out.cut_count = 1;
    out.mirror = false;
    out
}

fn translate(panel: &mut Panel2D, dx: f64, dy: f64) {
    let shift = |points: &mut Vec<Point2>| {
        for p in points.iter_mut() {
            p.x += dx;
            p.y += dy;
        }
    };
    shift(&mut panel.stitch_line);
    shift(&mut panel.cut_line);
    if let Some(grain) = panel.grainline.as_mut() {
        grain.start = Point2::new(grain.start.x + dx, grain.start.y + dy);
        grain.end = Point2::new(grain.end.x + dx, grain.end.y + dy);
    }
    if let Some(fold) = panel.fold_line.as_mut() {
        shift(fold);
    }
}

struct Item {
    panel_index: usize,
    copy_index: u32,
    copy_total: u32,
    mirrored: bool,
    width: f64,
    height: f64,
}

struct Shelf {
    y: f64,
    height: f64,
    cursor_x: f64,
}

struct Sheet {
    shelves: Vec<Shelf>,
    next_y: f64,
    /// A sheet holding a piece too big for the table takes nothing else.
    closed: bool,
}

impl Sheet {
    fn new() -> Self {
        Sheet {
            shelves: Vec::new(),
            next_y: TABLE_MARGIN_MM,
            closed: false,
        }
    }

    /// Try to put a `w` x `h` piece on this sheet, returning its top-left.
    fn place(&mut self, w: f64, h: f64, table_w: f64, table_h: f64) -> Option<(f64, f64)> {
        if self.closed {
            return None;
        }
        let right_limit = table_w - TABLE_MARGIN_MM;
        let bottom_limit = table_h - TABLE_MARGIN_MM;

        for shelf in &mut self.shelves {
            if h <= shelf.height + 1e-9 && shelf.cursor_x + w <= right_limit + 1e-9 {
                let at = (shelf.cursor_x, shelf.y);
                shelf.cursor_x += w + PIECE_GAP_MM;
                return Some(at);
            }
        }

        if TABLE_MARGIN_MM + w <= right_limit + 1e-9 && self.next_y + h <= bottom_limit + 1e-9 {
            let at = (TABLE_MARGIN_MM, self.next_y);
            self.shelves.push(Shelf {
                y: self.next_y,
                height: h,
                cursor_x: TABLE_MARGIN_MM + w + PIECE_GAP_MM,
            });
            self.next_y += h + PIECE_GAP_MM;
            return Some(at);
        }
        None
    }
}

/// Place every piece of every panel on tables of `width_mm` x `height_mm`.
///
/// Pieces are packed onto shelves, tallest first, and may be turned a quarter
/// turn when that lets them fit. When a table is full another is started. A
/// piece too big for the table in either orientation gets a table to itself
/// and is flagged with `fits: false` rather than dropped.
pub fn layout_on_table(panels: &[Panel2D], width_mm: f64, height_mm: f64) -> TableLayout {
    let mut items = Vec::new();
    for (panel_index, panel) in panels.iter().enumerate() {
        let bounds = panel_bounds(panel);
        let total = piece_count(panel);
        for copy_index in 0..total {
            items.push(Item {
                panel_index,
                copy_index,
                copy_total: total,
                mirrored: panel.mirror && copy_index % 2 == 1,
                width: bounds.width(),
                height: bounds.height(),
            });
        }
    }

    // Tallest first keeps shelves tight. The sort is stable, so equal pieces
    // stay in drafting order.
    let mut order: Vec<usize> = (0..items.len()).collect();
    order.sort_by(|&a, &b| {
        items[b]
            .height
            .max(items[b].width)
            .partial_cmp(&items[a].height.max(items[a].width))
            .unwrap_or(std::cmp::Ordering::Equal)
    });

    let mut sheets: Vec<Sheet> = vec![Sheet::new()];
    let mut placed: Vec<Option<(u32, f64, f64, bool, bool)>> = vec![None; items.len()];

    for &i in &order {
        let item = &items[i];
        let orientations: &[(f64, f64, bool)] = if (item.width - item.height).abs() < 1e-9 {
            &[(item.width, item.height, false)]
        } else {
            &[(item.width, item.height, false), (item.height, item.width, true)]
        };

        let mut result = None;
        'sheets: for (sheet_index, sheet) in sheets.iter_mut().enumerate() {
            for &(w, h, rotated) in orientations {
                if let Some((x, y)) = sheet.place(w, h, width_mm, height_mm) {
                    result = Some((sheet_index as u32, x, y, rotated, true));
                    break 'sheets;
                }
            }
        }

        if result.is_none() {
            // Start a new table, unless the current one is still empty.
            let reuse_empty = sheets.last().map_or(false, |s| s.shelves.is_empty() && !s.closed);
            if !reuse_empty {
                sheets.push(Sheet::new());
            }
            let sheet_index = sheets.len() - 1;
            let sheet = sheets.last_mut().unwrap();
            for &(w, h, rotated) in orientations {
                if let Some((x, y)) = sheet.place(w, h, width_mm, height_mm) {
                    result = Some((sheet_index as u32, x, y, rotated, true));
                    break;
                }
            }
            if result.is_none() {
                // Too big for the table either way: show it alone, flagged.
                sheet.closed = true;
                result = Some((sheet_index as u32, TABLE_MARGIN_MM, TABLE_MARGIN_MM, false, false));
            }
        }
        placed[i] = result;
    }

    let mut pieces = Vec::with_capacity(items.len());
    for (i, item) in items.iter().enumerate() {
        let (sheet, x, y, rotated, fits) = placed[i].expect("every piece is placed");
        let panel = &panels[item.panel_index];

        let mut piece = orient(panel, item.mirrored, rotated);
        let local = panel_bounds(&piece);
        let offset_x = x - local.x_min;
        let offset_y = y - local.y_min;
        translate(&mut piece, offset_x, offset_y);

        // One label per physical piece, so each copy can be told apart.
        let has_label = panel.label.as_ref().map_or(false, |l| !l.is_empty());
        piece.label = if has_label || item.copy_total <= 1 {
            panel.label.clone()
        } else {
            let side = if item.mirrored { " (mirrored)" } else { "" };
            Some(format!(
                "{}\n{} of {}{}",
                panel.name,
                item.copy_index + 1,
                item.copy_total,
                side
            ))
        };

        let bounds = panel_bounds(&piece);
        pieces.push(PlacedPiece {
            panel: piece,
            panel_index: item.panel_index as u32,
            copy_index: item.copy_index,
            copy_total: item.copy_total,
            mirrored: item.mirrored,
            rotated,
            sheet,
            offset_x,
            offset_y,
            bounds,
            fits,
        });
    }

    TableLayout {
        pieces,
        sheet_count: sheets.len().max(1) as u32,
        width_mm,
        height_mm,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::panel::{build_panel, PanelInput};

    fn rect(id: &str, width: f64, height: f64, cut_count: u32, mirror: bool) -> Panel2D {
        build_panel(PanelInput {
            id: id.to_string(),
            name: id.to_string(),
            stitch_line: vec![
                Point2::new(0.0, 0.0),
                Point2::new(width, 0.0),
                Point2::new(width, height),
                Point2::new(0.0, height),
            ],
            seam_allowance_mm: 0.0,
            notches: vec![Notch {
                t: 0.1,
                id: "n".to_string(),
            }],
            grainline: Some(GrainLine {
                start: Point2::new(width / 2.0, 5.0),
                end: Point2::new(width / 2.0, height - 5.0),
            }),
            fold_line: None,
            label: None,
            cut_count,
            mirror,
        })
    }

    fn overlaps(a: &Bounds, b: &Bounds) -> bool {
        a.x_min < b.x_max - 1e-6
            && b.x_min < a.x_max - 1e-6
            && a.y_min < b.y_max - 1e-6
            && b.y_min < a.y_max - 1e-6
    }

    #[test]
    fn every_copy_is_its_own_piece() {
        let layout = layout_on_table(&[rect("kali", 40.0, 60.0, 12, false)], 600.0, 400.0);
        assert_eq!(layout.pieces.len(), 12);
        let copies: Vec<u32> = layout.pieces.iter().map(|p| p.copy_index).collect();
        assert_eq!(copies, (0..12).collect::<Vec<_>>());
        assert!(layout.pieces.iter().all(|p| p.panel.cut_count == 1 && !p.panel.mirror));
    }

    #[test]
    fn a_mirrored_panel_makes_a_left_and_a_right() {
        let layout = layout_on_table(&[rect("sleeve", 40.0, 60.0, 1, true)], 300.0, 200.0);
        assert_eq!(layout.pieces.len(), 2);
        assert!(!layout.pieces[0].mirrored);
        assert!(layout.pieces[1].mirrored);
        let labels: Vec<_> = layout.pieces.iter().filter_map(|p| p.panel.label.clone()).collect();
        assert!(labels[1].contains("(mirrored)"));
    }

    #[test]
    fn nothing_overlaps_and_everything_stays_on_the_table() {
        let panels = [
            rect("front", 120.0, 150.0, 2, false),
            rect("back", 110.0, 140.0, 2, false),
            rect("sleeve", 80.0, 90.0, 1, true),
            rect("belt", 200.0, 20.0, 4, false),
        ];
        let layout = layout_on_table(&panels, 600.0, 400.0);

        for piece in &layout.pieces {
            assert!(piece.fits);
            assert!(piece.bounds.x_min >= TABLE_MARGIN_MM - 1e-6, "left edge");
            assert!(piece.bounds.y_min >= TABLE_MARGIN_MM - 1e-6, "top edge");
            assert!(piece.bounds.x_max <= 600.0 - TABLE_MARGIN_MM + 1e-6, "right edge");
            assert!(piece.bounds.y_max <= 400.0 - TABLE_MARGIN_MM + 1e-6, "bottom edge");
        }
        for (i, a) in layout.pieces.iter().enumerate() {
            for b in layout.pieces.iter().skip(i + 1) {
                if a.sheet == b.sheet {
                    assert!(!overlaps(&a.bounds, &b.bounds), "{} overlaps {}", a.panel.id, b.panel.id);
                }
            }
        }
    }

    #[test]
    fn a_smaller_table_needs_more_tables() {
        let panels = [rect("kali", 100.0, 150.0, 12, false)];
        let big = layout_on_table(&panels, 900.0, 600.0);
        let small = layout_on_table(&panels, 300.0, 200.0);
        assert_eq!(big.sheet_count, 1);
        assert!(small.sheet_count > big.sheet_count);
        assert_eq!(small.pieces.len(), 12);
        assert!(small.pieces.iter().all(|p| p.fits));
    }

    #[test]
    fn a_piece_is_turned_when_that_is_the_only_way_it_fits() {
        // 150 wide x 250 tall does not fit a 300 x 200 table upright.
        let layout = layout_on_table(&[rect("long", 150.0, 250.0, 1, false)], 300.0, 200.0);
        let piece = &layout.pieces[0];
        assert!(piece.rotated);
        assert!(piece.fits);
        assert!((piece.bounds.width() - 250.0).abs() < 1e-6);
    }

    #[test]
    fn a_piece_too_big_for_the_table_is_flagged_not_dropped() {
        let layout = layout_on_table(
            &[rect("huge", 500.0, 500.0, 1, false), rect("small", 20.0, 20.0, 1, false)],
            300.0,
            200.0,
        );
        assert_eq!(layout.pieces.len(), 2);
        let huge = layout.pieces.iter().find(|p| p.panel.id == "huge").unwrap();
        let small = layout.pieces.iter().find(|p| p.panel.id == "small").unwrap();
        assert!(!huge.fits);
        assert!(small.fits);
        assert_ne!(huge.sheet, small.sheet, "an oversize piece takes a table to itself");
    }

    #[test]
    fn mirroring_flips_notches_and_keeps_them_on_the_seam() {
        let panel = rect("p", 40.0, 60.0, 1, true);
        let layout = layout_on_table(&[panel.clone()], 300.0, 200.0);
        let left = &layout.pieces[1];

        let original = crate::geometry::point_on_ring(&panel.stitch_line, panel.notches[0].t).unwrap();
        let moved = crate::geometry::point_on_ring(&left.panel.stitch_line, left.panel.notches[0].t).unwrap();
        // The notch is where the original was, mirrored and moved with the piece.
        let expected = Point2::new(-original.x + left.offset_x, original.y + left.offset_y);
        assert!((moved.x - expected.x).abs() < 1e-6 && (moved.y - expected.y).abs() < 1e-6);
    }

    #[test]
    fn the_stated_offset_maps_panel_points_onto_the_table() {
        let panel = rect("p", 150.0, 250.0, 1, false);
        let layout = layout_on_table(&[panel.clone()], 300.0, 200.0);
        let piece = &layout.pieces[0];
        assert!(piece.rotated);
        for (original, placed) in panel.stitch_line.iter().zip(piece.panel.stitch_line.iter()) {
            let turned = rotate_point(*original);
            assert!((turned.x + piece.offset_x - placed.x).abs() < 1e-6);
            assert!((turned.y + piece.offset_y - placed.y).abs() < 1e-6);
            let back = unrotate_point(Point2::new(placed.x - piece.offset_x, placed.y - piece.offset_y));
            assert!((back.x - original.x).abs() < 1e-6 && (back.y - original.y).abs() < 1e-6);
        }
    }

    #[test]
    fn layout_is_deterministic() {
        let panels = [rect("a", 70.0, 90.0, 5, false), rect("b", 50.0, 120.0, 3, true)];
        assert_eq!(
            layout_on_table(&panels, 400.0, 300.0),
            layout_on_table(&panels, 400.0, 300.0)
        );
    }

    #[test]
    fn no_panels_still_gives_one_empty_table() {
        let layout = layout_on_table(&[], 300.0, 200.0);
        assert!(layout.pieces.is_empty());
        assert_eq!(layout.sheet_count, 1);
    }
}
