import 'package:vesteera_desktop/src/rust/drafting.dart';

/// Copies for the generated measurement request.
///
/// The optional blouse fields cannot be cleared back to null through
/// [copyWith]; build a new [DraftRequest] for that.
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
    double? armholeRoundMm,
    double? upperChestMm,
    double? frontLengthMm,
    double? apexDistanceMm,
    double? elbowRoundMm,
    double? sleeveEndRoundMm,
    double? underbustMm,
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
      armholeRoundMm: armholeRoundMm ?? this.armholeRoundMm,
      upperChestMm: upperChestMm ?? this.upperChestMm,
      frontLengthMm: frontLengthMm ?? this.frontLengthMm,
      apexDistanceMm: apexDistanceMm ?? this.apexDistanceMm,
      elbowRoundMm: elbowRoundMm ?? this.elbowRoundMm,
      sleeveEndRoundMm: sleeveEndRoundMm ?? this.sleeveEndRoundMm,
      underbustMm: underbustMm ?? this.underbustMm,
    );
  }
}
