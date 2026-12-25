#!/usr/bin/env python3
"""EdData.bin: the fonts past the first, the catalog and the help, read
from DATA at start and checked (CRC-32, from the same build), with Ed
going on without it"""
import os
import re
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu import *                   # noqa: E402,F403

U_FONT, L_FW, U_MSG, U_MSGBUF = 64, 188, 164, 1056
U_UNDOSZ = 1172
U_LN, U_LKIND = 248, 260
U_DATA, U_HEAVY = 1800, 1224
fails = []


def check(name, ok, info=''):
    print(('ok  ' if ok else 'FAIL'), name, '' if ok else info)
    if not ok:
        fails.append(name)


DATA = open(DATA_BIN, 'rb').read()
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))), 'tools'))
import catalog                      # noqa: E402
CAT_N = len(catalog.entries())
SRC = b'start:\n  movs r0, #1\n  bx lr\n'


class Files(dict):
    """DATA, counting the reads of EdData.bin; damaged for the first
    `bad` of them"""
    def __init__(self, data, bad=0):
        super().__init__({'a.txt': SRC, 'EdData.bin': data})
        self.reads, self.bad = 0, bad

    def __getitem__(self, k):
        v = super().__getitem__(k)
        if k == 'EdData.bin':
            self.reads += 1
            if self.reads <= self.bad:
                v = v[:20] + bytes([v[20] ^ 0x10]) + v[21:]  # (its header)
        return v


def ed(files, **kw):
    e = Ed(files=files, stack=[b'a.txt'], **kw)
    e.start()
    return e


def message(e):
    return bytes(e.mu.mem_read(e.r11() + U_MSGBUF, 64)).split(b'\0')[0]


def help_count(e):
    e.run([K['SHIFT'], K['TAN']])
    n = e.word(U_LN) if e.word(U_LKIND) == 2 else 0
    e.run([K['EXIT']])
    return n


# The file: its header, its sections on 4 bytes, the CRC of its first part
# (the header, in memory); only fonts, each read when used. (The pairs
# and the help are in Ed's code.)
CONSTS = dict(re.findall(r'\.equ (\w+), (\w+)', open(os.path.join(
    os.path.dirname(__file__), '..', 'src', 'consts.s')).read()))
D_RES = int(CONSTS['D_RES'])
check('EdData.bin: "EdD1", the CRC of its first part', DATA[:4] == b'EdD1'
      and int.from_bytes(DATA[4:8], 'little') == zlib.crc32(DATA[8:D_RES]))
n = int.from_bytes(DATA[8:10], 'little')
secs = [(DATA[12 + 12 * i:16 + 12 * i],
         int.from_bytes(DATA[16 + 12 * i:20 + 12 * i], 'little'),
         int.from_bytes(DATA[20 + 12 * i:24 + 12 * i], 'little'))
        for i in range(n)]
check("sections: Ed's 4 fonts only (the catalog: EdARM.bin), aligned",
      [s[0] for s in secs] == [b'FNT0', b'FNT1', b'FNT2', b'FNT3']
      and all(o % 4 == 0 and o + ln <= len(DATA) for _, o, ln in secs),
      secs)

# With it: the big fonts, the help, the catalog
f = Files(DATA)
e = ed(f)
first = lambda e: e.reads.count(('EdData.bin', 'ReadFile'))
check('loaded once (its first part)', e.word(U_DATA) != 0 and first(e) == 1,
      e.reads)
check('the default font: 14 wide', e.word(L_FW) == 14, e.word(L_FW))
check('no message', e.word(U_MSG) == 0, message(e))
hn = help_count(e)
check('the help', hn > 50, hn)
e.run([K['SIGMA']])
check('the catalog: all of it', e.word(U_LKIND) == 0 and e.word(U_LN) == CAT_N,
      (e.word(U_LKIND), e.word(U_LN)))
e.run([K['EXIT']])

# Moved with the scratch (a build collects garbage): the help still reads
e = ed(Files(DATA), gap=4000)
moves = e.moves
e.run([], idle_ms=2000)
check('a build moves things', e.moves > moves, e.moves)
check('the help after the move', help_count(e) == hn)
check('the font after the move', e.word(L_FW) == 14 and e.word(U_DATA) != 0)

# Damaged once: read again, fine
f = Files(DATA, bad=1)
e = ed(f)
check('damaged once: read again, used', first(e) == 2
      and e.word(U_DATA) != 0 and e.word(U_MSG) == 0, (e.reads, message(e)))

# Damaged twice: a message, Ed goes on with DB48x's fonts (drawn with
# ->Grob): Mono 22 for the text (14x28), DB48x's help font for the bars
U_FMASK, U_FOFS, U_FDESC = 1888, 1952, 2032
DBTEXT, DBBAR = 10, 4                   # (EDSUB: 3 -> Mono 22, 0, 1 -> help)
dbfonts = lambda e: e.word(U_FMASK) == (1 << DBTEXT) | (1 << DBBAR) \
    and e.word(U_FOFS + 4 * DBTEXT) and e.word(U_FOFS + 4 * DBBAR)
f = Files(DATA, bad=2)
e = ed(f)
check('damaged: a message', e.word(U_DATA) == 0
      and b'damaged' in message(e), message(e))
check("damaged: DB48x's fonts", dbfonts(e) and e.grobs > 0,
      (e.word(U_FMASK), e.grobs))
check('damaged: the help and the catalog still (not in it)',
      help_count(e) == hn)
e.run([K['ENTER']])
e.type('a')
check('damaged: still edits', e.text() == 'a' + SRC.decode(), e.text())

# From another Ed build: a good file, but not ours
other = bytearray(DATA)
other[D_RES - 1] ^= 1                           # (in its header)
other[4:8] = zlib.crc32(bytes(other[8:D_RES])).to_bytes(4, 'little')
e = ed(Files(bytes(other)))
check('another build: refused', e.word(U_DATA) == 0
      and b'another Ed' in message(e), message(e))

# Missing: a message, the same fallback
e = ed({'a.txt': SRC, 'EdData.bin': None})
check('missing: a message', e.word(U_DATA) == 0
      and b'No EdData.bin' in message(e), message(e))
check("missing: DB48x's fonts, the help still", dbfonts(e)
      and help_count(e) == hn, e.word(U_FMASK))
e.run([K['SIN']])
check("missing: SIN, DB48x's only (the next in size: Skr mono 18)",
      e.word(64) == 7 and e.word(U_FMASK) == 1 << 7 | 1 << DBBAR,
      (e.word(64), e.word(U_FMASK)))
e.run([K['SIGMA']])
check('missing: the catalog still', e.word(U_LKIND) == 0
      and e.word(U_LN) == CAT_N, e.word(U_LN))

# The fonts: those of the screen up, read or drawn as it comes up,
# into room set aside for the most Ed's fonts take on a screen (8x16,
# 10x20, 14x28) and 2 KB for DB48x's drawings; more taken from the room
# to type in if needed. The editor, by default: its text in 14x28, its
# menus in 10x20, its status line in 8x16
U_FRES, U_INLIST = 1884, 1932
F = {k: (int(CONSTS[f'D_FNT{k}N']) + 3) & ~3 for k in (0, 1, 2, 3)}
reads = lambda e: e.reads.count(('EdData.bin', 'ReadFileAt'))
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
check("fonts: the editor's, read", e.word(U_FMASK) == 0b1011
      and e.word(L_FW) == 14 and reads(e) == 3,
      (e.word(U_FMASK), e.word(L_FW), reads(e)))
check('fonts: room for a screen of them', e.word(U_FRES) ==
      F[0] + F[1] + F[3], e.word(U_FRES))

# SIN: every font from the smallest to the biggest (Ed's each then
# bold, DB48x's drawn as chosen), then the smallest again
seen = []
for k in range(22):
    e.run([K['SIN']])
    seen.append((e.word(64), e.word(U_HEAVY)))
want = ([(3, 1), (7, 0), (11, 0), (12, 0), (14, 0), (13, 0), (15, 0),
         (16, 0), (0, 0), (0, 1), (1, 0), (1, 1), (4, 0), (5, 0), (6, 0),
         (8, 0), (2, 0), (2, 1), (10, 0), (9, 0), (3, 0), (3, 1)])
check('SIN: every font, smallest to biggest', seen == want, seen)
check("SIN: DB48x's drawn with ->Grob, no message", e.grobs > 13
      and e.word(U_MSG) == 0, (e.grobs, message(e)))

# Each DB48x font: its glyphs where they should be (an A: ink in its
# middle rows), no wider than its cell
def glyph_rows(e, font, ch):
    w, cell, rows, bpr = struct.unpack('<4H', bytes(e.mu.mem_read(
        e.r11() + U_FDESC + 8 * font, 8)))
    off, scr = e.word(U_FOFS + 4 * font), e.word(16)
    g = ord(ch) - 32
    b = bytes(e.mu.mem_read(scr + off + g * rows * bpr, rows * bpr))
    return w, [int.from_bytes(b[y * bpr:(y + 1) * bpr], 'little')
               for y in range(rows)]
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
bad = []
for f in range(4, 17):
    while e.word(64) != f:
        e.run([K['SIN']])
    w, rows = glyph_rows(e, f, 'A')
    inked = [r for r in rows if r]
    if not 3 <= len(inked) < len(rows) or any(r >> w for r in rows):
        bad.append(f)
check("DB48x's fonts: an A in each, in its cell", not bad, bad)
check("DB48x's fonts: drawn without changing MaximumShowHeight (slow)",
      e.maxh_sets == 0 and e.maxh == 1280, (e.maxh_sets, e.maxh))
check("DB48x's fonts: MaximumShowHeight as it is: nothing said",
      b'MaximumShowHeight' not in message(e), message(e))

LINES = ''.join('line %d of the text\n' % i for i in range(300))
e = Ed(files={'a.txt': LINES.encode()}, stack=[b'a.txt'], free=120000)
e.start()                               # (little memory: a short gap)
for i in range(3):
    e.run([K['ENTER']]); e.type('ab%d' % i); e.run([K['EXIT']])
edited, usz = e.text(), e.word(U_UNDOSZ)
while e.word(64) != 16:
    e.run([K['SIN']])
check("DB48x's fonts: the biggest, room from the undo log",
      e.word(U_FOFS + 64) and e.word(U_UNDOSZ) < usz and
      e.word(U_MSG) == 0 and e.text() == edited,
      (e.word(U_FOFS + 64), usz, e.word(U_UNDOSZ), message(e)))
n = 0
while e.text() != LINES and n < 10:
    e.run([K['DIV']]); n += 1
check("DB48x's fonts: the edits before it still undone", e.text() == LINES,
      n)

e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.maxh = 200                            # (set low: raised for each call)
e.start()
while e.word(64) != 16:
    e.run([K['SIN']])
w, rows = glyph_rows(e, 16, 'A')
check("DB48x's fonts: MaximumShowHeight set low: raised, then set back",
      e.maxh_sets > 0 and e.maxh == 200 and
      3 <= len([r for r in rows if r]) < len(rows), (e.maxh_sets, e.maxh))
check("DB48x's fonts: MaximumShowHeight set low: said (slower)",
      b'MaximumShowHeight is low' in message(e), message(e))
w, rows = glyph_rows(e, 16, 'l')
cols = {x for r in rows for x in range(w) if r >> (w - 1 - x) & 1}
check("... centred (an l in DB48x's editor font)",
      abs((min(cols) + max(cols)) / 2 - (w - 1) / 2) <= 1, (w, cols))

# A list: its fonts only (12x24, the 8x16 title bar); another chosen there
# (14x28); the editor's back when the list goes, with no message
SETTINGS = [K['SHIFT'], K['SHIFT'], K['SIGMA']]
LIST_NEXT = [K['DOWN'], K['DOWN']] + [K['ENTER']] * 3   # (12x24, Mono
                                                        # 22, reduced)
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
e.run(SETTINGS)
check("a list: its fonts only", e.word(U_INLIST) == 1
      and e.word(U_FMASK) == 0b0101, (e.word(U_INLIST), e.word(U_FMASK)))
e.run(LIST_NEXT)                                # lists 14x28
check('list font 14x28: read at once, no message', e.word(U_MSG) == 0
      and e.word(1748) == 3 and e.word(U_FMASK) == 0b1001,
      (message(e), e.word(1748), e.word(U_FMASK)))
n = reads(e)
e.run([K['EXIT']])
check("the list gone: the editor's fonts back", e.word(U_INLIST) == 0
      and e.word(U_FMASK) == 0b1011 and e.word(L_FW) == 14
      and e.word(U_MSG) == 0, (e.word(U_FMASK), e.word(L_FW), message(e)))
check('... read again: two (the 8x16 kept in its place)', reads(e) == n + 2,
      reads(e) - n)
e.run([K['ENTER']])
e.type('a')
check('... and it edits', e.text() == 'a' + SRC.decode())

# A font in place is kept: the text to DB48x's help font, the 8x16 and
# 10x20 where they were, nothing read
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
n = reads(e)
e.run([K['SIN']] * 2)                           # 14x28 bold, then DB48x's
check('a font in place: not read again', e.word(64) == 7
      and e.word(U_FMASK) == 1 << 7 | 0b11 and reads(e) == n,
      (e.word(64), e.word(U_FMASK), reads(e) - n))

# A big font takes room from the room to type in: DB48x's editor font
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
room = e.word(U_FRES)
while e.word(64) != 16:                         # (the biggest)
    e.run([K['SIN']])
check("DB48x's editor font: the room grew, no message", e.word(64) == 16
      and e.word(U_FRES) > room and e.word(U_MSG) == 0
      and e.word(U_FOFS + 4 * 16) != 0, (e.word(64), e.word(U_FRES), room,
                                         message(e)))
e.run([K['ENTER']])
e.type('typed ')
check('... the text unchanged, it edits', e.text() == 'typed ' + SRC.decode(),
      e.text()[:40])

# The help: in Ed's code, nothing read for it (only the list's font,
# then the editor's back)
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
reads = lambda: e.reads.count(('EdData.bin', 'ReadFileAt'))
r0 = reads()
check('at start: the fonts only', r0 == 3, r0)
check('help: shown, nothing read for it (the fonts: as a list)',
      help_count(e) == hn and reads() == r0 + 3, (reads() - r0, hn))

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
