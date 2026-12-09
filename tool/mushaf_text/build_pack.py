"""Fabrique le pack du Mushaf en texte : les mots de chaque page (glyphes QPC V2,
lignes, versets, hizb) et les 604 polices de page du complexe du roi Fahd.

Lancé par le workflow GitHub « Mushaf en texte » :
    python tool/mushaf_text/build_pack.py out
Écrit out/mushaf-text.zip : pages.json + p1.ttf … p604.ttf.
L'application le télécharge en une fois à la première ouverture.
"""
import json
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

API = 'https://api.quran.com/api/v4/verses/by_page/{p}?words=true&word_fields=code_v2,line_number&per_page=50'
FONTS = [
    'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p{p}.ttf',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v2/QCF2{ppp}.ttf',
]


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


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    pages = {}
    with zipfile.ZipFile(out / 'mushaf-text.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for p in range(1, 605):
            data = json.loads(get(API.format(p=p)))
            verses = data['verses']
            words = []
            for v in verses:
                for w in v['words']:
                    code, line = w.get('code_v2'), w.get('line_number')
                    if code and line:
                        words.append([line, code, v['verse_key'], 1 if w.get('char_type_name') == 'end' else 0])
            pages[str(p)] = {'h': verses[0].get('hizb_number') if verses else None, 'w': words}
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
                print('page', p)
        z.writestr('pages.json', json.dumps({'version': 1, 'pages': pages}, ensure_ascii=False, separators=(',', ':')))
    print('pack :', (out / 'mushaf-text.zip').stat().st_size // (1024 * 1024), 'Mo')


if __name__ == '__main__':
    main()
