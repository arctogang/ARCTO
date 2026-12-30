#!/usr/bin/env python3
"""Собирает библиотеку «Евразийское движение» (site=med) из зеркала med.org.ru.

Международное Евразийское Движение (med.org.ru / evrazia.org): ~4,5 тыс.
статей из Wayback. Картинки не берутся (с ними APK вырос бы на 100+ МБ).

    python3 tools/med_mirror.py      # tools/med_mirror/<id>.html
    python3 tools/med_converter.py

Результат: assets/med_articles.json.xz.
"""

from __future__ import annotations

from collections import Counter
import json
import lzma
import re
from pathlib import Path

from bs4 import BeautifulSoup, Comment, NavigableString

ROOT = Path(__file__).resolve().parent.parent
MIRROR = ROOT / 'tools/med_mirror'
OUTPUT = ROOT / 'assets/med_articles.json.xz'
ID_BASE = 1000000
BLOCKS = ['p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'tr',
          'blockquote', 'table', 'center', 'pre', 'ul', 'ol']
DATE = re.compile(r'^(\d{1,2}\.\d{1,2}\.(\d{4}))$|^(\d{4})$')
LOOSE_DATE = re.compile(r'^(\d{1,2}\.\d{1,2}\.\d{2}|[а-яё]+ \d{4} ?г?\.?|\d{4} ?г\.?)$', re.I)
RUBRIC_AUTHORS = {
    'Статьи Дугина': 'Александр Дугин', 'Интервью Дугина': 'Александр Дугин',
    'Выступления Дугина': 'Александр Дугин', 'Статьи Коровина': 'Валерий Коровин',
    'Интервью Коровина': 'Валерий Коровин', 'Выступления Коровина': 'Валерий Коровин',
}
NAME = re.compile(r'(?:[А-ЯЁA-Z]\.\s?){0,2}[А-ЯЁA-Z][а-яёa-z\-]+(?: [А-ЯЁA-Z][а-яёa-z\-]+){0,2}')
SUBHEAD = re.compile(r'^(\d[\d.\s]*|часть \d+.*|.{0,3}|[а-яё]+ \d{4}.*)$', re.I)
NO_AUTHOR_RUBRICS = {'Коммюнике', 'Партийные тексты', 'Партийная жизнь'}
RUBRIC_ALIASES = {
    'смиоевразии': 'СМИ о евразийстве', 'интервьюдугин': 'Интервью Дугина',
    'testi': 'На иностранных языках', 'texts': 'На иностранных языках',
    'texten': 'На иностранных языках', 'textes': 'На иностранных языках',
    'textos': 'На иностранных языках', 'геополитикатеррора': 'Геополитика террора',
}
MIN_RUBRIC = 5
GENERIC_TITLE = re.compile(r'^([\d.\s]+|№\s?\d+|[а-яё]+|Программные тексты|СМИ о .{0,12}|"?Евразийское [Оо]бозрение.{0,14})$')


def retitle(articles: list[dict]) -> None:
    """Заголовки вроде «№7», «статья» или общее название конференции
    заменяем первой строкой текста, исходный — первой строкой текста."""
    counts = Counter(a['title'] for a in articles)
    heads = Counter(l for a in articles for l in set(a['text'].split('\n\n')[:4]))
    rubrics = {norm(a['source']) for a in articles}
    for a in articles:
        if norm(a['author']) in rubrics:
            a['author'] = ''
    for a in articles:
        old = a['title']
        generic = bool(GENERIC_TITLE.match(old)) or old == a['source'] or norm(old) == norm(a['author'])
        if not generic and counts[old] < 3:
            continue
        skip = {norm(old), norm(a['author']), norm(a['source'])}
        lead = next((l for l in a['text'].split('\n\n')
                     if len(l) > 3 and norm(l) not in skip and counts[l] < 3 and heads[l] < 3
                     and not GENERIC_TITLE.match(l) and not NAME.fullmatch(l)
                     and norm(old) not in norm(l)[:len(norm(old)) + 1]), '')
        if not lead:
            continue
        if len(lead) > 110:
            lead = lead[:110].rsplit(' ', 1)[0] + '…'
        a['title'] = lead if generic else f'{old}: {lead}'
        if not a['text'].startswith(old):
            a['text'] = f'{old}\n\n{a["text"]}'
JUNK = re.compile(r'^(Релевантные ссылки|Архивы Евразии|Напечатать|Версия для печати)', re.I)


def decode(raw: bytes) -> str:
    try:
        return raw.decode('utf-8')
    except UnicodeDecodeError:
        return raw.decode('cp1251', 'replace')


def clean(s: str) -> str:
    return re.sub(r'[ \t\r\n\u00a0\u200b]+', ' ', s).strip()


def unquote(s: str) -> str:
    s = s.replace("''", '"').strip()
    if len(s) > 2 and s[0] == '"' and s[-1] == '"' and s.count('"') == 2:
        s = s[1:-1]
    return s.strip()


def norm(s: str) -> str:
    return re.sub(r'[\W_]+', '', s.lower().replace('ё', 'е'))


def central(html: str) -> str | None:
    m = re.search(r'<!-- central column -->(.*?)<!-- /central column -->', html, re.S)
    return m.group(1) if m else None


def convert(path: Path) -> dict | None:
    html = central(decode(path.read_bytes()))
    if not html:
        return None
    soup = BeautifulSoup(html, 'html.parser')
    head = soup.find('table', class_='page_title')
    if not head:
        return None
    raw_parts = [p for p in re.split(r'\s*\|\s*', clean(head.get_text(' '))) if p]
    # ''Известия'' — издание; длинная цитата в кавычках — подзаголовок.
    media = {unquote(p) for p in raw_parts
             if re.fullmatch(r"(''|\").{1,40}(''|\")", p) or p.startswith('Евразийское Обозрение')}
    quotes = {unquote(p) for p in raw_parts if re.match(r"(''|\")", p) and len(p) > 80}
    parts = [unquote(p) for p in raw_parts]
    head.decompose()
    year = ''
    if parts and DATE.match(parts[-1]):
        year = parts.pop()
    loose = [p for p in parts if LOOSE_DATE.match(p)]
    parts = [p for p in parts if not LOOSE_DATE.match(p)]
    if not year and loose:
        m = re.search(r'(\d{4})|\.(\d{2})$', loose[0])
        if m:
            year = m.group(1) or ('20' if int(m.group(2)) < 30 else '19') + m.group(2)
    # Только «Заголовок | дата» — рубрики нет.
    rubric = parts[0] if len(parts) > 1 else ''
    for c in soup.find_all(string=lambda s: isinstance(s, Comment)):
        c.extract()
    for tag in soup.find_all(['script', 'noscript', 'style', 'img', 'iframe', 'form']):
        tag.decompose()
    for td in soup.find_all('td', width=re.compile(r'^30%')):
        td.decompose()
    candidates = parts[1:] if rubric else parts
    lead = next((clean(l) for l in soup.stripped_strings if len(clean(l)) > 1), '')
    names = [c for c in candidates if c not in media | quotes and NAME.fullmatch(c)
             and rubric not in NO_AUTHOR_RUBRICS]
    others = [c for c in candidates if c not in names and c not in media | quotes]
    h4 = soup.find(['h4', 'h3', 'h2'])
    h4_text = unquote(clean(h4.get_text(' '))) if h4 else ''
    title = ''
    for c in others:
        if h4_text and norm(c) == norm(h4_text):
            title = c
    if not title and lead:
        title = next((c for c in others if norm(c) == norm(lead)), '')
    if not title and others:
        # В 2001–2002 гг. порядок «рубрика | автор | заголовок | тема»,
        # позже — «рубрика | издание/тема | заголовок».
        early = re.search(r'(\d{4})$', year) and int(year[-4:]) <= 2002
        title = others[0] if early and len(others) > 1 else others[-1]
    if not title and h4_text and not SUBHEAD.match(h4_text):
        title = h4_text
    if not title:
        return None
    if h4 and norm(h4_text) == norm(title):
        h4.decompose()
    source = next(iter(media), '') or next((c for c in others if c != title), '')
    subtitle = next(iter(quotes), '')
    if re.fullmatch(r'часть \d+', title, re.I):
        lead = next((l for l in soup.stripped_strings if len(l) > 3), '')
        title = f'{source or unquote(clean(lead))}, {title}'
    author = RUBRIC_AUTHORS.get(rubric, '') or (names[0] if names else '')
    sign = soup.find('div', align=re.compile('right', re.I))
    if sign and sign.find('b'):
        name = clean(sign.find('b').get_text(' ')).strip(' ,')
        if NAME.fullmatch(name) and (not author or author.split()[-1].lower() in name.lower()):
            author = name
    for br in soup.find_all('br'):
        br.replace_with(NavigableString('\n'))
    for s in soup.find_all(string=True):
        if '\n' in s:
            s.replace_with(NavigableString(re.sub(r'[\r\n]+', ' ', str(s))))
    for tag in soup.find_all(BLOCKS):
        tag.insert_before(NavigableString('\n'))
        tag.insert_after(NavigableString('\n'))
    lines = [clean(l) for l in soup.get_text('').split('\n')]
    lines = [l for l in lines if l and not JUNK.match(l)]
    if lines and author and clean(lines[0]) == author:
        lines = lines[1:]
    out = []
    for line in lines:
        if not out or out[-1] != line:
            out.append(line)
    text = '\n\n'.join(out)
    if len(text) < 200:
        return None
    if subtitle:
        text = f'{subtitle}\n\n{text}'
    if source:
        text = f'{source}\n\n{text}'
    d = re.fullmatch(r'(\d{1,2})\.(\d{1,2})\.(\d{4})', year)
    if d:
        year = f'{int(d[1]):02d}.{int(d[2]):02d}.{d[3]}'
    m = DATE.match(year)
    return {
        'id': ID_BASE + int(path.stem),
        'title': title,
        'author': author,
        'source': rubric or 'Материалы',
        'year': year if (m and m.group(1)) else (m.group(3) if m else year),
        'text': text,
        'url': f'http://med.org.ru/article/{path.stem}',
        'cover_image': '',
        'site': 'med',
    }


def main() -> None:
    articles = []
    rubrics: dict[str, str] = {}
    seen: set[tuple[str, str]] = set()
    for path in sorted(MIRROR.glob('*.html'), key=lambda p: int(p.stem)):
        try:
            a = convert(path)
        except Exception as e:  # noqa: BLE001
            print('fail', path.name, e)
            a = None
        if a:
            a['source'] = RUBRIC_ALIASES.get(norm(a['source']), a['source'])
            # «Хроника Евразийства» и «Хроника евразийства» — одна рубрика.
            a['source'] = rubrics.setdefault(a['source'].lower(), a['source'])
            key = (norm(a['title']), norm(a['text'][:300]))
            if key in seen:
                continue
            seen.add(key)
            articles.append(a)
    articles = [a for a in articles if a['source'] != 'Фотогалереи']
    retitle(articles)
    sizes = Counter(a['source'] for a in articles)
    for a in articles:
        if sizes[a['source']] < MIN_RUBRIC:
            a['source'] = 'Материалы'
    data = json.dumps(articles, ensure_ascii=False).encode('utf-8')
    OUTPUT.write_bytes(lzma.compress(data, format=lzma.FORMAT_XZ, preset=6 | lzma.PRESET_EXTREME))
    print(f'{len(articles)} статей, {len(data) // 1024} КБ json, {OUTPUT.stat().st_size // 1024} КБ xz')


if __name__ == '__main__':
    main()
