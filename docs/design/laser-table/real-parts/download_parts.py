"""Download catalogued real-component models used by assembly.sculta."""

from __future__ import annotations

import json
import ssl
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PARTS = ROOT / "parts"
SOURCES = ROOT / "sources"
PARTS.mkdir(exist_ok=True)
SOURCES.mkdir(exist_ok=True)

CTX = ssl.create_default_context()
UA = {"User-Agent": "vesteera-laser-table/1.0"}


def fetch(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, context=CTX, timeout=120) as resp:
        dest.write_bytes(resp.read())
    print(f"OK {dest.name} ({dest.stat().st_size} bytes)")


def step_parts(part_id: str, stem: str | None = None) -> None:
    api = f"https://api.step.parts/v1/parts/{part_id}"
    req = urllib.request.Request(api, headers=UA)
    with urllib.request.urlopen(req, context=CTX, timeout=60) as resp:
        rec = json.loads(resp.read().decode("utf-8"))
    name = stem or part_id
    glb = SOURCES / f"{name}.glb"
    fetch(rec["glbUrl"], glb)
    # Keep a STEP copy as the canonical CAD file.
    step = SOURCES / f"{name}.step"
    try:
        fetch(rec["stepUrl"], step)
    except Exception as exc:  # noqa: BLE001
        print(f"STEP skip {part_id}: {exc}")


STEP_PARTS = [
    ("vslot_2040_l1500", "vslot_2040_l1500"),
    ("vslot_2040_l1000", "vslot_2040_l1000"),
    ("vslot_2040_l0750", "vslot_2040_l0750"),
    ("vslot_2080_l1500", "vslot_2080_l1500"),
    ("vslot_v_wheel_solid", "vwheel"),
    ("vslot_eccentric_spacer_6mm", "eccentric_spacer"),
    ("vslot_gantry_plate_standard", "gantry_plate"),
    ("vslot_motor_plate_nema23", "motor_plate_nema23"),
    ("vslot_motor_plate_nema17", "motor_plate_nema17"),
    ("vslot_corner_plate", "corner_plate"),
    ("stepper_motor_nema23_l0060_single_shaft", "nema23"),
    ("stepper_motor_nema17_l0040_single_shaft", "nema17"),
    ("nema23_l_bracket", "nema23_bracket"),
    ("nema17_l_bracket", "nema17_bracket"),
    ("gt2_pulley_20t_bore6_35_w6", "pulley_nema23"),
    ("gt2_pulley_20t_bore5_w6", "pulley_nema17"),
    ("gt2_smooth_idler_bore5_w6", "idler"),
    ("gt2_screw_adjust_tensioner_w6", "tensioner"),
    ("axial_fan_120x120x38_simple", "fan120"),
    ("axial_fan_60x60x25_simple", "fan60"),
    ("gasketed_project_box_200x120x60", "controller_box"),
    ("bearing_608zz", "bearing_608"),
    ("linear_limit_switch_flag_12mm", "endstop_flag"),
]

# Keep the previously used mechanical endstop if the catalog has no microswitch body.
EXISTING_ENDSTOP = PARTS / "endstop.stl"


def main() -> None:
    for part_id, stem in STEP_PARTS:
        try:
            step_parts(part_id, stem)
        except Exception as exc:  # noqa: BLE001
            print(f"FAIL {part_id}: {exc}")

    for name, url in [
        ("mirror.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Head/mirror%20mount.stl"),
        ("head.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Head/lens%20mount.stl"),
        ("carriage.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Head/carriage%20block.stl"),
        ("head_cover.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Head/head%20cover.stl"),
        ("face_block.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Head/face%20block.stl"),
        ("y_motor_mount_l.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Y%20Drive/Left%20Motor%20Mount.stl"),
        ("y_motor_mount_r.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/Y%20Drive/Right%20Motor%20Mount.stl"),
        ("x_drive_mid.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/X%20Drive/X%20Drive%20Mid.stl"),
        ("x_idler_mid.stl", "https://raw.githubusercontent.com/ludicrouslabs/Laser/main/STL's/X%20Drive/X%20Idler%20Mid.stl"),
    ]:
        try:
            fetch(url, PARTS / name)
        except Exception as exc:  # noqa: BLE001
            print(f"FAIL {name}: {exc}")

    try:
        fetch(
            "https://github.com/RyLeeHarrison/Vox-Laser-Cutter/raw/master/vox.step",
            SOURCES / "vox.step",
        )
    except Exception as exc:  # noqa: BLE001
        print(f"FAIL vox.step: {exc}")

    try:
        fetch(
            "https://data.mendeley.com/public-files/datasets/mjzksgsykm/files/a858ff97-6a8f-4f6a-be2b-bc88218a8923/file_downloaded",
            SOURCES / "Immersion_bath_CAD.zip",
        )
    except Exception as exc:  # noqa: BLE001
        print(f"FAIL chiller zip: {exc}")

    if EXISTING_ENDSTOP.exists():
        print(f"kept existing {EXISTING_ENDSTOP.name}")


if __name__ == "__main__":
    main()
