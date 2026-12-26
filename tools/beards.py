"""Beards and moustaches from the three sheets in art_src/zarost, cut out and fitted to the faces.

Every sheet has twelve pieces. FIT says for each piece where it is on its sheet (left, top, right,
bottom), one point of it, where that point lies on the canvas of the faces (332 x 632, see
heads.py) and the scale. The points were read by eye: the mouth of the long beards, the top of the
sideburns of the short ones, the dip under the nose of the moustaches. KEEP lists the ornaments
(rings, amber, ribbons) whose colour stays when the hair is dyed.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

SHEETS = Path(__file__).resolve().parent.parent / "art_src" / "zarost"
SIZE = (332, 632)
MOUTH, SIDEBURN, DIP = (200, 193), (138, 148), (203, 179)
LONG = .42
HAZE = (60, 200)  # the sheets have a faint haze around the pieces: alpha below 60 is nothing


def _short(x: float, y: float, right: float) -> tuple:
    return (x, y), SIDEBURN, 89 / (right - x)


# piece: (sheet, box, (point on the sheet, point on the canvas, scale))
FIT = {
    "d01": ("dlugie", (0, 92, 300, 412), ((208, 186), MOUTH, LONG)),
    "d02": ("dlugie", (301, 92, 540, 430), ((465, 178), MOUTH, LONG)),
    "d03": ("dlugie", (545, 90, 836, 430), ((738, 174), MOUTH, LONG)),
    "d04": ("dlugie", (845, 92, 1122, 430), ((1041, 175), MOUTH, LONG)),
    "d05": ("dlugie", (0, 455, 296, 840), ((208, 539), MOUTH, LONG)),
    "d06": ("dlugie", (300, 455, 560, 840), ((485, 543), MOUTH, LONG)),
    "d07": ("dlugie", (565, 455, 836, 840), ((749, 534), MOUTH, LONG)),
    "d08": ("dlugie", (840, 455, 1122, 840), ((1035, 536), MOUTH, LONG)),
    "d09": ("dlugie", (0, 865, 298, 1402), ((203, 951), MOUTH, LONG)),
    "d10": ("dlugie", (298, 865, 545, 1402), ((472, 951), MOUTH, LONG)),
    "d11": ("dlugie", (546, 865, 812, 1402), ((725, 951), MOUTH, LONG)),
    "d12": ("dlugie", (812, 865, 1122, 1402), ((1022, 951), MOUTH, LONG)),
    "k01": ("krotkie", (65, 49, 339, 262), _short(120, 50, 337)),
    "k02": ("krotkie", (448, 49, 713, 265), _short(497, 50, 711)),
    "k03": ("krotkie", (830, 49, 1104, 266), _short(882, 50, 1090)),
    "k04": ("krotkie", (1204, 49, 1480, 268), _short(1263, 50, 1478)),
    "k05": ("krotkie", (183, 469, 298, 577), ((240, 470), (198, 202), .32)),
    "k06": ("krotkie", (515, 397, 702, 569), ((615, 460), MOUTH, .33)),
    "k07": ("krotkie", (839, 379, 1114, 647), ((997, 465), MOUTH, .33)),
    "k08": ("krotkie", (1215, 380, 1469, 603), _short(1264, 380, 1467)),
    "k09": ("krotkie", (61, 716, 346, 945), _short(124, 717, 345)),
    "k10": ("krotkie", (443, 716, 732, 936), _short(506, 717, 730)),
    "k11": ("krotkie", (819, 716, 1114, 957), _short(886, 717, 1112)),
    "k12": ("krotkie", (1192, 716, 1494, 960), _short(1276, 717, 1492)),
    "w01": ("wasy", (43, 118, 371, 189), ((277, 145), DIP, .24)),
    "w02": ("wasy", (471, 114, 729, 203), ((637, 122), DIP, .27)),
    "w03": ("wasy", (818, 105, 1127, 190), ((1018, 132), DIP, .26)),
    "w04": ("wasy", (1185, 89, 1505, 255), ((1385, 98), DIP, .26)),
    "w05": ("wasy", (30, 384, 385, 468), ((263, 397), DIP, .24)),
    "w06": ("wasy", (426, 346, 760, 483), ((637, 392), DIP, .25)),
    "w07": ("wasy", (805, 367, 1129, 556), ((1010, 380), DIP, .26)),
    "w08": ("wasy", (1187, 347, 1512, 541), ((1418, 378), DIP, .25)),
    "w09": ("wasy", (68, 632, 328, 942), ((223, 640), DIP, .30)),
    "w10": ("wasy", (407, 622, 757, 911), ((621, 632), DIP, .28)),
    "w11": ("wasy", (796, 644, 1142, 743), ((993, 655), DIP, .24)),
    "w12": ("wasy", (1212, 618, 1488, 949), ((1380, 628), DIP, .29)),
}
KEEP = {
    "d03": [(720, 280, 760, 325)], "d04": [(893, 285, 915, 310)], "d06": [(432, 612, 465, 690)], "d07": [(672, 725, 730, 765)],
    "d08": [(905, 690, 932, 718), (1033, 668, 1060, 697), (960, 758, 990, 785)],
    "d09": [(0, 1040, 298, 1330)], "d10": [(375, 1195, 475, 1300)], "d11": [(590, 1125, 655, 1200), (695, 1125, 757, 1200)],
    "d12": [(975, 980, 1022, 1035), (860, 1040, 1117, 1330)],
    "k07": [(970, 543, 1038, 580)], "k10": [(508, 840, 555, 880), (688, 843, 727, 880)], "w09": [(68, 700, 328, 942)], "w12": [(1212, 680, 1488, 949)],
}
_sheets: dict[str, np.ndarray] = {}


def piece(name: str) -> tuple[Image.Image, Image.Image]:
    """A beard on the canvas of the faces, and a mask of its ornaments."""
    sheet, (left, top, right, bottom), ((x, y), (to_x, to_y), scale) = FIT[name]
    if sheet not in _sheets:
        _sheets[sheet] = np.asarray(Image.open(SHEETS / f"{sheet}.webp").convert("RGBA")).astype(np.float32)
    cut = _sheets[sheet][top:bottom, left:right].copy()
    cut[..., 3] = np.clip((cut[..., 3] - HAZE[0]) / (HAZE[1] - HAZE[0]), 0, 1) * 255
    cut[cut[..., 3] == 0] = 0
    ornament = np.zeros(cut.shape[:2], bool)
    r, g, b = cut[..., 0], cut[..., 1], cut[..., 2]
    for x0, y0, x1, y1 in KEEP.get(name, []):
        part = (slice(max(0, y0 - top), y1 - top), slice(max(0, x0 - left), x1 - left))
        gold = (r > 150) & (g > .55 * r) & (b < .62 * g)
        red = (r > 110) & (g < .36 * r) & (b < .40 * r)
        ornament[part] |= (gold | red)[part] & (cut[..., 3][part] > 0)
    # Premultiplied, so that the dark nothing around the hair does not mix into its edge.
    cut[..., :3] *= cut[..., 3:] / 255
    matrix = (1 / scale, 0, x - left - to_x / scale, 0, 1 / scale, y - top - to_y / scale)
    grow = 4  # the pieces shrink to a third: sample a larger canvas and reduce it
    big = (matrix[0] / grow, 0, matrix[2], 0, matrix[4] / grow, matrix[5])
    planes = []
    for plane in (*(cut[..., i] for i in range(4)), ornament * 255.0):
        image = Image.fromarray(plane.astype(np.float32), "F").transform((SIZE[0] * grow, SIZE[1] * grow), Image.AFFINE, big, Image.BILINEAR)
        planes.append(np.asarray(image.reduce(grow)))
    alpha = np.clip(planes[3], 0, 255)
    colour = np.stack(planes[:3], -1) / np.maximum(alpha, 1)[..., None] * 255
    out = np.dstack([np.clip(colour, 0, 255), alpha]).round().astype(np.uint8)
    out[out[..., 3] < 6] = 0
    return Image.fromarray(out, "RGBA"), Image.fromarray(np.clip(planes[4], 0, 255).astype(np.uint8), "L")
