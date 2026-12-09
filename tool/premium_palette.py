"""Fait passer les écrans sur la palette jour/nuit (lib/core/theme/palette.dart).
Usage : python3 tool/premium_palette.py [--write]"""
import re, glob, sys, os
WRITE = '--write' in sys.argv
EXCLUDE = ['lib/core/share/share_card.dart', 'lib/core/theme/palette.dart',
           'lib/features/arabic/presentation/widgets/makhraj_diagram.dart',
           'lib/features/arabic/presentation/widgets/makhraj_shapes.dart',
           'lib/features/tajwid/data/tajwid_rules.dart',
           'lib/features/mushaf/presentation/providers/highlights_provider.dart',
           'lib/features/mushaf/presentation/widgets/highlight_painter.dart',
           'lib/features/mushaf/presentation/widgets/mushaf_page_view.dart',
           'lib/core/share/video_share.dart',
           'lib/features/settings/presentation/pages/about_page.dart']
ROLE = {}
for h in ['FBF8F1','F7F6F2','FAF7F0','F7F6F1']: ROLE[h]='P.bg'
for h in ['1E2A24','1F2533','241E28','1E2A2B']: ROLE[h]='P.ink'
for h in ['5B6660','5E6472','615A66','5F5A50','5B6664','7B8190']: ROLE[h]='P.muted'
for h in ['ECE6D8','E6E2D6','E6E0E8','E5DECD']: ROLE[h]='P.line'
for h in ['F3EFE5']: ROLE[h]='P.soft'
INLINE = {k: v for k, v in ROLE.items() if v in ('P.bg', 'P.line', 'P.soft')}

def matching(s, i):
    """s[i] is an opening bracket; return index after its match."""
    pairs = {'(': ')', '[': ']', '{': '}'}
    depth = 0; q = None; j = i
    while j < len(s):
        c = s[j]
        if q:
            if c == '\\': j += 2; continue
            if c == q: q = None
        elif s.startswith('//', j):
            j = s.find('\n', j)
            if j < 0: return len(s)
            continue
        elif c in '\'"': q = c
        elif c in '([{': depth += 1
        elif c in ')]}':
            depth -= 1
            if depth == 0: return j + 1
        j += 1
    return len(s)

def enclosing_call(s, i):
    depth = 0; j = i - 1
    while j >= 0:
        c = s[j]
        if c in ')]}': depth += 1
        elif c in '([{':
            if depth == 0:
                if c != '(': return ''
                m = re.search(r'([A-Za-z_][\w.]*)\s*$', s[:j])
                return m.group(1) if m else ''
            depth -= 1
        j -= 1
    return ''

def key_before(s, i):
    m = re.search(r'(\w+)\s*:\s*$', s[:i])
    return m.group(1) if m else ''

files = [f for f in glob.glob('lib/**/*.dart', recursive=True) if f not in EXCLUDE]
dyn_names = set()
texts = {f: open(f, encoding='utf-8').read() for f in files}

# 1. declarations
decl = re.compile(r'^([ \t]*)(static\s+)?(?:const|final)\s+(\w+)\s*=\s*Color\(0x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})\);', re.M)
for f, s in texts.items():
    def rep(m):
        ind, st, name, a, hexv = m.groups()
        hexu = hexv.upper()
        role = ROLE.get(hexu) if a.upper() == 'FF' else None
        val = role or f'P.tone(const Color(0x{a}{hexv}))'
        if ind and not st:  # constante locale (dans une fonction) : inchangée
            return m.group(0)
        dyn_names.add(name)
        return f'{ind}{st or ""}Color get {name} => {val};'
    texts[f] = decl.sub(rep, s)

# 2. inline literals
for f, s in texts.items():
    for h, role in INLINE.items():
        s = re.sub(r'(?:const\s+)?Color\(0x[Ff][Ff]' + h + r'\)', role, s, flags=re.I)
    texts[f] = s

# 3. Colors.white / black
BG_CALLS = {'Material', 'BoxDecoration', 'Container', 'Card', 'ColoredBox', 'Scaffold', 'AppBar', 'Ink',
            'DecoratedBox', 'ListTile', 'SwitchListTile', 'Drawer', 'BottomSheet', 'ElevatedButton.styleFrom',
            'DropdownButton', 'PopupMenuButton', 'showModalBottomSheet', 'Chip', 'FilterChip', 'ChoiceChip'}
for f, s in texts.items():
    out = []; last = 0
    for m in re.finditer(r'\bColors\.(white|black87|black54|black45|black)\b(?!\.)', s):
        call = enclosing_call(s, m.start()); key = key_before(s, m.start())
        w = m.group(1); new = None
        if w == 'white' and (call in BG_CALLS or key in ('backgroundColor', 'fillColor')) and key not in ('foregroundColor', 'iconColor', 'textColor'):
            new = 'P.card'
        elif w == 'black' and call in ('TextStyle', 'copyWith') and key == 'color':
            new = 'P.arabic'
        elif w == 'black87' and key == 'color':
            new = 'P.ink'
        elif w in ('black54', 'black45') and key == 'color':
            new = 'P.muted'
        if new:
            out.append(s[last:m.start()]); out.append(new); last = m.end()
    out.append(s[last:]); texts[f] = ''.join(out)

# 4. AppBars on paper -> emerald with star pattern
for f, s in texts.items():
    pos = 0
    while True:
        m = re.search(r'\bAppBar\(', s[pos:])
        if not m: break
        a = pos + m.end() - 1; e = matching(s, a)
        seg = s[a:e]; new = seg
        paperish = r'(P\.bg|P\.card|_paper|usulPaper)'
        if re.search(r'backgroundColor:\s*' + paperish + r'\b', new):
            new = re.sub(r'backgroundColor:\s*' + paperish + r'\b', 'backgroundColor: P.bar', new)
            new = re.sub(r'foregroundColor:\s*(_ink|usulInk|P\.ink)\b', 'foregroundColor: P.onBar', new)
            new = re.sub(r'color:\s*(_ink|usulInk|P\.ink)\b', 'color: P.onBar', new)
            new = re.sub(r'color:\s*(_muted|usulMuted|P\.muted)\b', 'color: P.onBar', new)
        if 'flexibleSpace' not in new and 'backgroundColor: Colors.transparent' not in new:
            new = '(flexibleSpace: const StarPattern(), ' + new[1:]
        s = s[:a] + new + s[e:]
        pos = a + len(new)
    texts[f] = s

# 5. const removal / declaration conversion
dyn_re = re.compile(r'(?<![\w.])(' + '|'.join(sorted(map(re.escape, dyn_names), key=len, reverse=True)) + r')\b|\bP\.(?!tone\(const)') if dyn_names else re.compile(r'\bP\.')
def has_dyn(t): return bool(re.search(r'\bP\.[a-z]', t)) or bool(re.search(r'(?<![\w.])(' + '|'.join(map(re.escape, dyn_names)) + r')\b', t))
issues = []
for f, s in texts.items():
    # declarations: [static] const NAME = expr;
    def conv(m):
        ind, st, name, rest = m.group(1), m.group(2), m.group(3), m.group(4)
        return m.group(0)
    edits = []
    for m in re.finditer(r'^([ \t]*)(static\s+)?const\s+(?:(\w+(?:<[^>]*>)?)\s+)?(\w+)\s*=\s*', s, re.M):
        start_expr = m.end()
        # find end ';' at depth 0
        j = start_expr; depth = 0; q = None
        while j < len(s):
            c = s[j]
            if q:
                if c == '\\': j += 2; continue
                if c == q: q = None
            elif c in '\'"': q = c
            elif c in '([{': depth += 1
            elif c in ')]}': depth -= 1
            elif c == ';' and depth == 0: break
            j += 1
        expr = s[start_expr:j]
        if not has_dyn(expr): continue
        ind, st, typ, name = m.group(1), m.group(2), m.group(3), m.group(4)
        if ind == '' or st:
            t = typ or (re.match(r'\s*([A-Z]\w*)\s*[.(]', expr).group(1) if re.match(r'\s*([A-Z]\w*)\s*[.(]', expr) else 'dynamic')
            edits.append((m.start(), j + 1, f'{ind}{st or ""}{t} get {name} => {expr.strip()};'))
        else:
            edits.append((m.start(), start_expr, f'{ind}final {typ + " " if typ else ""}{name} = '))
    for a, b, t in sorted(edits, reverse=True):
        s = s[:a] + t + s[b:]
    # expression consts
    rem = []
    for m in re.finditer(r'\bconst\s+(?=[A-Za-z_<\[{])', s):
        k = m.end()
        mm = re.match(r'(?:<[^>]*>\s*)?(?:[A-Za-z_][\w]*(?:\.[A-Za-z_]\w*)?\s*(?:<[^>]*>)?\s*)?', s[k:])
        k2 = k + mm.end()
        if k2 < len(s) and s[k2] in '([{':
            e = matching(s, k2)
            if has_dyn(s[k:e]): rem.append(m.start())
    for a in sorted(rem, reverse=True):
        s = s[:a] + s[a:].replace('const', '', 1).lstrip(' ') if False else s[:a] + re.sub(r'^const\s+', '', s[a:], count=1)
    # default params referencing dynamic names
    for m in re.finditer(r'\b(?:Color|TextStyle)\??\s+\w+\s*=\s*(\w+)', s):
        if m.group(1) in dyn_names: issues.append(f'{f}: paramètre par défaut {m.group(0)}')
    if 'P.' in s or 'StarPattern' in s:
        if 'core/theme/palette.dart' not in s:
            rel = '/'.join(['..'] * (f.count('/') - 1)) + '/core/theme/palette.dart'
            lines = s.split('\n'); idx = max(i for i, l in enumerate(lines) if l.startswith('import '))
            lines.insert(idx + 1, f"import '{rel}';"); s = '\n'.join(lines)
    texts[f] = s

changed = [f for f in files if texts[f] != open(f, encoding='utf-8').read()]
print('fichiers modifiés :', len(changed))
print('noms dynamiques :', sorted(dyn_names))
for i in issues: print('À VOIR', i)
if WRITE:
    for f in changed: open(f, 'w', encoding='utf-8').write(texts[f])
