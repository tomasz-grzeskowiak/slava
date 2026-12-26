"""Make the ten large maps of the game (data/maps/map_01.json ... map_10.json).

    python tools/make_maps.py [map_01 map_05 ...]

The meadows, roads and places come from Tomek's painted maps (art_src/mapy, coordinates of his
paintings, 1536 x 1024). The water, rocks, fields of grain and landmarks were redrawn by hand
from the paintings: see MAPS. This script lays all of it on the grid of the game, SCALE world
pixels for a painted one, and adds what a hand would need days for: ragged shores, forests,
single trees, flower meadows, the two camps and the animals. The game draws the picture itself
(scripts/world/land.gdshader), so a map is only a plan: one character per cell.

People can walk almost everywhere: only water, rock, thickets and trees stop them.
The same map comes out of every run.
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from fortify_camps import fortify, save
from place_animals import animals_for

ROOT = Path(__file__).resolve().parent.parent
LAYOUTS = ROOT / "art_src" / "mapy"
W, H = 1536, 1024  # size of a painting
SCALE = 8          # world pixels per painted pixel
TILE_W, TILE_H = 128, 64
# A map is a rectangle on the screen, so on the diamond grid it is a turned one. These offsets
# put its top left corner at world (-W/2, W/4) * SCALE: no cell is negative.
ORIGIN = (-W * SCALE // 2, W * SCALE // 4)
SIZE = W * SCALE // TILE_W + H * SCALE // TILE_H  # cells along each side of the grid
MARGIN = 120       # painted pixels around the picture that are planned too
OVER = 70          # land goes on this far (painted pixels) beyond the edge of the picture

# The characters are explained in scripts/core/map_data.gd.
ROAD, BRIDGE, GRASS, FLOWERS, WATER, SAND, ROCK, CRAG, GRAIN, MARSH = "_", "=", ".", ",", "~", "s", "R", "M", "w", "m"
THICKET, WOOD = "#", "f"
TALL = {"oak": "O", "spruce": "P", "birch": "B"}        # trees of a thicket
SINGLE = {"oak": "o", "spruce": "p", "birch": "i"}      # trees on a meadow
OPEN = {ROAD, BRIDGE, GRASS, FLOWERS, SAND, GRAIN, MARSH, WOOD, "b"}


def strips(x0, y0, x1, y1, count, lean=0, gap=22):
    """Fields of grain side by side with balks between them."""
    wide = (x1 - x0) / count
    return [("poly", [(x0 + k * wide + gap / 2 + lean, y0), (x0 + (k + 1) * wide - gap / 2 + lean, y0),
                      (x0 + (k + 1) * wide - gap / 2 - lean, y1), (x0 + k * wide + gap / 2 - lean, y1)]) for k in range(count)]


# Shapes in painted pixels: ("line", width, points), ("poly", points), ("blob", x, y, rx, ry),
# ("ring", x, y, rx, ry, width). Roads cross water on bridges and cut through rock and grain.
# woods: how much of the free land is thicket. trees: how common oak, spruce and birch are.
# beach: cells of sand along the water. places: landmark, x, y, size of its plot.
MAPS = {
    "map_01": dict(look="meadow", woods=0.40, trees=(5, 3, 3), beach=0.5,
        water=[("line", 96, [(850, -120), (822, 40), (780, 150), (735, 260)]), ("blob", 764, 505, 236, 232),
               ("line", 92, [(760, 700), (755, 835), (772, 930), (735, 1140)]), ("line", 46, [(815, 90), (930, 200), (985, 300), (975, 400), (900, 500)])],
        islands=[("blob", 764, 530, 158, 104)],
        rock=[("blob", 1380, 60, 90, 30), ("blob", 60, 985, 90, 34), ("blob", 1440, 930, 80, 36), ("blob", 40, 470, 50, 20), ("blob", 905, 640, 26, 20), ("blob", 610, 400, 24, 16)],
        places=[("sacred_oak", 764, 540, 2), ("cottage", 1085, 330, 2), ("spring", 1420, 585, 2), ("idol", 610, 900, 1), ("ruined_tower", 92, 540, 2)]),
    "map_02": dict(look="autumn", woods=0.42, trees=(6, 3, 5), beach=3.6,
        water=[("poly", [(-120, 1000), (60, 930), (170, 815), (250, 705), (350, 628), (470, 600), (590, 628), (668, 705), (690, 800), (640, 880), (690, 960), (770, 980),
                         (850, 950), (890, 860), (842, 780), (858, 680), (930, 620), (1050, 600), (1180, 645), (1290, 745), (1400, 850), (1500, 910), (1660, 940), (1660, 1200), (-120, 1200)]),
               ("line", 40, [(140, -120), (170, 60), (205, 130), (150, 200), (60, 236), (-120, 250)]), ("line", 40, [(1400, -120), (1390, 60), (1440, 170), (1520, 230), (1660, 250)])],
        islands=[("blob", 760, 880, 70, 60)],
        rock=[("line", 30, [(400, 235), (450, 290), (560, 340)]), ("line", 30, [(500, 385), (600, 455), (705, 505)]), ("line", 30, [(1120, 235), (1080, 300), (985, 340)]), ("line", 30, [(1040, 420), (930, 470), (845, 500)]),
              ("blob", 170, 960, 40, 18), ("blob", 1290, 900, 42, 18), ("blob", 1040, 760, 26, 12), ("blob", 420, 740, 28, 12), ("blob", 640, 30, 120, 26), ("blob", 1180, 40, 100, 26)],
        places=[("ruined_tower", 758, 870, 2), ("sacred_oak", 446, 180, 2), ("cottage", 1130, 170, 2), ("idol", 860, 330, 1), ("stall", 640, 545, 2)]),
    "map_03": dict(look="swamp", woods=0.40, trees=(4, 2, 5), beach=0, marsh=0.30,
        water=[("poly", [(170, 150), (330, 170), (420, 270), (560, 325), (760, 345), (985, 322), (1115, 250), (1210, 170), (1380, 130), (1465, 250), (1450, 420), (1350, 490), (1190, 490), (1075, 560),
                         (985, 660), (965, 760), (1010, 880), (1130, 965), (1120, 1140), (440, 1140), (430, 965), (560, 865), (590, 760), (545, 650), (440, 545), (330, 485), (190, 480), (95, 400), (80, 240)]),
               ("line", 60, [(0, 1140), (60, 1000), (160, 960), (300, 965), (460, 1000)]), ("line", 60, [(1540, 1140), (1480, 1000), (1380, 960), (1250, 965), (1100, 1000)]),
               ("line", 50, [(1400, 160), (1500, 60), (1660, 20)]), ("line", 50, [(130, 160), (40, 60), (-120, 20)])],
        islands=[("blob", 772, 535, 172, 112), ("blob", 300, 330, 52, 26), ("blob", 1230, 350, 60, 28), ("blob", 740, 900, 60, 34)],
        rock=[("blob", 660, 480, 22, 14), ("blob", 890, 470, 22, 14)],
        places=[("burial_mound", 772, 520, 2), ("idol", 700, 590, 1), ("ruined_tower", 740, 895, 2), ("herbalist", 1330, 60, 2), ("spring", 120, 720, 2)]),
    "map_04": dict(look="snow", woods=0.36, trees=(2, 9, 2), beach=0,
        water=[("blob", 1420, 965, 120, 44), ("line", 34, [(1480, 700), (1455, 800), (1440, 930), (1490, 1140)])],
        islands=[],
        rock=[("blob", 762, 100, 205, 150), ("blob", 768, 400, 205, 96), ("blob", 768, 655, 185, 78), ("blob", 765, 930, 230, 130), ("blob", 420, 330, 80, 26), ("blob", 120, 340, 100, 22), ("blob", 160, 610, 90, 22),
              ("blob", 1120, 340, 70, 24), ("blob", 1430, 330, 90, 22), ("blob", 1400, 620, 90, 20), ("blob", 440, 620, 46, 22), ("blob", 1080, 640, 46, 24)],
        places=[("idol", 775, 535, 1), ("temple", 850, 525, 2), ("ruined_tower", 505, 70, 2), ("cottage", 1180, 640, 2), ("spring", 1330, 900, 2)]),
    "map_05": dict(look="meadow", woods=0.40, trees=(6, 4, 3), beach=0.4,
        water=[("blob", 1450, 70, 110, 66), ("line", 30, [(1450, 60), (1500, -120)])], islands=[],
        rock=[("ring", 768, 460, 420, 208, 30), ("blob", 1470, 960, 70, 30), ("blob", 50, 620, 60, 24)],
        grain=[("blob", 690, 60, 84, 30), ("blob", 50, 480, 92, 50), ("blob", 1470, 465, 90, 50), ("blob", 890, 770, 110, 36), ("blob", 760, 960, 120, 44), ("blob", 40, 60, 60, 40), ("blob", 1060, 960, 80, 34)],
        places=[("manor", 640, 400, 3), ("temple", 880, 385, 2), ("smithy", 560, 520, 2), ("stall", 850, 550, 2), ("cottage", 960, 470, 2), ("herbalist", 640, 570, 2), ("cottage", 930, 590, 2), ("idol", 768, 479, 1), ("sacred_oak", 910, 90, 2), ("sacred_oak", 590, 890, 2)]),
    "map_06": dict(look="lake", woods=0.42, trees=(4, 5, 4), beach=0.9,
        water=[("poly", [(190, 650), (300, 540), (460, 440), (545, 340), (690, 330), (840, 320), (980, 240), (1140, 210), (1290, 150), (1390, 190), (1370, 330), (1270, 430), (1130, 490), (1060, 580), (900, 660), (740, 760), (560, 810), (360, 780), (230, 740)]),
               ("line", 44, [(1330, 190), (1300, 90), (1340, -120)]), ("line", 44, [(250, 720), (150, 800), (170, 900), (300, 1140)])],
        islands=[("poly", [(560, 500), (650, 420), (830, 390), (980, 430), (1010, 500), (930, 570), (760, 600), (620, 570)])],
        rock=[("blob", 180, 480, 90, 34), ("blob", 160, 590, 70, 26), ("blob", 1180, 140, 60, 22), ("blob", 1400, 100, 50, 30), ("blob", 960, 60, 60, 22), ("blob", 1000, 640, 40, 18), ("blob", 640, 860, 90, 24), ("blob", 1500, 640, 60, 26),
              ("blob", 420, 700, 18, 10), ("blob", 1130, 290, 20, 11)],
        places=[("burial_mound", 860, 480, 2), ("idol", 960, 470, 1), ("sacred_oak", 520, 880, 2), ("temple", 1440, 390, 2), ("spring", 60, 480, 2), ("cottage", 760, 120, 2)]),
    "map_07": dict(look="harvest", woods=0.34, trees=(5, 5, 4), beach=0,
        water=[("blob", 1020, 40, 50, 22), ("blob", 500, 990, 60, 24)], islands=[],
        rock=[("blob", 20, 60, 50, 24), ("blob", 1510, 960, 60, 26)],
        grain=strips(-60, 296, 232, 486, 2, 26) + strips(300, 290, 725, 484, 3, -30) + strips(805, 290, 1210, 490, 3, 34) + strips(1300, 292, 1600, 480, 2, -24)
              + strips(-60, 556, 226, 742, 2, -22) + strips(296, 572, 722, 748, 3, 30) + strips(802, 560, 1214, 748, 3, -30) + strips(1304, 552, 1600, 742, 2, 24),
        places=[("smithy", 464, 505, 2), ("cottage", 1130, 485, 2), ("idol", 800, 490, 1), ("stall", 700, 570, 2), ("cottage", 330, 480, 2), ("sacred_oak", 520, 60, 2)]),
    "map_08": dict(look="canyon", woods=0.32, trees=(2, 5, 5), beach=0.8,
        water=[("line", 54, [(-120, 566), (60, 556), (200, 572), (400, 560), (640, 590), (830, 575), (1000, 600), (1200, 572), (1400, 590), (1660, 560)]), ("line", 34, [(830, 440), (836, 500), (832, 580)])],
        islands=[],
        rock=[("poly", [(-120, 340), (240, 330), (420, 290), (600, 268), (780, 262), (980, 300), (1150, 330), (1660, 340), (1660, 540), (1400, 566), (1200, 546), (1000, 572), (830, 548), (640, 564), (400, 536), (200, 546), (60, 532), (-120, 540)]),
              ("line", 34, [(-120, 612), (60, 602), (200, 618), (400, 606), (640, 636), (830, 622), (1000, 646), (1200, 618), (1400, 636), (1660, 606)]),
              ("blob", 700, 70, 110, 34), ("blob", 960, 50, 90, 24), ("blob", 60, 950, 100, 34), ("blob", 1420, 960, 90, 34), ("blob", 700, 960, 80, 24), ("blob", 1500, 120, 40, 40)],
        gorge=[(262, 318, 348, 646), (1180, 322, 1266, 650)],
        places=[("idol", 940, 372, 1), ("spring", 770, 760, 2), ("ruined_tower", 640, 175, 2), ("herbalist", 1010, 830, 2), ("ruined_tower", 1420, 250, 2)]),
    "map_09": dict(look="spring", woods=0.44, trees=(7, 2, 4), beach=0.4,
        water=[("blob", 165, 120, 74, 30), ("blob", 1400, 880, 90, 34), ("line", 26, [(1440, 890), (1500, 960), (1660, 1010)]), ("line", 26, [(110, 110), (40, 60), (-120, 40)])], islands=[],
        rock=[("blob", 764 + 128 * math.cos(a), 462 + 78 * math.sin(a), 11, 9) for a in [0.35 + k * math.tau / 9 for k in range(9)]] + [("blob", 1480, 560, 40, 22), ("blob", 60, 700, 50, 22)],
        places=[("idol", 757, 462, 1), ("temple", 1420, 420, 2), ("herbalist", 90, 480, 2), ("spring", 640, 330, 2), ("cottage", 1130, 850, 2), ("sacred_oak", 900, 350, 2)]),
    "map_10": dict(look="night", woods=0.40, trees=(4, 5, 5), beach=1.0,
        water=[("poly", [(-120, -120), (1660, -120), (1660, 1200), (-120, 1200)])],
        islands=[("blob", 768, 500, 690, 470), ("blob", -40, 490, 80, 50), ("blob", 1580, 490, 80, 50), ("blob", 90, 90, 60, 30), ("blob", 1450, 80, 64, 30), ("blob", 100, 930, 66, 30), ("blob", 1440, 940, 60, 28)],
        rock=[("blob", 660, 960, 50, 14), ("blob", 960, 30, 40, 12), ("blob", 90, 300, 24, 14), ("blob", 1440, 680, 26, 16)],
        places=[("sacred_oak", 552, 330, 2), ("temple", 768, 520, 2), ("idol", 650, 470, 1), ("idol", 890, 470, 1), ("idol", 655, 590, 1), ("idol", 885, 590, 1), ("spring", 930, 330, 2)]),
}
RAIDS = dict(first=150, interval=100, sizes=[2, 3, 3, 4, 4, 5], archers_from=2, guards=3, reinforce=40)


# --- from the painting to the grid ----------------------------------------------------------

def cell_of(px, py):
    wx, wy = ORIGIN[0] + px * SCALE, ORIGIN[1] + py * SCALE
    return math.floor(wx / TILE_W + wy / TILE_H), math.floor(wy / TILE_H - wx / TILE_W)


def middle_of(x, y):
    """The painted point in the middle of a cell. Works for arrays too."""
    return ((x - y) * TILE_W / 2 - ORIGIN[0]) / SCALE, ((x + y + 1) * TILE_H / 2 - ORIGIN[1]) / SCALE


YS, XS = np.mgrid[0:SIZE, 0:SIZE]
PX, PY = middle_of(XS, YS)
PLANNED = (PX > -OVER) & (PX < W + OVER) & (PY > -OVER) & (PY < H + OVER)
SHOWN = (PX > 0) & (PX < W) & (PY > 0) & (PY < H)


def noise(spot, seed):
    """Smooth noise 0..1 at every cell, `spot` painted pixels large. Every value is equally common."""
    dice = np.random.default_rng(seed)
    points = dice.random((int((H + 2 * MARGIN) / spot) + 5, int((W + 2 * MARGIN) / spot) + 5))
    u, v = (np.clip(PX, -MARGIN, W + MARGIN) + MARGIN) / spot + 1, (np.clip(PY, -MARGIN, H + MARGIN) + MARGIN) / spot + 1
    i, j = u.astype(int), v.astype(int)
    f, g = u - i, v - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    out = (points[j, i] * (1 - f) + points[j, i + 1] * f) * (1 - g) + (points[j + 1, i] * (1 - f) + points[j + 1, i + 1] * f) * g
    order = np.searchsorted(np.sort(out[PLANNED]), out)
    return order / PLANNED.sum()


def shape_mask(shapes, warp=None):
    """The cells covered by some shapes. `warp` = (dx, dy) makes their edges ragged."""
    im = Image.new("L", (W + 2 * MARGIN, H + 2 * MARGIN), 0)
    d = ImageDraw.Draw(im)
    at = lambda points: [(x + MARGIN, y + MARGIN) for x, y in points]
    for kind, *a in shapes:
        if kind == "line":
            line = at(rounded(a[1]))
            d.line(line, fill=255, width=a[0], joint="curve")
            for x, y in line:
                d.ellipse([x - a[0] / 2, y - a[0] / 2, x + a[0] / 2, y + a[0] / 2], fill=255)
        elif kind == "poly":
            d.polygon(at(a[0]), fill=255)
        elif kind == "blob":
            x, y, rx, ry = a
            d.ellipse([x - rx + MARGIN, y - ry + MARGIN, x + rx + MARGIN, y + ry + MARGIN], fill=255)
        elif kind == "ring":
            x, y, rx, ry, wide = a
            d.ellipse([x - rx + MARGIN, y - ry + MARGIN, x + rx + MARGIN, y + ry + MARGIN], outline=255, width=wide)
    dx, dy = warp if warp is not None else (0, 0)
    u = np.clip(PX + dx + MARGIN, 0, im.width - 1).astype(int)
    v = np.clip(PY + dy + MARGIN, 0, im.height - 1).astype(int)
    return (np.asarray(im) > 0)[v, u] & PLANNED


def near(mask, radius):
    """All cells within `radius` cells of the mask."""
    out = mask.copy()
    n = int(radius)
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            if 0 < math.hypot(dx, dy) <= radius:
                out[max(dy, 0):SIZE + min(dy, 0), max(dx, 0):SIZE + min(dx, 0)] |= mask[max(-dy, 0):SIZE + min(-dy, 0), max(-dx, 0):SIZE + min(-dx, 0)]
    return out


def rounded(points, step=3.0):
    """Points along a smooth curve through `points`."""
    p = np.array(points, float)
    out = []
    for i in range(len(p) - 1):
        n = max(1, int(np.hypot(*(p[i + 1] - p[i])) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    out.append(p[-1:])
    return [tuple(q) for q in np.concatenate(out)]


def road_chain(points):
    """The cells of a road in order. Neighbours touch side by side, so one can walk from cell to
    cell although the pathfinder does not squeeze through corners."""
    points = [tuple(q) for q in points]
    for end, other in ((0, 1), (-1, -2)):  # a road that leaves the map goes on behind its edge
        x, y = points[end]
        if not (0 < x < W and 0 < y < H):
            dx, dy = x - points[other][0], y - points[other][1]
            k = 90 / max(1.0, math.hypot(dx, dy))
            points.insert(0 if end == 0 else len(points), (x + dx * k, y + dy * k))
    out = []
    for px, py in rounded(points, 1.0):
        c = cell_of(px, py)
        if not (0 <= c[0] < SIZE and 0 <= c[1] < SIZE and PLANNED[c[1], c[0]]) or (out and c == out[-1]):
            continue
        if out and c[0] != out[-1][0] and c[1] != out[-1][1]:
            out.append((c[0], out[-1][1]))
        out.append(c)
    return out


# --- one map -------------------------------------------------------------------------------

class Land:
    def __init__(self, name):
        self.spec = MAPS[name]
        self.plan = json.loads((LAYOUTS / (name + ".json")).read_text(encoding="utf-8"))
        self.seed = int(name[-2:]) * 100
        self.dice = np.random.default_rng(self.seed)
        self.grid = np.full((SIZE, SIZE), THICKET)
        self.grid[PLANNED] = GRASS
        self.taken = set()

    def is_(self, *kinds):
        return np.isin(self.grid, kinds)

    def lay_ground(self):
        spec, plan = self.spec, self.plan
        warp = lambda k, size: ((noise(42, self.seed + k) - 0.5) * size, (noise(42, self.seed + k + 1) - 0.5) * size * 0.7)
        self.fields = [shape_mask([("poly", f)], warp(1, 26)) for f in plan["fields"]]
        meadow = np.any(self.fields, axis=0)
        chains = [road_chain(r) for r in plan["roads"]]
        road = np.zeros((SIZE, SIZE), bool)
        for chain in chains:
            for x, y in chain:
                road[y, x] = True
        water = shape_mask(spec["water"], warp(3, 34)) & ~shape_mask(spec["islands"], warp(5, 24)) & ~near(meadow, 2.0)
        gorge = np.zeros_like(road)
        for x0, y0, x1, y1 in spec.get("gorge", []):
            gorge |= (PX > x0) & (PX < x1) & (PY > y0) & (PY < y1)
        rock = shape_mask(spec["rock"], warp(7, 24)) & ~near(meadow, 1.5) & ~water & (gorge | ~near(road, 1.5))
        self.grid[shape_mask(spec.get("grain", []), warp(9, 10)) & ~meadow & ~near(road, 1.0) & ~near(water, 1.5)] = GRAIN
        self.grid[rock] = ROCK
        self.grid[water] = WATER
        # Where a road only touches the water the shore gives way; longer pieces become a bridge.
        bridge = np.zeros_like(road)
        for chain in chains:
            run = []
            for c in chain + [None]:
                if c is not None and (water[c[1], c[0]] or gorge[c[1], c[0]]):
                    run.append(c)
                    continue
                for x, y in run:
                    if len(run) >= 4:
                        bridge[y, x] = True
                    else:
                        self.grid[max(0, y - 1):y + 2, max(0, x - 1):x + 2] = GRASS
                run = []
        self.grid[road] = ROAD
        self.grid[bridge] = BRIDGE
        if spec["beach"]:
            wet = self.is_(WATER)
            reach = spec["beach"]
            shore = near(wet, reach) if reach >= 1 else near(wet, 1.0) & (noise(60, self.seed + 11) < reach)
            self.grid[shore & self.is_(GRASS) & ~near(meadow, 1.0)] = SAND
        if spec.get("marsh"):
            self.grid[(noise(70, self.seed + 13) < spec["marsh"]) & self.is_(GRASS) & ~near(meadow, 1.0) & ~near(road, 1.0)] = MARSH
        self.meadow = meadow

    def settle_places(self):
        """Landmarks near the points where the painting has them, on free ground beside the road."""
        self.landmarks = []
        for visual, px, py, size in self.spec["places"]:
            goal = cell_of(px, py)
            best = None
            for y in range(goal[1] - 16, goal[1] + 17):
                for x in range(goal[0] - 16, goal[0] + 17):
                    around = [(x + i, y + j) for i in range(-1, size + 1) for j in range(-1, size + 1)]
                    far = math.dist((x + size / 2, y + size / 2), goal)
                    if (best is None or far < best[0]) and all(self.grid[q[1], q[0]] in (GRASS, SAND, ROCK, GRAIN, MARSH) and SHOWN[q[1], q[0]] and q not in self.taken for q in around):
                        best = (far, (x, y))
            if best is None:
                raise SystemExit(f"{self.plan['id']}: no place for {visual} at {px}, {py}")
            x, y = best[1]
            for i in range(-1, size + 1):
                for j in range(-1, size + 1):
                    self.taken.add((x + i, y + j))
                    if self.grid[y + j, x + i] == ROCK:
                        self.grid[y + j, x + i] = GRASS
            self.landmarks.append(dict(type="decor", visual=visual, cell=[x, y], size=[size, size], blocks=True))
        self.quiet = np.zeros((SIZE, SIZE), bool)  # nothing grows on or right in front of them
        for x, y in self.taken:
            self.quiet[y, x] = True

    def grow_woods(self):
        dry = self.is_(GRASS)
        free = dry & ~near(self.is_(ROAD, BRIDGE), 2.3) & ~near(self.meadow, 1.6) & ~self.quiet
        edge = np.clip(1 - np.minimum(np.minimum(PX, W - PX) / 110, np.minimum(PY, H - PY) / 80), 0, 1)
        score = noise(105, self.seed + 21) * 0.62 + noise(46, self.seed + 23) * 0.38 + edge * 0.30
        limit = np.quantile(score[free & SHOWN], 1 - self.spec["woods"])
        thick = free & (score > limit)
        # No single cells and no tiny gaps: a wood is something to walk around.
        around = sum(np.roll(thick, s, (0, 1)) for s in [(0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)])
        thick = (thick & (around >= 3)) | (free & (around >= 6))
        self.grid[thick] = THICKET
        self.grid[free & ~thick & near(thick, 1.5) & (noise(30, self.seed + 25) < 0.7)] = WOOD
        self.close_pockets()

    def close_pockets(self):
        """Ground that nobody can walk to becomes thicket."""
        start = cell_of(*self.plan["spawns"][self.plan["player"]])
        walkable = np.isin(self.grid, list(OPEN))
        for x, y in self.solid_cells():
            walkable[y, x] = False
        seen = np.zeros_like(walkable)
        todo = [min(((int(x), int(y)) for y, x in np.argwhere(self.is_(ROAD))), key=lambda c: math.dist(c, start))]
        while todo:
            x, y = todo.pop()
            if 0 <= x < SIZE and 0 <= y < SIZE and walkable[y, x] and not seen[y, x]:
                seen[y, x] = True
                todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        self.reached = seen
        lost = walkable & ~seen & ~self.is_(SAND, BRIDGE, ROAD)
        self.grid[lost] = THICKET

    def solid_cells(self):
        return [(e["cell"][0] + i, e["cell"][1] + j) for e in self.landmarks for i in range(e["size"][0]) for j in range(e["size"][1])]

    def plant_flowers(self):
        """A flower meadow in every pasture, for the bees, and some more in the wild."""
        lanes = near(self.is_(ROAD, BRIDGE), 1.5)
        good = self.is_(GRASS) & ~lanes & ~self.quiet & self.reached & SHOWN
        for k, field in enumerate(self.fields):
            home = min(self.plan["spawns"], key=lambda s: abs(self.middle(field)[0] - cell_of(*s)[0]) + abs(self.middle(field)[1] - cell_of(*s)[1]))
            self.patch(good & field, cell_of(*home), 4.4, 8.5)
            self.patch(good & field, cell_of(*home), 3.2, 8.0)
        for _ in range(9):
            self.patch(good & ~near(self.meadow, 3), None, float(self.dice.uniform(2.6, 4.6)), 0)

    def middle(self, mask):
        y, x = np.argwhere(mask).mean(0)
        return x, y

    def patch(self, good, away_from, radius, distance):
        cells = np.argwhere(good & ~near(self.is_(FLOWERS), radius + 4))
        if not len(cells):
            return
        best, best_score = None, -1e9
        for y, x in cells[self.dice.permutation(len(cells))[:160]]:
            if away_from is not None and math.dist((x, y), away_from) < distance:
                continue
            around = np.hypot(XS - x, YS - y) <= radius
            score = (good & around).sum() / around.sum() - (0.004 * math.dist((x, y), away_from) if away_from is not None else 0)
            if score > best_score:
                best, best_score = around, score
        if best is not None and best_score > 0.55:
            ragged = near(best, 1.0) & (noise(18, int(self.dice.integers(1 << 30))) > 0.45)
            self.grid[good & (best | ragged)] = FLOWERS

    def plant_trees(self):
        """Every edge of a thicket gets trees, so that one sees where the way ends."""
        zones = noise(120, self.seed + 31), noise(120, self.seed + 33), noise(120, self.seed + 35)
        weights = np.array([zones[k] ** 2 * w for k, w in enumerate(self.spec["trees"])])
        kinds = np.array(list(TALL))[weights.argmax(0)]
        thick = self.is_(THICKET) & PLANNED
        open_ = np.isin(self.grid, list(OPEN | {WATER, ROCK}))
        rim = thick & near(open_, 1.0)
        standing = np.zeros((SIZE + 2, SIZE + 2), bool)
        for stage, share in ((rim, 1.0), (thick & ~rim, 0.8)):
            cells = np.argwhere(stage)
            for y, x in cells[self.dice.permutation(len(cells))]:
                if standing[y + 1, x] or standing[y + 1, x + 2] or standing[y, x + 1] or standing[y + 2, x + 1] or self.dice.random() > share:
                    continue
                standing[y + 1, x + 1] = True
                kind = kinds[y, x] if self.dice.random() < 0.85 else self.dice.choice(list(TALL), p=np.array(self.spec["trees"]) / sum(self.spec["trees"]))
                self.grid[y, x] = TALL[kind]
        stone = self.is_(ROCK) & ~near(self.is_(BRIDGE, ROAD), 1.0)
        heaps = np.zeros_like(stone)
        for y, x in np.argwhere(stone)[self.dice.permutation(int(stone.sum()))]:
            if self.dice.random() < 0.5 and not heaps[max(0, y - 1):y + 2, max(0, x - 1):x + 2].any():
                heaps[y, x] = True
        self.grid[heaps] = CRAG
        # Single trees, bushes, stones and logs on open land.
        busy = near(self.is_(ROAD, BRIDGE), 1.0) | self.quiet
        for x, y in self.yard:
            busy[y, x] = True
        for y, x in np.argwhere(self.is_(GRASS, WOOD) & PLANNED & ~busy):
            r = self.dice.random()
            if self.meadow[y, x]:
                if r < 0.004:
                    self.grid[y, x] = "b"
                continue
            wood = self.grid[y, x] == WOOD
            if r < (0.10 if wood else 0.022):
                self.grid[y, x] = SINGLE[kinds[y, x]]
            elif r < (0.15 if wood else 0.034):
                self.grid[y, x] = "b"
            elif r < (0.16 if wood else 0.038):
                self.grid[y, x] = "r"
            elif r < (0.175 if wood else 0.040):
                self.grid[y, x] = "l"

    # --- who lives there

    def settle(self):
        """The first buildings, cows, people and the bandit camp."""
        plan = self.plan
        kind = lambda c: self.grid[c[1], c[0]] if 0 <= c[0] < SIZE and 0 <= c[1] < SIZE else THICKET
        free = lambda c: kind(c) == GRASS and c not in self.taken
        spawns = [cell_of(*s) for s in plan["spawns"]]
        inside = lambda s: [(int(x), int(y)) for y, x in np.argwhere(min(self.fields, key=lambda f: math.dist(self.middle(f), s)))]
        spawn, foe = spawns[plan["player"]], spawns[plan["enemy"]]
        field, enemy_field = inside(spawn), inside(foe)
        plot = lambda c: [(c[0] + dx, c[1] + dy) for dy in (0, 1) for dx in (0, 1)]
        front = lambda c, side: [(c[0] + 2, c[1] + 1), (c[0] + 2, c[1])] if side == "RIGHT" else [(c[0] + 1, c[1] + 2), (c[0], c[1] + 2)]
        huts = [(math.dist(c, spawn) - 3 * sum(kind(p) == ROAD for p in front(c, side)), c, side) for c in field for side in ("LEFT", "RIGHT")
                if all(free(p) for p in plot(c)) and any(kind(p) == ROAD for p in front(c, side))]
        _, hut, side = min(huts)
        taken = set(plot(hut))
        barns = []
        for c in field:
            yard = [(c[0] + dx, c[1] + dy) for dy in range(-1, 4) for dx in range(-1, 3)]
            if math.dist(c, hut) < 12 and all(free(p) for p in yard) and not taken & set(yard):
                barns.append((abs(math.dist(c, hut) - 5) + 0.35 * math.dist(c, spawn), c))
        _, barn = min(barns)
        taken |= set(plot(barn))
        out = [dict(type="building", id="barn", cell=barn, owner=0), dict(type="building", id="woodcutters_hut", cell=hut, owner=0, front=side)]

        def stand(around, count, first, cells):
            chosen = []
            for c in sorted(cells, key=lambda c: math.dist(c, around)):
                if math.dist(c, around) >= first and free(c) and c not in taken and all(math.dist(c, o) >= 1.9 for o in chosen):
                    chosen.append(c)
                if len(chosen) == count:
                    break
            taken.update(chosen)
            return chosen

        for c in stand((barn[0] + 1, barn[1] + 4), 3, 0, field):
            out.append(dict(type="unit", id="cow", cell=c, owner=0))
        people = [("woodcutter", "c01", "Witomir"), ("woodcutter", "c06", "Mi\u0142ka"), ("archer", "c16", "Dobrawa")]
        for c, (unit, look, name) in zip(stand((hut[0] + 3.5, hut[1] + 3.5), 3, 0, field), people):
            out.append(dict(type="unit", id=unit, cell=c, owner=0, look=look, name=name))
        camp = min((math.dist(c, foe), c) for c in enemy_field if all(free((c[0] + dx, c[1] + dy)) for dy in range(-1, 4) for dx in range(-1, 3)))[1]
        taken |= set(plot(camp))
        out.append(dict(type="building", id="bandit_camp", cell=camp, owner=1))
        for c, unit in zip(stand((camp[0] + 1, camp[1] + 3), 3, 0.5, enemy_field), ["bandit", "bandit", "bandit_archer"]):
            out.append(dict(type="unit", id=unit, cell=c, owner=1, ai="guard"))
        for name, spot in self.village_things(barn, taken, out, kind).items():
            out.append(dict(type="decor", visual=name, cell=spot, blocks=True))
            taken.add(spot)
        self.yard = [(x, y) for centre in (barn, hut, camp) for y in range(centre[1] - 7, centre[1] + 9) for x in range(centre[0] - 7, centre[0] + 9)]
        self.taken |= taken
        self.entities = out
        self.camera = [(barn[0] + hut[0]) / 2 + 1, (barn[1] + hut[1]) / 2 + 1]

    def village_things(self, barn, taken, people, kind):
        """A well, a churn and a trough near the barn, behind it as seen from the pasture."""
        herd = [e["cell"] for e in people if e["id"] == "cow"]
        middle, door = (barn[0] + 1, barn[1] + 1), (barn[0] + 0.5, barn[1] + 2.5)
        chosen = {}
        for name in ("well", "churn", "trough"):
            fits = []
            for x in range(barn[0] - 7, barn[0] + 9):
                for y in range(barn[1] - 7, barn[1] + 9):
                    around = [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]
                    if all(kind(q) == GRASS and q not in taken and q not in chosen.values() for q in around) and math.dist((x, y), door) > 2.5:
                        fits.append((math.dist((x, y), middle) - 0.35 * min(math.dist((x, y), h) for h in herd), (x, y)))
            chosen[name] = min(fits)[1]
        return chosen

    def lay_items(self):
        busy = set(self.solid_cells()) | {tuple(e["cell"]) for e in self.entities}
        busy |= {(e["cell"][0] + i, e["cell"][1] + j) for e in self.entities if e["type"] == "building" for i in (0, 1) for j in (0, 1)}
        good = [(int(x), int(y)) for y, x in np.argwhere(self.is_(GRASS, FLOWERS, SAND, ROAD, WOOD) & self.reached & SHOWN)]
        for name, px, py in self.plan["items"]:
            goal = cell_of(px, py)
            c = min((c for c in good if c not in busy), key=lambda c: math.dist(c, goal))
            busy.add(c)
            self.entities.append(dict(type="item", id=name, cell=c))


def make(name):
    land = Land(name)
    land.lay_ground()
    land.settle_places()
    land.grow_woods()
    land.plant_flowers()
    land.settle()
    land.plant_trees()
    land.lay_items()
    number = name[-2:]
    mission = dict(id=name, title_key=f"MAP_{number}", subtitle_key=f"MAP_{number}_SUB", brief_key=f"MAP_{number}_BRIEF", objective_key="OBJ_CAMP",
                   look=land.spec["look"], frame=[*ORIGIN, W * SCALE, H * SCALE], start_camera=land.camera, raids=RAIDS,
                   entities=[{**e, "cell": [int(v) for v in e["cell"]]} for e in land.entities + land.landmarks], rows=["".join(r) for r in land.grid])
    mission["entities"] = animals_for(mission)
    save(fortify(mission), ROOT / "data" / "maps" / f"{name}.json")
    seen = land.grid[SHOWN]
    closed = np.isin(seen, [WATER, ROCK, CRAG, THICKET, *TALL.values(), *SINGLE.values(), "r", "l"]).mean()
    trees = np.isin(land.grid, [*TALL.values(), *SINGLE.values()]).sum()
    print(f"{name}: {100 - closed * 100:.0f}% can be walked on, {trees} trees, {(seen == FLOWERS).sum()} cells of flowers, {(seen == BRIDGE).sum()} of bridges")


def main() -> None:
    from concurrent.futures import ProcessPoolExecutor
    names = sys.argv[1:] or list(MAPS)
    with ProcessPoolExecutor(8) as pool:
        list(pool.map(make, names))


if __name__ == "__main__":
    main()
