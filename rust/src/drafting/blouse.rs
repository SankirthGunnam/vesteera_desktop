//! Saree blouse drafted from NIMI Exercise 37, "Blouse with yoke".

use super::curves::{extend, quadratic};
use super::{notch, or_formula, panel, require_positive, DraftRequest};
use crate::geometry::Point2;
use crate::panel::PanelInput;

/// Draft front, back, sleeves, belt, and placket from blouse measurements.
pub fn draft_saree_blouse(request: &DraftRequest) -> Result<Vec<PanelInput>, String> {
    let bust = require_positive("Bust", request.bust_mm)?;
    let waist = require_positive("Waist", request.waist_mm)?;
    let shoulder = require_positive("Shoulder", request.shoulder_mm)?;
    let length = require_positive("Blouse length", request.blouse_length_mm)?;
    let bust_level = require_positive("Bust level", request.bust_level_mm)?;
    let sleeve_length = require_positive("Sleeve length", request.sleeve_length_mm)?;
    let sleeve_round = require_positive("Sleeve round", request.sleeve_round_mm)?;

    let front_length = length + 15.0;
    let chest_y = or_formula(request.armhole_depth_mm, bust / 4.0 - 40.0).max(40.0);
    let belt_depth = bust / 16.0;
    let belt_y = (front_length - belt_depth).max(chest_y + 20.0);
    let half_shoulder = shoulder / 2.0;
    let neck_width = bust / 12.0 + 15.0;
    let shoulder_drop = (bust / 36.0).max(25.0);
    let front_neck = or_formula(request.front_neck_mm, bust / 8.0);
    let back_neck = or_formula(request.back_neck_mm, bust / 12.0);
    let front_underarm_x = bust / 4.0 + 25.0;
    let back_underarm_x = bust / 4.0 + 15.0;

    let front = blouse_front(
        front_length,
        chest_y,
        belt_y,
        half_shoulder,
        neck_width,
        shoulder_drop,
        front_neck,
        front_underarm_x,
        bust_level,
    );
    let back = blouse_back(
        length,
        chest_y,
        half_shoulder,
        neck_width,
        shoulder_drop,
        back_neck,
        back_underarm_x,
        bust,
    );
    let sleeve = blouse_sleeve(bust, sleeve_length, sleeve_round);
    let belt = blouse_belt(waist, belt_depth);
    let placket = blouse_placket(front_length - front_neck);

    Ok(vec![front, back, sleeve, belt, placket])
}

fn blouse_front(
    front_length: f64,
    chest_y: f64,
    belt_y: f64,
    half_shoulder: f64,
    neck_width: f64,
    shoulder_drop: f64,
    front_neck: f64,
    underarm_x: f64,
    bust_level: f64,
) -> PanelInput {
    let neck_cf = Point2::new(0.0, front_neck);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(underarm_x, chest_y);
    let side_hem = Point2::new(underarm_x - 15.0, belt_y);
    let bust_pt = Point2::new(neck_width, bust_level.min(belt_y - 10.0));
    let dart_apex = Point2::new(bust_pt.x, (bust_pt.y + 20.0).min(belt_y - 5.0));
    let dart_half = 30.0;
    let dart_left = Point2::new((bust_pt.x - dart_half).max(10.0), belt_y);
    let dart_right = Point2::new(bust_pt.x + dart_half, belt_y);
    let hem_cf = Point2::new(0.0, front_length);

    let mut ring = Vec::new();
    extend(
        &mut ring,
        &quadratic(
            neck_cf,
            Point2::new(neck_width * 0.15, front_neck * 0.35),
            neck_pt,
            8,
        ),
    );
    ring.push(shoulder_end);
    let armhole_ctrl = Point2::new(
        (shoulder_end.x + underarm.x) / 2.0 - 10.0,
        (shoulder_end.y + underarm.y) / 2.0 + 8.0,
    );
    extend(&mut ring, &quadratic(shoulder_end, armhole_ctrl, underarm, 10));
    ring.push(side_hem);
    ring.push(dart_right);
    ring.push(dart_apex);
    ring.push(dart_left);
    ring.push(hem_cf);

    panel(
        "blouse-front",
        "Blouse front",
        ring,
        2,
        None,
        vec![notch(0.35, "armhole"), notch(0.62, "waist-dart")],
    )
    .with_grain(
        Point2::new(underarm_x * 0.35, 40.0),
        Point2::new(underarm_x * 0.35, front_length - 30.0),
    )
}

fn blouse_back(
    length: f64,
    chest_y: f64,
    half_shoulder: f64,
    neck_width: f64,
    shoulder_drop: f64,
    back_neck: f64,
    underarm_x: f64,
    bust: f64,
) -> PanelInput {
    let neck_cb = Point2::new(0.0, back_neck);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(underarm_x, chest_y);
    let side_hem = Point2::new(underarm_x - 15.0, length);
    let dart_x = bust / 12.0 + 15.0;
    let dart_half = 20.0;
    let dart_apex = Point2::new(dart_x, (length - 80.0).max(chest_y + 20.0));
    let dart_right = Point2::new(dart_x + dart_half, length);
    let dart_left = Point2::new((dart_x - dart_half).max(8.0), length);
    let hem_cb = Point2::new(0.0, length);

    let mut ring = Vec::new();
    extend(
        &mut ring,
        &quadratic(
            neck_cb,
            Point2::new(neck_width * 0.2, back_neck * 0.4),
            neck_pt,
            8,
        ),
    );
    ring.push(shoulder_end);
    let armhole_ctrl = Point2::new(
        (shoulder_end.x + underarm.x) / 2.0 - 6.0,
        (shoulder_end.y + underarm.y) / 2.0,
    );
    extend(&mut ring, &quadratic(shoulder_end, armhole_ctrl, underarm, 10));
    ring.push(side_hem);
    ring.push(dart_right);
    ring.push(dart_apex);
    ring.push(dart_left);
    ring.push(hem_cb);

    let mut drafted = panel(
        "blouse-back",
        "Blouse back",
        ring,
        1,
        Some(vec![neck_cb, hem_cb]),
        vec![notch(0.4, "armhole")],
    );
    drafted.grainline = Some(crate::panel::GrainLine {
        start: Point2::new(underarm_x * 0.4, 30.0),
        end: Point2::new(underarm_x * 0.4, length - 30.0),
    });
    drafted
}

fn blouse_sleeve(bust: f64, sleeve_length: f64, sleeve_round: f64) -> PanelInput {
    let half_width = (bust / 4.0 - 40.0).max(60.0);
    let cap = bust / 12.0 + 25.0;
    let hem_half = sleeve_round / 2.0;
    let crown = Point2::new(0.0, 0.0);
    let underarm_r = Point2::new(half_width, cap);
    let underarm_l = Point2::new(-half_width, cap);
    let hem_r = Point2::new(hem_half, sleeve_length);
    let hem_l = Point2::new(-hem_half, sleeve_length);

    let back_ctrl_a = Point2::new(-half_width * 0.5, cap * 0.15);
    let front_ctrl = Point2::new(half_width * 0.55, cap * 0.55);

    let mut ring = Vec::new();
    extend(
        &mut ring,
        &quadratic(crown, back_ctrl_a, underarm_l, 8),
    );
    ring.push(hem_l);
    ring.push(hem_r);
    ring.push(underarm_r);
    extend(
        &mut ring,
        &quadratic(underarm_r, front_ctrl, crown, 8),
    );

    panel(
        "blouse-sleeve",
        "Blouse sleeve",
        ring,
        2,
        None,
        vec![notch(0.0, "crown")],
    )
}

fn blouse_belt(waist: f64, depth: f64) -> PanelInput {
    let length = waist / 4.0;
    let rise = waist / 24.0;
    panel(
        "blouse-belt",
        "Blouse belt",
        vec![
            Point2::new(0.0, rise),
            Point2::new(length, 0.0),
            Point2::new(length, depth),
            Point2::new(0.0, depth + 15.0),
        ],
        4,
        None,
        vec![],
    )
}

fn blouse_placket(length: f64) -> PanelInput {
    let width = 40.0;
    let height = length.max(80.0);
    panel(
        "blouse-placket",
        "Blouse placket",
        vec![
            Point2::new(0.0, 0.0),
            Point2::new(width, 0.0),
            Point2::new(width, height),
            Point2::new(0.0, height),
        ],
        2,
        Some(vec![Point2::new(width / 2.0, 0.0), Point2::new(width / 2.0, height)]),
        vec![],
    )
}

trait PanelGrain {
    fn with_grain(self, start: Point2, end: Point2) -> Self;
}

impl PanelGrain for PanelInput {
    fn with_grain(mut self, start: Point2, end: Point2) -> Self {
        self.grainline = Some(crate::panel::GrainLine { start, end });
        self
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::drafting::DraftRequest;
    use crate::geometry::polygon_area;
    use crate::panel::build_panel;

    #[test]
    fn nimi_sample_blouse_has_front_back_sleeve_belt_and_placket() {
        let panels = draft_saree_blouse(&DraftRequest::sample(
            crate::drafting::GarmentKind::SareeBlouse,
        ))
        .unwrap();
        let names: Vec<_> = panels.iter().map(|p| p.name.as_str()).collect();
        assert_eq!(
            names,
            [
                "Blouse front",
                "Blouse back",
                "Blouse sleeve",
                "Blouse belt",
                "Blouse placket"
            ]
        );
        assert_eq!(panels[0].cut_count, 2);
        assert!(panels[0].stitch_line.len() > 8);
        let built = build_panel(panels[0].clone());
        assert!(polygon_area(&built.cut_line) > polygon_area(&built.stitch_line));
    }

    #[test]
    fn armhole_depth_override_moves_the_underarm() {
        let mut request = DraftRequest::sample(crate::drafting::GarmentKind::SareeBlouse);
        let formula = draft_saree_blouse(&request).unwrap();
        request.armhole_depth_mm = 220.0;
        let overridden = draft_saree_blouse(&request).unwrap();
        let has_underarm = |panels: &[crate::panel::PanelInput], y: f64| {
            panels[0]
                .stitch_line
                .iter()
                .any(|p| (p.x - 255.0).abs() < 1.0 && (p.y - y).abs() < 1.0)
        };
        assert!(has_underarm(&overridden, 220.0));
        assert!(!has_underarm(&formula, 220.0));
    }

    #[test]
    fn missing_bust_is_rejected() {
        let mut request = DraftRequest::sample(crate::drafting::GarmentKind::SareeBlouse);
        request.bust_mm = 0.0;
        assert!(draft_saree_blouse(&request).is_err());
    }
}
