//! Saree petticoat drafted as identical panels plus a drawstring belt.

use super::{panel, require_positive, DraftRequest};
use crate::geometry::Point2;
use crate::panel::PanelInput;

/// Draft one petticoat panel and the waist belt.
pub fn draft_petticoat(request: &DraftRequest) -> Result<Vec<PanelInput>, String> {
    let waist = require_positive("Waist", request.waist_mm)?;
    let hip = require_positive("Hip", request.hip_mm)?;
    let length = require_positive("Petticoat length", request.skirt_length_mm)?;
    let panels_n = request.panel_count.max(6);
    let ease = request.waist_ease_mm.max(0.0);
    let belt = if request.belt_width_mm > 0.0 {
        request.belt_width_mm
    } else {
        75.0
    };
    let panel_length = (length - belt).max(length * 0.8);
    let hip_depth: f64 = 180.0;
    let top = (waist + ease) / panels_n as f64;
    let hip_width = (hip + ease) / panels_n as f64;
    // Continue the waist-to-hip flare to the hem.
    let flare = (hip_width - top) / hip_depth.max(1.0);
    let hem = hip_width + flare * (panel_length - hip_depth).max(0.0);

    let half_top = top / 2.0;
    let half_hip = hip_width / 2.0;
    let half_hem = hem / 2.0;
    let ring = vec![
        Point2::new(-half_top, 0.0),
        Point2::new(half_top, 0.0),
        Point2::new(half_hip, hip_depth.min(panel_length - 10.0)),
        Point2::new(half_hem, panel_length),
        Point2::new(-half_hem, panel_length),
        Point2::new(-half_hip, hip_depth.min(panel_length - 10.0)),
    ];
    let mut body = panel(
        "petticoat-panel",
        "Petticoat panel",
        ring,
        panels_n,
        None,
        vec![],
    );
    body.grainline = Some(crate::panel::GrainLine {
        start: Point2::new(0.0, 20.0),
        end: Point2::new(0.0, panel_length - 20.0),
    });
    body.label = Some(format!("Petticoat panel\nCut {panels_n}"));

    let waistband = panel(
        "petticoat-belt",
        "Petticoat belt",
        vec![
            Point2::new(0.0, 0.0),
            Point2::new(waist + ease + 50.0, 0.0),
            Point2::new(waist + ease + 50.0, belt),
            Point2::new(0.0, belt),
        ],
        1,
        Some(vec![
            Point2::new(0.0, belt / 2.0),
            Point2::new(waist + ease + 50.0, belt / 2.0),
        ]),
        vec![],
    );

    Ok(vec![body, waistband])
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::drafting::GarmentKind;

    #[test]
    fn petticoat_uses_the_requested_panel_count() {
        let mut request = DraftRequest::sample(GarmentKind::Petticoat);
        request.panel_count = 8;
        let panels = draft_petticoat(&request).unwrap();
        assert_eq!(panels[0].cut_count, 8);
        assert_eq!(panels[1].name, "Petticoat belt");
    }
}
