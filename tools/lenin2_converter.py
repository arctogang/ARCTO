#!/usr/bin/env python3
"""Конвертер архивов barsuk.lenin.ru, imperium.lenin.ru/EOWN и /UR-REALIST.

Зеркала: tools/lenin2_mirror/ (wget -r -np, без аудио/видео/архивов).
Обход идёт от главной страницы по ссылкам в порядке их появления, так что
тексты стоят в порядке оглавлений. Результат: assets/<site>_articles.json.xz
и картинки assets/images/<site>/*.webp.
"""
import json
import lzma
import re
from collections import Counter
from pathlib import Path
from urllib.parse import urljoin, urlparse

from bs4 import BeautifulSoup, Comment, NavigableString
from PIL import Image

ROOT = Path(__file__).resolve().parent
MIRROR = ROOT / 'lenin2_mirror'
ASSETS = ROOT.parent / 'assets'
MAX_WIDTH = 600
BLOCKS = ['p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'tr', 'pre',
          'blockquote', 'center', 'dd', 'dt', 'table', 'ul', 'ol', 'hr']
NAV_WORDS = re.compile(r'оглавлени|назад|на главную|^\s*(back|home|вверх)\s*$', re.I)

SITES = {
    'barsuk': {
        'base': 'http://barsuk.lenin.ru/',
        'id': 1100000,
        'skip': re.compile(r'KARYAKA|mailto|-eng|english', re.I),
    },
    'eown': {
        'base': 'http://imperium.lenin.ru/EOWN/',
        'id': 1200000,
        'skip': re.compile(r'-eng|english|guest', re.I),
    },
    'urrealist': {
        'base': 'http://imperium.lenin.ru/UR-REALIST/',
        'id': 1300000,
        'skip': re.compile(r'-eng|english|zakaz|stores|go\.html', re.I),
    },
}

EOWN_ISSUES = {
    1: ('№1', '1997'), 2: ('№2', '1997'), 3: ('№3 · Война', '1997'),
    4: ('№4 · Оптимизм', '1998'), 5: ('№5 · Ненависть', '1998'),
    6: ('№6 · Ур-реализм', '1999'), 7: ('№7 · Ленин', '2000'),
}
UR_FOLDERS = {
    'July2000': ('Июль 2000', '2000'), 'Nov2000': ('Ноябрь 2000', '2000'),
    'Oct2001': ('Октябрь 2001', '2001'), 'MP3': ('Альбомы', ''),
}


def local(url: str) -> Path:
    p = urlparse(url)
    path = re.sub(r'/+', '/', p.path)
    if path.endswith('/'):
        path += 'index.html'
    return MIRROR / p.netloc / path.lstrip('/')


COMMON_BIGRAMS = ('ст', 'но', 'то', 'на', 'ен', 'ов', 'ни', 'ра', 'во', 'ко', 'пр', 'ал', 'ре', 'ер')


def decode(raw: bytes) -> str:
    best, score = '', -1
    for enc in ('koi8-r', 'cp1251', 'utf-8'):
        try:
            text = raw.decode(enc)
        except UnicodeDecodeError:
            continue
        low = text.lower()
        s = sum(low.count(b) for b in COMMON_BIGRAMS) - 3 * len(re.findall(r'[а-яё][А-ЯЁ]', text))
        if s > score:
            best, score = text, s
    return best or raw.decode('koi8-r', 'replace')


def fix_swapped(text: str) -> str:
    """Фрагменты в чужой кодировке («мАУС нЙМШЛП» → «Даша Милько»)."""
    def repl(m: re.Match) -> str:
        frag = m.group(0)
        for a, b in (('koi8-r', 'cp1251'), ('cp1251', 'koi8-r')):
            try:
                alt = frag.encode(a).decode(b)
            except UnicodeError:
                continue
            if len(re.findall(r'[а-яё][А-ЯЁ]', alt)) < len(re.findall(r'[а-яё][А-ЯЁ]', frag)):
                return alt
        return frag
    return re.sub(r'[А-Яа-яЁё][А-Яа-яЁё ,.!?-]*[а-яё][А-ЯЁ][А-Яа-яЁё ,.!?-]*', repl, text)


def read(path: Path) -> BeautifulSoup:
    return BeautifulSoup(fix_swapped(decode(path.read_bytes())), 'html.parser')


def clean(s: str) -> str:
    s = s.replace('\xa0', ' ').replace('\u00ad', '')
    return re.sub(r'[ \t]+', ' ', s).strip()


def one_line(s: str) -> str:
    parts = [clean(p) for p in re.split(r'[\r\n]+', s)]
    return ' · '.join(p for p in parts if p)[:140].strip(' ·')


SHOP = re.compile(r'multicards|заказ\w* товары|товары УР-РЕАЛИСТа|English version|You may order|'
                  r'Credit cards|возможность купить|^Объявление:', re.I)


def cyr_ratio(s: str) -> float:
    letters = re.findall(r'[A-Za-zА-Яа-яЁё]', s)
    return sum(1 for c in letters if c > 'z') / max(1, len(letters))


def crawl(site: str) -> list[str]:
    cfg = SITES[site]
    base, order, queue, seen = cfg['base'], [], [cfg['base'] + 'index.html'], set()
    while queue:
        url = queue.pop(0)
        key = re.sub(r'/+', '/', urlparse(url).path).lower()
        if key in seen:
            continue
        seen.add(key)
        path = local(url)
        if not path.exists():
            continue
        order.append(url)
        soup = read(path)
        for a in soup.find_all('a', href=True):
            href = urljoin(url, a['href'].strip()).split('#')[0]
            if not href.startswith(base) and not href.startswith(base.replace('http://', 'http://www.')):
                continue
            if not re.search(r'(\.html?|/)$', href, re.I) or cfg['skip'].search(href):
                continue
            queue.append(href)
    return order


def image_use(site: str, pages: list[str]) -> Counter:
    used = Counter()
    for url in pages:
        soup = read(local(url))
        for img in {urljoin(url, i.get('src', '')) for i in soup.find_all('img')}:
            used[img] += 1
    return used


class Images:
    def __init__(self, site: str, common: Counter):
        self.site, self.common, self.cache = site, common, {}
        self.dir = ASSETS / 'images' / site
        self.dir.mkdir(parents=True, exist_ok=True)

    def save(self, url: str, full: str | None) -> str | None:
        if self.common[url] >= 4:
            return None
        key = (url, full)
        if key in self.cache:
            return self.cache[key]
        result = None
        try:
            im = Image.open(local(url))
            im.seek(0)
            if im.width >= 70 and im.height >= 60:
                if full and im.width < 300 and local(full).exists() and \
                        local(full).stat().st_size < 8_000_000:
                    try:
                        big = Image.open(local(full))
                        big.seek(0)
                        im = big
                    except Exception:
                        pass
                im = im.convert('RGB')
                width = 480 if self.site == 'barsuk' else MAX_WIDTH
                if im.width > width:
                    im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
                rel = urlparse(url).path.lower()
                name = re.sub(r'[^a-z0-9]+', '_', rel.rsplit('.', 1)[0]).strip('_')[-60:] + '.webp'
                im.save(self.dir / name, 'WEBP', quality=62 if self.site == 'barsuk' else 70, method=6)
                result = f'assets/images/{self.site}/{name}'
        except Exception:
            result = None
        self.cache[key] = result
        return result


def site_of(url: str) -> str:
    return next(k for k, v in SITES.items() if url.startswith(v['base']))


def norm(s: str) -> str:
    return re.sub(r'[\W_]+', '', s.lower().replace('ё', 'е'))


def page(url: str, images: Images) -> dict | None:
    soup = read(local(url))
    title_tag = one_line(soup.title.get_text(' ')) if soup.title else ''
    body = soup.body or soup
    for c in body.find_all(string=lambda s: isinstance(s, Comment)):
        c.extract()
    for tag in body.find_all(['script', 'noscript', 'style', 'form', 'title', 'embed', 'object']):
        tag.decompose()
    title = ''
    for h in body.find_all(['h1', 'h2', 'h3']):
        t = one_line(h.get_text('\n'))
        if 2 < len(t) < 140:
            title = t
            h.decompose()
            break
    title = title or title_tag
    if re.fullmatch(r'(\S ){3,}\S', title):
        title = title.replace(' ', '')
    m = re.search(r'/(\d\d)/(index\.html)?$', url)
    if m:
        title = f'Барсук №{int(m.group(1))} · оглавление и от редакции'
    author = ''
    for p in body.find_all(['p', 'div'], align=re.compile('right', re.I)):
        b = p.find('b')
        if b and 3 < len(clean(b.get_text(' '))) < 50:
            author = re.sub(r'\s+', ' ', b.get_text(' ')).strip(' ,.')
            break
    if title.startswith('Барсук №'):
        author = ''
    # Навигация «назад, к оглавлению» и кнопки.
    for a in body.find_all('a', href=True):
        if a.parent is None:
            continue
        t = clean(a.get_text(' '))
        if NAV_WORDS.search(t) or (not t and a.find('img') and images.common[urljoin(url, a.find('img').get('src', ''))] >= 4):
            box = a.find_parent('table')
            if box and len(clean(box.get_text(' '))) < 80:
                box.decompose()
            else:
                a.decompose()
    for img in body.find_all('img'):
        src = urljoin(url, img.get('src', ''))
        parent_a = img.find_parent('a', href=True)
        full = urljoin(url, parent_a['href']) if parent_a and re.search(
            r'\.(jpe?g|gif|png)$', parent_a['href'], re.I) else None
        asset = images.save(src, full) if src.startswith(SITES[images.site]['base'].split('/')[0] + '//' + urlparse(SITES[images.site]['base']).netloc) or urlparse(src).netloc in ('barsuk.lenin.ru', 'imperium.lenin.ru') else None
        img.replace_with(NavigableString(f'\n[img:{asset}]\n' if asset else ''))
    for br in body.find_all('br'):
        br.replace_with(NavigableString('\n'))
    for pre in body.find_all('pre'):
        pre.insert_before(NavigableString('\n'))
        for s in pre.find_all(string=True):
            s.replace_with(NavigableString(str(s).replace('\n', '\x00')))
    for s in body.find_all(string=True):
        if '\n' in s and not s.strip().startswith('[img:'):
            s.replace_with(NavigableString(re.sub(r'[\r\n]+', ' ', str(s))))
    for tag in body.find_all(BLOCKS):
        tag.insert_before(NavigableString('\n'))
        tag.insert_after(NavigableString('\n'))
    raw = body.get_text('').replace('\x00', '\n')
    lines = [clean(l) for l in raw.split('\n')]
    lines = [l for l in lines if l and not re.fullmatch(r'[-=_*~. ]+', l) and not SHOP.search(l)
             and not re.fullmatch(r'(назад,?\s*)?(к|в) оглавлени\w*\.?', l, re.I)]
    out, prev = [], None
    for line in lines:
        if line != prev:
            out.append(line)
        prev = line
    if out and norm(out[0]) == norm(title):
        out = out[1:]
    text = '\n\n'.join(out)
    plain = re.sub(r'\[img:[^\]]+\]', '', text)
    if len(plain) < 120 and '[img:' not in text:
        return None
    if cyr_ratio(plain) < 0.4 and site_of(url) != 'barsuk' or re.fullmatch(r'[\d ]+', title):
        return None
    return {'title': title, 'title_tag': title_tag, 'author': author, 'text': text}


def rubric(site: str, url: str) -> tuple[str, str]:
    path = re.sub(r'/+', '/', urlparse(url).path)
    if site == 'barsuk':
        m = re.match(r'/(\d\d)/', path)
        return (f'№{int(m.group(1))}', '') if m else ('Разное', '')
    if site == 'eown':
        m = re.search(r'eown(\d)', path)
        return EOWN_ISSUES[int(m.group(1))] if m else ('Разное', '')
    m = re.match(r'/UR-REALIST/([^/]+)/', path)
    return UR_FOLDERS.get(m.group(1), ('Каталог', '')) if m else ('Каталог', '')


def convert(site: str) -> None:
    cfg = SITES[site]
    pages = crawl(site)
    images = Images(site, image_use(site, pages))
    for f in images.dir.glob('*.webp'):
        f.unlink()
    articles, seen = [], set()
    issue_order = []
    for url in pages:
        r = rubric(site, url)
        if r[0] not in issue_order:
            issue_order.append(r[0])
    for url in pages:
        art = page(url, images)
        if not art:
            continue
        sig = norm(art['text'])[:400]
        if sig in seen:
            continue
        seen.add(sig)
        source, year = rubric(site, url)
        articles.append({
            'id': 0, 'title': art['title'], 'title_tag': art['title_tag'], 'author': art['author'], 'source': source,
            'year': year, 'text': art['text'], 'url': url, 'cover_image': '', 'site': site,
            '_k': _issue_key(source) if site != 'urrealist' else issue_order.index(source),
        })
    counts = Counter(a['title'] for a in articles)
    heads = Counter(l for a in articles if counts[a['title']] > 1
                    for l in set(a['text'].split('\n\n')[:12]))
    for a in articles:
        tag = a.pop('title_tag')
        if a['title'] and counts[a['title']] < 2:
            continue
        old = a['title']
        if old and len(old.split()) <= 4 and not a['author']:
            a['author'] = old
        paras = [l for l in a['text'].split('\n\n')[:12] if not l.startswith('[img:')]
        first = next((l for l in paras if 3 < len(l) < 100 and heads[l] == 1), '') or \
            next((l for l in paras if 3 < len(l) < 100), '')
        if first and len(first) < 25 and first in paras and paras.index(first) > 0:
            prev = paras[paras.index(first) - 1]
            if len(prev) < 60:
                first = f'{prev} · {first}'
        if tag and counts.get(tag, 0) == 0 and norm(tag) != norm(old) and cyr_ratio(tag) > 0.4:
            a['title'] = tag
        elif first:
            a['title'] = first
        a['title'] = a['title'] or 'Без названия'
    articles.sort(key=lambda a: a['_k'])
    for i, a in enumerate(articles):
        a['id'] = cfg['id'] + i
        del a['_k']
    out = ASSETS / f'{site}_articles.json.xz'
    data = json.dumps(articles, ensure_ascii=False).encode('utf-8')
    out.write_bytes(lzma.compress(data, format=lzma.FORMAT_XZ, preset=6 | lzma.PRESET_EXTREME))
    used = set(re.findall(r'\[img:([^\]]+)\]', '\n'.join(a['text'] for a in articles)))
    for f in images.dir.glob('*.webp'):
        if f'assets/images/{site}/{f.name}' not in used:
            f.unlink()
    size = sum(f.stat().st_size for f in images.dir.glob('*.webp'))
    print(f'{site}: {len(articles)} текстов, {len(used)} картинок ({size // 1024} КБ), '
          f'{out.stat().st_size // 1024} КБ, рубрики {Counter(a["source"] for a in articles)}')


def _issue_key(source: str) -> int:
    m = re.match(r'№(\d+)', source)
    return int(m.group(1)) if m else 99


if __name__ == '__main__':
    import sys
    for s in sys.argv[1:] or SITES:
        convert(s)
