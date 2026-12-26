"""assets/land/brush.png: the strokes of the brush on Tomek's painted maps, without a seam.

    python tools/make_brush.py --maps "<path>/SLAVA-Mapy/Mapy"

Patches of open ground are cut from the maps, their colour is taken away (only what is lighter and
darker than around it stays), and many of them are laid over each other. The ground shader adds the
strokes to the colours of a land. Red = meadow, green = water, blue = earth; 0.5 = nothing.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

import ink

OUT = Path(__file__).resolve().parent.parent / "assets" / "land" / "brush.png"
SIZE = 512
VALLEY, COAST, PASS, FIELDS = "01-Mleczna-Dolina.png", "02-Bursztynowy-Brzeg.png", "04-Przelecz-Peruna.png", "07-Zlote-Lany.png"
# Map, box, how far a stroke may reach.
MEADOW = [(VALLEY, (230, 260, 420, 335), 9), (VALLEY, (190, 150, 440, 200), 9), (FIELDS, (165, 770, 380, 920), 9), (FIELDS, (1130, 760, 1400, 920), 9)]
WATER = [(VALLEY, (700, 650, 790, 740), 9), (VALLEY, (730, 740, 800, 820), 9), (VALLEY, (690, 300, 740, 345), 9)]
EARTH = [(PASS, (1230, 200, 1345, 256), 8), (COAST, (235, 655, 460, 686), 8)]  # open snow and a beach


def strokes(maps: Path, name: str, box: tuple, reach: float) -> np.ndarray:
    grey = ink.light(np.asarray(Image.open(maps / name).convert("RGB").crop(box), np.float32) / 255)
    high = grey - ink._gauss(grey, reach)
    return high / max(high.std(), 1e-4)


def quilt(dice, patches: list, grow: float, many: int = 1500) -> np.ndarray:
    """Random pieces with soft edges, laid around the corners so that the picture repeats."""
    out, weight = np.zeros((SIZE, SIZE), np.float32), np.full((SIZE, SIZE), 1e-4, np.float32)
    larger = [np.asarray(Image.fromarray(p).resize((int(p.shape[1] * grow), int(p.shape[0] * grow)), Image.BICUBIC)) for p in patches]
    for _ in range(many):
        p = larger[dice.integers(len(larger))]
        if dice.random() < 0.5:
            p = p[:, ::-1]
        h, w = min(p.shape[0], int(70 * grow)), min(p.shape[1], int(90 * grow))
        top, left = dice.integers(p.shape[0] - h + 1), dice.integers(p.shape[1] - w + 1)
        soft = np.outer(np.sin(np.linspace(0, np.pi, h)), np.sin(np.linspace(0, np.pi, w))) ** 4
        place = np.ix_((np.arange(h) + dice.integers(SIZE)) % SIZE, (np.arange(w) + dice.integers(SIZE)) % SIZE)
        out[place] += p[top:top + h, left:left + w] * soft
        weight[place] += soft
    out /= weight
    return np.clip(0.5 + out / out.std() * 0.16, 0, 1)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--maps", required=True, type=Path, help="the folder with the ten painted maps")
    maps = parser.parse_args().maps
    dice = np.random.default_rng(4)
    layers = [quilt(dice, [strokes(maps, *one) for one in kind], grow) for kind, grow in ((MEADOW, 1.5), (WATER, 2.0), (EARTH, 1.5))]
    Image.fromarray((np.dstack(layers) * 255).astype("uint8")).save(OUT, optimize=True)
    print(f"Wrote {OUT}")


if __name__ == "__main__":
    main()
