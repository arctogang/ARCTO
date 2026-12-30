#!/usr/bin/env python3
"""Дополняет библиотеку «Арктогея» текстами и картинками с arctogaia.org.ru.

Берёт локальное зеркало страниц /article/<id>/ и объединяет его с уже
существующим assets/articles.json: у имеющихся статей появляются картинки,
недостающие статьи добавляются целиком.

Картинки заранее выкачивает tools/arctogaia_images.py, здесь берётся
только его карта адресов.

Запуск:
    python3 tools/arctogaia_converter.py <путь-к-зеркалу> <корень-проекта>
"""

import json
import os
import re
import sys
from urllib.parse import urljoin

from bs4 import BeautifulSoup, NavigableString, Tag

BASE_URL = 'https://arctogaia.org.ru/'
SITE = 'arcto'
IMAGE_CACHE = 'tools/arctogaia_images.json'
MIN_TEXT_LEN = 300

# «А.Дугин», «Александр Дугин», «Рене Генон».
PERSON_RE = re.compile(
    r'^[А-ЯЁA-Z][а-яёa-z.\-]*\.? ?[А-ЯЁA-Z][а-яёa-z\-]+$')

BLOCK_TAGS = {'p', 'div', 'br', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
              'li', 'tr', 'blockquote', 'hr', 'table', 'center', 'pre'}

# Хвост страницы: комментарии и форма ответа.
TAIL_MARKERS = ('Комментарии:', 'Оставить комментарий', 'Представьтесь',
                'Ваш email', 'Введите число')


def clean_text(text: str) -> str:
    text = text.replace('\xa0', ' ')
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r' *\n *', '\n', text)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()


def first_line(text: str) -> str:
    """Заголовок для страниц без «хлебных крошек» — первая строка текста."""
    for line in text.split('\n'):
        line = line.strip(' .')
        if len(line) > 3 and not line.startswith('[img:'):
            return line[:120]
    return ''


def cut_tail(text: str) -> str:
    for marker in TAIL_MARKERS:
        idx = text.find('\n' + marker)
        if idx > 0:
            text = text[:idx]
    return text.strip()


class Converter:
    def __init__(self, mirror: str, project: str):
        self.mirror = mirror
        self.project = project
        with open(os.path.join(project, IMAGE_CACHE), encoding='utf-8') as fh:
            self.images: dict[str, str | None] = json.load(fh)

    # --- картинки -----------------------------------------------------

    def image_asset(self, src: str, page_url: str) -> str | None:
        url = urljoin(page_url, src.strip())
        asset = self.images.get(url)
        if asset and os.path.exists(os.path.join(self.project, asset)):
            return asset
        return None

    # --- текст --------------------------------------------------------

    def render(self, node, parts: list[str], images: list[str],
               page_url: str) -> None:
        if isinstance(node, NavigableString):
            parts.append(str(node))
            return
        if not isinstance(node, Tag):
            return
        if node.name in {'script', 'style', 'form', 'select', 'noscript'}:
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

    def parse(self, article_id: int) -> dict | None:
        path = os.path.join(self.mirror, f'{article_id}.html')
        if not os.path.exists(path):
            return None
        with open(path, encoding='utf-8', errors='replace') as handle:
            soup = BeautifulSoup(handle.read(), 'lxml')

        title_tag = soup.title.get_text(strip=True) if soup.title else ''
        if 'главная страница' in title_tag:
            return None

        head = soup.find('table', class_='page_title')
        if head is None:
            return None
        crumbs = [c.strip() for c in
                  head.get_text(' ', strip=True).split('|') if c.strip()]
        body = head.find_parent('td')
        head.decompose()
        if body is None:
            return None

        # Блок «поделиться» и служебные виджеты внутрь статьи не нужны.
        for junk in body.select('.ya-share2, script, style, form'):
            junk.decompose()

        page_url = f'{BASE_URL}article/{article_id}/'
        parts: list[str] = []
        images: list[str] = []
        self.render(body, parts, images, page_url)
        text = cut_tail(clean_text(''.join(parts)))
        if len(text) < MIN_TEXT_LEN or 'тестовое сообщение' in text[:200]:
            return None

        # Первая картинка становится обложкой, в тексте её дублировать не надо.
        cover = images[0] if images else ''
        if cover:
            text = clean_text(text.replace(f'[img:{cover}]', '', 1))

        year = ''
        for crumb in crumbs:
            match = re.search(r'\b(19\d{2}|20\d{2})\b', crumb)
            if match:
                year = match.group(1)
        title = ''
        for crumb in reversed(crumbs):
            if not re.fullmatch(r'[\d.\s]+', crumb):
                title = crumb
                break
        title = re.sub(r'\s*\|\s*$', '', title).strip()
        if not title:
            title = first_line(text)

        author = ''
        for crumb in crumbs[1:]:
            if crumb != title and PERSON_RE.match(crumb):
                author = crumb
                break

        return {
            'id': article_id,
            'slug': '',
            'url': page_url,
            'title': title,
            'source': crumbs[0] if len(crumbs) > 2 else 'Арктогея',
            'author': author,
            'year': year,
            'text': text,
            'cover_image': cover,
            'site': SITE,
        }

    # --- слияние ------------------------------------------------------

    def run(self, articles_path: str) -> None:
        with open(articles_path, encoding='utf-8') as handle:
            existing = json.load(handle)
        by_id: dict[int, dict] = {}
        for item in existing:
            match = re.search(r'/article/(\d+)', item['url'])
            if match:
                by_id[int(match.group(1))] = item

        ids = sorted(int(name[:-5]) for name in os.listdir(self.mirror)
                     if name.endswith('.html'))
        added = enriched = 0

        for position, article_id in enumerate(ids, 1):
            if position % 50 == 0:
                print(f'{position}/{len(ids)}', flush=True)
            parsed = self.parse(article_id)
            if not parsed:
                continue
            current = by_id.get(article_id)
            if current is None:
                by_id[article_id] = parsed
                added += 1
                continue

            # У существующей статьи метаданные качественнее — их не трогаем,
            # берём только текст с картинками, если он не короче прежнего.
            if '[img:' not in parsed['text'] and not parsed['cover_image']:
                continue
            if len(parsed['text']) >= 0.75 * len(current['text']):
                current['text'] = parsed['text']
            current['cover_image'] = parsed['cover_image']
            enriched += 1

        merged = [by_id[key] for key in sorted(by_id)]
        for item in merged:
            item.setdefault('cover_image', '')
            item.setdefault('site', SITE)
            item.setdefault('slug', '')
        with open(articles_path, 'w', encoding='utf-8') as handle:
            json.dump(merged, handle, ensure_ascii=False,
                      separators=(',', ':'))

        images = sum(1 for value in self.images.values() if value)
        print(f'статей всего: {len(merged)} (новых {added}, '
              f'с картинками дополнено {enriched}), картинок: {images}')


def main() -> None:
    mirror, project = sys.argv[1], sys.argv[2]
    Converter(mirror, project).run(
        os.path.join(project, 'assets/articles.json'))


if __name__ == '__main__':
    main()
