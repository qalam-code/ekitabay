"""Mushaf 1405 (V1) : la partie dessinée des mots, lue de deux façons.

1. comme l'application : boîte enregistrée dans l'en-tête du glyphe (glyf),
   caractères placés de gauche à droite ;
2. par le tracé réel des contours (fontTools BoundsPen).
Affiche les écarts, et le détail de la page 112 (lignes 3 et 10).

Usage : python ink_check_v1.py <dossier contenant pages.json et p1.ttf … p604.ttf>
"""
import json
import sys
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.ttLib import TTFont


def main() -> None:
    d = Path(sys.argv[1])
    pages = json.loads((d / 'pages.json').read_text(encoding='utf-8'))['pages']
    multi = total = bad = 0
    worst = []
    for p in list(range(3, 605)):
        font = TTFont(d / f'p{p}.ttf')
        upm = font['head'].unitsPerEm
        cmap = font.getBestCmap()
        hmtx = font['hmtx']
        glyf = font['glyf']
        gs = font.getGlyphSet()
        detail = p == 112
        for w in pages[str(p)]['w']:
            code = w[1]
            total += 1
            if len(code) > 1:
                multi += 1
            # 1. en-tête, gauche à droite
            x = 0
            lo = hi = None
            for ch in code:
                g = cmap.get(ord(ch))
                if not g:
                    continue
                gl = glyf[g]
                if getattr(gl, 'numberOfContours', 0) != 0 and hasattr(gl, 'xMin'):
                    lo = x + gl.xMin if lo is None else min(lo, x + gl.xMin)
                    hi = x + gl.xMax if hi is None else max(hi, x + gl.xMax)
                x += hmtx[g][0]
            # 2. tracé réel
            x2 = 0
            lo2 = hi2 = None
            for ch in code:
                g = cmap.get(ord(ch))
                if not g:
                    continue
                pen = BoundsPen(gs)
                gs[g].draw(pen)
                if pen.bounds:
                    a, _, b, _ = pen.bounds
                    lo2 = x2 + a if lo2 is None else min(lo2, x2 + a)
                    hi2 = x2 + b if hi2 is None else max(hi2, x2 + b)
                x2 += hmtx[g][0]
            if lo is None or lo2 is None:
                continue
            diff = (abs(lo - lo2) + abs(hi - hi2)) / upm
            if diff > 0.02:
                bad += 1
                worst.append((diff, p, w[0], len(code)))
            if detail and w[0] in (3, 10):
                print(f'p112 l{w[0]} len {len(code)} adv {x / upm:.3f} '
                      f'entête [{lo / upm:.3f},{hi / upm:.3f}] tracé [{lo2 / upm:.3f},{hi2 / upm:.3f}]')
        font.close()
    print(f'mots : {total}, à plusieurs caractères : {multi}, en-tête faux (> 0,02 em) : {bad}')
    for x in sorted(worst, reverse=True)[:15]:
        print(f'  écart {x[0]:.3f} em  page {x[1]} ligne {x[2]} ({x[3]} caractères)')


if __name__ == '__main__':
    main()
