//! Kali (panelled) lehenga: identical trapezoid panels plus a waistband.

use super::{panel, require_positive, DraftRequest};
use crate::geometry::Point2;
use crate::panel::PanelInput;

/// Draft one kali and the waistband. Cut count carries the kali total.
pub fn draft_lehenga(request: &DraftRequest) -> Result<Vec<PanelInput>, String> {
    let waist = require_positive("Waist", request.waist_mm)?;
    let length = require_positive("Lehenga length", request.skirt_length_mm)?;
    let ghera = require_positive("Ghera", request.ghera_mm)?;
    let kalis = request.kali_count.max(4);
    let ease = request.waist_ease_mm.max(0.0);
    let belt = if request.belt_width_mm > 0.0 {
        request.belt_width_mm
    } else {
        40.0
    };

    let top = (waist + ease) / kalis as f64;
    let bottom = ghera / kalis as f64;
    if bottom <= top {
        return Err("Ghera must be wider than the eased waist".to_string());
    }

    let kali = kali_panel(top, bottom, length, kalis);
    let waistband = panel(
        "lehenga-waistband",
        "Lehenga waistband",
        vec![
            Point2::new(0.0, 0.0),
            Point2::new(waist + ease + 40.0, 0.0),
            Point2::new(waist + ease + 40.0, belt),
            Point2::new(0.0, belt),
        ],
        1,
        None,
        vec![],
    );

    Ok(vec![kali, waistband])
}

fn kali_panel(top: f64, bottom: f64, length: f64, kalis: u32) -> PanelInput {
    let half_top = top / 2.0;
    let half_bottom = bottom / 2.0;
    // Slight hem curve so joined kalis make a round sweep.
    let hem_lift = 8.0;
    let ring = vec![
        Point2::new(-half_top, 0.0),
        Point2::new(half_top, 0.0),
        Point2::new(half_bottom, length - hem_lift),
        Point2::new(half_bottom * 0.5, length),
        Point2::new(-half_bottom * 0.5, length),
        Point2::new(-half_bottom, length - hem_lift),
    ];
    let mut kali = panel(
        "lehenga-kali",
        "Lehenga kali",
        ring,
        kalis,
        None,
        vec![],
    );
    kali.grainline = Some(crate::panel::GrainLine {
        start: Point2::new(0.0, 30.0),
        end: Point2::new(0.0, length - 30.0),
    });
    kali.label = Some(format!("Lehenga kali\nCut {kalis}"));
    kali
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::drafting::GarmentKind;

    #[test]
    fn kali_widths_follow_waist_and_ghera() {
        let request = DraftRequest::sample(GarmentKind::Lehenga);
        let panels = draft_lehenga(&request).unwrap();
        assert_eq!(panels.len(), 2);
        assert_eq!(panels[0].cut_count, 12);
        let top = panels[0].stitch_line[1].x - panels[0].stitch_line[0].x;
        let expected_top = (request.waist_mm + request.waist_ease_mm) / 12.0;
        assert!((top - expected_top).abs() < 1e-6);
    }

    #[test]
    fn ghera_narrower_than_waist_is_rejected() {
        let mut request = DraftRequest::sample(GarmentKind::Lehenga);
        request.ghera_mm = 100.0;
        assert!(draft_lehenga(&request).is_err());
    }
}
