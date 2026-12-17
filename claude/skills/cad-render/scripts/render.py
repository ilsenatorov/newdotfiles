#!/usr/bin/env python3
"""Render STEP or STL files to PNGs headlessly with pyvista (no FreeCAD, no X server).

Run with ~/.venvs/build123d/bin/python.

Usage:
  render.py --out DIR --part a.step --part "b.stl@15,0,1.75#e8590c" [options]

A part spec is PATH[@X,Y,Z][#RRGGBB]. @ moves the part, which lets several parts
be shown assembled. Options:
  --views iso,top,front,right,bottom   views to save (default: iso,top,front,right,bottom)
  --section x=12                       also save a cut view at this plane (x, y or z)
  --size 1400x1000                     image size in pixels
  --name assembly                      output file prefix (default: first part's name)

Prints the overall size and one line per image. Exits non-zero if an image is blank.
"""

import argparse
import re
import sys
import tempfile
from pathlib import Path

import numpy as np
import pyvista as pv
from PIL import Image, ImageDraw

PALETTE = ["1c7ed6", "e8590c", "2f9e44", "ae3ec9", "f08c00", "0ca678"]
# camera direction (from the part towards the camera) and view-up
VIEWS = {
    "iso": ((1, -1, 0.8), (0, 0, 1)),
    "top": ((0, 0, 1), (0, 1, 0)),
    "bottom": ((0, 0, -1), (0, 1, 0)),
    "front": ((0, -1, 0), (0, 0, 1)),
    "right": ((1, 0, 0), (0, 0, 1)),
}


def load(path: str) -> pv.PolyData:
    if path.lower().endswith((".step", ".stp")):
        from build123d import export_stl, import_step

        with tempfile.TemporaryDirectory() as d:
            tmp = str(Path(d) / "m.stl")
            export_stl(import_step(path), tmp, tolerance=0.01, angular_tolerance=0.1)
            return pv.read(tmp)
    return pv.read(path)


def parse_part(spec: str):
    m = re.fullmatch(r"(?P<path>[^@#]+)(@(?P<pos>[^#]+))?(#(?P<col>[0-9a-fA-F]{6}))?", spec)
    if not m:
        sys.exit(f"bad --part {spec!r}: want PATH[@X,Y,Z][#RRGGBB]")
    pos = [float(v) for v in m["pos"].split(",")] if m["pos"] else [0, 0, 0]
    if len(pos) != 3:
        sys.exit(f"bad position in {spec!r}")
    return m["path"], pos, m["col"]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--part", action="append", required=True)
    ap.add_argument("--views", default="iso,top,front,right,bottom")
    ap.add_argument("--section")
    ap.add_argument("--size", default="1400x1000")
    ap.add_argument("--name")
    a = ap.parse_args()

    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    w, h = (int(v) for v in a.size.split("x"))
    meshes = []
    for i, spec in enumerate(a.part):
        path, pos, col = parse_part(spec)
        if not Path(path).is_file():
            sys.exit(f"missing part file: {path}")
        m = load(path).translate(pos, inplace=False)
        meshes.append((m, "#" + (col or PALETTE[i % len(PALETTE)])))
    name = a.name or Path(parse_part(a.part[0])[0]).stem
    bounds = np.array([m.bounds for m, _ in meshes])
    lo, hi = bounds[:, 0::2].min(0), bounds[:, 1::2].max(0)
    print(f"size {' x '.join(f'{v:.1f}' for v in hi - lo)} mm (x y z)")

    def shoot(path: Path, direction, up, section=None):
        p = pv.Plotter(off_screen=True, window_size=(w, h))
        p.set_background("white")
        for m, col in meshes:
            if section:
                axis, val = section
                normal = [0.0, 0.0, 0.0]
                normal[axis] = -1.0
                origin = [0.0, 0.0, 0.0]
                origin[axis] = val
                # keep the side below the plane (x<12) and cap it so the cut face is solid
                m = m.clip_closed_surface(normal=normal, origin=origin)
                if m.n_points == 0:
                    continue
            p.add_mesh(m, color=col, smooth_shading=False)
        centre = tuple((lo + hi) / 2)
        p.camera_position = [tuple(np.array(centre) + np.array(direction, float)), centre, up]
        p.reset_camera()
        p.camera.zoom(1.1)
        p.screenshot(str(path))
        p.close()

    made = []
    for v in (s.strip() for s in a.views.split(",")):
        if v not in VIEWS:
            sys.exit(f"unknown view {v!r}; choose from {', '.join(VIEWS)}")
        f = out / f"{name}_{v}.png"
        shoot(f, *VIEWS[v])
        made.append(f)
    if a.section:
        m = re.fullmatch(r"([xyzXYZ])=(-?[\d.]+)", a.section)
        if not m:
            sys.exit("--section wants x=12, y=3.5 or z=-1")
        axis = "xyz".index(m[1].lower())
        d = [0, 0, 0]
        d[axis] = 1  # camera on the + side looks at the cut face
        up = (0, 0, 1) if axis != 2 else (0, 1, 0)
        f = out / f"{name}_section_{m[1].lower()}{m[2]}.png"
        shoot(f, tuple(d), up, section=(axis, float(m[2])))
        made.append(f)

    # one sheet of every view, so a whole iteration can be checked in a single look
    tiles = [Image.open(f).convert("RGB") for f in made]
    cols = min(3, len(tiles))
    sheet = Image.new("RGB", (cols * w // 2, -(-len(tiles) // cols) * h // 2), "white")
    for i, (f, tile) in enumerate(zip(made, tiles)):
        xy = (i % cols * w // 2, i // cols * h // 2)
        sheet.paste(tile.resize((w // 2, h // 2)), xy)
        ImageDraw.Draw(sheet).text((xy[0] + 8, xy[1] + 8), f.stem, fill="black")

    bad = 0
    for f in made:
        ok = f.is_file() and (np.asarray(Image.open(f).convert("L")) < 250).mean() > 0.002
        print(f"{'ok   ' if ok else 'BLANK'} {f}")
        bad += not ok
    sheet.thumbnail((1800, 1800))  # images over 2000 px are rejected once a session holds many
    sheet.save(out / f"{name}_sheet.png")
    print(f"sheet {out / f'{name}_sheet.png'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
