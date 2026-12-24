# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users
Boutique tailors and pattern makers working on Indian garments (saree blouse, lehenga, petticoat, kameez). The same person works in two moments of one day: at the counter, taking a customer's body measurements with her present, and later at the cutting table, refining the pattern and sending it to a laser cutter or printer. (Confirmed: "both, in the same day".)

## Product Purpose
Turn a customer's measurements into a cut-ready, 1:1 pattern, then let the tailor personalise it by hand. Drafting formulas give a starting pattern; the canvas (drag stitch-line handles, type vertex positions, set seam allowance) fits it to the actual body. Success: a pattern that exports to SVG, DXF or GRBL laser G-code and cuts true to size. Equal weight on fast generation and careful hand adjustment (confirmed).

## Positioning
A desktop drafting studio for bespoke tailoring with the pattern maths in a local Rust core (no server round trip per edit), and exports that use the same layer names and colours as the Vesteera mobile pipeline, so a desktop pattern cuts the same as a server-generated one.

## Operating Context
- Rebuilt from the React Native `vesteera` app; the old geometry lived on a Django server.
- Measurements are entered in cm or inches and stored in millimetres. A style field left at 0 means "use the drafting formula".
- Output goes to a physical laser cutter (GRBL profile, bed 200 mm tall by default) and to printed 1:1 sheets with a 100 mm calibration square, so on-screen geometry must match what is cut.

## Capabilities and Constraints
- Garments: saree blouse, lehenga, petticoat, kameez. Each generates several panels with notches, grainlines and cut counts.
- Canvas: sheet layout shared with exporters, layers (stitch, seam allowance, notches, grainline, fold, labels), zoom/pan/fit, vertex drag with hit-testing, inspector with per-panel settings and a laser-job fit check.
- Stack: Flutter desktop front end, Rust core via flutter_rust_bridge. The UI renders what Rust returns and never recomputes geometry.
- Desktop first (macOS and Windows targets in use; Linux scaffolding exists). A tablet/touch version is intended later, so avoid choices that block it (confirmed).
- Undecided: whether a light theme ships (theme code supports it; only dark has been seen), saving and reopening customer patterns (no persistence exists today).

## Brand Commitments
Name: Vesteera. Palette carried over from the mobile app: primary blue `#0057A8`, accent yellow `#F7C948`, plus dark studio surfaces. Pattern layer colours mirror the SVG/DXF exporters and must not change independently of them.

## Evidence on Hand
Source and tests in this repo; README documenting architecture. No customer research, testimonials, or usage data exist; do not fabricate any.

## Product Principles
1. What is on screen is what gets cut: geometry, units and placement never lie.
2. Formulas propose, the tailor decides: every generated value stays editable by hand.
3. Serve two moments: quick and forgiving at the counter, precise at the cutting table.
4. Millimetres are the truth; cm and inches are conveniences at the edges.
5. Edits are cheap and reversible, because a wrong cut costs fabric.
