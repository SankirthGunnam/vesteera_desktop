# Direction: Drafting table

## Concept and scene
Everything sits on a **green cutting mat**. The pattern sheet is **manila pattern paper** taped to the mat, with a mm grid that carries on into the mat's own faint grid. Tool surfaces are **tracing-vellum cards**. The toolbar and the canvas edges are **boxwood rulers** with real mm ticks that line up with the sheet's origin. Headings are pencilled in a hand (Caveat); everything you read or measure is set in a plain, tabular sans.

Scene: at the counter the card with the customer's measurements lies on the mat and the tailor pencils in numbers. Later, at the cutting table, the sheet is taped down, the rulers sit on its edges, and handles are pins in the paper.

## Light or dark: light
The cutting table is bright and the counter is a lit shop, not a studio at night. Paper, graphite, red and blue pencil only make sense on a light ground. A dark UI around a light sheet is exactly the "white rectangle on a dark app" problem. The mat is a mid-tone (`#9FB3A6`), so the sheet still pops from it (shadow plus tape) without a dark frame. A dark theme is not proposed here; it would need its own sheet colour.

## Palette (contrast measured, WCAG relative luminance)
| Token | Hex | Role | Contrast |
|---|---|---|---|
| mat | `#9FB3A6` | app background (cutting mat) | ink on mat 6.83:1 |
| vellum | `#F2F3EE` | panels, cards | ink 13.57, secondary 6.69, tertiary 4.78 |
| field | `#FCFCF9` | inputs | border `#7D796C` 4.24:1 (UI 3:1 passes) |
| ink (graphite) | `#24262B` | text, outlines | |
| inkSecondary | `#57554E` | captions, units | 6.69 on vellum |
| inkTertiary | `#6E6B61` | placeholders only | 4.78 on vellum, 5.19 on field |
| ruler (boxwood) | `#E4CF9D` | toolbar, rulers | ink on ruler 9.88 |
| brass | `#B08D3A` | 2 px edge under rulers, decoration only | not a text colour |
| sheet (manila) | `#F1E7CB` | pattern paper | ink on sheet 12.28, secondary 6.05 |
| **action** | `#0057A8` (brand primary, unchanged) | Generate, Export, slider, focus ring | white on it 7.17; on vellum 6.43 |
| **selected** | `#F7C948` (brand accent, unchanged) fill, with ink 1.5 to 2 px outline | chosen garment/unit, list row, handles | ink on it 9.66; row tint `#FAE29A` 11.83 |
| error | `#A8281F` on tint `#F5DDD7` | field errors, laser warning | 6.30 on vellum, 6.84 on field |
| snackbar | ink `#24262B`, text `#F2F3EE`, action `#A9D0FF` | | 13.57 and 9.48 |

Layer colours on the sheet (`#F1E7CB`): stitch `#1565C0` 4.66, allowance `#D32F2F` 4.04, notch `#212121` 13.06, grain `#424242` 8.15, fold `#AA00AA` 5.18. All pass 3:1 for graphics; none is changed.

What I changed in the brand: nothing in hue. Blue still means action. Yellow can no longer be a bare outline, because it is 1.27:1 on the sheet and about 1.3:1 on vellum, so **yellow is always a fill with a graphite ring or border**. That is the one push against the earlier "yellow border" rule. Error red (`#A8281F`) is deeper than the allowance red and is only ever paired with an icon and text, so it cannot be confused with the layer line.

## Type
- **IBM Plex Sans** (SIL OFL 1.1), UI and all numbers. Has `tnum` and a slashed `zero`; values use `FontFeature.tabularFigures()` and `slashedZero()`. Weights 400, 500, 600.
- **Caveat** (SIL OFL 1.1), pencilled annotation only: group heads (Body, Lengths, Style), panel headings in the inspector, panel names on the sheet. Never for values, buttons, errors, or anything under 17 px. Weights 500, 600.
- Scale (px / weight): page title 26/600; Caveat head 26 to 28/600; card title 17/600; body 14 to 15/400; label 13/500; value 17/500 (inputs), 13/600 (inspector figures); caption 12/400; sheet label Caveat 600 at about 19 px on screen, scaling with zoom but clamped to 12 to 28 px.
- Test: Caveat is the single riskiest choice (see risks).

## Sheet and UI (open question 5)
The sheet lies on the table. It has a hard-edged rectangle, a two-layer shadow (2 px tight, 14 px soft), a hairline edge, and two diagonal strips of masking tape on corners that hold no geometry. The mat shows its own grid every 50 mm in the **same mm origin** as the sheet, so the sheet reads as part of the table's ruling. Rulers run along the top and left edges of the canvas with ticks every 10 mm and labels every 100 mm. They are the primary evidence that the display is 1:1, so they also help with trust. The tape and shadow are decoration and never affect hit-testing or geometry.

## Measurement flow (open question 4)
Keep **one form**, add a **live body diagram beside it**, not a wizard. A wizard slows the counter moment; a single card lets the tailor jump around as the customer talks. The diagram is a tracing-paper card; focusing a field draws that measurement in blue with a callout (here "Armhole depth, formula about 15.5 cm"), so "bust level" and "armhole depth" are shown rather than described. Fields have labels above (not floating), 44 px tall, three or four to a row. Errors say what to do ("Enter sleeve round") with an icon, never by colour alone. Generate stays one full-width blue button. The diagram is a new element; the callout number is the live drafting formula result, which Rust would have to supply (see risks).

## Spacing, radius, density
8 px grid. Controls 40 px (desktop), 44 px for inputs, 52 px for Generate; touch uses 48 and 56. Radius is small and square-ish: 4 px controls, 6 px cards, **0 for the sheet and rulers**. No pills. Cards use a 1 px mat-tinted border and a soft shadow, as paper on a table.

## Selection, action, error
- **Selected** = yellow fill plus graphite ring (garment chip, cm/inches, panel row at `#FAE29A` with 2 px outline, canvas handles yellow dot with 2.2 px ring).
- **Action** = blue fill with white text (Generate, Export), blue slider, blue focus ring (2 px plus 3 px at 15% blue). Text links are blue and underlined.
- **Error** = oxblood border 2 px, tint fill, icon, text. The laser warning uses the same.
- Neutral things (cut counts) are outlined chips in ink, never colour.

## Motion (one moment)
After Generate, the sheet **settles onto the mat**: 280 ms ease-out, 12 px vertical offset and a shadow that tightens as it lands. Nothing else animates beyond Flutter defaults. Respect reduced motion by cutting it.

## Touch
Handle visual stays a 8.5 px dot with ring; the **hit target becomes a 22 px radius** under touch (current 10 px is the desktop minimum). Ruler strips are 24 px and non-interactive. Form fields already at 44 to 56 px. The layers tray becomes a bottom sheet; the panel list a bottom strip. Tape and rulers can be dropped without changing the metaphor.

## Flutter mapping
`VesteeraPalette` (light, replaces the unused light surface set):
| Token | Value |
|---|---|
| primary / primaryDark | `0xFF0057A8` / `0xFF003D7A` |
| accent (selected fill) | `0xFFF7C948` |
| selectedTint | `0xFFFAE29A` |
| error / errorTint | `0xFFA8281F` / `0xFFF5DDD7` |
| onPrimary | `0xFFFFFFFF` |

`StudioColors` (extension; add `mat`, `ruler`, `brass`, `sheet`, `ink`, `selectedTint`, `errorTint`):
| Token | Value |
|---|---|
| background (mat) | `0xFF9FB3A6` |
| surface (vellum) | `0xFFF2F3EE` |
| raised (field) | `0xFFFCFCF9` |
| border (hair / line) | `0xFFC9C8BE` / `0xFF7D796C` |
| textPrimary / textSecondary / textTertiary | `0xFF24262B` / `0xFF57554E` / `0xFF6E6B61` |
| ruler / brass | `0xFFE4CF9D` / `0xFFB08D3A` |

`PatternLayerColors.sheet` becomes `0xFFF1E7CB`; layer colours unchanged. Painter adds: 10/50/100 mm grid at 9%, 22%, 42% ink opacity, mat grid at 16% white, shadow, tape rects, rulers.

Text theme (all `IBM Plex Sans` unless noted; `fontFeatures: [tabularFigures, slashedZero]` on numeric styles):
| Style | Size / weight |
|---|---|
| headlineMedium | 26 / 600 |
| titleMedium | 17 / 600 |
| bodyLarge | 15 / 400 |
| bodyMedium | 14 / 400 |
| labelLarge | 15 / 600 (buttons) |
| labelMedium | 13 / 500 |
| bodySmall | 12 / 400 |
| `StudioText.pencil` (Caveat) | 26 / 600 |
| `StudioText.sheetLabel` (Caveat) | 19 / 600, clamped |

Theme: `useMaterial3`, `ColorScheme` built by hand (not `fromSeed`), `scaffoldBackgroundColor = mat`, card shape 6 px with 1 px border, `InputDecorationTheme` outline 4 px / 1 px `line` / focus 2 px primary / error 2 px error, `FilledButtonTheme` radius 4, `SegmentedButtonTheme` and `ChoiceChip` with selected = accent fill plus 1.5 px ink side.

## Risks and what I would test
1. **Caveat legibility.** At 13 px on screen the sheet labels are marginal; on a print-size sheet they are fine. Test with a real tailor reading across a table; fall back to Plex Sans italic for sheet labels.
2. **Warm paper plus sage mat plus boxwood plus yellow** can get busy. Test a stripped version (mat only, flat ruler colour). Boxwood and the yellow selected fill are close in hue; selection always has a graphite ring to separate them.
3. **Yellow needs a ring everywhere.** One missed place and selection disappears on paper. Build it as a single `SelectedDecoration`.
4. **Ruler labels implying a coordinate system** the exporters do not define; confirm sheet origin and negative numbers (shown here to -400 mm) with the Rust layout.
5. **Body diagram** needs per-garment drawings (blouse, lehenga, petticoat, kameez) and the live formula value; neither exists today. Ship the blouse first.
6. **Green mat** is off-brand; users may read it as a theme that cannot be changed. Alternative: ash-wood tabletop, which I rejected because it blends with manila.
7. Contrast of the sheet grid lines against labels was only judged visually; check label halo at 100% opacity over the 100 mm grid.
8. Dark mode is not covered.
