"""Draws the frames, buttons, pointers and the sign of the game: carved wood, embroidery, ink.
Also a puff of smoke and tongues of fire.

    python tools/draw_ui.py

Everything is drawn four times larger and then made smaller, so the lines are smooth. Frames are cut
into nine parts by the game (see scripts/ui/look.gd): corners stay, edges repeat, the middle repeats.
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "ui"
EFFECTS = OUT.parent / "effects"
S = 4                                   # how much larger things are drawn
INK = (43, 28, 25)
BEAM = (128, 82, 44)                    # the frame
BEAM_LIGHT = (166, 112, 62)
BEAM_DARK = (86, 53, 30)
BOARD = (42, 29, 21)                    # the dark board behind the text
AMBER = (222, 156, 64)
LINEN = (240, 228, 200)
RED = (171, 45, 38)
IRON = (196, 201, 204)


def new(w, h, colour=(0, 0, 0, 0)):
    return Image.new("RGBA", (w * S, h * S), colour)


def down(image):
    """Smaller again; colours are weighed by alpha, so no dark rims appear."""
    a = np.asarray(image).astype(np.float32) / 255
    a[..., :3] *= a[..., 3:]
    h, w = a.shape[0] // S, a.shape[1] // S
    a = a[:h * S, :w * S].reshape(h, S, w, S, 4).mean((1, 3))
    a[..., :3] /= np.maximum(a[..., 3:], 1e-4)
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def grain(w, h, seed, along=26, tile=False):
    """Fibres of wood that run from left to right, -1..1, in w x h large pixels."""
    dice = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    for size, share in ((S * 2, 0.6), (S * 5, 0.4)):
        rows, cols = h // size + 1, max(2, w // (size * along // 4) + 1)
        small = dice.random((rows, cols)).astype(np.float32)
        if tile:
            small[:, -1] = small[:, 0]
            small[-1] = small[0]
        big = Image.fromarray(small).resize((w, h), Image.BICUBIC)
        out += np.asarray(big) * share
    return (out - 0.5) * 2


def wooden(size, colour, seed, strength=0.10, tile=False, upright=False):
    """A piece of wood in three calm tones."""
    w, h = size
    g = grain(h, w, seed, tile=tile).T if upright else grain(w, h, seed, tile=tile)
    steps = np.round(np.clip(g * 1.6, -1, 1) * 1.5) / 1.5
    a = np.asarray(colour, np.float32)[None, None] * (1 + steps[..., None] * strength)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGBA")


def rounded(size, box, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([v * S for v in box[:2]] + [v * S - 1 for v in box[2:]], radius * S, fill=255)
    return m


def paste(under, over, mask):
    under.paste(over, (0, 0), mask)


def tint(size, colour, alpha=255):
    return Image.new("RGBA", size, tuple(colour) + (alpha,))


def rosette(d, x, y, r, fill, line):
    """Six petals in a circle, cut into beams of old houses."""
    d.ellipse([x - r, y - r, x + r, y + r], fill=fill, outline=line, width=int(S * 1.1))
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 6
        tip = (x + math.cos(a) * r * 0.86, y + math.sin(a) * r * 0.86)
        side = (-math.sin(a) * r * 0.21, math.cos(a) * r * 0.21)
        mid = (x + math.cos(a) * r * 0.45, y + math.sin(a) * r * 0.45)
        d.polygon([(x, y), (mid[0] + side[0], mid[1] + side[1]), tip, (mid[0] - side[0], mid[1] - side[1])], fill=line)


def panel(corner=22, tile=48, band=9, alpha=244, rosettes=True):
    """The frame of a panel: a carved beam around a dark board."""
    side = corner * 2 + tile
    im = new(side, side)
    size = im.size
    paste(im, tint(size, INK), rounded(size, (0, 0, side, side), 7))
    inner = (band + 3, band + 3, side - band - 3, side - band - 3)
    beam = wooden(size, BEAM, 3, 0.09)
    upright = wooden(size, BEAM, 4, 0.09, upright=True)
    sides = Image.new("L", size, 0)
    m = side * S
    ImageDraw.Draw(sides).polygon([(0, 0), (m // 2, m // 2), (0, m)], fill=255)
    ImageDraw.Draw(sides).polygon([(m, 0), (m // 2, m // 2), (m, m)], fill=255)
    beam.paste(upright, (0, 0), sides)
    paste(im, beam, rounded(size, (2, 2, side - 2, side - 2), 5.5))
    d = ImageDraw.Draw(im)
    # Light on the upper edges, shade on the lower ones.
    d.line([(6 * S, 2.7 * S), ((side - 6) * S, 2.7 * S)], fill=BEAM_LIGHT, width=int(1.3 * S))
    d.line([(2.7 * S, 6 * S), (2.7 * S, (side - 6) * S)], fill=BEAM_LIGHT, width=int(1.1 * S))
    d.line([(6 * S, (side - 2.8) * S), ((side - 6) * S, (side - 2.8) * S)], fill=BEAM_DARK, width=int(1.4 * S))
    # Wolf's teeth along the beam; they repeat every 12 pixels.
    middle = 2 + band / 2 + 0.6
    for i in range(tile // 12):
        for turn in range(4):
            c = corner + i * 12 + 6
            tooth = [(-4.2, 2.3), (0, -2.5), (4.2, 2.3)]
            pts = []
            for px, py in tooth:
                x, y = c + px, middle + py
                x, y = [(x, y), (side - y, x), (side - x, side - y), (y, side - x)][turn]
                pts.append((x * S, y * S))
            d.polygon(pts, fill=BEAM_DARK)
    paste(im, tint(size, INK), rounded(size, inner, 3))
    board = wooden((tile * S, tile * S), BOARD, 8, 0.075, tile=True)
    ground = Image.new("RGBA", size)
    for y in range(corner * S - tile * S, m, tile * S):
        for x in range(corner * S - tile * S, m, tile * S):
            ground.paste(board, (x, y))
    ground.putalpha(alpha)
    hole = rounded(size, (inner[0] + 1.4, inner[1] + 1.4, inner[2] - 1.4, inner[3] - 1.4), 2)
    im = Image.composite(ground, im, hole)
    if rosettes:
        d = ImageDraw.Draw(im)
        for x in (8.6, side - 8.6):
            for y in (8.6, side - 8.6):
                rosette(d, x * S, y * S, 7.4 * S, BEAM_LIGHT, INK)
    return down(im)


def frame(corner=9, tile=16):
    """A thin frame for portraits and the small map; the middle is dark."""
    side = corner * 2 + tile
    im = new(side, side)
    size = im.size
    paste(im, tint(size, INK), rounded(size, (0, 0, side, side), 4))
    paste(im, wooden(size, (150, 98, 50), 5, 0.08), rounded(size, (1.6, 1.6, side - 1.6, side - 1.6), 3))
    d = ImageDraw.Draw(im)
    d.line([(4 * S, 2.4 * S), ((side - 4) * S, 2.4 * S)], fill=(200, 143, 78), width=S)
    paste(im, tint(size, INK), rounded(size, (5, 5, side - 5, side - 5), 2))
    paste(im, tint(size, (58, 40, 28)), rounded(size, (6.4, 6.4, side - 6.4, side - 6.4), 1.2))
    return down(im)


def button(colour, edge, light, seed=6, pressed=False, glow=None):
    """A small plank, 44 x 34, with a visible lower edge."""
    w, h, r = 44, 34, 5
    im = new(w, h)
    size = im.size
    paste(im, tint(size, INK), rounded(size, (0, 0, w, h), r + 1))
    paste(im, tint(size, edge), rounded(size, (1.6, 1.6, w - 1.6, h - 1.6), r))
    top, low = (3.4, h - 1.6) if pressed else (1.6, h - 4.6)
    face = rounded(size, (1.6, top, w - 1.6, low), r)
    paste(im, wooden(size, colour, seed, 0.07), face)
    shine = ImageChops.subtract(face, ImageChops.offset(face, 0, int(1.4 * S)))
    paste(im, tint(size, light), shine)
    if glow is not None:
        ring = ImageChops.subtract(face, rounded(size, (3.2, top + 1.6, w - 3.2, low - 1.6), r - 1))
        paste(im, tint(size, glow), ring)
    return down(im)


def groove():
    im = new(28, 14)
    paste(im, tint(im.size, INK), rounded(im.size, (0, 0, 28, 14), 5))
    paste(im, tint(im.size, (66, 45, 31)), rounded(im.size, (1.4, 1.4, 26.6, 12.6), 4))
    paste(im, tint(im.size, (31, 21, 16)), rounded(im.size, (1.4, 2.6, 26.6, 12.6), 4))
    return down(im)


def fill(colour):
    im = new(16, 14)
    mask = rounded(im.size, (1.8, 2, 14.2, 12), 3)
    paste(im, tint(im.size, colour), mask)
    light = tuple(min(255, int(c * 1.3 + 14)) for c in colour)
    paste(im, tint(im.size, light), ImageChops.multiply(mask, rounded(im.size, (1.8, 3, 14.2, 6), 1)))
    return down(im)


STITCH = [
    ".......#........",
    "......#.#.......",
    ".#...#.#.#...#..",
    "###.#.###.#.###.",
    ".#...#.#.#...#..",
    "......#.#.......",
    ".......#........",
]


def stitch(size=2):
    """A strip of linen with a red pattern in cross-stitch; it repeats from left to right."""
    w, h = 16 * size, 7 * size + 8
    im = new(w, h, LINEN + (255,))
    d = ImageDraw.Draw(im)
    for y in range(0, h):                       # threads of the linen
        if y % 2:
            d.line([(0, (y + 0.5) * S), (w * S, (y + 0.5) * S)], fill=(228, 213, 181), width=int(S * 0.5))
    for y in (1.2, h - 1.2):
        d.line([(0, y * S), (w * S, y * S)], fill=INK, width=int(S * 1.5))
    for y in (3.0, h - 3.0):
        d.line([(0, y * S), (w * S, y * S)], fill=RED, width=int(S * 0.9))
    for row, text in enumerate(STITCH):
        for col, mark in enumerate(text):
            if mark == "#":
                x, y = (col * size + 0.12) * S, (row * size + 4 + 0.12) * S
                e = (size - 0.24) * S
                d.rectangle([x, y, x + e, y + e], fill=RED)
    return down(im)


# --- pointers -----------------------------------------------------------------------------

def inked(shapes, w=40, h=40, line=1.7):
    """Shapes with one contour of ink around all of them; a shape is (points, colour)."""
    im = new(w, h)
    mask = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(mask)
    for pts, _colour in shapes:
        d.polygon([(x * S, y * S) for x, y in pts], fill=255)
    fat = mask.filter(ImageFilter.MaxFilter(int(line * S) * 2 + 1)).filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: 255 if v > 127 else 0)
    paste(im, tint(im.size, INK), fat)
    d = ImageDraw.Draw(im)
    for pts, colour in shapes:
        d.polygon([(x * S, y * S) for x, y in pts], fill=colour)
    return im


def turned(pts, angle, about=(0, 0), move=(0, 0)):
    c, s = math.cos(angle), math.sin(angle)
    return [((x - about[0]) * c - (y - about[1]) * s + about[0] + move[0], (x - about[0]) * s + (y - about[1]) * c + about[1] + move[1]) for x, y in pts]


def spear(extra=()):
    """The head of a spear: it points to the upper left corner."""
    a = -math.pi / 4
    parts = [([(-2, 17), (2, 17), (2, 34), (-2, 34)], BEAM_LIGHT), ([(-3.2, 15), (3.2, 15), (3.2, 20), (-3.2, 20)], RED),
             ([(0, 0), (-6, 10), (-3, 16), (0, 16.6)], IRON), ([(0, 0), (6, 10), (3, 16), (0, 16.6)], (150, 156, 163))]
    return [(turned(p, a, move=(2.4, 2.4)), c) for p, c in parts] + list(extra)


def sword():
    a = -math.pi / 4
    parts = [([(-1.8, 27), (1.8, 27), (1.8, 35), (-1.8, 35)], (112, 62, 38)), ([(-3, 34), (3, 34), (3, 38), (-3, 38)], AMBER),
             ([(0, 0), (-3.4, 5), (-3.4, 24.5), (0, 24.5)], (224, 228, 230)), ([(0, 0), (3.4, 5), (3.4, 24.5), (0, 24.5)], (160, 166, 173)),
             ([(-8, 24), (8, 24), (8, 27.6), (-8, 27.6)], AMBER)]
    return [(turned(p, a, move=(2.4, 2.4)), c) for p, c in parts]


def hammer():
    a = -math.pi / 4
    parts = [([(-1.9, 8), (1.9, 8), (1.9, 35), (-1.9, 35)], BEAM_LIGHT), ([(-9, 3), (7, 3), (9, 5), (9, 11), (7, 12), (-9, 12)], (172, 178, 184)),
             ([(-9, 9), (8.6, 9), (7, 12), (-9, 12)], (122, 128, 136))]
    return [(turned(p, a, move=(4.5, 4.5)), c) for p, c in parts]


def hand():
    skin, shade, cuff = (236, 190, 150), (206, 152, 112), LINEN
    return [([(11, 27), (28, 27), (28, 35), (11, 35)], cuff), ([(11, 30), (28, 30), (28, 32.4), (11, 32.4)], RED),
            ([(9, 3), (13.4, 3), (13.8, 13), (17.8, 12), (18.6, 14.4), (22.4, 13.4), (23.4, 15.8), (27, 15.4), (29.4, 18), (28.4, 27), (11.4, 27), (4.6, 19.4), (6.8, 16.4), (9.2, 18)], skin),
            ([(13.8, 13), (15, 13), (15, 20), (13.8, 20)], shade), ([(18.6, 14.4), (19.8, 14.2), (19.8, 20), (18.6, 20)], shade), ([(23.4, 15.8), (24.4, 15.7), (24.4, 20.6), (23.4, 20.6)], shade)]


def cross_over(im):
    """A red cross in the lower right corner: not there."""
    d = ImageDraw.Draw(im)
    for width, colour in ((6.6, INK), (3.6, (206, 62, 46))):
        for a, b in (((23, 23), (35, 35)), ((35, 23), (23, 35))):
            d.line([(a[0] * S, a[1] * S), (b[0] * S, b[1] * S)], fill=colour, width=int(width * S))
    return im


# --- what a village has ---------------------------------------------------------------------

def ring(cx, cy, rx, ry, a0=0.0, a1=math.tau, n=40):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * rx, cy + math.sin(a0 + (a1 - a0) * i / n) * ry) for i in range(n + 1)]


def milk():
    """A clay jug with a painted band, full to the brim."""
    clay, dark = (190, 116, 68), (150, 86, 50)
    body = [(18, 14), (38, 14), (36, 20), (44, 29), (45, 38), (41, 48), (36, 52), (20, 52), (15, 48), (11, 38), (12, 29), (20, 20)]
    handle = [(38, 16), (47, 17), (51, 23), (50, 31), (45, 35), (44, 31), (46, 28), (46.5, 24), (44, 21), (38, 21)]
    im = inked([(handle, dark), (body, clay)], 56, 56, 2.6)
    d = ImageDraw.Draw(im)
    big = lambda pts: [(x * S, y * S) for x, y in pts]
    d.polygon(big([(38, 22), (44, 29), (45, 38), (41, 48), (36, 52), (30, 52), (37, 44), (39, 34)]), fill=dark)
    d.polygon(big([(12.3, 31), (43.8, 31), (45, 38), (44.4, 41), (11.6, 41), (11, 38)]), fill=LINEN)
    for x in (16, 23, 30, 37):
        d.polygon(big([(x - 2.8, 36), (x, 32.4), (x + 2.8, 36), (x, 39.6)]), fill=RED)
    d.ellipse([16 * S, 8.4 * S, 40 * S, 18.4 * S], fill=INK)
    d.ellipse([18.6 * S, 10.4 * S, 37.4 * S, 16.6 * S], fill=(253, 250, 241))
    return down(im)


def honey():
    """Three cells of a comb and a drop."""
    def cell(x, y, r=11.6):
        return [(x + math.cos(math.pi / 6 + i * math.pi / 3) * r, y + math.sin(math.pi / 6 + i * math.pi / 3) * r) for i in range(6)]
    cells = [(17.5, 18), (38, 18), (27.7, 35.6)]
    drop = [(27.7, 40), (31.4, 46), (31, 50), (27.7, 52.4), (24.4, 50), (24, 46)]
    im = inked([(cell(x, y), (236, 164, 44)) for x, y in cells] + [(drop, (248, 186, 60))], 56, 56, 2.6)
    d = ImageDraw.Draw(im)
    for x, y in cells:
        d.line([(a * S, b * S) for a, b in cell(x, y) + cell(x, y)[:2]], fill=INK, width=int(1.8 * S), joint="curve")
        d.polygon([(a * S, b * S) for a, b in cell(x, y, 7.4)], fill=(252, 205, 96))
        d.ellipse([(x - 5) * S, (y - 5) * S, (x - 1) * S, (y - 1.6) * S], fill=(255, 240, 190))
    d.polygon([(a * S, b * S) for a, b in drop], fill=(248, 186, 60))
    return down(im)


def amber():
    """A drop of old resin with a leaf inside."""
    stone = [(28, 5), (35, 14), (43, 25), (46, 36), (42, 46), (34, 51.5), (22, 51.5), (14, 46), (10, 36), (13, 25), (21, 14)]
    im = inked([(stone, (214, 112, 34))], 56, 56, 2.6)
    d = ImageDraw.Draw(im)
    big = lambda pts: [(x * S, y * S) for x, y in pts]
    d.polygon(big([(27, 9), (33, 18), (39, 28), (40, 37), (35, 44), (24, 46), (16, 41), (14, 34), (17, 25), (22, 16)]), fill=(240, 152, 50))
    d.polygon(big([(24, 40), (25, 32), (31, 27), (36, 28), (34, 35), (29, 39)]), fill=(150, 72, 28))
    d.line(big([(22, 43), (34, 29.5)]), fill=(110, 50, 24), width=int(1.4 * S))
    d.polygon(big([(24, 14), (20, 22), (17, 30), (19.6, 31), (22.6, 24), (26, 17)]), fill=(255, 224, 150))
    return down(im)


# --- the sign ------------------------------------------------------------------------------

def bar(a, b, wide):
    """A beam from a to b with a slightly thicker end, as four corners."""
    (x0, y0), (x1, y1) = a, b
    n = math.hypot(x1 - x0, y1 - y0)
    nx, ny = -(y1 - y0) / n * wide / 2, (x1 - x0) / n * wide / 2
    return [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]


HORSE = [(0, 0), (7, -9), (9, -19), (5, -26), (7, -33), (12, -29), (17, -30), (26, -23), (31, -17), (28, -12), (21, -14), (18, -12), (19, -3), (15, 6), (8, 8)]


def beam_letters():
    """Beams of the five letters: S L A V A. Every letter is 120 high."""
    w = 25
    top, low, mid = 60, 180, 120
    out = []
    s = 26
    out += [bar((s + 74, top + 12), (s + 10, top + 12), w), bar((s + 12, top + 4), (s + 12, mid + 2), w), bar((s + 4, mid), (s + 70, mid), w),
            bar((s + 66, mid - 2), (s + 66, low - 4), w), bar((s + 68, low - 12), (s + 2, low - 12), w)]
    x = 134
    out += [bar((x + 12, top), (x + 12, low), w), bar((x + 4, low - 12), (x + 70, low - 12), w)]
    x = 214
    out += [bar((x + 33, mid + 24), (x + 73, mid + 24), w * 0.72), bar((x + 8, low), (x + 58, top - 8), w), bar((x + 98, low), (x + 48, top - 8), w)]
    x = 322
    out += [bar((x + 4, top), (x + 52, low), w), bar((x + 96, top), (x + 48, low), w)]
    x = 422
    out += [bar((x + 33, mid + 24), (x + 73, mid + 24), w * 0.72), bar((x + 8, low), (x + 58, top - 8), w), bar((x + 98, low), (x + 48, top - 8), w)]
    return out


def sign():
    """SLAVA built like a house: beams, gables with horses' heads, a strip of embroidery."""
    w, h = 550, 232
    im = new(w, h)
    size = im.size
    beams = beam_letters()
    horses = []
    for apex in (267, 475):
        for way in (-1, 1):
            horses.append([(apex + way * (x * 1.05 + 1), 58 + y * 1.05) for x, y in HORSE])
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    for b in beams + horses:
        d.polygon([(x * S, y * S) for x, y in b], fill=255)
    small = mask.resize((w, h), Image.BOX)       # a contour is quicker on a small picture
    fat = small.filter(ImageFilter.MaxFilter(9)).resize(size, Image.BICUBIC).point(lambda v: 255 if v > 127 else 0)
    glow = small.filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(5)).resize(size, Image.BICUBIC).point(lambda v: int(v * 0.55))
    # The strip of linen under the letters
    strip = stitch(3).resize((48 * S, 29 * S), Image.LANCZOS)
    band = new(w, h)
    for x in range(30 * S, 520 * S, 48 * S):
        band.paste(strip, (x, 196 * S))
    cloth = Image.new("L", size, 0)
    ImageDraw.Draw(cloth).polygon([(34 * S, 196 * S), (516 * S, 196 * S), (508 * S, 210 * S), (516 * S, 225 * S), (34 * S, 225 * S), (42 * S, 210 * S)], fill=255)
    rim = cloth.resize((w, h), Image.BOX).filter(ImageFilter.MaxFilter(5)).resize(size, Image.BICUBIC).point(lambda v: 255 if v > 127 else 0)
    im.paste(tint(size, (24, 14, 10)), (0, 3 * S), glow)
    paste(im, tint(size, INK), rim)
    im.paste(band, (0, 0), cloth)
    paste(im, tint(size, INK), fat)
    dice = np.random.default_rng(5)
    for i, b in enumerate(beams):
        upright = abs(b[1][1] - b[0][1]) > abs(b[1][0] - b[0][0])
        one = Image.new("L", size, 0)
        pts = [(x * S, y * S) for x, y in b]
        ImageDraw.Draw(one).polygon(pts, fill=255)
        tone = tuple(int(c * (0.94 + 0.12 * dice.random())) for c in (206, 138, 70))
        paste(im, wooden(size, tone, 20 + i, 0.10, upright=upright), one)
        shade = ImageChops.subtract(one, ImageChops.offset(one, -int(3.5 * S), -int(4 * S)))
        paste(im, tint(size, (146, 88, 42)), shade)
        shine = ImageChops.subtract(one, ImageChops.offset(one, int(2.2 * S), int(2.4 * S)))
        paste(im, tint(size, (240, 187, 108)), shine)
        ImageDraw.Draw(im).line(pts + [pts[0]], fill=INK, width=int(2.2 * S), joint="curve")
    d = ImageDraw.Draw(im)
    for b in horses:
        pts = [(x * S, y * S) for x, y in b]
        d.polygon(pts, fill=(222, 156, 82))
        d.line(pts + [pts[0]], fill=INK, width=int(2.4 * S), joint="curve")
        way = 1 if b[4][0] > b[0][0] else -1
        ex, ey = b[0][0] + way * 14.5, b[0][1] - 23.5
        d.ellipse([(ex - 1.7) * S, (ey - 1.7) * S, (ex + 1.7) * S, (ey + 1.7) * S], fill=INK)
        for k in range(3):                      # the mane
            d.line([((b[0][0] + way * (3.5 + k * 1.6)) * S, (b[0][1] - 6 - k * 6) * S), ((b[0][0] + way * (9.5 + k * 1.2)) * S, (b[0][1] - 5 - k * 6) * S)], fill=(150, 88, 42), width=int(1.8 * S))
    # Carved rosettes where the beams of S, L and V meet, red notches on the upright beams.
    for x, y in ((38, 72), (92, 168), (146, 168), (372, 164)):
        rosette(d, x * S, y * S, 8.6 * S, (240, 187, 108), INK)
    for x in (267, 475):
        rosette(d, x * S, 144 * S, 6.4 * S, (240, 187, 108), INK)
    for k in range(4):
        y = 78 + k * 17
        d.polygon([(140 * S, (y + 5) * S), (146 * S, (y - 4) * S), (152 * S, (y + 5) * S)], fill=RED)
    return down(im)


# --- small parts ----------------------------------------------------------------------------

def bead(colour, light):
    im = new(22, 22)
    d = ImageDraw.Draw(im)
    d.ellipse([S, S, 21 * S, 21 * S], fill=INK)
    d.ellipse([2.8 * S, 2.8 * S, 19.2 * S, 19.2 * S], fill=colour)
    d.ellipse([6 * S, 5 * S, 11.4 * S, 9.6 * S], fill=light)
    return down(im)


def switch(on):
    im = new(46, 24)
    paste(im, tint(im.size, INK), rounded(im.size, (0, 1, 46, 23), 11))
    paste(im, tint(im.size, (92, 122, 58) if on else (62, 44, 33)), rounded(im.size, (1.8, 2.8, 44.2, 21.2), 9))
    x = 34 if on else 12
    d = ImageDraw.Draw(im)
    d.ellipse([(x - 10.4) * S, 1.6 * S, (x + 10.4) * S, 22.4 * S], fill=INK)
    rosette(d, x * S, 12 * S, 8.4 * S, BEAM_LIGHT if on else (133, 104, 78), INK)
    return down(im)


def puff():
    """Left: the silhouette for the line of ink. Right: the puff, white, so any colour can be laid on it."""
    im = new(128, 64)
    lobes = ((34, 34, 22), (21, 30, 14.5), (44, 26, 12))
    d = ImageDraw.Draw(im)
    for x, y, r in lobes:
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=(255, 255, 255, 255))
        d.ellipse([(64 + x - r) * S, (y - r) * S, (64 + x + r) * S, (y + r) * S], fill=(222, 218, 212, 255))
    for x, y, r in lobes:
        x, y, r = x + 64 + r * 0.18, y - r * 0.2, r * 0.68
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=(255, 255, 255, 255))
    return down(im)


def flames(count=8, w=40, h=64):
    """Tongues of fire side by side, one for each moment: ink, red, orange, yellow inside each other."""
    im = new(w * count, h)
    d = ImageDraw.Draw(im)
    colours = (INK, (227, 87, 31), (250, 168, 51), (255, 237, 158))
    for k in range(count):
        turn = k * 2 * math.pi / count
        for colour, part, up in zip(colours, (1.0, 0.86, 0.58, 0.32), (0, 2.6, 4.4, 6)):
            tall, wide = (50 + 6 * math.sin(turn)) * part, 13.5 * part
            lick = (0.34 * math.sin(turn + 0.6) + 0.16 * math.sin(2 * turn)) * wide
            left, right = [], []
            for i in range(25):
                t = i / 24
                half = wide * (math.sin(math.pi * min(1, t * 1.25 + 0.30)) if t < 0.56 else (1 - t) / 0.44) ** (1 if t < 0.56 else 1.25)
                sway = lick * t * t * 1.7 + 1.8 * part * math.sin(turn * 2 + t * 5) * t
                y = h - 3 - up - tall * t
                left.append(((w * (k + 0.5) + sway - half) * S, y * S))
                right.append(((w * (k + 0.5) + sway + half) * S, y * S))
            d.polygon(left + right[::-1], fill=colour + (255,))
    return down(im)


def save(name, image, folder=OUT):
    folder.mkdir(parents=True, exist_ok=True)
    image.save(folder / f"{name}.png", optimize=True)
    print(name, image.size)


def main():
    save("panel", panel())
    save("frame", frame())
    save("button", button((110, 70, 40), BEAM_DARK, (150, 101, 60)))
    save("button_hover", button((138, 90, 49), (104, 64, 34), (190, 134, 78), glow=(226, 168, 84)))
    save("button_pressed", button((150, 92, 40), (92, 54, 28), (112, 68, 32), pressed=True, glow=(248, 200, 112)))
    save("button_disabled", button((64, 49, 38), (48, 36, 28), (76, 60, 47)))
    save("groove", groove())
    save("fill", fill((104, 160, 66)))
    save("fill_amber", fill((214, 146, 52)))
    save("stitch", stitch())
    save("bead", bead(AMBER, (252, 222, 156)))
    save("bead_hover", bead((240, 180, 88), (255, 240, 196)))
    save("switch_on", switch(True))
    save("switch_off", switch(False))
    save("pointer", down(inked(spear())))
    save("pointer_attack", down(inked(sword())))
    save("pointer_build", down(inked(hammer())))
    save("pointer_hand", down(inked(hand())))
    save("pointer_no", down(cross_over(inked(spear()))))
    save("sign", sign())
    for name, icon in (("milk", milk), ("honey", honey), ("amber", amber)):
        save(name, icon())
    save("puff", puff(), EFFECTS)
    save("flame", flames(), EFFECTS)


if __name__ == "__main__":
    main()
