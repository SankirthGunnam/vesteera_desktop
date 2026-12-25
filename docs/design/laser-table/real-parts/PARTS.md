# Parts in assembly.sculta

Layout model only: parts are placed, not fastened or checked for fit.
Rebuild (from this folder): `sculta eval --no-strict --scene --render out.png assembly.sculta`
"ERR" with invalid-solid warnings comes from open imported meshes; output is still written.
Needs the native `sculta` build.

## Downloaded models
| File | Part | Source | Licence |
|---|---|---|---|
| ex2040.stl | 2040 V-slot profile (length scaled) | github.com/RyLeeHarrison/Vox-Laser-Cutter | MIT |
| vwheel.stl | Solid V wheel | same | MIT |
| nema23.stl | NEMA23 stepper, 60 mm (Y axis) | github.com/earthtojake/step.parts | MIT |
| nema17.stl | NEMA17 stepper, 40 mm (X axis) | same | MIT |
| pulley.stl | GT2 20T pulley, 5 mm bore | same | MIT |
| endstop.stl | Limit switch | same | MIT |
| mirror.stl | Mirror mount (printed design) | github.com/ludicrouslabs/Laser | GPL-3.0 |
| head.stl | Lens mount (printed design) | same | GPL-3.0 |

Note: a 5 mm bore pulley does not fit a standard NEMA23 shaft; choose the real pulley with the motor.

## Drawn by hand (no model used)
- CO2 tube: 800 x 50 mm, from 50 W retail listings
- Chiller: CW-5200 outer size, 580 x 290 x 470 mm
- Power supply: size is a guess
- End plates, belts, nozzle, lens tube, pins, clamps, controller box, fan, hoses, table
