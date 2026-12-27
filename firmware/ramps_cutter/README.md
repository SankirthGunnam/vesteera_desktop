# RAMPS blade-cutter firmware

Proof-of-concept firmware for the board on the bench: **Arduino Mega 2560 + RAMPS 1.4 + A4988**.

The desktop app can keep sending ordinary XY jobs (`G0`/`G1`/`M3`/`M5`). This firmware:

- treats `M3` as **blade down** and `M5` as **blade up**
- turns the **C axis** so a rotary wheel stays tangent to the cut
- lifts Z on a sharp corner, turns, then plunges again
- speaks enough GRBL over USB (115200) for Vesteera to connect and stream

Bare metal motion: a Timer1 interrupt steps the motors. No RTOS.

## Axis map

| Axis | RAMPS socket | Step | Dir | Enable |
|---|---|---|---|---|
| X | X | D54 | D55 | D38 |
| Y | Y | D60 | D61 | D56 |
| Z lift | Z | D46 | D48 | D62 |
| C blade angle | **E0** | D26 | D28 | D24 |

Leave **E1** empty. Put A4988 drivers in X, Y, Z and E0.

Z = 0 is blade down on the cloth (`$142`). Z = 5 mm is lifted (`$141`).

A rotary wheel cuts the same line at heading and heading+180, so C takes the short turn within ±90°.

## Power and drivers

1. Stack RAMPS on the Mega.
2. Power RAMPS from **12 V** on the yellow power jack. USB only powers the Mega logic.
3. Set each A4988 current limit **before** the motor is connected. For a typical NEMA 17, start near 0.6–0.8 A.
4. Fit the three microstep jumpers under each driver for 1/16 step.
5. Use NEMA 17 motors for this POC. The laser-table NEMA 23 motors need external drivers.

## Build and simulate

From this folder:

On Windows, with Visual Studio Build Tools:

```bash
build_native.bat
Get-Content examples/square.nc | .pio/build/native/program.exe
Get-Content examples/curve.nc | .pio/build/native/program.exe
python test/test_cutter.py
```

If a host `g++` is installed:

```bash
pio run -e native
.pio/build/native/program < examples/square.nc
```

The native program prints every `MOVE` with X Y Z C and whether the blade is down. That is the first simulation: no motors required.

Wokwi wiring for the same pin map is in `wokwi/diagram.json`.

## Flash the Mega

```bash
pio run -e mega -t upload
pio device monitor
```

You should see:

```
Grbl 1.1f ['$' for help]
[MSG:Vesteera RAMPS blade cutter]
```

Then Vesteera's laser page can scan, connect, and stream a job. On this firmware, laser-on means blade-down.

## Useful settings

| Key | Meaning | Default |
|---|---|---|
| `$100` `$101` `$102` | X Y Z steps/mm | 80 (GT2, 20 tooth, 1/16) |
| `$103` | C steps/degree | 8.889 (direct drive 1/16) |
| `$110` `$111` | X Y max rate mm/min | 3000 |
| `$130` `$131` | X Y travel mm | 900 × 600 |
| `$140` | Corner lift angle, degrees | 20 |
| `$141` | Z up mm | 5 |
| `$142` | Z down mm | 0 |

Send `$$` to list them. Send `$100=80` to change one. Send `$RST=*` to restore defaults.

If a motor runs the wrong way, set `$3` as a bit mask: X=1, Y=2, Z=4, C=8.

## First bench test

1. Motors lifted off the cloth, or no blade fitted.
2. Connect USB, confirm the banner.
3. `G21 G90`
4. `$J=G91 G21 X10 F1500` and the same for Y, Z, C. Each motor should move.
5. Run `examples/square.nc`. At each 90° corner the firmware should lift Z, turn C, then plunge.
6. Only then fit a blade and cut paper.

## Later product board

This Mega firmware is the POC. The same planner (XY in, C and Z computed on the controller) is the logic that later moves to the RP2040 board.
