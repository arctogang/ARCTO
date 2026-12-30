#!/usr/bin/env python3
"""Скачивает HTML-копию rossia3.ru из Wayback Machine с возможностью докачки.

Основной режим получает список URL через CDX, выбирает последнюю успешную
HTML-копию не позднее заданной даты и сохраняет страницы в локальное зеркало.
Если CDX недоступен, можно запустить обход внутренних ссылок от главной страницы.

Примеры:
    python3 tools/rossia3_mirror.py --project .
    python3 tools/rossia3_mirror.py --project . --mode crawl
    python3 tools/rossia3_mirror.py --project . --snapshot 20200712051617

Результат:
    tools/rossia3_mirror/*.html
    tools/rossia3_manifest.json

Скрипт безопасно перезапускать: уже скачанные страницы пропускаются.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import time
from collections import deque
from pathlib import Path
from typing import Iterable
from urllib.parse import parse_qsl, urlencode, urljoin, urlparse, urlunparse

import requests
from bs4 import BeautifulSoup

DEFAULT_SNAPSHOT = '20200712051617'
ORIGIN = 'http://rossia3.ru/'
CDX_URL = 'https://web.archive.org/cdx/search/cdx'
USER_AGENT = 'Mozilla/5.0 (compatible; Arcto offline archive; +local preservation)'
SKIP_EXTS = {
    '.jpg', '.jpeg', '.png', '.gif', '.webp', '.svg', '.ico', '.bmp',
    '.mp3', '.wav', '.ogg', '.mp4', '.avi', '.mov', '.wmv', '.mkv',
    '.zip', '.rar', '.7z', '.gz', '.pdf', '.doc', '.docx', '.xls', '.xlsx',
    '.css', '.js', '.xml', '.rss', '.atom', '.ttf', '.woff', '.woff2',
}


def canonical_url(url: str, base: str = ORIGIN, *, keep_pagination: bool = True) -> str | None:
    """Нормализует ссылку и оставляет только rossia3.ru."""
    try:
        parsed = urlparse(urljoin(base, url.strip()))
    except ValueError:
        return None
    host = (parsed.hostname or '').lower()
    if host not in {'rossia3.ru', 'www.rossia3.ru'}:
        return None
    path = parsed.path or '/'
    ext = Path(path).suffix.lower()
    if ext in SKIP_EXTS:
        return None

    query = ''
    if keep_pagination and parsed.query:
        # У старого сайта основной полезный query-параметр — ?from=NN.
        # Остальные (календарь, рекламные метки и т.п.) резко раздувают обход.
        kept = [(k, v) for k, v in parse_qsl(parsed.query, keep_blank_values=True)
                if k.lower() == 'from' and re.fullmatch(r'\d+', v or '')]
        query = urlencode(kept)

    # http и :80 приводим к одному виду — так существующие URL совпадают с новыми.
    netloc = 'rossia3.ru'
    return urlunparse(('http', netloc, path, '', query, ''))


def archive_url(original: str, timestamp: str) -> str:
    # id_ отдаёт исходное содержимое без панели и переписывания ссылок Wayback.
    return f'https://web.archive.org/web/{timestamp}id_/{original}'


def filename_for(url: str) -> str:
    digest = hashlib.sha1(url.encode('utf-8')).hexdigest()[:20]
    path = urlparse(url).path.rstrip('/')
    stem = re.sub(r'[^A-Za-z0-9._-]+', '_', os.path.basename(path) or 'index')[:60]
    return f'{digest}_{stem}.html'


class Mirror:
    def __init__(self, project: Path, snapshot: str, delay: float, timeout: int):
        self.project = project
        self.snapshot = snapshot
        self.until = snapshot[:8]
        self.delay = delay
        self.timeout = timeout
        self.mirror_dir = project / 'tools' / 'rossia3_mirror'
        self.manifest_path = project / 'tools' / 'rossia3_manifest.json'
        self.mirror_dir.mkdir(parents=True, exist_ok=True)
        self.session = requests.Session()
        self.session.headers.update({'User-Agent': USER_AGENT})
        self.manifest: dict[str, dict[str, str]] = {}
        if self.manifest_path.exists():
            try:
                data = json.loads(self.manifest_path.read_text(encoding='utf-8'))
                if isinstance(data, dict):
                    self.manifest = data
            except (json.JSONDecodeError, OSError):
                pass

    def save_manifest(self) -> None:
        self.manifest_path.write_text(
            json.dumps(self.manifest, ensure_ascii=False, indent=1, sort_keys=True),
            encoding='utf-8',
        )

    def cdx_urls(self) -> list[tuple[str, str]]:
        """Возвращает (original_url, timestamp), по одному последнему capture на URL."""
        params = {
            'url': 'rossia3.ru/*',
            'to': self.until,
            'output': 'json',
            'fl': 'timestamp,original,statuscode,mimetype',
            'filter': ['statuscode:200', 'mimetype:text/html'],
        }
        print('Получаю список HTML-страниц из CDX…', flush=True)
        response = self.session.get(CDX_URL, params=params, timeout=(10, 90))
        response.raise_for_status()
        rows = response.json()
        if not rows or len(rows) < 2:
            return []

        latest: dict[str, str] = {}
        for row in rows[1:]:
            if len(row) < 2:
                continue
            timestamp, original = row[0], row[1]
            url = canonical_url(original, keep_pagination=False)
            if not url:
                continue
            # CDX отсортирован по времени вверх; всё равно сравниваем явно.
            if timestamp <= self.snapshot and timestamp > latest.get(url, ''):
                latest[url] = timestamp
        result = sorted(latest.items())
        print(f'CDX: найдено {len(result)} уникальных HTML URL', flush=True)
        return result

    def fetch_html(self, original: str, timestamp: str | None = None) -> bytes | None:
        timestamp = timestamp or self.snapshot
        target = archive_url(original, timestamp)
        for attempt in range(4):
            try:
                response = self.session.get(target, timeout=(10, self.timeout), allow_redirects=True)
                if response.status_code == 200 and response.content:
                    ctype = response.headers.get('content-type', '').lower()
                    if 'text/html' in ctype or b'<html' in response.content[:4096].lower():
                        return response.content
                if response.status_code in {404, 410}:
                    return None
            except requests.RequestException:
                pass
            time.sleep(min(8, 1.5 * (2 ** attempt)))
        return None

    def store(self, original: str, body: bytes, timestamp: str) -> Path:
        name = filename_for(original)
        path = self.mirror_dir / name
        path.write_bytes(body)
        self.manifest[original] = {'file': name, 'timestamp': timestamp}
        return path

    def download_list(self, urls: Iterable[tuple[str, str]]) -> int:
        urls = list(urls)
        downloaded = 0
        for pos, (url, timestamp) in enumerate(urls, 1):
            current = self.manifest.get(url)
            if current and (self.mirror_dir / current.get('file', '')).exists():
                continue
            print(f'[{pos}/{len(urls)}] {url}', flush=True)
            body = self.fetch_html(url, timestamp)
            if body is None:
                print('  нет доступной HTML-копии', file=sys.stderr)
                continue
            self.store(url, body, timestamp)
            downloaded += 1
            if downloaded % 20 == 0:
                self.save_manifest()
            time.sleep(self.delay)
        self.save_manifest()
        return downloaded

    def crawl(self) -> int:
        """Fallback: BFS по внутренним ссылкам из снимка около snapshot."""
        seeds = [
            ORIGIN,
            urljoin(ORIGIN, 'site_map'),
            urljoin(ORIGIN, 'ideolog/'),
            urljoin(ORIGIN, 'politics/'),
            urljoin(ORIGIN, 'culture/'),
            urljoin(ORIGIN, 'mer/'),
            urljoin(ORIGIN, 'news/'),
            urljoin(ORIGIN, 'Regions/'),
            urljoin(ORIGIN, 'smi/'),
            urljoin(ORIGIN, 'eng/'),
            urljoin(ORIGIN, 'srpsk/'),
            urljoin(ORIGIN, 'romina/'),
        ]
        queue = deque(filter(None, (canonical_url(u) for u in seeds)))
        queued = set(queue)
        seen: set[str] = set()
        downloaded = 0

        while queue:
            url = queue.popleft()
            if url in seen:
                continue
            seen.add(url)
            existing = self.manifest.get(url)
            path = self.mirror_dir / existing.get('file', '') if existing else None
            if path and path.exists():
                body = path.read_bytes()
            else:
                print(f'[crawl {len(seen)} | queue {len(queue)}] {url}', flush=True)
                body = self.fetch_html(url, self.snapshot)
                if body is None:
                    continue
                path = self.store(url, body, self.snapshot)
                downloaded += 1
                if downloaded % 20 == 0:
                    self.save_manifest()
                time.sleep(self.delay)

            # Старый сайт — cp1251; html.parser достаточно для извлечения href.
            html = body.decode('cp1251', errors='ignore')
            soup = BeautifulSoup(html, 'html.parser')
            for anchor in soup.find_all('a', href=True):
                nxt = canonical_url(anchor.get('href', ''), url)
                if nxt and nxt not in seen and nxt not in queued:
                    queue.append(nxt)
                    queued.add(nxt)

        self.save_manifest()
        return downloaded


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', default='.', help='корень Flutter-проекта')
    parser.add_argument('--snapshot', default=DEFAULT_SNAPSHOT,
                        help='Wayback timestamp YYYYMMDDhhmmss')
    parser.add_argument('--mode', choices=('cdx', 'crawl', 'both'), default='both')
    parser.add_argument('--delay', type=float, default=0.35,
                        help='пауза между страницами, секунды')
    parser.add_argument('--timeout', type=int, default=35)
    args = parser.parse_args()

    project = Path(args.project).resolve()
    mirror = Mirror(project, args.snapshot, args.delay, args.timeout)
    total = 0

    if args.mode in {'cdx', 'both'}:
        try:
            total += mirror.download_list(mirror.cdx_urls())
        except (requests.RequestException, ValueError, json.JSONDecodeError) as exc:
            print(f'CDX недоступен: {exc}', file=sys.stderr)
            if args.mode == 'cdx':
                raise SystemExit(2)

    if args.mode in {'crawl', 'both'}:
        total += mirror.crawl()

    print(f'Готово. Новых HTML-файлов: {total}. Всего в manifest: {len(mirror.manifest)}')


if __name__ == '__main__':
    main()
