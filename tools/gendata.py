#!/usr/bin/env python3
"""Generate the editor's data: src/consts.s (command codes, first in the
program) and src/data.s (fonts, catalog, key maps, menus, help text).

  python3 tools/gendata.py

Fonts: six bold bitmap fonts from the bitmap-fonts collection (tools/fonts/,
see SOURCE.md): Tamzen 5x9, Ctrld 10 and 13, Terminus 16, 20 and 24.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import catalog        # noqa: E402

# ---------------------------------------------------------------------------
# Characters in the fonts: ASCII 32..126, then « and », then a box for
# everything else. The program maps UTF-8 « » (C2 AB, C2 BB) to 95 and 96.
CHARS = [chr(c) for c in range(32, 127)] + ['\xab', '\xbb']
NGLYPH = len(CHARS) + 1          # + the box


def bdf_font(name):
    g = json.load(open(os.path.join(HERE, 'fonts', name + '.json')))
    asc = max(x['BBh'] + x['BBoy'] for x in g if x)
    desc = -min(x['BBoy'] for x in g if x)
    w = max(x['DWIDTH'] for x in g if x)
    h = asc + desc

    def glyph(ch):
        o = ord(ch)
        i = o - 32 if o < 127 else o - 161 + 95
        gl = g[i] if 0 <= i < len(g) else None
        rows = [0] * h
        if gl:
            bits = gl.get('BITS', 8)
            top = asc - (gl['BBh'] + gl['BBoy'])
            for r, v in enumerate(gl['BITMAP']):
                for b in range(bits):
                    if v >> (bits - 1 - b) & 1:
                        x, y = b + gl['BBox'], top + r
                        if 0 <= x < w and 0 <= y < h:
                            rows[y] |= 1 << (w - 1 - x)
        return rows
    return w, h, glyph


def make_fonts():
    """[(w, cell h, rows, [glyph rows...])] smallest first."""
    fonts = []
    for name, gap in (('Tamzen9b', 1), ('Ctrld10b', 1), ('Ctrld13b', 1),
                      ('Terminus16b', 1), ('Terminus20b', 1),
                      ('Terminus24b', 1)):  # bold faces: easier to read
        w, h, gf = bdf_font(name)
        gl = [gf(c) for c in CHARS]
        used = [r for r in range(h) if any(g[r] for g in gl)]
        lo, hi = min(used), max(used)
        gl = [g[lo:hi + 1] for g in gl]
        fonts.append((w, hi - lo + 1 + gap, gl))
    out = []
    for w, cell, gl in fonts:
        rows = len(gl[0])
        box = [0] * rows                      # box for unknown characters
        left, right = 1 << (w - 2), 1         # columns 1 and w-1... inside
        full = sum(1 << b for b in range(w - 1)) & ~0  # columns 0..w-2
        for r in range(1, rows - 1):
            box[r] = full if r in (1, rows - 2) else (1 << (w - 2)) | 1
        out.append((w, cell, rows, gl + [box]))
    return out


# ---------------------------------------------------------------------------
# Commands. Codes 32..126 insert that character; 0x80 + n run command n.
COMMANDS = [
    'left', 'right', 'up', 'down', 'pgup', 'pgdn', 'home', 'end',
    'wleft', 'wright', 'top', 'bottom', 'bksp', 'del', 'newline', 'tab',
    'navmode', 'editmode', 'togglemode', 'nummode', 'caps',
    'build', 'run', 'save', 'open', 'quit',
    'catalog', 'labels', 'gotodef', 'back', 'fwd', 'find', 'findnext',
    'gotoline', 'gotoerr', 'cutline', 'copyline', 'paste', 'undo', 'redo',
    'fontup', 'fontdn', 'menus', 'cols', 'linenum', 'autobuild', 'help',
    'helpline', 'laquo', 'raquo', 'dupline', 'comment', 'replace', 'uifont', 'heavy',
    'findword', 'snippets', 'settings',
]
C = {n: 0x80 + i for i, n in enumerate(COMMANDS)}
REPEAT = {'left', 'right', 'up', 'down', 'pgup', 'pgdn', 'wleft', 'wright',
          'bksp', 'del', 'undo', 'redo'}

# Key codes (DMCP)
KEYNAMES = {1: 'S+', 2: '1/x', 3: 'Sqrt', 4: 'LOG', 5: 'LN', 6: 'XEQ',
            7: 'STO', 8: 'RCL', 9: 'Rdn', 10: 'SIN', 11: 'COS', 12: 'TAN',
            13: 'ENTER', 14: 'x<>y', 15: '+/-', 16: 'EEX', 17: '<-',
            18: 'Up', 19: '7', 20: '8', 21: '9', 22: '/', 23: 'Down',
            24: '4', 25: '5', 26: '6', 27: '*', 28: 'SHIFT', 29: '1', 30: '2',
            31: '3', 32: '-', 33: 'EXIT', 34: '0', 35: '.', 36: 'R/S', 37: '+'}

LETTERS = {1: 'a', 2: 'b', 3: 'c', 4: 'd', 5: 'e', 6: 'f', 7: 'g', 8: 'h',
           9: 'i', 10: 'j', 11: 'k', 12: 'l', 14: 'm', 15: 'n', 16: 'o',
           19: 'p', 20: 'q', 21: 'r', 22: 's', 24: 't', 25: 'u', 26: 'v',
           27: 'w', 29: 'x', 30: 'y', 31: 'z'}

# Typing letters (lower case; CAPS gives capitals), as in DB48X alpha mode
KM_L0 = dict(LETTERS)
KM_L0.update({13: 'newline', 17: 'bksp', 18: 'left', 23: 'right',
              32: '_', 33: 'navmode', 34: ':', 35: ',', 36: ' ',
              37: 'nummode'})
# Typing numbers and symbols
KM_N0 = {1: '[', 2: ']', 3: '{', 4: '}', 5: '(', 6: ')', 7: '=', 8: ':',
         9: '!', 10: '"', 11: '@', 12: ';', 13: 'newline', 14: '<', 15: '>',
         16: '#', 17: 'bksp', 18: 'left', 19: '7', 20: '8', 21: '9', 22: '/',
         23: 'right', 24: '4', 25: '5', 26: '6', 27: '*', 29: '1', 30: '2',
         31: '3', 32: '-', 33: 'navmode', 34: '0', 35: ',', 36: ' ',
         37: 'nummode'}
# SHIFT while typing: the characters of the DB48X overlay (alpha SHIFT).
# Where the overlay shows a symbol Ed cannot type (Sigma, sqrt, pi...),
# the key carries a closing bracket or an Ed function. Keys left out
# here type from the other typing layer.
KM_E1 = {2: '^', 6: '(', 8: '%', 10: '<', 11: '=', 12: '>',
         19: '7', 20: '8', 21: '9', 22: '/', 24: '4', 25: '5', 26: '6',
         27: '*', 29: '1', 30: '2', 31: '3', 32: '-', 34: '0', 35: '.',
         36: 'laquo', 37: '+',
         1: 'tab', 3: '\\', 4: '`', 5: ')', 9: 'caps', 14: 'comment',
         13: 'newline', 17: 'del', 18: 'up', 23: 'down', 33: 'navmode'}
# SHIFT SHIFT while typing: the characters of the DB48X overlay (alpha
# SHIFT SHIFT); its arrows move by page, word, line end and text end.
KM_E2 = {6: "'", 13: '"', 14: '~', 17: 'newline', 19: '?', 21: '[',
         22: '/', 24: '#', 26: '|', 27: '*', 29: '&', 30: '@', 31: '$',
         34: ';', 36: '{', 37: '!',
         20: ']', 35: '}', 25: 'raquo',
         3: 'pgup', 9: 'pgdn', 7: 'wright', 8: 'wleft', 10: 'home',
         12: 'end', 1: 'top', 2: 'bottom', 4: 'undo', 5: 'redo',
         18: 'pgup', 23: 'pgdn', 33: 'navmode'}
# Navigation mode
KM_V0 = {1: 'catalog', 2: 'labels', 3: 'find', 4: 'findnext', 5: 'gotoline',
         6: 'build', 7: 'save', 8: 'open', 9: 'run', 10: 'fontdn',
         11: 'fontup', 12: 'menus', 13: 'editmode', 14: 'copyline',
         15: 'cutline', 16: 'paste', 17: 'bksp', 18: 'pgup', 19: 'home',
         20: 'up', 21: 'end', 22: 'undo', 23: 'pgdn', 24: 'left',
         25: 'gotodef', 26: 'right', 27: 'redo', 29: 'wleft', 30: 'down',
         31: 'wright', 32: 'cols', 33: 'quit', 34: 'back', 35: 'fwd',
         36: 'editmode', 37: 'gotoerr'}
KM_V1 = {18: 'top', 23: 'bottom', 20: 'pgup', 30: 'pgdn', 19: 'top',
         31: 'bottom', 17: 'del', 13: 'newline', 22: 'linenum',
         27: 'autobuild', 32: 'helpline', 14: 'dupline', 16: 'comment',
         12: 'help', 24: 'wleft', 26: 'wright', 33: 'quit', 3: 'replace',
         4: 'findword', 1: 'snippets'}
KM_V2 = {12: 'help', 33: 'quit', 10: 'uifont', 11: 'heavy', 1: 'settings'}

# Settings (SHIFT SHIFT F2): (label, field, [(value, name)], hook). The
# field holds the value; hook 1 recomputes the menu and bar metrics.
# Their order is the list's. tools/build.py's defaults are in head.s.
OFFON = [(0, 'off'), (1, 'on')]
COLWS = [32, 40, 48, 64, 0, 16, 8]          # as COLWS in view.s


def settings(fonts):
    return [
        ('Text font', 'U_FONT',
         [(i, f'{w} x {cell}') for i, (w, cell, _, _) in enumerate(fonts)], 0),
        ('Menu and bar size', 'U_UISZ',
         [(0, 'large'), (1, 'medium'), (2, 'small')], 1),
        ('Heavier text', 'U_HEAVY', OFFON, 0),
        ('Menu rows', 'U_MENUS', [(1, '1'), (3, '3'), (0, 'none')], 0),
        ('Column width', 'U_COLW',
         [(i, f'{c} characters' if c else 'whole screen')
          for i, c in enumerate(COLWS)], 0),
        ('Line numbers', 'U_LNUM', OFFON, 0),
        ('Help line', 'U_HELPL', OFFON, 0),
        ('Smooth scrolling', 'U_SMOOTH',
         [(0, 'off'), (1, 'slow'), (2, 'medium'), (3, 'fast')], 0),
        ('Key repeat after', 'U_REPD',
         [(i, f'{ms} ms') for i, ms in enumerate(REPD_MS)], 0),
        ('Key repeat every', 'U_REPR',
         [(i, f'{ms} ms') for i, ms in enumerate(REPR_MS)], 0),
        ('Build as you type', 'U_AUTOB', OFFON, 0),
        ('Build after', 'U_BDLY',
         [(i, f'{ms / 1000:g} s') for i, ms in enumerate(BDLY_MS)], 0),
        ('Pair ( [ { "', 'U_PAIR', OFFON, 0),
        ('Indent new lines', 'U_INDENT', OFFON, 0),
        ('Show slide speed', 'U_SLSHOW', OFFON, 0),
    ]


REPD_MS = [250, 380, 500, 700]              # Key repeat: first after
REPR_MS = [25, 35, 45, 70, 100]             # then every
BDLY_MS = [500, 900, 1500, 3000]            # Build as you type: idle time


# Menus: three rows of six, row 0 without shift
MENUS = [
    [('Build', 'build'), ('Catalog', 'catalog'), ('Go def', 'gotodef'),
     ('Back', 'back'), ('Find', 'find'), ('Mode', 'togglemode')],
    [('Save', 'save'), ('Open', 'open'), ('Labels', 'labels'),
     ('Fwd', 'fwd'), ('Next', 'findnext'), ('Line', 'gotoline')],
    [('Run', 'run'), ('Settings', 'settings'), ('Snippets', 'snippets'),
     ('Cols', 'cols'), ('Replace', 'replace'), ('Help', 'help')],
]

DESCR = {
    'left': 'left', 'right': 'right', 'up': 'line up', 'down': 'line down',
    'pgup': 'page up', 'pgdn': 'page down', 'home': 'line start',
    'end': 'line end', 'wleft': 'word left', 'wright': 'word right',
    'top': 'file start', 'bottom': 'file end', 'bksp': 'delete back',
    'del': 'delete fwd', 'newline': 'new line', 'tab': 'tab',
    'navmode': 'NAV mode', 'editmode': 'EDIT mode', 'togglemode': 'mode',
    'nummode': 'abc/123', 'caps': 'CAPS lock', 'build': 'build (ASM)',
    'run': 'build+run', 'save': 'save', 'open': 'open file',
    'quit': 'quit', 'catalog': 'catalog', 'labels': 'labels',
    'gotodef': 'go to label', 'back': 'back', 'fwd': 'forward',
    'find': 'find', 'findnext': 'find next', 'gotoline': 'go to line',
    'gotoerr': 'go to error', 'cutline': 'cut line', 'copyline': 'copy line',
    'paste': 'paste', 'undo': 'undo', 'redo': 'redo',
    'fontup': 'bigger font', 'fontdn': 'smaller font', 'menus': 'menus 3/1/0',
    'cols': 'column width', 'linenum': 'line numbers',
    'autobuild': 'auto build', 'help': 'help', 'helpline': 'help line',
    'laquo': '\xab', 'raquo': '\xbb', 'dupline': 'duplicate line',
    'comment': 'comment line', 'replace': 'find+replace', 'uifont': 'menu size', 'heavy': 'heavier text',
    'findword': 'find name at cursor', 'snippets': 'snippets',
    'settings': 'settings',
}


def code(v):
    if v is None:
        return 0
    if len(v) == 1:
        return ord(v)
    return C[v]


def keymap(name, km):
    vals = [code(km.get(k)) for k in range(44)]
    return f'{name}:\n' + ''.join(
        f'        .byte {", ".join(str(v) for v in vals[i:i + 11])}\n'
        for i in range(0, 44, 11))


def help_lines():
    def show(v):
        if len(v) == 1:
            return v if v != ' ' else 'space'
        return DESCR[v]
    lines = ['Ed $VERSION$', '', 'NAV MODE (EXIT from EDIT)', '']
    pairs = []
    for k in sorted(KM_V0):
        pairs.append(f'{KEYNAMES[k]:>5} {show(KM_V0[k])}')
    for k in sorted(KM_V1):
        pairs.append(f'S {KEYNAMES[k]:>3} {show(KM_V1[k])}')
    lines += pairs
    lines += ['', 'EDIT MODE (ENTER or R/S from NAV)', '',
              'Letters on the keys as in alpha mode:',
              ' S+ 1/x Sqrt LOG LN XEQ = a b c d e f',
              ' STO RCL Rdn SIN COS TAN = g h i j k l',
              ' x<>y +/- EEX = m n o   7 8 9 / = p q r s',
              ' 4 5 6 * = t u v w      1 2 3 = x y z',
              ' 0 :   . , (comma)   R/S space   - _',
              ' + switches abc / 123 (digits, symbols).',
              ' SHIFT, SHIFT SHIFT: the characters of the',
              ' DB48X overlay; ( [ { " type their pair.',
              '', '123 layer:']
    row = []
    for k in sorted(KM_N0):
        v = KM_N0[k]
        if len(v) == 1 and v not in '0123456789':
            row.append(f'{KEYNAMES[k]} {v}')
    for i in range(0, len(row), 5):
        lines.append('  ' + '   '.join(row[i:i + 5]))
    lines += ['', 'SHIFT in EDIT:']
    for k in sorted(KM_E1):
        lines.append(f'  {KEYNAMES[k]:>5} {show(KM_E1[k])}')
    lines += ['', 'SHIFT SHIFT in EDIT:']
    row = [f'{KEYNAMES[k]} {show(KM_E2[k])}' for k in sorted(KM_E2)]
    for i in range(0, len(row), 3):
        lines.append('  ' + '   '.join(row[i:i + 3]))
    lines += ['', 'MENUS (F1-F6, SHIFT, SHIFT SHIFT):']
    for r, row in enumerate(MENUS):
        lines.append('  ' + ' | '.join(l for l, _ in row))
    return lines


def asm_string(s):
    out = ''
    for ch in s:
        if ch == '"' or ch == '\\':
            out += '\\' + ch
        elif 32 <= ord(ch) < 127:
            out += ch
        else:
            out += '\\%03o' % ord(ch)
    return out


DECN = 192                      # Room to unpack a text (U_DEC1, U_DEC2)


def bpe(texts, keep=lambda t: False):
    """Byte-pair packing: (packed texts, {code: (a, b)}). A byte unused
    in all the texts stands for a pair of bytes (each maybe a code too),
    the most frequent pair first. Texts for which keep() is true are left
    as they are (they read back the same: none of their bytes is a code)."""
    data = [t.encode('latin-1') for t in texts]
    used = set(b for t in data for b in t)
    free = [c for c in range(1, 256) if c not in used]
    pairs = {}
    for code in free:
        count = {}
        for t, raw in zip(data, texts):
            if keep(raw):
                continue
            for a, b in zip(t, t[1:]):
                count[(a, b)] = count.get((a, b), 0) + 1
        if not count:
            break
        (a, b), n = max(count.items(), key=lambda kv: kv[1])
        if n < 3:
            break
        pairs[code] = (a, b)
        pair = bytes([a, b])
        data = [t if keep(raw) else t.replace(pair, bytes([code]))
                for t, raw in zip(data, texts)]
    return data, pairs


def unpack(packed, pairs):
    out = bytearray()
    stack = list(reversed(packed))
    while stack:
        c = stack.pop()
        if c in pairs:
            stack += [pairs[c][1], pairs[c][0]]
        else:
            out.append(c)
    return bytes(out)


def bytes_str(b):
    """An .asciz operand for raw bytes"""
    return ''.join(chr(c) if 32 <= c < 127 and chr(c) not in '"\\' else
                   '\\%03o' % c for c in b)


def text_block(label, strings, per_line=1):
    s = f'{label}:\n'
    for t in strings:
        s += f'        .asciz "{asm_string(t)}"\n'
    return s


def main():
    fonts = make_fonts()
    consts = ['@ Generated by tools/gendata.py: do not edit', '']
    for n in COMMANDS:
        consts.append(f'        .equ C_{n.upper()}, {C[n]}')
    consts.append(f'        .equ C_FIRST, {0x80}')
    consts.append(f'        .equ C_COUNT, {len(COMMANDS)}')
    consts.append(f'        .equ NGLYPH, {NGLYPH}')
    consts.append(f'        .equ NFONTS, {len(fonts)}')
    consts.append(f'        .equ NSET, {len(settings(fonts))}')
    ents = catalog.entries()
    consts.append(f'        .equ CAT_N, {len(ents)}')
    with open(os.path.join(ROOT, 'src', 'consts.s'), 'w') as f:
        f.write('\n'.join(consts) + '\n')

    d = ['@ Generated by tools/gendata.py: do not edit', '',
         '@ Command jump table: CMD_TAB + 4 * (code - C_FIRST)',
         '        .align 2', 'CMD_TAB:']
    for n in COMMANDS:
        d.append(f'        .word cmd_{n}')
    d.append('@ 1 for the commands that repeat when the key is held')
    d.append('CMD_REP:')
    reps = [1 if n in REPEAT else 0 for n in COMMANDS]
    for i in range(0, len(reps), 16):
        d.append('        .byte ' + ', '.join(map(str, reps[i:i + 16])))

    # Fonts: header of 4 halfwords + offset of the glyphs
    d += ['', '@ Fonts: width, cell height, glyph rows, bytes a row (1 up to 8',
          '@ wide, else 2), then the glyphs: NGLYPH glyphs of "rows" rows,',
          '@ bit (width-1-x) is pixel x', '        .align 2', 'FONTS:']
    for i, (w, cell, rows, gl) in enumerate(fonts):
        d.append(f'        .hword {w}, {cell}, {rows}, {1 if w <= 8 else 2}')
        d.append(f'        .word FONT{i}')
    for i, (w, cell, rows, gl) in enumerate(fonts):
        d.append('        .align 1')
        d.append(f'FONT{i}:')
        for g in gl:
            d.append(('        .byte ' if w <= 8 else '        .hword ')
                     + ', '.join(str(v) for v in g))

    # Catalog and help screen: names as they are, the rest packed (bpe)
    helps = help_lines() + ['', '']
    texts = [t for _, syn, desc in ents for t in (syn, desc)] + helps
    packed, pairs = bpe(texts, keep=lambda t: '$' in t)
    for t, pk in zip(texts, packed):
        assert unpack(pk, pairs) == t.encode('latin-1'), t
        assert len(t) < DECN, ('too long to unpack', t)
    pk_cat, pk_help = packed[:2 * len(ents)], packed[2 * len(ents):]
    blob, offs = [], []
    pos = 0
    for k, (name, syn, desc) in enumerate(ents):
        offs.append((pos, catalog.category(name)))
        for b in (name.encode('latin-1'), pk_cat[2 * k], pk_cat[2 * k + 1]):
            blob.append(b)
            pos += len(b) + 1
    if pos > 65535:
        raise SystemExit('catalog too big')
    d += ['', '@ Catalog: CAT_N entries of (offset in CAT_STR, category, 0),',
          '@ sorted by name in lower case. At the offset: name, syntax and',
          '@ description, each with a zero; syntax and description packed',
          '@ (see BPE_TAB). Categories: 0 instruction, 1 directive, 2 rpl',
          '@ API, 3 note', '        .align 2', 'CAT_TAB:']
    for o, c in offs:
        d.append(f'        .hword {o}')
        d.append(f'        .byte {c}, 0')
    d.append('CAT_STR:')
    for b in blob:
        d.append(f'        .asciz "{bytes_str(b)}"')
    d += ['', '@ Packed texts: byte c stands for the two bytes BPE_TAB[2c],',
          '@ BPE_TAB[2c+1] (each maybe a pair again), or for itself if',
          '@ BPE_TAB[2c] is 0 (see unpack in ui.s)', 'BPE_TAB:']
    for c in range(0, 256, 8):
        d.append('        .byte ' + ', '.join(
            f'{pairs[k][0]}, {pairs[k][1]}' if k in pairs else '0, 0'
            for k in range(c, c + 8)))
    raw = sum(len(t) + 1 for t in texts)
    small = sum(len(b) + 1 for b in packed) + 512
    print(f'texts packed: {raw} -> {small} bytes ({len(pairs)} pairs)')
    d.append('HELP_TXT:')
    for b in pk_help:
        d.append(f'        .asciz "{bytes_str(b)}"')

    # Key maps
    d += ['', '@ Key maps: the command or character for each key code',
          '@ (0 = nothing). See tools/gendata.py for the layout.']
    for name, km in (('KM_L0', KM_L0), ('KM_N0', KM_N0), ('KM_E1', KM_E1),
                     ('KM_E2', KM_E2), ('KM_V0', KM_V0), ('KM_V1', KM_V1),
                     ('KM_V2', KM_V2)):
        d.append(keymap(name, km))
    d.append('@ Menus: command of F1..F6, rows without shift, SHIFT, SHIFT SHIFT')
    d.append('MENU_CMD:')
    for row in MENUS:
        d.append('        .byte ' + ', '.join(str(C[c]) for _, c in row))
    d.append('@ and their labels, 12 bytes each')
    d.append('MENU_LBL:')
    for row in MENUS:
        for lbl, _ in row:
            assert len(lbl) <= 11
            d.append(f'        .ascii "{lbl}"')
            d.append(f'        .space {12 - len(lbl)}')
    d.append('')
    d.append('@ Settings: field (halfword), number of values, hook, label; then')
    d.append('@ for each value: the value (byte) and its name. Field 0 ends them.')
    d.append('        .align 1')
    d.append('SET_TAB:')
    sets = settings(fonts)
    for i, (label, field, vals, hook) in enumerate(sets):
        if i:
            d.append('        .align 1')
        d.append(f'        .hword {field}')
        d.append(f'        .byte {len(vals)}, {hook}')
        d.append(f'        .asciz "{asm_string(label)}"')
        for v, name in vals:
            d.append(f'        .byte {v}')
            d.append(f'        .asciz "{asm_string(name)}"')
    d.append('        .align 1')
    d.append('        .hword 0')
    for lbl, tab in (('REPD_MS', REPD_MS), ('REPR_MS', REPR_MS),
                     ('BDLY_MS', BDLY_MS)):
        d.append(f'{lbl}: .hword {", ".join(map(str, tab))}')
    d.append('        .align 2')
    d.append('')
    d.append('@ Help screen: zero-terminated lines, an empty line twice at the end')
    d.append('        .align 2')
    with open(os.path.join(ROOT, 'src', 'data.s'), 'w') as f:
        f.write('\n'.join(d) + '\n')
    print(f'{len(fonts)} fonts, {len(ents)} catalog entries, '
          f'{pos} bytes of catalog text, {len(help_lines())} help lines')


if __name__ == '__main__':
    main()
