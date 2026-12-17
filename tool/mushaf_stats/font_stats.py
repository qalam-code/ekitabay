"""Mesure, pour chacune des 604 pages, la largeur naturelle de sa ligne la
plus longue (en « em » : 1 = la taille de la police), comme l'application la
calcule (mots séparés par une espace, police de la page).

Usage : python font_stats.py <dossier contenant pages.json et p1.ttf … p604.ttf>
Affiche la répartition, pour choisir une taille commune à toutes les pages.
"""
import json
import sys
from pathlib import Path

from fontTools.ttLib import TTFont


def main() -> None:
    d = Path(sys.argv[1])
    pages = json.loads((d / 'pages.json').read_text(encoding='utf-8'))['pages']
    widest = {}
    for p in range(3, 605):  # pages 1 et 2 : mise en page à part
        font = TTFont(d / f'p{p}.ttf', lazy=True)
        upm = font['head'].unitsPerEm
        cmap = font.getBestCmap()
        hmtx = font['hmtx']

        def adv(ch: str) -> int:
            g = cmap.get(ord(ch))
            return hmtx[g][0] if g else 0

        lines = {}
        for w in pages[str(p)]['w']:
            lines.setdefault(w[0], []).append(w[1])
        best = 0.0
        for codes in lines.values():
            text = ' '.join(codes)
            best = max(best, sum(adv(c) for c in text) / upm)
        widest[p] = best
        font.close()
    vals = sorted(widest.values())
    n = len(vals)

    def pct(q: float) -> float:
        return vals[min(n - 1, int(q * n))]

    print('pages mesurées :', n)
    for q in (0, 0.01, 0.05, 0.10, 0.25, 0.5, 0.75, 0.9, 0.95, 0.99):
        print(f'  {int(q * 100):>3} %  {pct(q):.4f} em')
    print(f'  max    {vals[-1]:.4f} em')
    print('les 15 pages les plus larges :')
    for p, w in sorted(widest.items(), key=lambda e: -e[1])[:15]:
        print(f'  page {p:>3}  {w:.4f} em')
    print('les 10 pages les plus étroites :')
    for p, w in sorted(widest.items(), key=lambda e: e[1])[:10]:
        print(f'  page {p:>3}  {w:.4f} em')
    print('page 50 :', f'{widest[50]:.4f}', ' page 51 :', f'{widest[51]:.4f}')


if __name__ == '__main__':
    main()
