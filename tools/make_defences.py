"""Make the pictures of the palisade, the gate and the watchtower.

The source art ("SLAVA-Wizualizacje.zip", unpacked) shows each of them whole. The game needs
pieces: a palisade is as long as the player draws it, a gate opens, and somebody stands
inside the tower, behind its railing. This script cuts the paintings up, nothing is drawn
from scratch:

- palisade: rows of stakes, half a map cell each, in three variants and both directions,
  and the carved post for ends, corners and every fourth cell;
- gate: without its side walls, slanted to the 2:1 slope of the map (the painting is
  flatter), with the doors shut and open;
- tower: the whole picture, and a second one with holes where a person can be seen.

Writes assets/world/defence_*.png and their entries in assets/manifest.json.

Usage:
    python tools/make_defences.py --source "<path>/SLAVA"
"""

from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art_src" / "world"
PALISADE = "01_Swiat/PNG/09_Infrastruktura/04_Palisada.png"
GATE = "01_Swiat/PNG/02_Grod/04_Brama_grodu.png"
TOWER = "01_Swiat/PNG/02_Grod/03_Wieza_straznicza.png"

HALF = 50          # pixels of the painting for half a map cell: two stakes
PALISADE_SCALE = 32.0 / HALF
TILE = (HALF, 250)
GROUND = 214       # row of a tile where the middle of the cell touches the ground
STRIPS = (151, 175, 200)  # first column of each variant, on the border between two stakes
POST = (52, 100, 114, 384)

GATE_MIDDLE = (242, 412)  # the ground in the middle of the passage
GATE_SCALE = 0.826        # its posts then stand two cells apart
GATE_SLANT = 0.285

TOWER_SCALE = 0.78
TOWER_FOOT = (157, 541)   # where the lower corner of a 2x2 plot falls
TOWER_FLOOR = (200, 229)      # feet of the person: behind the wide railing, where the head clears the roof
TOWER_WINDOWS = [
    [(78, 134), (89, 124), (130, 138), (150, 142), (150, 184), (128, 178), (128, 226), (107, 219), (107, 170), (78, 163)],
    [(170, 142), (188, 138), (222, 125), (229, 132), (229, 163), (170, 181)],
]


def ground_line(x: float) -> float:
    """Where the stakes of the painted palisade enter the ground."""
    return 322 - 0.57 * (x - 163)


def cut_strip(paint: Image.Image, first: int, dice: random.Random) -> Image.Image:
    """One map cell of stakes, straightened to the slope of the map, with a little of the grass."""
    out = Image.new("RGBA", (2 * HALF, TILE[1]))
    middle = first + HALF
    grass = 9.0
    for i in range(2 * HALF):
        x = first + i
        grass = min(15.0, max(4.0, grass + dice.uniform(-2.5, 2.5)))
        base = ground_line(x)
        column = paint.crop((x, 0, x + 1, int(base + grass)))
        target = GROUND - 0.5 * (x + 0.5 - middle)  # the same point in the tile
        out.paste(column, (i, round(target - base)))
    return out


def make_palisade(source: Path) -> tuple[Image.Image, dict]:
    paint = Image.open(source / PALISADE).convert("RGBA")
    dice = random.Random(7)
    post = paint.crop(POST)
    pixels = post.load()
    foot = 366 - POST[1]
    ragged = 8.0
    for x in range(post.width):  # the grass around its foot, without the edge of the picture
        ragged = min(13.0, max(3.0, ragged + dice.uniform(-2.5, 2.5)))
        curve = 5.0 * ((x - post.width / 2) / (post.width / 2)) ** 2
        for y in range(int(foot - curve + ragged), post.height):
            pixels[x, y] = (0, 0, 0, 0)
    portrait = paint.resize((paint.width // 2, paint.height // 2), Image.LANCZOS)  # for the panel
    right = 4 * HALF + post.width
    sheet = Image.new("RGBA", (right + portrait.width, len(STRIPS) * TILE[1]))
    for row, first in enumerate(STRIPS):
        strip = cut_strip(paint, first, dice)
        mirrored = strip.transpose(Image.FLIP_LEFT_RIGHT)
        # Columns: away along y, towards along y, away along x, towards along x.
        for column, (picture, left) in enumerate([(strip, HALF), (strip, 0), (mirrored, 0), (mirrored, HALF)]):
            sheet.paste(picture.crop((left, 0, left + HALF, TILE[1])), (column * HALF, row * TILE[1]))
    sheet.paste(post, (4 * HALF, 0))
    sheet.paste(portrait, (right, 0))
    return sheet, {
        "scale": PALISADE_SCALE, "tile": list(TILE), "ground": GROUND, "variants": len(STRIPS),
        "post": [4 * HALF, 0, post.width, post.height], "post_foot": [post.width / 2, foot],
        "portrait": [right, 0, portrait.width, portrait.height],
    }


def slant(picture: Image.Image, slope: float, around: float, room: int) -> Image.Image:
    out = Image.new("RGBA", (picture.width, picture.height + 2 * room))
    for x in range(picture.width):
        out.paste(picture.crop((x, 0, x + 1, picture.height)), (x, room - round(slope * (x - around))))
    return out


def make_gate(source: Path) -> tuple[Image.Image, dict]:
    paint = Image.open(source / GATE).convert("RGBA")
    # The side walls go. The stakes hid a corner of the upper floor: boards from above fill it.
    boards = paint.crop((112, 204, 146, 228))
    clear = Image.new("L", paint.size, 0)
    d = ImageDraw.Draw(clear)
    d.polygon([(0, 215), (111, 215), (111, 226), (146, 226), (146, 252), (152, 395), (158, 432), (163, 438), (163, 465), (0, 465)], fill=255)
    d.polygon([(334, 158), (427, 158), (427, 465), (300, 465), (322, 404), (338, 398), (338, 350), (334, 345)], fill=255)
    paint.paste((0, 0, 0, 0), (0, 0), clear)
    paint.paste(boards, (112, 224), boards)
    hole = [(182, 292), (206, 262), (234, 255), (292, 243), (305, 268), (305, 396), (240, 414), (182, 424)]
    opened = paint.copy()
    doorway = Image.new("L", paint.size, 0)
    ImageDraw.Draw(doorway).polygon(hole, fill=255)
    opened.paste((0, 0, 0, 0), (0, 0), doorway)
    # Open doors are the same doors seen from the edge.
    doors = Image.new("RGBA", paint.size)
    doors.paste(paint, (0, 0), doorway)
    for left, right, narrow, at in [(182, 235, 15, 182), (244, 305, 15, 290)]:
        leaf = doors.crop((left, 0, right, paint.height)).resize((narrow, paint.height), Image.LANCZOS)
        opened.alpha_composite(leaf, (at, 0))
    room = 70
    pictures = [slant(p, GATE_SLANT, GATE_MIDDLE[0], room) for p in (paint, opened)]
    box = pictures[0].getbbox()
    sheet = Image.new("RGBA", ((box[2] - box[0]) * 2, box[3] - box[1]))
    for i, picture in enumerate(pictures):
        sheet.paste(picture.crop(box), (i * (box[2] - box[0]), 0))
    return sheet, {"scale": GATE_SCALE, "size": [box[2] - box[0], box[3] - box[1]],
                   "portrait": [0, 0, box[2] - box[0], box[3] - box[1]],
                   "anchor": [GATE_MIDDLE[0] - box[0], GATE_MIDDLE[1] + room - box[1]]}


def make_tower(source: Path) -> tuple[Image.Image, Image.Image, dict]:
    paint = Image.open(source / TOWER).convert("RGBA")
    front = paint.copy()
    windows = Image.new("L", paint.size, 0)
    for window in TOWER_WINDOWS:
        ImageDraw.Draw(windows).polygon(window, fill=255)
    front.paste((0, 0, 0, 0), (0, 0), windows)
    return paint, front.crop((0, 0, paint.width, 260)), {
        "scale": TOWER_SCALE, "anchor": list(TOWER_FOOT), "frames": [1, 1],
        "floor": [TOWER_FLOOR[0] - TOWER_FOOT[0], TOWER_FLOOR[1] - TOWER_FOOT[1]],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", required=True, type=Path, help="unpacked SLAVA materials folder")
    source = parser.parse_args().source
    path = ROOT / "art_src" / "manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))

    def save(name: str, picture: Image.Image, info: dict, origin: str) -> None:
        picture.save(OUT / f"{name}.png", optimize=True)
        manifest[name] = {"path": f"res://assets/world/{name}.png", "source": origin, **info}

    save("defence_palisade", *make_palisade(source), PALISADE)
    save("defence_gate", *make_gate(source), GATE)
    tower, front, info = make_tower(source)
    save("defence_tower", tower, info, TOWER)
    save("defence_tower_front", front, info, TOWER)
    path.write_text(json.dumps(manifest, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8")
    print("Made the palisade, the gate and the tower")


if __name__ == "__main__":
    main()
