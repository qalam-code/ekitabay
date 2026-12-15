"""Fabrique le pack du Mushaf en texte : les mots de chaque page (glyphes QPC V2,
lignes, versets, hizb) et les 604 polices de page du complexe du roi Fahd.

Lancé par le workflow GitHub « Mushaf en texte » :
    python tool/mushaf_text/build_pack.py out
Écrit out/mushaf-text.zip : pages.json + p1.ttf … p604.ttf, et out/pages.json
seul (mise à jour des téléphones qui ont déjà les polices).

Page et ligne de chaque mot : on demande explicitement celles de la mise en
page QPC V2 (« v2_page » et « line_v2 »), qui vont avec les polices. Les
anciens champs « page » et « line_number » mélangent deux mises en page
(l'API renvoie même deux « line_number » par mot) : des mots se retrouvaient
sur la mauvaise page ou la mauvaise ligne. Les versets sont lus sourate par
sourate puis rangés par page V2 : aucun mot ne peut manquer.
L'application le télécharge en une fois à la première ouverture.
"""
import json
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

API = ('https://api.quran.com/api/v4/verses/by_chapter/{c}?words=true'
       '&word_fields=code_v2,v2_page,line_v2&per_page=50&page={k}')
FONTS = [
    'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p{p}.ttf',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v2/QCF2{ppp}.ttf',
]
PAGES_VERSION = 3


def get(url: str) -> bytes:
    last = None
    for attempt in range(6):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'eKitabay-pack'})
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except Exception as e:  # réseau capricieux : on réessaie
            last = e
            time.sleep(2 * (attempt + 1))
    raise RuntimeError(f'{url} : {last}')


def collect_words():
    """Tous les mots du Coran, rangés par page V2 : {page: [[ligne, code, clé, fin], …]}."""
    pages = {p: [] for p in range(1, 605)}
    hizb = {}
    verses_seen = 0
    for c in range(1, 115):
        k = 1
        while True:
            data = json.loads(get(API.format(c=c, k=k)))
            for v in data['verses']:
                verses_seen += 1
                for w in v['words']:
                    code, page, line = w.get('code_v2'), w.get('v2_page'), w.get('line_v2')
                    if not (code and page and line):
                        raise SystemExit(f"Mot sans page/ligne V2 : {v['verse_key']} position {w.get('position')}")
                    pages[int(page)].append(
                        [int(line), code, v['verse_key'], 1 if w.get('char_type_name') == 'end' else 0])
                    hizb.setdefault(int(page), v.get('hizb_number'))
            nxt = (data.get('pagination') or {}).get('next_page')
            if not nxt:
                break
            k = nxt
        print('sourate', c, flush=True)
    if verses_seen != 6236:
        raise SystemExit(f'{verses_seen} versets lus au lieu de 6236')
    empty = [p for p, w in pages.items() if not w]
    if empty:
        raise SystemExit(f'Pages sans mots : {empty}')
    # dans chaque page : ligne par ligne, l'ordre de lecture étant gardé
    for p in pages:
        pages[p].sort(key=lambda w: w[0])  # tri stable : ordre des mots conservé
    return pages, hizb


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    words, hizb = collect_words()
    pages = {str(p): {'h': hizb.get(p), 'w': words[p]} for p in range(1, 605)}
    doc = json.dumps({'version': PAGES_VERSION, 'pages': pages}, ensure_ascii=False, separators=(',', ':'))
    with zipfile.ZipFile(out / 'mushaf-text.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for p in range(1, 605):
            font = None
            for t in FONTS:
                try:
                    font = get(t.format(p=p, ppp=f'{p:03d}'))
                    if len(font) > 1000:
                        break
                except Exception as e:
                    print('police', p, e)
            if not font:
                raise SystemExit(f'Police introuvable : page {p}')
            z.writestr(f'p{p}.ttf', font)
            if p % 50 == 0:
                print('police', p, flush=True)
        z.writestr('pages.json', doc)
    (out / 'pages.json').write_text(doc, encoding='utf-8')
    print('pack :', (out / 'mushaf-text.zip').stat().st_size // (1024 * 1024), 'Mo')


if __name__ == '__main__':
    main()
