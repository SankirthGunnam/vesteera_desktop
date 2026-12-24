# Shared brief for design directions

Goal: propose ONE complete visual identity for the Vesteera studio so the owner can compare
three directions side by side and pick one. There is no human designer; you are it.

## Read first
- `PRODUCT.md`, `docs/studio-identity-brief.md` (open questions 1-6), `lib/theme/vesteera_theme.dart`.
- Current screens (dark, Material 3 stock): `/private/tmp/claude-501/s/313854168748/scratchpad/m2.png`
  (measurement form) and `/private/tmp/claude-501/s/313854168748/scratchpad/s3.png` (studio canvas).
- Widgets for structure: `lib/screens/measure_screen.dart`, `lib/screens/studio_screen.dart`,
  `lib/widgets/*.dart`, `lib/render/pattern_painter.dart`.

## Screens to design (both, at 1512 x 949 px, the real window size)
1. **Measurement form** (saree blouse): garment chooser, cm/inches toggle, grouped fields
   (Body, Lengths, Style optional), Generate button, a validation error state on one field.
2. **Studio**: panel list (left, 250 px), sheet canvas (centre) with 5 blouse panels, calibration
   square, layer chips on the canvas, selected panel with vertex handles, inspector (right, 320 px:
   name, seam allowance, cut count, mirror, personalize, measurements, laser job with the
   "does not fit the bed" message), toolbar (back, undo/redo, zoom, fit, export), a snackbar.
   Use real content from the screenshots; do not invent features.

## Fixed constraints
- Pattern layer colours must match the exporters: stitch `#1565C0`, allowance `#D32F2F`,
  notch `#212121`, grain `#424242`, fold `#AA00AA`. They are drawn on the sheet, which may be any
  paper-like colour that keeps these legible (check contrast of each against it).
- Brand: primary `#0057A8`, accent `#F7C948`. You may shift how they are used, tint or deepen them,
  but the result must still read as Vesteera. Say what you changed.
- Rule from the current pass: one colour means "selected", one means "action". Keep that clarity.
- The sheet is 1:1 millimetres; handles must stay hittable (>= 10 px radius) and a touch version
  is planned later.
- Flutter desktop: everything must be buildable with ThemeData, ThemeExtension, CustomPainter and
  bundled fonts. No CSS-only effects that Flutter cannot do (backdrop blur is fine; filters are not).

## Deliverables, in `docs/design/<direction>/`
1. `direction.md` (max ~120 lines): one-paragraph concept and the physical scene it comes from;
   light/dark decision and why; palette with hex, role and measured contrast ratios; type pairing
   (names, licence, sizes/weights scale, tabular figures for mm); how the sheet relates to the UI
   (answer open question 5); how the measurement flow works (answer open question 4); spacing,
   radius, density; how selection/action/error read; motion (one moment at most); touch implications;
   a **Flutter mapping** table: token name -> value for `VesteeraPalette`, `StudioColors`, text theme;
   and an honest "risks / what I would test" list.
2. `mock.html`: one self-contained file with both screens (stacked, each exactly 1512 x 949, with a
   visible label above each) rendered faithfully enough to judge hierarchy, colour and type. Inline
   SVG for the sheet and panels (you may approximate the panel shapes from the screenshot). Load
   fonts from Google Fonts via `<link>`. No JavaScript required.
3. Nothing else. Do not touch files outside your folder.

## Final reply (to the orchestrator)
Under 150 words: the concept in one line, the three decisions that matter most, the biggest risk,
and the paths of your two files.
