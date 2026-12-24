//! Measurement-to-pattern operations the studio calls from Dart.

use crate::drafting::{generate_garment as draft, DraftRequest, GarmentKind};
use crate::panel::PanelInput;

/// Starting measurements for a garment, in millimetres.
#[flutter_rust_bridge::frb(sync)]
pub fn sample_draft_request(garment: GarmentKind) -> DraftRequest {
    DraftRequest::sample(garment)
}

/// Draft stitch-line panels from body and style measurements.
#[flutter_rust_bridge::frb(sync)]
pub fn generate_garment(request: DraftRequest) -> Result<Vec<PanelInput>, String> {
    draft(&request)
}
