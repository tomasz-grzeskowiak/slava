"""Make every still picture of the game: houses, trees, walls, artefacts, portraits of animals.

The import tools put the paintings of the art packs into art_src/ (Godot does not look there).
This script sends all of them through tools/ink.py and writes assets/world, assets/items and
assets/manifest.json. It also makes the trees that the packs do not have: single trees cut out of
the painted groups, birches and willows put together from the leaves of the painted oak, the colours of
autumn, winter, spring and dusk, and the small stones and plants on the ground (assets/land/bits.png).

    python tools/draw_world.py              everything
    python tools/draw_world.py barn tree    only pictures whose name begins like this
"""

from __future__ import annotations

import json
import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import ink

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "art_src"
TOWER_FRONTS = {"defence_tower_front": "defence_tower", "defence_tower_front_back": "defence_tower_back"}
ITEM_DENSITY = 2.4

# Single trees cut out of the painted groups. A spruce is even on both sides: its free half is
# mirrored. "half" = the columns up to the middle of the trunk; "around" = a polygon.
SINGLES = {
    "spruce_small": ("tree_spruce", "half", 93, 172),
    "oak_small": ("tree_oak", "around", [(0, 218), (60, 206), (118, 214), (146, 236), (166, 262), (172, 286), (160, 310), (146, 330), (134, 344), (126, 372), (128, 400), (146, 432), (146, 460), (0, 460)]),
}
# Leaves of a season: the colour that takes the place of green. Light and shade stay.
SEASONS = {
    "autumn": {"tree_oak": (1.62, 0.72, 0.28), "oak_small": (1.70, 0.98, 0.28), "birch": (1.42, 1.02, 0.30), "bush_berries": (1.40, 0.70, 0.35)},
    "winter": {name: "snow" for name in ("tree_oak", "oak_small", "tree_spruce", "spruce_small", "birch", "rocks", "bush_berries")},
    "spring": {"tree_oak": (1.50, 0.86, 1.08), "oak_small": (1.92, 1.72, 1.74), "birch": (0.92, 1.05, 0.50)},
    "dusk": {"tree_oak": (0.62, 0.86, 0.80), "oak_small": (0.98, 0.72, 1.18), "tree_spruce": (0.50, 0.80, 0.80), "spruce_small": (0.50, 0.80, 0.80),
             "birch": (0.70, 0.95, 0.80), "willow": (0.66, 0.90, 0.72), "bush_berries": (0.92, 0.66, 1.12)},
    "red": {"rocks": "clay", "bush_berries": (1.25, 0.68, 1.10)},
}


# --- trees -------------------------------------------------------------------------------

def cut_out(group: Image.Image, way: str, *how) -> Image.Image:
    if way == "half":
        middle, top = how
        half = group.crop((0, top, middle, group.height))
        out = Image.new("RGBA", (2 * middle, half.height))
        out.paste(half.transpose(Image.FLIP_LEFT_RIGHT), (middle, 0))
        out.paste(half, (0, 0))
    else:
        mask = Image.new("L", group.size, 0)
        ImageDraw.Draw(mask).polygon(how[0], fill=255)
        out = Image.new("RGBA", group.size)
        out.paste(group, (0, 0), mask)
    return out.crop(out.getbbox())


# Tufts of leaves in the painted oak: left, top, right, bottom. Birches and willows, which no pack has,
# are put together from them, so that they come from the same brush.
TUFTS = [(212, 296, 268, 344), (282, 272, 342, 326), (250, 106, 322, 166), (236, 60, 290, 108), (262, 286, 318, 334), (84, 238, 140, 290)]
# The colours of the new leaves from the shade to the light.
BIRCH = [(30, 48, 18), (62, 88, 24), (104, 132, 32), (152, 172, 44), (198, 202, 66), (238, 226, 116)]
WILLOW = [(24, 42, 24), (48, 74, 34), (82, 110, 44), (122, 146, 58), (166, 178, 82), (208, 208, 122)]


def tufts(oak: Image.Image, ramp: list) -> list[np.ndarray]:
    """Bunches of painted leaves with ragged edges; their light and shade in other colours."""
    out = []
    dice = np.random.default_rng(6)
    for box in TUFTS:
        a = np.asarray(oak.crop(box), np.float32) / 255
        c, h, w = a[..., :3], a.shape[0], a.shape[1]
        leaf = ink.smooth(c[..., 1] - c[..., 0], -0.20, -0.08) * a[..., 3]
        ys, xs = np.mgrid[0:h, 0:w]
        ragged = ink._gauss(dice.normal(size=(h, w)).astype(np.float32), 2.2)
        far = np.hypot((xs - w / 2) / (w / 2), (ys - h / 2) / (h / 2)) + ragged / ragged.std() * 0.13
        grey = ink.light(c)
        level = np.clip((grey - np.quantile(grey, 0.03)) / (np.quantile(grey, 0.98) - np.quantile(grey, 0.03)), 0, 1) * (len(ramp) - 1)
        tones = np.array(ramp, np.float32) / 255
        low = np.minimum(level.astype(int), len(ramp) - 2)
        part = (level - low)[..., None]
        out.append(np.dstack([tones[low] * (1 - part) + tones[low + 1] * part, (leaf > 0.45) * (far < 0.92)]).astype(np.float32))
    return out


def put(im: Image.Image, tuft: np.ndarray, x: float, y: float, wide: float, tall: float, lit: float, turn: float) -> None:
    """One tuft with its middle at x, y; `lit` 1 = as painted."""
    a = tuft.copy()
    a[..., :3] = np.clip(a[..., :3] * lit * np.array([1, 1, 1.12 - 0.12 * lit], np.float32), 0, 1)
    stamp = Image.fromarray((a * 255).astype("uint8"), "RGBA").resize((max(2, round(wide)), max(2, round(tall))), Image.LANCZOS).rotate(turn, Image.BICUBIC, expand=True)
    im.alpha_composite(stamp, (max(0, round(x - stamp.width / 2)), max(0, round(y - stamp.height / 2))))


def grass_foot(d: ImageDraw.ImageDraw, dice, x, y, wide):
    for _ in range(int(wide * 1.6)):
        px = x + dice.uniform(-1, 1) * wide
        h = dice.uniform(5, 15) * (1.2 - abs(px - x) / wide)
        d.line([(px, y + 4), (px + dice.uniform(-4, 4), y - h)], fill=dice.choice([(52, 70, 24), (84, 104, 32), (120, 138, 44)]), width=3)


def trunk(im: Image.Image, dice, line: list, wide: float, bark: list) -> None:
    """A round stem along a line of points, light on the left like everything in the pack."""
    n = 60
    pts = np.array(line, float)
    t = np.linspace(0, len(pts) - 1, n)
    xs, ys = np.interp(t, range(len(pts)), pts[:, 0]), np.interp(t, range(len(pts)), pts[:, 1])
    d = ImageDraw.Draw(im)
    for i in range(n - 1):
        half = wide * (1 - 0.62 * i / n) + (wide * 0.8 * max(0, 1 - i / 5) ** 2)
        steps = max(3, int(half * 2))
        for k in range(steps):
            u = k / (steps - 1) * 2 - 1
            tone = bark[min(len(bark) - 1, int((u + 1) / 2 * len(bark) + dice.uniform(-0.5, 0.5)) if u > -0.95 else 1)]
            x = xs[i] + u * half
            d.line([(x, ys[i]), (xs[i + 1] + u * half, ys[i + 1] - 1)], fill=tone, width=2)


def birch(oak: Image.Image) -> Image.Image:
    dice = random.Random(5)
    leaves = tufts(oak, BIRCH)
    im = Image.new("RGBA", (330, 470))
    bark = [(246, 240, 224), (236, 230, 214), (214, 206, 194), (176, 168, 166), (128, 122, 130)]
    for x, foot, top, wide, crown in [(222, 446, 120, 6.5, 0.86), (112, 456, 52, 8.5, 1.0)]:
        lean = dice.uniform(-14, 14)
        line = [(x, foot), (x + lean * 0.2, foot - (foot - top) * 0.35), (x + lean, foot - (foot - top) * 0.7), (x + lean * 0.7, top)]
        at = lambda t: (np.interp(t * 3, range(4), [p[0] for p in line]), foot - (foot - top) * t)
        tall = foot - top
        places = []
        for k in range(150):  # a slender crown, widest below the middle, with twigs that hang down
            t = dice.uniform(0.34, 1.06)
            reach = 74 * crown * math.sin(min(1.0, (1.12 - t) / 0.72) * math.pi * 0.56) ** 0.8
            u = dice.uniform(-1, 1)
            px, py = at(min(t, 1))
            places.append((dice.random(), px + u * reach, py + abs(u) * 26 + dice.uniform(-6, 6), u, t))
        places.sort()
        for deep, px, py, u, t in places[:60]:
            put(im, dice.choice(leaves), px, py, 34, 30, 0.42 + 0.30 * deep, dice.uniform(-25, 25))
        trunk(im, dice, line, wide, bark)
        d = ImageDraw.Draw(im)
        for t, side in [(0.40, -1), (0.47, 1), (0.56, -1), (0.63, 1), (0.72, -1), (0.8, 1)]:
            px, py = at(t)
            d.line([(px, py), (px + side * 22, py - 26), (px + side * 40, py - 30)], fill=(120, 100, 92), width=3)
            d.line([(px, py - 1), (px + side * 21, py - 27)], fill=(206, 196, 184), width=1)
        for _ in range(22):  # dark marks across the bark
            t = dice.uniform(0.02, 0.9)
            px, py = at(t)
            r = wide * (1 - 0.6 * t)
            start = dice.uniform(-1, 0.4)
            d.line([(px + r * start, py), (px + r * (start + dice.uniform(0.4, 1.0)), py + 1)], fill=(62, 50, 48), width=dice.choice([2, 3]))
        for deep, px, py, u, t in places[60:]:
            light = 0.70 + 0.34 * deep - 0.20 * u + 0.16 * (t - 0.6)
            wide_of = dice.uniform(24, 36)
            put(im, dice.choice(leaves), px, py, wide_of, wide_of * 0.9, min(1.12, light), dice.uniform(-20, 20))
        grass_foot(d, dice, x, foot, 24)
    return im.crop(im.getbbox())


def willow(oak: Image.Image) -> Image.Image:
    dice = random.Random(9)
    leaves = tufts(oak, WILLOW)
    im = Image.new("RGBA", (470, 440))
    trunk(im, dice, [(224, 414), (232, 330), (222, 250), (236, 150)], 25, [(150, 104, 62), (132, 88, 54), (108, 70, 46), (80, 52, 40), (56, 38, 36)])
    d = ImageDraw.Draw(im)
    for _ in range(46):  # bark
        x, y = dice.uniform(206, 250), dice.uniform(190, 400)
        d.line([(x, y), (x + dice.uniform(-4, 4), y + dice.uniform(10, 26))], fill=dice.choice([(62, 42, 36), (170, 122, 74)]), width=2)
    for x, y in ((140, 110), (330, 112), (190, 80), (286, 78)):  # boughs
        d.line([(232, 210), ((232 + x) / 2, (190 + y) / 2), (x, y)], fill=(84, 56, 42), width=9)
    twigs = []
    for k in range(120):
        u = dice.uniform(-1, 1)
        twigs.append((dice.random(), u))
    twigs.sort()
    for deep, u in twigs:  # curtains of leaves
        x = 235 + u * 176
        top = 78 + 92 * u * u - 30 * (1 - deep) + 26 * deep
        long = dice.uniform(120, 218) * (1 - 0.25 * abs(u))
        if 0.45 < deep and abs(u) < 0.16:
            long *= 0.5  # the trunk can be seen
        for i in range(int(long / 9)):
            t = i * 9 / long
            wide_of = 21 * (1 - 0.45 * t)
            light = 0.34 + 0.52 * deep - 0.16 * u + 0.16 * (1 - t) + dice.uniform(-0.08, 0.08)
            put(im, dice.choice(leaves), x + u * 26 * math.sqrt(t) + dice.uniform(-3, 3), top + i * 9, wide_of, 24, min(1.1, light), dice.uniform(-12, 12))
    for k in range(110):  # the top of the crown
        u, v = dice.uniform(-1, 1), dice.uniform(-1, 1)
        if u * u + v * v > 1:
            continue
        put(im, dice.choice(leaves), 235 + u * 160, 84 + 62 * u * u + v * 40, 40, 34, min(1.12, 0.86 - 0.22 * u - 0.24 * v + dice.uniform(-0.06, 0.06)), dice.uniform(-20, 20))
    grass_foot(ImageDraw.Draw(im), dice, 226, 414, 50)
    return im.crop(im.getbbox())


def recolour(image: Image.Image, way) -> Image.Image:
    a = np.asarray(image, np.float32) / 255
    c, alpha = a[..., :3], a[..., 3]
    leaf = ink.smooth(c[..., 1] - c[..., 2], 0.03, 0.12) * ink.smooth(c[..., 1] - c[..., 0], -0.17, -0.07)  # also the yellow ones
    if way != "snow" and way != "clay":
        leaf = np.maximum(leaf, ink.smooth(c[..., 1], 0.44, 0.54) * ink.smooth(c[..., 1] - c[..., 2], 0.20, 0.30))
    green = ink.smooth(c[..., 1] - c[..., 2], 0.05, 0.16) * ink.smooth(c[..., 1] - c[..., 0], -0.12, -0.02)
    grey = ink.light(c)
    if way == "snow":  # lies on whatever looks up: bright places and upper edges
        above = np.zeros_like(alpha)
        for k in range(3, 13, 3):
            above += (np.vstack([np.zeros((k, alpha.shape[1]), np.float32), alpha[:-k]]) < 0.5) * 0.25
        yellow = ink.smooth(c[..., 1], 0.42, 0.52) * ink.smooth(c[..., 1] - c[..., 2], 0.14, 0.24)  # leaves in the sun
        lit = np.clip(ink.smooth(grey, 0.34, 0.50) * np.maximum(green, ink.smooth(grey, 0.5, 0.62)) + above + yellow, 0, 1)
        cold = c * (1 - 0.45 * green[..., None]) + (grey[..., None] * np.array([0.62, 0.80, 0.98])) * 0.45 * green[..., None]
        out = cold * (1 - lit[..., None]) + np.array([0.93, 0.95, 1.0]) * (0.80 + 0.25 * grey[..., None]) * lit[..., None]
    elif way == "clay":
        stone = (1 - green)[..., None]
        out = c * (1 - stone) + (grey[..., None] * np.array([1.62, 0.92, 0.72])) * stone
    else:
        out = c * (1 - leaf[..., None]) + np.clip(grey[..., None] * 1.12 * np.array(way), 0, 1) * leaf[..., None]
    return Image.fromarray((np.dstack([np.clip(out, 0, 1), alpha]) * 255 + 0.5).astype("uint8"))


# --- drawing -----------------------------------------------------------------------------

def shifted(info: dict, by: int) -> dict:
    out = dict(info)
    for key in ("anchor", "post_foot"):
        if key in out:
            out[key] = [out[key][0] + by, out[key][1] + by]
    return out


def still(name: str, info: dict, image: Image.Image) -> tuple[Image.Image, dict]:
    density = 1 / info["scale"]
    out = ink.draw(image, density)
    return out, shifted(info, ink.margin(density))


def palisade(info: dict, sheet: Image.Image) -> tuple[Image.Image, dict]:
    """The rows of stakes are cut in the middle of a stake or between two, and must meet again:
    each is drawn as part of an endless wall and cut afterwards."""
    density = 1 / info["scale"]
    m = ink.margin(density)
    w, h = info["tile"]
    rows, tall = info["variants"], h + 2 * m
    px, _, pw, ph = info["post"]
    qx, _, qw, qh = info["portrait"]
    out = Image.new("RGBA", (4 * w + pw + 2 * m + qw + 2 * m, rows * tall))
    for row in range(rows):
        cell = lambda column: sheet.crop((column * w, row * h, (column + 1) * w, (row + 1) * h))
        for left, right, slope in ((1, 0, -0.5), (2, 3, 0.5)):  # columns that stand side by side
            strip = Image.new("RGBA", (6 * w, h + 4 * w))
            for turn in (-1, 0, 1):
                rise = round(turn * 2 * w * slope) + 2 * w
                strip.alpha_composite(cell(left), ((turn + 1) * 2 * w, rise))
                strip.alpha_composite(cell(right), ((turn + 1) * 2 * w + w, rise))
            drawn = ink.draw(strip, density)
            for k, column in enumerate((left, right)):
                x = m + 2 * w + k * w
                out.paste(drawn.crop((x, 2 * w, x + w, 2 * w + tall)), (column * w, row * tall))
    post = ink.draw(sheet.crop((px, 0, px + pw, ph)), density)
    out.paste(post, (4 * w, 0))
    portrait = ink.draw(sheet.crop((qx, 0, qx + qw, qh)), 2.0)
    out.paste(portrait.crop((0, 0, qw + 2 * m, qh + 2 * m)), (4 * w + post.width, 0))
    return out, {**info, "tile": [w, tall], "ground": info["ground"] + m, "post": [4 * w, 0, post.width, post.height],
                 "post_foot": [info["post_foot"][0] + m, info["post_foot"][1] + m], "portrait": [4 * w + post.width, 0, qw + 2 * m, qh + 2 * m]}


def gate(info: dict, sheet: Image.Image) -> tuple[Image.Image, dict]:
    density = 1 / info["scale"]
    m = ink.margin(density)
    w, h = info["size"]
    both = [ink.draw(sheet.crop((k * w, 0, (k + 1) * w, h)), density) for k in (0, 1)]
    out = Image.new("RGBA", (both[0].width * 2, both[0].height))
    for k in (0, 1):
        out.paste(both[k], (k * both[0].width, 0))
    return out, {**shifted(info, m), "size": list(both[0].size), "portrait": [0, 0, *both[0].size]}


def tower_front(info: dict, front: Image.Image, tower: Image.Image) -> tuple[Image.Image, dict]:
    """The drawn tower with holes where a person looks out."""
    density = 1 / info["scale"]
    m = ink.margin(density)
    drawn = np.asarray(ink.draw(tower, density)).copy()
    hole = (np.asarray(tower)[:front.height, :, 3] > 40) & (np.asarray(front)[..., 3] < 40)
    hole = ink.fat(hole.astype(np.float32), 1.0, 1.0) > 0.5
    drawn[m:m + front.height, m:m + front.width, 3][hole] = 0
    return Image.fromarray(drawn[:m + front.height]), shifted(info, m)


def work(job):
    name, info, kind, extra = job
    path = RAW / ("items" if kind == "item" else "world")
    if kind == "made":
        image = extra
    else:
        image = Image.open(path / Path(info["path"]).name).convert("RGBA")
    if kind == "item":  # an icon keeps its size
        m = ink.margin(ITEM_DENSITY)
        small = Image.new("RGBA", image.size)
        small.paste(image.resize((image.width - 2 * m, image.height - 2 * m), Image.LANCZOS), (m, m))
        out = ink.draw(small, ITEM_DENSITY)
        return name, out.crop((m, m, m + image.width, m + image.height)), info
    if name == "defence_palisade":
        return name, *palisade(info, image)
    if name == "defence_gate":
        return name, *gate(info, image)
    if name in TOWER_FRONTS:
        return name, *tower_front(info, image, Image.open(path / (TOWER_FRONTS[name] + ".png")).convert("RGBA"))
    return name, *still(name, info, image)


def made_trees(raw: dict) -> dict[str, Image.Image]:
    """Trees that no pack has, before they are drawn: name -> picture."""
    base = {name: Image.open(RAW / "world" / (name + ".png")).convert("RGBA") for name in ("tree_oak", "tree_spruce", "bush_berries", "rocks")}
    new = {name: cut_out(base[group], *how) for name, (group, *how) in SINGLES.items()}
    new |= {"birch": birch(base["tree_oak"]), "willow": willow(base["tree_oak"])}
    for season, trees in SEASONS.items():
        for name, way in trees.items():
            new[f"{name}_{season}"] = recolour(base.get(name) or new[name], way)
    return new


# Small things cut out of the painted groups: picture, polygon (None = the whole group, small). They lie along the water and at the edge
# of the woods, see scripts/world/undergrowth.gd, which knows their order.
BITS = [
    ("rocks", [(14, 140), (22, 126), (40, 118), (66, 117), (84, 126), (96, 146), (98, 160), (82, 164), (70, 174), (40, 172), (14, 164)]),
    ("rocks", [(118, 156), (122, 138), (136, 118), (150, 115), (178, 124), (190, 142), (196, 158), (188, 172), (150, 174), (124, 168)]),
    ("rocks", None),
    ("bush_berries", [(60, 74), (78, 70), (92, 64), (104, 68), (118, 66), (116, 84), (118, 96), (112, 112), (94, 104), (66, 114), (62, 98), (74, 92)]),
    ("bush_berries", [(12, 52), (22, 42), (38, 42), (44, 52), (56, 56), (52, 64), (48, 82), (36, 88), (22, 86), (12, 70)]),
    ("bush_berries", [(28, 76), (52, 68), (72, 80), (72, 92), (58, 100), (40, 106), (26, 106), (26, 92)]),
    ("rocks", [(66, 166), (84, 158), (100, 160), (112, 172), (110, 184), (88, 188), (68, 184)]),
    ("fallen_log", [(42, 76), (56, 72), (72, 82), (74, 98), (60, 102), (42, 96)]),
]
BIT = (96, 72)  # room for one of them; their feet stand at the bottom in the middle
BIT_SEASONS = ["summer", "autumn", "winter", "dusk", "red"]


def bits(raw: Path) -> Image.Image:
    """A row for every season, a column for every small thing."""
    sheet = Image.new("RGBA", (BIT[0] * len(BITS), BIT[1] * len(BIT_SEASONS)))
    for column, (group, polygon) in enumerate(BITS):
        whole = Image.open(raw / (group + ".png")).convert("RGBA")
        piece = cut_out(whole, "around", polygon) if polygon else whole.resize((whole.width * 7 // 20, whole.height * 7 // 20), Image.LANCZOS)
        if group != "rocks" or column > 2:  # only the leaves, without the dark between them
            a = np.asarray(piece).copy()
            a[..., 3] = np.minimum(a[..., 3], (ink.light(a[..., :3] / np.float32(255)) > 0.27) * 255)
            a[..., :3] = np.clip((a[..., :3] / 255.0) ** 0.72 * 255, 0, 255)  # they grew in the shade of the group
            piece = Image.fromarray(a, "RGBA")
        for row, season in enumerate(BIT_SEASONS):
            stone = group == "rocks" and column < 3
            way = {"summer": None, "autumn": None if stone else (1.40, 0.78, 0.32), "winter": "snow", "dusk": (0.62, 0.86, 0.80), "red": "clay" if stone else (1.25, 0.68, 1.10)}[season]
            seasoned = recolour(piece, way) if way else piece
            drawn = ink.draw(seasoned, 1.6 if group == "rocks" and column < 3 else 0.8)
            sheet.paste(drawn, (column * BIT[0] + (BIT[0] - drawn.width) // 2, (row + 1) * BIT[1] - drawn.height))
    return sheet


def grain() -> Image.Image:
    """Four kinds of noise for the ground, without a seam: large, middle and small patches and
    single points. Every value from 0 to 1 is equally common, so a threshold is a share."""
    n = 512
    dice = np.random.default_rng(3)
    fy, fx = np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n), indexing="ij")
    f = np.hypot(fx, fy) * n
    out = []
    for size in (3.2, 14.0, 60.0):
        field = np.fft.ifft2(np.fft.fft2(dice.normal(size=(n, n))) * np.exp(-((f / size) ** 2)) * (f > 0)).real
        out.append(field.ravel().argsort().argsort().reshape(n, n) / (n * n))
    out.append(dice.random((n, n)))
    return Image.fromarray((np.dstack(out) * 255).astype("uint8"), "RGBA")


def heroes(raw: Path, out: Path) -> None:
    """Those who tell the story of the campaign, for the screens and not for the map. They are shown
    about as large as they are painted."""
    out.mkdir(exist_ok=True)
    for path in sorted(raw.glob("*.png")):
        ink.draw(Image.open(path), 1.1).save(out / path.name, optimize=True)


def main() -> None:
    raw = json.loads((RAW / "manifest.json").read_text(encoding="utf-8"))
    only = tuple(sys.argv[1:])
    target = ROOT / "assets" / "manifest.json"
    manifest = json.loads(target.read_text(encoding="utf-8")) if only and target.exists() else {}
    jobs = []
    for name, info in raw.items():
        if name.startswith("tiles_"):
            continue
        jobs.append((name, info, "item" if name.startswith("item_") else "still", None))
    for name, image in made_trees(raw).items():
        info = {"anchor": [image.width // 2, image.height], "frames": [1, 1], "path": f"res://assets/world/{name}.png", "scale": 0.5, "source": "made by tools/draw_world.py"}
        jobs.append((name, info, "made", image))
    if only:
        jobs = [j for j in jobs if j[0].startswith(only)]
    for folder in ("world", "items"):
        (ROOT / "assets" / folder).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(8) as pool:
        for name, picture, info in pool.map(work, jobs, chunksize=2):
            picture.save(ROOT / info["path"].removeprefix("res://"), optimize=True)
            manifest[name] = info
    target.write_text(json.dumps(manifest, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8", newline="\n")
    heads = Image.open(RAW / "animals" / "portraits.png").convert("RGBA")
    ink.draw(heads, 1.6, contour=False).convert("RGB").save(ROOT / "assets" / "animals" / "portraits.png", optimize=True)
    (ROOT / "assets" / "land").mkdir(exist_ok=True)
    grain().save(ROOT / "assets" / "land" / "grain.png")
    bits(RAW / "world").save(ROOT / "assets" / "land" / "bits.png", optimize=True)
    heroes(RAW / "heroes", ROOT / "assets" / "heroes")
    print(f"Drew {len(jobs)} pictures")


if __name__ == "__main__":
    main()
