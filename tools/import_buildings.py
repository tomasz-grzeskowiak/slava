"""Import the village pack: buildings painted from four sides, building sites, ruins, decorations.

    python tools/import_buildings.py --source "<path>/SLAVA-Zabudowa"

Every building has four pictures, named after the side of the screen where its door is: SE, SW,
NW and NE, clockwise like BuildingDef.Front. All of them stand on the same point of a 640 x 640
canvas, so one plot of 2 x 2 cells fits them all. The building site has three steps (a stone
foundation, log walls, the frame of the roof) and is shared, and so are the ruins.

The well, the churn and the trough are put next to the barns by tools/make_maps.py. Everything
goes to art_src; run tools/draw_world.py after it, which draws the pictures of the game.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art_src" / "world"

BUILDINGS = {"barn": "obora", "woodcutters_hut": "chata_drwali", "hunters_hut": "chata_lowcow",
             "warriors_hut": "chata_wojow", "shrine": "chram"}
VIEWS = ["SE", "SW", "NW", "NE"]
SITES = {"site_foundation": "fundament", "site_walls": "zrab", "site_frame": "wiezba", "ruins": "zgliszcza"}
# Decorations on one cell: name, picture, height on the map in world pixels.
DECOR = {"well": ("studnia", 118), "churn": ("maselnica", 74), "trough": ("poidlo", 72)}

HALF_PLOT = 245       # half the width of a 2 x 2 plot on the canvas, measured on the pictures
FRONT = (320, 612)    # its lowest corner; the game places a building by this point
GRASS = 62            # how high the grass at the foot reaches above the lower edges of the plot
DECOR_FOOT = (256, 432)  # the middle of the ground under a decoration (from the pack)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", required=True, type=Path, help="unpacked SLAVA-Zabudowa folder")
    source = parser.parse_args().source
    path = ROOT / "art_src" / "manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))

    def save(name: str, origin: str, scale: float, foot: tuple[float, float], store=1.0, **more) -> None:
        file = source / origin
        im = Image.open(file).convert("RGBA")
        box = im.getbbox()
        im = im.crop(box)
        if store != 1.0:
            im = im.resize((round(im.width * store), round(im.height * store)), Image.LANCZOS)
        im.save(OUT / f"{name}.png", optimize=True)
        manifest[name] = {
            "path": f"res://assets/world/{name}.png",
            "scale": round(scale / store, 4),
            "anchor": [round((foot[0] - box[0]) * store), round((foot[1] - box[1]) * store)],
            "frames": [1, 1],
            "source": "SLAVA-Zabudowa/" + origin,
            "source_sha256": hashlib.sha256(file.read_bytes()).hexdigest(),
            **more,
        }

    scale = 128.0 / HALF_PLOT
    for name, folder in BUILDINGS.items():
        for view in VIEWS:
            save(f"{name}_{view.lower()}", f"Budynki/{folder}/{folder}_{view}.png", scale, FRONT, grass=GRASS)
    for name, picture in SITES.items():
        save(name, f"Budowa/{picture}.png", scale, FRONT, grass=GRASS)
    for name, (picture, height) in DECOR.items():
        origin = f"Otoczenie/{picture}.png"
        box = Image.open(source / origin).convert("RGBA").getbbox()
        s = height / (box[3] - box[1])
        # The game places it by the front corner of its cell, 32 pixels below the middle.
        save(name, origin, s, (DECOR_FOOT[0], DECOR_FOOT[1] + 32.0 / s), store=2.0 * s, shadow=[0, -30])
    path.write_text(json.dumps(manifest, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8", newline="\n")
    print(f"Imported {len(BUILDINGS) * 4} views, {len(SITES)} building sites and ruins, {len(DECOR)} decorations")


if __name__ == "__main__":
    main()
