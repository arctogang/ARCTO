#!/usr/bin/env python3
"""Собирает библиотеку «Элементы» (site=elements) из зеркала elements.lenin.ru.

«Элементы. Евразийское обозрение» — 9 номеров журнала. Оглавление каждого
номера (elemN.htm) задаёт порядок статей, рубрику и автора; иллюстрации
статей пережимаются в WebP и вставляются маркерами [img:...].

    wget -r -l 6 -np -nH -e robots=off -P tools/elements_mirror http://elements.lenin.ru/
    python3 tools/elements_converter.py

Результат: assets/elements_articles.json.xz и assets/images/elements/*.webp.
"""

from __future__ import annotations

import json
import lzma
import re
from pathlib import Path

from bs4 import BeautifulSoup, Comment, NavigableString
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
MIRROR = ROOT / 'tools/elements_mirror'
ASSET_DIR = ROOT / 'assets/images/elements'
OUTPUT = ROOT / 'assets/elements_articles.json.xz'
ID_BASE = 900000
MAX_WIDTH = 700
SOURCE_URL = 'http://elements.lenin.ru/'

# Годы выхода номеров (1992–1998).
YEARS = {1: '1992', 2: '1992', 3: '1993', 4: '1993', 5: '1994',
         6: '1995', 7: '1996', 8: '1997', 9: '1998'}

NAV_IMG = re.compile(r'^\d+a[bhn]\.gif$|^index\d*|^l[aerv]+_\d|^banner|^indexhelp', re.I)
COUNTER = re.compile(r'rambler|list\.ru|stars\.ru|top100|counter', re.I)
BLOCKS = ['p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'tr',
          'blockquote', 'table', 'center', 'pre', 'dd', 'dt']
SPACED = re.compile(r'^(?:\S\s+){2,}\S$')


def read(path: Path) -> BeautifulSoup:
    return BeautifulSoup(path.read_bytes().decode('cp1251', 'replace'), 'html.parser')


def clean(s: str) -> str:
    return re.sub(r'[ \t\r\n\u00a0\u200b]+', ' ', s).strip()


def despace(s: str) -> str:
    """«к о н с е р в а т и в н а я   р е в о л ю ц и я» → «Консервативная революция»."""
    s = re.sub(r'[ \t]*[\r\n]+[ \t]*', ' ', s).replace('\u00a0', '  ').strip()
    tokens = clean(s).split()
    if not SPACED.match(clean(s)) and \
            sum(len(t) == 1 for t in tokens) < 0.7 * max(len(tokens), 1):
        return clean(s)
    words = [w.replace(' ', '') for w in re.split(r'\s{2,}', s) if w.strip()]
    if len(words) == 1 and len(words[0]) > 14 and ' ' in clean(s):
        words = [words[0]]
    out = ' '.join(words).lower()
    return out[:1].upper() + out[1:]


def issue_titles() -> dict[int, str]:
    soup = read(MIRROR / 'index.htm')
    titles = {}
    for a in soup.find_all('a', href=True):
        m = re.fullmatch(r'elem(\d)\.htm', a['href'], re.I)
        text = clean(a.get_text(' '))
        if m and text:
            titles[int(m.group(1))] = text
    return titles


def issue_contents(n: int) -> list[dict]:
    soup = read(MIRROR / f'elem{n}.htm')
    items, seen = [], set()
    for a in soup.find_all('a', href=True):
        href = a['href'].split('#')[0].strip()
        if not re.fullmatch(rf'{n}\w+\.htm', href, re.I) or href.lower() in seen:
            continue
        seen.add(href.lower())
        block = a.find_parent(['h2', 'h3', 'h4', 'p', 'td']) or a.parent
        author = ''
        link_text = clean(a.get_text(' '))
        for i in block.find_all('i'):
            if i in a.descendants:
                continue
            t = clean(i.get_text(' '))
            if a in i.descendants:
                t = clean(t.replace(link_text, ''))
            t = t.strip('"«»—- ')
            if 3 < len(t) < 50 and not re.search(r'[.:!?]$', t):
                author = t
                break
        rubric = ''
        for tt in a.find_all_previous('tt'):
            t = despace(tt.get_text(' '))
            if t and t.lower() not in ('досье', 'выпуск') and not t.lower().startswith('выпуск'):
                rubric = t
                break
        title = unquote(link_text)
        items.append({'file': href, 'title': title, 'author': author, 'rubric': rubric})
    return items


def unquote(title: str) -> str:
    if len(title) > 2 and title[0] in '"«' and title[-1] in '"»' and \
            sum(title.count(q) for q in '"«»') == 2:
        title = title[1:-1].strip()
    if title.isupper():
        title = title[:1] + title[1:].lower()
    return title


def save_image(src: str, cache: dict[str, str | None]) -> str | None:
    name = Path(src.split('?')[0]).name
    if src.startswith('http') or NAV_IMG.search(name):
        return None
    if name in cache:
        return cache[name]
    path = MIRROR / 'images' / name
    if not path.exists():
        matches = [p for p in (MIRROR / 'images').iterdir() if p.name.lower() == name.lower()]
        path = matches[0] if matches else None
    result = None
    if path:
        try:
            im = Image.open(path)
            im.seek(0)
            im = im.convert('RGB')
            if im.width >= 80 and im.height >= 60:
                if im.width > MAX_WIDTH:
                    im = im.resize((MAX_WIDTH, round(im.height * MAX_WIDTH / im.width)))
                ASSET_DIR.mkdir(parents=True, exist_ok=True)
                out = ASSET_DIR / (re.sub(r'[^a-z0-9_-]+', '_', path.stem.lower()) + '.webp')
                im.save(out, 'WEBP', quality=72, method=6)
                result = f'assets/images/elements/{out.name}'
        except Exception:
            result = None
    cache[name] = result
    return result


def norm(s: str) -> str:
    return re.sub(r'[\W_]+', '', s.lower().replace('ё', 'е'))


def article_text(path: Path, title: str, cache: dict) -> tuple[str, str]:
    soup = read(path)
    body = soup.body or soup
    rubric = ''
    bar = body.find('table')
    if bar and bar.find('tt') and len(clean(bar.get_text(' '))) < 80:
        rubric = despace(bar.find('tt').get_text(' '))
    for c in body.find_all(string=lambda s: isinstance(s, Comment)):
        c.extract()
    for tag in body.find_all(['script', 'noscript', 'style']):
        tag.decompose()
    # Верхняя чёрная плашка с рубрикой и нижняя навигация ←/номер/→.
    for table in body.find_all('table'):
        if table.find('a', href=re.compile(r'^elem\d\.htm|index\.htm', re.I)) or \
                table.find('img', src=COUNTER) or table.find('a', href=COUNTER):
            table.decompose()
    first = body.find('table')
    if first and first.get('bgcolor', '').lower() == '#000000' and len(clean(first.get_text(' '))) < 60:
        first.decompose()
    for img in body.find_all('img'):
        asset = save_image(img.get('src', ''), cache)
        marker = NavigableString(f'\n[img:{asset}]\n' if asset else '')
        # Картинки с align=left/right обтекались текстом: ставим их перед абзацем.
        para = img.find_parent(['p', 'blockquote', 'li', 'dd'])
        if para and asset:
            para.insert_before(marker)
            img.decompose()
        else:
            img.replace_with(marker)
    for br in body.find_all('br'):
        br.replace_with(NavigableString('\n'))
    for s in body.find_all(string=True):
        if '\n' in s and not s.strip().startswith('[img:'):
            s.replace_with(NavigableString(re.sub(r'[\r\n]+', ' ', str(s))))
    for tag in body.find_all(BLOCKS):
        tag.insert_before(NavigableString('\n'))
        tag.insert_after(NavigableString('\n'))
    lines = [clean(l) for l in body.get_text('').split('\n')]
    lines = [l for l in lines if l and not COUNTER.search(l)]
    # Заголовок уже есть в карточке: убираем его из начала текста.
    target, acc = norm(title), ''
    for i, line in enumerate(lines[:4]):
        if line.startswith('[img:'):
            continue
        acc += norm(line)
        if acc and acc == target:
            lines = [l for j, l in enumerate(lines) if j > i or l.startswith('[img:')]
            break
        if not target.startswith(acc):
            break
    out, prev = [], None
    for line in lines:
        # Буквица отдельным тегом: «ВРоссии» → «В России».
        line = re.sub(r'^([А-ЯЁA-Z])(?=[А-ЯЁA-Z][а-яёa-z])', r'\1 ', line)
        if line != prev:
            out.append(line)
        prev = line
    # Картинка посреди предложения (обтекаемая таблица): склеиваем абзац,
    # картинку ставим перед ним.
    i = 1
    while i < len(out) - 1:
        if out[i].startswith('[img:') and not out[i - 1].startswith('[img:') and \
                re.search(r'[^.!?:…»"]$', out[i - 1]) and re.match(r'[a-zа-яё]', out[i + 1]):
            out[i - 1:i + 2] = [out[i], f'{out[i - 1]} {out[i + 1]}']
        i += 1
    return '\n\n'.join(out), rubric


def main() -> None:
    titles = issue_titles()
    cache: dict[str, str | None] = {}
    articles = []
    for n in range(1, 10):
        source = f'№{n} · {titles.get(n, "")}'.rstrip(' ·')
        for k, item in enumerate(issue_contents(n)):
            path = MIRROR / item['file']
            if not path.exists():
                path = next((p for p in MIRROR.iterdir() if p.name.lower() == item['file'].lower()), None)
            if not path:
                continue
            text, rubric = article_text(path, item['title'], cache)
            rubric = rubric or item['rubric']
            if item['title'].lower().startswith('библиотека'):
                rubric = ''
            if rubric:
                text = f"{rubric}\n\n{text}"
            articles.append({
                'id': ID_BASE + n * 1000 + k,
                'title': item['title'],
                'author': item['author'],
                'source': source,
                'year': YEARS[n],
                'text': text,
                'url': SOURCE_URL + path.name,
                'cover_image': '',
                'site': 'elements',
            })
    data = json.dumps(articles, ensure_ascii=False).encode('utf-8')
    OUTPUT.write_bytes(lzma.compress(data, format=lzma.FORMAT_XZ, preset=6 | lzma.PRESET_EXTREME))
    used = set(re.findall(r'\[img:([^\]]+)\]', '\n'.join(a['text'] for a in articles)))
    for f in ASSET_DIR.glob('*.webp'):
        if f'assets/images/elements/{f.name}' not in used:
            f.unlink()
    print(f'{len(articles)} статей, {len(used)} картинок, {OUTPUT.stat().st_size // 1024} КБ')


if __name__ == '__main__':
    main()
