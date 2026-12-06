import json,re
d=json.load(open('raw.json'))
duas=d['duas']; notes=d['notes']; chapters=d['chapters']
def join(lines):
    out=''
    for l in lines:
        l=l.strip()
        if not l: continue
        if out.endswith('-') and not out.endswith(' -'): out+=l
        else: out+=(' ' if out else '')+l
    return re.sub(r'\s+',' ',out).strip()
res={}
for k,x in duas.items():
    n=int(k)
    tr=join(x['tr'])
    tr=tr.strip().strip('“”"').strip()
    tr=re.sub(r'”\s*\.?$','',tr).rstrip('.').strip()
    pre=join(x.get('pre',[])); fr=join(x['fr'])
    if tr and not fr and not re.search(r'[āīūḥʿ]',tr):  # hadith sans translittération
        fr, tr = tr, ''
    if not fr and pre: fr, pre = pre, ''
    clean=lambda t: re.sub(r'[\uf000-\uf8ff]','',re.sub(r'\(\s*\)','',t)).replace('  ',' ')
    fr=clean(fr); pre=clean(pre)
    fr=re.sub(r'\s+([,.;:!?])',r'\1',fr); pre=re.sub(r'\s+([,.;:!?])',r'\1',pre)
    ref=None
    if x.get('marks'):
        pg,mk=x['marks'][-1]
        ref=notes.get(str(pg),{}).get(mk)
        ref=clean(ref) if ref else ref
    c=chapters[x['chapter']-1] if x['chapter'] else None
    res[n]={'tr':tr,'fr':fr,'note':pre or None,'ref':ref,'chapter':c['title'] if c else None}
json.dump(res,open('hisn_fr_raw.json','w'),ensure_ascii=False,indent=1)
import sys
for n in map(int,sys.argv[1:]):
    print(n,json.dumps(res[n],ensure_ascii=False)[:700]); print()
