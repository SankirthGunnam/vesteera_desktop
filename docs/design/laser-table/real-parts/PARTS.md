# Parts in assembly.sculta

Layout model only: parts are placed, not fastened or checked for fit.
Rebuild (from this folder):

```
sculta eval --no-strict --scene --out assembly.glb --render 1-assembled.png --view iso assembly.sculta
```

"ERR" with invalid-solid warnings comes from open imported meshes; output is still written.
Needs the native `sculta` build.

Blender cannot open `.sculta` directly. Export `assembly.glb` (or `.obj` / `.stl`) and import that.
A Blender file from the current assembly is `assembly.blend`.

## Downloaded models

| File | Part | Source | Licence |
|---|---|---|---|
| ex2040.stl | 2040 V-slot, length scaled from 500 mm | github.com/RyLeeHarrison/Vox-Laser-Cutter | MIT |
| ex2080_1500.stl | 2080 V-slot gantry, 1500 mm | step.parts `vslot_2080_l1500` | catalog mesh, simplified |
| vwheel.stl | Solid V wheel | Vox-Laser-Cutter | MIT |
| y_plate.stl | Gantry / carriage plate | Vox-Laser-Cutter | MIT |
| motor_plate.stl | Motor plate | Vox-Laser-Cutter | MIT |
| spacer_8mm.stl | 8 mm wheel spacer | Vox-Laser-Cutter | MIT |
| locknut_m5.stl | M5 lock nut | Vox-Laser-Cutter | MIT |
| bearing_625.stl | 625 wheel bearing | Vox-Laser-Cutter | MIT |
| nema23.stl | NEMA23 stepper, 60 mm | step.parts | MIT |
| nema17.stl | NEMA17 stepper, 40 mm | step.parts | MIT |
| pulley_nema23.stl | GT2 20T pulley, 6.35 mm bore | step.parts | MIT |
| pulley_nema17.stl | GT2 20T pulley, 5 mm bore | step.parts | MIT |
| idler.stl | GT2 smooth idler | step.parts | MIT |
| fan120.stl | 120 mm axial fan | step.parts | MIT |
| fan60.stl | 60 mm axial fan | step.parts | MIT |
| bearing_608.stl | 608 bearing | step.parts | MIT |
| endstop.stl | Limit switch | earlier catalog mesh | see previous notes |
| mirror.stl | Mirror mount | github.com/ludicrouslabs/Laser | GPL-3.0 |
| head.stl | Lens mount | same | GPL-3.0 |
| face_block.stl | Head face plate | same | GPL-3.0 |
| head_cover.stl | Head cover | same | GPL-3.0 |
| carriage.stl | Printed X carriage, kept as a spare mesh | same | GPL-3.0 |
| y_motor_mount_l.stl / y_motor_mount_r.stl | Printed Y motor mounts | same | GPL-3.0 |
| x_drive_mid.stl / x_idler_mid.stl | Printed X drive blocks | same | GPL-3.0 |

NEMA23 uses the 6.35 mm bore pulley. The old 5 mm pulley is not used on that shaft.

step.parts gantry plates, motor plates, corner plates and solid V-wheel STEP files arrived as 12-face envelopes, so the Vox meshes are used instead.

## Drawn by hand (no usable public CAD)

- CO2 tube: SPT C43, 800 x 50 mm
- Chiller: CW-5200 outer size, 580 x 290 x 470 mm, with a real 120 mm fan on the rear
- Power supply: MYJG-50W, 171 x 161 x 91 mm, inside a locked box
- Belts, nozzle, pins, clamps, controller box, hoses, table, plywood bed
