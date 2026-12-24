//! Ladies' kameez drafted from NIMI Exercise 40.

use super::curves::{extend, quadratic};
use super::{notch, or_formula, panel, require_positive, DraftRequest};
use crate::geometry::Point2;
use crate::panel::PanelInput;

/// Draft kameez front, back, and sleeves.
pub fn draft_kameez(request: &DraftRequest) -> Result<Vec<PanelInput>, String> {
    let bust = require_positive("Bust", request.bust_mm)?;
    let waist = require_positive("Waist", request.waist_mm)?;
    let hip = require_positive("Hip", request.hip_mm)?;
    let length = require_positive("Kameez length", request.kameez_length_mm)?;
    let sleeve_length = require_positive("Sleeve length", request.sleeve_length_mm)?;
    let sleeve_round = require_positive("Sleeve round", request.sleeve_round_mm)?;
    let across_back = or_formula(request.across_back_mm, request.shoulder_mm.max(bust / 3.0));

    let armhole = or_formula(request.armhole_depth_mm, bust / 4.0 - 25.0).max(50.0);
    let chest_half = bust / 4.0 + 40.0;
    let waist_half = waist / 4.0 + 50.0;
    let hem_half = bust / 4.0 + 150.0;
    let hip_y = (armhole + 200.0).min(length - 80.0);
    let hip_half = hip / 4.0 + 50.0;
    let neck_width = bust / 12.0;
    let front_neck = or_formula(request.front_neck_mm, bust / 8.0);
    let back_neck = or_formula(request.back_neck_mm, 25.0);
    let shoulder_drop = 20.0;
    let half_shoulder = across_back / 2.0 + 10.0;
    let slit = or_formula(request.slit_length_mm, bust / 3.0).min(length - hip_y);

    let front = kameez_body(
        "kameez-front",
        "Kameez front",
        length,
        armhole,
        chest_half,
        waist_half,
        hip_y,
        hip_half,
        hem_half,
        neck_width,
        front_neck,
        half_shoulder,
        shoulder_drop,
        slit,
        true,
    );
    let back = kameez_body(
        "kameez-back",
        "Kameez back",
        length,
        armhole,
        chest_half,
        waist_half,
        hip_y,
        hip_half,
        hem_half,
        neck_width,
        back_neck,
        half_shoulder,
        shoulder_drop,
        slit,
        false,
    );
    let sleeve = kameez_sleeve(bust, sleeve_length, sleeve_round);

    Ok(vec![front, back, sleeve])
}

fn kameez_body(
    id: &str,
    name: &str,
    length: f64,
    armhole: f64,
    chest_half: f64,
    waist_half: f64,
    hip_y: f64,
    hip_half: f64,
    hem_half: f64,
    neck_width: f64,
    neck_depth: f64,
    half_shoulder: f64,
    shoulder_drop: f64,
    slit: f64,
    front: bool,
) -> PanelInput {
    let neck_cf = Point2::new(0.0, neck_depth);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(chest_half, armhole);
    let waist_pt = Point2::new(waist_half, (armhole + hip_y) / 2.0);
    let hip_pt = Point2::new(hip_half, hip_y);
    let slit_top = Point2::new(hem_half, length - slit);
    let hem_side = Point2::new(hem_half, length);
    let hem_cf = Point2::new(0.0, length);

    let mut ring = Vec::new();
    extend(
        &mut ring,
        &quadratic(
            neck_cf,
            Point2::new(neck_width * 0.2, neck_depth * if front { 0.45 } else { 0.3 }),
            neck_pt,
            8,
        ),
    );
    ring.push(shoulder_end);
    let ctrl = Point2::new(
        (shoulder_end.x + underarm.x) / 2.0 - 8.0,
        (shoulder_end.y + underarm.y) / 2.0,
    );
    extend(&mut ring, &quadratic(shoulder_end, ctrl, underarm, 10));
    ring.push(waist_pt);
    ring.push(hip_pt);
    ring.push(slit_top);
    ring.push(hem_side);
    ring.push(hem_cf);

    panel(
        id,
        name,
        ring,
        1,
        Some(vec![neck_cf, hem_cf]),
        vec![notch(0.55, "slit")],
    )
}

fn kameez_sleeve(bust: f64, sleeve_length: f64, sleeve_round: f64) -> PanelInput {
    let cap = bust / 12.0 + 25.0;
    let half_cap = bust / 4.0 + 10.0;
    let hem_half = sleeve_round / 2.0 + 10.0;
    let crown = Point2::new(0.0, 0.0);
    let under_l = Point2::new(-half_cap, cap);
    let under_r = Point2::new(half_cap, cap);
    let hem_l = Point2::new(-hem_half, sleeve_length);
    let hem_r = Point2::new(hem_half, sleeve_length);

    let mut ring = Vec::new();
    extend(
        &mut ring,
        &quadratic(crown, Point2::new(-half_cap * 0.45, cap * 0.2), under_l, 8),
    );
    ring.push(hem_l);
    ring.push(hem_r);
    ring.push(under_r);
    extend(
        &mut ring,
        &quadratic(under_r, Point2::new(half_cap * 0.5, cap * 0.45), crown, 8),
    );

    panel(
        "kameez-sleeve",
        "Kameez sleeve",
        ring,
        2,
        None,
        vec![notch(0.0, "crown")],
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::drafting::GarmentKind;

    #[test]
    fn kameez_has_front_back_and_sleeves() {
        let panels = draft_kameez(&DraftRequest::sample(GarmentKind::Kameez)).unwrap();
        assert_eq!(panels.len(), 3);
        assert_eq!(panels[2].cut_count, 2);
        assert!(panels[0].fold_line.is_some());
    }
}
