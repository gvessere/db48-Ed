#!/usr/bin/env python3
"""EdData.bin: the fonts past the first, the catalog and the help, read
from DATA at start and checked (CRC-32, from the same build), with Ed
going on without it"""
import os
import re
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu import *                   # noqa: E402,F403

U_FONT, L_FW, U_MSG, U_MSGBUF = 64, 188, 164, 1056
U_LN, U_LKIND = 248, 260
U_DATA = 1800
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
                v = v[:5000] + bytes([v[5000] ^ 0x10]) + v[5001:]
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
# (in memory: the pairs, the fonts); the help after it, read when shown
CONSTS = dict(re.findall(r'\.equ (\w+), (\w+)', open(os.path.join(
    os.path.dirname(__file__), '..', 'src', 'consts.s')).read()))
D_RES, D_HELP = int(CONSTS['D_RES']), int(CONSTS['D_HELP'])
check('EdData.bin: "EdD1", the CRC of its first part', DATA[:4] == b'EdD1'
      and int.from_bytes(DATA[4:8], 'little') == zlib.crc32(DATA[8:D_RES]))
n = int.from_bytes(DATA[8:10], 'little')
secs = [(DATA[12 + 12 * i:16 + 12 * i],
         int.from_bytes(DATA[16 + 12 * i:20 + 12 * i], 'little'),
         int.from_bytes(DATA[20 + 12 * i:24 + 12 * i], 'little'))
        for i in range(n)]
check('sections: BPE, FNT1-3, HELP (the catalog: EdARM.bin), aligned',
      [s[0] for s in secs] == [b'BPE ', b'FNT1', b'FNT2', b'FNT3', b'HELP']
      and all(o % 4 == 0 and o + ln <= len(DATA) for _, o, ln in secs),
      secs)

# With it: the big fonts, the help, the catalog
f = Files(DATA)
e = ed(f)
check('loaded once', e.word(U_DATA) != 0 and f.reads == 1, f.reads)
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
check('damaged once: read again, used', f.reads == 2
      and e.word(U_DATA) != 0 and e.word(U_MSG) == 0, (f.reads, message(e)))

# Damaged twice: a message, Ed goes on with the 8x16 font
f = Files(DATA, bad=2)
e = ed(f)
check('damaged: a message', e.word(U_DATA) == 0
      and b'damaged' in message(e), message(e))
check('damaged: the 8x16 font', e.word(L_FW) == 8, e.word(L_FW))
check('damaged: no help, no catalog', help_count(e) == 0)
e.run([K['ENTER']])
e.type('a')
check('damaged: still edits', e.text() == 'a' + SRC.decode(), e.text())

# From another Ed build: a good file, but not ours
other = bytearray(DATA)
other[5000] ^= 1
other[4:8] = zlib.crc32(bytes(other[8:D_RES])).to_bytes(4, 'little')
e = ed(Files(bytes(other)))
check('another build: refused', e.word(U_DATA) == 0
      and b'another Ed' in message(e), message(e))

# Missing: a message, the same fallback
e = ed({'a.txt': SRC, 'EdData.bin': None})
check('missing: a message', e.word(U_DATA) == 0
      and b'No EdData.bin' in message(e), message(e))
check('missing: the 8x16 font, no help', e.word(L_FW) == 8
      and help_count(e) == 0)
e.run([K['SIGMA']])
check('missing: no catalog', e.word(U_LKIND) != 0 or e.word(U_LN) == 0, e.word(U_LN))

# The help: read from the file when it opens, not before; damaged, none
e = Ed(files={'a.txt': SRC}, stack=[b'a.txt'])
e.start()
reads = lambda: e.reads.count(('EdData.bin', 'ReadFileAt'))
check('help: not read at start', reads() == 0)
check('help: read when shown', help_count(e) == hn and reads() == 1,
      (reads(), hn))
bad = bytearray(DATA)
bad[D_HELP + 100] ^= 0xFF
e = Ed(files={'a.txt': SRC, 'EdData.bin': bytes(bad)}, stack=[b'a.txt'])
e.start()
check('help damaged: the rest is fine', e.word(U_DATA) != 0
      and e.word(L_FW) == 14)
check('help damaged: none, said', help_count(e) == 0
      and b'No help' in message(e), message(e))

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
