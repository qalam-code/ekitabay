"""Prototype des schémas de makhraj (coupe de profil, visage tourné vers la droite).
Les mêmes coordonnées et le même algorithme seront repris en Flutter."""
import subprocess, os

W, H = 320, 250

# --- langue : points du dos (racine -> pointe), lissés en Catmull-Rom ---
REST = [(130, 196), (140, 152), (190, 132), (228, 136), (245, 140)]

def cr_path(pts):
    """Catmull-Rom -> courbes de Bézier cubiques (même calcul côté Dart)."""
    d = f'M{pts[0][0]},{pts[0][1]} '
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f'C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p2[0]},{p2[1]} '
    return d

def tongue(pts):
    tip = pts[-1]
    d = cr_path(pts)
    # dessous de la langue : de la pointe vers le plancher de la bouche, puis retour à la racine
    d += f'C{tip[0]-4},{tip[1]+14} {tip[0]-22},{tip[1]+22} 222,166 '
    d += f'C200,174 160,180 136,204 '
    d += f'L{pts[0][0]},{pts[0][1]} Z'
    return d

def lips(state):
    if state == 'closed':
        up = 'M262,94 C278,96 288,104 288,114 C288,121 284,126 262,126 L260,110'
        lo = 'M262,126 C284,126 289,131 288,139 C287,149 276,156 258,158 L260,140'
    elif state == 'round':
        up = 'M262,94 C282,96 294,106 294,116 C294,122 290,123 282,122 L262,116'
        lo = 'M282,130 C290,129 294,133 293,140 C291,150 278,156 258,158 L262,140'
    elif state == 'f':
        up = 'M262,94 C278,96 287,104 287,112 C287,118 283,121 270,121 L261,114'
        lo = 'M258,126 C270,123 280,129 281,138 C280,149 272,156 258,158 L262,140'
    else:
        up = 'M262,94 C278,96 287,104 287,113 C287,120 283,123 268,123 L261,114'
        lo = 'M266,134 C281,133 287,137 286,143 C285,151 274,156 258,158 L262,142'
    return up, lo

ANATOMY = """
<!-- nez et front -->
<path d="M236,8 C244,24 256,44 276,66 C286,76 288,84 278,88 C272,91 266,90 262,94" class="skin"/>
<!-- cavité nasale -->
<path d="M262,86 C240,78 196,62 150,60 C128,60 114,68 108,82" class="line"/>
<!-- palais dur et alvéoles -->
<path d="M242,100 C240,94 234,91 224,90 C206,87 186,85 168,86" class="line"/>
<!-- voile du palais et luette -->
<path d="M168,86 C150,88 136,96 130,108 C128,114 124,116 122,112 C122,104 132,90 150,82" class="velum"/>
<!-- paroi arrière de la gorge -->
<path d="M108,82 C104,120 104,170 106,238" class="line"/>
<!-- larynx (cordes vocales) -->
<path d="M106,214 L126,210" class="line"/>
<path d="M136,204 C132,214 130,226 132,238" class="line"/>
<!-- incisives -->
<path d="M242,100 L254,101 L258,125 L249,125 Z" class="tooth"/>
<path d="M248,154 L258,153 L259,132 L250,132 Z" class="tooth"/>
<!-- gencive et menton -->
<path d="M258,158 C262,174 258,196 240,206 C210,214 180,212 160,204" class="skin"/>
"""

LETTERS = {
 'ا': dict(zone='jawf', pts=REST, lips='rest'),
 'ب': dict(pts=REST, lips='closed', mark=(289, 126)),
 'ت': dict(pts=[(130,196),(140,150),(190,126),(228,110),(242,102)], mark=(243,101)),
 'ث': dict(pts=[(130,196),(140,150),(190,128),(240,124),(262,129)], mark=(258,128)),
 'ج': dict(pts=[(130,196),(142,140),(198,90),(232,120),(245,136)], mark=(198,86)),
 'ح': dict(pts=REST, mark=(110,168), zone='throat_mid'),
 'خ': dict(pts=[(130,196),(138,124),(186,116),(228,134),(245,140)], mark=(118,122), zone='throat_top'),
 'د': dict(pts=[(130,196),(140,150),(190,126),(228,110),(242,102)], mark=(243,101)),
 'ذ': dict(pts=[(130,196),(140,150),(190,128),(240,124),(262,129)], mark=(258,128)),
 'ر': dict(pts=[(130,196),(140,150),(188,124),(220,102),(233,95)], mark=(233,93)),
 'ز': dict(pts=[(130,196),(140,150),(190,128),(232,122),(247,129)], mark=(249,128)),
 'س': dict(pts=[(130,196),(140,150),(190,128),(232,122),(247,129)], mark=(249,128)),
 'ش': dict(pts=[(130,196),(142,140),(198,90),(232,120),(245,136)], mark=(198,86)),
 'ص': dict(pts=[(130,196),(138,118),(190,100),(232,120),(247,129)], mark=(249,128), itbaq=True),
 'ض': dict(pts=[(130,196),(138,118),(196,94),(232,104),(244,110)], mark=(212,90), itbaq=True),
 'ط': dict(pts=[(130,196),(138,118),(190,98),(228,106),(242,102)], mark=(243,101), itbaq=True),
 'ظ': dict(pts=[(130,196),(138,118),(190,100),(240,120),(262,129)], mark=(258,128), itbaq=True),
 'ع': dict(pts=REST, mark=(110,168), zone='throat_mid'),
 'غ': dict(pts=[(130,196),(138,124),(186,116),(228,134),(245,140)], mark=(118,122), zone='throat_top'),
 'ف': dict(pts=REST, lips='f', mark=(257,124)),
 'ق': dict(pts=[(130,196),(134,110),(178,116),(228,134),(245,140)], mark=(136,104)),
 'ك': dict(pts=[(130,196),(144,124),(172,92),(226,128),(245,139)], mark=(170,88)),
 'ل': dict(pts=[(130,196),(140,150),(188,124),(226,102),(238,96)], mark=(238,95)),
 'م': dict(pts=REST, lips='closed', mark=(289, 126), nasal=True),
 'ن': dict(pts=[(130,196),(140,150),(188,124),(228,104),(241,98)], mark=(241,97), nasal=True),
 'ه': dict(pts=REST, mark=(112,210), zone='throat_deep'),
 'و': dict(pts=[(130,196),(138,128),(188,122),(228,136),(245,140)], lips='round', mark=(295,124)),
 'ي': dict(pts=[(130,196),(142,140),(198,90),(232,120),(245,136)], mark=(198,86)),
}

STYLE = """<style>
.line{fill:none;stroke:#5a3b2e;stroke-width:2.2;stroke-linecap:round}
.faint{fill:none;stroke:#cdb9a8;stroke-width:1.4}
.skin{fill:none;stroke:#5a3b2e;stroke-width:2.4;stroke-linecap:round}
.velum{fill:#e9c9bd;stroke:#5a3b2e;stroke-width:2}
.tooth{fill:#fffdf8;stroke:#5a3b2e;stroke-width:1.6}
.tongue{fill:#d9776a;stroke:#7a2f25;stroke-width:2}
.lip{fill:#e6a59a;stroke:#7a2f25;stroke-width:2}
.lbl{font:10px sans-serif;fill:#8a7a6c}
</style>"""

def svg(letter, spec):
    up, lo = lips(spec.get('lips', 'rest'))
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W*2}" height="{H*2}" viewBox="0 0 {W} {H}">',
             STYLE, '<rect width="100%" height="100%" fill="#fbf8f1"/>']
    zone = spec.get('zone')
    if zone == 'jawf':
        parts.append('<path d="M122,116 C150,100 200,96 250,118 L252,128 C200,124 160,130 128,160 L118,236 L110,236 L110,100 Z" fill="#f3d58a" opacity=".55"/>')
    zones = {'throat_deep': (106, 196, 30, 30), 'throat_mid': (106, 150, 30, 36), 'throat_top': (108, 104, 30, 36)}
    if zone in zones:
        x, y, w, h = zones[zone]
        parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="#f3d58a" opacity=".55"/>')
    parts.append(ANATOMY)
    parts.append(f'<path d="{tongue(spec["pts"])}" class="tongue"/>')
    parts.append(f'<path d="{up} Z" class="lip"/><path d="{lo} Z" class="lip"/>')
    if spec.get('itbaq'):
        parts.append('<path d="M160,140 L160,118 M154,124 L160,116 L166,124" stroke="#7a2f25" stroke-width="2" fill="none"/>')
    if spec.get('nasal'):
        parts.append('<path d="M132,100 C150,74 210,66 258,80 L272,84" stroke="#2f6f8f" stroke-width="2.2" fill="none" stroke-dasharray="5 4"/>'
                     '<path d="M266,78 L274,85 L264,89" stroke="#2f6f8f" stroke-width="2.2" fill="none"/>')
    if 'mark' in spec:
        x, y = spec['mark']
        parts.append(f'<circle cx="{x}" cy="{y}" r="9" fill="#e8b04a" opacity=".35"/><circle cx="{x}" cy="{y}" r="4.5" fill="#c9791a" stroke="#fff" stroke-width="1.5"/>')
    for t, x, y in [('Nez', 286, 44), ('Lèvres', 288, 166), ('Palais', 188, 81), ('Gorge', 70, 160), ('Langue', 176, 158)]:
        parts.append(f'<text x="{x}" y="{y}" class="lbl">{t}</text>')
    parts.append(f'<text x="20" y="40" font-size="34" fill="#5b6b2e">{letter}</text>')
    parts.append('</svg>')
    return '\n'.join(parts)

os.makedirs('out', exist_ok=True)
for i, (l, spec) in enumerate(LETTERS.items()):
    p = f'out/{i:02d}.svg'
    open(p, 'w').write(svg(l, spec))
    subprocess.run(['rsvg-convert', p, '-o', p.replace('.svg', '.png')], check=True)
subprocess.run('convert out/0[0-9].png out/1[0-3].png +append -resize 50% a.png', shell=True)
print('ok')
