# Decisions log (newest first)

## 2026-12-25 PROPOSED: Style catalogue and Style step structure
Status: **Proposed**. Tailor verification: **not done**. Full detail: `styles.md`.
1. **Question:** Where do katori, princess, anarkali, etc. appear, how many variations exist, and which do we build first?
2. **Options:** (a) one flat list of named styles per garment; (b) independent style axes plus named presets that set several axes; (c) free-text only.
3. **Decision (proposed): (b).** Reason: styles combine (a blouse has ~15 million paper combinations over 8 axes); presets match how customers ask; axes match how the drafter works. Confidence: medium-high for structure, low for exact option lists.
4. **Counts:** 29 axes, 197 listed options (166 unique, since neck and sleeve lists are shared blouse/kurta): 81 geometry (A), 115 parameter (B), 1 surface (C). About 50 presets. Surface finishes are never enumerated.
5. **V1:** 93 unique A/B options but only 7 new geometry engines (princess, full katori, circular lehenga, anarkali panels, churidar, Patiala, fishcut petticoat); half katori (current yoke draft) and kali lehenga and N-panel petticoat already exist.
6. **Corrections to earlier notes:** "katori" has two meanings (half = yoke, full = bias cups); the current Rust blouse is a half katori. Blouse styles sets in decisions item 9 above are extended by styles.md.
7. **Rust vs UI:** UI: Style step, presets, greyed "coming soon" options, "needed for this style" chips. Rust: new `DraftRequest` style enums (garment-specific), neck width and shape parameter, sleeveless sleeve, circular and anarkali/churidar/patiala engines.
8. **Verify with a practising tailor:** the 8 style questions at the end of styles.md section 8.

## 2026-12-25 PROPOSED: Saree blouse measurement form redesign (guided form)
Status: **Proposed**, awaiting developer agreement. Tailor verification: **not done**.

### 1. Question
Which measurements should the guided blouse form ask, in what words, with what tips, ranges, defaults, size templates, and which should drive the drafting?

### 2. What the trade does
Online made-to-measure forms and drafts converge on ~9-10 essentials: bust, waist, shoulder, blouse length, sleeve length, sleeve round, armhole round, front and back neck depth, plus shoulder-to-apex for darts/princess [S11, S6, S9, S10, S12]. Real tailors take ~10 measurements and still cut a trial blouse [S14]. No standard size chart exists; three brands use three meanings of "size N" [sizing.md]. The competitor's list (length, center chest, upper chest, shoulder finishing, sleeve length/round, mid hand round, front/back neck height, waist, front dart point, arm hole round, full shoulder, chest height) matches this set; it adds upper chest and elbow round.

### 3. Options
A. Mirror the competitor's 14 fields on one screen. Complete, but intimidating; several are rarely used and hard to measure.
B. **Critical 10 on screen, advanced 6 behind "More measurements"**, progress counts critical only. Fast for tailors, complete for fit.
C. Only 5 (bust, waist, shoulder, length, sleeve) and derive the rest. Fast, but fit risk on armhole/dart height.

### 4. Recommendation: B. Confidence: medium (set is [Convention], 4+ sources; labels/tips/ranges partly [Judgement])

### 5. Field spec

Unit shown: inches default (cm toggle). "Round" = circumference. Tips are for the hint under the field (<=140 chars).

**Critical (counted in "N of 10")**
| # | Label | Tip (chars) | Blank default | Drafting role |
|---|---|---|---|---|
| 1 | Bust round | Tape level round the fullest bust and back, over the bra she will wear. Snug, not tight. (92) | blank | **Primary driver of all widths** (chest line, armhole depth, neck width, sleeve cap) |
| 2 | Waist round | Natural waist where the blouse will end: bend sideways, tape in the crease. Do not pull in. (91) | blank | Drives lower width, belt length and waist-dart size (needs Rust change) |
| 3 | Shoulder (full) | Across the back from one shoulder tip to the other. Stand relaxed; someone else measures. (90) | blank | Shoulder length (half each side) |
| 4 | Blouse length (back) | From the shoulder-neck point straight down the back to where the blouse should end. (84) | blank | Back length; front = back + front-length extra |
| 5 | Sleeve length | From the shoulder tip down the arm, slightly bent, to where the sleeve should end. (84) | blank (0 = sleeveless) | Sleeve length |
| 6 | Sleeve round | Round the fullest upper arm, loose enough for two fingers. (59) | blank | Sleeve top width (cap/bicep line) |
| 7 | Armhole round | Tape all the way round the arm opening: over the shoulder, under the armpit, back up. (86) | blank | Primary for armhole depth and cap (when present); else B/6 + 0.5 in |
| 8 | Shoulder to apex | From the shoulder-neck point straight down over the fullest bust point. (73) | blank | Bust-point height (dart apex) |
| 9 | Front neck depth | From the shoulder-neck point straight down the front to where the neckline bottom will be. (92) | 5 in (style default) | Front neck cut |
| 10 | Back neck depth | From the shoulder-neck point straight down the back to the bottom of the back neckline. (88) | 4 in (style default) | Back neck cut |

Neck defaults are [Judgement, low]: between Vesteera's current 4.5/3 and the textbook 8/5.5 [S6]. They are style choices; use neck-shape presets (below).

**Advanced ("More measurements", all optional, blank means formula)**
| Label | Tip | Role |
|---|---|---|
| Upper chest round | Round the chest above the bust, just under the armpits, level at the back. (76) | Narrow upper bodice; formula bust - 2 in (S3) |
| Front length | From the shoulder-neck point over the bust point down to the front hem. (71) | Front hem; formula back + 0.5 to 1.5 in (S8: +1.5) |
| Apex to apex | Distance between the two bust points, straight across. (55) | Bust point spread; formula by bust band (S6) |
| Across back | Across the back from armpit crease to armpit crease, about 6 in below the neck. (79) | Back width check [Judgement: 6 in] |
| Underbust round | Round the ribcage directly under the bust. Snug. (49) | Princess/katori/padded and band style (S2, S5) |
| Elbow round | Round the arm at the elbow, arm slightly bent. Needed for 3/4 and full sleeves. (80) | Sleeve taper |
| Sleeve end round | Round the arm where the sleeve will end, plus the loose room wanted. (68) | Sleeve hem; default = sleeve round for short sleeves |

### 6. Ranges, warnings
Ranges: measurements.md table (sane = no warning; hard = block with "that cannot be right"). Cross-checks: measurements.md. Warnings never block a value inside the hard range. Hard range also guards unit mix-ups (91 typed in inches).

### 7. Blank-form defaults
Today's form pre-fills a real person's numbers (sample: bust 36.2, shoulder 15, ...) and a forgotten field silently becomes a cut. **Start blank**; only neck depths and sleeve style carry style defaults; "Get Pattern" disabled until the 10 critical are in. Size picker (below) fills starting values and marks them "from Size 36" (visually different from measured) until the tailor edits each. Progress "N of 10" counts only fields the tailor typed or confirmed. [Judgement]

### 8. Size picker
Sizes **30-44, even** [Convention: S3,S4,S5]. "Size N" = body bust N-1 template (sizing.md has every value and the step per size). It fills only bust, upper chest, waist, shoulder, blouse length, sleeve round, shoulder to apex, sleeve length (style default) and apex to apex; it never fills armhole round or neck depths. Label: "Starting values for a typical Size 36. Measure your customer." Confidence: low for the numbers (3 conventions, none authoritative), medium for the mechanism. Allow typing a size or between sizes (interpolate).

Grading increments per size step: bust +2, upper chest +2, waist +2, shoulder +0.5, back length +0.4 (S3), sleeve length +0.25, sleeve round +0.8 (S3), shoulder-to-apex +0.5, apex-to-apex +0.25 on average. Sources: S3 (34-44), S4, S6; 30-32 extrapolated [Judgement].

### 9. Style choices are separate from measurements: YES
Neck shape (front: round, V, square, boat, high; back: round, deep U, V, dori, cut-out), sleeve style (sleeveless, short, elbow, 3/4, full, puff), closure (front hooks, back), construction (darted, princess, katori/padded), lining [S12, S10, S8]. Sleeve style sets the sleeve-length default and whether elbow round is asked; neck shape sets depth defaults. Store separately from the numbers; reuse the same body measurements across designs for a repeat customer.

### 10. Review of Vesteera's current implementation (no code edited)
(a) **Wrong/ambiguous labels**
- "Bust level" is really shoulder-to-apex (a length from the neck point), not a level on the body. Rename.
- "Shoulder" is ambiguous; label "Shoulder (full)", tip bone-to-bone.
- "Sleeve round" is used as the sleeve hem circumference with no ease; tailors mean arm/bicep round (S1, S6, S11). Treat it as body; add ease; hem is derived or a separate field.
- "Blouse length" is back length; the front is back + flat 15 mm (0.6 in) with no input (S8 shows +1.5 in).
- "Armhole depth" is a vertical depth that tailors do not measure; they measure armhole round.
- Optional fields use "0 = formula": a magic zero, invites silent defaults.
(b) **Missing critical**: armhole round; front length (can default); apex distance (fixed at B/12 + 15 mm today); upper chest. Elbow round for 3/4 and full sleeves.
(c) **Formulas** (formulas.md)
1. Armhole depth B/4 - 40 mm is 1-2 in deeper than all sources at large sizes (9.4 in at bust 44 vs 6.8-8.3). Use B/6 + 0.5 in, or derive from armhole round.
2. Waist dart fixed at 30 mm and belt = W/4: waist does not shape the body; lower-edge width and belt mismatch whenever B-W differs from the sample. Size darts by B-W (S9, S10).
3. Chest ease +80 mm (3.15 in) total, above the 2 in in S7; offer +50 mm and fitting margin instead.
4. Sleeve hem = input with zero ease.
5. Shoulder = half exactly; fine if labelled full shoulder, but the sample 15 in is large for bust 36 (S3: 13.5).
6. bust level is silently clamped (`min(belt_y - 30).max(chest_y)`); wrong input hides.
7. No armhole length is computed, so sleeve cap cannot be matched to the armhole (S9 does).
8. Style choice: the yoke/belt construction (NIMI 37) is one variant; the common single front piece is absent.
(d) **Unsafe ranges/defaults**: validation is 0 < x <= 3000 mm for all fields: bust of 1 mm or a 3 m sleeve pass. Pre-filled sample numbers can ship unnoticed. Hard/sane ranges above fix this. cm/in toggle default should be inches for this market [S11 supports both].

### 11. Rust vs UI
UI only: labels, tips, ranges, warnings, blank defaults, size picker, style picker, advanced section.
Rust (drafting): add armhole round, front length, upper chest, apex distance, elbow/sleeve-end round to `DraftRequest`; armhole depth B/6+0.5 in; waist-dart sizing; sleeve ease; ease +50 mm; stop the silent clamp (return an error or warning).

### 12. Verify with a practising tailor
1. When you say "size 36 blouse", is that the customer's body bust or the finished chest? How much ease at the chest for a fitted silk blouse?
2. Which armhole depth do you cut for bust 36 (6, 6.5 or 7 in from the neck point)? Do you cut by armhole round at all?
3. By "sleeve round" do you mean the bicep or the sleeve end? How much ease on top of it?
4. How do you size waist darts and the waist band, and what waist ease do you add?
5. Where do you start blouse length (neck point or shoulder middle) and how much longer is the front?
6. Which measurements would you never skip, and which do you skip? (Tests our critical 10.)
7. Local names for each of the 10 fields (Hindi/Telugu/Tamil/Marathi).
8. Typical front/back neck depths for a plain round neck, and typical size 36 shoulder width.

### 13. Implementation notes (drafting, 2026-12-25)
Saree blouse only, rust/src/drafting/blouse.rs. All tunables are `const`s at the top of that file. **Awaiting tailor verification.** Units mm; B = body bust.
| Item | Old | New |
|---|---|---|
| Armhole depth | B/4 - 40 | B/6 + 12.7 (0.5 in); with armhole round: round x 0.40 (constant, judgement). `armhole_depth_mm` override still wins |
| Chest ease (total) | +80 (front +25, back +15 per half) | +50 (front +15, back +10) |
| Front length | back + 15 | `front_length_mm`, else back + 25 (1 in, middle of 0.5-1.5) |
| Waist dart | fixed half-width 30 (60 intake) | intake = front lower-edge width - belt length, clamped 24-80; remainder moves the side seam. Back dart half-width = 0.6 x front intake, 10-30 |
| Belt / lower edge | belt = W/4 | belt = W/4 + 6 per quarter; front lower edge after dart now equals it |
| Apex (half distance) | B/12 + 15 | `apex_distance_mm`/2, else bands 3.25/3.5/3.75/4.0/4.25 in at bust <33/<35/<38/<41/more (band mapping is a guess from S6) |
| Upper chest | not used | when given and smaller than bust, underarm width = upper chest/4 + ease (default = bust, no narrowing; the "bust - 2 in" default was not adopted because with +50 mm ease it would cut the chest tight) |
| Sleeve top width | B/4 - 40 per half | (sleeve round + 32)/2 per half (sleeve round is now the body arm) |
| Sleeve hem | sleeve round, no ease | `sleeve_end_round_mm` as given, else sleeve round + 32 (elbow + 32 for sleeves >= 300 mm when elbow round is given; sleeve also passes through an elbow point at half length) |
| Bust level clamp | silent `min(belt-30).max(chest_y)` | Errors: "Shoulder to apex is longer than the blouse allows..." / "...shorter than the armhole depth..."; also an error if the blouse is too short for the armhole |
| Validation | 0 < x | HARD ranges from measurements.md, error text in tailor terms with inches and cm (zero still means formula for neck depths and armhole depth) |
Underbust is accepted and range-checked but not yet used by the yoke draft. Across back is unchanged (kameez only). New `DraftRequest` fields (Dart `double?`): armholeRoundMm, upperChestMm, frontLengthMm, apexDistanceMm, elbowRoundMm, sleeveEndRoundMm, underbustMm. Sleeve length 0 (sleeveless) still errors until the UI/draft supports no sleeve. Awaiting tailor verification: every number in this table.
