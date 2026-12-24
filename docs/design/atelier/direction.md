# Direction: Atelier

## Concept and scene
A boutique tailoring house, not a CAD tool. The scene: a bright shop counter where the tailor measures a bridal customer with the screen angled toward her, then the same tailor at the cutting table with the sheet in front of her. Serif headings (the customer-facing voice, like a printed order card), a plain sans for controls, tabular figures for millimetres. Colour comes from the trade: **indigo vat** (the dark rail, deepened from the brand blue), **zari** (the brand yellow, as metal thread: it means *selected*), **madder** (root-dyed red, for errors), **tracing paper** (the sheet) laid on **linen** (the table). Brand blue stays, as the colour of every action.

## Light or dark
**Light**, with one indigo-dark rail. Both scenes are daylit (a shop counter, a cutting table), and a customer reading the form over the tailor's shoulder needs paper-like contrast, not a black slab. The indigo rail (panel list, snackbar, the form's body guide) gives the dark mood where it helps focus and keeps the sheet the brightest object. A dark variant is possible, but I would not ship one first.

## Palette (contrast measured, WCAG 2.x)
| Token | Hex | Role | Contrast |
|---|---|---|---|
| linen | `#ECE9E2` | app background | ink 13.9, ink2 6.7 |
| silk | `#F6F4EF` | toolbar, inspector, layer bar | ink3 5.4, blue 6.5 |
| field | `#FBFAF7` | input fill | ctl border 3.7 |
| mat | `#DCD8CE` | canvas surround | ink 11.8, ink2 ok; sheet vs mat 1.4 (soft shadow separates) |
| paper | `#FBFAF6` | the sheet | see layers below |
| ink | `#171B36` | text, selection outline | 13.9 on linen |
| ink2 / ink3 | `#4A4E66` / `#5E637A` | secondary / hints | 6.7 / 4.9 on linen (ink3 never on mat: 4.2) |
| ctl | `#7C8099` | input and chip borders | 3.7 on field, 3.2 on linen |
| rail | `#151A3B` | panel list, snackbar, plate | text `#EDEAF5` 14.2; muted `#A9ACC6` 7.6 |
| blue (action) | `#0057A8` | buttons, links, slider, focus ring | white on it 7.2; on linen 5.9 |
| action on dark | `#8DBBF0` | "Undo" on rail | 8.5 |
| zari (selected) | `#F7C948` | selected fill/ring | ink on zari 10.8; on rail 10.8 |
| madder (error) | `#9E2A2B` on `#F6E3DF` | field error, laser warning | 6.0 on tint, 6.8 on silk |

Layer colours on paper `#FBFAF6`: stitch 5.5, allowance 4.8, notch 15.4, grain 9.6, fold 6.1. All pass 3:1 as lines. Handle ring ink on paper 16.1.

**Changes to the brand:** blue unchanged (now only ever an action). Yellow unchanged in hue but it never touches light surfaces alone: zari on silk is 1.4:1, so on light surfaces a selected thing is zari fill *plus* a 1.5 px ink outline (the outline carries the 3:1). On the indigo rail the zari outline alone is 10.8:1. Added: indigo vat (a deepened `#0057A8`, hue-near), madder, linen. Madder is deliberately darker/browner than the allowance red `#D32F2F`; errors also always carry an icon and words, so the two are never told apart by colour alone.

## Type (all SIL OFL 1.1, Google Fonts, bundleable)
- **Newsreader** (headings, customer-facing moments, group titles, panel names in the inspector): 42/500 page title, 22/500 group, 20/500 panel header, 15 italic captions. Optical sizes make it hold up at 20 px.
- **IBM Plex Sans** (controls, body, all measurements): 16/600 button, 15/400 body, 13 labels, 12.5 hints. Plex's figures are **tabular by default**; in Flutter set `FontFeature.tabularFigures()` anyway. Field values 22/400, sheet labels 11 at 100%.
- Weights bundled: Newsreader 400, 400i, 500, 600; Plex Sans 400, 500, 600.

## Sheet vs UI (open question 5)
The sheet is **tracing paper on a linen table**: paper `#FBFAF6` over mat `#DCD8CE`, soft drop shadow (blur only, Flutter-safe), no relation to the grid colour of the UI. The grid is deliberately faint (1.4:1, decoration), with 100 mm majors a step darker. Geometry and layer colours are untouched; the paper tint is the only thing that changed, and only slightly warm.

## Measurement flow (open question 4)
Keep **one form** (the counter needs speed, and fields stay editable), but add a **guide plate** on the right: a line-drawn bodice in indigo with the focused measurement drawn as a zari bracket and its live value. Focus a field and the plate shows what "Bust level" means; the customer sees it too. Plate content swaps per focused field (a drawing set is a content task, not a layout one). Groups carry a one-line plain description. Style fields at 0 show muted "0.0" and "0 uses the drafting formula" so "formula" is visibly a state, not a blank. Errors are inline, with a suggestion ("Did you mean 38.0?"), never a modal. Generate is the single blue bar, with the shortcut shown.

## Spacing, radius, density
Spacing 4/8/12/16/24/32/44. Radius **6** on controls (not pills: pills read app-store), 8 on list rows and the layer bar, 10 on the plate and window. Density: form is airy (inputs 54 high), studio is compact (rows 36, handles 11 px radius drawn, 16 px dashed hit ring shown on the active vertex; the hit radius itself stays >= 10 px, 16 for touch).

## Selection, action, error
- **Selected** = zari. Panel row (zari outline on indigo), garment chip and unit (zari fill, ink outline, bold), vertex handles (zari fill, ink ring), the plate bracket.
- **Action** = blue. Generate, Export, links, slider, focus ring (double ring: white then blue).
- **Error** = madder tint + madder 2 px border + icon + sentence. Laser warning same family.
- Cut count badges stay neutral (muted pill on rail).

## Motion (one moment)
When Generate succeeds, panels *draw in*: stitch line strokes in over 400 ms (path trim in the painter), allowance 100 ms later. Everything else is instant.

## Touch
Chips and fields already 40-54 px high. Toolbar buttons 40 → 48 on touch. The guide plate collapses into a sheet above the keyboard. Handle drawn radius 11, hit 16 touch; the dashed hit ring doubles as the touch feedback. Hover tooltips become long-press.

## Flutter mapping
`VesteeraPalette` (light): background `#ECE9E2`, surface `#F6F4EF`, border `#CFCABF`, textPrimary `#171B36`, textSecondary `#4A4E66`, textTertiary `#5E637A`, primary `#0057A8`, accent `#F7C948`, error `#9E2A2B`. `VesteeraDarkPalette` becomes **`VesteeraRail`**: background `#151A3B`, raised `#232A5C`, border `#2C3470`, text `#EDEAF5`, textSecondary `#A9ACC6`.

| StudioColors field | Value |
|---|---|
| background | `#ECE9E2` |
| surface | `#F6F4EF` |
| raised | `#FBFAF7` |
| border | `#CFCABF` |
| control (new) | `#7C8099` |
| canvasMat (new) | `#DCD8CE` |
| textPrimary / Secondary | `#171B36` / `#4A4E66` |
| accent (selected) | `#F7C948` |
| onAccent / selectionRing (new) | `#171B36` |
| errorTint (new) | `#F6E3DF` |
| actionOnDark (new) | `#8DBBF0` |

`PatternLayerColors.sheet` = `#FBFAF6`; layer colours unchanged. `Corners`: sm 6, md 8, lg 10 (drop pill). `ColorScheme`: primary `#0057A8`, onPrimary white, secondary `#F7C948`, onSecondary `#171B36`, error `#9E2A2B`, surface `#F6F4EF`.

Text theme: displayLarge/headlineLarge Newsreader 42/500; headlineMedium/titleLarge Newsreader 22/500 and 20/500; titleMedium Plex 16/600; bodyLarge Plex 15; labelLarge Plex 13/500; bodySmall Plex 12.5. Measurement style: Plex 22/400 with tabularFigures.

## Risks / what I would test
- Light default is a real change from the only theme seen; test at the actual counter lighting, and a dark rail-only fallback if glare is not an issue.
- Zari-fill-plus-ink-outline for selection is heavier than a thin yellow border; test on a long panel list.
- The guide plate needs ~12 drawings; if not drawn, it must not ship half-empty (fallback: hide plate).
- Selected state on light surfaces relies on the ink outline, not colour; check colour-blind and 1x displays.
- Newsreader at 11 px is not used on the sheet (Plex is); verify serif labels never creep onto the sheet.
- Madder vs allowance red are close in hue; confirm users never read an allowance line as an error.
- Mock sheet and plate drawing are approximations, not painter output.
