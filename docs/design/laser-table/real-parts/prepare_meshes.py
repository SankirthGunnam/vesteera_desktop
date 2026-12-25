"""Convert downloaded CAD into millimetre STL files centred for Sculta."""

from __future__ import annotations

import zipfile
from pathlib import Path

import numpy as np
import trimesh

ROOT = Path(__file__).resolve().parent
PARTS = ROOT / "parts"
SOURCES = ROOT / "sources"
PARTS.mkdir(exist_ok=True)


def as_mesh(obj) -> trimesh.Trimesh:
    if isinstance(obj, trimesh.Scene):
        geoms = [g for g in obj.geometry.values() if isinstance(g, trimesh.Trimesh)]
        if not geoms:
            raise ValueError("empty scene")
        return trimesh.util.concatenate(geoms)
    return obj


def to_mm(mesh: trimesh.Trimesh) -> trimesh.Trimesh:
    mesh = mesh.copy()
    # cascadio/OCCT STEP import is in metres; catalog parts are millimetre-scale hardware.
    if float(np.max(mesh.extents)) < 5.0:
        mesh.apply_scale(1000.0)
    return mesh


def centre(mesh: trimesh.Trimesh) -> trimesh.Trimesh:
    mesh = mesh.copy()
    mesh.apply_translation(-mesh.bounds.mean(axis=0))
    return mesh


def save_stl(mesh: trimesh.Trimesh, name: str) -> None:
    mesh = centre(to_mm(as_mesh(mesh)))
    dest = PARTS / name
    mesh.export(dest)
    print(f"{name}: faces={len(mesh.faces)} extents={[round(float(x), 2) for x in mesh.extents]}")


def convert_step(src: Path, dest_name: str) -> None:
    save_stl(trimesh.load(src, force="mesh"), dest_name)


STEP_EXPORTS = {
    "vslot_2040_l1500.step": "ex2040_1500.stl",
    "vslot_2040_l1000.step": "ex2040_1000.stl",
    "vslot_2080_l1500.step": "ex2080_1500.stl",
    "nema23.step": "nema23.stl",
    "nema17.step": "nema17.stl",
    "pulley_nema23.step": "pulley_nema23.stl",
    "pulley_nema17.step": "pulley_nema17.stl",
    "idler.step": "idler.stl",
    "fan120.step": "fan120.stl",
    "fan60.step": "fan60.stl",
    "bearing_608.step": "bearing_608.stl",
}


def extract_vox() -> None:
    scene = trimesh.load(SOURCES / "vox.step")
    wanted = {
        "Wheel (2) (1)": "vwheel.stl",
        "Motor Plate": "motor_plate.stl",
        "Y-Plate": "y_plate.stl",
        "Y-2040 500": "ex2040.stl",
        "20T": "pulley_vox.stl",
        "Corner bracket (1)": "corner_bracket.stl",
        "COMPOUND": "nema_vox.stl",
        "Ball Bearing 5 (2) (1)": "bearing_625.stl",
        "Lock Nut M5 (2) (1)": "locknut_m5.stl",
        "8mm Spacer (2)": "spacer_8mm.stl",
        "Precision Shim (2) (1)": "shim.stl",
    }
    found = set()
    for name, geom in scene.geometry.items():
        if name in wanted and wanted[name] not in found:
            save_stl(geom, wanted[name])
            found.add(wanted[name])
    missing = set(wanted.values()) - found
    if missing:
        print("missing vox parts:", sorted(missing))
        print("available:", sorted(scene.geometry)[:40], "...")


def recentre_existing(name: str) -> None:
    path = PARTS / name
    if not path.exists():
        return
    save_stl(trimesh.load(path, force="mesh"), name)


def try_chiller_zip() -> None:
    zpath = SOURCES / "immersion_bath_CAD_v2.zip"
    if not zpath.exists():
        print("no chiller zip")
        return
    out = SOURCES / "immersion"
    out.mkdir(exist_ok=True)
    with zipfile.ZipFile(zpath) as zf:
        zf.extractall(out)
        print("chiller zip contents:")
        for n in zf.namelist():
            print(" ", n)


def main() -> None:
    extract_vox()
    for src_name, dest_name in STEP_EXPORTS.items():
        convert_step(SOURCES / src_name, dest_name)
    for name in [
        "mirror.stl",
        "head.stl",
        "carriage.stl",
        "head_cover.stl",
        "face_block.stl",
        "endstop.stl",
        "y_motor_mount_l.stl",
        "y_motor_mount_r.stl",
        "x_drive_mid.stl",
        "x_idler_mid.stl",
    ]:
        recentre_existing(name)
    try_chiller_zip()


if __name__ == "__main__":
    main()
