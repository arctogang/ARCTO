#!/usr/bin/env python3
"""Restore editable assets/*.json from the XZ files bundled with the app."""
from __future__ import annotations

import lzma
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
NAMES = (
    "articles.json",
    "lenin_articles.json",
    "golovin_articles.json",
    "rossia3_articles.json",
    "plato_articles.json",
    "dugin_4pt_articles.json",
    "nbf_articles.json",
    "bu3_articles.json",
)


def main() -> None:
    for name in NAMES:
        src = ASSETS / f"{name}.xz"
        dst = ASSETS / name
        if not src.exists():
            raise SystemExit(f"Missing packed asset: {src}")
        raw = lzma.decompress(src.read_bytes(), format=lzma.FORMAT_XZ)
        dst.write_bytes(raw)
        print(f"restored {name}: {len(raw)/1048576:.2f} MiB")


if __name__ == "__main__":
    main()
