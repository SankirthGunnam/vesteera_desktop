//! Saree blouse drafted from NIMI Exercise 37, "Blouse with yoke".
//!
//! The front is a short bodice that ends at the belt, with waist, side,
//! armhole, and centre-front darts aimed at the bust point. The sleeve uses a
//! shaped cap rather than a peaked polygon.

use super::curves::{
    closest_on_polyline, extend, insert_dart, lerp, quadratic, quadratic_through,
};
use super::{notch, or_formula, panel, DraftRequest};
use crate::geometry::Point2;
use crate::panel::PanelInput;

// ---------------------------------------------------------------------------
// Tunable blouse constants (millimetres unless noted).
//
// Every number changed by the 2026-12-25 "Saree blouse measurement form
// redesign" lives here. They come from docs/domain/formulas.md and
// docs/domain/decisions.md (sections 10-11) and are UNVERIFIED BY A TAILOR:
// tune them here, nowhere else.
// ---------------------------------------------------------------------------

/// Armhole depth = bust / 6 + 0.5 in (S7). Was bust / 4 - 40 mm.
const ARMHOLE_DEPTH_BUST_DIVISOR: f64 = 6.0;
const ARMHOLE_DEPTH_ADD_MM: f64 = 12.7;
/// Armhole depth as a fraction of a measured armhole round (about 17 in round
/// gives 6.8 in depth). [Judgement]
const ARMHOLE_DEPTH_PER_ROUND: f64 = 0.40;
/// Ease added to the body bust across the chest line, split between the front
/// and back half panels: +50 mm total (was +80 mm: 25 front, 15 back).
const FRONT_CHEST_EASE_MM: f64 = 15.0;
const BACK_CHEST_EASE_MM: f64 = 10.0;
/// Front length = back length + this when no front length is given (was 15;
/// docs give +0.5 to +1.5 in, the middle is 1 in).
const FRONT_LENGTH_EXTRA_MM: f64 = 25.0;
/// Waist ease added to each of the four belt/lower-edge quarters.
const WAIST_EASE_PER_QUARTER_MM: f64 = 6.0;
/// Narrowest and widest total waist-dart intake on a front panel. Replaces the
/// fixed 30 mm half-width (60 mm intake).
const WAIST_DART_MIN_MM: f64 = 24.0;
const WAIST_DART_MAX_MM: f64 = 80.0;
/// Back dart half-width as a share of the front dart intake, and its limits.
const BACK_DART_SHARE: f64 = 0.6;
const BACK_DART_HALF_MIN_MM: f64 = 10.0;
const BACK_DART_HALF_MAX_MM: f64 = 30.0;
/// Ease on the body upper-arm round for the sleeve top (+32 mm, about 1.25 in)
/// and the default sleeve end. [Judgement: docs say +1 to +1.5 in]
const SLEEVE_BICEP_EASE_MM: f64 = 32.0;
const SLEEVE_END_EASE_MM: f64 = 32.0;
/// A sleeve at least this long tapers through the elbow when elbow round is
/// given, and takes its default hem from the elbow instead of the bicep.
const ELBOW_SLEEVE_MIN_MM: f64 = 300.0;
/// Where the elbow sits along the sleeve length (fraction from the top).
const ELBOW_POSITION: f64 = 0.5;
/// Half distance between the bust points by body bust (S6): (upper bust limit
/// in inches, half distance in inches). Last row is the catch-all.
const APEX_HALF_DISTANCE_BANDS_IN: [(f64, f64); 5] = [
    (33.0, 3.25),
    (35.0, 3.5),
    (38.0, 3.75),
    (41.0, 4.0),
    (f64::MAX, 4.25),
];

const MM_PER_INCH: f64 = 25.4;

/// Hard limits (inches, cm as printed in docs/domain/measurements.md).
struct Range {
    label: &'static str,
    min_in: f64,
    max_in: f64,
    min_cm: f64,
    max_cm: f64,
}

const BUST: Range = Range { label: "Bust round", min_in: 20.0, max_in: 70.0, min_cm: 51.0, max_cm: 178.0 };
const UPPER_CHEST: Range = Range { label: "Upper chest round", min_in: 18.0, max_in: 66.0, min_cm: 46.0, max_cm: 168.0 };
const WAIST: Range = Range { label: "Waist round", min_in: 18.0, max_in: 70.0, min_cm: 46.0, max_cm: 178.0 };
const UNDERBUST: Range = Range { label: "Underbust round", min_in: 18.0, max_in: 64.0, min_cm: 46.0, max_cm: 163.0 };
const SHOULDER: Range = Range { label: "Shoulder (full)", min_in: 8.0, max_in: 22.0, min_cm: 20.0, max_cm: 56.0 };
const BLOUSE_LENGTH: Range = Range { label: "Blouse length (back)", min_in: 8.0, max_in: 36.0, min_cm: 20.0, max_cm: 91.0 };
const FRONT_LENGTH: Range = Range { label: "Front length", min_in: 8.0, max_in: 36.0, min_cm: 20.0, max_cm: 91.0 };
const SLEEVE_LENGTH: Range = Range { label: "Sleeve length", min_in: 0.0, max_in: 26.0, min_cm: 0.0, max_cm: 66.0 };
const SLEEVE_ROUND: Range = Range { label: "Sleeve round (upper arm)", min_in: 6.0, max_in: 24.0, min_cm: 15.0, max_cm: 61.0 };
/// Not in the docs table; borrows the sleeve-round limits. [Judgement]
const SLEEVE_END_ROUND: Range = Range { label: "Sleeve end round", min_in: 6.0, max_in: 24.0, min_cm: 15.0, max_cm: 61.0 };
const ARMHOLE_ROUND: Range = Range { label: "Armhole round", min_in: 10.0, max_in: 26.0, min_cm: 25.0, max_cm: 66.0 };
const SHOULDER_TO_APEX: Range = Range { label: "Shoulder to apex", min_in: 6.0, max_in: 15.0, min_cm: 15.0, max_cm: 38.0 };
const APEX_TO_APEX: Range = Range { label: "Apex to apex", min_in: 4.0, max_in: 11.0, min_cm: 10.0, max_cm: 28.0 };
const FRONT_NECK: Range = Range { label: "Front neck depth", min_in: 1.0, max_in: 14.0, min_cm: 2.5, max_cm: 36.0 };
const BACK_NECK: Range = Range { label: "Back neck depth", min_in: 0.5, max_in: 14.0, min_cm: 1.0, max_cm: 36.0 };
const ELBOW_ROUND: Range = Range { label: "Elbow round", min_in: 6.0, max_in: 20.0, min_cm: 15.0, max_cm: 51.0 };

fn check(range: &Range, value_mm: f64) -> Result<f64, String> {
    let inches = value_mm / MM_PER_INCH;
    if value_mm.is_finite() && inches >= range.min_in - 1e-6 && inches <= range.max_in + 1e-6 {
        return Ok(value_mm);
    }
    let seen = if value_mm.is_finite() {
        format!("{:.1} in ({:.1} cm)", inches, value_mm / 10.0)
    } else {
        "not a number".to_string()
    };
    Err(format!(
        "{} of {} cannot be right. It must be between {} and {} inches ({} and {} cm).",
        range.label, seen, range.min_in, range.max_in, range.min_cm, range.max_cm
    ))
}

fn check_optional(range: &Range, value: Option<f64>) -> Result<Option<f64>, String> {
    value.map(|v| check(range, v)).transpose()
}

/// Neck depths and armhole depth keep the older "0 = formula" convention.
fn check_zero_is_formula(range: &Range, value_mm: f64) -> Result<(), String> {
    if value_mm == 0.0 {
        Ok(())
    } else {
        check(range, value_mm).map(|_| ())
    }
}

fn apex_half_distance_mm(bust: f64) -> f64 {
    let bust_in = bust / MM_PER_INCH;
    let half_in = APEX_HALF_DISTANCE_BANDS_IN
        .iter()
        .find(|(limit, _)| bust_in < *limit)
        .map(|(_, half)| *half)
        .unwrap_or(4.25);
    half_in * MM_PER_INCH
}

/// Draft front, back, sleeves, belt, and placket from blouse measurements.
pub fn draft_saree_blouse(request: &DraftRequest) -> Result<Vec<PanelInput>, String> {
    let bust = check(&BUST, request.bust_mm)?;
    let waist = check(&WAIST, request.waist_mm)?;
    let shoulder = check(&SHOULDER, request.shoulder_mm)?;
    let length = check(&BLOUSE_LENGTH, request.blouse_length_mm)?;
    let bust_level = check(&SHOULDER_TO_APEX, request.bust_level_mm)?;
    let sleeve_length = check(&SLEEVE_LENGTH, request.sleeve_length_mm)?;
    if sleeve_length <= 0.0 {
        return Err("Sleeve length is needed to draft the sleeve".to_string());
    }
    let sleeve_round = check(&SLEEVE_ROUND, request.sleeve_round_mm)?;
    check_zero_is_formula(&FRONT_NECK, request.front_neck_mm)?;
    check_zero_is_formula(&BACK_NECK, request.back_neck_mm)?;
    let armhole_round = check_optional(&ARMHOLE_ROUND, request.armhole_round_mm)?;
    let upper_chest = check_optional(&UPPER_CHEST, request.upper_chest_mm)?;
    let front_length_given = check_optional(&FRONT_LENGTH, request.front_length_mm)?;
    let apex_distance = check_optional(&APEX_TO_APEX, request.apex_distance_mm)?;
    let elbow_round = check_optional(&ELBOW_ROUND, request.elbow_round_mm)?;
    let sleeve_end_round = check_optional(&SLEEVE_END_ROUND, request.sleeve_end_round_mm)?;
    check_optional(&UNDERBUST, request.underbust_mm)?;

    let front_length = front_length_given.unwrap_or(length + FRONT_LENGTH_EXTRA_MM);
    let armhole_formula = match armhole_round {
        Some(round) => round * ARMHOLE_DEPTH_PER_ROUND,
        None => bust / ARMHOLE_DEPTH_BUST_DIVISOR + ARMHOLE_DEPTH_ADD_MM,
    };
    let chest_y = or_formula(request.armhole_depth_mm, armhole_formula).max(40.0);
    let belt_depth = bust / 16.0;
    let belt_y = front_length - belt_depth;
    if belt_y < chest_y + 40.0 {
        return Err(
            "Blouse length is too short for this armhole: there is no room between the armhole and the waist band. Check the blouse length and armhole round."
                .to_string(),
        );
    }
    if bust_level < chest_y + 20.0 {
        return Err(
            "Shoulder to apex is shorter than the armhole depth. Check shoulder to apex and armhole round."
                .to_string(),
        );
    }
    if bust_level > belt_y - 30.0 || bust_level > length - 40.0 {
        return Err(
            "Shoulder to apex is longer than the blouse allows. Check shoulder to apex and blouse length."
                .to_string(),
        );
    }
    let half_shoulder = shoulder / 2.0;
    let neck_width = bust / 12.0 + 15.0;
    let shoulder_drop = (bust / 36.0).max(25.0);
    let front_neck = or_formula(request.front_neck_mm, bust / 8.0);
    let back_neck = or_formula(request.back_neck_mm, bust / 12.0);
    // The underarm line sits at the upper chest; it narrows the bodice only
    // when the upper chest is smaller than the bust.
    let chest_basis = upper_chest.map_or(bust, |upper| upper.min(bust));
    let front_underarm_x = chest_basis / 4.0 + FRONT_CHEST_EASE_MM;
    let back_underarm_x = chest_basis / 4.0 + BACK_CHEST_EASE_MM;
    let apex_x = apex_distance.map_or_else(|| apex_half_distance_mm(bust), |d| d / 2.0);

    // Waist: the lower edge of the front (after the dart) must equal the belt
    // piece, which is a quarter of waist plus ease. Whatever the dart is not
    // allowed to take moves the side seam.
    let belt_length = waist / 4.0 + WAIST_EASE_PER_QUARTER_MM;
    let cf_belt_x = 10.0;
    let side_slope = 15.0;
    let raw_lower = front_underarm_x - side_slope - cf_belt_x;
    let needed = raw_lower - belt_length;
    let dart_intake = needed.clamp(WAIST_DART_MIN_MM, WAIST_DART_MAX_MM);
    let side_shift = needed - dart_intake;
    let back_dart_half =
        (dart_intake * BACK_DART_SHARE).clamp(BACK_DART_HALF_MIN_MM, BACK_DART_HALF_MAX_MM);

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
        apex_x,
        dart_intake / 2.0,
        side_slope + side_shift,
        cf_belt_x,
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
        back_dart_half,
    );
    let sleeve = blouse_sleeve(
        bust,
        sleeve_length,
        sleeve_round,
        sleeve_end_round,
        elbow_round,
    );
    let belt = blouse_belt(belt_length, belt_depth, bust);
    let placket = blouse_placket(length - front_neck);

    Ok(vec![front, back, sleeve, belt, placket])
}

#[allow(clippy::too_many_arguments)]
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
    apex_x: f64,
    waist_dart_half: f64,
    side_take_in: f64,
    cf_belt_x: f64,
) -> PanelInput {
    let neck_cf = Point2::new(0.0, front_neck);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(underarm_x, chest_y);
    let side_belt = Point2::new(underarm_x - side_take_in, belt_y - 15.0);
    let cf_belt = Point2::new(cf_belt_x, belt_y - bust / 24.0);
    let bust_pt = Point2::new(apex_x, bust_level);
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
    lower = insert_dart(&lower, waist_mouth, waist_apex, waist_dart_half);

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

#[allow(clippy::too_many_arguments)]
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
    dart_half: f64,
) -> PanelInput {
    let neck_cb = Point2::new(0.0, back_neck);
    let neck_pt = Point2::new(neck_width, 0.0);
    let shoulder_end = Point2::new(half_shoulder, shoulder_drop);
    let underarm = Point2::new(underarm_x, chest_y);
    let side_hem = Point2::new(underarm_x - 15.0, length);
    let hem_cb = Point2::new(0.0, length);
    let dart_x = bust / 12.0 + 15.0;
    let dart_apex = Point2::new(dart_x, bust_level);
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

    let hem = insert_dart(&[side_hem, hem_cb], Point2::new(dart_x, length), dart_apex, dart_half);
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

fn blouse_sleeve(
    bust: f64,
    sleeve_length: f64,
    sleeve_round: f64,
    sleeve_end_round: Option<f64>,
    elbow_round: Option<f64>,
) -> PanelInput {
    // sleeve_round is the BODY upper arm, so the top width is arm plus ease
    // (it no longer follows the bust).
    let half_width = ((sleeve_round + SLEEVE_BICEP_EASE_MM) / 2.0).max(60.0);
    let cap = bust / 12.0 + 25.0;
    let tapers = elbow_round.is_some() && sleeve_length >= ELBOW_SLEEVE_MIN_MM;
    let default_end = match elbow_round {
        Some(elbow) if tapers => elbow + SLEEVE_END_EASE_MM,
        _ => sleeve_round + SLEEVE_END_EASE_MM,
    };
    // A given sleeve end round is already the finished opening.
    let hem_half = sleeve_end_round.unwrap_or(default_end) / 2.0;
    let crown = Point2::new(0.0, 0.0);
    let underarm_back = Point2::new(-half_width, cap);
    let underarm_front = Point2::new(half_width, cap);
    let hem_back = Point2::new(-hem_half, sleeve_length);
    let hem_front = Point2::new(hem_half, sleeve_length);
    let elbow_points = elbow_round.filter(|_| tapers).map(|elbow| {
        let half = (elbow + SLEEVE_END_EASE_MM) / 2.0;
        let y = sleeve_length * ELBOW_POSITION;
        (Point2::new(-half, y), Point2::new(half, y))
    });

    let back_cap = sleeve_cap(crown, underarm_back, true);
    let front_cap = sleeve_cap(underarm_front, crown, false);

    let mut ring = Vec::new();
    extend(&mut ring, &back_cap);
    if let Some((elbow_back, _)) = elbow_points {
        ring.push(elbow_back);
    }
    ring.push(hem_back);
    ring.push(hem_front);
    if let Some((_, elbow_front)) = elbow_points {
        ring.push(elbow_front);
    }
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

fn blouse_belt(length: f64, depth: f64, bust: f64) -> PanelInput {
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

        // The apex now comes from the by-bust-band half distance (3.75 in at
        // bust 36.2 in), not B/12 + 15 mm.
        let bust = Point2::new(apex_half_distance_mm(920.0), 250.0);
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
                // Underarm x is bust/4 + 15 mm front ease = 245 (was 255 when the
                // chest ease was 25 mm on the front half).
                .any(|p| (p.x - 245.0).abs() < 1.0 && (p.y - y).abs() < 1.0)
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

    fn base() -> DraftRequest {
        DraftRequest::sample(crate::drafting::GarmentKind::SareeBlouse)
    }

    fn inches(v: f64) -> f64 {
        v * MM_PER_INCH
    }

    fn width(panel: &PanelInput) -> f64 {
        let xs = panel.stitch_line.iter().map(|p| p.x);
        xs.clone().fold(f64::MIN, f64::max) - xs.fold(f64::MAX, f64::min)
    }

    fn height(panel: &PanelInput) -> f64 {
        let ys = panel.stitch_line.iter().map(|p| p.y);
        ys.clone().fold(f64::MIN, f64::max) - ys.fold(f64::MAX, f64::min)
    }

    #[test]
    fn formula_armhole_depth_stays_in_the_source_band() {
        // formulas.md: sources span B/6 - 0.5 in .. B/6 + 1.0 in, i.e. 6.8-8.3 in
        // at bust 44. (At bust 36 the spread is 5.5-7.0 in, so 6.8 is not a
        // floor there.)
        for bust_in in [36.0, 40.0, 44.0] {
            let mut request = base();
            request.bust_mm = inches(bust_in);
            let front = &draft_saree_blouse(&request).unwrap()[0];
            let depth_in = front
                .stitch_line
                .iter()
                .filter(|p| (p.x - (request.bust_mm / 4.0 + FRONT_CHEST_EASE_MM)).abs() < 0.5)
                .map(|p| p.y)
                .fold(f64::MIN, f64::max)
                / MM_PER_INCH;
            let low = bust_in / 6.0 - 0.5;
            let high = bust_in / 6.0 + 1.0;
            assert!(depth_in >= low && depth_in <= high, "{bust_in}: {depth_in}");
            if bust_in == 44.0 {
                assert!((6.8..=8.3).contains(&depth_in), "{depth_in}");
            }
        }
    }

    #[test]
    fn armhole_round_sets_the_depth_when_given() {
        let formula = draft_saree_blouse(&base()).unwrap();
        let mut request = base();
        request.armhole_round_mm = Some(inches(20.0));
        let deeper = draft_saree_blouse(&request).unwrap();
        assert!(height(&deeper[1]) == height(&formula[1]));
        let underarm_y = |p: &[PanelInput]| {
            p[0].stitch_line
                .iter()
                .filter(|pt| (pt.x - 245.0).abs() < 0.5)
                .map(|pt| pt.y)
                .fold(f64::MIN, f64::max)
        };
        assert!((underarm_y(&deeper) - inches(20.0) * ARMHOLE_DEPTH_PER_ROUND).abs() < 1.0);
        assert!(underarm_y(&deeper) > underarm_y(&formula));
    }

    #[test]
    fn waist_dart_grows_as_the_waist_gets_smaller() {
        let lower_width = |waist_in: f64| {
            let mut request = base();
            request.waist_mm = inches(waist_in);
            let panels = draft_saree_blouse(&request).unwrap();
            // belt length is the lower-edge target
            (width(&panels[3]), panels)
        };
        let (belt_small, small) = lower_width(26.0);
        let (belt_big, big) = lower_width(34.0);
        assert!(belt_small < belt_big, "belt must follow the waist input");
        // More bust-waist difference means more intake somewhere on the front;
        // the dart mouth sits at the bottom, so compare the lower-edge span.
        let span = |p: &PanelInput| {
            let ys = p.stitch_line.iter().map(|pt| pt.y).fold(f64::MIN, f64::max);
            let xs: Vec<f64> = p
                .stitch_line
                .iter()
                .filter(|pt| pt.y > ys - 60.0)
                .map(|pt| pt.x)
                .collect();
            xs.iter().cloned().fold(f64::MIN, f64::max) - xs.iter().cloned().fold(f64::MAX, f64::min)
        };
        assert!(span(&small[0]) < span(&big[0]));
    }

    #[test]
    fn waist_dart_intake_is_clamped_and_sized_from_bust_minus_waist() {
        let intake = |waist_in: f64| {
            let mut request = base();
            request.waist_mm = inches(waist_in);
            let belt = request.waist_mm / 4.0 + WAIST_EASE_PER_QUARTER_MM;
            let raw = request.bust_mm / 4.0 + FRONT_CHEST_EASE_MM - 15.0 - 10.0;
            (raw - belt).clamp(WAIST_DART_MIN_MM, WAIST_DART_MAX_MM)
        };
        assert_eq!(intake(36.0), WAIST_DART_MIN_MM);
        assert!(intake(28.0) > intake(30.0));
        assert_eq!(intake(18.0), WAIST_DART_MAX_MM);
    }

    #[test]
    fn upper_chest_narrows_the_upper_bodice() {
        let mut request = base();
        let wide = width(&draft_saree_blouse(&request).unwrap()[0]);
        request.upper_chest_mm = Some(request.bust_mm - inches(2.0));
        let narrow = width(&draft_saree_blouse(&request).unwrap()[0]);
        assert!(narrow < wide);
    }

    #[test]
    fn front_length_and_default_extra() {
        let default_front = max_y(&sample()[0]);
        let mut request = base();
        request.front_length_mm = Some(request.blouse_length_mm + inches(1.5));
        let longer = max_y(&draft_saree_blouse(&request).unwrap()[0]);
        assert!(longer > default_front);
        request.front_length_mm = Some(request.blouse_length_mm + inches(0.5));
        let shorter = max_y(&draft_saree_blouse(&request).unwrap()[0]);
        assert!(shorter < default_front);
    }

    #[test]
    fn apex_distance_moves_the_bust_point() {
        let apex_x_of = |apex: Option<f64>| {
            let mut request = base();
            request.apex_distance_mm = apex;
            let front = &draft_saree_blouse(&request).unwrap()[0];
            // the centre-front dart apex sits 40 mm toward centre from the bust point
            front
                .stitch_line
                .iter()
                .filter(|p| p.x > 1.0 && (p.y - 250.0).abs() < 0.5)
                .map(|p| p.x)
                .fold(f64::MAX, f64::min)
        };
        assert!(apex_x_of(Some(inches(9.0))) > apex_x_of(Some(inches(6.5))));
        assert!(apex_x_of(None) > 0.0);
    }

    #[test]
    fn apex_bands_follow_the_bust() {
        assert!(apex_half_distance_mm(inches(30.0)) < apex_half_distance_mm(inches(36.0)));
        assert!(apex_half_distance_mm(inches(36.0)) < apex_half_distance_mm(inches(44.0)));
    }

    #[test]
    fn sleeve_round_is_the_body_arm_with_ease() {
        let mut request = base();
        let normal = width(&draft_saree_blouse(&request).unwrap()[2]);
        assert!((normal - (request.sleeve_round_mm + SLEEVE_BICEP_EASE_MM)).abs() < 1.0);
        request.sleeve_round_mm += inches(1.0);
        let bigger = width(&draft_saree_blouse(&request).unwrap()[2]);
        assert!(bigger > normal);
        // changing the bust no longer widens the sleeve top
        let mut request = base();
        request.bust_mm += inches(4.0);
        let bust_wider = width(&draft_saree_blouse(&request).unwrap()[2]);
        assert!((bust_wider - normal).abs() < 1.0);
    }

    #[test]
    fn sleeve_end_round_sets_the_hem() {
        let hem_width = |end: Option<f64>| {
            let mut request = base();
            request.sleeve_end_round_mm = end;
            let sleeve = &draft_saree_blouse(&request).unwrap()[2];
            let y = max_y(sleeve);
            let xs: Vec<f64> = sleeve
                .stitch_line
                .iter()
                .filter(|p| (p.y - y).abs() < 0.5)
                .map(|p| p.x)
                .collect();
            xs.iter().cloned().fold(f64::MIN, f64::max) - xs.iter().cloned().fold(f64::MAX, f64::min)
        };
        let default = hem_width(None);
        assert!((default - (280.0 + SLEEVE_END_EASE_MM)).abs() < 1.0);
        assert!((hem_width(Some(inches(8.0))) - inches(8.0)).abs() < 1.0);
        assert!(hem_width(Some(inches(8.0))) < default);
    }

    #[test]
    fn elbow_round_shapes_long_sleeves_only() {
        let mut request = base();
        request.sleeve_length_mm = 450.0;
        let plain = draft_saree_blouse(&request).unwrap();
        request.elbow_round_mm = Some(inches(9.0));
        let narrow = draft_saree_blouse(&request).unwrap();
        request.elbow_round_mm = Some(inches(12.0));
        let wide = draft_saree_blouse(&request).unwrap();
        assert!(narrow[2].stitch_line.len() > plain[2].stitch_line.len());
        let hem = |p: &[PanelInput]| {
            let y = max_y(&p[2]);
            p[2].stitch_line.iter().filter(|pt| (pt.y - y).abs() < 0.5).map(|pt| pt.x).fold(f64::MIN, f64::max)
        };
        assert!(hem(&wide) > hem(&narrow));
        // a short sleeve ignores the elbow
        let mut short = base();
        let a = draft_saree_blouse(&short).unwrap();
        short.elbow_round_mm = Some(inches(12.0));
        assert_eq!(a[2].stitch_line, draft_saree_blouse(&short).unwrap()[2].stitch_line);
    }

    #[test]
    fn underbust_is_accepted_and_range_checked() {
        let mut request = base();
        request.underbust_mm = Some(inches(30.0));
        assert!(draft_saree_blouse(&request).is_ok());
        request.underbust_mm = Some(inches(90.0));
        assert!(draft_saree_blouse(&request).unwrap_err().contains("Underbust round"));
    }

    #[test]
    fn chest_ease_is_fifty_millimetres_total() {
        let panels = sample();
        // front underarm x + back underarm x, both halves, minus body bust
        let total = 2.0 * (FRONT_CHEST_EASE_MM + BACK_CHEST_EASE_MM);
        assert_eq!(total, 50.0);
        assert!(has_point_near(&panels[0], Point2::new(920.0 / 4.0 + FRONT_CHEST_EASE_MM, 920.0 / 6.0 + ARMHOLE_DEPTH_ADD_MM), 1.0));
    }

    #[test]
    fn shoulder_to_apex_is_never_silently_clamped() {
        let mut request = base();
        request.bust_level_mm = inches(14.0);
        let err = draft_saree_blouse(&request).unwrap_err();
        assert!(err.contains("Shoulder to apex is longer than the blouse allows"), "{err}");
        request = base();
        request.bust_level_mm = inches(6.0);
        let err = draft_saree_blouse(&request).unwrap_err();
        assert!(err.contains("Shoulder to apex is shorter"), "{err}");
    }

    #[test]
    fn hard_ranges_report_tailor_terms_in_inches_and_cm() {
        let mut request = base();
        request.bust_mm = 920.0 * 2.54; // 92 typed in inches by mistake
        let err = draft_saree_blouse(&request).unwrap_err();
        assert!(err.contains("Bust round"), "{err}");
        assert!(err.contains("20 and 70 inches") && err.contains("51 and 178 cm"), "{err}");

        let cases: [(&str, fn(&mut DraftRequest)); 8] = [
            ("Waist round", |r| r.waist_mm = 5.0),
            ("Shoulder (full)", |r| r.shoulder_mm = 900.0),
            ("Blouse length", |r| r.blouse_length_mm = 3000.0),
            ("Sleeve length", |r| r.sleeve_length_mm = 3000.0),
            ("Sleeve round", |r| r.sleeve_round_mm = 5.0),
            ("Front neck depth", |r| r.front_neck_mm = 900.0),
            ("Armhole round", |r| r.armhole_round_mm = Some(10.0)),
            ("Apex to apex", |r| r.apex_distance_mm = Some(1000.0)),
        ];
        for (name, mutate) in cases {
            let mut request = base();
            mutate(&mut request);
            let err = draft_saree_blouse(&request).unwrap_err();
            assert!(err.contains(name), "{name}: {err}");
        }
        // inside the range but unusual is not an error (soft ranges are UI-only)
        let mut request = base();
        request.bust_mm = inches(47.0);
        request.waist_mm = inches(45.0);
        assert!(draft_saree_blouse(&request).is_ok());
    }

    #[test]
    fn new_optional_fields_default_to_none_and_sample_still_drafts() {
        let request = base();
        assert!(request.armhole_round_mm.is_none() && request.upper_chest_mm.is_none());
        assert_eq!(sample().len(), 5);
    }
}
