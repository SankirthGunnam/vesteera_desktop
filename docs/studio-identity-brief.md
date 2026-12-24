# Studio identity: brief for the designer session

Context: `PRODUCT.md` (users, purpose, principles). Screens reviewed: the
measurement form and the studio canvas, in dark theme. Critique score before
this pass: 18/40.

## What is settled (from this pass)
- Selection is yellow (list border, canvas handles). Actions are blue. Cut counts are neutral.
- The form is grouped: Body, Lengths or Skirt, optional Style. Two columns on wide windows.
- Layers are a chip row on the canvas with visible swatches.
- Safety nets exist: undo/redo, delete with undo, validation, keyboard shortcuts.

## What is open (needs a decision, not more polish)
1. **Look and feel.** It is stock Material 3 dark with a blue seed. Nothing says
   "tailoring". Possible worlds to react to, not recommendations:
   - *Drafting table*: warm paper, graphite and chalk lines, ruled edges.
   - *Atelier*: restrained neutrals, a serif for headings, thread-and-brass accents.
   - *Technical studio*: the current direction made precise; monospace for measurements only.
2. **Typeface.** Currently the system font. A choice here sets most of the character.
   Needs a face with clear tabular figures, since millimetres are the truth.
3. **Light vs dark.** Only dark has been seen. The cutting table is bright; the counter
   may not be. The theme supports both, unreviewed.
4. **Measurement flow.** Keep one form, or a guided body, style, generate flow with a
   body diagram so "bust level" and "armhole depth" are shown, not described?
5. **Canvas vs UI.** A white graph-paper sheet sits on a dark UI with no relationship.
   Should the sheet feel like fabric/paper on a table?
6. **Touch.** A tablet version is planned. Handle sizes (6 px) and hit radius (10 px)
   are mouse-sized.

## Constraints
- Layer colours must match the SVG/DXF exporters (stitch blue, allowance red, fold magenta).
- Brand palette: primary `#0057A8`, accent `#F7C948`.
- On-screen geometry must equal what is cut; decoration never changes geometry.
