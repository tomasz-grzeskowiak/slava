"""Make the version of the game that runs on a web page.

    python tools/export_web.py [--templates <folder>]     -> build/web/ (open it through a web server)
    python tools/export_web.py --serve 8060               also shows it at http://localhost:8060

It needs Godot 4.8 (in GODOT, or `godot` on the PATH) and the official export templates of the same
version: `web_nothreads_release.zip` from Godot_v4.8-stable_export_templates.tpz. They are looked for
in --templates and in Godot's own folder.

A page has to be downloaded before anybody can play, so this works on a copy of the project
(build/web-work) in which the painted pictures are packed as WebP with a small loss, the way photos
on web pages are. The version for the computer keeps every picture as it is. Pictures that hold
numbers instead of colours (brush, grain, the shapes of the interface) stay exact here too.

The version without threads is used on purpose: one with threads needs special headers from the web
server, which GitHub Pages and most simple hosts do not send.
"""

from __future__ import annotations

import argparse
import functools
import gzip
import http.server
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

from package import ROOT, version

WORK = ROOT / "build" / "web-work"
OUT = ROOT / "build" / "web"
PAGE = ROOT / "tools" / "web"
TEMPLATE = "web_nothreads_release.zip"
TAKEN = ["assets", "data", "scenes", "scripts", "translations", "project.godot"]
LEFT_OUT = {"debug"}  # scripts/debug makes pictures and films
QUALITY = {  # folder of pictures -> how much of them is kept, 1 = all that WebP can
    "assets/people": 0.88,
    "assets/world": 0.9,
    "assets/portraits": 0.9,
    "assets/heroes": 0.9,
    "assets/maps": 0.85,
}
AT_ONCE = {"cow", "brzoza", "wstazka"}  # the cows behind the first screen; the page fetches the others later
PART = 45_000_000  # GitHub warns above 50 MB in one file, so the game is cut into parts

PRESET = """[preset.0]

name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.json, *.bin, *.state"
exclude_filter=""
export_path=""

[preset.0.options]

custom_template/debug="{template}"
custom_template/release="{template}"
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
"""


def find_template(folder: Path | None) -> Path:
    home = Path(os.environ.get("APPDATA") or Path.home() / ".local" / "share")
    places = [folder] if folder else []
    places += [home / "Godot" / "export_templates" / "4.8.stable", home / "godot" / "export_templates" / "4.8.stable"]
    for place in places:
        if (place / TEMPLATE).exists():
            return (place / TEMPLATE).resolve()
    sys.exit(f"No {TEMPLATE} in: " + ", ".join(map(str, places)))


def copy_project() -> None:
    """Only what has changed since the last time, so that Godot does not import all of it again."""
    wanted: set[Path] = set()
    for name in TAKEN:
        source = ROOT / name
        for path in [source] if source.is_file() else sorted(source.rglob("*")):
            rel = path.relative_to(ROOT)
            if path.is_dir() or LEFT_OUT & set(rel.parts) or path.suffix == ".translation" or path in late_animals():
                continue
            wanted.add(rel)
            data = path.read_bytes()
            if path.suffix == ".import":
                data = lighter(rel.as_posix(), data.decode("utf-8")).encode("utf-8")
            target = WORK / rel
            if not target.exists() or target.read_bytes() != data:
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
    for name in TAKEN:
        for path in (WORK / name).rglob("*"):
            if path.is_file() and path.relative_to(WORK) not in wanted and path.suffix != ".translation":
                path.unlink()


def late_animals() -> list[Path]:
    return sorted(p for p in (ROOT / "assets" / "animals").glob("*.bin") if p.stem not in AT_ONCE)


def lighter(name: str, settings: str) -> str:
    """The import settings of a picture with a small loss, if it is a painting."""
    for folder, quality in QUALITY.items():
        if name.startswith(folder + "/") and "compress/mode=0" in settings:
            settings = settings.replace("compress/mode=0", "compress/mode=1")
            return re.sub(r"compress/lossy_quality=[\d.]+", f"compress/lossy_quality={quality}", settings)
    return settings


def godot(*args: str) -> None:
    program = os.environ.get("GODOT") or shutil.which("godot")
    if not program:
        sys.exit("Say where Godot is: set GODOT to the path of its program")
    done = subprocess.run([program, "--headless", "--path", str(WORK), *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    faults = [line for line in (done.stdout + done.stderr).splitlines() if re.search(r"SCRIPT ERROR|SHADER ERROR|Parse Error|export.*(fail|error)", line, re.I)]
    if done.returncode or faults:
        sys.exit("\n".join(faults or [done.stdout, done.stderr]))


def make_page() -> None:
    """The engine, the game in parts and the page that starts them."""
    made = WORK / "export"
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)
    shutil.copy(made / "index.js", OUT / "engine.js")
    engine = (made / "index.wasm").read_bytes()
    packed = gzip.compress(engine, 9, mtime=0)  # not every web server packs it by itself
    (OUT / "engine.wasm.gz").write_bytes(packed)
    for path in made.glob("index.audio*.js"):
        shutil.copy(path, OUT / path.name.replace("index.", "engine.", 1))
    pack = (made / "index.pck").read_bytes()
    parts = []
    for i in range(0, len(pack), PART):
        parts.append({"name": f"slava.{len(parts)}.bin", "size": len(pack[i:i + PART])})
        (OUT / parts[-1]["name"]).write_bytes(pack[i:i + PART])
    (OUT / "herd").mkdir()
    for path in late_animals():
        shutil.copy(path, OUT / "herd" / path.name)
    for name in ("page.css", "page.js", "village.jpg", "credits.txt"):
        shutil.copy(PAGE / name, OUT / name)
    shutil.copy(ROOT / "assets" / "ui" / "sign.png", OUT / "sign.png")
    shutil.copy(ROOT / "assets" / "fonts" / "BonaNova-Bold.ttf", OUT / "BonaNova-Bold.ttf")
    shutil.copy(ROOT / "assets" / "fonts" / "OFL.txt", OUT / "BonaNova-OFL.txt")
    herd = [{"name": path.name, "size": path.stat().st_size} for path in late_animals()]
    facts = {"version": version(), "parts": parts, "herd": herd, "engine": len(engine), "download": len(pack) + len(packed)}
    page = (PAGE / "index.html").read_text(encoding="utf-8").replace("/*FACTS*/", json.dumps(facts))
    (OUT / "index.html").write_text(page, encoding="utf-8", newline="\n")
    (OUT / ".nojekyll").touch()  # GitHub Pages must take the files as they are


def pack_page() -> Path:
    """One ZIP with the page at its root, the way hosts of web games want it."""
    out = ROOT / "build" / f"slava-{version()}-web.zip"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_STORED) as zf:  # everything large is packed already
        for path in sorted(p for p in OUT.rglob("*") if p.is_file()):
            zf.write(path, path.relative_to(OUT))
    return out


def serve(port: int) -> None:
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(OUT))
    print(f"http://localhost:{port}")
    http.server.ThreadingHTTPServer(("127.0.0.1", port), handler).serve_forever()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--templates", type=Path, help=f"folder with {TEMPLATE}")
    parser.add_argument("--serve", type=int, metavar="PORT", help="show the page on this computer afterwards")
    args = parser.parse_args()
    template = find_template(args.templates)
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build" / ".gdignore").touch()
    copy_project()
    (WORK / "export_presets.cfg").write_text(PRESET.format(template=template.as_posix()), encoding="utf-8")
    (WORK / "export").mkdir(exist_ok=True)
    (WORK / "export" / ".gdignore").touch()
    godot("--import")
    godot("--export-release", "Web", str(WORK / "export" / "index.html"))
    make_page()
    total = 0
    for path in sorted(p for p in OUT.rglob("*") if p.is_file()):
        total += path.stat().st_size
        print(f"{path.relative_to(OUT).as_posix():32} {path.stat().st_size / 1_000_000:7.2f} MB")
    print(f"{'together':32} {total / 1_000_000:7.2f} MB")
    print(f"Wrote {pack_page()}")
    if args.serve:
        serve(args.serve)


if __name__ == "__main__":
    main()
