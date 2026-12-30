"""Боевой устав по подготовке и ведению общевойскового боя, часть 3 (2005).

Markdown-выгрузка PDF (+ рисунки из tools/bu3_figures.py) -> assets/bu3_articles.json.xz: каждая статья (раздел
главы) и каждое приложение — отдельный текст, главы — фильтры.

    python tools/bu3_converter.py
"""
from __future__ import annotations

import argparse
import json
import lzma
import math
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'tools' / 'bu3_source' / '2005_bu3.md'
OUTPUT = ROOT / 'assets' / 'bu3_articles.json.xz'
FIGURES = ROOT / 'tools' / 'bu3_figures.json'
FIRST_ID = 800000
AUTHOR = 'Министерство обороны РФ'

ORDINALS = ['первая', 'вторая', 'третья', 'четвертая', 'пятая', 'шестая',
            'седьмая', 'восьмая', 'девятая', 'десятая']
CHAPTER = re.compile(r'^Глава (' + '|'.join(ORDINALS) + r')$')
APPENDIX = re.compile(r'^ПРИЛОЖЕНИЕ (\d+)$')
SECTION = re.compile(r'^(\d{1,2})\. ([А-ЯЁ].*)$')
PAGE = re.compile(r'^\d{1,3}$')
SPACED = re.compile(r'(?:(?<!\S)[А-Яа-яЁёA-Za-z] ){3,}[А-Яа-яЁёA-Za-z](?!\S)')
WORD = re.compile(r'[а-яё]+')
TYPOS = {'НАСТУПЛЕНИ': 'НАСТУПЛЕНИЕ'}
CAPTION = re.compile(r'^Рис\.?\s*(\d+)', re.I)
IMG = '[img:'


def sentence_case(s: str) -> str:
    s = s.strip()
    return s[:1].upper() + s[1:].lower() if s.isupper() else s


def starts_lower(s: str) -> bool:
    return bool(s) and (s[0].islower() or s[0] == '(')


class Segmenter:
    """Восстанавливает пробелы в «р а з р я д к е» по словарю самого устава."""

    def __init__(self, text: str):
        words = Counter(WORD.findall(text.lower()))
        for w in list(words):
            if len(w) == 1 and w not in 'вкосуия':
                del words[w]
        total = sum(words.values())
        self.cost = {w: -math.log(c / total) for w, c in words.items()}
        self.maxlen = max(map(len, words))

    def split(self, letters: str) -> str:
        low = letters.lower()
        n = len(low)
        best = [0.0] + [math.inf] * n
        back = [0] * (n + 1)
        for i in range(1, n + 1):
            for j in range(max(0, i - self.maxlen), i):
                c = self.cost.get(low[j:i])
                cost = best[j] + (c if c is not None else 30 + 10 * (i - j))
                if cost < best[i]:
                    best[i], back[i] = cost, j
        parts, i = [], n
        while i > 0:
            parts.append(letters[back[i]:i])
            i = back[i]
        return ' '.join(reversed(parts))

    def fix(self, text: str) -> str:
        return SPACED.sub(lambda m: self.split(m.group(0).replace(' ', '')), text)


def reflow(lines: list[str]) -> list[str]:
    paras: list[str] = []
    for line in lines:
        if not paras or line.startswith(IMG) or paras[-1].startswith(IMG):
            paras.append(line)
            continue
        if not paras:
            paras.append(line)
            continue
        prev = paras[-1]
        new = (re.match(r'^(\d+\.|[а-я]\)|Рис\.|РИС\.|Примечани|Схема )', line)
               or re.search(r'[.:;!?»"]$', prev)
               or not (starts_lower(line) or line[0] in '-–«"0123456789'))
        if new and not (prev.endswith(',') and starts_lower(line)):
            paras.append(line)
        elif re.search(r'[а-яё]-$', prev) and starts_lower(line):
            paras[-1] = prev + line
        else:
            paras[-1] = prev + ' ' + line
    return paras


def load_figures() -> list[dict]:
    return json.loads(FIGURES.read_text(encoding='utf-8')) if FIGURES.exists() else []


def load_lines(path: Path, figures: list[dict]) -> list[str]:
    """Строки выгрузки; рисунки страницы вставляются перед своей подписью,
    остальные — в конец страницы."""
    by_page: dict[int, list[dict]] = {}
    for fig in figures:
        if 'appendix' not in fig:
            by_page.setdefault(fig['page'], []).append(fig)
    out: list[str] = []
    page, pending = 0, []

    def flush() -> None:
        out.extend(f"{IMG}{f['image']}]" for f in pending)
        pending.clear()

    for raw in path.read_text(encoding='utf-8').split('\n'):
        s = re.sub(r'\s+', ' ', raw).strip()
        s = TYPOS.get(s, s)
        if PAGE.match(s):
            if page < int(s) <= page + 3:
                flush()
                page = int(s)
                pending = list(by_page.get(page, []))
            continue
        if not s or s.startswith('```'):
            continue
        m = CAPTION.match(s)
        if m:
            for f in list(pending):
                c = CAPTION.match(f['caption'])
                if c and c.group(1) == m.group(1):
                    out.append(f"{IMG}{f['image']}]")
                    pending.remove(f)
                    break
        out.append(s)
    flush()
    return out


def take_title(lines: list[str], i: int, upper: bool) -> tuple[str, int]:
    """Заголовок из строки i и её продолжений; возвращает (title, next_i)."""
    parts = [lines[i]]
    i += 1
    while i < len(lines) and len(parts) < 4:
        s = lines[i]
        if upper and s.isupper() and not CHAPTER.match(s) and not SECTION.match(s):
            parts.append(s)
        elif upper is None and parts[0].isupper() and s.isupper():
            parts.append(s)
        elif not upper and starts_lower(s) and len(' '.join(parts)) < 120:
            parts.append(s)
        else:
            break
        i += 1
    return ' '.join(parts), i


def parse(lines: list[str]) -> list[dict]:
    items: list[dict] = []
    cur: dict | None = None
    chapter = ''
    expected = 1
    in_appendix = False

    def start(title: str, source: str) -> dict:
        rec = {'title': title, 'source': source, 'lines': []}
        items.append(rec)
        return rec

    cur = start('Предисловие', 'Введение')
    i = 0
    while i < len(lines):
        s = lines[i]
        m = CHAPTER.match(s)
        if m and not in_appendix:
            num = ORDINALS.index(m.group(1)) + 1
            name, i = take_title(lines, i + 1, upper=True)
            chapter = f'Глава {num}. {sentence_case(name)}'
            expected = 1
            cur = start(chapter, chapter)
            continue
        if s == 'ПРИЛОЖЕНИЯ':
            in_appendix = True
            i += 1
            continue
        m = APPENDIX.match(s)
        if m and in_appendix:
            name, i = take_title(lines, i + 1, upper=None)
            name = sentence_case(re.sub(r' \d$', '', name))
            cur = start(f'Приложение {m.group(1)}. {name}', 'Приложения')
            cur['num'] = int(m.group(1))
            continue
        m = SECTION.match(s)
        if (m and not in_appendix and chapter and int(m.group(1)) == expected
                and len(s) < 80 and ' - ' not in s and not s.endswith('.')):
            title, i = take_title(lines, i, upper=False)
            if cur and cur['title'] == chapter and not cur['lines']:
                items.remove(cur)
            cur = start(title, chapter)
            expected += 1
            continue
        cur['lines'].append(s)
        i += 1
    return items


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--source', default=str(SOURCE))
    args = ap.parse_args()
    figures = load_figures()
    pages_of: dict[int, list[str]] = {}
    for fig in figures:
        if 'appendix' in fig:
            pages_of.setdefault(fig['appendix'], []).append(f"{IMG}{fig['image']}]")
    lines = load_lines(Path(args.source), figures)
    seg = Segmenter('\n'.join(lines))
    articles = []
    for rec in parse(lines):
        if rec.get('num') in pages_of:
            # Приложения-схемы и таблицы: текст выгрузки заменяется страницами.
            rec['lines'] = pages_of[rec['num']]
        paras = [seg.fix(p) for p in reflow(rec['lines'])]
        if not paras:
            continue
        articles.append({
            'id': FIRST_ID + len(articles),
            'title': seg.fix(rec['title']),
            'author': AUTHOR,
            'source': rec['source'],
            'year': '2005',
            'text': '\n\n'.join(paras),
            'url': '',
            'cover_image': '',
            'site': 'bu3',
        })
    data = json.dumps(articles, ensure_ascii=False, separators=(',', ':')).encode()
    OUTPUT.write_bytes(lzma.compress(data, format=lzma.FORMAT_XZ,
                                     preset=6 | lzma.PRESET_EXTREME))
    print(f'Записано {len(articles)} текстов в {OUTPUT.relative_to(ROOT)}:',
          dict(Counter(a['source'] for a in articles)))


if __name__ == '__main__':
    main()
