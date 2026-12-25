#!/usr/bin/env python3
"""Generate the editor's data: src/consts.s (command codes, first in the
program) and src/data.s (fonts, catalog, key maps, menus, help text).

  python3 tools/gendata.py

Fonts: six bold bitmap fonts from the bitmap-fonts collection (tools/fonts/,
see SOURCE.md): Tamzen 5x9, Ctrld 10 and 13, Terminus 16, 20 and 24.
"""
import json
import zlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import catalog        # noqa: E402
import catdetail      # noqa: E402
import glyphsynth     # noqa: E402

# ---------------------------------------------------------------------------
# Characters in the fonts: ASCII 32..126, then EXTRA, then a box for
# everything else. The program maps the UTF-8 of EXTRA to 95 on
# (glyph_utf8, EXTRA_CP in data.s). « » × ÷ come from the fonts; the
# DB48X overlay's key symbols (√ ◀ ▶ ⚙ ←) are drawn by draw_symbol.
EXTRA = ['\xab', '\xbb', '\xd7', '\xf7', '\u221a', '\u25c0', '\u25b6', '\u2191',
         '\u2699', '\u2190',
         # What RPL shows besides: arrows, comparisons, Greek, signs (from
         # Terminus: Latin-1 in TerminusNNb.json, the others in
         # TerminusNNb-extra.json, see fonts/bdf_extra.py)
         '\u2192', '\u2193', '\u2194', '\u2264', '\u2265', '\u2260', '\u2248',
         '\u03c0', '\u03a3', '\u0394', '\u03a9', '\u03b1', '\u03b2', '\u03b8',
         '\u03bb', '\u03bc', '\u03c3', '\u221e', '\xb0', '\xb1', '\xb2',
         '\xb3', '\xb9', '\xb7', '\u2026', '\u2208', '\u2032',
         # In RPL programs too (DB48x's command names, numbers, units):
         # from Terminus, then drawn from it (glyphsynth.py)
         '\u03a0', '\u0393', '\u2212', '\u2229', '\u222a', '\u2033',
         '\u2039', '\u203a', '\u210f', '\xb5', '\xc5', '\u03a6',
         '\u03c1', '\u03bd', '\u03b4', '\xc0', '\xe9', '\u2640',
         '\u2642'] + \
    list(glyphsynth.CHARS)
# Characters drawn with another's glyph (gu_look: EXTRA_CP, EXTRA_GI)
ALIASES = {'\u2211': '\u03a3', '\u220f': '\u03a0', '\u22c5': '\xb7',
           '\u2a2f': '\xd7', '\u2206': '\u0394', '\u2126': '\u03a9',
           '\xa0': ' ', '\u2009': ' ', '\u2006': ' ', '\u2005': ' ',
           '\u2004': ' ', '\u205f': ' '}
KEYSYMS = '\u221a\u25c0\u25b6\u2191\u2699\u2190'   # drawn (draw_symbol)
CHARS = [chr(c) for c in range(32, 127)] + EXTRA
NGLYPH = len(CHARS) + 1          # + the box


def draw_symbol(ch, w, h, ref):
    """Rows of a key symbol for a w x h cell, in the band of the capital
    letters (ref = rows of 'X'): bit (w-1-x) is pixel x."""
    used = [r for r in range(h) if ref[r]]
    top, bot = min(used), max(used)          # capital letters' rows
    ch_h = bot - top + 1
    rows = [0] * h
    px = lambda x, y: (0 <= x < w - 1 and 0 <= y < h) and \
        rows.__setitem__(y, rows[y] | 1 << (w - 1 - x))
    mid = (top + bot) / 2
    if ch in '\u25c0\u25b6':                  # ◀ ▶: filled triangles,
        tw = w - 1                            # the cell's width, the
        hh = min(ch_h, 2 * tw - 1)            # capitals' height at most
        t0 = round(mid - (hh - 1) / 2)
        for k in range(hh):
            d = abs(k - (hh - 1) / 2)
            n = max(1, round(tw * (1 - d / ((hh + 1) / 2))))
            for i in range(n):
                px(i if ch == '\u25b6' else w - 2 - i, t0 + k)
    elif ch == '\u2190':                         # ←: shaft and head
        y0 = round(mid)
        for x in range(w - 1):
            px(x, y0)
        for k in range(1, max(2, min((w - 1) // 2, ch_h // 2) + 1)):
            px(k, y0 - k)
            px(k, y0 + k)
            px(k + 1, y0 - k)
            px(k + 1, y0 + k)
    elif ch == '\u2191':                         # ↑: shaft and head
        x0 = (w - 2) // 2
        for y in range(top, bot + 1):
            px(x0, y)
        for k in range(1, max(2, min((w - 1) // 2, ch_h // 2) + 1)):
            px(x0 - k, top + k)
            px(x0 + k, top + k)
            px(x0 - k, top + k + 1)
            px(x0 + k, top + k + 1)
    elif ch == '\u221a':                         # √: three strokes
        def line(x0, y0, x1, y1):
            n = max(abs(x1 - x0), abs(y1 - y0), 1)
            for i in range(n + 1):
                px(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n))
        xs = w - 2
        xm = max(1, xs // 3)
        line(0, round(mid), xm, bot)
        line(xm, bot, xs - 1, top)
        line(xs - 1, top, xs, top)
    elif ch == '\u2699':                         # ⚙: a ring with teeth
        cx, cy = (w - 2) / 2, mid
        r = min((w - 1) / 2 + 0.4, ch_h / 2)
        for y in range(h):
            for x in range(w - 1):
                dx, dy = x - cx, y - cy
                d = (dx * dx + dy * dy) ** 0.5
                tooth = r * 0.72 <= d <= r + 0.3 and (
                    abs(dx) < 0.75 or abs(dy) < 0.75 or
                    abs(abs(dx) - abs(dy)) < 0.75)
                if r * 0.35 <= d <= r * 0.75 or tooth:
                    px(x, y)
    return rows


def bdf_font(name):
    g = json.load(open(os.path.join(HERE, 'fonts', name + '.json')))
    xp = os.path.join(HERE, 'fonts', name + '-extra.json')
    extra = json.load(open(xp)) if os.path.exists(xp) else {}
    asc = max(x['BBh'] + x['BBoy'] for x in g if x)
    desc = -min(x['BBoy'] for x in g if x)
    w = max(x['DWIDTH'] for x in g if x)
    h = asc + desc

    def glyph(ch):
        o = ord(ch)
        i = o - 32 if o < 127 else o - 161 + 95
        gl = extra.get(str(o)) or (g[i] if 0 <= i < len(g) and o < 256
                                   else None)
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
    for name, gap in (('Terminus16b', 1), ('Terminus20b', 1),
                      ('Terminus24b', 1), ('Terminus28b', 1)):  # bold faces
        w, h, gf = bdf_font(name)
        gl = [draw_symbol(c, w, h, gf('X')) if c in KEYSYMS else
              glyphsynth.synth(c, w, h, gf) or gf(c) for c in CHARS]
        assert all(any(r) for c, r in zip(CHARS, gl) if c != ' '), \
            'a character without a glyph'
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
    'fontup', 'menus', 'cols', 'linenum', 'autobuild', 'help',
    'helpline', 'laquo', 'raquo', 'dupline', 'comment', 'replace', 'uifont', 'heavy',
    'findword', 'snippets', 'settings',
    'select', 'selline', 'selword', 'selall', 'delsel', 'upper', 'lower',
    'indent', 'outdent', 'editmenu', 'menuback',
]
C = {n: 0x80 + i for i, n in enumerate(COMMANDS)}
REPEAT = {'left', 'right', 'up', 'down', 'pgup', 'pgdn', 'wleft', 'wright',
          'bksp', 'del', 'undo', 'redo', 'selline', 'indent', 'outdent'}

# Key codes (DMCP)
# The keys as the DB48X overlay labels them (on the screen: y^x for yˣ,
# X<>Y for X⇆Y, ×10^n for ×10ⁿ: the fonts have no ˣ ⇆ ⁿ)
KEYNAMES = {1: '\u2699', 2: '1/x', 3: '\u221ax', 4: 'y^x', 5: 'MTH',
            6: "'()", 7: 'STO', 8: 'VAR', 9: 'STK', 10: 'SIN', 11: 'COS',
            12: 'TAN', 13: 'ENTER', 14: 'X<>Y', 15: '+/-', 16: '\xd710^n',
            17: '\u2190', 18: '\u25c0', 19: '7', 20: '8', 21: '9',
            22: '\xf7', 23: '\u25b6', 24: '4', 25: '5', 26: '6', 27: '\xd7',
            28: 'SHIFT', 29: '1', 30: '2', 31: '3', 32: '-', 33: 'EXIT',
            34: '0', 35: '.', 36: '=', 37: '+'}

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
         6: 'build', 7: 'save', 8: 'open', 9: 'run', 10: 'fontup',
         12: 'menus', 13: 'editmode', 14: 'copyline',
         15: 'cutline', 16: 'paste', 17: 'bksp', 18: 'pgup', 19: 'home',
         20: 'up', 21: 'end', 22: 'undo', 23: 'pgdn', 24: 'left',
         25: 'gotodef', 26: 'right', 27: 'redo', 29: 'wleft', 30: 'down',
         31: 'wright', 32: 'cols', 33: 'quit', 34: 'back', 35: 'fwd',
         36: 'editmode', 37: 'gotoerr'}
KM_V1 = {18: 'top', 23: 'bottom', 20: 'pgup', 30: 'pgdn', 19: 'top',
         31: 'bottom', 17: 'del', 13: 'newline', 22: 'linenum',
         27: 'autobuild', 32: 'helpline', 14: 'dupline', 16: 'comment',
         12: 'help', 24: 'wleft', 26: 'wright', 33: 'quit', 3: 'replace',
         1: 'snippets'}
KM_V2 = {12: 'help', 33: 'quit', 10: 'uifont', 11: 'heavy', 1: 'settings'}

# Settings (SHIFT SHIFT F2): (label, field, [(value, name)], hook). The
# field holds the value; hook 1 recomputes the menus' and bars' metrics, 2
# hides the busy icon.
# Their order is the list's. tools/build.py's defaults are in head.s.
OFFON = [(0, 'off'), (1, 'on')]
COLWS = [32, 40, 48, 64, 0, 16, 8]          # as COLWS in view.s


# Languages: 0 text, 1 ARM assembly, 2 C, 3 Rust, 4 RPL. The commands for
# some languages only (the others: all)
LANGS = ['text', 'ARM assembly', 'C (no helpers yet)', 'Rust (no helpers yet)',
         'RPL']
ARM_ONLY = {'catalog', 'labels', 'gotodef', 'snippets'}
BUILT = {'build', 'run', 'gotoerr'}          # assembly and RPL
CODE_ONLY = {'comment'}                      # not in text


def cmd_langs(n):
    """The languages a command works in, as bits (1 << language)"""
    if n in ARM_ONLY:
        return 1 << 1
    if n in BUILT:
        return 1 << 1 | 1 << 4
    if n in CODE_ONLY:
        return 0b11110
    return 0b11111


# DB48x's fonts, drawn with ->Grob when used (fw_render), smallest first:
# (its ->Grob size: settings::font_id + 1, name). Fonts NEDF on.
DBFONTS = [(1, 'DB48x help'), (10, 'Mono 17'), (9, 'Mono 18'),
           (12, 'Skr mono 18'), (8, 'Mono 20'), (2, 'DB48x reduced'),
           (7, 'Mono 22'), (11, 'Skr mono 24'), (6, 'Mono 25'),
           (5, 'Mono 28'), (13, 'Free42'), (3, 'DB48x stack'),
           (4, 'DB48x editor')]
# Without EdData.bin, the DB48x font that stands for each of Ed's
EDSUB = [0, 0, 4, 6]
# All fonts, smallest first (line height, then width; SIN and the
# settings lists): Ed's 8x16, 10x20, DB48x help (20), Mono 17 (21),
# Mono 18 (22), Mono 20 (24), Ed's 12x24, Mono 22 (27), reduced (27),
# Ed's 14x28, Skr mono 18, Skr mono 24, Mono 25, Free42 (31), Mono 28
# (34), stack (36), editor (54)
BYSIZE = [0, 1, 4, 5, 6, 8, 2, 10, 9, 3, 7, 11, 12, 14, 13, 15, 16]


def font_names(fonts):
    names = dict([(i, f'{w} x {cell}')
                  for i, (w, cell, _, _) in enumerate(fonts)]
                 + [(len(fonts) + k, n) for k, (_, n) in enumerate(DBFONTS)])
    assert sorted(BYSIZE) == sorted(names), 'BYSIZE: every font once'
    return [(i, names[i]) for i in BYSIZE]


def settings(fonts):
    return [
        ('Language', 'U_LANG', list(enumerate(LANGS)), 0),
        ('Text font', 'U_FONT', font_names(fonts), 0),
        ('List font', 'U_LISTF', font_names(fonts), 0),
        ('Status bar', 'U_BARF', [(0, '8 x 16'), (1, '10 x 20')], 1),
        ('Menu size', 'U_UISZ', [(0, 'large'), (1, 'medium')], 1),
        ('Heavier text', 'U_HEAVY', OFFON, 0),
        ('Menu rows', 'U_MENUS', [(1, '1'), (3, '3'), (0, 'none')], 0),
        ('Column width', 'U_COLW',
         [(i, f'{c} characters' if c else 'whole screen')
          for i, c in enumerate(COLWS)], 0),
        ('Line numbers', 'U_LNUM', OFFON, 0),
        ('Help line', 'U_HELPL', OFFON, 0),
        ('Smooth scrolling', 'U_SMOOTH',
         [(0, 'off'), (1, 'slow'), (2, 'medium'), (3, 'fast')], 0),
        ('Wrap long lines', 'U_WRAP', OFFON, 0),
        ('Key repeat after', 'U_REPD',
         [(i, f'{ms} ms') for i, ms in enumerate(REPD_MS)], 0),
        ('Key repeat every', 'U_REPR',
         [(i, f'{ms} ms') for i, ms in enumerate(REPR_MS)], 0),
        ('Build as you type', 'U_AUTOB', OFFON, 0),
        ('Build after', 'U_BDLY',
         [(i, f'{ms / 1000:g} s') for i, ms in enumerate(BDLY_MS)], 0),
        ('Pair ( [ { "', 'U_PAIR', OFFON, 0),
        ('Indent new lines', 'U_INDENT', OFFON, 0),
        ('Hide busy icon', 'U_NOBUSY', OFFON, 2),
        ('Show slide speed', 'U_SLSHOW', OFFON, 0),
    ]


REPD_MS = [250, 380, 500, 700]              # Key repeat: first after
REPR_MS = [25, 35, 45, 70, 100]             # then every
BDLY_MS = [500, 900, 1500, 3000]            # Build as you type: idle time


# Menus: three rows of six, row 0 without shift
MENUS = [
    [('Build', 'build'), ('Catalog', 'catalog'), ('Go def', 'gotodef'),
     ('Back', 'back'), ('Fwd', 'fwd'), ('Next', 'findnext')],
    [('Save', 'save'), ('Open', 'open'), ('Labels', 'labels'),
     ('Undo', 'undo'), ('Edit', 'editmenu'), ('Line', 'gotoline')],
    [('Run', 'run'), ('Settings', 'settings'), ('Snippets', 'snippets'),
     ('Redo', 'redo'), ('', None), ('Help', 'help')],
    # The Edit menu (Edit, SHIFT F5): its last key goes back
    [('Select', 'select'), ('Copy', 'copyline'), ('Cut', 'cutline'),
     ('Paste', 'paste'), ('Find', 'find'), ('\u2191', 'menuback')],
    [('Line', 'selline'), ('Word', 'selword'), ('All', 'selall'),
     ('Delete', 'delsel'), ('Replace', 'replace'), ('Dup', 'dupline')],
    [('Upper', 'upper'), ('Lower', 'lower'), ('Indent', 'indent'),
     ('Outdent', 'outdent'), ('Comment', 'comment'), ('Undo', 'undo')],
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
    'find': 'find', 'findnext': 'next (name at cursor)', 'gotoline': 'go to line',
    'gotoerr': 'go to error', 'cutline': 'cut sel/line',
    'copyline': 'copy sel/line',
    'paste': 'paste', 'undo': 'undo', 'redo': 'redo',
    'fontup': 'font: next, bold', 'menus': 'menus 3/1/0',
    'cols': 'column width', 'linenum': 'line numbers',
    'autobuild': 'auto build', 'help': 'help', 'helpline': 'help line',
    'laquo': '\xab', 'raquo': '\xbb', 'dupline': 'duplicate line',
    'comment': 'comment line', 'replace': 'find+replace', 'uifont': 'menu size', 'heavy': 'heavier text',
    'findword': 'find name at cursor', 'snippets': 'snippets',
    'settings': 'settings', 'select': 'select from here',
    'selline': 'select line', 'selword': 'select word',
    'selall': 'select all', 'delsel': 'delete selection',
    'upper': 'to upper case', 'lower': 'to lower case',
    'indent': 'indent', 'outdent': 'outdent', 'editmenu': 'Edit menu',
    'menuback': 'menus back',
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
    for k in sorted(KM_V2):
        pairs.append(f'SS {KEYNAMES[k]:>3} {show(KM_V2[k])}')
    lines += pairs
    lines += ['', 'EDIT MODE (ENTER or = from NAV)', '',
              'Letters on the keys as in alpha mode:',
              " \u2699 1/x \u221ax y^x MTH '() : a b c d e f",
              ' STO VAR STK SIN COS TAN : g h i j k l',
              ' X<>Y +/- \xd710^n : m n o   7 8 9 \xf7 : p q r s',
              ' 4 5 6 \xd7 : t u v w      1 2 3 : x y z',
              ' 0 :   . , (comma)   = space   - _',
              ' + switches 123 (digits, symbols) / abc;',
              ' held, capitals (as SHIFT held).',
              ' SHIFT, SHIFT SHIFT: the characters of the',
              ' DB48X overlay; ( [ { " type their pair.',
              ' Hold SHIFT: CAPS lock. Hold a letter: its',
              ' capital (with CAPS: its small letter).',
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
        if r == 3:
            lines += ['', 'EDIT MENU (Edit: SHIFT F5; \u2191 back):']
        lines.append('  ' + ' | '.join(l for l, _ in row))
    lines += ['', 'LANGUAGE (Settings, first row):',
              ' text, ARM assembly, C, Rust, RPL. Found',
              ' from x.s.txt, x.c.txt, x.rs.txt,',
              ' x.rpl.txt, or the text; kept for the text',
              ' being edited. Build, Run: assembly, RPL.',
              ' Catalog, Labels, Go def, Snippets:',
              ' assembly. Comment: @, // in C and Rust.',
              '', 'RPL PROGRAMS:',
              ' A variable holding a program opens as',
              ' its source; it is stored back compiled,',
              ' not if it has an error (Build shows it).',
              '', 'CATALOG AND SNIPPETS:',
              ' F5 F6 scroll the text under the list',
              ' (held, they repeat). In the catalog',
              ' F1-F4 show all, instructions, syntax',
              ' (directives and notes), the rpl API.']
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


def bpe(texts, keep=lambda t: False, learn=None):
    """Byte-pair packing: (packed texts, {code: (a, b)}). A byte unused
    in all the texts stands for a pair of bytes (each maybe a code too),
    the most frequent pair first. Texts for which keep() is true are left
    as they are (they read back the same: none of their bytes is a code).
    The pairs are counted in the first learn texts only (all by default),
    and used in all."""
    data = [t.encode('utf-8') for t in texts]
    used = set(b for t in data for b in t)
    free = [c for c in range(1, 256) if c not in used]
    pairs = {}
    learn = len(texts) if learn is None else learn
    for code in free:
        count = {}
        for t, raw in zip(data[:learn], texts[:learn]):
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


HDR = 8                             # EdData.bin's header: magic, CRC


def data_file(sections, magic=b'EdD1', resident=None):
    """EdData.bin: "EdD1", the CRC-32 of what follows it in the first part
    (Ed reads it into memory); the number of sections and 0 (halfwords);
    for each, its name (4 bytes), offset and length (words); then the
    sections, each on 4 bytes. The first `resident` sections (all by
    default) make the first part; Ed reads the others when it needs them
    (ReadFileAt), each checked with a CRC built into Ed. Ed checks the
    first part's CRC against its own (the file and Ed come from the same
    build). -> the file, {name: offset}, the first part's size"""
    table = 4 + 12 * len(sections)
    pos = HDR + table
    offsets, body, entries = {}, b'', b''
    for name, b in sections:
        pos += -pos % 4
        offsets[name] = pos
        entries += name.encode() + pos.to_bytes(4, 'little') + \
            len(b).to_bytes(4, 'little')
        pad = pos - HDR - table - len(body)
        body += b'\0' * pad + b
        pos += len(b)
    rest = len(sections).to_bytes(2, 'little') + b'\0\0' + entries + body
    resident = len(sections) if resident is None else resident
    end = (HDR + len(rest) if resident == len(sections) else
           offsets[sections[resident][0]])
    crc = zlib.crc32(rest[:end - HDR])
    return magic + crc.to_bytes(4, 'little') + rest, offsets, end


def arm_file(ents, pk_cat, parts, pk_det):
    """EdARM.bin, the assembly language's data, its texts packed with
    the pairs in Ed's code (BPE_TAB). First what Ed keeps in memory, read from the
    file's start: as EdData.bin ("EdA1", the CRC of the rest of this part),
    the sections CATT and CATS. CATT: an entry of 2 halfwords for each
    catalog entry, sorted by name in lower case: its offset in CATS; its
    category (top 2 bits: 0 instruction, 1 directive, 2 rpl API, 3 note)
    and where its block is (the rest, in words from DET). At the offset in
    CATS: name and syntax (packed), each with a zero: what the list's rows
    show. Then, from DET (a multiple of 4), what Ed reads one entry at a
    time (ReadFileAt): for each entry, the CRC-32 of what follows, then
    its one-line description and the paragraphs of its details, each
    packed with a zero, then an empty one, padded to 4 bytes.
    -> the file, the size of the first part, DET, the biggest block,
    {name: offset}"""
    blob, offs, pos = [], [], 0
    for k, (name, syn, desc) in enumerate(ents):
        offs.append((pos, catalog.category(name)))
        for b in (name.encode('utf-8'), pk_cat[2 * k]):
            blob.append(b)
            pos += len(b) + 1
    assert pos < 65536, 'catalog too big'
    det, starts, k = b'', [], 0
    for e, ps in enumerate(parts):
        starts.append(len(det))
        body = pk_cat[2 * e + 1] + b'\0' + b''.join(
            pk + b'\0' for pk in pk_det[k:k + len(ps)]) + b'\0'
        body += b'\0' * (-len(body) % 4)
        det += zlib.crc32(body).to_bytes(4, 'little') + body
        k += len(ps)
    assert len(det) // 4 < 1 << 14, 'EdARM.bin: details too big'
    ends = starts[1:] + [len(det)]
    big = max(e - s for s, e in zip(starts, ends))
    catt = b''.join(o.to_bytes(2, 'little') +
                    (c << 14 | st // 4).to_bytes(2, 'little')
                    for (o, c), st in zip(offs, starts))
    cats = b''.join(b + b'\0' for b in blob)
    first, offsets, _ = data_file([('CATT', catt), ('CATS', cats)], b'EdA1')
    base = len(first) + (-len(first) % 4)
    data = first + b'\0' * (base - len(first)) + det
    print(f'EdARM.bin: {len(first)} bytes kept in memory ({pos} of catalog '
          f'text), {len(det)} of details, read {big} at most at a time')
    return data, len(first), base, big, offsets


def main():
    fonts = make_fonts()
    consts = ['@ Generated by tools/gendata.py: do not edit', '']
    for n in COMMANDS:
        consts.append(f'        .equ C_{n.upper()}, {C[n]}')
    consts.append(f'        .equ C_FIRST, {0x80}')
    consts.append(f'        .equ C_COUNT, {len(COMMANDS)}')
    consts.append(f'        .equ NGLYPH, {NGLYPH}')
    consts.append(f'        .equ NEDF, {len(fonts)}')
    consts.append(f'        .equ NFONTS, {len(fonts) + len(DBFONTS)}')
    assert len(fonts) + len(DBFONTS) <= 20, 'U_FOFS, U_FDESC: 20 fonts'
    consts.append(f'        .equ NEXTRA, {len(EXTRA) + len(ALIASES)}')
    consts.append(f'        .equ NSET, {len(settings(fonts))}')
    ents = catalog.entries()
    consts.append(f'        .equ CAT_N, {len(ents)}')
    sections = []                   # EdData.bin: (name, bytes)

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
    d.append('@ The languages each command works in: bit 1 << U_LANG')
    d.append('CMD_LANG:')
    langs = [cmd_langs(n) for n in COMMANDS]
    for i in range(0, len(langs), 16):
        d.append('        .byte ' + ', '.join(map(str, langs[i:i + 16])))

    # Ed's fonts, in EdData.bin: where, size, CRC (fonts_sync)
    d += ['', "@ Ed's fonts, in EdData.bin: where, size, CRC",
          '        .align 2', 'FONTN:']
    for i in range(len(fonts)):
        d.append(f'        .word D_FNT{i}, D_FNT{i}N, D_FNT{i}C')
    d += ["@ DB48x's fonts: ->Grob size of each; the one standing for each",
          "@ of Ed's without EdData.bin (from NEDF)",
          'FW_ID: .byte ' + ', '.join(str(n) for n, _ in DBFONTS),
          'EDSUB: .byte ' + ', '.join(str(k) for k in EDSUB),
          '@ All fonts, smallest first (SIN)',
          'BYSIZE: .byte ' + ', '.join(str(k) for k in BYSIZE),
          '        .align 2']
    # Ed's fonts: width, cell height, glyph rows, bytes a row (the
    # glyphs: in EdData.bin)
    d += ['', "@ Ed's fonts: width, cell height, glyph rows, bytes a row (1 up",
          '@ to 8 wide, else 2); their glyphs in EdData.bin: NGLYPH glyphs',
          '@ of "rows" rows, bit (width-1-x) is pixel x', '        .align 2',
          'FONTS:']
    for i, (w, cell, rows, gl) in enumerate(fonts):
        d.append(f'        .hword {w}, {cell}, {rows}, {1 if w <= 8 else 2}')
    for i, (w, cell, rows, gl) in enumerate(fonts):
        b = bytearray()
        for g in gl:
            for v in g:
                b += bytes([v]) if w <= 8 else v.to_bytes(2, 'little')
        sections.append((f'FNT{i}', bytes(b)))

    # Catalog, its details and the help screen: names as they are, the
    # rest packed (bpe) with one set of pairs, in EdData.bin. The pairs
    # suit what is kept in memory (catalog and help); the details, read
    # one entry at a time, use them too.
    helps = help_lines() + ['', '']
    parts = [catdetail.details(n, syn, desc) for n, syn, desc in ents]
    syns = [syn for _, syn, _ in ents]          # (in memory: the pairs
    descs = [desc for _, _, desc in ents]       # are learnt from these)
    det_texts = [t for ps in parts for t in ps]
    texts = syns + helps + descs + det_texts
    ns, nh, nd = len(syns), len(helps), len(descs)
    packed, pairs = bpe(texts, keep=lambda t: '$' in t, learn=ns + nh)
    for t, pk in zip(texts, packed):
        assert unpack(pk, pairs) == t.encode('utf-8'), t
        assert len(t.encode()) < DECN, ('too long to unpack', t)
    pk_help = packed[ns:ns + nh]
    pk_cat = [x for k in range(ns)
              for x in (packed[k], packed[ns + nh + k])]  # syntax, desc
    pk_det = packed[ns + nh + nd:]
    nc = ns
    assert all(pk_det), 'an empty paragraph'    # (one ends an entry)
    # Packed texts: byte c stands for the two bytes BPE[2c], BPE[2c+1]
    # (each maybe a pair again), or for itself if BPE[2c] is 0 (see unpack
    # in ui.s)
    bpe_tab = b''.join(bytes(pairs[k]) if k in pairs else b'\0\0'
                       for k in range(256))
    d.append('@ The pairs packed texts use (unpack): 2 bytes for each byte')
    d.append('        .align 2')
    d.append('BPE_TAB:')
    for i in range(0, 512, 16):
        d.append('        .byte ' + ', '.join(map(str, bpe_tab[i:i + 16])))
    raw = sum(len(t) + 1 for t in texts[:nc + nh])
    small = sum(len(b) + 1 for b in packed[:nc + nh]) + 512
    print(f'texts packed: {raw} -> {small} bytes ({len(pairs)} pairs)')
    d.append('@ Characters drawn as glyphs 95 on (glyph_utf8)')
    d.append('        .align 1')
    cps = [ord(c) for c in EXTRA] + [ord(c) for c in ALIASES]
    gis = [95 + k for k in range(len(EXTRA))] + \
        [CHARS.index(t) for t in ALIASES.values()]
    assert max(gis) < 256
    d.append('EXTRA_CP: .hword ' + ', '.join(map(str, cps)))
    d.append('EXTRA_GI: .byte ' + ', '.join(map(str, gis)))
    d.append('        .align 1')
    help_txt = b''.join(b + b'\0' for b in pk_help)
    consts.append(f'        .equ HELP_N, {len(help_txt)}')
    d.append('@ The help screen, packed: zero-terminated lines, an empty')
    d.append('@ line twice at the end')
    d.append('HELP_TXT:')
    for i in range(0, len(help_txt), 16):
        d.append('        .byte ' + ', '.join(map(str, help_txt[i:i + 16])))
    d.append('        .align 1')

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
        d.append('        .byte ' + ', '.join(str(C[c] if c else 0)
                                                for _, c in row))
    d.append('@ and their labels, 12 bytes each')
    d.append('MENU_LBL:')
    for row in MENUS:
        for lbl, _ in row:
            b = lbl.encode()
            assert len(b) <= 11
            if b:
                d.append('        .byte ' + ', '.join(str(x) for x in b))
            d.append(f'        .space {12 - len(b)}')
    # Each menu key's keyboard shortcut (held, the menu shows it), in NAV
    # and in EDIT: the key with the same command (S: SHIFT first)
    for lbl, maps in (('MENU_SCN', ((KM_V0, ''), (KM_V1, 'S '),
                                    (KM_V2, 'SS '))),
                      ('MENU_SCE', ((KM_E1, 'S '), (KM_E2, 'SS ')))):
        d.append(f"@ {lbl}: each menu key's shortcut, 12 bytes each")
        d.append(f'{lbl}:')
        for row in MENUS:
            for _, c in row:
                sc = next((pre + KEYNAMES[k] for km, pre in maps
                           for k in sorted(km) if c and km[k] == c), '')
                b = sc.encode()
                assert len(b) <= 11, sc
                if b:
                    d.append('        .byte ' + ', '.join(str(x) for x in b))
                d.append(f'        .space {12 - len(b)}')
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
    # Only fonts: the header in memory, each font read when used
    order = ['FNT0', 'FNT1', 'FNT2', 'FNT3']
    sections.sort(key=lambda s: order.index(s[0]))
    data, offsets, dres = data_file(sections, resident=0)
    os.makedirs(os.path.join(ROOT, 'build'), exist_ok=True)   # (fresh checkout)
    with open(os.path.join(ROOT, 'build', 'EdData.bin'), 'wb') as f:
        f.write(data)
    for name, off in offsets.items():
        consts.append(f'        .equ D_{name.strip()}, {off}')
    assert len(data) < 65536, 'EdData.bin too big for movw #D_SIZE'
    consts.append(f'        .equ D_SIZE, {len(data)}')
    consts.append(f'        .equ D_RES, {dres}')
    consts.append(f'        .equ D_CRC, 0x{zlib.crc32(data[HDR:dres]):08x}')
    for name, b in sections:                # (read when needed: checked)
        if offsets[name] >= dres:
            n = name.strip()
            consts.append(f'        .equ D_{n}N, {len(b)}')
            consts.append(f'        .equ D_{n}C, 0x{zlib.crc32(b):08x}')
    xdata, xres, xdet, xbig, xoffs = arm_file(ents, pk_cat, parts, pk_det)
    with open(os.path.join(ROOT, 'build', 'EdARM.bin'), 'wb') as f:
        f.write(xdata)
    for name, off in xoffs.items():
        consts.append(f'        .equ X_{name.strip()}, {off}')
    assert xres < 65536, 'EdARM.bin: first part too big for movw #X_RES'
    consts.append(f'        .equ X_RES, {xres}')
    consts.append(f'        .equ X_DET, {xdet}')
    consts.append(f'        .equ X_BIG, {xbig}')
    consts.append(f'        .equ X_SIZE, {len(xdata)}')
    consts.append(f'        .equ X_CRC, 0x{zlib.crc32(xdata[HDR:xres]):08x}')
    with open(os.path.join(ROOT, 'src', 'consts.s'), 'w') as f:
        f.write('\n'.join(consts) + '\n')
    print(f'EdData.bin: {len(data)} bytes, {dres} kept in memory')
    print(f'EdARM.bin: {len(xdata)} bytes, {len(ents)} catalog entries; '
          f'{len(fonts)} fonts, {len(help_lines())} help lines')


if __name__ == '__main__':
    main()
