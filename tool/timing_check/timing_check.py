"""Le minutage des versets (mp3quran ayat_timing) correspond-il à
l'enregistrement ? Pour chaque début de verset annoncé, on cherche la pause
réelle la plus proche dans l'audio (silencedetect) et on mesure l'écart.

Affiche, par récitateur et par sourate : écart médian, et écart au début /
au milieu / à la fin de la sourate (pour voir s'il est constant ou s'il
grandit), puis une droite écart = a + b × temps.
Usage : python timing_check.py out
"""
import json
import re
import statistics
import subprocess
import sys
import urllib.request
from pathlib import Path

HOSTS = ['https://mp3quran.net', 'https://www.mp3quran.net']
READS = {74: 'Ali al-Hudhaifi (mp3quran)', 123: 'Mishary Alafasy (mp3quran)'}
QDC = {7: 'Mishari al-Afasy (quran.com)', 6: 'Mahmoud al-Husary (quran.com)', 3: 'as-Sudais (quran.com)'}
CHECK_ALL = False
SURAHS = [18, 33, 67]


def get(path_or_url: str) -> bytes:
    urls = [path_or_url] if path_or_url.startswith('http') else [h + path_or_url for h in HOSTS]
    last = None
    for u in urls:
        for _ in range(3):
            try:
                req = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'})
                with urllib.request.urlopen(req, timeout=120) as r:
                    return r.read()
            except Exception as e:
                last = e
    raise last


def silences(path: Path, want: int = 10):
    """Pauses de la récitation ; seuil abaissé tant qu'on en trouve trop peu
    (récitations avec écho : jamais de vrai silence entre les versets)."""
    best = []
    for noise, d in ((-38, 0.3), (-32, 0.25), (-27, 0.2), (-23, 0.18)):
        p = subprocess.run(['ffmpeg', '-i', str(path), '-af', f'silencedetect=noise={noise}dB:d={d}', '-f', 'null', '-'],
                           capture_output=True, text=True)
        s = [float(x) for x in re.findall(r'silence_start: ([0-9.]+)', p.stderr)]
        e = [float(x) for x in re.findall(r'silence_end: ([0-9.]+)', p.stderr)]
        best = list(zip(s, e))
        if len(best) >= want:
            break
    return best


def duration(path: Path) -> float:
    p = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', str(path)],
                       capture_output=True, text=True)
    try:
        return float(p.stdout.strip())
    except ValueError:
        return 0.0


def fit(points):
    n = len(points)
    if n < 2:
        return 0, 0
    mx = sum(x for x, _ in points) / n
    my = sum(y for _, y in points) / n
    sxx = sum((x - mx) ** 2 for x, _ in points)
    b = sum((x - mx) * (y - my) for x, y in points) / sxx if sxx else 0
    return my - b * mx, b


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    reads = {int(r['id']): r for r in json.loads(get('/api/v3/ayat_timing/reads'))}
    for rid, label in READS.items():
        r = reads.get(rid)
        if not r:
            print(f'{label} : lecture {rid} introuvable')
            continue
        print(f'=== {label} (lecture {rid}) {r["folder_url"]}')
        all_pts = []
        for s in SURAHS:
            timing = json.loads(get(f'/api/v3/ayat_timing?surah={s}&read={rid}'))
            mp3 = out / f'{rid}_{s:03d}.mp3'
            mp3.write_bytes(get(f'{r["folder_url"]}{s:03d}.mp3'))
            dur_p = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0',
                                    str(mp3)], capture_output=True, text=True)
            sil = silences(mp3, want=len(timing) // 2)
            pts = []
            for t in timing:
                a = int(t['ayah'])
                if a <= 1:
                    continue
                st = int(t['start_time']) / 1000
                # pause réelle la plus proche (fin de la pause = début de la voix)
                near = [e for (b, e) in sil if abs(e - st) < 15]
                if near:
                    e = min(near, key=lambda x: abs(x - st))
                    pts.append((st, e - st))
            if not pts:
                print(f'  sourate {s} : aucune pause trouvée')
                continue
            d = [y for _, y in pts]
            k = len(pts)
            third = lambda a, b: statistics.median(y for _, y in pts[a:b]) if b > a else 0
            last_end = max(int(t['end_time']) for t in timing) / 1000
            print(f'  sourate {s} : {k} versets · écart médian {statistics.median(d):+.2f} s · '
                  f'début {third(0, k // 3):+.2f} / milieu {third(k // 3, 2 * k // 3):+.2f} / fin {third(2 * k // 3, k):+.2f} s · '
                  f'fichier {float(dur_p.stdout.strip() or 0):.1f} s, minutage jusqu\'à {last_end:.1f} s')
            all_pts += pts
            mp3.unlink()
        a, b = fit(all_pts)
        print(f'  droite : écart = {a:+.2f} s + {b * 100:+.3f} % du temps')

    # quran.com : fichier de la sourate et ses timings (verse timestamps).
    for qid, label in QDC.items():
        print(f'=== {label} (chapter_reciter {qid})')
        all_pts = []
        for s in SURAHS:
            data = json.loads(get(f'https://api.quran.com/api/v4/chapter_recitations/{qid}/{s}?segments=true'))
            af = data['audio_file']
            ts = af.get('timestamps') or []
            if not ts:
                print(f'  sourate {s} : pas de timings')
                continue
            mp3 = out / f'q{qid}_{s:03d}.mp3'
            mp3.write_bytes(get(af['audio_url']))
            sil = silences(mp3, want=len(ts) // 2)
            pts = []
            for t in ts:
                if t['verse_key'].endswith(':1'):
                    continue
                st = int(t['timestamp_from']) / 1000
                near = [e for (b, e) in sil if abs(e - st) < 15]
                if near:
                    pts.append((st, min(near, key=lambda x: abs(x - st)) - st))
            last = max(int(t['timestamp_to']) for t in ts) / 1000
            dur = duration(mp3)
            mp3.unlink()
            if not pts:
                print(f'  sourate {s} : aucune pause trouvée · fichier {dur:.1f} s, timings jusqu\'à {last:.1f} s')
                continue
            k = len(pts)
            third = lambda a, b: statistics.median(y for _, y in pts[a:b]) if b > a else 0
            print(f'  sourate {s} : {k} versets · écart médian {statistics.median(y for _, y in pts):+.2f} s · '
                  f'début {third(0, k // 3):+.2f} / milieu {third(k // 3, 2 * k // 3):+.2f} / fin {third(2 * k // 3, k):+.2f} s · '
                  f'fichier {dur:.1f} s, timings jusqu\'à {last:.1f} s · {af["audio_url"]}')
            all_pts += pts
        a, b = fit(all_pts)
        print(f'  droite : écart = {a:+.2f} s + {b * 100:+.3f} % du temps')

    if not CHECK_ALL:
        return
    # Tous les récitateurs Hafs (114 sourates) : contrôle rapide sur Al-Mulk.
    print('=== Tous les récitateurs Hafs, sourate 67 (écart médian ; fin = dernier tiers)')
    rows = []
    for rid, r in reads.items():
        if (r.get('rewaya') or '').strip() != 'حفص عن عاصم' or (r.get('soar_count') or 0) != 114:
            continue
        try:
            timing = json.loads(get(f'/api/v3/ayat_timing?surah=67&read={rid}'))
            mp3 = out / f'q_{rid}.mp3'
            mp3.write_bytes(get(f'{r["folder_url"]}067.mp3'))
            sil = silences(mp3, want=len(timing) // 2)
            extra = duration(mp3) - max(int(t['end_time']) for t in timing) / 1000
            mp3.unlink()
        except Exception as e:
            print(f'  {rid} : erreur {type(e).__name__}')
            continue
        pts = []
        for t in timing:
            if int(t['ayah']) <= 1:
                continue
            st = int(t['start_time']) / 1000
            near = [e for (b, e) in sil if abs(e - st) < 15]
            if near:
                pts.append((st, min(near, key=lambda x: abs(x - st)) - st))
        if len(pts) < 5:
            print(f'  {rid} {r["name"].strip()} : trop peu de pauses ({len(pts)}), fichier - minutage {extra:+.1f} s')
            continue
        d = [y for _, y in pts]
        k = len(pts)
        rows.append((abs(statistics.median(d)), rid, r['name'].strip(), statistics.median(d),
                     statistics.median(y for _, y in pts[2 * k // 3:]), extra))
    for _, rid, name, med, end, extra in sorted(rows, reverse=True):
        flag = '  <-- décalé' if abs(med) > 0.6 or abs(end) > 0.6 else ''
        print(f'  {rid:>4} {name} : médian {med:+.2f} s, fin {end:+.2f} s, fichier - minutage {extra:+.1f} s{flag}')


if __name__ == '__main__':
    main()
