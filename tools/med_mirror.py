#!/usr/bin/env python3
"""Скачивает из Wayback Machine статьи med.org.ru / evrazia.org (/article/N).

Список берётся из CDX-выгрузок (tools/med_cdx.txt, tools/evr_cdx.txt:
original status mime length timestamp). Для каждого номера статьи качается
одна копия; уже скачанные пропускаются, скрипт можно перезапускать.

    python3 tools/med_mirror.py
"""

from __future__ import annotations

import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'med_mirror'
CDX_FILES = ['med_cdx.txt', 'evr_cdx.txt']
DELAY = 14.0
UA = 'Mozilla/5.0 (compatible; Arcto offline archive)'


def targets() -> dict[int, tuple[str, str]]:
    found: dict[int, tuple[str, str]] = {}
    for name in CDX_FILES:
        path = ROOT / name
        if not path.exists():
            continue
        for line in path.read_text().splitlines():
            parts = line.split()
            if len(parts) < 5 or parts[1] != '200' or 'html' not in parts[2]:
                continue
            m = re.search(r'/article/(\d+)/?$', parts[0])
            if m and int(m.group(1)) not in found:
                found[int(m.group(1))] = (parts[0], parts[4])
    return found


def fetch(item: tuple[int, tuple[str, str]]) -> str:
    aid, (url, ts) = item
    out = OUT / f'{aid}.html'
    if out.exists() and out.stat().st_size > 2000:
        return 'skip'
    for attempt in range(6):
        try:
            r = requests.get(f'http://web.archive.org/web/{ts}id_/{url}',
                             headers={'User-Agent': UA}, timeout=60)
            if r.status_code == 200 and len(r.content) > 2000:
                out.write_bytes(r.content)
                time.sleep(DELAY)
                return 'ok'
            if r.status_code == 429:
                time.sleep(120)
                continue
            if r.status_code == 404:
                return 'missing'
        except requests.ConnectionError:
            # Wayback временно отказывает в соединении при частых запросах.
            time.sleep(300)
            continue
        except requests.RequestException:
            pass
        time.sleep(5 * (attempt + 1))
    return 'fail'


def main() -> None:
    OUT.mkdir(exist_ok=True)
    items = sorted(targets().items())
    stats: dict[str, int] = {}
    with ThreadPoolExecutor(int(sys.argv[1]) if len(sys.argv) > 1 else 4) as pool:
        for i, res in enumerate(pool.map(fetch, items), 1):
            stats[res] = stats.get(res, 0) + 1
            if i % 200 == 0:
                print(i, len(items), stats, flush=True)
    print('done', len(items), stats, flush=True)


if __name__ == '__main__':
    main()
