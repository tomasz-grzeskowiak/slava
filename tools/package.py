"""Pack the Godot project into a ZIP that opens in Godot 4.8.

Leaves out the editor cache (.godot/), build output and generated files that
Godot recreates on import. Usage:
    python tools/package.py            -> build/slava-<version>-project.zip
"""

from __future__ import annotations

import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".godot", "build", "export", ".git", "__pycache__"}
SKIP_SUFFIXES = {".translation", ".tmp"}


def version() -> str:
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    match = re.search(r'config/version="([^"]+)"', text)
    return match.group(1) if match else "dev"


def main() -> None:
    out = ROOT / "build" / f"slava-{version()}-project.zip"
    out.parent.mkdir(exist_ok=True)
    (out.parent / ".gdignore").touch()  # Godot must not look for scripts here
    count = 0
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
        for path in sorted(ROOT.rglob("*")):
            rel = path.relative_to(ROOT)
            if path.is_dir() or SKIP_DIRS & set(rel.parts) or path.suffix in SKIP_SUFFIXES:
                continue
            zf.write(path, Path("slava") / rel)
            count += 1
    print(f"Wrote {out} ({count} files, {out.stat().st_size / 1_000_000:.1f} MB)")


if __name__ == "__main__":
    main()
