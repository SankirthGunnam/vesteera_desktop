; Bench square for the RAMPS cutter. Firmware lifts, turns C, then cuts.
G21
G90
M5
G0 X10 Y10
M3 S800
G1 F1200
G1 X70 Y10
G1 X70 Y50
G1 X10 Y50
G1 X10 Y10
M5
G0 X0 Y0
M2
