"""Son du rappel du vendredi : fin du verset 33:56,
« يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُوا۟ صَلُّوا۟ عَلَيْهِ وَسَلِّمُوا۟ تَسْلِيمًا »,
récitée par ʿAlī al-Ḥudhayfī (enregistrement du Complexe du roi Fahd,
libre d'usage dans les applications), d'après mp3quran.net.

1. minutage du verset 56 de la sourate 33 (ayat_timing de mp3quran) ;
2. découpe du verset dans le fichier de la sourate ;
3. coupure à la pause du milieu (waqf après « عَلَى ٱلنَّبِيِّ ») ;
4. volume normalisé, fondu de sortie, ogg mono : out/salawat.ogg.
Usage : python make_salawat.py out
"""
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

HOSTS = ['https://mp3quran.net', 'https://www.mp3quran.net']


def get(path_or_url: str) -> bytes:
    urls = [path_or_url] if path_or_url.startswith('http') else [h + path_or_url for h in HOSTS]
    last = None
    for u in urls:
        for _ in range(3):
            try:
                req = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'})
                with urllib.request.urlopen(req, timeout=90) as r:
                    return r.read()
            except Exception as e:
                last = e
    raise last


def run(*args) -> str:
    p = subprocess.run(args, capture_output=True, text=True)
    if p.returncode != 0:
        raise SystemExit(p.stderr[-2000:])
    return p.stderr + p.stdout


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    reads = json.loads(get('/api/v3/ayat_timing/reads'))
    cands = [r for r in reads if 'الحذيفي' in (r.get('name') or '') and (r.get('rewaya') or '').strip() == 'حفص عن عاصم']
    for r in cands:
        print('candidat :', r.get('id'), r.get('name'), r.get('soar_count'), r.get('folder_url'))
    if not cands:
        raise SystemExit('al-Ḥudhayfī (Hafs) introuvable dans ayat_timing/reads')
    read = sorted(cands, key=lambda r: -(r.get('soar_count') or 0))[0]
    timing = json.loads(get(f"/api/v3/ayat_timing?surah=33&read={read['id']}"))
    t = next((x for x in timing if int(x['ayah']) == 56), None)
    if not t:
        raise SystemExit('minutage de 33:56 introuvable')
    start, end = int(t['start_time']) / 1000, int(t['end_time']) / 1000
    print(f'33:56 : {start:.2f} s -> {end:.2f} s ({end - start:.2f} s)')

    mp3 = out / '033.mp3'
    mp3.write_bytes(get(read['folder_url'] + '033.mp3'))
    verse = out / 'verse.wav'
    run('ffmpeg', '-y', '-ss', f'{start}', '-to', f'{end}', '-i', str(mp3), '-ac', '1', '-ar', '44100', str(verse))

    # pauses dans le verset
    log = run('ffmpeg', '-i', str(verse), '-af', 'silencedetect=noise=-38dB:d=0.25', '-f', 'null', '-')
    starts = [float(x) for x in re.findall(r'silence_start: ([0-9.]+)', log)]
    ends = [float(x) for x in re.findall(r'silence_end: ([0-9.]+)', log)]
    dur = end - start
    pauses = list(zip(starts, ends))
    print('pauses :', [(round(a, 2), round(b, 2)) for a, b in pauses])
    # morceaux de voix entre les pauses (pauses de moins de 0,25 s ignorées)
    bounds = [0.0] + [x for p in pauses for x in p] + [dur]
    pieces = [(bounds[k], bounds[k + 1]) for k in range(0, len(bounds) - 1, 2) if bounds[k + 1] - bounds[k] > 0.8]
    print('morceaux :', [(round(a, 2), round(b, 2)) for a, b in pieces])

    def export(a: float, b: float, path: Path, fade: bool = True) -> None:
        length = b - a
        af = 'loudnorm=I=-14:TP=-1.5:LRA=11'
        if fade:
            af += f',afade=t=in:d=0.04,afade=t=out:st={max(0, length - 0.3):.2f}:d=0.3'
        run('ffmpeg', '-y', '-ss', f'{a}', '-t', f'{length}', '-i', str(verse), '-af', af,
            '-ac', '1', '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '5', str(path))

    # pour vérifier à l'oreille : le verset entier et chaque morceau
    run('ffmpeg', '-y', '-i', str(verse), str(out / 'verset-entier.mp3'))
    for k, (a, b) in enumerate(pieces, 1):
        export(max(0, a - 0.1), min(dur, b + 0.15), out / f'morceau-{k}.ogg')
        run('ffmpeg', '-y', '-i', str(out / f'morceau-{k}.ogg'), str(out / f'morceau-{k}.mp3'))
        print(f'morceau {k} : {a:.2f}-{b:.2f} s ({b - a:.2f} s)')

    # Le minutage de mp3quran est en avance pour ce récitateur : la phrase
    # « يا أيها الذين آمنوا صلوا عليه وسلموا تسليما » commence au début du
    # dernier morceau et continue après la fin indiquée. On repart donc du
    # fichier de la sourate, depuis ce point, jusqu'à la pause qui suit
    # « تسليما » (première pause après au moins 4 s de voix).
    if len(pieces) < 2:
        raise SystemExit('morceaux introuvables')
    anchor = start + pieces[-1][0] - 0.12
    window = out / 'fin.wav'
    run('ffmpeg', '-y', '-ss', f'{anchor}', '-t', '18', '-i', str(mp3), '-ac', '1', '-ar', '44100', str(window))
    log2 = run('ffmpeg', '-i', str(window), '-af', 'silencedetect=noise=-38dB:d=0.35', '-f', 'null', '-')
    s2 = [float(x) for x in re.findall(r'silence_start: ([0-9.]+)', log2)]
    print('pauses après le point de départ :', [round(x, 2) for x in s2])
    stop = next((x for x in s2 if x > 4.0), None)
    if stop is None:
        raise SystemExit('fin de la phrase introuvable')
    length = stop + 0.15
    print(f'phrase : {anchor:.2f} s -> {anchor + length:.2f} s dans la sourate ({length:.2f} s)')
    final = out / 'salawat.ogg'
    run('ffmpeg', '-y', '-i', str(window), '-t', f'{length}',
        '-af', f'loudnorm=I=-14:TP=-1.5:LRA=11,afade=t=in:d=0.04,afade=t=out:st={max(0, length - 0.3):.2f}:d=0.3',
        '-ac', '1', '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '5', str(final))
    run('ffmpeg', '-y', '-i', str(final), str(out / 'salawat-ecoute.mp3'))
    print(f'son : {length:.2f} s, {final.stat().st_size // 1024} Ko')


if __name__ == '__main__':
    main()
