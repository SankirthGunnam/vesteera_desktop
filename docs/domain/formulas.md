# Drafting formulas (2026-12-25)
All lengths in inches unless noted; B = body bust round, W = waist round. "Vesteera" = rust/src/drafting/blouse.rs (mm). Sources disagree; the table shows the spread. Nothing here is a standard.

## Armhole depth (neck-point level down to underarm line)
| Source | Formula | B=30 | B=36 | B=44 |
|---|---|---|---|---|
| S9 | <=30: B/5; 30-35.5: B/4 - B/15; >=35.5: B/6 | 6.0 | 6.0 | 7.3 |
| S7 back | B/6 + 0.5 | 5.5 | 6.5 | 7.8 |
| S8 back | B/6 - 0.5 | 4.5 | 5.5 | 6.8 |
| S10 | (B/6 + 1.5) - 0.5 | 6.0 | 7.0 | 8.3 |
| **Vesteera** | B/4 - 40 mm (= B/4 - 1.57) | 5.9 | 7.4 | 9.4 |
Finding: sources span about 5.5-7.0 at B=36 and grow like B/6. Vesteera is at the top at 36 and 1-2 in deeper than every source at 44, because B/4 grows too fast. Too-low armholes make sleeves cut in and riding up (S12). **Recommend B/6 + 0.5 in (S7)** [Judgement: middle of the spread].

## Chest-line ease (width of half panel at the underarm line)
| Source | Rule | Total ease over body bust |
|---|---|---|
| S7 | B/4 + 0.5 per half panel, 4 half panels | +2 in |
| S10 | back measure + 1.5 | about +3 (not directly comparable) |
| S9 | B/4 + 1.75 | +7 (includes seam/inlay; not comparable) |
| S4 | "looser fit: add ~1 in" to body numbers | |
| **Vesteera** | front B/4 + 25 mm, back B/4 + 15 mm, x2 | +80 mm = +3.15 in |
Finding: Vesteera is at the loose end; stitch-line only. Blouses are meant fitted ("second skin", S14). Suggest +50 mm (2 in) total, e.g. 15 mm front half, 10 mm back half, then widen by fitting. [Judgement; verify].

## Shoulder
S6: half shoulder - 1.5 in. S7: half + 0.5 (incl. seam). S8: half - 0.5 (back), half - 1 (front). S10: half + 0.25. S9: half. **Vesteera: half exactly.** The spread (-1.5 to +0.5) mostly reflects whether the number is "bone to bone" and whether seam is included. Vesteera uses it consistently with full shoulder; it is fine provided the label says bone-to-bone and the default shoulders are not large (sample is 15 in at bust 36; S3 has 13.5). Shoulder slope: 0.75-1.5 in (S7 1.5 in front, 0.5 back; S8 0.25; S9 1 cm); Vesteera max(B/36, 25 mm) = 1 in at B=36: fine.

## Neck
Width: B/12 (S9, S7 + 0.5 in, S8). Vesteera B/12 + 15 mm: fine. Depth: S6 standards front 8, back 5.5; S10 back 8; S8 back 7. These are deep/design values. Vesteera default front B/8 (4.5 at 36), back B/12 (3.0): a basic round neck; shallow against the textbooks. Depth is a style input.

## Bust point / darts
- Point length S9: B/4 + 2 cm (9.8 in at B=36). Vesteera does not derive it; it takes "bust level" as input (sample 250 mm = 9.8 in): consistent.
- Apex half-distance from centre front by bust band (S6): 3.25 (30-32), 3.5, 3.75, 4, 4.25 (42-44). Vesteera fixes it at B/12 + 15 mm (3.6 at B=36): close, never user-adjustable.
- Dart intake: S10 by (B-W): <4 in: 1 in, >4: 2, >6: 3 (gaps at the thresholds); S9: 3 cm up to 90 cm, 4 cm above. **Vesteera waist dart is a fixed 30 mm regardless of B-W.** Unsound: waist only feeds belt length (W/4 per piece, no ease), so front/back lower edge widths and belt length mismatch whenever B-W differs from the sample (92-72 cm). Waist should size the dart intakes.

## Sleeve
Cap height: S9 B/12 + 2 cm; S7 B/8 - 0.5; S8 B/8 - 0.75. Vesteera B/12 + 25 mm = 4.0 in at 36 (S7: 4.0, S8: 3.75, S9: 3.8): fine. Top half-width: S8 B/6 + 1 per half-sleeve (7 in at 36; full 14). Vesteera B/4 - 40 mm = 7.4: slightly wide, fine. Hem: Vesteera = sleeve round / 2 per side with zero ease (circumference exactly equals input). S7: girth/2 + inlay. Bicep needs +1 to +1.5 in ease [Judgement]: sleeve round must be treated as a body measure.
S9 rule to reuse: each armhole curve (front, back) should measure about half the armhole round (+/- 0.5 cm) and the cap about armhole + ease (front armhole +1 cm). Vesteera computes no armhole length, so it cannot check against a measured armhole round.

## Allowances (S6 in inches / S9 in cm)
Neck 1/4 in / 0.5 cm; armhole 1/2 in / 1 cm; shoulder 1/2 in / 1.5 cm; side seam 1.5 in / 2-2.5 cm (this is the let-out margin, S4: 1-2 in); hem 1/2 in; centre front 1/4 in / 1 cm.

Verify with a practising tailor: armhole depth rule, ease at chest, waist dart sizing, sleeve hem ease.
