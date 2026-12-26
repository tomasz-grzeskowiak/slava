"""Heads of the people, put together from the SLAVA pack of faces, hair and beards.

Two groups: the ready-made characters of data/characters.json (c01-c80), who have names, marks and
jewels of their own, and one head for each face of the pack (t01-t72), for the bandits and for
the case that a village outgrows its characters.

The pack ("SLAVA-Wlosy-i-Twarze") has 72 faces, 96 hairstyles and 12 beards as separate
pictures of the same size, so any of them fit together. Here every face gets a hairstyle of its
own, so no two people of a village look alike. The first 24 of the t-heads are the author's own combinations
(Portrety/Ustawienia.json), the others are listed in PEOPLE.

The colouring of hair, skin and eyes and the back of the head follow src/looks.js of the pack.
Used by import_motion.py.
"""

from __future__ import annotations

import json
import math
from concurrent.futures import ProcessPoolExecutor
from functools import partial
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import beards

CHARACTERS = Path(__file__).resolve().parent.parent / "data" / "characters.json"

SIZE = (332, 632)          # of every picture in the pack
FRAME = (166, 200)         # the head's rectangle in the motion library, half as large
HAT_LINE = 62              # a hat covers the head above this height (in the units of FRAME)
# Colours of hair: twelve of the pack and three warmer ones.
BLOND, BROWN, GINGER, AUBURN, DARK, BLACK, GREY, WHITE, RED, CHESTNUT, ASH, UMBER, HONEY, COPPER, COCOA = range(15)
COLOURS = dict(blond=BLOND, brown=BROWN, ginger=GINGER, auburn=AUBURN, dark=DARK, black=BLACK, grey=GREY, white=WHITE, red=RED,
               chestnut=CHESTNUT, ash=ASH, umber=UMBER, honey=HONEY, copper=COPPER, cocoa=COCOA)
TINTS = ((1.99, 1.45, .65), (1.41, 1.05, .61), (1.67, .66, .29), (1.26, .62, .39), (1, .68, .44), (.40, .33, .33),
         (1.10, 1.06, 1.02), (1.67, 1.57, 1.42), (1.11, .36, .33), (1.14, .86, .67), (1.6, 1.36, 1.09), (.74, .61, .58), (1.75, 1.12, .52), (1.48, .72, .34), (1.06, .68, .44))
TONES = ("daa34e", "b47940", "c05924", "873b21", "522f21", "231c24", "999698", "e9dfce", "732121", "6c4835", "cbaa83", "49342c", "c58a40", "a85c2c", "6b4228")
SKINS = ((1.1, 1.16, 1.2), (1, 1, 1), (.94, .83, .76), (.81, .65, .6), (.64, .49, .43), (.46, .34, .32))
# Hairstyles with gold, amber or flowers whose colour must stay (0-based, from looks.js).
GOLDEN = {4, 5, 7, 15, 20, 22, 23, 30, 33, 37, 43, 44, 46, 52, 54, 55, 57, 58, 68, 71, 72, 74, 76, 78, 79, 81, 83, 85, 86, 87, 88, 89, 90, 91, 92, 93, 95}
FLOWERY = {46, 58, 85, 87, 89, 92}
MEN = set(range(1, 13)) | set(range(25, 37)) | set(range(49, 55)) | set(range(61, 69))
# face: (hair, colour, beard or 0, skin, eyes or -1), numbers as in the names of the files.
PEOPLE = {
    1: (4, DARK, 4, 1, 3), 2: (61, CHESTNUT, 0, 1, 0), 3: (1, BROWN, 0, 0, 1), 4: (31, BLACK, 1, 2, -1),
    5: (29, UMBER, 6, 1, 2), 6: (11, WHITE, 12, 1, 0), 7: (25, GINGER, 0, 0, 2), 8: (68, DARK, 5, 1, 4),
    9: (7, BLOND, 0, 0, 0), 10: (84, AUBURN, 10, 1, 3), 11: (70, GREY, 7, 1, -1), 12: (66, BLACK, 3, 2, -1),
    25: (26, ASH, 0, 0, 1), 26: (28, DARK, 0, 1, 4), 27: (32, UMBER, 5, 1, 0), 28: (64, AUBURN, 8, 1, 2),
    29: (72, CHESTNUT, 4, 1, 1), 30: (12, BLACK, 2, 2, -1), 31: (9, BROWN, 0, 0, 3), 32: (30, BLOND, 0, 1, 0),
    33: (10, GINGER, 2, 0, 2), 34: (69, UMBER, 11, 2, -1), 35: (67, WHITE, 6, 1, 0), 36: (36, GREY, 9, 1, 4),
    49: (77, BLACK, 9, 2, -1), 53: (33, BROWN, 0, 0, -1),
    13: (49, BLACK, 0, 0, 2), 14: (15, BROWN, 0, 1, 1), 15: (47, GINGER, 0, 0, 2), 16: (24, DARK, 0, 1, 3),
    17: (53, BLOND, 0, 0, 0), 18: (40, WHITE, 0, 1, 0), 19: (16, UMBER, 0, 2, -1), 20: (52, AUBURN, 0, 1, 4),
    21: (37, GINGER, 0, 0, 1), 22: (41, CHESTNUT, 0, 1, 3), 23: (45, GREY, 0, 1, 0), 24: (51, BLACK, 0, 2, 2),
    37: (43, ASH, 0, 0, 2), 38: (54, UMBER, 0, 1, 0), 39: (60, AUBURN, 0, 0, 1), 41: (59, BLOND, 0, 0, 0),
    42: (46, CHESTNUT, 0, 1, 2), 43: (21, BROWN, 0, 0, 3), 44: (58, BLACK, 0, 2, -1), 45: (56, AUBURN, 0, 1, 4),
    46: (48, GREY, 0, 0, 0), 47: (19, WHITE, 0, 1, 0),
}


def light(rgb: np.ndarray) -> np.ndarray:
    return rgb @ np.array([.38, .54, .08])


def dye(rgba: np.ndarray, tint: int, hair: int | None, painted: bool = True) -> np.ndarray:
    """Another colour of hair. Metal, flowers and ribbons keep theirs. `hair` is None for a beard.
    The hair of the pack is `painted` auburn; the beards of tools/beards.py are a little browner."""
    if tint == AUBURN and painted:
        return rgba
    out = rgba.astype(float)
    r, g, b = out[..., 0], out[..., 1], out[..., 2]
    kept = out[..., 3] < 8
    if hair is not None:
        kept |= ((g > r * .81) & (g > 50)) | (b > g + 8) | ((r > 100) & (g < .35 * r) & (b > .42 * g))
        if hair in GOLDEN:
            kept |= (r > 136) & (g > .64 * r) & (b < .47 * g)
        if hair in FLOWERY:
            kept |= (g > r * .8) & (b > r * .55) & (r > 160)
    shine = np.clip((light(out[..., :3]) - 91) / 144, 0, 1)[..., None] * (.27 if tint == BLACK else .64)
    tone = np.array(TINTS[tint])
    dyed = light(out[..., :3])[..., None] * (tone + (1 - tone) * shine) * (.84 if tint == BLACK else 1)
    out[..., :3] = np.where(kept[..., None], out[..., :3], dyed)
    return np.clip(out, 0, 255).round().astype(np.uint8)


def paint_face(rgba: np.ndarray, skin: int, iris: list | None, eyes: str | None) -> np.ndarray:
    out = rgba.astype(float)
    r, g, b = out[..., 0], out[..., 1], out[..., 2]
    flesh = (out[..., 3] > 0) & (r > b + 17) & (g > .38 * r) & (r > 64)
    tone = np.array(SKINS[skin])
    shade = tone + (1 - tone) * np.maximum(0, (light(out[..., :3]) - 176) / 115)[..., None]
    out[..., :3] = np.where(flesh[..., None], out[..., :3] * shade, out[..., :3])
    if iris and eyes:
        colour = np.array([int(eyes[i:i + 2], 16) for i in (0, 2, 4)], float)
        for x, y in iris:
            x, y = round(x * 2), round(y * 2)
            for dy in range(-4, 5):
                for dx in range(-4, 5):
                    if dx * dx + dy * dy > 16:
                        continue
                    pixel = out[y + dy, x + dx]
                    level = pixel[0] * .3 + pixel[1] * .6 + pixel[2] * .1
                    if 24 <= level <= 152:
                        pixel[:3] = colour * min(1, level / 78)
    return np.clip(out, 0, 255).round().astype(np.uint8)


def back_of(hair: Image.Image, tint: int) -> Image.Image:
    """The head from behind: a round skull in the colour of the hair, the hair and some strands, as
    in the pack. Where the face would be, there is hair too: the hair of the back of the head,
    mirrored."""
    ys, xs = (np.mgrid[0:SIZE[1], 0:SIZE[0]] + .5) / 2
    tone = np.array([int(TONES[tint][i:i + 2], 16) for i in (0, 2, 4)], float)
    # A canvas gradient between the circles (64, 46, r 3) and (84, 69, r 46).
    dx, dy, dr = 20., 23., 43.
    a = dx * dx + dy * dy - dr * dr
    half = (xs - 64) * dx + (ys - 46) * dy + 3 * dr
    c = (xs - 64) ** 2 + (ys - 46) ** 2 - 9
    t = (half - np.sqrt(np.maximum(0, half * half - a * c))) / a
    t = np.clip(t, 0, 1)[..., None]
    gleam = tone + (np.array([255., 189, 115]) - tone) * (.25 if tint in (BLACK, DARK, UMBER, GREY, WHITE) else .7)
    rim = np.array([55., 29, 25])
    skull = np.where(t < .38, gleam + (tone - gleam) * t / .38, np.where(t < .91, tone, tone + (rim - tone) * (t - .91) / .09))
    inside = ((xs - 83) / 35) ** 2 + ((ys - 73) / 38) ** 2 <= 1
    neck = (xs >= 69) & (xs < 96) & (ys >= 91) & (ys < 117)
    out = np.zeros((SIZE[1], SIZE[0], 4), np.uint8)
    out[neck] = (158, 102, 62, 255)
    out[inside, :3] = np.clip(skull[inside], 0, 255)
    out[inside, 3] = 255
    head = Image.fromarray(out, "RGBA")
    round_back = Image.fromarray((inside * 255).astype(np.uint8), "L")
    for shift, turned in ((14, True), (-26, True), (10, False)):  # from the edges to the middle
        other = hair.transpose(Image.FLIP_LEFT_RIGHT) if turned else hair
        moved = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        moved.paste(other, (shift, 6 if turned else 18))
        cover = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        cover.paste(moved, (0, 0), round_back)
        head.alpha_composite(cover)
    head.alpha_composite(hair)
    strands = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    for i in range(44):
        x = 57 + 1.18 * i
        p = np.array([(81, 39), (x + math.sin(i) * 6, 43), (x + math.cos(i) * 8, 76), (x + 2 * math.cos(i), 100 + math.cos(i) * 5)])
        s = np.linspace(0, 1, 24)[:, None]
        line = (1 - s) ** 3 * p[0] + 3 * (1 - s) ** 2 * s * p[1] + 3 * (1 - s) * s * s * p[2] + s ** 3 * p[3]
        layer = Image.new("RGBA", SIZE, (0, 0, 0, 0))
        ImageDraw.Draw(layer).line([tuple(q * 2) for q in line], fill=(40, 21, 23, 60) if i % 4 else (255, 214, 153, 40), width=2 if i % 3 else 3)
        strands.alpha_composite(layer)
    head.alpha_composite(strands)
    return head


MARKS = ("freckles", "cheek_scar", "brow_scar", "mole", "indigo", "ochre")
JEWELS = {"gold": "#ffc455", "silver": "#dce4ef", "amber": "#f99f23", "coral": "#c73b21", "jade": "#69943a", "pearl": "#c3d3de"}


def details(mark: str | None, jewel: str | None) -> Image.Image:
    """Freckles, scars, war paint and earrings, drawn as in the pack."""
    grow = 8
    layer = Image.new("RGBA", (SIZE[0] // 2 * grow, 130 * grow))
    pen = ImageDraw.Draw(layer)

    def line(x, y, u, v, colour, width):
        pen.line([(x * grow, y * grow), (u * grow, v * grow)], fill=colour, width=round(width * grow))

    def dot(x, y, r, colour):
        pen.ellipse([(x - r) * grow, (y - r) * grow, (x + r) * grow, (y + r) * grow], fill=colour)

    if mark == "freckles":
        for j in range(58):
            v, w = math.sin(9 * j + 2.6) * 7, math.sin(17 * j) * 5
            dot(81 + v * 1.35, 81.7 + w - .23 * v, .33 + .38 * (j % 3) / 2, "#8e3b1db8")
    elif mark in ("cheek_scar", "brow_scar"):
        x, y, u, v = (69, 95, 89, 76) if mark == "cheek_scar" else (79, 54, 94, 83)
        line(x, y, u, v, "#8f422fae", 1.6)
        line(x + .6, y, u + .6, v, "#ffbca8", .59)
    elif mark == "mole":
        dot(82, 88, 1.1, "#54251d")
    elif mark in ("indigo", "ochre"):
        for i in range(2):
            line(70, 84.5 + i * 4, 84, 78.6 + i * 4, "#304260d9" if mark == "indigo" else "#ab3424d9", 2.45)
    elif mark:
        raise KeyError(mark)
    if jewel:
        metal = JEWELS["silver" if jewel in ("silver", "pearl") else "gold"]

        def ring(x, y, r):
            for width, colour in ((2.2, "#552e17"), (1.25, metal)):
                a, b = r + width / 2, r * 1.2 + width / 2
                pen.ellipse([(x - a) * grow, (y - b) * grow, (x + a) * grow, (y + b) * grow], outline=colour, width=round(width * grow))
            dot(x - .82 * r, y - 1.6, .65, "#fffada")

        ring(63, 96, 4.8 if jewel == "gold" else 2.55)
        if jewel == "silver":
            ring(58.7, 94, 2.1)
        if jewel not in ("gold", "silver"):
            line(63, 99, 63, 107, metal, 1.27)
            for i in range(3):
                dot(63, 101 + i * 3.4, 2 + i * .55, "#512919")
                dot(63, 101 + i * 3.4, 1.4 + i * .52, JEWELS[jewel])
                dot(62.5, 100 + i * 3.4, .64, "#fff5b9")
    out = Image.new("RGBA", SIZE)
    out.paste(layer.resize((SIZE[0], 260), Image.LANCZOS), (0, 0))
    return out


def _head(pack: Path, files: dict, meta: dict, full: bool, look: dict) -> dict:
    """The pictures of one head, at half size, or at `full` size and then without the back: from the front, from behind, and both without the
    hair on top, which is what stays under a hat."""

    def load(number: str) -> np.ndarray:
        image = np.asarray(Image.open(pack / files[number]["file"]).convert("RGBA"))
        assert image.shape[:2] == (SIZE[1], SIZE[0]), number
        return image

    number, tint = look["face"], look["tint"]
    iris = meta["iris"][number - 1] if number <= len(meta["iris"]) else None
    eyes = meta["eyes"][look["eyes"]] if look.get("eyes", -1) >= 0 else None
    face = Image.fromarray(paint_face(load("T%02d" % number), look["skin"], iris, eyes), "RGBA")
    front = face.copy()
    front.alpha_composite(details(look.get("mark"), look.get("jewel")))
    hair = Image.fromarray(dye(load("W%02d" % look["hair"]), tint, look["hair"] - 1), "RGBA")
    front.alpha_composite(hair)
    beard = look.get("beard")
    if isinstance(beard, str):
        piece, ornament = beards.piece(beard)
        dyed = Image.fromarray(dye(np.asarray(piece), tint, None, painted=False), "RGBA")
        dyed.paste(piece, (0, 0), ornament)
        front.alpha_composite(dyed)
    elif beard:
        front.alpha_composite(Image.fromarray(dye(load("Z%02d" % beard), tint, None), "RGBA"))
    if full:  # for a portrait nobody turns around
        rear = Image.new("RGBA", SIZE)
    else:
        rear = back_of(hair, tint)
    ys, xs = (np.mgrid[0:SIZE[1], 0:SIZE[0]] + .5) / 2
    top = ys < HAT_LINE + 2  # a little overlap hides the seam
    skull = Image.fromarray(((((xs - 83) / 33) ** 2 + ((ys - 73) / 35) ** 2 <= 1) & top).astype(np.uint8) * 255, "L")
    under_front, under_rear = Image.new("RGBA", SIZE), Image.new("RGBA", SIZE)
    under_front.paste(face, (0, 0), Image.fromarray(top.astype(np.uint8) * 255, "L"))
    under_rear.paste(rear, (0, 0), skull)
    half = (SIZE[0] // 2, SIZE[1] // 2)
    pictures = dict(front=front, rear=rear, under_front=under_front, under_rear=under_rear)
    if full:
        return {**look, **pictures}
    return {**look, **{side: image.resize(half, Image.LANCZOS) for side, image in pictures.items()}}


def compose(pack: Path, full: bool = False) -> list[dict]:
    """All heads: id, name, gender, hat, build and the pictures of _head."""
    files = {i["id"]: i for i in json.loads((pack / "Katalog.json").read_text(encoding="utf-8"))["items"]}
    meta = json.loads((pack / "src" / "atlas.json").read_text(encoding="utf-8"))
    looks = {number: dict(hair=hair, tint=tint, beard=beard, skin=skin, eyes=eyes) for number, (hair, tint, beard, skin, eyes) in PEOPLE.items()}
    for look in json.loads((pack / "Portrety" / "Ustawienia.json").read_text(encoding="utf-8")):
        looks[look["face"] + 1] = dict(hair=look["hair"] + 1, tint=look["tint"], beard=look["beard"] + 1, skin=min(look["skin"], 3), eyes=-1, name=look["name"])
    hairs = [look["hair"] for look in looks.values()]
    assert len(looks) == 72 and len(set(hairs)) == 72, "every face needs a hairstyle of its own"
    everybody = [{"name": files["T%02d" % number]["title"], **look, "id": "t%02d" % number, "face": number, "gender": "m" if number in MEN else "f"}
                 for number, look in sorted(looks.items())]
    ready = [c for trade, people in json.loads(CHARACTERS.read_text(encoding="utf-8")).items() if trade != "_note" for c in people]
    assert len({c["hair"] for c in ready}) == len({c["name"] for c in ready}) == len(ready), "every character has a hairstyle and a name of their own"
    for c in ready:
        assert (c["face"] in MEN) == (c["gender"] == "m"), c["name"]
        everybody.append({"skin": 1, **c, "tint": COLOURS[c["colour"]]})
    with ProcessPoolExecutor(max_workers=8) as pool:
        return list(pool.map(partial(_head, pack, files, meta, full), everybody, chunksize=4))


if __name__ == "__main__":  # a sheet with all heads, to look at
    import sys
    heads = compose(Path(sys.argv[1]))
    rows = -(-len(heads) // 18)
    sheet = Image.new("RGB", (18 * 90, 2 * rows * 172), (92, 116, 60))
    for i, head in enumerate(heads):
        for k, side in enumerate(("front", "rear")):
            picture = head[side].resize((90, 171), Image.LANCZOS)
            sheet.paste(picture, (i % 18 * 90, (i // 18 * 2 + k) * 172), picture)
    sheet.save(sys.argv[2])
