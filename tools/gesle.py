"""The gęśle, the instrument of the village's musicians: a wing-shaped wooden box with nine strings.

The motion library has no instrument, so this one is drawn here. It lies as it is held: the
narrow end with the tail of the strings on the left, the pegs along the slanted edge on the right.
Used by clothes.py, which gives it to import_motion.py like any other part.
"""

from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = (68, 36)   # in the units of the motion library, see `gesle` in extra_gear.cjs
SCALE = 3         # pixels for one unit, like the other parts of the library
GROW = 6          # drawn larger and reduced

FRONT = [(2, 21), (1, 24), (2, 28), (46, 30), (53, 25), (65, 5), (64, 2), (60, 2), (40, 4.5), (22, 10), (10, 16)]
THICKNESS = 4.0   # the side of the box, seen under the lower edge
ROSETTE, RADIUS = (37, 17), 5.6
STRINGS = 9


def picture() -> Image.Image:
    k = SCALE * GROW
    size = (SIZE[0] * k, SIZE[1] * k)
    at = lambda points, dy=0.0: [(x * k, (y + dy) * k) for x, y in points]
    # The wood: a warm grain along the strings, lighter at the top.
    ys, xs = np.mgrid[0:size[1], 0:size[0]].astype(np.float32) / k
    across = ys + xs * .12
    grain = np.sin(across * 5.3 + np.sin(xs * .21) * 1.6) * .5 + np.sin(across * 13.7 + 1.3 + np.sin(xs * .13) * 2.2) * .3
    level = 1.06 - .012 * ys + .055 * grain
    wood = np.clip(np.array([218., 162, 88]) * level[..., None], 0, 255).astype(np.uint8)
    board = Image.fromarray(np.dstack([wood, np.full(wood.shape[:2], 255, np.uint8)]), "RGBA")

    out = Image.new("RGBA", size)
    pen = ImageDraw.Draw(out)
    for step in range(int(THICKNESS * k), 0, -1):  # the side
        pen.polygon(at(FRONT, step / k), fill=(128, 74, 36, 255) if step > 1.2 * k else (150, 90, 44, 255))
    mask = Image.new("L", size)
    ImageDraw.Draw(mask).polygon(at(FRONT), fill=255)
    out.paste(board, (0, 0), mask)
    pen.line(at(FRONT + FRONT[:1]), fill=(104, 58, 28, 255), width=round(.9 * k), joint="curve")
    inner = [(33 + (x - 33) * .9, 17 + (y - 17) * .84) for x, y in FRONT]
    pen.line(at(inner + inner[:1]), fill=(170, 108, 50, 255), width=round(.5 * k), joint="curve")

    # A carved rosette with six petals, as on the houses.
    cx, cy = ROSETTE
    pen.ellipse(at([(cx - RADIUS, cy - RADIUS), (cx + RADIUS, cy + RADIUS)]), fill=(92, 50, 26, 255))
    pen.ellipse(at([(cx - RADIUS + .9, cy - RADIUS + .9), (cx + RADIUS - .9, cy + RADIUS - .9)]), fill=(206, 146, 74, 255))
    for i in range(6):
        a = math.tau * i / 6 + .3
        tip = (cx + math.cos(a) * (RADIUS - 1.2), cy + math.sin(a) * (RADIUS - 1.2))
        side = (math.sin(a) * 1.0, -math.cos(a) * 1.0)
        mid = ((cx + tip[0]) / 2, (cy + tip[1]) / 2)
        pen.polygon(at([(cx, cy), (mid[0] + side[0], mid[1] + side[1]), tip, (mid[0] - side[0], mid[1] - side[1])]), fill=(92, 50, 26, 255))

    # Strings from the tail to the pegs.
    pen.line(at([(5.5, 20.5), (6.5, 26.8)]), fill=(84, 48, 26, 255), width=round(1.6 * k))
    for i in range(STRINGS):
        t = i / (STRINGS - 1)
        a = (5.7 + .8 * t, 21 + 5.4 * t)
        b = (61 - 11.5 * t, 5 + 19.5 * t)
        pen.line(at([a, b], .5), fill=(120, 72, 36, 255), width=round(.35 * k))
        pen.line(at([a, b]), fill=(250, 238, 206, 255), width=round(.42 * k))
        pen.ellipse(at([(b[0] - .9, b[1] - .9), (b[0] + .9, b[1] + .9)]), fill=(74, 42, 24, 255))
    return out.filter(ImageFilter.GaussianBlur(GROW * .3)).reduce(GROW)


if __name__ == "__main__":
    import sys
    picture().resize((SIZE[0] * 9, SIZE[1] * 9), Image.LANCZOS).save(sys.argv[1])
