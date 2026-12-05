"""Génère makharij.json (données téléchargées) et le peintre Flutter
(tracés fixes de l'anatomie et des lèvres) à partir du prototype."""
import json, os, re, sys
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'makharij_proto.py')).read().split("os.makedirs")[0]
ns = {}
exec(src, ns)

def dart_path(d, name):
    toks = re.findall(r'[MCLZ]|-?\d+(?:\.\d+)?', d)
    out, i, cmd = [f'  final {name} = Path()'], 0, None
    nums = []
    def flush():
        pass
    while i < len(toks):
        t = toks[i]
        if t in 'MCLZ':
            cmd = t; i += 1
            if t == 'Z':
                out.append('    ..close()')
            continue
        n = {'M': 2, 'L': 2, 'C': 6}[cmd]
        v = [toks[i + k] for k in range(n)]
        i += n
        fn = {'M': 'moveTo', 'L': 'lineTo', 'C': 'cubicTo'}[cmd]
        out.append(f'    ..{fn}({", ".join(x if "." in x else x + ".0" for x in v)})')
        if cmd == 'M':
            cmd = 'L'
    out[-1] += ';'
    return '\n'.join(out)

anat = {
 'nose': 'M236,8 C244,24 256,44 276,66 C286,76 288,84 278,88 C272,91 266,90 262,94',
 'nasal': 'M262,86 C240,78 196,62 150,60 C128,60 114,68 108,82',
 'palate': 'M242,100 C240,94 234,91 224,90 C206,87 186,85 168,86',
 'velum': 'M168,86 C150,88 136,96 130,108 C128,114 124,116 122,112 C122,104 132,90 150,82',
 'pharynx': 'M108,82 C104,120 104,170 106,238',
 'glottis': 'M106,214 L126,210',
 'larynx': 'M136,204 C132,214 130,226 132,238',
 'upperTooth': 'M242,100 L254,101 L258,125 L249,125 Z',
 'lowerTooth': 'M248,154 L258,153 L259,132 L250,132 Z',
 'chin': 'M258,158 C262,174 258,196 240,206 C210,214 180,212 160,204',
 'jawf': 'M124,114 C150,104 200,100 240,112 L248,124 C200,122 160,128 130,158 L120,236 L110,236 L110,100 Z',
 'nasalFlow': 'M132,100 C150,74 210,66 258,80 L272,84',
}
lips = {}
for st in ['rest', 'closed', 'round', 'f']:
    up, lo = ns['lips'](st)
    lips[st] = (up + ' Z', lo + ' Z')

dart = ['// Généré par tool/makharij_gen.py : tracés du schéma (coordonnées 320 × 250).',
        "import 'dart:ui';", '',
        'class MakhrajShapes {', '  MakhrajShapes._();', '']
for k, d in anat.items():
    dart.append(f'  static Path {k}() {{')
    dart.append(dart_path(d, 'p').replace('  final p', '    final p').replace('\n    ..', '\n      ..'))
    dart.append('    return p;\n  }\n')
for st, (up, lo) in lips.items():
    cap = st[0].upper() + st[1:]
    dart.append(f'  static (Path, Path) _lips{cap}() {{')
    dart.append(dart_path(up, 'u').replace('  final u', '    final u').replace('\n    ..', '\n      ..'))
    dart.append(dart_path(lo, 'l').replace('  final l', '    final l').replace('\n    ..', '\n      ..'))
    dart.append('    return (u, l);\n  }\n')
dart.append('  /// Lèvres supérieure et inférieure : rest, closed, round ou f.')
dart.append("  static (Path, Path) lips(String state) => switch (state) {")
dart.append("        'closed' => _lipsClosed(),")
dart.append("        'round' => _lipsRound(),")
dart.append("        'f' => _lipsF(),")
dart.append("        _ => _lipsRest(),")
dart.append('      };')
dart.append('}\n')
# default must be last in switch
body = '\n'.join(dart)
open('makhraj_shapes.dart', 'w').write(body)

T = {
 'jawf': ('Al-Jawf', 'الجَوْف', 'la cavité de la bouche et de la gorge'),
 'halq_deep': ('Aqṣā al-ḥalq', 'أَقْصَى الحَلْق', 'le fond de la gorge'),
 'halq_mid': ('Wasaṭ al-ḥalq', 'وَسَطُ الحَلْق', 'le milieu de la gorge'),
 'halq_top': ('Adnā al-ḥalq', 'أَدْنَى الحَلْق', 'le haut de la gorge, près de la bouche'),
 'lisan': ('Al-Lisān', 'اللِّسَان', 'la langue'),
 'shafatan': ('Ash-Shafatān', 'الشَّفَتَان', 'les lèvres'),
}
EXPLAIN = {
 'ا': ('jawf', "L'alif de prolongation (â long) sort du vide de la bouche et de la gorge : l'air passe librement, sans que la langue ni les lèvres ne s'appuient sur un point. Quand l'alif porte une hamza (ء), le son part du fond de la gorge."),
 'ه': ('halq_deep', "Le hâʾ sort du fond de la gorge, près de la poitrine : un souffle léger, sans frottement."),
 'ع': ('halq_mid', "La gorge se resserre en son milieu et la voix passe en vibrant."),
 'ح': ('halq_mid', "La gorge se resserre en son milieu et l'air passe en soufflant, sans voix."),
 'غ': ('halq_top', "Le haut de la gorge se resserre et la voix passe en vibrant ; le fond de la langue se relève (istiʿlâʾ)."),
 'خ': ('halq_top', "Le haut de la gorge se resserre et l'air passe en frottant, sans voix ; le fond de la langue se relève (istiʿlâʾ)."),
 'ق': ('lisan', "Le fond de la langue touche le voile du palais (la partie molle, au fond de la bouche)."),
 'ك': ('lisan', "La langue touche le palais un peu plus en avant que pour le qâf."),
 'ج': ('lisan', "Le milieu de la langue se colle au palais dur, puis se détache."),
 'ش': ('lisan', "Le milieu de la langue se relève vers le palais dur ; l'air se répand dans la bouche (tafashshî)."),
 'ي': ('lisan', "Le milieu de la langue se relève vers le palais dur, sans le toucher complètement."),
 'ض': ('lisan', "Un bord de la langue (ou les deux) s'appuie contre les molaires du haut, et le corps de la langue se relève vers le palais (iṭbâq). Lettre propre à l'arabe."),
 'ل': ('lisan', "L'avant des bords de la langue touche la gencive au-dessus des dents de devant."),
 'ن': ('lisan', "La pointe de la langue touche la gencive au-dessus des incisives, un peu en avant du lâm ; le son passe aussi par le nez (ghunna)."),
 'ر': ('lisan', "La pointe de la langue, avec un peu de son dos, touche la gencive tout près du nûn, sans rouler longuement."),
 'ت': ('lisan', "La pointe de la langue touche la base des incisives du haut."),
 'د': ('lisan', "La pointe de la langue touche la base des incisives du haut."),
 'ط': ('lisan', "La pointe de la langue touche la base des incisives du haut, et le corps de la langue se relève vers le palais (iṭbâq)."),
 'س': ('lisan', "La pointe de la langue s'approche des incisives du bas ; l'air siffle entre les dents (ṣafîr)."),
 'ز': ('lisan', "La pointe de la langue s'approche des incisives du bas ; l'air siffle entre les dents, avec la voix (ṣafîr)."),
 'ص': ('lisan', "La pointe de la langue s'approche des incisives du bas, l'air siffle entre les dents, et le corps de la langue se relève vers le palais (iṭbâq)."),
 'ث': ('lisan', "La pointe de la langue touche le bord des incisives du haut ; on la voit légèrement entre les dents."),
 'ذ': ('lisan', "La pointe de la langue touche le bord des incisives du haut ; on la voit légèrement entre les dents."),
 'ظ': ('lisan', "La pointe de la langue touche le bord des incisives du haut, et le corps de la langue se relève vers le palais (iṭbâq)."),
 'ف': ('shafatan', "L'intérieur de la lèvre du bas touche le bord des incisives du haut."),
 'ب': ('shafatan', "Les deux lèvres se ferment complètement, puis s'ouvrent."),
 'م': ('shafatan', "Les deux lèvres se ferment ; le son passe par le nez (ghunna)."),
 'و': ('shafatan', "Les deux lèvres s'arrondissent sans se fermer."),
}
ZONE = {'jawf': 'jawf', 'throat_deep': 'throat_deep', 'throat_mid': 'throat_mid', 'throat_top': 'throat_top'}
letters = {}
for l, s in ns['LETTERS'].items():
    key, text = EXPLAIN[l]
    name, ar, fr = T[key]
    e = {'tongue': [list(p) for p in s['pts']], 'lips': s.get('lips', 'rest'),
         'makhraj': f'{name} · {fr}', 'makhrajAr': ar, 'explain': text}
    if 'mark' in s: e['mark'] = list(s['mark'])
    if s.get('zone'): e['zone'] = s['zone']
    if s.get('itbaq'): e['itbaq'] = True
    if s.get('nasal'): e['nasal'] = True
    letters[l] = e
data = {'version': 1, 'rest': [list(p) for p in ns['REST']],
        'source': 'Schémas originaux eKitabay, d\'après les makhârij du tajwîd (Ibn al-Jazarî, al-Muqaddima).',
        'letters': letters}
json.dump(data, open('makharij.json', 'w'), ensure_ascii=False, indent=1)
print(len(letters))
