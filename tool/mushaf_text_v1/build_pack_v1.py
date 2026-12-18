"""Pack du Mushaf V1 (impression de Médine 1405, polices QPC V1).

Écrit out/mushaf-text-v1.zip (pages.json + p1.ttf … p604.ttf) et
out/pages-v1.json. Le pack V2 (tool/mushaf_text) n'est pas touché.

pages.json : {"version":1,"commonEm":…,"ranges":[[premier,dernier],…],
              "pages":{"1":{"h":hizb,"w":[[ligne,code,"s:v",fin],…]},…}}
« ranges » : premier et dernier verset de chaque page, comme
assets/data/hafs_pages.json pour la V2. La même méthode, appliquée aux
données V2, doit redonner exactement hafs_pages.json : sinon on s'arrête.
"""
import io
import json
import sys
import urllib.request
import zipfile
from pathlib import Path

from fontTools.ttLib import TTFont

API = ('https://api.quran.com/api/v4/verses/by_chapter/{c}?words=true'
       '&word_fields=code_v1,code_v2,v1_page,v2_page,line_v2,line_number'
       '&per_page=50&page={k}')
FONT = 'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v1/ttf/p{p}.ttf'
PAGES_VERSION = 1


def get(url: str) -> bytes:
    last = None
    for _ in range(4):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'ekitabay-tool'})
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except Exception as e:  # réseau : on réessaie
            last = e
    raise last


def pairs(items):
    # « line_number » apparaît deux fois : la 1re valeur est la ligne V1
    d = {}
    for k, v in items:
        d.setdefault(k, v)
    return d


def collect():
    words = []  # dicts : serial, key, end, p1, l1, c1, p2
    hizb1 = {}
    serial = 0
    for c in range(1, 115):
        k = 1
        while True:
            data = json.loads(get(API.format(c=c, k=k)), object_pairs_hook=pairs)
            for v in data['verses']:
                serial += 1
                for w in v['words']:
                    p1, l1, c1 = w.get('v1_page'), w.get('line_number'), w.get('code_v1')
                    if not (p1 and l1 and c1):
                        raise SystemExit(f"Mot sans page/ligne/code V1 : {v['verse_key']}")
                    words.append({'s': serial, 'k': v['verse_key'], 'e': 1 if w.get('char_type_name') == 'end' else 0,
                                  'p1': int(p1), 'l1': int(l1), 'c1': c1, 'p2': int(w.get('v2_page') or 0)})
                    hizb1.setdefault(int(p1), v.get('hizb_number'))
            nxt = (data.get('pagination') or {}).get('next_page')
            if not nxt:
                break
            k = nxt
        print('sourate', c, flush=True)
    if serial != 6236:
        raise SystemExit(f'{serial} versets lus au lieu de 6236')
    return words, hizb1


def ranges(words, key):
    """Premier et dernier verset de chaque page (versets qui y commencent)."""
    start = {}
    for w in words:
        start.setdefault(w['s'], w[key])
    first_word = {}
    for w in words:
        first_word.setdefault(w[key], w['s'])
    out = []
    for p in range(1, 605):
        begin = [s for s, q in start.items() if q == p]
        if begin:
            out.append([min(begin), max(begin)])
        else:  # page entièrement dans un verset commencé avant
            s = first_word[p]
            out.append([s, s])
    return out


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    words, hizb1 = collect()

    # Contrôle : la méthode redonne exactement le découpage V2 de l'application.
    app = json.loads(Path('assets/data/hafs_pages.json').read_text(encoding='utf-8'))['pages']
    v2 = ranges(words, 'p2')
    bad = [p + 1 for p in range(604) if v2[p] != app[p]]
    if bad:
        raise SystemExit(f'Méthode de découpage non fiable : V2 différente sur les pages {bad[:30]}')
    print('contrôle : découpage V2 identique à hafs_pages.json sur les 604 pages')

    v1 = ranges(words, 'p1')
    diff = [p + 1 for p in range(604) if v1[p] != app[p]]
    print(f'pages V1 différentes de la V2 : {len(diff)} {diff}')
    # couverture : chaque verset sur une page, dans l'ordre
    flat = [s for a, b in v1 for s in range(a, b + 1)]
    if sorted(set(flat)) != list(range(1, 6237)):
        raise SystemExit('Découpage V1 incomplet ou en désordre')

    pages = {p: [] for p in range(1, 605)}
    for w in words:
        pages[w['p1']].append([w['l1'], w['c1'], w['k'], w['e']])
    empty = [p for p, ws in pages.items() if not ws]
    if empty:
        raise SystemExit(f'Pages V1 sans mots : {empty}')
    over = [p for p, ws in pages.items() if max(x[0] for x in ws) > 15]
    if over:
        raise SystemExit(f'Pages V1 de plus de 15 lignes : {over}')
    for p in pages:
        pages[p].sort(key=lambda x: x[0])  # tri stable : ordre des mots gardé

    fonts = {}
    widest = []
    for p in range(1, 605):
        b = get(FONT.format(p=p))
        if len(b) < 1000:
            raise SystemExit(f'Police V1 vide : page {p}')
        fonts[p] = b
        if p >= 3:
            f = TTFont(io.BytesIO(b), lazy=True)
            upm, cmap, hmtx = f['head'].unitsPerEm, f.getBestCmap(), f['hmtx']
            lines = {}
            for w in pages[p]:
                lines.setdefault(w[0], []).append(w[1])
            widest.append(max(sum(hmtx[cmap[ord(ch)]][0] for ch in ' '.join(ws) if ord(ch) in cmap) / upm
                              for ws in lines.values()))
            f.close()
        if p % 50 == 0:
            print('police', p, flush=True)
    widest.sort()
    common = round(widest[int(0.99 * len(widest))], 3)
    print(f'largeur de la ligne la plus longue : médiane {widest[len(widest) // 2]:.3f} em, '
          f'99 % {common} em, max {widest[-1]:.3f} em')

    doc = json.dumps({'version': PAGES_VERSION, 'commonEm': common, 'ranges': v1,
                      'pages': {str(p): {'h': hizb1.get(p), 'w': pages[p]} for p in range(1, 605)}},
                     ensure_ascii=False, separators=(',', ':'))
    (out / 'pages-v1.json').write_text(doc, encoding='utf-8')
    with zipfile.ZipFile(out / 'mushaf-text-v1.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        z.writestr('pages.json', doc)
        for p in range(1, 605):
            z.writestr(f'p{p}.ttf', fonts[p])
    print('pack :', (out / 'mushaf-text-v1.zip').stat().st_size // (1024 * 1024), 'Mo')


if __name__ == '__main__':
    main()
