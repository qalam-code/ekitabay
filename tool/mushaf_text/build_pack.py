"""Fabrique le pack du Mushaf en texte : les mots de chaque page (glyphes QPC V2,
lignes, versets, hizb) et les 604 polices de page du complexe du roi Fahd.

Lancé par le workflow GitHub « Mushaf en texte » :
    python tool/mushaf_text/build_pack.py out
Écrit out/mushaf-text.zip : pages.json + p1.ttf … p604.ttf, et out/pages.json
seul (mise à jour des téléphones qui ont déjà les polices).

Attention : avec word_fields=line_number, l'API renvoie DEUX clés « line_number »
par mot. La première est la ligne de la mise en page QPC V2 (celle des polices) ;
la seconde vient d'une autre mise en page. Un lecteur JSON ordinaire garde la
dernière : des mots se retrouvaient sur de mauvaises lignes (fin de sourate
répétée, versets manquants). On garde donc la PREMIÈRE.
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


PAGES_VERSION = 2


def _first_keys(pairs):
    """Objet JSON qui garde la première valeur d'une clé en double."""
    obj = {}
    for k, v in pairs:
        if k not in obj:
            obj[k] = v
    return obj


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    pages = {}
    with zipfile.ZipFile(out / 'mushaf-text.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for p in range(1, 605):
            data = json.loads(get(API.format(p=p)), object_pairs_hook=_first_keys)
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
        doc = json.dumps({'version': PAGES_VERSION, 'pages': pages}, ensure_ascii=False, separators=(',', ':'))
        z.writestr('pages.json', doc)
    (out / 'pages.json').write_text(doc, encoding='utf-8')
    print('pack :', (out / 'mushaf-text.zip').stat().st_size // (1024 * 1024), 'Mo')


if __name__ == '__main__':
    main()
