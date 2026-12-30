#!/usr/bin/env python3
"""Скачивает из Wayback Machine HTML-копии двух сайтов для библиотеки НБФ:

* «Национал-большевистский фронт» — nbf.org.ru (+ зеркало nbf.rossia3.ru);
* «Черный фронт» — schwarz-front.ru (+ зеркало nb-info.ru).

Для каждого пути берётся последняя успешная HTML-копия (для «Черного фронта» —
до 2018 года: позже домен заняли спамеры). Одинаковые пути на домене и его
зеркале считаются одной страницей.

    python3 tools/nbf_mirror.py --project .

Результат: tools/nbf_mirror/*.html и tools/nbf_manifest.json.
Скрипт безопасно перезапускать: уже скачанные страницы пропускаются.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlparse

import requests

CDX_URL = 'https://web.archive.org/cdx/search/cdx'
USER_AGENT = 'Mozilla/5.0 (compatible; Arcto offline archive; +local preservation)'

GROUPS = {
    'nbf': {
        'hosts': ['nbf.org.ru', 'nbf.rossia3.ru'],
        'until': '20221231235959',
        'skip': re.compile(
            r'^/(calendar|search_form|login_form|users|editor|inc|cgi|\.well-known|'
            r'static|java|img|pic|images|app-ads)|/img/|1t\.gif|^/%20|^/nbf\.org\.ru'),
    },
    'sf': {
        'hosts': ['schwarz-front.ru', 'nb-info.ru'],
        'until': '20180201000000',
        'skip': re.compile(r'\.php|/anal/|%20|\.files/|^/forum|^/cgi'),
    },
}
IMAGE_EXT = re.compile(r'\.(jpe?g|gif|png|bmp|ico|css|js|xml|txt|pdf|zip|rar|mp3|swf)$', re.I)


def norm_path(original: str) -> str | None:
    parsed = urlparse(original)
    path = parsed.path or '/'
    if IMAGE_EXT.search(path):
        return None
    if parsed.query:
        q = parsed.query
        if not re.fullmatch(r'PHPSESSID=\w+', q):
            return None
    path = re.sub(r'/index\.html?$', '/', path)
    if len(path) > 1:
        path = path.rstrip('/')
    return path


def filename_for(key: str) -> str:
    digest = hashlib.sha1(key.encode('utf-8')).hexdigest()[:16]
    stem = re.sub(r'[^A-Za-z0-9._-]+', '_', key)[-60:]
    return f'{digest}_{stem}.html'


class Mirror:
    def __init__(self, project: Path, workers: int):
        self.project = project
        self.dir = project / 'tools' / 'nbf_mirror'
        self.dir.mkdir(parents=True, exist_ok=True)
        self.manifest_path = project / 'tools' / 'nbf_manifest.json'
        self.manifest: dict[str, dict] = {}
        if self.manifest_path.exists():
            self.manifest = json.loads(self.manifest_path.read_text(encoding='utf-8'))
        self.session = requests.Session()
        self.session.headers['User-Agent'] = USER_AGENT
        self.workers = workers
        self.lock = threading.Lock()

    def cdx(self, host: str, until: str) -> list[list[str]]:
        params = {
            'url': host, 'matchType': 'domain', 'to': until, 'output': 'json',
            'fl': 'timestamp,original', 'filter': ['statuscode:200', 'mimetype:text/html'],
        }
        for attempt in range(5):
            try:
                r = self.session.get(CDX_URL, params=params, timeout=(15, 240))
                r.raise_for_status()
                rows = r.json()
                return rows[1:] if rows else []
            except (requests.RequestException, ValueError) as e:
                print(f'CDX {host}: {e}; повтор', file=sys.stderr)
                time.sleep(10 * (attempt + 1))
        return []

    def plan(self) -> dict[str, tuple[str, str]]:
        """key -> (timestamp, original)."""
        best: dict[str, tuple[str, str]] = {}
        for group, cfg in GROUPS.items():
            for host in cfg['hosts']:
                rows = self.cdx(host, cfg['until'])
                print(f'CDX {host}: {len(rows)} записей', flush=True)
                for ts, original in rows:
                    path = norm_path(original)
                    if path is None or cfg['skip'].search(path):
                        continue
                    key = f'{group}:{path}'
                    if ts > best.get(key, ('',))[0]:
                        best[key] = (ts, original)
        return best

    def fetch(self, original: str, ts: str) -> bytes | None:
        url = f'https://web.archive.org/web/{ts}id_/{original}'
        for attempt in range(5):
            try:
                r = self.session.get(url, timeout=(15, 90))
                if r.status_code == 200 and r.content:
                    return r.content
                if r.status_code in (404, 410, 403):
                    return None
                if r.status_code == 429:
                    time.sleep(30)
            except requests.RequestException:
                pass
            time.sleep(3 * (attempt + 1))
        return None

    def run(self) -> None:
        plan = self.plan()
        todo = [(k, v) for k, v in sorted(plan.items())
                if not (k in self.manifest and (self.dir / self.manifest[k]['file']).exists())]
        print(f'Всего страниц {len(plan)}, к скачиванию {len(todo)}', flush=True)
        done = [0]

        def work(item):
            key, (ts, original) = item
            body = self.fetch(original, ts)
            with self.lock:
                done[0] += 1
                if body is None:
                    print(f'[{done[0]}/{len(todo)}] нет копии {original}', file=sys.stderr, flush=True)
                    return
                name = filename_for(key)
                (self.dir / name).write_bytes(body)
                self.manifest[key] = {'file': name, 'timestamp': ts, 'url': original}
                if done[0] % 25 == 0:
                    print(f'[{done[0]}/{len(todo)}] {original}', flush=True)
                    self.save()

        with ThreadPoolExecutor(self.workers) as pool:
            list(pool.map(work, todo))
        self.save()
        print(f'Готово: в манифесте {len(self.manifest)} страниц')

    def save(self) -> None:
        self.manifest_path.write_text(
            json.dumps(self.manifest, ensure_ascii=False, indent=1, sort_keys=True), encoding='utf-8')


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--project', default='.')
    ap.add_argument('--workers', type=int, default=4)
    args = ap.parse_args()
    Mirror(Path(args.project).resolve(), args.workers).run()


if __name__ == '__main__':
    main()
