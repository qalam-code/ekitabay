"""Fabrique le pack des sons du module Arabe (un MP3 par texte prononcé).

Lancé par le workflow GitHub « Sons du module Arabe » :
    python tool/arabic_audio/make_audio.py out
Écrit out/arabic-audio.zip : un fichier <clé>.mp3 par texte et manifest.json.
La clé est la même que dans l'application (ArabicAudioPack.keyOf) :
les 16 premiers caractères du SHA-1 du texte après ArabicSpeaker.pausal.

Sans argument « --synth », liste seulement les textes (vérification locale).
"""
import asyncio
import hashlib
import json
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Réglages choisis après écoute des échantillons (workflow « Échantillons… »).
VOICE = 'ar-SA-HamedNeural'
RATE = '-15%'
MADD = 1  # nombre de lettres de prolongation écrites (1 = texte tel quel)

# Lettres de prolongation (madd) : voyelle brève suivie de la lettre longue.
_MADD = re.compile('(\u064E)(\u0627)|(\u064F)(\u0648)(?![\u064B-\u0652])|(\u0650)(\u064A)(?![\u064B-\u0652])')


def stretch(text: str, n: int) -> str:
    """Écrit n fois la lettre de prolongation (bَاب → بَااب) pour que la voix
    tienne vraiment la voyelle longue."""
    if n <= 1:
        return text
    def rep(m: re.Match) -> str:
        short = m.group(1) or m.group(3) or m.group(5)
        long = m.group(2) or m.group(4) or m.group(6)
        return short + long * n
    return _MADD.sub(rep, text)
ARABIC = re.compile('[؀-ۿ]')


def pausal(text: str) -> str:
    """Copie exacte de ArabicSpeaker.pausal (lib/features/arabic/data/arabic_speaker.dart)."""
    t = text.rstrip()
    if not t:
        return text
    last = ord(t[-1])
    if 0x0621 <= last <= 0x064A or last == 0x0651:
        return t + 'ْ'
    return t


def key_of(text: str) -> str:
    return hashlib.sha1(pausal(text).encode('utf-8')).hexdigest()[:16]


def texts() -> list[str]:
    out: list[str] = []
    alphabet = (ROOT / 'lib/features/arabic/data/alphabet.dart').read_text(encoding='utf-8')
    for m in re.finditer(r"ArabicLetter\(letter: '([^']+)'[^)]*?arabicName: '([^']+)'[^)]*?word: '([^']+)'", alphabet):
        letter, name, word = m.groups()
        out += [name, word]
        # lettre isolée à la manière du tajwîd (_MakhrajSectionState._isolated)
        out.append(name if letter == 'ا' else f'أَ{letter}ْ')
    out += re.findall(r"ArabicSign\('([^']+)'", alphabet)

    lessons = json.loads((ROOT / 'content/arabic/lessons.json').read_text(encoding='utf-8'))
    for lesson in lessons['lessons']:
        for b in lesson.get('blocks', []):
            if b.get('type') == 'examples':
                out += [i.get('ar', '').replace('←', '،') for i in b.get('items', [])]
            elif b.get('type') == 'table':
                for row in b.get('rows', []):
                    cell = next((str(c) for c in row if ARABIC.search(str(c))), '')
                    out.append(cell)
        out += [v.get('ar', '') for v in lesson.get('vocab', [])]

    ajr = json.loads((ROOT / 'content/arabic/ajurrumiyya.json').read_text(encoding='utf-8'))
    for c in ajr['chapters']:
        out += [p.get('ar', '') for p in c.get('paras', [])]

    seen, unique = set(), []
    for t in out:
        if t.strip() and key_of(t) not in seen:
            seen.add(key_of(t))
            unique.append(t)
    return unique


async def synth(items: list[str], out: Path) -> None:
    import edge_tts  # pip install edge-tts

    sem = asyncio.Semaphore(4)

    async def one(text: str) -> None:
        path = out / f'{key_of(text)}.mp3'
        async with sem:
            for attempt in range(5):
                try:
                    await edge_tts.Communicate(stretch(pausal(text), MADD), VOICE, rate=RATE).save(str(path))
                    if path.stat().st_size > 0:
                        return
                except Exception as e:  # réseau capricieux : on réessaie
                    print('nouvel essai', attempt + 1, text[:30], e)
                await asyncio.sleep(2 * (attempt + 1))
            raise RuntimeError(f'Échec : {text}')

    await asyncio.gather(*(one(t) for t in items))


SAMPLE_WORDS = ['بَاب', 'بَاء', 'مَاء', 'نُور', 'فِيل', 'كِتَاب']
SAMPLE_VOICES = ['ar-SA-HamedNeural', 'ar-SA-ZariyahNeural', 'ar-EG-ShakirNeural', 'ar-EG-SalmaNeural']
SAMPLE_STYLES = [('normal', '-15%', 1), ('lent', '-35%', 1), ('madd2', '-15%', 2), ('madd3', '-20%', 3)]


async def samples(out: Path) -> None:
    """Petits fichiers à écouter pour choisir la voix et le réglage du madd."""
    import edge_tts

    out.mkdir(parents=True, exist_ok=True)
    names = {'بَاب': 'bab', 'بَاء': 'baa', 'مَاء': 'maa', 'نُور': 'nour', 'فِيل': 'fil', 'كِتَاب': 'kitab'}
    for vi, voice in enumerate(SAMPLE_VOICES, 1):
        for si, (style, rate, madd) in enumerate(SAMPLE_STYLES, 1):
            # un fichier par voix et réglage, les six mots à la suite
            text = ' ، '.join(stretch(pausal(w), madd) for w in SAMPLE_WORDS)
            short = voice.split('-')[2].replace('Neural', '')
            path = out / f'{vi}{si}_{short}_{style}.mp3'
            # le service coupe parfois : on réessaie, puis on passe à la suite
            for attempt in range(4):
                try:
                    await edge_tts.Communicate(text, voice, rate=rate).save(str(path))
                    print('ok', path.name)
                    break
                except Exception as e:
                    print('échec', path.name, attempt + 1, type(e).__name__)
                    if path.exists():
                        path.unlink()
                    await asyncio.sleep(5 * (attempt + 1))
    try:  # voix de Google Traduction, pour comparer
        from gtts import gTTS
        for slow in (False, True):
            gTTS(' ، '.join(SAMPLE_WORDS), lang='ar', slow=slow).save(str(out / f'5{int(slow) + 1}_Google_{"lent" if slow else "normal"}.mp3'))
    except Exception as e:
        print('gTTS :', e)
    if not any(out.iterdir()):
        raise SystemExit('Aucun échantillon produit.')
    with zipfile.ZipFile(out.parent / 'arabic-audio-samples.zip', 'w') as z:
        for f in sorted(out.iterdir()):
            z.write(f, f.name)
    print('Mots :', ' · '.join(names[w] for w in SAMPLE_WORDS))


def main() -> None:
    if '--samples' in sys.argv:
        asyncio.run(samples(Path(sys.argv[1]) / 'samples'))
        return
    items = texts()
    print(len(items), 'textes')
    if '--synth' not in sys.argv:
        for t in items[:20]:
            print(key_of(t), t)
        return
    out = Path(sys.argv[1])
    sounds = out / 'sounds'
    sounds.mkdir(parents=True, exist_ok=True)
    asyncio.run(synth(items, sounds))
    manifest = {
        # à augmenter dans content/arabic/audio.json pour que les téléphones
        # proposent de mettre à jour leurs sons
        'version': json.loads((ROOT / 'content/arabic/audio.json').read_text(encoding='utf-8'))['version'],
        'voice': VOICE,
        'count': len(items),
        'files': {key_of(t): t for t in items},
    }
    (sounds / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False), encoding='utf-8')
    with zipfile.ZipFile(out / 'arabic-audio.zip', 'w', zipfile.ZIP_STORED) as z:
        for f in sorted(sounds.iterdir()):
            z.write(f, f.name)
    print('pack :', (out / 'arabic-audio.zip').stat().st_size // 1024, 'Ko')


if __name__ == '__main__':
    main()
