#!/usr/bin/env python3
"""Преобразует локальное зеркало http://imperium.lenin.ru/LENIN/ (wget -m -p)
в assets/lenin_articles.json + assets/images/lenin/ для офлайн-читалки.

Запуск:
    wget -m -p -k -E --no-parent --reject-regex '/(DISCUS|LJ|cgi-bin)/' \
        -e robots=off http://imperium.lenin.ru/LENIN/
    python3 tools/lenin_converter.py <путь-к-зеркалу> <корень-проекта>
"""

import hashlib
import json
import os
import re
import shutil
import sys
from urllib.parse import unquote, urljoin, urlparse

from bs4 import BeautifulSoup, NavigableString, Tag

ID_OFFSET = 100000
SITE = 'lenin'
BASE_URL = 'http://imperium.lenin.ru/LENIN/'
IMAGE_EXTS = {'.gif', '.jpg', '.jpeg', '.png', '.webp'}
MIN_TEXT_LEN = 400
ASSET_IMAGE_DIR = 'assets/images/lenin'

# Элементы оформления самого сайта — они уже вшиты в интерфейс
# приложения, внутри статей они не нужны.
CHROME_IMAGES = {
    'leni-small.gif', 'leni-pol.gif', 'lenin-baba.gif', 'lenind1.gif',
    'line.gif', 'pixel.gif', 'spacer.gif',
}

BLOCK_TAGS = {'p', 'div', 'br', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
              'li', 'tr', 'blockquote', 'hr', 'table', 'center', 'pre'}


def decode(raw: bytes) -> str:
    for enc in ('koi8-r', 'cp1251', 'utf-8'):
        try:
            text = raw.decode(enc)
        except UnicodeDecodeError:
            continue
        # koi8-r декодирует что угодно, поэтому проверяем по мета-тегу
        head = text[:1500].lower()
        if 'charset=windows-1251' in head and enc != 'cp1251':
            continue
        if 'charset=utf-8' in head and enc != 'utf-8':
            continue
        return text
    return raw.decode('koi8-r', errors='replace')


def flatten_name(rel_path: str) -> str:
    return re.sub(r'[^A-Za-z0-9._-]', '_', rel_path.strip('/'))


NAV_WORDS = {'вперед', 'назад', 'далее', 'содержание', 'оглавление',
             'выход', 'главная', ':ленин:', 'архивы'}


def strip_nav_lines(text: str) -> str:
    """Убирает строки-навигацию в начале и конце статьи."""
    lines = text.split('\n')

    def is_nav(line: str) -> bool:
        words = re.findall(r'[\w:]+', line.lower())
        return bool(words) and len(words) <= 6 and all(w in NAV_WORDS for w in words)

    while lines and (not lines[0].strip() or is_nav(lines[0])):
        lines.pop(0)
    while lines and (not lines[-1].strip() or is_nav(lines[-1])):
        lines.pop()
    return '\n'.join(lines)


def clean_text(text: str) -> str:
    text = text.replace('\xa0', ' ')
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r' *\n *', '\n', text)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return strip_nav_lines(text.strip())


def is_nav_table(node: Tag) -> bool:
    """Верхние/нижние таблицы-навигации: много ссылок, мало текста."""
    links = node.find_all('a')
    if len(links) < 4:
        return False
    text_len = len(node.get_text(' ', strip=True))
    link_len = sum(len(a.get_text(' ', strip=True)) for a in links)
    return text_len == 0 or link_len / text_len > 0.6


PERSON_RE = re.compile(
    r'^[А-ЯЁA-Z][а-яёa-z.\-]+(?: [А-ЯЁA-Z][а-яёa-z.\-]+){0,2}$'
)


class Converter:
    def __init__(self, mirror_root: str, project_root: str):
        self.site_root = os.path.join(mirror_root, 'imperium.lenin.ru', 'LENIN')
        self.project_root = project_root
        self.image_out = os.path.join(project_root, ASSET_IMAGE_DIR)
        self.copied_images: dict[str, str] = {}

    @staticmethod
    def as_person_name(raw: str) -> str:
        """Возвращает строку, если она похожа на имя автора, иначе ''."""
        candidate = re.sub(r'\s+', ' ', raw).strip(' .:,`"\'')
        if not 3 <= len(candidate) <= 40:
            return ''
        if not PERSON_RE.match(candidate):
            return ''
        # Одиночное слово — почти всегда не имя, а кусок заголовка;
        # исключение — записи вида «M.Nemirov», «А.Дугин».
        if ' ' not in candidate and '.' not in candidate:
            return ''
        return candidate

    # --- изображения ---

    def resolve_image(self, src: str, page_rel: str) -> str | None:
        """Копирует картинку в assets и возвращает путь ассета."""
        if not src or src.startswith(('data:', 'http://', 'https://', '//')):
            if not src.startswith(('http://imperium.lenin.ru', 'https://imperium.lenin.ru')):
                return None
            src = urlparse(src).path.split('/LENIN/', 1)[-1]

        rel = os.path.normpath(os.path.join(os.path.dirname(page_rel), unquote(src)))
        if rel.startswith('..'):
            return None
        if os.path.basename(rel).lower() in CHROME_IMAGES:
            return None
        if os.path.splitext(rel)[1].lower() not in IMAGE_EXTS:
            return None

        source_path = os.path.join(self.site_root, rel)
        if not os.path.isfile(source_path):
            return None

        if rel in self.copied_images:
            return self.copied_images[rel]

        name = flatten_name(rel)
        os.makedirs(self.image_out, exist_ok=True)
        shutil.copyfile(source_path, os.path.join(self.image_out, name))
        asset = f'{ASSET_IMAGE_DIR}/{name}'
        self.copied_images[rel] = asset
        return asset

    # --- разбор страницы ---

    def extract_text(self, body: Tag, page_rel: str) -> tuple[str, list[str]]:
        parts: list[str] = []
        images: list[str] = []

        def walk(node):
            if isinstance(node, NavigableString):
                value = str(node)
                if value.strip():
                    parts.append(value)
                elif value and not parts[-1:] == [' ']:
                    parts.append(' ')
                return
            if not isinstance(node, Tag):
                return
            if node.name in ('script', 'style', 'noscript', 'head', 'title'):
                return
            if node.name == 'img':
                asset = self.resolve_image(node.get('src', ''), page_rel)
                if asset:
                    images.append(asset)
                    parts.append(f'\n[img:{asset}]\n')
                return
            if node.name == 'table' and is_nav_table(node):
                return
            if node.name in BLOCK_TAGS:
                parts.append('\n')
            for child in node.children:
                walk(child)
            if node.name in BLOCK_TAGS:
                parts.append('\n')

        walk(body)
        return clean_text(''.join(parts)), images

    def parse(self, path: str):
        page_rel = os.path.relpath(path, self.site_root).replace(os.sep, '/')
        soup = BeautifulSoup(decode(open(path, 'rb').read()), 'lxml')
        body = soup.body or soup
        text, images = self.extract_text(body, page_rel)
        if len(text) < MIN_TEXT_LEN:
            return None

        heading = body.find(['h1', 'h2'])
        title = heading.get_text(' ', strip=True) if heading else ''
        if not title and soup.title:
            title = soup.title.get_text(' ', strip=True)
        title = re.sub(r'\s+', ' ', title).strip(' .:|')
        if not title:
            title = page_rel

        author = ''
        # Часто заголовок страницы — это имя автора, а настоящий
        # заголовок — первая строка текста.
        if self.as_person_name(title):
            first_line = text.split('\n', 1)[0].strip()
            if 3 <= len(first_line) <= 120:
                author, title = self.as_person_name(title), first_line

        for node in body.find_all(['h4', 'h3', 'small', 'b', 'i'], limit=6):
            if author:
                break
            candidate = self.as_person_name(node.get_text(' ', strip=True))
            if candidate and candidate != title:
                author = candidate

        # Заголовки вида "Дмитрий Горчев. Когда от нас ушли коммунисты"
        if not author:
            match = re.match(r'^(.{3,40}?)\.\s+(.{4,})$', title)
            if match and self.as_person_name(match.group(1)):
                author, title = self.as_person_name(match.group(1)), match.group(2)

        # «Большая Тюменская энциклопедия» Немирова живет в 27-м выпуске,
        # но это отдельный словарь из сотен статей.
        issue = re.match(r'^(\d+)(?:uzhas)?/', page_rel)
        if '/nemirov/' in page_rel:
            source = 'Большая Тюменская энциклопедия'
            author = 'Мирослав Немиров'
        elif issue:
            source = f'Выпуск {issue.group(1)}'
        elif page_rel.startswith('archive/'):
            source = 'Архивы'
        elif re.match(r'^lenin(\d+)\.html$', page_rel):
            number = re.match(r'^lenin(\d+)\.html$', page_rel).group(1)
            source = f'Выпуск {number}'
        else:
            source = 'ЛЕНИН'

        year_match = re.search(r'\b(19[89]\d|20[0-2]\d)\b', text[:2000])

        return {
            'id': None,
            'title': title[:200],
            'author': author,
            'source': source,
            'year': year_match.group(1) if year_match else '',
            'text': text,
            'url': urljoin(BASE_URL, page_rel),
            'cover_image': images[0] if images else '',
            'site': SITE,
        }

    def run(self):
        pages = []
        for root, _dirs, files in os.walk(self.site_root):
            for name in sorted(files):
                if name.lower().endswith(('.html', '.htm')):
                    pages.append(os.path.join(root, name))
        pages.sort()

        articles = []
        seen = set()
        for path in pages:
            article = self.parse(path)
            if not article:
                continue
            # Один и тот же текст лежит и в выпуске, и в архиве —
            # дубликаты отсекаем по содержимому.
            fingerprint = hashlib.sha1(article['text'].encode()).hexdigest()
            if article['url'] in seen or fingerprint in seen:
                continue
            seen.update({article['url'], fingerprint})
            article['id'] = ID_OFFSET + len(articles)
            articles.append(article)

        out_path = os.path.join(self.project_root, 'assets', 'lenin_articles.json')
        with open(out_path, 'w', encoding='utf-8') as handle:
            json.dump(articles, handle, ensure_ascii=False,
                      separators=(',', ':'))

        print(f'страниц просмотрено: {len(pages)}')
        print(f'статей сохранено:    {len(articles)} -> {out_path}')
        print(f'картинок скопировано: {len(self.copied_images)} -> {self.image_out}')


if __name__ == '__main__':
    mirror = sys.argv[1] if len(sys.argv) > 1 else '/home/ubuntu/lenin_mirror'
    project = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    Converter(mirror, project).run()
