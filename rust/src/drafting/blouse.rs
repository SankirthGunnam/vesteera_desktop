//! Saree blouse drafted from NIMI Exercise 37, "Blouse with yoke".
//!
//! The front is a short bodice that ends at the belt, with waist, side,
//! armhole, and centre-front darts aimed at the bust point. The sleeve uses a
//! shaped cap rather than a peaked polygon.

use super::curves::{
    closest_on_polyline, extend, insert_dart, lerp, quadratic, quadratic_through,
};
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
    let belt_y = (front_length - belt_depth).max(chest_y + 40.0);
    let half_shoulder = shoulder / 2.0;
    let neck_width = bust / 12.0 + 15.0;
    let shoulder_drop = (bust / 36.0).max(25.0);
    let front_neck = or_formula(request.front_neck_mm, bust / 8.0);
    let back_neck = or_formula(request.back_neck_mm, bust / 12.0);
    let front_underarm_x = bust / 4.0 + 25.0;
    let back_underarm_x = bust / 4.0 + 15.0;

    let front = blouse_front(
        chest_y,
        belt_y,
        half_shoulder,
        neck_width,
        shoulder_drop,
        front_neck,
        front_underarm_x,
        bust_level,
        bust,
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
        bust_level,
    );
    let sleeve = blouse_sleeve(bust, sleeve_length, sleeve_round);
    let belt = blouse_belt(waist, belt_depth, bust);
    let placket = blouse_placket(length - front_neck);

    Ok(vec![front, back, sleeve, belt, placket])
}

fn blouse_front(
    chest_y: f64,
    belt_y: f64,
    half_shoulder: f64,
    neck_width: f64,
    shoulder_drop: f64,
    front_neck: f64,
    underarm_x: f64,
    bust_level: f64,
    bust: f64,
) -> PanelInput {
    let neck_cf = Point2::new(0.0, front_neck);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(underarm_x, chest_y);
    let side_belt = Point2::new(underarm_x - 15.0, belt_y - 15.0);
    let cf_belt = Point2::new(10.0, belt_y - bust / 24.0);
    let bust_pt = Point2::new(neck_width, bust_level.min(belt_y - 30.0).max(chest_y));
    let armhole_guide = Point2::new(
        half_shoulder - 10.0,
        chest_y - (chest_y - shoulder_drop) / 3.0,
    );

    let mut neck = Vec::new();
    extend(
        &mut neck,
        &quadratic(
            neck_cf,
            Point2::new(neck_width * 0.15, front_neck * 0.35),
            neck_pt,
            10,
        ),
    );
    neck.push(shoulder_end);

    let mut armhole = quadratic_through(shoulder_end, armhole_guide, underarm, 14);
    let armhole_target = closest_on_polyline(&armhole, bust_pt).1;
    let armhole_span = bust_pt.sub(armhole_target).length().max(1.0);
    let armhole_apex = lerp(bust_pt, armhole_target, (40.0 / armhole_span).min(0.75));
    armhole = insert_dart(&armhole, armhole_target, armhole_apex, 7.5);

    let mut side = vec![underarm, side_belt];
    let side_target = closest_on_polyline(&side, bust_pt).1;
    let side_span = bust_pt.sub(side_target).length().max(1.0);
    let side_apex = lerp(bust_pt, side_target, (40.0 / side_span).min(0.75));
    side = insert_dart(&side, side_target, side_apex, 7.5);

    let mut lower = vec![side_belt, cf_belt];
    let waist_mouth = closest_on_polyline(&lower, Point2::new(bust_pt.x, belt_y)).1;
    let waist_apex = Point2::new(bust_pt.x, (bust_pt.y + 20.0).min(waist_mouth.y - 8.0));
    lower = insert_dart(&lower, waist_mouth, waist_apex, 30.0);

    let mut centre = vec![cf_belt, neck_cf];
    let cf_mouth = Point2::new(0.0, bust_pt.y);
    let cf_apex = Point2::new((bust_pt.x - 40.0).max(8.0), bust_pt.y);
    centre = insert_dart(&centre, cf_mouth, cf_apex, 7.5);

    let mut ring = Vec::new();
    extend(&mut ring, &neck);
    extend(&mut ring, &armhole);
    extend(&mut ring, &side);
    extend(&mut ring, &lower);
    extend(&mut ring, &centre);

    panel(
        "blouse-front",
        "Blouse front",
        ring,
        2,
        None,
        vec![notch(0.28, "armhole"), notch(0.62, "waist-dart")],
    )
    .with_grain(
        Point2::new(underarm_x * 0.35, 40.0),
        Point2::new(underarm_x * 0.35, belt_y - 30.0),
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
    bust_level: f64,
) -> PanelInput {
    let neck_cb = Point2::new(0.0, back_neck);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(underarm_x, chest_y);
    let side_hem = Point2::new(underarm_x - 15.0, length);
    let hem_cb = Point2::new(0.0, length);
    let dart_x = bust / 12.0 + 15.0;
    let dart_apex = Point2::new(dart_x, bust_level.min(length - 40.0).max(chest_y + 20.0));
    let armhole_guide = Point2::new(
        half_shoulder - 8.0,
        chest_y - (chest_y - shoulder_drop) / 3.0,
    );

    let mut ring = Vec::new();
    extend(
        &mut ring,
        &quadratic(
            neck_cb,
            Point2::new(neck_width * 0.2, back_neck * 0.4),
            neck_pt,
            10,
        ),
    );
    ring.push(shoulder_end);
    extend(
        &mut ring,
        &quadratic_through(shoulder_end, armhole_guide, underarm, 14),
    );
    ring.push(side_hem);

    let hem = insert_dart(&[side_hem, hem_cb], Point2::new(dart_x, length), dart_apex, 20.0);
    extend(&mut ring, &hem);

    let mut drafted = panel(
        "blouse-back",
        "Blouse back",
        ring,
        1,
        Some(vec![neck_cb, hem_cb]),
        vec![notch(0.32, "armhole"), notch(0.78, "waist-dart")],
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
    let underarm_back = Point2::new(-half_width, cap);
    let underarm_front = Point2::new(half_width, cap);
    let hem_back = Point2::new(-hem_half, sleeve_length);
    let hem_front = Point2::new(hem_half, sleeve_length);

    let back_cap = sleeve_cap(crown, underarm_back, true);
    let front_cap = sleeve_cap(underarm_front, crown, false);

    let mut ring = Vec::new();
    extend(&mut ring, &back_cap);
    ring.push(hem_back);
    ring.push(hem_front);
    ring.push(underarm_front);
    extend(&mut ring, &front_cap);

    panel(
        "blouse-sleeve",
        "Blouse sleeve",
        ring,
        2,
        None,
        vec![notch(0.0, "crown"), notch(0.5, "underarm")],
    )
}

fn sleeve_cap(start: Point2, end: Point2, back: bool) -> Vec<Point2> {
    // `start`/`end` run from crown to underarm, or the reverse on the front.
    let crown = if start.y <= end.y { start } else { end };
    let underarm = if start.y <= end.y { end } else { start };
    let outward = if underarm.x < 0.0 { -1.0 } else { 1.0 };
    let width = underarm.x.abs();
    let cap = underarm.y - crown.y;

    // A blouse sleeve is a rectangle with the top corners rounded into the
    // armhole. The back cap stays fuller; the front cap drops sooner.
    let shoulder = Point2::new(crown.x + outward * width * 0.42, crown.y + cap * if back { 0.08 } else { 0.18 });
    let mid = Point2::new(crown.x + outward * width * 0.78, crown.y + cap * if back { 0.38 } else { 0.52 });
    let scoop = Point2::new(
        crown.x + outward * width * 0.96,
        crown.y + cap * if back { 0.78 } else { 0.88 },
    );

    let mut cap_curve = Vec::new();
    extend(&mut cap_curve, &quadratic_through(crown, shoulder, mid, 8));
    extend(&mut cap_curve, &quadratic_through(mid, scoop, underarm, 8));
    if start.y <= end.y {
        cap_curve
    } else {
        cap_curve.reverse();
        cap_curve
    }
}

fn blouse_belt(waist: f64, depth: f64, bust: f64) -> PanelInput {
    let length = waist / 4.0;
    let cf_raise = bust / 24.0;
    let side_raise = 15.0;
    let top_cf = Point2::new(0.0, depth - cf_raise);
    let top_mid = Point2::new(length / 2.0, depth - (cf_raise + side_raise) / 2.0 + 4.0);
    let top_side = Point2::new(length, depth - side_raise);
    let hem_side = Point2::new(length, depth);
    let hem_cf = Point2::new(0.0, depth);

    let mut ring = quadratic_through(top_cf, top_mid, top_side, 8);
    ring.push(hem_side);
    ring.push(hem_cf);

    let mut drafted = panel("blouse-belt", "Blouse belt", ring, 4, None, vec![]);
    drafted.grainline = Some(crate::panel::GrainLine {
        start: Point2::new(20.0, depth * 0.55),
        end: Point2::new(length - 20.0, depth * 0.55),
    });
    drafted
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
    use crate::geometry::{polygon_area, ring_self_intersects, Point2};
    use crate::panel::build_panel;

    fn sample() -> Vec<PanelInput> {
        draft_saree_blouse(&DraftRequest::sample(
            crate::drafting::GarmentKind::SareeBlouse,
        ))
        .unwrap()
    }

    fn max_y(panel: &PanelInput) -> f64 {
        panel
            .stitch_line
            .iter()
            .map(|point| point.y)
            .fold(f64::MIN, f64::max)
    }

    fn has_point_near(panel: &PanelInput, target: Point2, tol: f64) -> bool {
        panel
            .stitch_line
            .iter()
            .any(|point| point.sub(target).length() <= tol)
    }

    #[test]
    fn nimi_sample_blouse_has_front_back_sleeve_belt_and_placket() {
        let panels = sample();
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
        assert_eq!(panels[1].cut_count, 1);
        assert!(panels[1].fold_line.is_some());
        assert!(panels[0].stitch_line.len() > 8);
        let built = build_panel(panels[0].clone());
        assert!(polygon_area(&built.cut_line) > polygon_area(&built.stitch_line));
        assert!(
            !ring_self_intersects(&built.cut_line),
            "blouse front seam allowance crosses itself"
        );
    }

    #[test]
    fn blouse_front_allowance_stays_simple_when_the_slider_increases() {
        let mut front = sample()[0].clone();
        for allowance in [5.8, 10.0, 15.0, 20.0] {
            front.seam_allowance_mm = allowance;
            let built = build_panel(front.clone());
            assert!(
                !ring_self_intersects(&built.cut_line),
                "allowance {allowance} mm crossed on the blouse front"
            );
            for point in &built.cut_line {
                let nearest = built
                    .stitch_line
                    .iter()
                    .map(|stitch| stitch.sub(*point).length())
                    .fold(f64::MAX, f64::min);
                assert!(
                    nearest < allowance * 6.0,
                    "allowance {allowance} mm threw a cut point {nearest} mm from the stitch line"
                );
            }
        }
    }

    #[test]
    fn front_ends_at_the_belt_and_keeps_four_bust_darts() {
        let panels = sample();
        let front = &panels[0];
        // Sample belt line is 337.5 mm; the old draft ran to 395 mm at centre front.
        assert!(max_y(front) < 350.0);
        assert!(max_y(front) > 320.0);

        let bust = Point2::new(920.0 / 12.0 + 15.0, 250.0);
        let inward_darts = front
            .stitch_line
            .iter()
            .filter(|point| {
                let to_bust = point.sub(bust).length();
                to_bust > 15.0 && to_bust < 55.0
            })
            .count();
        assert!(
            inward_darts >= 4,
            "expected waist, side, armhole, and centre-front dart apexes, found {inward_darts}"
        );
        assert!(has_point_near(front, Point2::new(0.0, 115.0), 1.5));
        assert!(front
            .stitch_line
            .iter()
            .any(|point| point.x < 12.0 && (point.y - 250.0).abs() < 20.0));
    }

    #[test]
    fn sleeve_cap_is_rounded_rather_than_a_peak() {
        let sleeve = &sample()[2];
        let crown = sleeve
            .stitch_line
            .iter()
            .min_by(|a, b| a.y.partial_cmp(&b.y).unwrap())
            .copied()
            .unwrap();
        let near_crown: Vec<_> = sleeve
            .stitch_line
            .iter()
            .filter(|point| (point.x - crown.x).abs() < 40.0 && point.y < 40.0)
            .collect();
        assert!(near_crown.len() >= 3);
        let cap_drop = near_crown
            .iter()
            .map(|point| point.y)
            .fold(f64::MIN, f64::max);
        assert!(cap_drop < 25.0, "sleeve crown should stay nearly level, drop={cap_drop}");
        assert!(sleeve.stitch_line.len() > 20);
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

    #[test]
    fn neck_override_deepens_the_front_neck() {
        let mut request = DraftRequest::sample(crate::drafting::GarmentKind::SareeBlouse);
        request.front_neck_mm = 140.0;
        let panels = draft_saree_blouse(&request).unwrap();
        assert!(has_point_near(&panels[0], Point2::new(0.0, 140.0), 1.0));
    }
}
