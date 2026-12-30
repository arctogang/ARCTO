#!/usr/bin/env python3
"""Собирает библиотеку «Черный фронт» (site=nbf) из зеркала tools/nbf_mirror.

Объединяет два сайта:
  * nbf.org.ru (+ nbf.rossia3.ru) — «Национал-большевистский фронт»;
  * schwarz-front.ru (+ nb-info.ru) — «Черный фронт».

В новостях картинки не сохраняются; в остальных разделах (фотоархив,
НБ-арт, акции и т.д.) изображения скачиваются из Wayback Machine,
пережимаются в WebP и вставляются в текст маркерами [img:...].

    python3 tools/nbf_mirror.py --project .
    python3 tools/nbf_converter.py --project .

Результат: assets/nbf_articles.json.xz и assets/images/nbf/*.webp.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import lzma
import re
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urljoin, urlparse

import requests
from bs4 import BeautifulSoup, Comment, NavigableString
from PIL import Image

MANIFEST = 'tools/nbf_manifest.json'
MIRROR_DIR = 'tools/nbf_mirror'
IMAGE_CACHE = 'tools/nbf_images.json'
ASSET_DIR = 'assets/images/nbf'
OUTPUT = 'assets/nbf_articles.json.xz'
ID_BASE = 700000
USER_AGENT = 'Mozilla/5.0 (compatible; Arcto offline archive; +local preservation)'
MAX_WIDTH = 900
WEBP_QUALITY = 68

NEWS = 'Новости'

NBF_SECTIONS = {
    'news': NEWS,
    'ideo': 'Идеология',
    'polit': 'Политика',
    'cultfront': 'Культфронт',
    'teor': 'Теория',
    'inter': 'Интервью',
    'smi': 'СМИ',
    'akcii': 'Акции',
}

SF_SECTIONS = {
    '': NEWS,
    'arhiv': 'Архив Черного фронта',
    'nb': 'Идеология',
    'nba': 'НБП без Лимонова',
    'antipotkin': 'Анти-ДПНИ',
    'apok': 'Анти-ДПНИ',
    'foto': 'Фотоархив',
    'art': 'НБ-Арт',
    'music': 'Музыка',
    'revolt': 'Восстание против современного мира',
    'orden': 'Орден Железной Короны',
}

SF_SKIP_PAGES = re.compile(
    r'^/($|index|kontakt|project|mainengl|link|engl|.*/index$|[a-z]+$)', re.I)
JUNK_IMG = re.compile(
    r'counter|top100|spylog|hotlog|logoslovo|liveinternet|rambler|mail\.ru|'
    r'/flag\.jpg|banner|button|knopka|none\.gif|1t\.gif|/img/|\.ico$', re.I)
PHOTO_LINK = re.compile(r'\.(jpe?g|png|gif)$', re.I)
NAV_TEXT = re.compile(
    r'^\s*(\[.*\]|\(?назад\)?|на главную.*|все материалы раздела|>>+|<<+|'
    r'\(\d+\)|см\. фото!?)\s*$', re.I)
AUTHOR_LINE = re.compile(
    r'^(?:[А-ЯЁ]\.\s?){0,2}[А-ЯЁ][а-яё]+(?:(?:[ -]|\s(?:де|фон|ван|дер|ди|ла)\s)'
    r'[А-ЯЁ][а-яё]+|\s[А-ЯЁ]\.){1,3}$')
NOT_AUTHOR = re.compile(r'^(Беседовал|Подготов|Перевод|Источник|Продолжение)', re.I)
NAV_LINE = re.compile(r'^(?:[(\[]\s*(?:\d*|[^()\[\]]{0,60}(?:главн|[сc]тань|обсуд|проститутк|девушк|назад|форум|гостев|в начало|наверх)[^()\[\]]{0,60})\s*[)\]]\s*)+$', re.I)
COMMENTS_LINE = re.compile(r'^Комментарии\s*\d*$')
TITLE_PREFIX = re.compile(
    r'^\s*(ЧЕРНЫЙ ФРОНТ|Черный фронт|НБП без Лимонова|АНТИ-ДПНИ|НБП?\s*[-–—]\s*портал)\s*[:.\-–]\s*', re.I)
BLOCK_TAGS = {'p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'tr', 'li',
              'table', 'blockquote', 'center', 'ul', 'ol', 'hr', 'pre'}


def decode(raw: bytes) -> str:
    head = raw[:3000].decode('ascii', errors='ignore').lower()
    if 'charset=utf-8' in head or 'charset="utf-8"' in head:
        return raw.decode('utf-8', errors='ignore')
    try:
        return raw.decode('utf-8')
    except UnicodeDecodeError:
        return raw.decode('cp1251', errors='ignore')


def year_from(text: str) -> str:
    m = re.search(r'\b\d{1,2}\.\d{1,2}\.(\d{4}|\d{2})\b', text)
    if m:
        y = m.group(1)
        return y if len(y) == 4 else f'20{y}'
    return ''


def year_from_path(path: str) -> str:
    for m in re.finditer(r'(?<!\d)(\d{2})(\d{2})(\d{2})(?!\d)', path):
        d, mo, y = map(int, m.groups())
        if 1 <= d <= 31 and 1 <= mo <= 12 and 3 <= y <= 22:
            return f'20{y:02d}'
    m = re.search(r'/(20[01]\d|202[0-2])/', path)
    return m.group(1) if m else ''


def clean_line(line: str) -> str:
    return re.sub(r'[ \t\u00a0\u200b]+', ' ', line).strip()


def html_to_blocks(node, base_url: str, preserve_newlines: bool,
                   with_images: bool) -> tuple[list[str], list[str]]:
    """Возвращает строки текста (картинки — маркеры @@IMGn@@) и URL картинок."""
    images: list[str] = []

    def add_image(url: str) -> str | None:
        url = url.strip()
        if not url or url.startswith(('data:', 'javascript:')) or JUNK_IMG.search(url):
            return None
        full = urljoin(base_url, url)
        if full not in images:
            images.append(full)
        return f'\n@@IMG{images.index(full)}@@\n'

    for c in node.find_all(string=lambda s: isinstance(s, Comment)):
        c.extract()
    for img in node.find_all('img'):
        marker = None
        if with_images:
            w, h = img.get('width', ''), img.get('height', '')
            small = any(v.isdigit() and int(v) < 60 for v in (w, h) if isinstance(v, str))
            if not small:
                marker = add_image(img.get('src', ''))
        img.replace_with(NavigableString(marker or ''))
    for a in node.find_all('a', href=True):
        href = a['href'].strip()
        if PHOTO_LINK.search(href) and with_images:
            marker = add_image(href)
            a.replace_with(NavigableString(marker or ''))
        elif NAV_TEXT.match(a.get_text(' ', strip=True) or ''):
            a.replace_with(NavigableString(''))
    for br in node.find_all('br'):
        br.replace_with(NavigableString('\n'))
    if not preserve_newlines:
        for s in node.find_all(string=True):
            if '\n' in s or '\r' in s:
                s.replace_with(NavigableString(re.sub(r'[\r\n]+', ' ', str(s))))
        # <br> уже заменены выше — восстанавливать их не нужно: переводы
        # строк внутри исходного HTML незначимы, а <br> обработаны раньше.
    for tag in node.find_all(BLOCK_TAGS):
        tag.insert_before(NavigableString('\n'))
        tag.insert_after(NavigableString('\n'))
    text = node.get_text('')
    lines = []
    for line in re.split(r'\r?\n', text):
        line = clean_line(line)
        if not line or NAV_TEXT.match(line) or NAV_LINE.match(line):
            continue
        lines.append(line)
    return lines, images


def unquote(title: str) -> str:
    title = title.strip()
    pairs = {'«': '»', '"': '"', '„': '“'}
    while len(title) > 2 and title[0] in pairs and title[-1] == pairs[title[0]] \
            and title.count(title[0]) <= 2:
        title = title[1:-1].strip()
    return title


def same_title(line: str, title: str) -> bool:
    norm = lambda s: re.sub(r'[\W_]+', '', s.lower())
    a, b = norm(line), norm(title)
    return bool(a) and (a == b or (len(a) > 10 and b.endswith(a)))


def link_ratio(node) -> float:
    total = len(node.get_text(' ', strip=True))
    links = sum(len(a.get_text(' ', strip=True)) for a in node.find_all('a'))
    return links / total if total else 1.0


def _name_in(line: str) -> tuple[str, bool]:
    """Имя автора из строки и признак, что строка целиком состоит из имени."""
    cand = line.strip('*_ .')
    head = re.split(r'\s*[,(]\s*', cand, maxsplit=1)[0].strip()
    if len(head) > 40 or NOT_AUTHOR.match(head) or not AUTHOR_LINE.match(head):
        return '', False
    return head, head == cand


def split_author(lines: list[str]) -> tuple[str, list[str]]:
    for idx in range(len(lines)):
        if COMMENTS_LINE.match(lines[idx]):
            lines = lines[:idx]
            break
    text_idx = [i for i, l in enumerate(lines) if not l.startswith('@@IMG')]
    if len(text_idx) < 2:
        return '', lines
    for idx in (text_idx[-1], text_idx[0]):
        name, whole = _name_in(lines[idx])
        if name:
            if whole:
                lines = lines[:idx] + lines[idx + 1:]
            return name, lines
    return '', lines


def parse_nbf(path: str, html: str, url: str) -> dict | None:
    soup = BeautifulSoup(html, 'html.parser')
    body = soup.find('div', class_='text_full')
    if body is None:
        return None
    seg = path.strip('/').split('/')[0]
    section = NBF_SECTIONS.get(seg, 'Другое')
    with_images = section != NEWS
    zagl = soup.find('div', class_='zagl')
    title, subtitle = '', ''
    if zagl:
        sub = zagl.find('font')
        if sub:
            subtitle = clean_line(sub.get_text(' ', strip=True))
            sub.extract()
        title = clean_line(zagl.get_text(' ', strip=True))
    date_div = soup.find('div', class_='date')
    year = year_from(date_div.get_text(' ', strip=True)) if date_div else ''
    cover = ''
    if with_images:
        pict = soup.find('div', class_='pict')
        img = pict.find('img', src=True) if pict else None
        if img and not JUNK_IMG.search(img['src']):
            cover = urljoin(url, img['src'])
    lines, images = html_to_blocks(body, url, True, with_images)
    if not title or not lines:
        return None
    author, lines = split_author(lines)
    if subtitle:
        lines.insert(0, subtitle)
    return {'title': title, 'author': author, 'source': section,
            'year': year or year_from_path(path), 'lines': lines,
            'images': images, 'cover': cover, 'url': url}


def parse_sf(path: str, html: str, url: str) -> dict | None:
    if SF_SKIP_PAGES.match(path):
        return None
    soup = BeautifulSoup(html, 'html.parser')
    page_title = clean_line(soup.title.get_text(' ', strip=True)) if soup.title else ''
    if re.search(r'казино|casino|займ|ставк|porn|виагр', page_title + html[:5000], re.I):
        return None
    for tag in soup.find_all(['script', 'style', 'marquee', 'noscript', 'head', 'object']):
        tag.decompose()
    content = None
    for table in soup.find_all('table'):
        if str(table.get('width', '')).strip() == '470':
            content = table
            break
    if content is None:
        content = soup.body or soup
        for table in content.find_all('table'):
            txt = table.get_text(' ', strip=True)
            if table.find('img', src=re.compile(r'flag\.jpg')) or 'МЕНЮ' in txt[:40] \
                    or 'ПИШИТЕ НАМ' in txt:
                table.decompose()
    first = path.strip('/').split('/')
    seg = first[0] if len(first) > 1 else ''
    section = SF_SECTIONS.get(seg, 'Другое')
    with_images = section != NEWS
    heading = None
    for h in content.find_all(['h1', 'h2', 'h3']):
        if len(h.get_text(strip=True)) > 3:
            heading = h
            break
    title = clean_line(heading.get_text(' ', strip=True)) if heading else ''
    if heading:
        heading.decompose()
    if not title:
        title = TITLE_PREFIX.sub('', page_title)
    title = unquote(TITLE_PREFIX.sub('', title))
    if len(title) < 4:
        title = unquote(TITLE_PREFIX.sub('', page_title))
    ratio = link_ratio(content)
    lines, images = html_to_blocks(content, url, False, with_images)
    if len(title) < 4 and lines:
        title = lines[0]
    while lines and same_title(lines[0], title):
        lines = lines[1:]
    while lines and lines[-1].lower().strip(' :.') in ('источник', 'россия3'):
        lines = lines[:-1]
    text_len = sum(len(l) for l in lines if not l.startswith('@@IMG'))
    if not title or (ratio > 0.5 and len(images) < 2):
        return None
    if text_len < 250 and len(images) < 2:
        return None
    author, lines = split_author(lines)
    return {'title': title[:200], 'author': author, 'source': section,
            'year': year_from_path(path), 'lines': lines, 'images': images,
            'cover': '', 'url': url}


class ImageFetcher:
    def __init__(self, project: Path):
        self.project = project
        self.cache_path = project / IMAGE_CACHE
        self.cache: dict[str, str | None] = {}
        if self.cache_path.exists():
            self.cache = json.loads(self.cache_path.read_text(encoding='utf-8'))
        (project / ASSET_DIR).mkdir(parents=True, exist_ok=True)
        self.lock = threading.Lock()
        self.local = threading.local()

    def session(self) -> requests.Session:
        if not hasattr(self.local, 's'):
            self.local.s = requests.Session()
            self.local.s.headers['User-Agent'] = USER_AGENT
        return self.local.s

    @staticmethod
    def variants(url: str) -> list[str]:
        p = urlparse(url)
        host = (p.hostname or '').lower().removeprefix('www.')
        path = p.path + (f'?{p.query}' if p.query else '')
        mirrors = {
            'schwarz-front.ru': ['schwarz-front.ru', 'www.schwarz-front.ru',
                                 'www.nb-info.ru', 'nb-info.ru'],
            'nb-info.ru': ['www.nb-info.ru', 'nb-info.ru', 'schwarz-front.ru',
                           'www.schwarz-front.ru'],
            'nbf.org.ru': ['nbf.org.ru', 'nbf.rossia3.ru'],
            'nbf.rossia3.ru': ['nbf.rossia3.ru', 'nbf.org.ru'],
        }
        return [f'http://{h}{path}' for h in mirrors.get(host, [p.netloc])]

    def download(self, url: str, ts: str) -> bytes | None:
        for variant in self.variants(url):
            wb = f'https://web.archive.org/web/{ts}im_/{variant}'
            for attempt in range(3):
                try:
                    r = self.session().get(wb, timeout=(15, 60))
                except requests.RequestException:
                    time.sleep(2 * (attempt + 1))
                    continue
                if r.status_code == 200 and r.headers.get('content-type', '').startswith('image/'):
                    return r.content
                if r.status_code == 429:
                    time.sleep(20)
                    continue
                break
        return None

    def convert(self, url: str, blob: bytes) -> str | None:
        try:
            im = Image.open(io.BytesIO(blob))
            im.seek(0)
            im = im.convert('RGB')
        except Exception:
            return None
        if im.width < 100 or im.height < 80:
            return None
        if im.width > MAX_WIDTH:
            im = im.resize((MAX_WIDTH, round(im.height * MAX_WIDTH / im.width)), Image.LANCZOS)
        name = hashlib.sha1(url.encode('utf-8')).hexdigest()[:14] + '.webp'
        im.save(self.project / ASSET_DIR / name, 'WEBP', quality=WEBP_QUALITY, method=6)
        return f'{ASSET_DIR}/{name}'

    def fetch_all(self, jobs: dict[str, str], workers: int) -> None:
        todo = [(u, ts) for u, ts in jobs.items() if u not in self.cache]
        print(f'Картинок {len(jobs)}, к скачиванию {len(todo)}', flush=True)
        done = [0]

        def work(item):
            url, ts = item
            blob = self.download(url, ts)
            asset = self.convert(url, blob) if blob else None
            with self.lock:
                self.cache[url] = asset
                done[0] += 1
                if done[0] % 25 == 0:
                    print(f'  [{done[0]}/{len(todo)}]', flush=True)
                    self.save()

        with ThreadPoolExecutor(workers) as pool:
            list(pool.map(work, todo))
        self.save()

    def save(self) -> None:
        self.cache_path.write_text(json.dumps(self.cache, ensure_ascii=False, indent=1,
                                              sort_keys=True), encoding='utf-8')


def finish_text(rec: dict, cache: dict[str, str | None]) -> tuple[str, str]:
    out: list[str] = []
    for line in rec['lines']:
        for part in re.split(r'(@@IMG\d+@@)', line):
            m = re.fullmatch(r'@@IMG(\d+)@@', part)
            if m:
                asset = cache.get(rec['images'][int(m.group(1))])
                if asset:
                    out.append(f'[img:{asset}]')
            elif part.strip():
                out.append(part.strip())
    cover = cache.get(rec['cover']) or '' if rec['cover'] else ''
    return '\n\n'.join(out), cover


def number_parts(articles: list[dict]) -> None:
    """Одноимённые главы многочастных текстов: «Заголовок (часть N)»."""
    groups: dict[tuple[str, str], list[dict]] = {}
    for a in articles:
        groups.setdefault((a['source'], a['title'].lower()), []).append(a)
    natural = lambda a: [int(t) if t.isdigit() else t for t in re.split(r'(\d+)', a['url'])]
    for items in groups.values():
        if len(items) > 1:
            for n, a in enumerate(sorted(items, key=natural), 1):
                a['title'] = f"{a['title']} (часть {n})"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--project', default='.')
    ap.add_argument('--workers', type=int, default=6)
    ap.add_argument('--no-images', action='store_true')
    ap.add_argument('--retry-missing', action='store_true',
                    help='повторить картинки, которые раньше не скачались')
    args = ap.parse_args()
    project = Path(args.project).resolve()
    manifest = json.loads((project / MANIFEST).read_text(encoding='utf-8'))

    records: list[tuple[dict, str]] = []
    for key, meta in sorted(manifest.items()):
        group, path = key.split(':', 1)
        file = project / MIRROR_DIR / meta['file']
        if not file.exists():
            continue
        html = decode(file.read_bytes())
        url = meta['url'].replace(':80/', '/')
        parser = parse_nbf if group == 'nbf' else parse_sf
        try:
            rec = parser(path, html, url)
        except Exception as e:  # noqa: BLE001
            print(f'ошибка {url}: {e}', file=sys.stderr)
            continue
        if rec:
            records.append((rec, meta['timestamp']))
    print(f'Статей распознано: {len(records)}', flush=True)

    fetcher = ImageFetcher(project)
    if args.retry_missing:
        fetcher.cache = {u: a for u, a in fetcher.cache.items() if a}
    if not args.no_images:
        jobs: dict[str, str] = {}
        for rec, ts in records:
            for u in rec['images'] + ([rec['cover']] if rec['cover'] else []):
                jobs.setdefault(u, ts)
        fetcher.fetch_all(jobs, args.workers)

    seen: set[str] = set()
    articles = []
    for rec, _ in records:
        text, cover = finish_text(rec, fetcher.cache)
        plain = re.sub(r'\[img:[^\]]+\]', '', text)
        if len(plain.strip()) < 200 and text.count('[img:') < 2:
            continue
        digest = hashlib.sha1((rec['title'].lower() + plain[:400]).encode()).hexdigest()
        if digest in seen:
            continue
        seen.add(digest)
        articles.append({
            'title': rec['title'], 'author': rec['author'], 'source': rec['source'],
            'year': rec['year'], 'text': text, 'url': rec['url'],
            'cover_image': cover, 'site': 'nbf',
        })
    number_parts(articles)
    articles.sort(key=lambda a: (a['source'] != NEWS, a['year'], a['title']), reverse=True)
    for i, a in enumerate(articles):
        a['id'] = ID_BASE + i
    used = {a['cover_image'] for a in articles} | set(
        re.findall(r'\[img:([^\]]+)\]', '\n'.join(a['text'] for a in articles)))
    for f in (project / ASSET_DIR).glob('*.webp'):
        if f'{ASSET_DIR}/{f.name}' not in used:
            f.unlink()
    data = json.dumps(articles, ensure_ascii=False).encode('utf-8')
    (project / OUTPUT).write_bytes(lzma.compress(data, format=lzma.FORMAT_XZ, preset=6 | lzma.PRESET_EXTREME))
    by_source: dict[str, int] = {}
    for a in articles:
        by_source[a['source']] = by_source.get(a['source'], 0) + 1
    print(f'Записано {len(articles)} статей в {OUTPUT}: {by_source}')
    print(f'Картинок использовано: {len(used - {""})}')


if __name__ == '__main__':
    main()
