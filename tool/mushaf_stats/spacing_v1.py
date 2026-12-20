"""Mushaf 1405 (V1) : les espaces entre les mots. Lecture seule.

Pour chaque page : largeur des lignes avec l'espace de la police entre les
mots (méthode actuelle de l'application) et sans espace, et marges blanches
dessinées dans chaque mot (côtés du glyphe). But : savoir si les mots
remplissent déjà la ligne du Mushaf imprimé sans espace ajoutée, comme
l'affiche Quran.com.

Usage : python spacing_v1.py <dossier contenant pages.json et p1.ttf … p604.ttf>
"""
import json
import statistics as st
import sys
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont


def pct(vals, q):
    vals = sorted(vals)
    return vals[min(len(vals) - 1, int(q * len(vals)))]


def show(title, vals):
    print(f'{title} : min {min(vals):.3f}  1 % {pct(vals, .01):.3f}  10 % {pct(vals, .10):.3f}  '
          f'médiane {pct(vals, .5):.3f}  90 % {pct(vals, .9):.3f}  99 % {pct(vals, .99):.3f}  max {max(vals):.3f}')


def main() -> None:
    d = Path(sys.argv[1])
    pages = json.loads((d / 'pages.json').read_text(encoding='utf-8'))['pages']
    with_sp, no_sp, spaces, bearings, gaps_needed, spread = [], [], [], [], [], []
    per_page = {}
    for p in range(1, 605):
        font = TTFont(d / f'p{p}.ttf', lazy=True)
        upm = font['head'].unitsPerEm
        cmap = font.getBestCmap()
        hmtx = font['hmtx']
        gs = font.getGlyphSet()

        def adv(ch):
            g = cmap.get(ord(ch))
            return hmtx[g][0] / upm if g else 0.0

        def ink(code):
            # largeur dessinée du mot (sans les côtés blancs du glyphe)
            xmin, xmax = None, None
            x = 0.0
            for ch in code:
                g = cmap.get(ord(ch))
                if not g:
                    continue
                pen = BoundsPen(gs)
                gs[g].draw(pen)
                if pen.bounds:
                    a, _, b, _ = pen.bounds
                    xmin = x + a if xmin is None else min(xmin, x + a)
                    xmax = x + b if xmax is None else max(xmax, x + b)
                x += hmtx[g][0]
            return 0.0 if xmin is None else (xmax - xmin) / upm

        space = adv(' ')
        spaces.append(space)
        lines = {}
        for w in pages[str(p)]['w']:
            lines.setdefault(w[0], []).append(w[1])
        ws, ns, inks = {}, {}, {}
        for n, codes in lines.items():
            words = sum(sum(adv(c) for c in code) for code in codes)
            ns[n] = words
            ws[n] = words + space * (len(codes) - 1)
            inks[n] = sum(ink(c) for c in codes)
            if words > 0:
                bearings.append(1 - inks[n] / words)
        widest = max(ws.values())
        full = [n for n in ws if ws[n] >= widest * 0.82]
        per_page[p] = (widest, max(ns.values()), space)
        if p >= 3:
            with_sp.append(widest)
            no_sp.append(max(ns.values()))
            fw = [ns[n] for n in full]
            if len(fw) > 2:
                spread.append((max(fw) - min(fw)) / max(fw))
            # espace qui resterait à répartir sur une ligne pleine si les mots
            # étaient collés : en part de la ligne la plus longue sans espace
            m = max(ns.values())
            for n in full:
                gaps_needed.append((m - ns[n]) / m)
        font.close()

    print('pages 3 à 604 :')
    show('  ligne la plus longue AVEC espaces (em)', with_sp)
    show('  ligne la plus longue SANS espace (em) ', no_sp)
    show('  largeur de l\'espace de la police (em)', spaces[2:])
    show('  part blanche dessinée dans les mots   ', bearings)
    show('  écart entre lignes pleines d\'une page (sans espace, part)', spread)
    show('  blanc à répartir par ligne pleine si mots collés (part)', gaps_needed)
    for p in (1, 2, 3, 50, 114, 115, 116, 117, 332, 333):
        w, n, s = per_page[p]
        print(f'  page {p:>3} : avec espaces {w:.3f} em, sans {n:.3f} em, espace {s:.3f} em')


if __name__ == '__main__':
    main()
