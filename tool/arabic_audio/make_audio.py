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
VOICE = 'ar-SA-HamedNeural'
RATE = '-15%'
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
                    await edge_tts.Communicate(pausal(text), VOICE, rate=RATE).save(str(path))
                    if path.stat().st_size > 0:
                        return
                except Exception as e:  # réseau capricieux : on réessaie
                    print('nouvel essai', attempt + 1, text[:30], e)
                await asyncio.sleep(2 * (attempt + 1))
            raise RuntimeError(f'Échec : {text}')

    await asyncio.gather(*(one(t) for t in items))


def main() -> None:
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
