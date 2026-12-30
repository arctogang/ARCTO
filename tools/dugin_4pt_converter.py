"""Разбор PDF «Четвертая политическая теория» А. Дугина на главы.

Каждая глава книги становится отдельной статьёй библиотеки dugin_4pt.
Запуск: python3 tools/dugin_4pt_converter.py <файл.pdf>
"""

import json
import os
import re
import sys

from pypdf import PdfReader

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'dugin_4pt_articles.json')

ID_OFFSET = 500000
SITE = 'dugin_4pt'
AUTHOR = 'Александр Дугин'
BOOK = 'Четвертая политическая теория'

FIRST_PAGE = 4
LAST_PAGE = 346

CHAPTER_RE = re.compile(r'^\s*Глава\s*[\d\s]+\s*$')
PART_RE = re.compile(r'^\s*Часть\s*\d+\s*$')
RUNNING_RE = re.compile(r'^Dugin_4Teoriya.*Page\s*\d+\s*$')
PAGENUM_RE = re.compile(r'^\d{1,3}$')
SHORT_LINE = 48


def clean_lines(page: str) -> list[str]:
    out = []
    for line in page.split('\n'):
        line = line.rstrip()
        if not line.strip():
            continue
        if RUNNING_RE.match(line.strip()):
            continue
        if PAGENUM_RE.match(line.strip()):
            continue
        out.append(line.strip())
    return out


def join_paragraphs(lines: list[str]) -> str:
    paragraphs: list[str] = []
    current = ''
    for line in lines:
        if line.endswith('-'):
            current += line[:-1]
            continue
        current += line
        if len(line) < SHORT_LINE:
            paragraphs.append(current.strip())
            current = ''
        else:
            current += ' '
    if current.strip():
        paragraphs.append(current.strip())
    return '\n\n'.join(p for p in paragraphs if p)


def main() -> None:
    src = sys.argv[1]
    reader = PdfReader(src)
    pages = [p.extract_text() or '' for p in reader.pages]

    chapters: list[dict[str, object]] = []
    current: dict[str, object] | None = None
    part = 'Предисловие'
    buffer: list[str] = []

    def flush() -> None:
        if current is None:
            return
        current['lines'] = list(buffer)
        chapters.append(current)

    current = {'title': 'Четвертая политическая теория: быть или не быть?',
               'part': 'Предисловие'}

    for page in pages[FIRST_PAGE:LAST_PAGE]:
        lines = clean_lines(page)
        index = 0
        while index < len(lines):
            line = lines[index]
            if PART_RE.match(line):
                name = [line]
                index += 1
                while index < len(lines) and not CHAPTER_RE.match(lines[index]):
                    name.append(lines[index])
                    index += 1
                part = '{}. {}'.format(name[0], ' '.join(name[1:]))
                continue
            if CHAPTER_RE.match(line):
                flush()
                buffer = []
                number = re.sub(r'\s+', '', line.replace('Глава', ''))
                title = lines[index + 1] if index + 1 < len(lines) else ''
                index += 2
                # Длинные названия глав разбиты на две строки, продолжение
                # начинается со строчной буквы или союза.
                while (index < len(lines)
                       and len(lines[index]) < SHORT_LINE
                       and lines[index][:1].islower()):
                    title = '{} {}'.format(title.strip(), lines[index])
                    index += 1
                current = {
                    'title': 'Глава {}. {}'.format(number, title.strip()),
                    'part': part,
                }
                continue
            buffer.append(line)
            index += 1
    flush()

    articles = []
    for offset, chapter in enumerate(chapters):
        text = join_paragraphs(chapter['lines'])
        articles.append({
            'id': ID_OFFSET + offset,
            'title': chapter['title'],
            'author': AUTHOR,
            'source': chapter['part'],
            'year': BOOK,
            'text': text,
            'url': '',
            'cover_image': '',
            'site': SITE,
        })

    with open(OUT, 'w', encoding='utf-8') as handle:
        json.dump(articles, handle, ensure_ascii=False)

    for article in articles:
        print(article['id'], article['source'], '|', article['title'],
              len(article['text']))
    print('глав:', len(articles), '->', OUT)


if __name__ == '__main__':
    main()
