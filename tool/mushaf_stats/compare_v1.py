"""Le Mushaf V1 (impression de Médine 1405) peut-il remplacer le V2 (1441)
sans rien casser ? Vérifie, avec les données de quran.com :
  1. pour chaque page, le premier et le dernier verset en V1, en V2, et dans
     assets/data/hafs_pages.json (utilisé par toute l'application) ;
  2. le nombre de lignes par page en V1 ;
  3. la taille réelle des lettres V1 par rapport aux V2, à largeur égale ;
  4. où trouver les 604 polices V1.

Usage : python compare_v1.py <dossier du pack V2 décompressé (p1.ttf…)>
"""
import io
import json
import sys
import urllib.request
from pathlib import Path

from fontTools.ttLib import TTFont

API = ('https://api.quran.com/api/v4/verses/by_chapter/{c}?words=true'
       '&word_fields=code_v1,code_v2,v1_page,v2_page,line_v2,line_number'
       '&per_page=50&page={k}')
V1_FONTS = [
    'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v1/ttf/p{p}.ttf',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v1/QCF_P{ppp}.TTF',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v1/QCF_P{ppp}.ttf',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v1/QCF{ppp}.ttf',
]


def get(url: str) -> bytes:
    req = urllib.request.Request(url, headers={'User-Agent': 'ekitabay-tool'})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def pairs(items):
    # la réponse contient deux fois « line_number » : la 1re valeur est la V1
    d = {}
    for k, v in items:
        if k == 'line_number':
            d.setdefault('_lines', []).append(v)
        d.setdefault(k, v)  # garde la 1re valeur
    return d


def collect():
    words = []  # (serial, v1_page, v1_line, code_v1, v2_page, v2_line, code_v2)
    serial = 0
    for c in range(1, 115):
        k = 1
        while True:
            data = json.loads(get(API.format(c=c, k=k)), object_pairs_hook=pairs)
            for v in data['verses']:
                serial += 1
                for w in v['words']:
                    lines = w.get('_lines') or [None]
                    words.append((serial, w.get('v1_page'), lines[0], w.get('code_v1'),
                                  w.get('v2_page'), w.get('line_v2'), w.get('code_v2')))
            nxt = (data.get('pagination') or {}).get('next_page')
            if not nxt:
                break
            k = nxt
    return serial, words


def ranges(words, page_i):
    """Page -> (premier verset qui y commence, dernier verset qui y commence)."""
    first_page = {}
    for w in words:
        first_page.setdefault(w[0], w[page_i])
    r = {}
    for s, p in first_page.items():
        a, b = r.get(p, (s, s))
        r[p] = (min(a, s), max(b, s))
    return r


def ink_ratio(font_bytes_or_path, codes_line):
    """Hauteur moyenne des lettres / largeur de la ligne (même unité)."""
    f = TTFont(io.BytesIO(font_bytes_or_path) if isinstance(font_bytes_or_path, bytes) else font_bytes_or_path)
    cmap = f.getBestCmap()
    gs = f.getGlyphSet()
    hmtx = f['hmtx']
    from fontTools.pens.boundsPen import BoundsPen
    width = 0
    heights = []
    for ch in ' '.join(codes_line):
        g = cmap.get(ord(ch))
        if not g:
            continue
        width += hmtx[g][0]
        if ch == ' ':
            continue
        pen = BoundsPen(gs)
        gs[g].draw(pen)
        if pen.bounds:
            heights.append(pen.bounds[3] - pen.bounds[1])
    return (sum(heights) / len(heights)) / width if heights and width else 0


def main() -> None:
    pack = Path(sys.argv[1])
    n, words = collect()
    print('versets lus :', n, ' mots :', len(words))
    missing = sum(1 for w in words if not (w[1] and w[2] and w[3]))
    print('mots sans page/ligne/code V1 :', missing)

    app = json.loads(Path('assets/data/hafs_pages.json').read_text(encoding='utf-8'))['pages']
    app_r = {i + 1: (a, b) for i, (a, b) in enumerate(app)}
    v1 = ranges(words, 1)
    v2 = ranges(words, 4)
    d1 = [p for p in range(1, 605) if v1.get(p) != app_r.get(p)]
    d2 = [p for p in range(1, 605) if v2.get(p) != app_r.get(p)]
    print(f'pages V1 différentes de hafs_pages.json : {len(d1)}', d1[:40])
    print(f'pages V2 différentes de hafs_pages.json : {len(d2)}', d2[:40])
    for p in d1[:15]:
        print(f'  page {p}: app {app_r.get(p)}  V1 {v1.get(p)}  V2 {v2.get(p)}')

    # lignes par page en V1
    lines = {}
    for w in words:
        if w[1] and w[2]:
            lines.setdefault(w[1], set()).add(w[2])
    over = [p for p, ls in lines.items() if max(ls) > 15]
    print('pages V1 avec une ligne > 15 :', over[:20])

    # polices V1
    font1 = None
    url = ''
    for t in V1_FONTS:
        try:
            b = get(t.format(p=3, ppp='003'))
            ok = len(b) > 1000
            print('police V1', 'OK ' if ok else 'vide', t)
            if ok and font1 is None:
                font1 = b
                url = t
        except Exception as e:
            print('police V1 KO', t, type(e).__name__)
    if font1:
        ok_all = 0
        for p in (1, 150, 300, 450, 604):
            try:
                ok_all += len(get(url.format(p=p, ppp=f'{p:03d}'))) > 1000
            except Exception:
                pass
        print(f'source V1 retenue : {url}  ({ok_all}/5 pages testées présentes)')
        # taille des lettres : page 3, ligne la plus longue
        page3 = [w for w in words if w[1] == 3]
        by1 = {}
        for w in page3:
            by1.setdefault(w[2], []).append(w[3])
        page3b = [w for w in words if w[4] == 3]
        by2 = {}
        for w in page3b:
            by2.setdefault(w[5], []).append(w[6])
        r1 = max((ink_ratio(font1, l) for l in by1.values() if len(l) > 6), default=0)
        r2 = max((ink_ratio(str(pack / 'p3.ttf'), l) for l in by2.values() if len(l) > 6), default=0)
        print(f'hauteur des lettres / largeur de ligne (page 3) : V1 {r1:.4f}  V2 {r2:.4f}  '
              f'→ V1 = {r1 / r2 * 100:.0f} % de V2' if r2 else 'ratio indisponible')


if __name__ == '__main__':
    main()
