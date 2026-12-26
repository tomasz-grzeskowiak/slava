"""Bring Tomek's artefacts (the SLAVA-Artefakty pack) into the game.

    python tools/import_items.py <folder with Ikony/ and Dane/>

Copies the icons of the artefacts that work in the game to art_src/items/ and lists them in
art_src/manifest.json. Then tools/draw_world.py draws them in ink. Their rules are in
data/items/*.tres, and tools/make_maps.py puts them on the maps.
"""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent

# Name in the game -> name in the pack.
ICONS = {
    "forest_axe": "siekiera_borowa",
    "raven_bow": "kruczy_luk",
    "oak_cleaver": "debowy_topor",
    "doe_bow": "luk_lani",
    "master_hammer": "mlotek_ciesli",
    "perun_axe": "topor_peruna",
    "svarog_hammer": "mlot_swaroga",
}
ICON_SIZE = 128  # drawn about 52 px high on the map and up to 136 px in the panel


def import_icons(source: Path) -> None:
    path = ROOT / "art_src" / "manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))
    target = ROOT / "art_src" / "items"
    target.mkdir(parents=True, exist_ok=True)
    for name, original in ICONS.items():
        rel = f"Ikony/{ICON_SIZE}/{original}.png"
        Image.open(source / rel).convert("RGBA").save(target / f"{name}.png", optimize=True)
        manifest["item_" + name] = {
            "path": f"res://assets/items/{name}.png",
            "source": rel,
            "source_sha256": hashlib.sha256((source / rel).read_bytes()).hexdigest(),
        }
    path.write_text(json.dumps(manifest, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    import_icons(Path(sys.argv[1]))
