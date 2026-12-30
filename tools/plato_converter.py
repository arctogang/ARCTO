"""Конвертер офлайн-копии apoliteia.ru/plato в assets/plato_articles.json.

Из каждой страницы берём русский перевод (колонка column3), греческий
оригинал (column1) и нумерацию Стефануса (column2). Картинок на сайте нет.
"""

import json
import os
import re

from bs4 import BeautifulSoup

MIRROR = '/home/ubuntu/plato_mirror'
OUT = os.path.join(
    os.path.dirname(__file__),
    '..',
    'assets',
    'plato_articles.json',
)
ID_OFFSET = 400000
SITE = 'plato'
MIN_TEXT_LEN = 400


def clean(text):
    text = text.replace('\xa0', ' ')
    text = re.sub(r'[ \t]+', ' ', text)
    text = re.sub(r'\n{3,}', '\n\n', text)
    return text.strip()


def column_text(soup, css_class):
    parts = []
    for p in soup.find_all('p', class_=css_class):
        chunk = clean(p.get_text('\n'))
        if chunk:
            parts.append(chunk)
    return clean('\n\n'.join(parts))


def parse(path, slug):
    with open(path, encoding='utf-8') as fh:
        soup = BeautifulSoup(fh.read(), 'html.parser')

    title_tag = soup.find('h1', class_='header__title')
    if title_tag is None:
        return None
    title = clean(title_tag.get_text())
    title = re.sub(r',\s*Платон$', '', title)

    translator_tag = soup.find('p', class_='header__translator')
    translator = clean(translator_tag.get_text()) if translator_tag else ''
    translator = re.sub(r'^Перевод\s+', '', translator)
    if translator:
        translator = f'пер. {translator}'

    russian = column_text(soup, 'column3')
    if len(russian) < MIN_TEXT_LEN:
        return None

    greek = column_text(soup, 'column1')
    text = russian
    if greek:
        text = f'{russian}\n\n— — —\nΕΛΛΗΝΙΚΑ · оригинал\n\n{greek}'

    laertios = slug.startswith('laertios')

    return {
        'title': title,
        'author': 'Диоген Лаэртский' if laertios else 'Платон',
        'source': 'О Платоне' if laertios else 'Диалоги',
        'year': translator,
        'text': text,
        'url': f'https://apoliteia.ru/{slug}',
        'cover_image': '',
        'site': SITE,
    }


def main():
    articles = []
    for name in sorted(os.listdir(MIRROR)):
        if not name.endswith('.html'):
            continue
        slug = name[:-5].replace('_', '/')
        if slug == 'plato':
            continue
        article = parse(os.path.join(MIRROR, name), slug)
        if article:
            articles.append(article)

    articles.sort(key=lambda a: a['title'])
    for i, article in enumerate(articles):
        article['id'] = ID_OFFSET + i

    with open(OUT, 'w', encoding='utf-8') as fh:
        json.dump(articles, fh, ensure_ascii=False)
    print(len(articles), 'articles')


if __name__ == '__main__':
    main()
