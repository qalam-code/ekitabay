"""Quels dossiers EveryAyah (Hafs) sont complets ? Pour chaque dossier :
premier et dernier verset de chaque sourate, la basmala (001001) et un
échantillon de versets au hasard (graine fixe). Un seul fichier absent
suffit à écarter le dossier.
Usage : python check_folders.py
"""
import concurrent.futures as cf
import random
import urllib.request

BASE = 'https://everyayah.com/data/'
FOLDERS = [
    'Alafasy_128kbps', 'Husary_128kbps', 'Husary_128kbps_Mujawwad', 'Husary_Muallim_128kbps',
    'Minshawy_Murattal_128kbps', 'Minshawy_Mujawwad_192kbps', 'Abdul_Basit_Murattal_192kbps',
    'Abdul_Basit_Mujawwad_128kbps', 'Abdurrahmaan_As-Sudais_192kbps', 'Saood_ash-Shuraym_128kbps',
    'Abu_Bakr_Ash-Shaatree_128kbps', 'Hani_Rifai_192kbps', 'Hudhaify_128kbps', 'MaherAlMuaiqly128kbps',
    'Yasser_Ad-Dussary_128kbps', 'khalefa_al_tunaiji_64kbps', 'ahmed_ibn_ali_al_ajamy_128kbps',
    'Muhammad_Ayyoub_128kbps', 'Muhammad_Jibreel_128kbps', 'Muhsin_Al_Qasim_192kbps', 'Nasser_Alqatami_128kbps',
    'Salah_Al_Budair_128kbps', 'Abdullaah_3awwaad_Al-Juhaynee_128kbps', 'Abdullah_Basfar_192kbps',
    'Abdullah_Matroud_128kbps', 'Mohammad_al_Tablaway_128kbps', 'Salaah_AbdulRahman_Bukhatir_128kbps',
    'Khaalid_Abdullaah_al-Qahtaanee_192kbps', 'Fares_Abbad_64kbps', 'Ghamadi_40kbps', 'Ali_Jaber_64kbps',
    'Akram_AlAlaqimy_128kbps', 'Ali_Hajjaj_AlSuesy_128kbps', 'aziz_alili_128kbps', 'Ayman_Sowaid_64kbps',
    'Yaser_Salamah_128kbps', 'Sahl_Yassin_128kbps', 'Ahmed_Neana_128kbps', 'Muhammad_AbdulKareem_128kbps',
    'Nabil_Rifa3i_48kbps', 'Karim_Mansoori_40kbps', 'mahmoud_ali_al_banna_32kbps', 'Ibrahim_Akhdar_32kbps',
    # variantes plus légères, au cas où la version 128 serait incomplète
    'Hudhaify_64kbps', 'Alafasy_64kbps', 'Husary_64kbps', 'Maher_AlMuaiqly_64kbps', 'Muhammad_Ayyoub_64kbps',
]
COUNTS = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118,
          64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
          60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50,
          40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7,
          3, 6, 3, 5, 4, 5, 6]
assert len(COUNTS) == 114 and sum(COUNTS) == 6236


def exists(url: str) -> bool:
    for _ in range(3):
        try:
            req = urllib.request.Request(url, method='HEAD', headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(req, timeout=30) as r:
                return r.status == 200 and int(r.headers.get('Content-Length') or 1) > 500
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return False
        except Exception:
            pass
    return False


def check(folder: str):
    rnd = random.Random(folder)
    keys = {(1, 1)}
    for s, n in enumerate(COUNTS, 1):
        keys.add((s, 1))
        keys.add((s, n))
    all_keys = [(s, a) for s, n in enumerate(COUNTS, 1) for a in range(1, n + 1)]
    keys.update(rnd.sample(all_keys, 120))
    urls = [f'{BASE}{folder}/{s:03d}{a:03d}.mp3' for s, a in sorted(keys)]
    with cf.ThreadPoolExecutor(16) as ex:
        ok = list(ex.map(exists, urls))
    missing = [u.rsplit('/', 1)[1] for u, o in zip(urls, ok) if not o]
    return folder, len(urls), missing


def main() -> None:
    good, bad = [], []
    for f in FOLDERS:
        folder, n, missing = check(f)
        if missing:
            bad.append(folder)
            print(f'INCOMPLET {folder} : {len(missing)}/{n} absents, ex. {missing[:6]}', flush=True)
        else:
            good.append(folder)
            print(f'COMPLET   {folder} ({n} fichiers testés)', flush=True)
    print('RETENUS :', ' '.join(good))
    print('ECARTES :', ' '.join(bad))


if __name__ == '__main__':
    main()
