"""Import still pictures (animals for the panel, nature, the apiary and the bandit camp) into the Godot project.

The source art ("SLAVA-Wizualizacje.zip", unpacked) is large: buildings are about
420 px wide. The game shows them much smaller, so this script crops the transparent
margin, scales each image to a fixed in-game size and writes `assets/manifest.json`,
which the game reads to place sprites. People come from the motion library instead,
see tools/import_motion.py, animals from their own packs, see tools/import_animals.py, and
houses from the village pack, see tools/import_buildings.py. Entries of other tools are kept.

Every output is stored at 2x its in-game size (or at source size when the source
is smaller), so zooming the camera in stays sharp. `scale` in the manifest is the
factor the game applies to reach the in-game size.

Usage:
    python tools/import_assets.py --source "<path>/SLAVA"
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art_src"

# Single images: id, source path, in-game height in world pixels, anchor mode.
# "feet": anchor at the bottom centre of the visible pixels (units, trees).
# "base": anchor a bit above the bottom, where an isometric base diamond has its
#         lowest corner (buildings drawn on a diamond plot).
WORLD = [
    ("portrait_wolf", "01_Swiat/PNG/12_Zwierzeta/01_Wilk.png", 80, "feet"),
    ("portrait_dog", "01_Swiat/PNG/01_Osada/06_Pies_pasterski.png", 80, "feet"),
    ("apiary", "01_Swiat/PNG/04_Zabudowania/02_Pasieka.png", 264, "base"),
    ("bandit_camp", "01_Swiat/PNG/10_Miejsca/04_Zrujnowana_chata.png", 276, "base"),
    ("tree_oak", "01_Swiat/PNG/08_Przyroda/01_Drzewo_lisciaste.png", 230, "feet"),
    ("tree_spruce", "01_Swiat/PNG/08_Przyroda/02_Swierki.png", 240, "feet"),
    ("rocks", "01_Swiat/PNG/08_Przyroda/04_Omszale_glazy.png", 96, "feet"),
    ("bush_berries", "01_Swiat/PNG/08_Przyroda/05_Podszyt_z_jagodami.png", 60, "feet"),
    ("fallen_log", "01_Swiat/PNG/08_Przyroda/06_Powalony_pien.png", 58, "feet"),
    ("sacred_oak", "01_Swiat/PNG/10_Miejsca/01_Swiety_dab.png", 300, "feet"),
    ("burial_mound", "01_Swiat/PNG/10_Miejsca/03_Kurhan.png", 210, "base"),
    # Places on the large maps, see LANDMARKS in tools/make_maps.py.
    ("idol", "01_Swiat/PNG/10_Miejsca/02_Drewniany_posag.png", 205, "base"),
    ("ruined_tower", "01_Swiat/PNG/10_Miejsca/05_Ruina_wiezy.png", 325, "base"),
    ("spring", "01_Swiat/PNG/10_Miejsca/06_Lesne_zrodelko.png", 285, "base"),
    ("manor", "01_Swiat/PNG/02_Grod/05_Dwor_w_palisadzie.png", 410, "base"),
    ("temple", "01_Swiat/PNG/02_Grod/06_Chram_z_posagami.png", 330, "base"),
    ("cottage", "01_Swiat/PNG/04_Zabudowania/03_Chata_mieszkalna.png", 300, "base"),
    ("stall", "01_Swiat/PNG/04_Zabudowania/04_Stoisko_kupieckie.png", 285, "base"),
    ("smithy", "01_Swiat/PNG/04_Zabudowania/05_Kuznia.png", 300, "base"),
    ("herbalist", "01_Swiat/PNG/04_Zabudowania/06_Chata_zielarki.png", 290, "base"),
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def resize(img: Image.Image, factor: float) -> Image.Image:
    if abs(factor - 1.0) < 1e-6:
        return img
    size = (max(1, round(img.width * factor)), max(1, round(img.height * factor)))
    return img.resize(size, Image.LANCZOS)


def import_world(src: Path, manifest: dict) -> None:
    for asset_id, rel, height, anchor in WORLD:
        path = src / rel
        img = Image.open(path).convert("RGBA")
        img = img.crop(img.getbbox())
        stored = min(1.0, (2 * height) / img.height)
        out_img = resize(img, stored)
        out_path = OUT / "world" / f"{asset_id}.png"
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_img.save(out_path, optimize=True)
        ay = out_img.height if anchor == "feet" else round(out_img.height * 0.93)
        manifest[asset_id] = {
            "path": f"res://assets/world/{asset_id}.png",
            "scale": round(height / out_img.height, 4),
            "anchor": [out_img.width // 2, ay],
            "frames": [1, 1],
            "source": rel,
            "source_sha256": sha256(path),
        }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", required=True, type=Path, help="unpacked SLAVA materials folder")
    args = parser.parse_args()
    manifest: dict = {}
    import_world(args.source, manifest)
    manifest_path = OUT / "manifest.json"
    existing = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {}
    existing.update(manifest)
    manifest_path.write_text(json.dumps(existing, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8")
    print(f"Imported {len(manifest)} assets into {OUT}")


if __name__ == "__main__":
    main()
