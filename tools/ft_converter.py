"""Build the FT library in the project root: python tools/ft_converter.py FT.pdf
Requires PyMuPDF and the 2002 edition at https://dugin.ru/sites/default/files/2025-12/FT.pdf
Only the book is reflowed. The archive is used for alignment, never rewritten.
"""
import hashlib
import json
import lzma
from pathlib import Path
import re
import sys
import pymupdf as fitz

URL = 'https://dugin.ru/sites/default/files/2025-12/FT.pdf'
IMG = Path('assets/images/ft')
BOUNDS = [9,15,55,97,135,167,192,231,250,278,313,352,403,459,503,558,594,600,624]
OLD = [[112],[113,114],[118,115],[116,117],[119,120],[121,122],[123,124],[129,130],
       [131,132],[133,134],[135,136],[137,138],[151,152],[154,155],[156,157],[162,163],[164],[165]]
GREEK = {'hule':'ὕλη','aiwn':'αἰών','oti ek ouk wnton':'ὅτι ἐκ οὐκ ὄντων',
         'epoihsen auta o Qeoz':'ἐποίησεν αὐτὰ ὁ Θεός','anoia':'ἄνοια'}

def decode(s):
    if s['font']=='Greek':
        return GREEK.get(s['text'].strip(),s['text'])
    return ''.join(c.encode('latin1').decode('cp1251') if 192<=ord(c)<=255 or ord(c) in (168,184,185)
                   else c for c in s['text'])

def norm(s):
    return re.sub('[^а-яa-z0-9]','',s.lower().replace('ё','е'))

def page_rows(doc,n):
    page=doc[n//2]
    box=fitz.Rect(421*(n%2),0,421*((n%2)+1),596)
    left=464 if n%2 else 118
    rows=[]
    for block in page.get_text('dict',clip=box,flags=fitz.TEXTFLAGS_DICT & ~fitz.TEXT_PRESERVE_IMAGES)['blocks']:
        for line in block.get('lines',[]):
            x,y,r,_=line['bbox']
            if not 60<y<535: continue  # running titles and folios
            spans=line['spans']
            size=round(max(spans,key=lambda s:len(s['text']))['size'],1)
            text=' '.join(''.join(decode(s) for s in spans).split())
            if text: rows.append((round(y),round(x-left),size,text))
    # Many of the diagrams consist of several dozen adjacent inline bands.
    # Preserve each figure as a single picture in its original reading order.
    rects=sorted([fitz.Rect(i['bbox']) for i in page.get_image_info()
                  if box.contains(fitz.Rect(i['bbox']))],key=lambda r:r.y0)
    groups=[]
    for rect in rects:
        if groups and rect.y0<=groups[-1].y1+2: groups[-1]|=rect
        else: groups.append(rect)
    for k,rect in enumerate(groups):
        dest=IMG/f'fig-{n}-{k}.png'
        page.get_pixmap(matrix=fitz.Matrix(2.2,2.2),clip=rect).save(dest)
        rows.append((round(rect.y0),0,0,f'[img:{dest.as_posix()}]'))
    merged=[]
    for y,x,size,text in sorted(rows):
        if merged and abs(y-merged[-1][0])<=1:
            assert size and merged[-1][2]
            merged[-1][3]+=' '+text
        else:
            merged.append([y,x,size,text])
    return merged

def reflow(rows,lexicon):
    paras=[]
    previous=None
    for page,y,x,size,text in rows:
        if previous:
            pn,py,ps=previous
            prev=paras[-1]
            is_note=size==6.8 and re.match(r'^\(\d+\)',text)
            br=(size!=ps or size==0 or is_note or
                (size==9 and x>=17) or (pn==page and y-py>=17))
            if prev.endswith('-') and not prev.endswith(' -') and size==ps:
                parts=re.search(r'(\w+)-$',prev)
                second=re.match(r'\w+',text)
                keep=text[0].isupper()
                if parts and second:
                    a,b=parts[1].lower(),second[0].lower()
                    keep=keep or (a+'-'+b in lexicon and a+b not in lexicon)
                    keep=keep or b in ('то','нибудь','либо','таки') and a+b not in lexicon
                paras[-1]=(prev if keep else prev[:-1])+text
            elif br: paras.append(text)
            else: paras[-1]+=' '+text
        else: paras.append(text)
        previous=page,y,size
    body='\n\n'.join(paras)
    assert norm(body)==norm(''.join(row[-1] for row in rows))
    return body

def align(text,first,second):
    # Find unique matches close to the archive split. There may be a real gap
    # (lecture 12), so the two positions need not be the same.
    full=norm(re.sub(r'\[img:[^\]]+\]','',text))
    a,b=norm(first),norm(second)
    for i in range(len(a),len(a)-2500,-1):
        token=a[i-50:i]
        pos=full.find(token)
        if pos>=0 and full.count(token)==1:break
    else: raise ValueError('end of first part')
    for j in range(2500):
        token=b[j:j+50]
        pos2=full.find(token)
        if pos2>=0 and full.count(token)==1:break
    else: raise ValueError('start of second part')
    end=(pos+50)/len(full)
    start=pos2/len(full)
    if abs(start-end)<.01: end=start=(start+end)/2
    assert .1<end<=start<.92,(end,start)
    return round(end,7),round(start,7)

def main(path):
    assert hashlib.sha256(path.read_bytes()).hexdigest()=='14237b374c861c638b48742e61899982fcf7c5d3504b6d2203fb870ced0ebe64'
    doc=fitz.open(path)
    IMG.mkdir(exist_ok=True,parents=True)
    old={a['id']:a['text'] for a in json.load(lzma.open('assets/articles.json.xz'))}
    lexicon=set(re.findall(r'\w+(?:-\w+)*',' '.join(old[i] for ids in OLD for i in ids).lower()))
    pages={n:page_rows(doc,n) for n in range(9,624)}
    items=[]
    spans={72:(1500000,0.,1.)}
    def add(i,title,source,body,n,end):
        year='2002 · с. '+str(n)+'–'+str(end)
        items.append(dict(id=1500000+i,title=title,source=source,author='Александр Дугин',year=year,
                          text=body,url=URL+f'#page={n//2+1}',cover_image=''))
    contents=old[72].split('Содержание',1)[1].rsplit('Философия Традиционализма',1)[0].strip()
    contents=re.sub(r'\s*\n\s*','\n',contents)
    contents=re.sub(r'\n(?=Лекция \d|Приложения)','\n\n',contents)
    add(0,'Оглавление','Введение',contents,3,8)
    for i,ids in enumerate(OLD):
        begin=BOUNDS[i]
        end={0:11,16:600}.get(i,BOUNDS[i+1]-1)
        rows=[(n,*row) for n in range(begin,end+1) for row in pages[n]
              if not (n==600 and ((row[0]>=184) != (i==17)))]
        if i==0:
            title=rows.pop(0)[-1]
            source='Введение'
        elif i<=15:
            source='Лекции'
            title=' '.join(r[-1] for r in rows if r[3]==24)
            assert title
            rows=[r for r in rows if r[3]!=24]
            title=f'Лекция {i}. '+title
        else:
            source='Приложения'
            if i==16: assert rows.pop(0)[-1]=='Приложения'
            assert rows.pop(0)[-1]=='Александр Дугин'
            title=rows.pop(0)[-1]
        text=reflow(rows,lexicon)
        assert not any(t in text for t in ['Web Archive','<< Начало','\ufffd'])
        add(i+1,title,source,text,begin,end)
        dest=items[-1]['id']
        if len(ids)==2:
            a,b=align(text,old[ids[0]],old[ids[1]])
            spans[ids[0]]=dest,0.,a
            spans[ids[1]]=dest,b,1.
            print(i,ids,a,b)
        else:
            spans[ids[0]]=dest,0.,1.
    assert len(items)==19 and len(spans)==34
    assert sum(a['text'].count('[img:')for a in items)==21
    raw=json.dumps(items,ensure_ascii=False,separators=(',',':')).encode()
    Path('assets/ft_articles.json.xz').write_bytes(lzma.compress(raw))
    lines=['// Generated by tools/ft_converter.py. Old article -> book entry and text interval.',
           'const ftSpans = <int, ({int id, double begin, double end})>{']
    for src,(dest,start,end) in spans.items():
        lines.append(f'  {src}: (id: {dest}, begin: {start}, end: {end}),')
    Path('lib/models/ft_spans.dart').write_text('\n'.join(lines+['};','']),'utf8')

if __name__=='__main__':main(Path(sys.argv[1]))
