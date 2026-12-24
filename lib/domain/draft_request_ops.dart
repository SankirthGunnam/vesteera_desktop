import 'package:vesteera_desktop/src/rust/drafting.dart';

/// Copies for the generated measurement request.
extension DraftRequestOps on DraftRequest {
  DraftRequest copyWith({
    GarmentKind? garment,
    double? bustMm,
    double? waistMm,
    double? hipMm,
    double? shoulderMm,
    double? blouseLengthMm,
    double? bustLevelMm,
    double? sleeveLengthMm,
    double? sleeveRoundMm,
    double? frontNeckMm,
    double? backNeckMm,
    double? armholeDepthMm,
    double? skirtLengthMm,
    int? kaliCount,
    double? gheraMm,
    double? waistEaseMm,
    int? panelCount,
    double? beltWidthMm,
    double? kameezLengthMm,
    double? acrossBackMm,
    double? slitLengthMm,
  }) {
    return DraftRequest(
      garment: garment ?? this.garment,
      bustMm: bustMm ?? this.bustMm,
      waistMm: waistMm ?? this.waistMm,
      hipMm: hipMm ?? this.hipMm,
      shoulderMm: shoulderMm ?? this.shoulderMm,
      blouseLengthMm: blouseLengthMm ?? this.blouseLengthMm,
      bustLevelMm: bustLevelMm ?? this.bustLevelMm,
      sleeveLengthMm: sleeveLengthMm ?? this.sleeveLengthMm,
      sleeveRoundMm: sleeveRoundMm ?? this.sleeveRoundMm,
      frontNeckMm: frontNeckMm ?? this.frontNeckMm,
      backNeckMm: backNeckMm ?? this.backNeckMm,
      armholeDepthMm: armholeDepthMm ?? this.armholeDepthMm,
      skirtLengthMm: skirtLengthMm ?? this.skirtLengthMm,
      kaliCount: kaliCount ?? this.kaliCount,
      gheraMm: gheraMm ?? this.gheraMm,
      waistEaseMm: waistEaseMm ?? this.waistEaseMm,
      panelCount: panelCount ?? this.panelCount,
      beltWidthMm: beltWidthMm ?? this.beltWidthMm,
      kameezLengthMm: kameezLengthMm ?? this.kameezLengthMm,
      acrossBackMm: acrossBackMm ?? this.acrossBackMm,
      slitLengthMm: slitLengthMm ?? this.slitLengthMm,
    );
  }
}
