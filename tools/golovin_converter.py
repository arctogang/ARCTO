#!/usr/bin/env python3
"""Преобразует локальное зеркало https://golovinfond.ru/ (wget -m -p)
в assets/golovin_articles.json + assets/images/golovin/ для офлайн-читалки.

Вторым источником (только для текстов, которых нет на golovinfond.ru)
может выступать зеркало https://golovin.apoliteia.ru/ — там SSR-страницы
react-router, содержимое лежит в JSON-потоке внутри html.

Запуск:
    wget --mirror --page-requisites --adjust-extension --convert-links \
        --no-parent -e robots=off -P golovinfond_mirror https://golovinfond.ru/
    python3 tools/golovin_converter.py <путь-к-зеркалу> <корень-проекта> \
        [<путь-к-зеркалу-apoliteia>]
"""

import hashlib
import json
import os
import re
import shutil
import sys
import urllib.request
from urllib.parse import unquote, urlparse

from bs4 import BeautifulSoup

ID_OFFSET = 200000
SITE = 'golovin'
BASE_URL = 'https://golovinfond.ru/'
MIN_TEXT_LEN = 300
ASSET_IMAGE_DIR = 'assets/images/golovin'
IMAGE_EXTS = {'.gif', '.jpg', '.jpeg', '.png', '.webp'}

TOPIC_TITLES = {
    'alchemy': 'Алхимия',
    'magic': 'Магия',
    'magic geography': 'Магическая география',
    'magic-geography': 'Магическая география',
    'mythology': 'Мифология',
    'poetry': 'Поэзия',
    'literature': 'Литература',
    'gender': 'Erotica Mystica',
    'horror': 'Ужас',
    'society': 'Общество',
    'philosophy': 'Философия',
    'stories': 'Рассказы',
    'art': 'Искусство',
    'comptes_rendus': 'Рецензии',
    'comptesrendus': 'Рецензии',
    'prefaces': 'Предисловия',
    'interview': 'Интервью',
    'translations': 'Переводы',
    'about': 'Свидетельства',
}

# Теги-служебки: это не книги, а разделы сайта.
SECTION_TAGS = {
    'video-sem': 'Видео',
    'about': 'Свидетельства',
    'songs': 'Песни',
    'texty': 'Тексты',
    'photo': 'Фото',
    'radio': 'Радиопрограммы',
    'bio': 'Воплощение',
    'translations': 'Переводы',
}

BLOCK_TAGS = {'p', 'div', 'br', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
              'li', 'tr', 'blockquote', 'hr', 'table', 'center', 'pre'}


def clean_text(text: str) -> str:
    text = text.replace('\xa0', ' ').replace('\r', '')
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r' *\n *', '\n', text)
    return re.sub(r'\n{3,}', '\n\n', text).strip()


def normalize(title: str) -> str:
    return re.sub(r'[^0-9a-zа-яё]', '', title.lower())


def flatten_name(url: str) -> str:
    path = unquote(urlparse(url).path)
    name = re.sub(r'[^A-Za-z0-9._-]', '_', path.strip('/'))
    if len(name) > 90:
        name = hashlib.md5(name.encode()).hexdigest() + os.path.splitext(name)[1]
    return name


class Converter:
    def __init__(self, mirror: str, project: str, extra_mirror: str = ''):
        self.extra_mirror = extra_mirror
        self.root = os.path.join(mirror, 'golovinfond.ru')
        self.project = project
        self.image_dir = os.path.join(project, ASSET_IMAGE_DIR)
        os.makedirs(self.image_dir, exist_ok=True)
        self.articles = []
        self.images = 0

    # ---------- картинки ----------

    def local_image(self, src: str) -> str:
        """Ищет картинку в зеркале и копирует её в assets."""
        if not src or src.startswith('data:'):
            return ''
        path = urlparse(src).path
        host = urlparse(src).netloc
        if host and 'golovinfond.ru' not in host:
            return ''
        if os.path.splitext(path)[1].lower() not in IMAGE_EXTS:
            return ''
        name = flatten_name(src)
        target = os.path.join(self.image_dir, name)
        if os.path.exists(target):
            return f'{ASSET_IMAGE_DIR}/{name}'
        candidate = os.path.join(self.root, unquote(path).lstrip('/'))
        if os.path.isfile(candidate):
            shutil.copyfile(candidate, target)
        elif not self.download(src, target):
            return ''
        self.images += 1
        return f'{ASSET_IMAGE_DIR}/{name}'

    def download(self, src: str, target: str) -> bool:
        url = src if src.startswith('http') else BASE_URL.rstrip('/') + src
        try:
            request = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(request, timeout=30) as response:
                if not response.headers.get('content-type', '').startswith('image/'):
                    return False
                data = response.read()
        except Exception:
            return False
        if len(data) < 200:
            return False
        with open(target, 'wb') as handle:
            handle.write(data)
        return True

    # ---------- разбор ----------

    def node_text(self, body) -> str:
        parts = []
        for element in body.descendants:
            if isinstance(element, str):
                parts.append(element)
                continue
            name = element.name
            if name == 'img':
                asset = self.local_image(element.get('src', ''))
                if asset:
                    parts.append(f'\n[img:{asset}]\n')
            elif name in BLOCK_TAGS:
                parts.append('\n')
        return clean_text(''.join(parts))

    def parse(self, path: str):
        soup = BeautifulSoup(open(path, encoding='utf-8', errors='replace').read(), 'lxml')
        node = soup.select_one('.node')
        if node is None:
            return
        body = node.select_one('.field-name-body')
        if body is None:
            return
        for junk in body.select('script, style, .addtoany_list, iframe'):
            junk.decompose()
        text = self.node_text(body)
        if len(text) < MIN_TEXT_LEN:
            return

        meta = soup.select_one('span[property="dc:title"]')
        title = (meta.get('content') if meta else '') or ''
        if not title:
            heading = soup.select_one('h1#page-title') or soup.select_one('h1')
            title = heading.get_text(' ', strip=True) if heading else ''
        title = clean_text(title)
        if not title:
            return

        tags = [t.get_text(strip=True) for t in node.select('.field-name-field-tags a')]
        topics = [t.get_text(strip=True) for t in node.select('.field-name-field-tpc a')]
        books = [t for t in tags if t not in SECTION_TAGS]
        source = ''
        if books:
            source = books[0]
        elif tags:
            source = SECTION_TAGS.get(tags[0], tags[0])
        elif topics:
            source = TOPIC_TITLES.get(topics[0], topics[0])
        source = source[:1].upper() + source[1:] if source else 'Тексты'

        about = 'about' in topics or 'about' in tags
        author = '' if about else 'Евгений Головин'

        cover = ''
        image_field = node.select_one('.field-name-field-image img')
        if image_field is not None:
            cover = self.local_image(image_field.get('src', ''))
        if not cover:
            first = re.search(r'\[img:([^\]]+)\]', text)
            if first:
                cover = first.group(1)
                text = clean_text(text.replace(f'[img:{cover}]', '', 1))

        relative = os.path.relpath(path, self.root).replace(os.sep, '/')
        relative = re.sub(r'\.html$', '', relative)
        self.articles.append({
            'title': title,
            'author': author,
            'source': source,
            'year': '',
            'text': text,
            'url': BASE_URL + relative,
            'cover_image': cover,
            'site': SITE,
        })

    # ---------- запасной источник: golovin.apoliteia.ru ----------

    def parse_apoliteia(self, path: str):
        raw = open(path, encoding='utf-8', errors='replace').read()
        chunks = re.findall(r'streamController\.enqueue\("(.*?)"\);', raw, re.S)
        if not chunks:
            return None
        try:
            stream = json.loads(''.join(json.loads('"' + c + '"') for c in chunks))
        except ValueError:
            return None
        html = next((v for v in stream
                     if isinstance(v, str) and '<p>' in v), '')
        if not html:
            return None
        body = BeautifulSoup(html, 'lxml')
        heading = body.find(['h1', 'h2'])
        title = clean_text(heading.get_text(' ', strip=True)) if heading else ''
        if not title:
            match = re.search(r'<title>(.*?)</title>', raw)
            title = clean_text(match.group(1).split('|')[0]) if match else ''
        text = self.node_text(body)
        if not title or len(text) < MIN_TEXT_LEN:
            return None
        slug = os.path.splitext(os.path.basename(path))[0]
        return {
            'title': title,
            'author': 'Евгений Головин',
            'source': 'Тексты',
            'year': '',
            'text': text,
            'url': f'https://golovin.apoliteia.ru/{slug}',
            'cover_image': '',
            'site': SITE,
        }

    def run(self):
        pages = []
        for folder, _, files in os.walk(os.path.join(self.root, 'content')):
            for name in files:
                if name.endswith('.html'):
                    pages.append(os.path.join(folder, name))
        for page in sorted(pages):
            self.parse(page)

        if self.extra_mirror and os.path.isdir(self.extra_mirror):
            known = {normalize(a['title']) for a in self.articles}
            for name in sorted(os.listdir(self.extra_mirror)):
                if not name.endswith('.html'):
                    continue
                article = self.parse_apoliteia(os.path.join(self.extra_mirror, name))
                if article and normalize(article['title']) not in known:
                    known.add(normalize(article['title']))
                    self.articles.append(article)

        seen = {}
        for article in self.articles:
            key = normalize(article['title'])
            if key not in seen or len(article['text']) > len(seen[key]['text']):
                seen[key] = article
        result = sorted(seen.values(), key=lambda a: a['title'].lower())
        for index, article in enumerate(result):
            article['id'] = ID_OFFSET + index

        out = os.path.join(self.project, 'assets/golovin_articles.json')
        with open(out, 'w', encoding='utf-8') as handle:
            json.dump(result, handle, ensure_ascii=False, indent=1)
        covers = sum(1 for a in result if a['cover_image'])
        print(f'страниц: {len(pages)}, статей: {len(result)}, '
              f'обложек: {covers}, картинок: {self.images}')


if __name__ == '__main__':
    mirror = sys.argv[1] if len(sys.argv) > 1 else '/home/ubuntu/golovinfond_mirror'
    project = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    extra = sys.argv[3] if len(sys.argv) > 3 else ''
    Converter(mirror, project, extra).run()
