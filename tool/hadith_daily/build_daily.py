"""Hadith expliqué du jour : prépare le fichier téléchargé par l'application.

Un hadith par jour, pris dans l'Encyclopédie des hadiths traduits
(HadeethEnc.com, en français), en changeant de thème chaque jour : thème 1,
thème 2, … thème 7, puis on recommence avec le hadith suivant de chaque thème.
L'application choisit le jour par la date ; tous les téléphones affichent donc
le même hadith le même jour, même hors ligne une fois le fichier reçu.

Contenu repris tel quel (conditions de l'éditeur : aucune modification,
source citée).

Usage : python build_daily.py <dossier de sortie>
"""
import json
import sys
import time
import urllib.request
from datetime import date

API = 'https://hadeethenc.com/api/v1'
LANG = 'fr'
PER_THEME = 60  # au plus 60 hadiths par thème : plus d'un an de hadiths du jour

FIELDS = [
    'id', 'title', 'hadeeth', 'attribution', 'grade', 'explanation', 'hints',
    'words_meanings', 'hadeeth_intro', 'hadeeth_ar',
]


def get(path):
    sep = '&' if '?' in path else '?'
    url = f'{API}{path}{sep}language={LANG}'
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'eKitabay (hadith du jour)'})
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.loads(r.read().decode('utf-8'))
        except Exception as e:  # réseau capricieux : on réessaie
            print(f'  {url} : {e} (essai {attempt + 1})', flush=True)
            time.sleep(2 + attempt * 3)
    raise SystemExit(f'Échec : {url}')


def main(out):
    roots = [c for c in get('/categories/roots/') if int(c.get('hadeeths_count') or 0) > 0]
    print('Thèmes :', [c['title'] for c in roots], flush=True)

    seen = set()
    per_theme = {}
    for c in roots:
        ids = []
        page = 1
        while len(ids) < PER_THEME:
            data = get(f"/hadeeths/list/?category_id={c['id']}&page={page}&per_page=100")
            for h in data.get('data', []):
                hid = str(h['id'])
                if hid not in seen and len(ids) < PER_THEME:
                    seen.add(hid)
                    ids.append(hid)
            last = int((data.get('meta') or {}).get('last_page') or page)
            if page >= last:
                break
            page += 1
        per_theme[c['id']] = ids
        print(f"{c['title']} : {len(ids)} hadiths", flush=True)

    # Un thème différent chaque jour (tour à tour).
    order = []
    for j in range(PER_THEME):
        for c in roots:
            ids = per_theme[c['id']]
            if j < len(ids):
                order.append((c, ids[j]))

    days = []
    for n, (c, hid) in enumerate(order, 1):
        h = get(f'/hadeeths/one/?id={hid}')
        if not str(h.get('hadeeth') or '').strip():
            continue
        days.append({
            'theme_id': str(c['id']),
            'theme': c['title'],
            'h': {k: h.get(k) for k in FIELDS if h.get(k) not in (None, '', [])},
        })
        if n % 25 == 0:
            print(f'{n} / {len(order)}', flush=True)
        time.sleep(0.15)

    doc = {
        'version': 1,
        'generated': date.today().isoformat(),
        'source': 'HadeethEnc.com — Encyclopédie des hadiths traduits (français), sans modification',
        'days': days,
    }
    import os
    os.makedirs(out, exist_ok=True)
    with open(f'{out}/hadith-daily.json', 'w', encoding='utf-8') as f:
        json.dump(doc, f, ensure_ascii=False, separators=(',', ':'))
    print(f'{len(days)} jours écrits.', flush=True)


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'out')
