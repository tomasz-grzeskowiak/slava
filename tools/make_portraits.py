"""The portraits of the people: a bust in the clothes of a trade, a head and a hat.

The pack of faces ("SLAVA-Wlosy-i-Twarze") draws its coats, heads and hats on one canvas, so they fit
together without any moving. The game lays three pictures over each other (scripts/ui/person_portrait.gd):
that way 152 heads and 26 trades need 200 small pictures and not 4,000 large ones. They keep the full
size of the pack; the pictures in assets/people are half as large, and an enlarged one looked poor.

Usage: python tools/make_portraits.py --heads <SLAVA-Wlosy-i-Twarze>
"""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import clothes
import heads

OUT = Path(__file__).resolve().parent.parent / "assets" / "portraits"
WINDOW = (4, 6, 312, 314)        # the part of the pack's canvas that a portrait shows: all of the hair fits
STRAW_HAT_UP = 16                # on the map the brim may cover the eyes, here nobody would see the face
INK = 3                          # width of the outline where a hat presses the hair
QUALITY = 90

# Trade: number of the coat in the pack and its dyes (kind of cloth, tone). A promotion gets a richer coat
# in the colour of the trade, as on the map.
COATS = {
    "drwal": (4, []), "ciesla": (4, [("brown", "mustard")]), "topornik": (5, [("rust", "tan")]),
    "lucznik": (1, []), "strzelec": (11, [("navy", "green")]), "lowca": (9, []),
    "woj": (8, []), "miecznik": (2, []), "tarczownik": (5, []),
    "wlocznik": (8, [("rust", "blue")]), "oszczepnik": (1, [("green", "blue"), ("olive", "blue")]), "straznik": (2, [("rust", "blue")]),
    "pasterz": (0, []), "baca": (5, [("rust", "umber")]), "bartnik": (0, [("rust", "mustard")]),
    "zielarka": (3, [("navy", "plum")]), "uzdrowicielka": (6, [("green", "violet"), ("olive", "violet")]), "wiedzma": (9, [("olive", "plum"), ("green", "plum")]),
    "zerca": (7, []), "wolchw": (7, [("rust", "umber")]), "planetnik": (9, [("olive", "storm"), ("green", "storm")]),
    "geslarz": (1, [("green", "teal"), ("olive", "teal")]), "bajarz": (9, [("olive", "sea"), ("green", "sea")]), "skomoroch": (2, [("rust", "lake")]),
    "zboj": (5, []), "rozbojnik": (9, []),
}


def save(picture: Image.Image, folder: str, name: str, exact=False) -> None:
    picture.save(OUT / folder / f"{name}.webp", quality=QUALITY, lossless=exact)


def coats(pack: Path) -> None:
    sheet = Image.open(pack / "Warstwy" / "Stroje.png").convert("RGBA")
    width, height = heads.SIZE
    for trade, (number, dyes) in COATS.items():
        x, y = number % 4 * width, number // 4 * height
        coat = sheet.crop((x, y, x + width, y + height)).crop(WINDOW)
        save(Image.fromarray(clothes.dye(np.asarray(coat), *dyes), "RGBA") if dyes else coat, "coats", trade)


def hat_and_mask(name: str, hat: dict) -> Image.Image:
    """The hat and, right of it, which part of the head is seen under it: red = the head, green = the dark
    inside of a hood, blue = an outline. Without that hair would stick out over a cap or end in a straight line."""
    front = hat["front"]
    if name == "straw_hat":
        front = ImageChops.offset(front, 0, -STRAW_HAT_UP)
    front = front.crop(WINDOW)
    width, height = front.size
    solid = np.asarray(front)[..., 3] > 128
    ys, xs = np.mgrid[0:height, 0:width]
    shown, inside = np.ones(solid.shape, bool), np.zeros(solid.shape, bool)
    if name.endswith("hood"):
        inside = _opening(solid)
        shown = inside
    elif hat["covers"]:
        columns = np.nonzero(solid.any(0))[0]
        left, right = columns[0] + 6, columns[-1] - 6
        # The hair comes out from under the edge of the hat and falls in a curve.
        tops = np.argmax(solid, 0)
        for x in range(width):
            if left <= x <= right:
                shown[:tops[x], x] = False
            else:
                edge, wide, deep = (left, 52, 64) if x < left else (right, 26, 44)
                rows = np.nonzero(solid[:, edge])[0]
                away = abs(x - edge) / wide
                fall = deep * (1 - np.sqrt(1 - away ** 2)) if away < 1 else deep + (away - 1) * wide * 4
                shown[:max(0, int(rows.mean() + fall)), x] = False
    whole = Image.fromarray((shown * 255).astype(np.uint8), "L")
    outline = np.asarray(whole).astype(int) - np.asarray(whole.filter(ImageFilter.MinFilter(2 * INK + 1)))
    outline = np.where(inside, 0, outline).astype(np.uint8)
    mask = Image.merge("RGBA", (whole, Image.fromarray((inside * 255).astype(np.uint8), "L"), Image.fromarray(outline, "L"), Image.new("L", whole.size, 255)))
    both = Image.new("RGBA", (2 * width, height))
    both.paste(front, (0, 0))
    both.paste(mask, (width, 0))
    return both


def _opening(solid: np.ndarray) -> np.ndarray:
    """Where the face looks out of a hood, together with the cloth around it. The hood of the pack has a gap
    on the right, so its right edge is drawn on from the cloth above to the cloth below."""
    height, width = solid.shape
    rows = np.nonzero(solid.any(1))[0]
    out = np.zeros(solid.shape, bool)
    right = np.array([np.nonzero(solid[y])[0][-1] for y in rows], float)
    reach = np.maximum(np.maximum.accumulate(right), 0)
    after = np.maximum.accumulate(right[::-1])[::-1]
    for y, end in zip(rows, np.minimum(reach, after)):
        out[y, np.argmax(solid[y]):int(end) + 1] = True
    return out


def without_specks(head: Image.Image) -> Image.Image:
    """Some hairstyles have single dots beside them, left over from cutting them out."""
    solid = head.getchannel("A").point(lambda a: 255 if a > 40 else 0).filter(ImageFilter.MaxFilter(5))
    ImageDraw.floodfill(solid, (170, 160), 128)
    keep = solid.point(lambda v: 255 if v == 128 else 0)
    return Image.composite(head, Image.new("RGBA", head.size), keep)


def save_head(head: dict) -> None:
    save(without_specks(head["front"]).crop(WINDOW), "heads", head["id"])


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--heads", required=True, type=Path, help="the pack of faces, hair and beards")
    pack = parser.parse_args().heads
    for folder in ("coats", "heads", "hats"):
        (OUT / folder).mkdir(parents=True, exist_ok=True)
        for old in (OUT / folder).glob("*.webp"):  # the import files of Godot stay where they are
            old.unlink()
    coats(pack)
    for name, hat in clothes.Wardrobe(Image.new("RGBA", (1, 1)), {}, pack).hats(full=True).items():
        save(hat_and_mask(name, hat), "hats", name, exact=True)  # a mask must not have a haze
    with ProcessPoolExecutor(max_workers=8) as pool:
        list(pool.map(save_head, heads.compose(pack, full=True), chunksize=8))
    print(sum(1 for _ in OUT.rglob("*.webp")), "pictures,", sum(f.stat().st_size for f in OUT.rglob("*.webp")) // 1024, "kB")


if __name__ == "__main__":
    main()
