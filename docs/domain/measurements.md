# Measurements: saree blouse (2026-12-25)

Body vs garment vs pattern: everything here is a **body** measurement unless stated. Tailors think in inches (quarters/eighths). Store mm, show inches by default.
How taken (common to all): stand straight, relaxed, breathe normally; soft tape, snug but not tight (two fingers fit); over the bra/innerwear the customer will actually wear (padded or not, ask); measure twice; someone else takes back measurements. [Source S4, S11, S14] ("Measure over the right bra, not a T-shirt": S14.)

## Critical set (fit fails without these)
| # | Tailor label | Definition | Source note |
|---|---|---|---|
| 1 | Bust round | Level tape round fullest bust and widest back | S1,S4,S11 [Convention] |
| 2 | Waist round | Natural waist (bend sideways, crease) = where blouse band sits | S4 [Source]; S1 "just above waist" |
| 3 | Shoulder (full) | Shoulder tip to shoulder tip across back | S4,S11,S1 [Convention] |
| 4 | Blouse length (back) | Shoulder/neck point down over the back to where blouse ends | S1,S4,S10 [Convention]. Start point varies: "top of shoulder near the neck" (S4) vs "centre of shoulder" (S1). Pick neck-point start |
| 5 | Sleeve length | Shoulder tip down the arm to where sleeve ends | S1,S2 [Convention] |
| 6 | Sleeve round | Arm round (bicep, loose). See ambiguity below | S1,S6,S11 |
| 7 | Armhole round | Whole armscye with tape | S2,S6,S11 [Convention]; reference for sleeve cap |
| 8 | Shoulder to apex ("point length") | Shoulder/neck point down to bust peak | S9,S10,S11 |
| 9 | Front neck depth | Neck point down the front to neckline bottom | S1 |
| 10 | Back neck depth | Neck point down the back to neckline bottom | S1 |

## Advanced (offer, collapsed by default)
Upper chest round (S3 chart, competitor); Front length (separately from back; S9 lists both, S8 sample back 14 / front 15.5); Apex to apex (S9,S10); Across back (S9); Underbust (S2,S5,S11) needed for princess/katori/padded; Elbow round (competitor "Mid hand round"; needed for 3/4 and full sleeves, [Judgement]); Sleeve end round; Arm length to wrist (full sleeve); Neck round (S11).

## Ambiguities in tailor terms
1. **Chest vs bust.** Competitor shows "Center chest" (probably bust) and "Upper chest". Some blogs list chest, bust and underbust as three rings (S6). Use "Bust round" for the fullest ring and "Upper chest" for the ring above. [Judgement; verify]
2. **Sleeve round.** S1/S6/S11 take it at the fullest upper arm; Vesteera's Rust uses it as the sleeve *hem* circumference. For short sleeves the end is on the bicep, so they coincide; for elbow/3-4 sleeves they do not. S3 shows bicep 11-15 and arm-end 9.5-13 as separate numbers. Ask bicep as critical, "sleeve end round" as advanced (default = derived).
3. **Blouse length.** Back vs front: front is cut longer by the bust curve; S8: 14 vs 15.5. Vesteera adds a flat 15 mm.
4. **Shoulder.** Bone to bone. Drafts subtract 0.5 to 1.5 in for the sleeve joint (see formulas.md).

## Ranges (inches / cm). Sane = no warning. Hard = impossible, block.
Basis: S11 vendor validation ranges, S3/S4 charts, otherwise [Judgement]. cm = in x 2.54 rounded.
| Field | Sane in | Sane cm | Hard in | Hard cm | Basis |
|---|---|---|---|---|---|
| Bust round | 28-46 | 71-117 | 20-70 | 51-178 | S11 28-44; rest J |
| Upper chest | 26-44 | 66-112 | 18-66 | 46-168 | S3 33-43 garment; J |
| Waist round | 24-42 | 61-107 | 18-70 | 46-178 | S11 24-38; J |
| Underbust | 24-40 | 61-102 | 18-64 | 46-163 | S11 26-38 |
| Shoulder | 12-16.5 | 30-42 | 8-22 | 20-56 | S11 12-16 |
| Blouse length (back) | 12-20 | 30-51 | 8-36 | 20-91 | S11 12-24 front, 14-16 back; S1 14-17 |
| Sleeve length | 0-22 (0 = sleeveless) | 0-56 | 0-26 | 0-66 | S11 2-22 |
| Sleeve round (bicep) | 9-16 | 23-41 | 6-24 | 15-61 | S11 10-16, S3 11-15 |
| Armhole round | 14-20 | 36-51 | 10-26 | 25-66 | S11 14-18, S3 15-21 |
| Shoulder to apex | 8-11.5 | 20-29 | 6-15 | 15-38 | S11 8-11 |
| Apex to apex | 6-9 | 15-23 | 4-11 | 10-28 | S6 table (half-distance 3.25-4.25 in) |
| Front neck depth | 3-10 | 8-25 | 1-14 | 2.5-36 | S11 3-10 |
| Back neck depth | 1-10 | 2.5-25 | 0.5-14 | 1-36 | S11 1-10 |
| Elbow round | 9-14 | 23-36 | 6-20 | 15-51 | J |

## Cross-checks (warn, never block) [Judgement unless noted]
- Upper chest should be 0-4 in less than bust (S3: 2).
- Bust - waist: warn if waist > bust + 1 or bust - waist > 12.
- Shoulder / bust between 0.30 and 0.45 (S3 charts 0.34-0.37; S11 sample 0.375).
- Armhole round / bust between 0.38 and 0.56 (S3: 0.46-0.47).
- Bicep (sleeve round) must be smaller than armhole round; warn if bicep > 0.8 x armhole.
- Front neck depth must be < shoulder-to-apex - 2 in (neck must stay clear of the bust point); error if >=.
- Blouse length (back) >= armhole depth + 3 in (armhole depth = formula, see formulas.md).
- Front length >= back length; typical +0.5 to +1.5 in (S8: +1.5).
- Sleeve length > 12 in with no elbow round: nudge "full/3-4 sleeve needs elbow round".
- Apex to apex > bust/4: warn.

Verify with a practising tailor: see decisions.md.
