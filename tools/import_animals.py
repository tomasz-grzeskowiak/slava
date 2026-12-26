"""Import animals from the packs "SLAVA-Stado" (nine cows) and "SLAVA-Wilk-i-Krowa" (wolf).

The packs hold every motion as a sheet of finished frames, 256 x 204 pixels, in eight
directions: over 200 MB, and far more than that once it is unpacked on a graphics card. This
script takes the motions the game uses and writes a small copy:

    assets/animals/<skin>.bin     one picture with all frames of an animal, trimmed. It is a
                                  one byte per pixel, the number of a colour, packed with
                                  zstd (Godot unpacks that six times faster than a PNG)
    assets/animals/animals.json   motions, where each frame lies, colours of each skin
    art_src/animals/portraits.png heads of the nine cows for the panel (then run draw_world.py)

The cows differ in coat, horns and hair, but they move alike, so one list of motions serves
all of them. The sheepdog is not in the packs: tools/render_dog.cjs draws it with the pack's own program (needs Node.js).

Usage:
    python tools/import_animals.py --herd "<path>/SLAVA-Stado" --wolf "<path>/SLAVA-Wilk-i-Krowa"

Needs Python 3.14 (compression.zstd), numpy and Pillow.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import tempfile
from compression import zstd
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

import ink

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "animals"

# Motions of each species, and every which frame of the pack is taken. Fast motions keep
# all their frames; slow ones look the same with every second or third.
CLIPS = {
    "cow": {"Idle_Chew": 2, "Idle_Look": 3, "Trot": 1, "Run": 2, "Graze_Start": 2, "Graze_Loop": 2, "Moo": 3, "Death": 3},
    "wolf": {"Idle": 2, "Idle_Look": 3, "Trot": 2, "Run": 1, "Attack_Bite": 2, "Attack_Pounce": 2, "Sit": 2, "Howl": 3},
    "dog": {"Idle": 2, "Tail_Wag": 2, "Trot": 2, "Run": 1, "Bark": 2, "Attack_Bite": 2, "Sit": 2},
}
SKINS = {
    "cow": ["cow", "brzoza", "kalina", "smietanka", "zlotka", "jagoda", "siwka", "wstazka", "pieguska"],
    "wolf": ["wolf"], "dog": ["dog"],
}
DIRECTIONS = 8
CELL = (256, 204)
PIVOT = (128, 157)     # the point on the ground under the animal
PACK_SCALE = 0.9       # pixels of a frame per unit of the pack's "stride"
SHEET_COLUMNS = 16
WIDTH = 4096
PADDING = 4            # empty border, so that shrinking does not mix neighbours
PORTRAIT = 128
WORKERS = 11
DENSITY = 1.39         # pixels of a frame for one pixel of the map, see AnimalFigure.SCALE
ROOM = 2               # around the cell of a frame, for the contour


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def frames_of_sheet(folder: Path, clip: str, step: int) -> tuple[np.ndarray, dict]:
    """Frames [direction * count + frame, y, x, rgba] of one motion."""
    info = json.loads((folder / f"{clip}.json").read_text(encoding="utf-8"))
    assert info["cell"] == list(CELL) and info["columns"] == SHEET_COLUMNS and info["pivots"][0] == list(PIVOT)
    sheet = np.asarray(Image.open(folder / f"{clip}.png").convert("RGBA"))
    out = []
    for direction in range(DIRECTIONS):
        for frame in range(0, info["frames"], step):
            i = direction * info["frames"] + frame
            x, y = i % SHEET_COLUMNS * CELL[0], i // SHEET_COLUMNS * CELL[1]
            out.append(sheet[y:y + CELL[1], x:x + CELL[0]])
    return np.stack(out), info


def dog_frames(wolf_source: Path) -> dict[str, np.ndarray]:
    counts = {}
    for clip, step in CLIPS["dog"].items():
        info = json.loads((wolf_source / "Godot" / "Atlasy" / "wolf" / f"{clip}.json").read_text(encoding="utf-8"))
        counts[clip] = len(range(0, info["frames"], step)) * DIRECTIONS
    with tempfile.TemporaryDirectory() as folder:
        raw = Path(folder) / "dog.bin"
        order = ",".join(f"{clip}:{step}" for clip, step in CLIPS["dog"].items())
        subprocess.run(["node", str(ROOT / "tools" / "render_dog.cjs"), str(wolf_source / "src"), str(raw), order], check=True)
        pictures = np.fromfile(raw, np.uint8).reshape(-1, CELL[1], CELL[0], 4)
    out, at = {}, 0
    for clip, count in counts.items():
        out[clip] = pictures[at:at + count]
        at += count
    assert at == len(pictures)
    return out


def outlined(frame: np.ndarray) -> np.ndarray:
    """One frame with a contour, larger by ROOM. Its alpha: 0 nothing, 128 contour, 255 animal."""
    a = ink.pad(frame.astype(np.float32) / 255, ROOM)
    a[..., 3] = a[..., 3] > 0.9
    b = a.copy()
    b[..., :3] = ink.paint(a, DENSITY)
    # Half of the contour lies inside: a leg stays as thin as it was.
    core = b[..., 3]
    inner = 1 - ink.fat(1 - core, DENSITY, 0.8) > 0.5
    outer = ink.fat(core, DENSITY, 1.05) > 0.5
    b[..., :3][~inner] = ink.INK
    b[..., 3] = np.where(inner, 1.0, np.where(outer | (core > 0), 128 / 255, 0.0))
    return (np.clip(b, 0, 1) * 255 + 0.5).astype(np.uint8)


def lay_out(shapes: np.ndarray) -> tuple[list[list[int]], int]:
    """Trims every frame and puts it on a shelf: [x, y, w, h, left, top], and the height."""
    boxes = []
    for shape in shapes:
        ys, xs = np.nonzero(shape)
        boxes.append((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    rects: list[list[int]] = [[] for _ in boxes]
    x = y = PADDING
    shelf = 0
    for i in sorted(range(len(boxes)), key=lambda i: (boxes[i][1] - boxes[i][3], boxes[i][0] - boxes[i][2])):
        left, top, right, bottom = boxes[i]
        w, h = right - left, bottom - top
        if x + w + PADDING > WIDTH:
            x, y, shelf = PADDING, y + shelf + PADDING, 0
        rects[i] = [x, y, w, h, left - PIVOT[0] - ROOM, top - PIVOT[1] - ROOM]
        x += w + PADDING
        shelf = max(shelf, h)
    return rects, -(-(y + shelf + PADDING) // 4) * 4


def palette_of(pictures: np.ndarray) -> np.ndarray:
    """254 colours for all frames of one skin, from dark to light."""
    solid = pictures[pictures[..., 3] == 255][:, :3]
    side = int(len(solid) ** 0.5)
    sample = Image.fromarray(solid[:side * side].reshape(side, side, 3))
    colours = np.asarray(sample.quantize(254, Image.Quantize.MEDIANCUT, kmeans=2).getpalette()[:254 * 3], np.uint8).reshape(-1, 3)
    return colours[np.argsort(colours @ np.array([0.30, 0.59, 0.11]))]


def numbered(pictures: np.ndarray, colours: np.ndarray, rim: np.ndarray) -> tuple[np.ndarray, float]:
    """The same pictures as numbers of colours: 0 = nothing, 1 = the see-through outline.
    Also the average difference from the original colours."""
    chart = Image.new("P", (1, 1))
    chart.putpalette(colours.astype(np.uint8).tobytes() + bytes(768 - 3 * len(colours)))
    n, h, w, _ = pictures.shape
    flat = Image.fromarray(pictures[..., :3].reshape(n * h, w, 3))
    index = np.minimum(np.asarray(flat.quantize(palette=chart, dither=Image.Dither.NONE)).reshape(n, h, w), len(colours) - 1) + 2
    alpha = pictures[..., 3]
    index = np.where(alpha == 0, 0, np.where(alpha < 255, 1, index)).astype(np.uint8)
    lookup = np.concatenate([[[0, 0, 0]], [rim], colours]).astype(np.int32)
    solid = alpha == 255
    error = np.abs(lookup[index][solid] - pictures[..., :3][solid].astype(np.int32)).mean()
    return index, float(error)


def one_skin(species: str, skin: str, herd: Path, wolf: Path) -> tuple[dict, dict, dict]:
    """Writes the picture of one skin; returns its motions, its entry and checksums."""
    folders = {"cow": herd / "Godot" / "Atlasy", "wolf": wolf / "Godot" / "Atlasy"}
    parts, about, checksums = [], {}, {}
    drawn = dog_frames(wolf) if species == "dog" else {}
    folder = folders["wolf"] / "wolf" if species == "dog" else folders[species] / skin
    for clip, step in CLIPS[species].items():
        pictures, info = frames_of_sheet(folder, clip, step)
        if drawn:
            pictures = drawn[clip]
        else:
            checksums[f"{skin}/{clip}.png"] = sha256(folder / f"{clip}.png")
        about[clip] = {
            "first": sum(map(len, parts)), "frames": len(pictures) // DIRECTIONS, "fps": info["fps"] / step,
            "loop": info["loop"], "travel": info["stride"] * PACK_SCALE,
            "events": {e["key"]: e["frame"] / info["fps"] for e in reversed(info["events"])},
        }
        parts.append(pictures)
    pictures = np.stack([outlined(frame) for part in parts for frame in part])
    rects, height = lay_out(pictures[..., 3] > 0)
    rim = np.array([*(ink.INK * 255).round(), 255]).astype(int)
    colours = palette_of(pictures)
    index, error = numbered(pictures, colours, rim[:3])
    atlas = np.zeros((height, WIDTH), np.uint8)
    for picture, (x, y, w, h, left, top) in zip(index, rects):
        top, left = top + PIVOT[1] + ROOM, left + PIVOT[0] + ROOM
        atlas[y:y + h, x:x + w] = picture[top:top + h, left:left + w]
    path = OUT / f"{skin}.bin"
    path.write_bytes(zstd.compress(atlas.tobytes(), level=17))
    rows = [[0, 0, 0, 0], rim.tolist()] + [[*map(int, c), 255] for c in colours]
    print(f"{skin:10} {len(pictures)} frames, {WIDTH} x {height}, {path.stat().st_size / 1e6:.2f} MB, average colour error {error:.2f} of 255")
    return about, {
        "species": species, "size": [WIDTH, height], "colours": "".join("%02x%02x%02x%02x" % tuple(r) for r in rows),
        "rects": [n for rect in rects for n in rect],
    }, checksums


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--herd", required=True, type=Path, help="the unpacked pack SLAVA-Stado")
    parser.add_argument("--wolf", required=True, type=Path, help="the unpacked pack SLAVA-Wilk-i-Krowa")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    data: dict = {
        "about": "Generated by tools/import_animals.py. Do not edit by hand.",
        "source_sha256": {}, "species": {}, "skins": {},
    }
    jobs = [(species, skin) for species in CLIPS for skin in SKINS[species]]
    with ProcessPoolExecutor(WORKERS) as pool:
        results = list(pool.map(one_skin, *zip(*[(*job, args.herd, args.wolf) for job in jobs])))
    for (species, skin), (about, entry, checksums) in zip(jobs, results):
        assert data["species"].setdefault(species, about) == about, f"{skin} moves in its own way"
        data["skins"][skin] = entry
        data["source_sha256"] |= checksums
    data["source_sha256"]["src/animal.js"] = sha256(args.wolf / "src" / "animal.js")
    data["source_sha256"]["src/engine.js"] = sha256(args.wolf / "src" / "engine.js")
    portraits(args.herd / "Godot", data)
    (OUT / "animals.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"animals.json {(OUT / 'animals.json').stat().st_size / 1e6:.2f} MB")


def portraits(folder: Path, data: dict) -> None:
    """The painted heads, smaller, in one row; "portrait" is the number in that row."""
    sheet = Image.open(folder / "Portrety.png").convert("RGB")
    cast = {c["id"]: c for c in json.loads((folder / "katalog.json").read_text(encoding="utf-8"))["cast"]}
    row = Image.new("RGB", (PORTRAIT * len(SKINS["cow"]), PORTRAIT))
    for i, skin in enumerate(SKINS["cow"]):
        x, y, w, h = cast[skin]["portrait"]
        row.paste(sheet.crop((x, y, x + w, y + h)).resize((PORTRAIT, PORTRAIT), Image.LANCZOS), (i * PORTRAIT, 0))
        data["skins"][skin] |= {"portrait": i, "name": cast[skin]["name"]}
    raw = ROOT / "art_src" / "animals"  # tools/draw_world.py makes the pictures of the game from them
    raw.mkdir(parents=True, exist_ok=True)
    row.save(raw / "portraits.png", optimize=True)
    data["source_sha256"]["Portrety.png"] = sha256(folder / "Portrety.png")


if __name__ == "__main__":
    main()
