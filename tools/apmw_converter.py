"""Rebuild the local conference library with PyMuPDF and FFmpeg from the two 2012 volumes.

Run from the Flutter project root: python tools/apmw_converter.py <pdf-directory>
The input files are traditio-{3,4}-TYPO.pdf (optional host prefix).
No network required. Article IDs are based on the printed volume and start page.
"""
import hashlib
import json
import lzma
from pathlib import Path
import re
import sys
import subprocess
import unicodedata
import pymupdf as fitz

HASH = {
    3: 'ea4491c50ae0ef5394b46dc32f2f14c020beb17c6fb03bfb26e28cad0752ffcf',
    4: '19c4f8fb842c08de980848559d74397586a0a0c259f6e1fd176cbe4cc7af505b',
}
URL = 'http://books.4pt.su/sites/default/files/pdf/traditio-{}-TYPO.pdf'
ABOUT = 'О конференции'
AUTHORS = 'Об авторах'
OPEN = 'Открытие'
CLOSE = 'Закрытие'
# First page, last page and actual headings. Some page numbers in the TOC
# differ from the printed text. Shared pages are split at the author line.
SECTIONS = {
    3: [
        (ABOUT, 9, [7]),
        (OPEN, 27, [13,18,20,24,25,27]),
        ('I. Христианство и неоплатонизм', 166, [31,34,59,70,81,93,100,109,156]),
        ('II. Традиция против Постмодерна', 412, [169,173,178,184,193,202,211,230,255,
             262,279,288,294,302,313,324,328,335,341,344,357,387,398]),
        ('III. Ислам и эзотеризм', 486, [415,421,432,445,452,459,471,480]),
        (AUTHORS, 489, [487]),
    ],
    4: [
        (ABOUT, 8, [7]),
        ('IV. Новая метафизика и Радикальный Субъект', 134,
         [11,15,40,60,66,80,99,105,108,111,124]),
        ('V. Традиционализм и язык', 262, [137,142,150,155,168,177,184,190,207,220,230,254]),
        ('VI. Метафизика хаоса', 383, [265,271,280,295,310,328,351,364,378]),
        (CLOSE, 394, [387,391,392,393]),
        (AUTHORS, 397, [395]),
    ]
}
THESES = {
    (3,31): 'Христианство и неоплатонизм',
    (3,169): 'Традиция против Постмодерна',
    (3,415): 'Традиционализм и эзотеризм в исламе',
    (4,11): 'Горизонты Новой Метафизики и Радикального Субъекта',
    (4,137): 'Традиционализм и проблема языка (семиотика традиционализма)',
    (4,265): 'Метафизика хаоса',
}
# The second volume uses all caps. Restore case for names and proper nouns.
TITLES = {
    15:'Радикальный Субъект и метафизика боли',
    40:'Радикальный Субъект и начало эсхатологического гнозиса. На подступах к Новой Метафизике',
    66:'Больше не быть человеком: Эмиль Чоран и путь к Новой Метафизике',
    80:'Трансгрессивный традиционализм. Генезис радикальной субъектности',
    99:'Смерть и Радикальный Субъект',
    111:'Предчувствие Новой Метафизики',
    124:'Число Ночи',
    142:'Модерн и Постмодерн в философии интегрального традиционализма',
    155:'Миссия монархического легитимизма в эпоху Постмодерна',
    184:'Традиционализм и нонконформизм в условиях Постмодерна',
    207:'Гностический проект современности. К новой эпистемологии',
    254:'Речь и Традиция',
    271:'The Metaphysics of Chaos',
    280:'Мыслящий хаос и «Другое Начало» философии',
    295:'«The Last Doctrine» by Mamleev',
    310:'«Последняя доктрина» Мамлеева',
    328:'Destiny of Being',
}
GUIDE = """15–16 октября 2011 года в подмосковном Звенигороде прошла международная конференция по традиционализму Against Post-Modern World. Её участники обсуждали, как меняется понимание традиции в обществе постмодерна и какими понятиями можно описать эти изменения.

Организаторы и участники

В организации участвовали социологический факультет МГУ имени М. В. Ломоносова, Центр консервативных исследований, Фонд Евгения Головина, Международное Евразийское движение, центр «Традиция» и клуб «Флориан Гайер». С докладами выступили Александр Дугин, Натэлла Сперанская, Гейдар Джемаль, Клаудио Мутти, Кристиан Буше, Лоран Джеймс и другие участники.

Два дня конференции

На открытии Натэлла Сперанская представила идею Платонополиса. Александр Дугин сопоставил её с образом Дьяволополиса. В дискуссии о соотношении религиозных традиций участвовали гости из Италии, в том числе Абдуль-Вахид и Яхья Паллавичини.

На второй день обсуждали Радикального Субъекта, философию языка и метафизику хаоса. Продолжилась дискуссия о традиции и постмодерне. В заключении участники подвели итоги работы секций.

Как устроена библиотека

За основу взяты два выпуска альманаха «Традиция». Они вышли в Москве в 2012 году в издательстве «Евразийское движение» под редакцией Александра Дугина. Редактор-составитель — Натэлла Сперанская.

Выпуск № 3 открывают материалы пленарного заседания. Далее следуют секции I–III о христианстве и неоплатонизме, традиции и постмодерне, исламском эзотеризме. В выпуске № 4 опубликованы секции IV–VI о новой метафизике, языке и хаосе, а также заключительные выступления.

Каждую секцию открывают вводные тезисы. Оригиналы на иностранных языках и опубликованные русские версии можно читать отдельно. В карточках приведены номера выпусков и страницы печатного издания. Сведения об авторах отражают время публикации.

Публикации не охватывают все устные выступления. Например, в отчёте второго дня упоминается выступление Сергея Калугина о рок-музыке, но отдельного текста этого выступления в двух выпусках нет.

Источники справки

Натэлла Сперанская и Михаил Мошкин. Отчёты за первый и второй дни конференции, октябрь 2011 года.

«Традиция», выпуски № 3 и 4. Москва, 2012. ISSN 2227-0787. Вступительные слова, оглавления и тексты докладов."""
IMG = Path('assets/images/apmw')
CAPTIONS = {(3,127):15,(3,128):12,(3,129):21,(3,130):12,(3,132):22,
            (3,147):21,(3,253):22,(4,325):36}

def clean(t):
    return ' '.join(unicodedata.normalize('NFC',t).split())

def lines(page):
 for b in page.get_text('dict',flags=fitz.TEXTFLAGS_DICT & ~fitz.TEXT_PRESERVE_IMAGES)['blocks']:
  for l in b.get('lines',[]):
   spans=l['spans']
   t=''.join(s['text'] for s in spans).strip()
   if not t:continue
   s=max(spans,key=lambda s:len(s['text'].strip()))
   yield (round(l['bbox'][0]),round(l['bbox'][1]),round(l['bbox'][2]),round(s['size'],1),s['font'].split('+')[-1],t)

def read_page(page, volume, n):
    raw=list(lines(page))
    main, captions = raw[:CAPTIONS.get((volume,n))], raw[CAPTIONS.get((volume,n),len(raw)):]
    main=[l for l in main if l[1]>50]
    caption=clean(' '.join(l[5] for l in captions))
    result=[]
    for x,y,right,size,font,t in main:
        # Some justified lines are encoded as several independent text boxes.
        if result and abs(result[-1][1]-y)<=1 and x>=result[-1][2]-1 and (volume,n)!=(3,312):
            a,b,_,h,f,s=result.pop()
            result.append((a,b,right,h,f,clean(s+' '+t)))
        else:
            result.append((x,y,right,size,font,clean(t)))
    if (volume,n)==(3,312):
        # The comparison table uses two columns. Read each column together.
        cells=[l[5] for l in main[2:]]
        assert len(cells)==18
        result=result[:3]
        for j,ids in enumerate([[1,3,4],[8,12],[9,13],[2,5,6,7],[10,14,16],[11,15,17]]):
            result.append((57,150+24*j,280,10,'table',' '.join(cells[k]for k in ids)))
    return result,caption

def header(v,n,section,rows):
    first=next(j for j,l in enumerate(rows) if l[3]>=12)
    last=first
    while last<len(rows) and rows[last][3]>=12:
        last+=1
    head=[l[-1] for l in rows[first:last]]
    if section==ABOUT:
        title=f'Вступительное слово к выпуску № {v}'
        author='Александр Дугин'
    elif section==AUTHORS:
        title=f'Об авторах выпуска № {v}'
        author=''
    elif (v,n) in THESES:
        title='Вводные тезисы. '+THESES[v,n]
        author=''
        if rows[last][-1].lower()=='(вводные тезисы)': last+=1
    elif section==CLOSE:
        author=head[-1]
        title='Заключительное выступление · '+author
    else:
        split=2 if (v,n)==(3,173) else 1
        author=' '.join(head[:split])
        title=' '.join(head[split:]).replace('– ','–') if (v,n)==(3,262) else ' '.join(head[split:])
        if v==4:
            title=TITLES.get(n,title.capitalize())
        assert author and title
    return first,last,author,title

def paragraphs(rows,markers,biographies):
    parts=[]
    last=None
    for n,(x,y,r,size,font,t) in rows:
        t=t.replace('\u00ad','')
        if not t:continue
        # A first-line indent is about 14 pt. Ignore lines wrapped around photos.
        left=57 if n%2 else 43
        indent=(x-left<=1) if biographies else (12<=x-left<=16)
        if last:
            pn,py,pr,ps=last
            passage=pn==n
            prev=parts[-1][2]
            short=pr<(357 if pn%2 else 343)-26
            br=(indent or (passage and y-py>size*1.75) or abs(ps-size)>1.3
                or (not biographies and short and (prev.endswith(('.','!','?',':','»',')')) or x-left>18))
                or (size<=10 and re.match(r'^\(\d+\)',t)) or font=='table')
            if prev.endswith('-') and not prev.endswith(' -'):
                keep=(t[0].isupper() or prev.endswith(('кое-','из-','по-','во-','вице-','экс-'))
                      and t.startswith(('то','под','за','президент','первых','вторых','третьих','русски','английски')))
                if prev.endswith('XVI-') and t.startswith('II.'):keep=False
                parts[-1][2]=prev[:len(prev) if keep else -1]+t
            elif br:
                parts.append([n,y,t])
            else:
                parts[-1][2]+=' '+t
        else:
            parts.append([n,y,t])
        last=n,y,r,size
    assert parts
    # Keep images near their original paragraph, never in the middle of a word.
    for n,y,tag in reversed(markers):
        j=min(range(len(parts)),key=lambda j:abs((parts[j][0]-n)*567+parts[j][1]-y))
        if j==len(parts)-1 and (n,y)>(parts[j][0],parts[j][1]+20):j+=1
        parts.insert(j,[n,y,tag])
    return '\n\n'.join(item[2] for item in parts)

def convert(v,path):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==HASH[v], 'Unexpected PDF edition'
    doc=fitz.open(path)
    assert len(doc)=={3:492,4:400}[v]
    for section,end,starts in SECTIONS[v]:
        pages={}
        pics={}
        for n in range(starts[0],end+1):
            page=doc[n-1]
            rows,caption=read_page(page,v,n)
            pages[n]=rows
            tags=[]
            for j,image in enumerate(page.get_image_info(xrefs=True)):
                obj=doc.extract_image(image['xref'])
                if n==7 and v==4:continue  # identical masthead
                dest=IMG/f'{v}-{n}-{j}.webp'
                webp=subprocess.run(['ffmpeg','-loglevel','error','-y','-i','pipe:0',
                                '-c:v','libwebp','-quality','86','-frames:v','1','-f','webp','pipe:1'],
                               input=obj['image'],check=True,stdout=subprocess.PIPE).stdout
                assert webp[8:12]==b'WEBP'
                dest.write_bytes(webp)
                tags.append((n,image['bbox'][1],f'[img:{dest.as_posix()}]'))
            if caption:
                assert tags
                n0,y,tag=tags[-1]
                tags[-1]=n0,y,tag+'\n'+caption
            pics[n]=tags
        headings={n:header(v,n,section,pages[n]) for n in starts}
        assert set(starts)=={n for n,ls in pages.items() if any(l[3]>=12 for l in ls)}
        used=0
        for j,start in enumerate(starts):
            first,last,author,title=headings[start]
            used+=last-first
            after=starts[j+1] if j+1<len(starts) else end+1
            stop=headings[after][0] if after in headings else 0
            finish=after if stop else after-1
            body=[]
            images=[]
            for n in range(start,finish+1):
                content=pages[n][last if n==start else 0:stop if n==after else None]
                body.extend((n,l) for l in content)
                for marker in pics[n]:
                    if n==start and marker[1]<pages[n][first][1] and first:continue
                    if n==after and marker[1]>=pages[n][stop][1]:continue
                    if n!=7:images.append(marker)
            used+=len(body)
            text=paragraphs(body,images,section==AUTHORS)
            # No letter or digit in the original body may disappear in reflow.
            def letters(s):
                return ''.join(ch for ch in s if ch.isalnum())
            stripped=re.sub(r'\[img:[^\]]+\](?:\n[^\n]+)?','',text)
            assert letters(stripped)==letters(''.join(l[-1] for _,l in body)), (v,start)
            assert '\ufffd' not in text and len(text)>150
            span=str(start) if start==finish else f'{start}–{finish}'
            yield dict(id=1400000+v*1000+start,title=title,author=author,source=section,
                year=f'2012 · № {v} · с. {span}',text=text,url=URL.format(v)+f'#page={start}',cover_image='')
        assert used==sum(map(len,pages.values())),(v,section,used)

def main(folder):
    IMG.mkdir(parents=True,exist_ok=True)
    items=[dict(id=1400000,title='Звенигород, 2011. О конференции',source=ABOUT,
        author='',year='15–16 октября 2011',text=GUIDE,cover_image='',
        url='https://politosophia.org/page/against-post-modern-world.html')]
    for v in (3,4):
        path,=folder.glob(f'*traditio-{v}-TYPO.pdf')
        items.extend(convert(v,path))
    assert len(items)==len(set(a['id'] for a in items))==87
    assert sum(a['text'].count('[img:') for a in items)==103
    raw=json.dumps(items,ensure_ascii=False,separators=(',',':')).encode()
    Path('assets/apmw_articles.json.xz').write_bytes(lzma.compress(raw,preset=6))
    print(len(items),'records,',len(raw),'bytes before compression')

if __name__=='__main__':
    main(Path(sys.argv[1]))

