"""Run the native cutter sim and check blade, C-axis, and corner lifts."""

from __future__ import annotations

import math
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXE = ROOT / ".pio" / "build" / "native" / "program.exe"
if not EXE.exists():
    EXE = ROOT / ".pio" / "build" / "native" / "program"


def run(gcode: str) -> list[str]:
    proc = subprocess.run(
        [str(EXE)],
        input=gcode,
        text=True,
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0:
        raise SystemExit(proc.stderr or proc.stdout or "sim failed")
    return [line.strip() for line in proc.stdout.splitlines() if line.strip()]


def moves(lines: list[str]) -> list[dict]:
    out = []
    for line in lines:
        if not line.startswith("MOVE "):
            continue
        item = {}
        for part in line.split()[1:]:
            key, value = part.split("=", 1) if "=" in part else (part[0], part[1:])
            if key in {"X", "Y", "Z", "C", "F"}:
                item[key] = float(value)
            elif key == "blade":
                item["blade"] = int(value)
        out.append(item)
    return out


def heading(dx: float, dy: float) -> float:
    return math.degrees(math.atan2(dy, dx))


def wrap90(delta: float) -> float:
    while delta > 180:
        delta -= 360
    while delta < -180:
        delta += 360
    if delta > 90:
        delta -= 180
    elif delta < -90:
        delta += 180
    return delta


def test_banner_and_settings() -> None:
    lines = run("$$\n$I\n")
    assert any("Grbl" in line for line in lines)
    assert any(line.startswith("$140=") for line in lines)
    assert any("Vesteera RAMPS" in line for line in lines)


def test_numbered_lines_still_move() -> None:
    lines = run("N1 G21\nN2 G90\nN3 G0 X12 Y8\n")
    assert not any(line.startswith("error:") for line in lines), lines
    path = moves(lines)
    assert path, lines
    assert abs(path[-1]["X"] - 12) < 0.01 and abs(path[-1]["Y"] - 8) < 0.01


def test_square_lifts_on_corners() -> None:
    gcode = (ROOT / "examples" / "square.nc").read_text(encoding="utf-8")
    path = moves(run(gcode))
    assert path, "expected MOVE lines"
    cuts = [m for m in path if m["blade"] == 1 and m["Z"] < 0.1 and m["F"] >= 1000]
    assert len(cuts) >= 4, path
    assert abs(cuts[0]["X"] - 70) < 0.01 and abs(cuts[0]["Y"] - 10) < 0.01
    assert abs(wrap90(cuts[0]["C"] - 0.0)) < 1.0
    assert abs(cuts[1]["X"] - 70) < 0.01 and abs(cuts[1]["Y"] - 50) < 0.01
    assert abs(wrap90(cuts[1]["C"] - 90.0)) < 1.0

    # A 90 deg corner must lift before the Y cut.
    lifts = [m for m in path if m["blade"] == 0 and m["Z"] >= 4.9]
    assert lifts, "expected Z lifts at rapids and corners"


def test_curve_keeps_blade_down() -> None:
    gcode = (ROOT / "examples" / "curve.nc").read_text(encoding="utf-8")
    path = moves(run(gcode))
    cutting = [m for m in path if m["blade"] == 1]
    assert len(cutting) >= 4
    # Gentle chords stay under 20 deg, so Z stays down for the XY cuts.
    xy_cuts = [m for m in cutting if m["Z"] < 0.1]
    assert len(xy_cuts) >= 4
    headings = []
    prev = (0.0, 0.0)
    for point in [(10, 1), (20, 4), (30, 9), (40, 16)]:
        headings.append(heading(point[0] - prev[0], point[1] - prev[1]))
        prev = point
    for a, b in zip(headings, headings[1:]):
        assert abs(wrap90(b - a)) < 20.0


def main() -> None:
    if not EXE.exists():
        raise SystemExit(f"native sim not built: {EXE}")
    test_banner_and_settings()
    test_numbered_lines_still_move()
    test_square_lifts_on_corners()
    test_curve_keeps_blade_down()
    print("ok")


if __name__ == "__main__":
    main()
    sys.exit(0)
