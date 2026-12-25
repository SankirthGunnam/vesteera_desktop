//! Measurement-to-pattern drafting for Indian boutique garments.
//!
//! Formulas follow published Indian trade methods: NIMI blouse with yoke,
//! kali lehengas, panelled saree petticoats, and the NIMI ladies' kameez.
//! Generated panels are stitch lines; seam allowance is added later by
//! [`crate::panel::build_panel`]. After generation the drafter can still move
//! vertices, because a formula armhole is a starting point, not a fitting.

mod blouse;
mod curves;
mod kameez;
mod lehenga;
mod petticoat;

use crate::geometry::Point2;
use crate::panel::{GrainLine, Notch, PanelInput};

pub use blouse::draft_saree_blouse;
pub use kameez::draft_kameez;
pub use lehenga::draft_lehenga;
pub use petticoat::draft_petticoat;

/// Garments the measurement form can draft.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum GarmentKind {
    SareeBlouse,
    Lehenga,
    Petticoat,
    Kameez,
}

/// Body and style numbers entered on the measurement form, in millimetres.
///
/// A zero optional field means "use the drafting formula". The saree-blouse
/// fields typed `Option<f64>` use `None` for "derive by formula".
#[derive(Clone, Debug, PartialEq)]
pub struct DraftRequest {
    pub garment: GarmentKind,
    pub bust_mm: f64,
    pub waist_mm: f64,
    pub hip_mm: f64,
    pub shoulder_mm: f64,
    pub blouse_length_mm: f64,
    /// Shoulder (neck point) to apex: the length from the shoulder-neck point
    /// straight down to the fullest bust point. Not a level on the body; the
    /// field keeps its old name so saved files still load.
    pub bust_level_mm: f64,
    pub sleeve_length_mm: f64,
    /// Saree blouse: BODY upper-arm round (bicep), not the sleeve hem.
    pub sleeve_round_mm: f64,
    pub front_neck_mm: f64,
    pub back_neck_mm: f64,
    pub armhole_depth_mm: f64,
    pub skirt_length_mm: f64,
    pub kali_count: u32,
    pub ghera_mm: f64,
    pub waist_ease_mm: f64,
    pub panel_count: u32,
    pub belt_width_mm: f64,
    pub kameez_length_mm: f64,
    pub across_back_mm: f64,
    pub slit_length_mm: f64,
    /// Saree blouse: whole armhole round. Sets armhole depth when present.
    pub armhole_round_mm: Option<f64>,
    /// Saree blouse: round of the chest above the bust. Narrows the upper bodice.
    pub upper_chest_mm: Option<f64>,
    /// Saree blouse: shoulder-neck point over the bust to the front hem.
    pub front_length_mm: Option<f64>,
    /// Saree blouse: distance between the two bust points (apex to apex).
    pub apex_distance_mm: Option<f64>,
    /// Saree blouse: arm round at the elbow, for 3/4 and full sleeves.
    pub elbow_round_mm: Option<f64>,
    /// Saree blouse: finished sleeve opening round, including loose room.
    pub sleeve_end_round_mm: Option<f64>,
    /// Saree blouse: round under the bust. Accepted and range-checked; the
    /// current yoke draft does not use it (reserved for princess/katori styles).
    pub underbust_mm: Option<f64>,
}

impl DraftRequest {
    /// NIMI sample body, used as the form's starting values.
    pub fn sample(garment: GarmentKind) -> Self {
        Self {
            garment,
            bust_mm: 920.0,
            waist_mm: 720.0,
            hip_mm: 960.0,
            shoulder_mm: 380.0,
            blouse_length_mm: 380.0,
            bust_level_mm: 250.0,
            sleeve_length_mm: 250.0,
            sleeve_round_mm: 280.0,
            front_neck_mm: 0.0,
            back_neck_mm: 0.0,
            armhole_depth_mm: 0.0,
            skirt_length_mm: 1050.0,
            kali_count: 12,
            ghera_mm: 3600.0,
            waist_ease_mm: 40.0,
            panel_count: 8,
            belt_width_mm: 75.0,
            kameez_length_mm: 1020.0,
            across_back_mm: 350.0,
            slit_length_mm: 0.0,
            armhole_round_mm: None,
            upper_chest_mm: None,
            front_length_mm: None,
            apex_distance_mm: None,
            elbow_round_mm: None,
            sleeve_end_round_mm: None,
            underbust_mm: None,
        }
    }
}

/// Draft the requested garment into stitch-line panels.
pub fn generate_garment(request: &DraftRequest) -> Result<Vec<PanelInput>, String> {
    match request.garment {
        GarmentKind::SareeBlouse => draft_saree_blouse(request),
        GarmentKind::Lehenga => draft_lehenga(request),
        GarmentKind::Petticoat => draft_petticoat(request),
        GarmentKind::Kameez => draft_kameez(request),
    }
}

pub(crate) fn require_positive(name: &str, value: f64) -> Result<f64, String> {
    if value.is_finite() && value > 0.0 {
        Ok(value)
    } else {
        Err(format!("{name} must be greater than zero"))
    }
}

pub(crate) fn or_formula(override_mm: f64, formula: f64) -> f64 {
    if override_mm.is_finite() && override_mm > 0.0 {
        override_mm
    } else {
        formula
    }
}

pub(crate) fn panel(
    id: &str,
    name: &str,
    mut stitch_line: Vec<Point2>,
    cut_count: u32,
    fold_line: Option<Vec<Point2>>,
    notches: Vec<Notch>,
) -> PanelInput {
    stitch_line = curves::dedupe_closed(stitch_line);
    let bounds = bounds_of(&stitch_line);
    let grainline = Some(GrainLine {
        start: Point2::new(bounds.2, bounds.1 + 20.0),
        end: Point2::new(bounds.2, bounds.3 - 20.0),
    });
    PanelInput {
        id: id.to_string(),
        name: name.to_string(),
        stitch_line,
        seam_allowance_mm: 10.0,
        notches,
        grainline,
        fold_line,
        label: None,
        cut_count,
        mirror: false,
    }
}

fn bounds_of(points: &[Point2]) -> (f64, f64, f64, f64) {
    let mut min_x = f64::MAX;
    let mut min_y = f64::MAX;
    let mut max_x = f64::MIN;
    let mut max_y = f64::MIN;
    for point in points {
        min_x = min_x.min(point.x);
        min_y = min_y.min(point.y);
        max_x = max_x.max(point.x);
        max_y = max_y.max(point.y);
    }
    let mid_x = (min_x + max_x) / 2.0;
    (min_x, min_y, mid_x, max_y)
}

pub(crate) fn notch(t: f64, id: &str) -> Notch {
    Notch {
        t: t.clamp(0.0, 1.0),
        id: id.to_string(),
    }
}
