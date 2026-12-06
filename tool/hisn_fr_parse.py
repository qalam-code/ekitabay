import pdfplumber,re,json,sys
pdf=pdfplumber.open('/mnt/user-data/uploads/quran/fr-fortress-of-the-muslim.pdf')
MARK=re.compile(r'(?:\(\d+\)\s*)?-\s?(\d{1,3})(?!\d)')
last=[0]
MARK3=re.compile(r'(?:\(\d+\))?(\d{1,3})-(?=\s|$)')
MARK2=re.compile(r'(\d{1,3})\s?-\s?(?:\(\d+\)\s*)?')
prevkind=['']
implicit=[None]
notes={}
lastnote=[None]
DEBUG=False
duas={}; chapters=[]; cur=None; chap=None
pending_head=[]
SYM={'\uf067':'ﷺ'}
def fam(c): return c['fontname'].split('+')[-1]
for pi,p in enumerate(pdf.pages):
    chars=[c for c in p.chars if (c['text'].strip() or c['text']==' ') and not (round(c['size'],1) in (7.4,11.1) and (c['x0']<30 or c['x0']>300) and 170<c['top']<190)]
    # group into lines by rounded bottom (merge Cochin diacritics into nearest semibold line)
    rows=[]
    DIA=('Cochin','Helvetica','SourceSerif','Times','Arial','KFGQPCArabicSymbols')
    base=[c for c in chars if not fam(c).startswith(DIA)]
    diac=[c for c in chars if fam(c).startswith(DIA)]
    for c in sorted(base,key=lambda c:(round(c['bottom']),c['x0'])):
        f=fam(c)
        for r in rows:
            if abs(r['bottom']-c['bottom'])<4:
                r['chars'].append(c); break
        else: rows.append({'bottom':c['bottom'],'font':f,'size':round(c['size'],1),'chars':[c]})
    for c in diac:
        best=None
        for r in rows:
            dlt=r['bottom']-c['bottom']
            if -4<dlt<12 and any(fam(x).startswith('ACaslon') and abs(x['size']-c['size'])<2.5 for x in r['chars']):
                if best is None or abs(dlt)<abs(best[0]): best=(dlt,r)
        if best: best[1]['chars'].append(c)
        else: rows.append({'bottom':c['bottom'],'font':fam(c),'size':round(c['size'],1),'chars':[c]})
    for r in rows:
        fs={}
        for c in r['chars']:
            if c['text'].strip(): fs[fam(c)]=fs.get(fam(c),0)+1
        r['font']=max(fs,key=fs.get) if fs else r['font']
        szs=[round(c['size'],1) for c in r['chars'] if fam(c)==r['font']]
        r['size']=max(set(szs),key=szs.count) if szs else r['size']
    rows.sort(key=lambda r:r['bottom'])
    def text(r,keep=lambda c:True):
        cs=sorted([c for c in r['chars'] if keep(c)],key=lambda c:c['x0'])
        dia=[c for c in cs if not fam(c).startswith('ACaslon') and c['text'].strip() and (c['text'].isalpha() or 'Symbols' in fam(c))]
        if dia and any(fam(c).startswith('ACaslon') for c in cs):
            cs=[c for c in cs if not (c['text']==' ' and any(d['x0']<c['x1']-0.5 and d['x1']>c['x0']+0.5 for d in dia))]
        out='';prev=None
        for c in cs:
            if prev is not None and c['x0']-prev['x1']>c['size']*0.25 and not out.endswith(' ') and c['text']!=' ': out+=' '
            out+=SYM.get(c['text'],c['text']) if 'Symbols' in fam(c) else c['text'];prev=c
        return re.sub(r'\s+',' ',out).strip()
    for r in rows:
        f,s=r['font'],r['size']
        if pi==147 and DEBUG: print(repr(text(r))[:120], r['font'])
        t_all=re.sub(r'(?<=\d) (?=\d)','',text(r))
        if last[0]==73 and t_all.startswith('47-'): t_all='74-'+t_all[3:]
        m4=re.search(r'\s(\d{1,3})$',t_all) if 'Naskh' in f else None
        if m4 and int(m4.group(1))==last[0]+1: m=m4
        else: m=None
        if m is None: m=MARK2.match(t_all) if re.match(r'\d{1,3}\s?-\s?[\(\[A-Za-zÀ-ÿ]',t_all) else ((MARK.search(t_all) or MARK3.search(t_all)) if not f.startswith('ACaslonPro-Regular') else None)
        if m and s>=9 and not f.startswith(('Nephrite','SFRuqah')) and int(m.group(1))>last[0] and int(m.group(1))<=last[0]+15:
            n=int(m.group(1))
            if n==last[0]+2 and implicit[0] and (implicit[0]['tr'] or implicit[0]['fr']):
                b=implicit[0]; b['n']=last[0]+1; duas[last[0]+1]=b
            implicit[0]=None
            last[0]=n
            cur=duas.setdefault(n,{'n':n,'chapter':chap,'tr':[],'fr':[],'notes':[],'page':pi})
            if MARK2.match(t_all):
                rest=text(r,lambda c: round(c['size'],1)>=10.5 or 'Symbols' in fam(c))[m.end():].strip()
                rest=MARK2.sub('',rest,1) if MARK2.match(rest) else rest
                if rest: cur.setdefault('pre',[]).append(rest)
            continue
        if 'Symbols' in f: continue
        if f.startswith('Nephrite'):
            t=text(r)
            if prevkind[0]=='head':
                chapters[-1]['title']+=' '+t; continue
            chapters.append({'title':t,'page':pi,'n':None})
            chap=len(chapters); prevkind[0]='head'
            if implicit[0] and (implicit[0]['tr'] or implicit[0]['fr']): cur=None
            else: cur=implicit[0]={'n':None,'chapter':chap,'tr':[],'fr':[],'notes':[],'page':pi}
            continue
        if f.startswith('SFRuqah'):
            if chapters: chapters[-1]['n']=text(r)
            continue
        prevkind[0]='other'
        if cur is None: continue
        if s<8 and re.fullmatch(r'(\(\d+\)\s*)+',text(r)):
            for x in re.findall(r'\((\d+)\)',text(r)): cur.setdefault('marks',[]).append((pi,x))
            continue
        if f=='ACaslonPro-Semibold' and s>=13:
            cur['tr'].append(text(r,lambda c: not fam(c).startswith(('KFGQPC','QCF')) and c['size']>=13))
        elif (f=='ACaslonPro-Regular' and s>=12) or (f.startswith('ACaslonPro') and 12<=s<13):
            t=text(r,lambda c: round(c['size'],1)>=11.5 and fam(c).startswith(('ACaslon','KFGQPCArabicSymbols')))
            t=re.sub(r'^\d+\s+\d+\s+','',t)  # numéros de page
            if t:
                for x in re.findall(r'\((\d+)\)',text(r,lambda c: round(c['size'],1)<8)): cur.setdefault('marks',[]).append((pi,x))
                (cur['fr'] if cur['tr'] else cur.setdefault('pre',[])).append(t)
        elif f.startswith('SourceSerif') or (f=='ACaslonPro-Regular' and 10.5<=s<12):
            t=text(r,lambda c: round(c['size'],1)>=10.5 or 'Symbols' in fam(c))
            t=re.sub(r'^\d+\s+\d+\s+','',t)
            if t: (cur['fr'] if cur['tr'] else cur.setdefault('pre',[])).append(t)
        if f.startswith('ACaslonPro') and 8<=s<9:
            t=text(r); mm=re.match(r'^(\d{1,2})\s+(.*)',t)
            pn=notes.setdefault(pi,{})
            if mm: pn[mm.group(1)]=mm.group(2); lastnote[0]=(pi,mm.group(1))
            elif lastnote[0] and lastnote[0][0]==pi: pn[lastnote[0][1]]+=' '+t
            elif lastnote[0]: notes[lastnote[0][0]][lastnote[0][1]]+=' '+t
json.dump({'duas':duas,'chapters':chapters,'notes':notes},open('raw.json','w'),ensure_ascii=False,indent=0)
print(len(duas),len(chapters))
missing=[i for i in range(1,268) if i not in duas]
print('missing',missing)
