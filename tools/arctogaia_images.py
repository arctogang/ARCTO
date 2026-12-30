#!/usr/bin/env python3
"""Скачивает картинки статей arctogaia.org.ru в assets/images/articles/.

Часть картинок живёт только на умерших arcto.ru и evrazia.org, поэтому
для каждой пробуются: исходный адрес, тот же путь на arctogaia.org.ru и
веб-архив. Результат кладётся в tools/arctogaia_images.json — карта
«адрес картинки → путь ассета (или null, если картинка потеряна)»,
которой затем пользуется arctogaia_converter.py.

Запуск:
    python3 tools/arctogaia_images.py <путь-к-зеркалу> <корень-проекта>
"""

import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import urljoin, urlparse

import requests

BASE_URL = 'https://arctogaia.org.ru/'
ASSET_IMAGE_DIR = 'assets/images/articles'
CACHE = 'tools/arctogaia_images.json'
IMAGE_EXTS = {'.gif', '.jpg', '.jpeg', '.png', '.webp'}
WORKERS = 12

CHROME_NAMES = re.compile(
    r'^(dot|print|pixel|spacer|1x1trans|mp3|rss|mail|logo|hat|menu|'
    r'ugolok\d*|white\d*|bg_.*|banner.*|line\d*)\.(gif|jpg|jpeg|png)$', re.I)

SRC_RE = re.compile(r'<img[^>]+src="([^"]+)"', re.I)


def asset_for(url: str) -> str:
    parsed = urlparse(url)
    name = re.sub(r'[^A-Za-z0-9._-]', '_', f'{parsed.netloc}{parsed.path}')
    return f'{ASSET_IMAGE_DIR}/{name}'


def collect(mirror: str) -> set[str]:
    urls = set()
    for name in os.listdir(mirror):
        if not name.endswith('.html'):
            continue
        page = f'{BASE_URL}article/{name[:-5]}/'
        with open(os.path.join(mirror, name), encoding='utf-8',
                  errors='replace') as handle:
            html = handle.read()
        for src in SRC_RE.findall(html):
            url = urljoin(page, src.strip())
            base = os.path.basename(urlparse(url).path)
            ext = os.path.splitext(base)[1].lower()
            if ext in IMAGE_EXTS and not CHROME_NAMES.match(base):
                urls.add(url)
    return urls


class Downloader:
    def __init__(self, project: str):
        self.project = project
        os.makedirs(os.path.join(project, ASSET_IMAGE_DIR), exist_ok=True)
        self.session = requests.Session()
        self.session.headers['User-Agent'] = 'Mozilla/5.0 (offline reader)'

    def get(self, url: str) -> bytes | None:
        try:
            response = self.session.get(url, timeout=(8, 25))
        except requests.RequestException:
            return None
        kind = response.headers.get('content-type', '')
        if response.status_code != 200 or not kind.startswith('image/'):
            return None
        body = response.content
        return body if len(body) >= 200 else None

    def fetch(self, url: str) -> tuple[str, str | None]:
        asset = asset_for(url)
        target = os.path.join(self.project, asset)
        if os.path.exists(target):
            return url, asset

        parsed = urlparse(url)
        variants = [url]
        if parsed.netloc != 'arctogaia.org.ru':
            variants.append(f'https://arctogaia.org.ru{parsed.path}')
        variants.append(f'https://web.archive.org/web/2016id_/{url}')

        for variant in variants:
            blob = self.get(variant)
            if blob:
                with open(target, 'wb') as handle:
                    handle.write(blob)
                return url, asset
        return url, None


def main() -> None:
    mirror, project = sys.argv[1], sys.argv[2]
    cache_path = os.path.join(project, CACHE)
    cache: dict[str, str | None] = {}
    if os.path.exists(cache_path):
        with open(cache_path, encoding='utf-8') as handle:
            cache = json.load(handle)

    urls = sorted(collect(mirror) - set(cache))
    print(f'картинок к загрузке: {len(urls)}', flush=True)

    downloader = Downloader(project)
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        for done, (url, asset) in enumerate(
                pool.map(downloader.fetch, urls), 1):
            cache[url] = asset
            if done % 25 == 0:
                print(f'{done}/{len(urls)}', flush=True)

    with open(cache_path, 'w', encoding='utf-8') as handle:
        json.dump(cache, handle, ensure_ascii=False, indent=1, sort_keys=True)
    found = sum(1 for value in cache.values() if value)
    print(f'скачано {found} из {len(cache)}')


if __name__ == '__main__':
    main()
