# Direction: Studio shell and dashboard ("Front desk")

Files: `mock.html` (open in Chrome; `?shot` hides the mock tab strip; hashes `#home #new #customers #customers-none #error #settings #settings-data #empty`), `previews/*.png` (1440x900, plus `home-1100x700`, `customers-1100x700`).

## Concept
The dashboard is the front desk of a drafting studio, not an analytics page. A tailor with a customer at the counter needs three things in under two seconds: find her (Cmd+K, or the last three people on the bench), start a garment (four tiles, one per garment), and trust that the file is saved. So Home is built from the real artefact of the product: each saved customer is shown by the pattern sheet itself, a small piece of the sheet film (`#F3F4F0`) with stitch-blue and allowance-red panels, the only bright thing on a dark bench. Everything else recedes: hairlines, one row rhythm, mono numerals in right-aligned columns. Premium here means precision and calm, in the register of Linear and a CAD tool, not decoration. Keeps the "Technical studio" identity unchanged; no new colours.

## Shell and grid (1440x900; holds at 1100x700)
- Rail 232 (surface, 1px hairline right). Under 1260 wide it collapses to 64, icons only (tooltips carry labels and shortcuts). Top bar 56. Content padding 32 (24 compact). Customers drawer 344, pushed not overlaid, so the measurement columns stay visible at 1100.
- Rail: mark + wordmark (56), studio slot (name from Settings; unset shows dashed "Name your studio"), nav Home, Customers (count), Garments and patterns, Cutting table and laser, then Settings pinned to the bottom, then a footer with the data folder. Shortcuts: Cmd/Ctrl 1-4, Cmd+, ; Cmd+K search; Cmd+N New measurement; Cmd+O Open.
- Top bar: search 440 (inset bench field, control border), flexible gap, "Open file..." (outline), "New measurement" (blue fill). Both buttons carry their key hint.
- Home order: header, Start a garment (5 tiles), Continue (3 cards), Recent (4 rows), status strip. Height budget at 900: 24 + 56 + 18 + 64 + 20 + 190 + 20 + 190 (table) + 20 + 62 + 24 = fits with 60 px spare; at 700 it scrolls, status strip last.

## Type (IBM Plex Sans / Mono, SIL OFL 1.1, already bundled)
Page title 24/600 (Sans, -0.005em) · pane title 20/600 · card name 15/600 · section heading 13/600 (sentence case, no eyebrow, no numbering) · body 13/400 · label 12.5/500 · caption and table header 11.5/500 · kbd 11/500 Sans · numbers: Mono 500 at 15 (cards), 12.5 (table, drawer), 11.5 (units, echoes). Units are always shown: beside the value in cards and drawer, in the column header in tables ("Bust cm"). mm echo in the drawer (`920 mm`) keeps principle 4.

## Colour per element (all existing tokens)
| Element | Token |
|---|---|
| App background, inset fields | bench `#0C1015` |
| Rail, top bar, cards, tables, drawer | surface `#131920` |
| Hover row/tile/card, current nav item, unit cells | raised `#1B222B` |
| Dividers, card borders | border `#2B343F` (decorative) |
| Inputs, chips, secondary buttons, kbd | controlBorder `#5C6978` |
| Selected (table row, filter chip, preset, radio, garment card): 1.5px outline; current nav icon | accent `#F7C948`, never a fill |
| Primary action, checked step | primary `#0057A8` fill, white text; hover `primaryLight #2563EB` |
| Links, "Resume", focus ring (2px, offset 2) | primaryInk `#6AAEF5` |
| Error banner, row, drawer box (always icon + words) | errorOnDark `#FF7A70` |
| "Pattern drafted" dot | primaryInk; "Measurements only" hollow t3 ring |
| Thumbnails | sheet `#F3F4F0`, grid `#E1E5E0`, stitch `#1565C0`, allowance `#D32F2F` (layer colours untouched) |

Contrast (WCAG 2.x, measured): text 14.9 on surface, 13.5 on raised; text2 7.9 / 7.1; text3 5.5 / 5.0 (lowest text pair, passes 4.5); ink 7.6 / 6.9; error 7.0 on surface; white on brand blue 7.2, on hover blue 5.2; yellow 11.3 (outline, UI needs 3); control border 3.2 on surface; stitch 5.2 and allowance 4.5 on film. I pushed against nothing in the brief. One judgement: the yellow "selected" is also used for the current nav icon and the open row, i.e. "this is the thing you are in", which keeps the one-meaning rule.

## Spacing and shape
4 px base, 8 rhythm. Table rows 42 (header 32), nav 36, buttons 36 (30 small), fields 32-36, tiles 64, cards 190 (film 80). Radius 4 controls, 6 cards and tables, 8 dialog. No shadows, no gradients, no blur; the dialog scrim is a flat 78% bench.

## Components
- **Nav item** 36, icon 18 + label 13/500 + right hint (mono 11 t3). Hover raised, current raised + yellow icon, focus 2px ink ring inset. Collapsed: 44 square, centred icon.
- **Search** 36, bench fill, 1px control border, icon, placeholder t3 (6.0:1), `Cmd K` kbd. Focus: 2px ink border. Opens a command palette (not drawn): results grouped Customers / Garments / Actions, up/down, Enter.
- **Garment tile** 64 high: 44 sheet thumb + name 13/600 + "7 measurements" caption. Hover raised + control border; click starts that form. Fifth tile (dashed) = start from a saved customer.
- **Customer card** (3 on Home): film 80 high with state chip (Pattern drafted · 5 panels / Measurements only), name 15/600, "Garment · saved yesterday, 6:42 pm", trio of Bust/Waist/Length (Mono 15, unit 11.5). Hover: raised, control border, "Resume" appears. Enter on a focused card opens it.
- **Table row** 42; columns name (monogram 26 + name), garment (+N more), three numeric cols right-aligned, saved, notes. Hover raised; selected raised + 1.5px yellow inset outline; focus ink ring; Up/Down moves selection, Enter opens in studio, Space toggles the drawer, Cmd+Backspace asks to remove from list. Sort by clicking a header (active header t1 with arrow). Filter chips: outline, selected = raised + yellow check + yellow outline.
- **Detail drawer** 344: sheet preview 92, name 20/600, state, scrolling body (Body / Lengths / Style optional with "Drafting formula" where the field is 0, Notes, Files), pinned footer: Open in studio (blue, Enter), New garment (carry over body measurements, pick a garment), Re-measure (opens the form pre-filled, saves a new dated file, the old one is kept).
- **Status strip** 4 cells separated by hairlines: label 11.5 t3, value Mono 13, detail 11.5 t2 (cutting table, laser, data folder, saved this month). Laser "not connected" is a neutral hollow dot, not an alarm.
- **Settings row** two columns, 240 label (13/500 + 12 t3 help) and control; hairline between rows; changes save instantly with "Saved" confirmation (no Save button). Sub-list 232 with the current section raised + yellow icon; Appearance disabled with a "Later" tag.
- **New measurement dialog** 900: 2x2 garment cards (sheet thumb, count, what it needs, what is optional, keys 1-4, selected = yellow outline) + right column "Start from a saved customer" with search and last five.
- **States** shown: populated; first run (checklist: library folder set by default, studio name, table size); no results (names the query, offers the nearest name, and "New measurement for Shabana"); error (banner with count, row in red with icon, drawer shows the real `FormatException` text, the path, Show in folder / Try again / Remove from list, and a toast; the other 47 customers stay usable).

## Motion
Only: row/tile/card hover fill 90 ms ease-out; drawer content swap with 120 ms cross-fade (drawer itself stays open); dialog 140 ms fade + 8 px rise; toast 160 ms. Respect reduce-motion (all become 0).

## Flutter build notes
Cheap: rail, top bar, tiles, chips, settings rows, status strip (plain widgets on the existing theme); `Shortcuts`/`Actions` for the key map; table as `ListView.builder` with fixed `itemExtent: 42` (48 customers or 5 000 alike); drawer as a `Row` child with `AnimatedSwitcher`; thumbnails via the existing `PatternPainter` with a thumbnail mode (stitch + allowance only), cached to `ui.Image` per file.
Medium: Cmd+K palette (overlay + `Actions`), sortable header (own state; `DataTable` is too heavy and ignores row selection outline), collapsing rail via `LayoutBuilder`, keyboard row focus with a `FocusTraversalGroup`, the page diagram in Settings (`CustomPainter`, reuse `sheet_geometry`).
Hard or risky: scanning a folder of `.vesteera` files fast (isolate; parse only the header fields, not the panels; watch the folder with `DirectoryWatcher` and fall back to a refresh button on Windows network shares); search-as-you-type over notes (in-memory index is fine at this scale); fonts at 11.5 px on a Windows non-HiDPI monitor (Plex hints well, but test).

## Needs NEW data and features (does not exist today)
1. Customer library folder setting (default `~/Documents/Vesteera`), a scanner and an in-memory index of every `.vesteera` file. Today only a 12-entry recent list exists.
2. Customer identity: files are per garment, so "a customer" is grouped by `customerName` (case-folded). Needs a rule for duplicates, or a `customerId` in the file (version 2).
3. Garment thumbnails: render from saved `panels`; for measurements-only files draw a generic silhouette of the garment (no panels yet). Cache next to the index.
4. Studio profile: shop name, optional place line (stored in the config folder beside `machine.json`). Default units cm/in (`inches` exists per file only).
5. Settings screen and persistence for: units default, data folder, file-naming pattern, "move files when folder changes". Cutting table size and origin corner exist already (`MachineProfile`).
6. Backup/export: zip of the library; "last backup" date (not drawn, section is listed).
7. Stats: files saved this month (count by `updatedAt`).
8. Re-measure and Duplicate-for-new-garment flows: new save-as-version semantic and shared body fields across garments.
9. Error model: per-file load result in the index (`ok` | `unreadable(message)`), so one damaged file never blocks the list.
10. Command palette and the global key map. Laser connection state in the status strip (exists in `grbl_machine`, not surfaced yet).

## Risks
Notes column disappears below 1260 px (drawer shown). Customer grouping by name will merge two people called the same; test with the owner's real library. Three cards on Home assume at least one saved file; first-run and one-file layouts need their own check (empty state drawn, one-file not drawn). Garment measurement counts on tiles come from `measure_screen.dart` and must be generated from the same source, not typed.
