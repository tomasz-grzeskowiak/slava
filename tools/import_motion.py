"""Import people from the SLAVA motion library ("Biblioteka ruchu ludzi 1.0").

The library stores no finished frames. Every person is a paper doll: about 21
pictures (head, chest, sleeves, boots, tool...) that are placed anew for each
frame. All people share the same poses, so one set of poses serves everyone.

This script takes the unpacked "Godot" folder of the library and writes a smaller
copy for the game:

    assets/people/people.png    all pictures in one atlas, trimmed
    assets/people/people.json   clips, events, outfits, faces, atlas rectangles
    assets/people/motion.bin    where each picture goes in each frame

Only the clips listed below are copied; to add more, extend CLIPS and run the script again.
The clothes, colours, hats and builds of the trades come from clothes.py, the heads from
heads.py. The game gives each person their own face and keeps it when the person changes trade.

Some people carry things the library cannot show: an axe in each hand, a sword without a
shield, a great sword, a javelin, herbs, a bucket, a musical instrument. Those poses come from tools/extra_gear.cjs, which runs the
library's own motion code (Node.js needed).

Usage:
    python tools/import_motion.py --source "<path>/SLAVA-Ruch/Godot" --heads "<path>/SLAVA-Wlosy-i-Twarze"
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import math
import struct
import subprocess
import tempfile
from compression import zstd
from itertools import permutations
from pathlib import Path

import numpy as np
from PIL import Image

import clothes
import heads
import ink

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "people"

CLIPS = [
    "Idle", "Idle_Look", "Idle_Relax", "Walk", "Run", "Combat_Idle", "Hit", "Death", "Victory",
    "Attack_Slash", "Attack_Diagonal", "Attack_Overhead", "Attack_Bow",
    "Work_Axe", "Work_Hammer", "Work_Chisel", "Trap_Place", "Companion_Call", "Falcon_Release",
    "Attack_Thrust", "Attack_Throw", "Shield_Bash", "Block", "Whistle",
    "Heal", "Cast_Staff",
]
# The library paints the light of a spell as part of the person. The game draws its own.
GLOWS = {"sun", "heal", "water", "spark"}
# Weapons whose poses are made by extra_gear.cjs, and the library's own weapon that stands in
# for them in clips which the script does not make.
EXTRA_GEAR = {"axes": "axe", "blade": "axe", "greatsword": "heavy", "javelin": "spear", "herbs": "sickle", "bucket": "purse", "gesle": "empty"}
# Layers that belong to a face and move with it to another outfit.
FACE_LAYERS = {"@head": "front", "@rear": "rear"}
# The library draws the leg behind darker, as a layer of its own. When the legs
# cross, the same leg changes its layer, so both count as one part of the body.
SAME_PART = {"farleg": "trousers", "farwraps": "wraps", "bootBack": "boot"}

# Pictures in the library are about three times larger than they are drawn on the
# map, so half of that is enough. Portraits show head and shoulders close up, so
# the layers seen there keep their full size.
ATLAS_SCALE = 0.5
DENSITY = 3.0 / 0.65  # pixels of the pack for one pixel of the map, see PersonView.FIGURE_SCALE
SINGLES = ["arrow", "throw", "trap", "falcon"]
PORTRAIT_LAYERS = {"@chest", "@upper", "@acc", "gesle"}
ATLAS_WIDTH = 4096
PADDING = 10        # empty border around each picture, so mipmaps do not mix neighbours

RECORD_HEAD = 17    # part count (1 byte) + four sockets (4 x 2 x int16)
RECORD_PART = 14    # key, x, y, w, h, angle (6 x int16) + alpha, effect flag (2 bytes)
NO_PARTNER = 255
MAGIC = b"SLVM"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def bleed(rgba: np.ndarray, steps: int) -> np.ndarray:
    """Spread edge colours into transparent pixels, so filtering has no dark fringe. The
    outermost pixels of the picture have to be transparent."""
    height, width = rgba.shape[:2]
    colour = rgba[..., :3].reshape(-1, 3).astype(np.float32)
    known = (rgba[..., 3] > 0).ravel()
    around = np.array([dy * width + dx for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx])
    inner = np.zeros((height, width), bool)
    inner[1:-1, 1:-1] = True
    inner = inner.ravel()
    fresh = np.flatnonzero(known)
    for _ in range(steps):
        rim = np.unique((fresh[:, None] + around).ravel()) if len(fresh) < known.size // 8 else np.flatnonzero(
            np.logical_or.reduce([np.roll(known, step) for step in around]))
        rim = rim[~known[rim] & inner[rim]]
        near = rim[:, None] + around
        weight = known[near].astype(np.float32)
        colour[rim] = (colour[near] * weight[..., None]).sum(1) / weight.sum(1)[:, None]
        known[rim] = True
        fresh = rim
    out = rgba.copy()
    out[..., :3] = colour.reshape(height, width, 3).round()
    return out


def partners(now: bytes, then: bytes, part_of: list[str]) -> bytes:
    """For each picture of a frame: which picture of the next frame is the same part of
    the body. The game uses this to draw smooth steps between frames."""

    def parts(record: bytes) -> dict[str, list[tuple]]:
        groups: dict[str, list[tuple]] = {}
        for i in range(record[0]):
            key, x, y, w, h, angle = struct.unpack_from("<6h", record, RECORD_HEAD + i * RECORD_PART)
            groups.setdefault(part_of[key], []).append((i, x / 16, y / 16, w, h / 16, angle / 4096))
        return groups

    def distance(p: tuple, q: tuple) -> float:
        turn = abs((p[5] - q[5] + math.pi) % (2 * math.pi) - math.pi)
        mirrored = 1000.0 if (p[3] < 0) != (q[3] < 0) else 0.0
        return math.hypot(p[1] - q[1], p[2] - q[2]) + 12.0 * turn + abs(p[4] - q[4]) + mirrored

    out = bytearray([NO_PARTNER] * now[0])
    later = parts(then)
    for name, mine in parts(now).items():
        theirs = later.get(name, [])
        few, many = (mine, theirs) if len(mine) <= len(theirs) else (theirs, mine)
        if not few or len(many) > 5:
            continue
        best = min(permutations(many, len(few)), key=lambda order: sum(map(distance, few, order)))
        for a, b in zip(few, best):
            p, q = (a, b) if few is mine else (b, a)
            if distance(p, q) < 1000.0:
                out[p[0]] = q[0]
    return bytes(out)


def pack(images: list[Image.Image]) -> tuple[Image.Image, list[list[int]]]:
    """Put the pictures on shelves in one atlas. Returns the atlas and [x, y, w, h] of each."""
    order = sorted(range(len(images)), key=lambda i: (-images[i].height, -images[i].width))
    rects: list[list[int]] = [[] for _ in images]
    x = y = shelf = 0
    for i in order:
        w, h = images[i].width + 2 * PADDING, images[i].height + 2 * PADDING
        if x + w > ATLAS_WIDTH:
            x, y, shelf = 0, y + shelf, 0
        rects[i] = [x + PADDING, y + PADDING, images[i].width, images[i].height]
        x += w
        shelf = max(shelf, h)
    height = -(-(y + shelf) // 4) * 4
    atlas = Image.new("RGBA", (ATLAS_WIDTH, height))
    for image, rect in zip(images, rects):
        atlas.paste(image, (rect[0], rect[1]))
    return Image.fromarray(bleed(np.asarray(atlas), PADDING), "RGBA"), rects


CROOK_MARGIN = 60


def crook(staff: Image.Image) -> Image.Image:
    """A shepherd's crook made of the library's wizard staff: the same wood without the amber,
    bent into a hook at the top. The picture grows by CROOK_MARGIN on both sides."""
    wood = np.pad(np.asarray(staff).astype(np.float32), ((0, 0), (CROOK_MARGIN, CROOK_MARGIN), (0, 0)))
    h, w = wood.shape[:2]
    solid = wood[..., 3] > 128
    plain = slice(int(h * 0.40), int(h * 0.96))  # the straight part of the shaft
    left = np.median([np.nonzero(row)[0].min() for row in solid[plain]])
    right = np.median([np.nonzero(row)[0].max() + 1 for row in solid[plain]])
    middle, half = (left + right) / 2, (right - left) / 2
    radius = half * 1.75
    top = half + radius + 2
    out = np.zeros_like(wood)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
    # Around the middle of the hook: `along` runs down the shaft and round the bend.
    cx = middle - radius
    angle = np.arctan2(top - ys, xs - cx)
    bend = ys < top
    tail = (ys >= top) & (xs < cx) & (np.arctan2(ys - top, cx - xs) < 0.7)
    across = np.where(bend | tail, np.hypot(xs - cx, ys - top) - radius, xs - middle)
    along = np.where(bend, -angle * radius, np.where(tail, -(np.pi + np.arctan2(ys - top, cx - xs)) * radius, ys - top))
    inside = (np.abs(across) <= half) & ((ys < top) | tail | (xs > cx))
    span = plain.stop - plain.start
    fold = np.abs((along + 2 * span) % (2 * span) - span)  # the wood repeats, there and back
    straight = inside & (ys >= h * 0.40) & ~tail
    row = np.where(straight, ys - 0.5, plain.start + np.minimum(fold, span - 1)).astype(int)
    column = np.clip(middle + across, 0, w - 1).astype(int)
    out[inside] = wood[row, column][inside]
    return Image.fromarray(out.round().astype(np.uint8), "RGBA")


def extra_gear(library_src: Path) -> dict:
    """Poses with other weapons: weapon -> clip -> source clip and one record per frame."""
    with tempfile.TemporaryDirectory() as folder:
        out = Path(folder) / "poses.json"
        subprocess.run(["node", str(ROOT / "tools" / "extra_gear.cjs"), str(library_src), str(out)], check=True)
        data = json.loads(out.read_text(encoding="utf-8"))
    for clips in data["gears"].values():
        for clip in clips.values():
            clip["records"] = [base64.b64decode(r) for r in clip["records"]]
    return data


def make_poses(source: Path, library: dict, gears: list[str]) -> tuple[bytes, dict, list[str], list[str]]:
    """The frames of all clips for people with these tools: motion.bin, the clips, the names of
    the layers and the body part of each layer."""
    motions = (source / "motions.bin").read_bytes()
    clips = {c["id"]: c for c in library["clips"]}
    old_keys: list[str] = library["keys"]
    extra = extra_gear(source.parent / "src")
    assert extra["keys"][:len(old_keys)] == old_keys, "the library's source and its data have different layers"
    old_keys = extra["keys"]  # and the instrument
    new_clips = {name: clip["source"] for made in extra["gears"].values() for name, clip in made.items() if name not in clips}

    def pose_set(name: str, gear: str) -> str | None:
        """Which set of poses a person with this tool uses in a clip."""
        if name in extra["gears"].get(gear, {}):
            return gear
        if name not in library["lookup"]:
            return None
        return library["lookup"][name][EXTRA_GEAR.get(gear, gear)]

    def pose_records(name: str, variant: str) -> list[bytes]:
        if variant in EXTRA_GEAR:
            return extra["gears"][variant][name]["records"]
        return [motions[at:at + RECORD_HEAD + motions[at] * RECORD_PART] for at in library["offsets"][name][variant]]

    def without_glow(record: bytes) -> bytearray:
        parts = [record[at:at + RECORD_PART] for at in range(RECORD_HEAD, RECORD_HEAD + record[0] * RECORD_PART, RECORD_PART)]
        parts = [part for part in parts if old_keys[struct.unpack_from("<h", part)[0]] not in GLOWS]
        return bytearray([len(parts)]) + record[1:RECORD_HEAD] + b"".join(parts)

    # Poses: copy the needed frames, number the used layers from zero.
    keys: list[str] = []
    part_of: list[str] = []
    key_index: dict[int, int] = {}
    records = bytearray()
    known: dict[bytes, int] = {}
    table: list[int] = []
    out_clips: dict[str, dict] = {}
    for name in CLIPS + list(new_clips):
        clip = clips[new_clips.get(name, name)]
        sets = {g: pose_set(name, g) for g in gears if pose_set(name, g)}
        first: dict[str, int] = {}
        for variant in sorted(set(sets.values())):
            first[variant] = len(table)
            frames: list[bytes] = []
            for record in map(without_glow, pose_records(name, variant)):
                for i in range(record[0]):
                    where = RECORD_HEAD + i * RECORD_PART
                    old = struct.unpack_from("<h", record, where)[0]
                    if old not in key_index:
                        key_index[old] = len(keys)
                        keys.append(old_keys[old])
                        part_of.append(SAME_PART.get(old_keys[old], old_keys[old]))
                    struct.pack_into("<h", record, where, key_index[old])
                frames.append(bytes(record))
            count = clip["frames"]
            for i, frame in enumerate(frames):
                last = i % count == count - 1
                following = frames[i + 1 - count if last else i + 1] if clip["loop"] or not last else frame
                blob = frame + partners(frame, following, part_of)
                if blob not in known:
                    known[blob] = len(records)
                    records += blob
                table.append(known[blob])
        events: dict[str, list[int]] = {}
        for event in clip["events"]:
            events.setdefault(event["key"], []).append(event["frame"])
        out_clips[name] = {
            "frames": clip["frames"], "fps": clip["fps"], "loop": clip["loop"],
            "travel": clip.get("distance", 0), "events": events,
            "poses": {g: first[variant] for g, variant in sets.items()},
        }
    base = len(MAGIC) + 4 + 4 * len(table)
    binary = MAGIC + struct.pack("<I", len(table)) + struct.pack(f"<{len(table)}I", *(base + t for t in table)) + records
    print(f"{len(out_clips)} clips, {len(table)} frames ({len(known)} different)")
    return binary, out_clips, keys, part_of


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", required=True, type=Path, help='the "Godot" folder of the motion library')
    parser.add_argument("--heads", required=True, type=Path, help="the pack of faces, hair and beards")
    parser.add_argument("--looks", action="store_true", help="only faces, clothes and hats: keeps the poses made before")
    args = parser.parse_args()
    source: Path = args.source

    library = json.loads((source / "library.json").read_text(encoding="utf-8"))
    pictures = Image.open(source / "parts.png").convert("RGBA")
    gears = sorted({outfit.gear for outfit in clothes.OUTFITS.values()})
    if args.looks:
        made = json.loads((OUT / "people.json").read_text(encoding="utf-8"))
        out_clips, keys, parts = made["clips"], made["keys"], made["parts"]
        assert set(out_clips["Idle"]["poses"]) == set(gears), "there are new tools: run without --looks"
    else:
        binary, out_clips, keys, part_of = make_poses(source, library, gears)
        parts = [keys.index(name) for name in part_of]
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / "motion.bin").write_bytes(struct.pack("<I", len(binary)) + zstd.compress(binary, level=19))

    # Pictures: only those that some outfit shows. The transparent margin is cut off; the box
    # says which part of the layer's full rectangle is left (-0.5 .. 0.5).
    images: list[Image.Image] = []
    boxes: list[list[float]] = []
    picture_of: dict[tuple, int] = {}
    part_rects = json.loads((source.parent / "src" / "parts.json").read_text(encoding="utf-8"))["rects"]
    wardrobe = clothes.Wardrobe(pictures, part_rects, args.heads)

    def add(full: Image.Image, frame: tuple[int, int], margin: int = 0, scale: float = 1.0) -> int:
        left, top, right, bottom = full.getbbox()
        w, h = frame
        size = (max(1, round((right - left) * scale)), max(1, round((bottom - top) * scale)))
        density = DENSITY * scale
        images.append(ink.part(full.crop((left, top, right, bottom)).resize(size, Image.LANCZOS), density))
        by = ink.margin(density) / scale  # the drawing is larger on every side
        boxes.append([round(v, 5) for v in ((left - by - margin) / w - 0.5, (top - by) / h - 0.5, (right - left + 2 * by) / w, (bottom - top + 2 * by) / h)])
        return len(images) - 1

    def picture(layer: str, recipe: object, hooked: bool = False) -> int:
        """Number of the picture of a part, or -1."""
        if recipe is None:
            return -1
        name, full = wardrobe.picture(recipe)
        if (name, hooked) not in picture_of:
            frame = full.size
            picture_of[name, hooked] = add(crook(full) if hooked else full, frame, CROOK_MARGIN if hooked else 0,
                                           1.0 if layer in PORTRAIT_LAYERS else ATLAS_SCALE)
        return picture_of[name, hooked]

    out_actors: dict[str, dict] = {}
    for actor, outfit in clothes.OUTFITS.items():
        layers = outfit.layers()
        out_actors[actor] = {
            "gear": outfit.gear, "gender": "f" if actor.endswith("_k") else "m", "build": outfit.build, "bare": outfit.arm == "arm",
            "skin": [-1 if k[0] == "@" and k not in layers else
                     picture(k, layers.get(k, k), k == "staff" and outfit.gear == "crook") for k in keys]}
        if outfit.hat:
            out_actors[actor]["hat"] = outfit.hat
    out_hats = {name: {"covers": hat["covers"], "@head": add(hat["front"], heads.FRAME), "@rear": add(hat["rear"], heads.FRAME)}
                for name, hat in wardrobe.hats().items()}
    out_faces: dict[str, dict] = {}
    for head in heads.compose(args.heads):
        # Long hair and beards reach below the rectangle that a pose has for the head.
        out_faces[head["id"]] = {
            "name": head["name"], "gender": head["gender"],
            "layers": {layer: add(head[side], heads.FRAME) for layer, side in FACE_LAYERS.items()},
            "under": {layer: add(head["under_" + side], heads.FRAME) for layer, side in FACE_LAYERS.items()}}
        assert head.get("hat") is None or head["hat"] in out_hats, head["hat"]
        out_faces[head["id"]].update({k: head[k] for k in ("hat", "bulk", "height") if k in head})
    # Things that also appear without a person are kept once more as ordinary drawings.
    singles = {}
    for name in SINGLES:
        full = wardrobe.picture(name)[1]
        small = full.crop(full.getbbox())
        small = small.resize((round(small.width * ATLAS_SCALE), round(small.height * ATLAS_SCALE)), Image.LANCZOS)
        singles[name] = len(images)
        images.append(ink.draw(small, DENSITY * ATLAS_SCALE))
    atlas, rects = pack(images)

    atlas.save(OUT / "people.png", compress_level=7)
    data = {
        "about": "Generated by tools/import_motion.py from the SLAVA motion library. Do not edit by hand.",
        "source_version": library["version"],
        "heads_sha256": {f: sha256(args.heads / f) for f in ("Katalog.json", "Portrety/Ustawienia.json")},
        "source_sha256": {f: sha256(source / f) for f in ("library.json", "motions.bin", "parts.png", "../src/motion.js", "../src/render.js", "../src/parts.json")},
        "directions": library["directions"],
        "clips": out_clips,
        "keys": keys,
        "parts": parts,
        "rects": rects,
        "singles": singles,
        "boxes": boxes,
        "actors": out_actors,
        "hats": out_hats,
        "hat_line": round(heads.HAT_LINE / heads.FRAME[1] - 0.5, 5),
        "faces": out_faces,
    }
    (OUT / "people.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    for f in ("people.png", "people.json", "motion.bin"):
        print(f"{f:12} {(OUT / f).stat().st_size / 1_000_000:6.2f} MB")
    print(f"{len(out_actors)} outfits, {len(out_hats)} hats, {len(out_faces)} faces, {len(images)} pictures, atlas {atlas.width} x {atlas.height}")


if __name__ == "__main__":
    main()
