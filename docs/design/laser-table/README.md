# Boutique laser cutting table

Notes from the design sessions up to 2026-12-25.

## Goal

Cut cloth (one layer, ideally up to 3–4) for small boutiques, in far less space
than the large commercial CO2 flatbeds they use today. A diode prototype on an
open frame has already cut cloth.

## Decisions

- **Layout: option D, fold-away frame.** The frame sits on the tailor's own
  cutting table and is stored against the wall. Machines are sized per table.
- **Laser: glass-tube CO2, water cooled.** We believe a diode will not cut
  white, pale and some other fabrics. Not yet tested on our side.
- **Tube under the table.** Tube, power supply and chiller never move. Four
  mirrors: under-table turn up, riser top, gantry end, head.
- **One steel sub-frame** carries the tube, riser and locating pins, so
  alignment does not depend on the tailor's table.

## Sizing

- Working area target: about 1150 mm wide (44 inch fabric is 1120 mm).
- Estimated longest pieces: kameez up to 1200 mm, salwar/churidar 1000–1500 mm,
  lehenga panel about 1200 mm. Blouse panels are under 500 mm. Only the blouse
  is researched in `docs/domain`.
- Table height about 900 mm (supplier catalogues, not a boutique survey).

## Must-haves before it runs

- Shutter on the riser and a "frame present" switch: with the frame removed the
  riser would fire across the table.
- Enclosed beam path and cover with lid switch. CO2 light is invisible.
- Locked, earthed box for the high-voltage supply, away from water.
- Active chiller with a water-flow cut-off.
- Fume exhaust; never unattended; no PVC or vinyl-coated cloth.

## Open questions and tests

- Spot size at 0.75 m and 3.2 m beam length (nearest and farthest corner).
- Clean cuts through 1, 2 and 4 layers; polyester layers may fuse.
- Exact tube length for the chosen supplier.
- A 1.5 m 2040 gantry is likely to sag; consider 2080 or 4040.
- Wheel carriages, belt attachment, motor brackets, mirror angles: not designed.
- Which fabrics the boutique cuts, floor space, existing table size.

## Files

| Path | What |
|---|---|
| `a-` to `d-*` | The four space-saving options |
| `d2-*` | Option D with CO2 tube under the table |
| `views/` | Option D from five angles |
| `real-parts/` | Option D with downloaded part models; sources and licences in `PARTS.md` |

## Software

The app sends a chosen table size to the GRBL board (`$130`/`$131`). The default
900 × 600 is not sent, so a hand-calibrated board is left alone.
