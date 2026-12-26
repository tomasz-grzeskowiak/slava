"""Paint the back of the watchtower out of Tomek's picture, and the rally flag.

    python tools/make_backs.py --source "<path>/SLAVA"

The tower is painted from one side only, with its ladder towards the player. The back is the
half without the ladder, once more as its own mirror image. The flag is the banner of the tower
on a pole of its own. Houses have painted backs, see tools/import_buildings.py.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art_src" / "world"
PNG = "01_Swiat/PNG/"
TOWER = PNG + "02_Grod/03_Wieza_straznicza.png"
FLAG_SIZE = 96  # height on the map in world pixels


def mask(size, polygon, soft=0.0) -> np.ndarray:
    im = Image.new("L", size, 0)
    ImageDraw.Draw(im).polygon([tuple(p) for p in polygon], fill=255)
    if soft:
        im = im.filter(ImageFilter.GaussianBlur(soft))
    return np.asarray(im, float) / 255.0


def load(path: Path) -> np.ndarray:
    """RGBA as floats."""
    return np.array(Image.open(path).convert("RGBA"), float)


def picture(a: np.ndarray) -> Image.Image:
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype("uint8"), "RGBA")


def lay(under: np.ndarray, over: np.ndarray, alpha=None) -> None:
    """Puts one picture on top of another, in place."""
    a = over[..., 3:] / 255.0 * (1.0 if alpha is None else alpha[..., None])
    b = under[..., 3:] / 255.0
    out = a + b * (1 - a)
    under[..., :3] = np.where(out > 0, (over[..., :3] * a + under[..., :3] * b * (1 - a)) / np.maximum(out, 1e-6), 0)
    under[..., 3:] = out * 255.0


def shade(a: np.ndarray, factor: float) -> np.ndarray:
    out = a.copy()
    out[..., :3] *= factor
    return out


# --- the tower: no ladder ---------------------------------------------------------------------

def tower_back(a: np.ndarray) -> np.ndarray:
    """The right half once more on the left: the tower is the same from every side."""
    middle = 157
    out = a.copy()
    half = shade(a[:, middle:middle + middle][:, ::-1], 0.88)
    out[:, middle - half.shape[1]:middle] = half
    return out


# --- the flag ---------------------------------------------------------------------------------

def make_flag(source: Path) -> tuple[Image.Image, dict]:
    """The banner of the tower on a pole of its own."""
    a = load(source / TOWER)
    size = (a.shape[1], a.shape[0])
    cloth = a.copy()
    cloth[..., 3] *= mask(size, [(183, 301), (225, 287), (225, 398), (207, 428), (183, 399)])
    bar = a.copy()
    bar[..., 3] *= mask(size, [(164, 304), (238, 279), (242, 288), (228, 295), (183, 304), (168, 316)])
    lay(cloth, bar)
    flat = np.zeros_like(a)
    for x in range(size[0]):  # the banner hangs along the side of the tower; hang it straight
        up = int(round(-0.33 * (x - 205)))
        flat[:, x] = np.roll(cloth[:, x], -up, axis=0)
    piece = picture(flat)
    piece = piece.crop(piece.getbbox())
    pole = picture(a[300:392, 144:154]).resize((10, 238), Image.LANCZOS)
    out = Image.new("RGBA", (piece.width + 8, 250))
    out.alpha_composite(pole, (4, 8))
    out.alpha_composite(piece, (0, 14))
    return out, {"scale": round(FLAG_SIZE / out.height, 4), "anchor": [9, 246]}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", required=True, type=Path, help="unpacked SLAVA materials folder")
    source = parser.parse_args().source
    path = ROOT / "art_src" / "manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))

    def save(name: str, im: Image.Image, info: dict, origin: str) -> None:
        im.save(OUT / f"{name}.png", optimize=True)
        manifest[name] = {**info, "path": f"res://assets/world/{name}.png", "source": origin}

    tower = load(source / TOWER)
    info = {k: v for k, v in manifest["defence_tower"].items() if k in ("scale", "anchor", "frames", "floor")}
    save("defence_tower_back", picture(tower_back(tower)), info, TOWER)
    front = np.asarray(Image.open(OUT / "defence_tower_front.png").convert("RGBA"), float)
    save("defence_tower_front_back", picture(tower_back(front)), info, TOWER)
    save("flag", *make_flag(source), TOWER)
    path.write_text(json.dumps(manifest, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8", newline="\n")
    print("Made the back of the tower and the flag")


if __name__ == "__main__":
    main()
