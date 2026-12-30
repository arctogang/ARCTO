#!/usr/bin/env python3
"""Конвертирует локальное зеркало rossia3.ru в assets/rossia3_articles.json.

В отличие от старой версии:
- не удаляет картинки из div.text_full;
- вставляет [img:assets/images/rossia3/...] в правильное место текста;
- первую доступную картинку использует как cover_image и не дублирует в теле;
- сохраняет ID уже существующих статей, поэтому избранное не «переезжает»;
- добавляет новые статьи с ID выше текущего максимума;
- безопасно объединяет новые данные с уже имеющимся JSON.

Обычный запуск после mirror + images:
    python3 tools/rossia3_converter.py --project .
"""

from __future__ import annotations

import argparse
import json
import os
import re
from pathlib import Path
from urllib.parse import urljoin, urlparse, urlunparse

from bs4 import BeautifulSoup, NavigableString, Tag

SITE = 'rossia3'
ID_OFFSET = 300000
MIN_TEXT_LEN = 300
MANIFEST = 'tools/rossia3_manifest.json'
MIRROR_DIR = 'tools/rossia3_mirror'
IMAGE_CACHE = 'tools/rossia3_images.json'
OUT = 'assets/rossia3_articles.json'
BLOCK_TAGS = {
    'p', 'div', 'br', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'tr',
    'blockquote', 'hr', 'table', 'center', 'pre', 'section', 'article',
}
SKIP_TAGS = {'script', 'style', 'iframe', 'noindex', 'form', 'select', 'noscript'}
SECTIONS = {
    'ideolog': 'Идеология',
    'politics': 'Политика',
    'culture': 'Культура',
    'news': 'Новости',
    'news2': 'Новости',
    'news4': 'Новости',
    'mer': 'Мероприятия',
    'video': 'Видео',
    'quotes': 'Новости сети',
    'regions': 'Регионы',
    'smi': 'СМИ о ЕСМ',
    'eng': 'English',
    'srpsk': 'Српски',
    'romina': 'Română',
    'ukr': 'Українська',
    'ukraina': 'Українська',
    'theory': 'Теория',
}


def clean(text: str) -> str:
    text = text.replace('\xa0', ' ')
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r' *\n *', '\n', text)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()


def canonical(url: str) -> str:
    parsed = urlparse(url)
    host = (parsed.hostname or '').lower()
    if host in {'www.rossia3.ru', 'rossia3.ru'}:
        netloc = 'rossia3.ru'
        scheme = 'http'
    else:
        netloc = parsed.netloc.lower()
        scheme = parsed.scheme.lower()
    path = parsed.path or '/'
    if len(path) > 1:
        path = path.rstrip('/')
    return urlunparse((scheme, netloc, path, '', '', ''))


def decode_html(raw: bytes) -> str:
    # Основной сайт был cp1251. Иногда Wayback отдаёт уже UTF-8.
    for encoding in ('cp1251', 'utf-8'):
        try:
            text = raw.decode(encoding)
        except UnicodeDecodeError:
            continue
        if encoding == 'cp1251' or 'Р' not in text[:5000]:
            return text
    return raw.decode('cp1251', errors='ignore')


class Converter:
    def __init__(self, project: Path):
        self.project = project
        manifest_path = project / MANIFEST
        self.manifest: dict[str, dict[str, str]] = json.loads(manifest_path.read_text(encoding='utf-8'))
        image_path = project / IMAGE_CACHE
        self.images: dict[str, str | None] = {}
        if image_path.exists():
            self.images = json.loads(image_path.read_text(encoding='utf-8'))

    def image_asset(self, src: str, page_url: str) -> str | None:
        if not src:
            return None
        url = urljoin(page_url, src.strip())
        # Нормализуем типичные http/:80 расхождения между HTML и image cache.
        candidates = [url, canonical(url)]
        parsed = urlparse(url)
        if parsed.hostname in {'rossia3.ru', 'www.rossia3.ru'}:
            no_port = parsed._replace(scheme='http', netloc='rossia3.ru', fragment='').geturl()
            candidates.append(no_port)
        for candidate in candidates:
            asset = self.images.get(candidate)
            if asset and (self.project / asset).exists():
                return asset
        return None

    def render(self, node, parts: list[str], images: list[str], page_url: str) -> None:
        if isinstance(node, NavigableString):
            parts.append(str(node))
            return
        if not isinstance(node, Tag):
            return
        if node.name in SKIP_TAGS:
            return
        if node.name == 'img':
            asset = self.image_asset(node.get('src', ''), page_url)
            if asset:
                images.append(asset)
                parts.append(f'\n[img:{asset}]\n')
            return
        if node.name in BLOCK_TAGS:
            parts.append('\n')
        for child in node.children:
            self.render(child, parts, images, page_url)
        if node.name in BLOCK_TAGS:
            parts.append('\n')

    def parse(self, path: Path, url: str) -> dict | None:
        raw = path.read_bytes()
        soup = BeautifulSoup(decode_html(raw), 'html.parser')
        body = soup.find('div', class_='text_full')
        if body is None:
            return None

        for junk in body.find_all(['script', 'style', 'iframe', 'noindex', 'form', 'select', 'noscript']):
            junk.decompose()

        parts: list[str] = []
        images: list[str] = []
        self.render(body, parts, images, url)
        text = clean(''.join(parts))
        if len(re.sub(r'\[img:[^\]]+\]', '', text)) < MIN_TEXT_LEN:
            return None

        zagl = soup.find('div', class_='zagl')
        if zagl is None:
            return None
        title_parts = [clean(s) for s in zagl.get_text('\n').split('\n')]
        title_parts = [p for p in title_parts if p]
        if not title_parts:
            return None
        title = title_parts[0]
        subtitle = title_parts[1] if len(title_parts) > 1 else ''
        if subtitle and subtitle not in text[: max(400, len(subtitle) + 50)]:
            text = clean(subtitle + '\n\n' + text)

        date_div = soup.find('div', class_='date')
        date = clean(date_div.get_text(' ', strip=True)) if date_div else ''
        year = ''
        match = re.search(r'(?:19|20)\d{2}', date)
        if match:
            year = match.group(0)

        rel = re.sub(r'^https?://[^/]+/?', '', url)
        section = rel.split('/')[0].lower() if rel else ''
        source = SECTIONS.get(section, 'Россия-3')

        # Первая архивная картинка — обложка. Остальные остаются внутри текста.
        cover = images[0] if images else ''
        if cover:
            text = clean(text.replace(f'[img:{cover}]', '', 1))

        return {
            'title': title,
            'author': '',
            'source': source,
            'year': year or date,
            'text': text,
            'url': url,
            'cover_image': cover,
            'site': SITE,
        }

    def run(self) -> None:
        out = self.project / OUT
        existing: list[dict] = json.loads(out.read_text(encoding='utf-8')) if out.exists() else []
        by_url: dict[str, dict] = {canonical(item.get('url', '')): item for item in existing if item.get('url')}
        next_id = max([int(item.get('id', ID_OFFSET - 1)) for item in existing] + [ID_OFFSET - 1]) + 1
        added = updated = parsed_count = 0

        for pos, (url, meta) in enumerate(sorted(self.manifest.items()), 1):
            path = self.project / MIRROR_DIR / meta['file']
            if not path.exists():
                continue
            parsed = self.parse(path, url)
            if parsed is None:
                continue
            parsed_count += 1
            key = canonical(url)
            current = by_url.get(key)
            if current is None:
                parsed['id'] = next_id
                next_id += 1
                by_url[key] = parsed
                added += 1
            else:
                # Сохраняем существующий ID. Обновляем именно архивное содержимое,
                # но не ухудшаем метаданные, если новый парсер чего-то не нашёл.
                current['title'] = parsed['title'] or current.get('title', '')
                current['author'] = current.get('author', '') or parsed['author']
                current['source'] = parsed['source'] or current.get('source', '')
                current['year'] = parsed['year'] or current.get('year', '')
                current['url'] = current.get('url') or parsed['url']
                if len(parsed['text']) >= 0.70 * len(current.get('text', '')):
                    current['text'] = parsed['text']
                if parsed['cover_image']:
                    current['cover_image'] = parsed['cover_image']
                current['site'] = SITE
                updated += 1
            if pos % 250 == 0:
                print(f'{pos}/{len(self.manifest)} страниц просмотрено', flush=True)

        merged = sorted(by_url.values(), key=lambda item: int(item['id']))
        for item in merged:
            item.setdefault('cover_image', '')
            item.setdefault('site', SITE)
        out.write_text(json.dumps(merged, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')

        with_images = sum(bool(a.get('cover_image')) or '[img:' in a.get('text', '') for a in merged)
        print(
            f'Готово: распознано {parsed_count}; всего статей {len(merged)}; '
            f'новых {added}; обновлено {updated}; статей с картинками {with_images}'
        )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', default='.', help='корень Flutter-проекта')
    args = parser.parse_args()
    Converter(Path(args.project).resolve()).run()


if __name__ == '__main__':
    main()
