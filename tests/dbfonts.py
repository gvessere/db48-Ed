"""DB48x's fonts, read from its sources (DB48X: the db48x checkout), to
draw text as its ->Grob does, for the emulator (emu.py): its own fonts
(fonts/*.cc, sparse fonts) and DMCP's (sim/dmcp_fonts.c)."""
import os
import re

ROOT = os.environ.get('DB48X', '/home/claude/db48x')
# ->Grob sizes (settings::font_id + 1); the simulator has no Skr or Free42
# fonts: lib_mono_25x31 instead, as it does
IDS = {1: ('sparse', 'HelpFont'), 2: ('sparse', 'ReducedFont'),
       3: ('sparse', 'StackFont'), 4: ('sparse', 'EditorFont'),
       5: ('dmcp', 'lib_mono_17x28'), 6: ('dmcp', 'lib_mono_17x25'),
       7: ('dmcp', 'lib_mono_14x22'), 8: ('dmcp', 'lib_mono_12x20'),
       9: ('dmcp', 'lib_mono_11x18'), 10: ('dmcp', 'lib_mono_10x17'),
       11: ('dmcp', 'lib_mono_17x25'), 12: ('dmcp', 'lib_mono_17x25'),
       13: ('dmcp', 'lib_mono_17x25')}
_cache = {}


def _leb(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7f) << s
        s += 7
        if not c & 0x80:
            return r, i


def _sleb(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7f) << s
        s += 7
        if not c & 0x80:
            return r - (1 << s) if c & 0x40 else r, i


def _sparse(name):
    t = open(os.path.join(ROOT, 'fonts', name + '.cc')).read()
    t = t[t.index('{', t.index('_sparse_font_data[')):]
    b = bytes(int(x, 0) for x in re.findall(r'0x[0-9A-Fa-f]+|\b\d+\b',
                                             t[:t.index('}')]))
    i = 0
    _, i = _leb(b, i)
    _, i = _leb(b, i)
    height, i = _leb(b, i)
    g = {}
    while True:
        f, i = _leb(b, i)
        n, i = _leb(b, i)
        if not f and not n:
            break
        for cp in range(f, f + n):
            x, i = _sleb(b, i)
            y, i = _sleb(b, i)
            w, i = _leb(b, i)
            h, i = _leb(b, i)
            a, i = _leb(b, i)
            nb = (w * h + 7) // 8
            bits = int.from_bytes(b[i:i + nb], 'little')
            i += nb
            px = {(x + (w - 1 - k), y + j) for j in range(h) for k in range(w)
                  if bits >> (j * w + k) & 1}
            g[cp] = (a, px)
    return height, g


def _dmcp(name):
    t = open(os.path.join(ROOT, 'sim', 'dmcp_fonts.c')).read()
    m = re.search(r'line_font_t ' + name + r' = \{(.*?)\};', t, re.S)
    body = re.sub(r'/\*.*?\*/', '', m.group(1))
    kv = dict(re.findall(r'\.(\w+)\s*=\s*([^,]+)', body))
    data = [int(x, 0) for x in re.findall(r'0x[0-9a-fA-F]+|\d+', re.search(
        r'uint8_t ' + kv['data'].strip() + r'\[\] =\s*\{(.*?)\};', t, re.S).group(1))]
    offs = [int(x, 0) for x in re.findall(r'0x[0-9a-fA-F]+|\d+', re.search(
        r'uint16_t ' + kv['offs'].strip() + r'\[\] =\s*\{(.*?)\};', t, re.S).group(1))]
    first, cnt, h = int(kv['first_char']), int(kv['char_cnt']), int(kv['height'])
    g = {}
    for c in range(cnt):
        p = offs[c]
        cx, cy, cols, rows = data[p:p + 4]
        p += 4
        px = set()
        for r in range(rows):
            v = 0
            for k in range(0, cols, 8):
                v |= data[p] << k
                p += 1
            for k in range(cols):
                if v >> (cols - k - 1) & 1:
                    px.add((cx + k, cy + r))
        g[first + c] = (cx + cols, px)
    return h, g


def font(n):
    if n not in _cache:
        kind, name = IDS[n]
        _cache[n] = _sparse(name) if kind == 'sparse' else _dmcp(name)
    return _cache[n]


def grob_text(text, n):
    """->Grob then ->Str of a text in font n: "bitmap W H hex" (rows of
    bytes, the first pixel the high bit, 1 the background)"""
    h, g = font(n)
    lines = text.split('\n')
    rows = []
    width = 0
    for line in lines:
        x, px = 0, set()
        for ch in line:
            a, p = g.get(ord(ch), (0, set()))
            px |= {(x + dx, dy) for dx, dy in p}
            x += a
        width = max(width, x)
        rows.append(px)
    width = max(width, 1)
    n = width * h * len(lines)              # Bits packed, no padding:
    out = bytearray([0xFF] * ((n + 7) // 8))    # pixel (x, y) is bit
    for li, px in enumerate(rows):              # y * width + width - 1 - x,
        for x, y in px:                         # lowest bit first
            if 0 <= x < width and 0 <= y < h:
                i = (li * h + y) * width + width - 1 - x
                out[i // 8] &= ~(1 << (i % 8))
    if n % 8:                                   # (whole bytes: the bits
        out[-1] &= (1 << (n % 8)) - 1           # past the end 0)
    return (f'bitmap {width} {h * len(lines)} '.encode()
            + out.hex().upper().encode())
