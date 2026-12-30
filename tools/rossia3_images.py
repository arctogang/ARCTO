#!/usr/bin/env python3
"""Скачивает изображения из тел статей rossia3.ru через Wayback Machine.

Сканирует локальное зеркало, собирает только <img> внутри div.text_full,
скачивает доступные архивные изображения и пишет карту URL -> asset path.

Запуск:
    python3 tools/rossia3_images.py --project .
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urljoin, urlparse

import requests
from bs4 import BeautifulSoup

DEFAULT_SNAPSHOT = '20200712051617'
ASSET_DIR = 'assets/images/rossia3'
CACHE = 'tools/rossia3_images.json'
MANIFEST = 'tools/rossia3_manifest.json'
MIRROR_DIR = 'tools/rossia3_mirror'
WORKERS = 6
IMAGE_EXTS = {'.jpg', '.jpeg', '.png', '.gif', '.webp'}
USER_AGENT = 'Mozilla/5.0 (compatible; Arcto offline archive; +local preservation)'


def clean_url(url: str) -> str:
    parsed = urlparse(url)
    host = (parsed.hostname or '').lower()
    if host in {'rossia3.ru', 'www.rossia3.ru'}:
        scheme = 'http'
        netloc = 'rossia3.ru'
        return parsed._replace(scheme=scheme, netloc=netloc, fragment='').geturl()
    return parsed._replace(fragment='').geturl()


def asset_for(url: str) -> str:
    parsed = urlparse(url)
    base = os.path.basename(parsed.path) or 'image.jpg'
    base = re.sub(r'[^A-Za-z0-9._-]+', '_', base)
    ext = Path(base).suffix.lower()
    if ext not in IMAGE_EXTS:
        base += '.jpg'
    digest = hashlib.sha1(url.encode('utf-8')).hexdigest()[:12]
    return f'{ASSET_DIR}/{digest}_{base}'


def looks_like_image(blob: bytes) -> bool:
    return (
        blob.startswith(b'\xff\xd8\xff') or
        blob.startswith(b'\x89PNG\r\n\x1a\n') or
        blob.startswith((b'GIF87a', b'GIF89a')) or
        (len(blob) > 12 and blob.startswith(b'RIFF') and blob[8:12] == b'WEBP')
    )


def collect(project: Path) -> set[str]:
    manifest_path = project / MANIFEST
    manifest = json.loads(manifest_path.read_text(encoding='utf-8'))
    urls: set[str] = set()
    for page_url, meta in manifest.items():
        path = project / MIRROR_DIR / meta['file']
        if not path.exists():
            continue
        html = path.read_bytes().decode('cp1251', errors='ignore')
        soup = BeautifulSoup(html, 'html.parser')
        body = soup.find('div', class_='text_full')
        if body is None:
            continue
        for img in body.find_all('img', src=True):
            src = img.get('src', '').strip()
            if not src or src.startswith(('data:', 'javascript:')):
                continue
            url = clean_url(urljoin(page_url, src))
            ext = Path(urlparse(url).path).suffix.lower()
            if ext in IMAGE_EXTS:
                urls.add(url)
    return urls


class Downloader:
    def __init__(self, project: Path, snapshot: str):
        self.project = project
        self.snapshot = snapshot
        (project / ASSET_DIR).mkdir(parents=True, exist_ok=True)

    def get(self, url: str) -> bytes | None:
        session = requests.Session()
        session.headers['User-Agent'] = USER_AGENT
        variants = [
            f'https://web.archive.org/web/{self.snapshot}id_/{url}',
        ]
        if ':80/' not in url:
            parsed = urlparse(url)
            if parsed.hostname == 'rossia3.ru':
                with_port = parsed._replace(netloc='rossia3.ru:80').geturl()
                variants.append(f'https://web.archive.org/web/{self.snapshot}id_/{with_port}')
        for variant in variants:
            for attempt in range(3):
                try:
                    response = session.get(variant, timeout=(10, 35), allow_redirects=True)
                except requests.RequestException:
                    response = None
                if response is not None and response.status_code == 200:
                    blob = response.content
                    ctype = response.headers.get('content-type', '').lower()
                    if len(blob) >= 200 and (ctype.startswith('image/') or looks_like_image(blob)):
                        return blob
                time.sleep(0.8 * (attempt + 1))
        return None

    def fetch(self, url: str) -> tuple[str, str | None]:
        asset = asset_for(url)
        target = self.project / asset
        if target.exists() and target.stat().st_size >= 200:
            return url, asset
        blob = self.get(url)
        if blob is None:
            return url, None
        target.write_bytes(blob)
        return url, asset


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', default='.')
    parser.add_argument('--snapshot', default=DEFAULT_SNAPSHOT)
    parser.add_argument('--workers', type=int, default=WORKERS)
    args = parser.parse_args()
    project = Path(args.project).resolve()

    cache_path = project / CACHE
    cache: dict[str, str | None] = {}
    if cache_path.exists():
        try:
            cache = json.loads(cache_path.read_text(encoding='utf-8'))
        except json.JSONDecodeError:
            pass

    urls = sorted(collect(project))
    pending = [url for url in urls if not cache.get(url) or not (project / cache[url]).exists()]
    print(f'Картинок в статьях: {len(urls)}; к загрузке: {len(pending)}', flush=True)

    downloader = Downloader(project, args.snapshot)
    with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        for pos, (url, asset) in enumerate(pool.map(downloader.fetch, pending), 1):
            cache[url] = asset
            if pos % 20 == 0:
                cache_path.write_text(json.dumps(cache, ensure_ascii=False, indent=1, sort_keys=True), encoding='utf-8')
                print(f'{pos}/{len(pending)}', flush=True)

    cache_path.write_text(json.dumps(cache, ensure_ascii=False, indent=1, sort_keys=True), encoding='utf-8')
    found = sum(1 for value in cache.values() if value and (project / value).exists())
    print(f'Готово. Локально доступно изображений: {found}/{len(urls)}')


if __name__ == '__main__':
    main()
