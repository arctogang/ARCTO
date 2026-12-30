"""Собирает книги Дугина в assets/dugin_articles.json.

Каждая глава книги становится отдельной статьёй: source — название книги,
title — название главы, порядок глав задан возрастающими id.

Поддерживаются fb2, epub, txt и pdf (нужен pdftotext из poppler-utils).
Кладите файлы книг в папку books (по умолчанию ../books) и запускайте:

    python3 tools/dugin_converter.py [папка_с_книгами]
"""

import html
import json
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile

ID_OFFSET = 500000
SITE = 'dugin'
AUTHOR = 'Александр Дугин'
MIN_CHAPTER_LEN = 200

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'dugin_articles.json')
DEFAULT_BOOKS = os.path.join(ROOT, 'books')

FB2_NS = '{http://www.gribuser.ru/xml/fictionbook/2.0}'


def clean(text):
    text = html.unescape(text or '')
    text = text.replace('\xa0', ' ')
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()


def strip_tags(markup):
    markup = re.sub(r'(?is)<(script|style).*?</\1>', '', markup)
    markup = re.sub(r'(?i)</?(p|div|br|h[1-6]|li|tr)[^>]*>', '\n', markup)
    return clean(re.sub(r'<[^>]+>', '', markup))


def fb2_text(node):
    parts = []
    for p in node.iter():
        if p.tag in (f'{FB2_NS}p', f'{FB2_NS}subtitle'):
            chunk = clean(''.join(p.itertext()))
            if chunk:
                parts.append(chunk)
    return clean('\n\n'.join(parts))


def fb2_title(node):
    title = node.find(f'{FB2_NS}title')
    if title is None:
        return ''
    return clean(' '.join(' '.join(title.itertext()).split()))


def parse_fb2(path):
    """Главы fb2 — секции верхнего уровня внутри body."""
    root = ET.parse(path).getroot()
    body = root.find(f'{FB2_NS}body')
    if body is None:
        return '', []

    book = ''
    info = root.find(f'{FB2_NS}description/{FB2_NS}title-info/{FB2_NS}book-title')
    if info is not None:
        book = clean(''.join(info.itertext()))

    chapters = []
    for section in body.findall(f'{FB2_NS}section'):
        nested = section.findall(f'{FB2_NS}section')
        targets = nested if nested else [section]
        for part in targets:
            chapters.append((fb2_title(part), fb2_text(part)))
    if not chapters:
        chapters = [('', fb2_text(body))]
    return book, chapters


def parse_epub(path):
    """Главы epub — документы в порядке spine из OPF."""
    with zipfile.ZipFile(path) as zf:
        names = zf.namelist()
        opf_name = next((n for n in names if n.endswith('.opf')), None)
        if opf_name is None:
            return '', []
        opf = ET.fromstring(zf.read(opf_name))
        base = os.path.dirname(opf_name)

        ns = {
            'opf': 'http://www.idpf.org/2007/opf',
            'dc': 'http://purl.org/dc/elements/1.1/',
        }
        title_tag = opf.find('.//dc:title', ns)
        book = clean(title_tag.text) if title_tag is not None else ''

        hrefs = {}
        for item in opf.findall('.//opf:manifest/opf:item', ns):
            hrefs[item.get('id')] = item.get('href')

        chapters = []
        for ref in opf.findall('.//opf:spine/opf:itemref', ns):
            href = hrefs.get(ref.get('idref'))
            if not href:
                continue
            full = os.path.normpath(os.path.join(base, href)) if base else href
            full = full.replace(os.sep, '/')
            if full not in names:
                continue
            markup = zf.read(full).decode('utf-8', 'ignore')
            heading = re.search(r'(?is)<h[1-3][^>]*>(.*?)</h[1-3]>', markup)
            chapters.append((
                strip_tags(heading.group(1)) if heading else '',
                strip_tags(markup),
            ))
    return book, chapters


CHAPTER_RE = re.compile(
    r'^\s*((?:Глава|ГЛАВА|Часть|ЧАСТЬ|Раздел)\s+[^\n]{0,80})\s*$'
)


def split_plain(text):
    """Разрезает сплошной текст по строкам вида «Глава 1 ...»."""
    lines = text.split('\n')
    chapters = []
    title = ''
    buffer = []
    for line in lines:
        if CHAPTER_RE.match(line):
            if clean('\n'.join(buffer)):
                chapters.append((title, clean('\n'.join(buffer))))
            title = clean(line)
            buffer = []
        else:
            buffer.append(line)
    if clean('\n'.join(buffer)):
        chapters.append((title, clean('\n'.join(buffer))))
    return chapters


def parse_txt(path):
    with open(path, encoding='utf-8', errors='ignore') as f:
        return '', split_plain(clean(f.read()))


def parse_pdf(path):
    out = subprocess.run(
        ['pdftotext', '-enc', 'UTF-8', path, '-'],
        capture_output=True,
        text=True,
        check=True,
    )
    return '', split_plain(clean(out.stdout))


PARSERS = {
    '.fb2': parse_fb2,
    '.epub': parse_epub,
    '.txt': parse_txt,
    '.pdf': parse_pdf,
}


def convert(books_dir):
    articles = []
    next_id = ID_OFFSET

    for name in sorted(os.listdir(books_dir)):
        ext = os.path.splitext(name)[1].lower()
        parser = PARSERS.get(ext)
        if parser is None:
            continue

        path = os.path.join(books_dir, name)
        book, chapters = parser(path)
        book = book or clean(os.path.splitext(name)[0])

        index = 0
        for title, text in chapters:
            if len(text) < MIN_CHAPTER_LEN:
                continue
            index += 1
            articles.append({
                'id': next_id,
                'title': title or f'{book}. Глава {index}',
                'author': AUTHOR,
                'source': book,
                'year': f'глава {index}',
                'text': text,
                'url': '',
                'cover_image': '',
                'site': SITE,
            })
            next_id += 1
        print(f'{name}: {index} глав')

    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(articles, f, ensure_ascii=False)
    print(f'итого {len(articles)} глав -> {OUT}')


if __name__ == '__main__':
    convert(sys.argv[1] if len(sys.argv) > 1 else DEFAULT_BOOKS)
