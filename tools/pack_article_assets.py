#!/usr/bin/env python3
"""Pack editable article JSON files into the XZ assets shipped by the app.

Usage from the project root:
    python tools/pack_article_assets.py

Converters may keep producing assets/*.json. Run this script afterwards; the
Flutter app itself declares only *.json.xz in pubspec.yaml.
"""
from __future__ import annotations

import argparse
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
    parser = argparse.ArgumentParser()
    parser.add_argument(
        '--remove-json',
        action='store_true',
        help='delete editable *.json files after successful packing',
    )
    args = parser.parse_args()

    missing = [name for name in NAMES if not (ASSETS / name).exists()]
    if missing:
        raise SystemExit(
            "Missing editable JSON: " + ", ".join(missing) +
            "\nRun tools/unpack_article_assets.py first if needed."
        )

    total_raw = total_packed = 0
    for name in NAMES:
        src = ASSETS / name
        dst = ASSETS / f"{name}.xz"
        raw = src.read_bytes()
        packed = lzma.compress(
            raw,
            format=lzma.FORMAT_XZ,
            preset=6 | lzma.PRESET_EXTREME,
        )
        dst.write_bytes(packed)
        total_raw += len(raw)
        total_packed += len(packed)
        print(f"{name}: {len(raw)/1048576:.2f} -> {len(packed)/1048576:.2f} MiB")

    print(f"TOTAL: {total_raw/1048576:.2f} -> {total_packed/1048576:.2f} MiB")

    if args.remove_json:
        for name in NAMES:
            (ASSETS / name).unlink()
        print("Removed editable JSON files; APK assets remain in *.json.xz")


if __name__ == "__main__":
    main()
