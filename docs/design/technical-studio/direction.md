# Direction: Technical studio

## Concept and scene
A drafting instrument, not a dashboard: the screen is a precision console where the pattern is the only bright thing. The scene is the cutting table at dusk and the counter with a customer standing by: one tailor, one monitor, a tape round her neck, trusting a number before she commits fabric. Everything that is a measurement is set in a numeric voice (mono, tabular, right-aligned, unit always attached), and the vocabulary comes from pattern cutting and the dress form, not from engineering: the dress-form diagram with dimension lines on the form, tape-style mm rulers on the canvas, panel silhouettes as list thumbnails, notches, grain arrows, and a laser-bed check that shows the panel hanging off the bed.

## Light or dark
Dark UI, light sheet. The sheet is a lit sheet of drafting film on a dark bench: the UI recedes so the 1:1 geometry carries the brightness, and the layer colours (made for white paper) stay legible. A light UI theme is not designed; the sheet stays light in any case. Risk noted below for the bright cutting table.

## Palette (contrast measured, WCAG 2.x)
| Token | Hex | Role | Contrast |
|---|---|---|---|
| bench (background) | `#0C1015` | canvas surround, inset fields | text 16.1:1 |
| surface | `#131920` | panels, toolbars | text 14.9:1 |
| raised | `#1B222B` | unit cells, chips | text3 5.0:1 |
| hairline / border | `#2B343F` | dividers (decorative) | 1.4:1 on surface |
| control border | `#5C6978` | inputs, steppers | 3.16:1 on surface (UI 3:1) |
| text | `#E8ECF1` | primary | 14.9:1 |
| text2 | `#A3AEBB` | labels, helper | 7.9:1 |
| text3 | `#8591A0` | units, ruler, echoes | 5.5:1 |
| **selected** | `#F7C948` (brand accent, unchanged) | list outline, handles, vertex id | 11.3:1 on surface |
| **action fill** | `#0057A8` (brand primary, unchanged) | Export, Generate | white 7.2:1 |
| action ink | `#6AAEF5` (new tint of primary) | links, slider, focus ring, Undo | 7.6:1 on surface |
| error | `#FF7A70` | field and laser failure, always with icon + text | 7.0:1 |
| guide ink | `#0B7A75` | snap guide on the sheet only | 4.7:1 on sheet |
| sheet (film) | `#F3F4F0` | the paper | see below |
| selection box on sheet | `#8A6200` | dashed bbox and corners | 5.0:1 on sheet |
| dimension ink | `#3A4654` | dimension lines on sheet | 8.7:1 on sheet |

Layer colours are untouched. On the sheet `#F3F4F0`: stitch 5.2, allowance 4.5, fold 5.8, grain 9.1, notch 14.6. Against the 100 mm grid line (`#C5CCC6`) they drop to 3.5 / 3.0 / 3.9, still at the 3:1 graphics threshold; the grid is therefore kept as thin as 0.9 px major, 0.5 px minor.
What changed in brand use: primary is now only ever a fill with white text (it is 2.5:1 as ink on dark, so it fails as text); a lighter tint carries blue ink. Yellow is reserved for "selected" and nothing else (no warnings, no decoration). Blue means action or focus. Error red is a different hue family from the allowance red and appears only with an icon; on the sheet, red remains the exporter's.

## Type
IBM Plex Sans (UI) and IBM Plex Mono (every measurement), both SIL OFL 1.1, bundleable as TTF assets or via `google_fonts`. Plex Mono has true monospaced digits; Plex Sans carries `tnum` too (`FontFeature.tabularFigures()`).
Scale: display 26/600 (form title) · title 16/600 · section 13/600 · body 13/400 · label 12.5/500 · caption 11.5/400 · numeric field 15/500 mono · numeric inspector 12.5/500 mono · ruler 9.5/500 mono. Values are right-aligned so decimals stack; the unit sits in its own cell (`cm`, `mm`) and is never dropped. Under each form value a quiet `= 920 mm` echo shows the stored truth (principle 4).

## Sheet and UI (open question 5)
The sheet stays a pale, cool sheet of film with a 10 mm / 100 mm grid, but it is framed as an instrument: mm rulers (0 at the sheet corner, a marker for the pointer), a layer legend whose swatches sit on mini sheet chips so each colour is shown on the paper it will meet, and a status bar with pointer x/y in mm, snap state, sheet size, "1:1". It does not imitate fabric. The sheet casts a short hard shadow only.

## Measurement flow (open question 4)
Keep one form (counter speed, keyboard order, tab through 10 fields) and add a reference column: a dress-form diagram drawn with dimension lines that highlights the field in focus in blue ("Bust level 25.0 cm = 250 mm" drawn from shoulder level to bust level). Fields sit 3 to 4 per row by group (Body, Lengths, Style optional). Validation is inline with icon and text plus a one-line summary above Generate. Not a wizard: it would slow the repeat customer. The diagram is a new asset to draw; it is not in the app today.

## Spacing, radius, density
4 px base, 8 px rhythm; field height 40 (form) / 30 to 34 (inspector); list rows 56; radius 4 on controls, 5 to 6 on cards (down from 12 to 20, to read as instrument not app). No shadows on surfaces except the snackbar. Density is high in the inspector, roomier in the form.

## Selection, action, error
- Selected: yellow, always an outline or fill of handles, never a tint of the whole surface (list row and segmented option get a 1.5 px yellow outline). On the sheet the selected panel also gets a dashed `#8A6200` box with corner ticks and its bounding dimensions (275 mm, 429 mm), because the laser check is about those numbers.
- Vertex: 9 px square handles, dark 1.4 px outline for contrast on film. The active vertex is 13 px with a dashed 12 px-radius hit ring and a flag reading `V24 x 128.4 y 61.2 mm`, mirrored by typed X/Y fields in the inspector.
- Snap (proposed, not in the app): teal dashed guide and a target reticle on the matching vertex of another panel, with a "snap: ..." caption; status bar shows Snap on.
- Action: blue fill buttons, blue ink for links and Undo. Focus ring is blue, 2 px plus soft halo.
- Error: red with icon and message; laser check draws the bed (300 x 200) and the panel (275 x 429) with hatching where it overhangs, and states "229 mm over".

## Motion
One moment: when a vertex is dropped, the flag and ring settle (120 ms) and the snackbar offers Undo. Nothing else animates; everything else is instant.

## Touch
Handles keep a 12 px logical hit radius on desktop; a `HandleMetrics` token raises visual size to 12 px and hit radius to 22 px when the input is touch. Row heights 56 and field height 40 already clear 40 px; the inspector's 28 px steppers and 30 px fields need a 44 px touch variant. Rulers and the layer legend become collapsible. Keyboard-first stays: tab order follows the field grid.

## Flutter mapping
| Token | Value |
|---|---|
| `VesteeraDarkPalette.background` | `#0C1015` |
| `.surface` / `.raised` / `.border` | `#131920` / `#1B222B` / `#2B343F` |
| `.textPrimary` / `.textSecondary` / new `.textTertiary` | `#E8ECF1` / `#A3AEBB` / `#8591A0` |
| new `.controlBorder` | `#5C6978` |
| `VesteeraPalette.primary` / `.accent` | unchanged `#0057A8` / `#F7C948` |
| new `VesteeraPalette.primaryInk` | `#6AAEF5` |
| `VesteeraPalette.error` (dark UI) | `#FF7A70` (keep `#DC2626` on light) |
| `PatternLayerColors.*` | unchanged; `sheet` = `#F3F4F0` |
| new `PatternLayerColors.gridMinor` / `gridMajor` | `#E1E5E0` / `#C5CCC6` |
| new `PatternLayerColors.selectionBox` / `dimension` / `guide` | `#8A6200` / `#3A4654` / `#0B7A75` |
| `StudioColors` additions | `textTertiary`, `controlBorder`, `primaryInk`, `error`, `rulerTick` (`#7A8695`) |
| `Corners` | sm 4, md 6, lg 8 |
| Text theme | Plex Sans; `StudioText.num` = Plex Mono, `fontFeatures: [tabularFigures]`, sizes 15 / 12.5 / 11.5 |
| Handle metrics (`HandleMetrics` extension) | visual 9, active 13, hit radius 12 (touch 22) |

## Risks and what I would test
- Dark UI at a bright cutting table: test the same screens on a sunlit monitor; the light sheet may glare against a dark bench.
- Allowance red is 4.5:1 on film and 3.0:1 on major grid lines: test whether the 100 mm grid should drop to 0.6 px or be hidden under panels.
- Mono numerals everywhere may read cold at the counter; test with a tailor and the customer present, consider mono only in the inspector and ruler.
- The dress-form diagram is new art and implies measurement landmarks (e.g. "bust level" origin) the formulas must match exactly; get a tailor to check each dimension line.
- Snapping and the vertex flag are proposals; the Rust core would have to report snap candidates.
- 9 px handles on a dense curve (25 vertices on the front) crowd at low zoom; test a zoom-dependent handle thinning.
- Yellow-only selection, with no dark-mode colour-blind check done for yellow vs teal guide.
