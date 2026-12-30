"""Рисунки и схемы из PDF «Боевого устава», часть 3 -> assets/images/bu3/*.webp.

Рисунки внутри текста вырезаются по области изображений (с подписями на
схеме), приложения-схемы и таблицы рендерятся страницами целиком. Результат
описывается в tools/bu3_figures.json и вставляется конвертером в текст.

    pip install pymupdf pillow
    python tools/bu3_figures.py && python tools/bu3_converter.py
"""
from __future__ import annotations

import io
import json
import re
from pathlib import Path

import pymupdf
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PDF = ROOT / 'tools' / 'bu3_source' / '2005_bu3.pdf'
OUT_DIR = ROOT / 'assets' / 'images' / 'bu3'
MANIFEST = ROOT / 'tools' / 'bu3_figures.json'
ASSET_PREFIX = 'assets/images/bu3/'

# Приложения, которые целиком состоят из схем/знаков/таблиц: текст заменяется
# изображениями страниц.
PAGE_APPENDICES = {3, *range(4, 18), 22}
FIRST_TEXT_PAGE = 3
MIN_IMAGE = 20
LABEL_GAP = 8
EDGE = 25
CAPTION = re.compile(r'^\s*Рис\.?\s*(\d+)', re.I)
HEADER_LIMIT = 40


def save_webp(pix: pymupdf.Pixmap, path: Path, max_width: int) -> None:
    img = Image.open(io.BytesIO(pix.tobytes('png'))).convert('RGB')
    if img.width > max_width:
        img = img.resize((max_width, round(img.height * max_width / img.width)),
                         Image.LANCZOS)
    img.save(path, 'WEBP', quality=80, method=6)


def appendix_pages(doc: pymupdf.Document) -> dict[int, int]:
    """Номер страницы (1-based) -> номер приложения."""
    result, current = {}, None
    for i, page in enumerate(doc):
        m = re.search(r'^ПРИЛОЖЕНИЕ (\d+)\s*$', page.get_text(), re.M)
        if m:
            current = int(m.group(1))
        if current:
            result[i + 1] = current
    return result


def content_rect(page: pymupdf.Page) -> pymupdf.Rect:
    rect = pymupdf.Rect()
    for b in page.get_text('blocks'):
        r = pymupdf.Rect(b[:4])
        if r.y1 > HEADER_LIMIT and b[4].strip():
            rect |= r
    for info in page.get_image_info():
        r = pymupdf.Rect(info['bbox'])
        if r.width > 4 and r.height > 4:
            rect |= r
    for d in page.get_drawings():
        if d['rect'].y0 > HEADER_LIMIT:
            rect |= d['rect']
    return rect


def captions(page: pymupdf.Page) -> list[tuple[pymupdf.Rect, str]]:
    """Подписи «Рис. N ...»: прямоугольник и текст (вместе с продолжением)."""
    result = []
    for block in page.get_text('dict')['blocks']:
        lines = block.get('lines', [])
        for k, line in enumerate(lines):
            text = ''.join(s['text'] for s in line['spans'])
            if not CAPTION.match(text):
                continue
            rect = pymupdf.Rect(line['bbox'])
            parts = [text]
            for nxt in lines[k + 1:]:
                t = ''.join(s['text'] for s in nxt['spans'])
                if CAPTION.match(t):
                    break
                rect |= pymupdf.Rect(nxt['bbox'])
                parts.append(t)
            result.append((rect, ' '.join(' '.join(parts).split())))
    return result


def figures_on(page: pymupdf.Page) -> list[tuple[pymupdf.Rect, str]]:
    """Изображения страницы, сгруппированные по ближайшей подписи снизу."""
    caps = captions(page)
    groups: dict[int, pymupdf.Rect] = {}
    for info in page.get_image_info():
        r = pymupdf.Rect(info['bbox']) & page.rect
        if r.width < MIN_IMAGE or r.height < MIN_IMAGE:
            continue
        below = [(i, c) for i, (c, _) in enumerate(caps) if c.y0 > r.y0 + 10]
        if below:
            top = min(c.y0 for _, c in below)
            row = [(i, c) for i, c in below if c.y0 < top + 40]
            cx = (r.x0 + r.x1) / 2
            key = min(row, key=lambda ic: abs((ic[1].x0 + ic[1].x1) / 2 - cx))[0]
        else:
            key = -1
        groups[key] = groups[key] | r if key in groups else r
    result = [(rect, caps[k][1] if k >= 0 else '') for k, rect in groups.items()]
    return sorted(result, key=lambda f: (round(f[0].y0 / 20), f[0].x0))


def figure_region(page: pymupdf.Page, rect: pymupdf.Rect,
                  caps: list[tuple[pymupdf.Rect, str]]) -> pymupdf.Rect:
    """Область рисунка вместе с надписями вокруг него, без подписи и текста."""
    region = pymupdf.Rect(rect)
    near = pymupdf.Rect(rect) + (-LABEL_GAP, -LABEL_GAP, LABEL_GAP, LABEL_GAP)
    for block in page.get_text('dict')['blocks']:
        for line in block.get('lines', []):
            r = pymupdf.Rect(line['bbox'])
            text = ''.join(s['text'] for s in line['spans']).strip()
            if (not text or r.y1 < HEADER_LIMIT or not near.intersects(r)
                    or any(c.intersects(r) for c, _ in caps)):
                continue
            if r.width < 260 or near.contains(r):
                region |= r
    for info in page.get_image_info():
        r = pymupdf.Rect(info['bbox'])
        if near.contains(r):
            region |= r
    # Строки основного текста и подписи, задетые краем изображения, отрезаются.
    for block in page.get_text('dict')['blocks']:
        for line in block.get('lines', []):
            r = pymupdf.Rect(line['bbox'])
            text = ''.join(s['text'] for s in line['spans']).strip()
            is_caption = any(c.intersects(r) for c, _ in caps)
            if not text or not r.intersects(region) or not (is_caption or r.width >= 260):
                continue
            if r.y0 - region.y0 < EDGE:
                region.y0 = max(region.y0, r.y1)
            elif region.y1 - r.y1 < EDGE:
                region.y1 = min(region.y1, r.y0)
    return (region + (-4, -4, 4, 4)) & page.rect


def main() -> None:
    doc = pymupdf.open(PDF)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for old in OUT_DIR.glob('*.webp'):
        old.unlink()
    app_of = appendix_pages(doc)
    figures = []
    for index, page in enumerate(doc):
        num = index + 1
        if num < FIRST_TEXT_PAGE:
            continue
        appendix = app_of.get(num)
        if appendix in PAGE_APPENDICES:
            name = f'p{num:03d}.webp'
            dense = appendix != 3
            pix = page.get_pixmap(dpi=220 if dense else 150, clip=content_rect(page) + (-6, -6, 6, 6))
            save_webp(pix, OUT_DIR / name, 1800 if dense else 1200)
            figures.append({'page': num, 'appendix': appendix, 'caption': '',
                            'image': ASSET_PREFIX + name})
            continue
        for k, (rect, caption) in enumerate(figures_on(page), 1):
            name = f'p{num:03d}_{k}.webp'
            pix = page.get_pixmap(dpi=200, clip=figure_region(page, rect, captions(page)))
            save_webp(pix, OUT_DIR / name, 1400)
            figures.append({'page': num, 'caption': caption,
                            'image': ASSET_PREFIX + name})
    MANIFEST.write_text(json.dumps(figures, ensure_ascii=False, indent=1), encoding='utf-8')
    size = sum(p.stat().st_size for p in OUT_DIR.glob('*.webp'))
    print(f'{len(figures)} изображений, {size / 1e6:.1f} МБ -> {OUT_DIR.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
