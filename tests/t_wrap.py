#!/usr/bin/env python3
"""Wrapping long lines (Settings: Wrap long lines): a line longer than the
column goes on over the rows below; up and down move a row; the view
scrolls by rows, a line taller than the screen too; kept in EdData."""
import os
import re
import sys
sys.path.insert(0, os.path.dirname(__file__))
from emu import *                   # noqa: E402,F403

C = dict(re.findall(r'\.equ (\w+), (\w+)', open(os.path.join(
    os.path.dirname(__file__), '..', 'src', 'head.s')).read()))
W = {k: int(C[k], 0) for k in ('U_WRAP', 'U_TSEG', 'U_TSEGAT', 'U_TOP',
                               'L_CCH', 'L_ROWS', 'U_CX', 'U_CY', 'L_Y0',
                               'L_FH', 'U_TOPLN')}
SETTINGS = [K['SHIFT'], K['SHIFT'], K['SIGMA']]
WRAP_ROW = 11                       # (Settings: after Smooth scrolling)
DOWN, UP = K['K2'], K['K8']         # (NAV: a line, or wrapping a row)
fails = []


def check(name, ok, info=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(info)))
    if not ok:
        fails.append(name)


def fresh(src, wrap=True):
    e = Ed(files={'a.txt': src}, stack=[b'a.txt'])
    e.start()
    if wrap:
        e.run(SETTINGS + [K['DOWN']] * WRAP_ROW + [K['ENTER'], K['EXIT']])
    return e


LONG = ''.join(chr(ord('a') + k % 26) for k in range(100))
SRC = ('short\n' + LONG + '\nend\n').encode()

# Off by default: long lines cut as before, down goes a line
e = fresh(SRC, wrap=False)
check('off by default', e.word(W['U_WRAP']) == 0)
e.run([DOWN, DOWN])
check('off: down goes a line', e.cursor() == 6 + 101, e.cursor())

# On: down goes a row of the long line, at the same column
e = fresh(SRC)
cch = e.word(W['L_CCH'])
rows = -(-100 // cch)
check('on, from Settings', e.word(W['U_WRAP']) == 1, e.word(W['U_WRAP']))
e.run([K['ENTER'], K['RIGHT'], K['RIGHT'], K['EXIT']])  # column 2 (in EDIT)
e.run([DOWN])
check('down: the long line, its first row', e.cursor() == 6 + 2, e.cursor())
seen = []
for r in range(1, rows):
    e.run([DOWN])
    seen.append(e.cursor())
want = [min(6 + r * cch + 2, 6 + 100) for r in range(1, rows)]
check(f'down: each of its {rows} rows, same column', seen == want,
      (seen, want))
e.run([DOWN])
check('down: then the next line', e.cursor() == 6 + 101 + 2, e.cursor())
e.run([UP])
check('up: back on its last row', e.cursor() == want[-1], e.cursor())
e.run([UP] * (rows - 1))
check('up: its first row', e.cursor() == 6 + 2, e.cursor())
e.run([UP])
check('up: the line before', e.cursor() == 2, e.cursor())
e.save(os.path.join(os.path.dirname(__file__), 'out', 'wrap_rows.png'))

# Drawn: the long line's rows below each other, the cursor on its row
e.run([DOWN, DOWN])
y0, fh = e.word(W['L_Y0']), e.word(W['L_FH'])
check('the cursor drawn on the second screen row of the line',
      e.word(W['U_CY']) == y0 + 2 * fh, (e.word(W['U_CY']), y0, fh))

# A line taller than the screen: the view goes down a row at a time, the
# cursor always shown
HUGE = ''.join(chr(ord('a') + k % 26) for k in range(cch * 20))
e = fresh(('top\n' + HUGE + '\n').encode())
shown, tops = [], []
for k in range(21):
    e.run([DOWN])
    shown.append(e.word(W['U_CX']) >= 0)
    tops.append((e.word(W['U_TOP']), e.word(W['U_TSEG'])))
check('a line taller than the screen: the cursor always shown', all(shown),
      shown)
nrows = e.word(W['L_ROWS'])
check('... the view inside the line (its row at the top)',
      tops[-2] == (4, 20 - nrows), (tops[-2], nrows))
check('... line numbers: the top is line 2', e.word(W['U_TOPLN']) == 2,
      e.word(W['U_TOPLN']))
e.save(os.path.join(os.path.dirname(__file__), 'out', 'wrap_tall.png'))
e.run([UP] * 21)
check('... and back up to the top', e.cursor() == 0
      and e.word(W['U_TOP']) == 0, (e.cursor(), e.word(W['U_TOP'])))

# Typing at the end of a row goes on to the next
e = fresh(b'x\n')
e.run([K['ENTER']])                 # EDIT
e.type('y' * (cch + 3))
check('typing past the column: the cursor on the next row', e.word(W['U_CY'])
      == e.word(W['L_Y0']) + e.word(W['L_FH']), e.word(W['U_CY']))

# Kept: on at the next start
e = fresh(SRC)
e.run([K['EXIT']], idle_ms=2000)
e2 = Ed(files=e.files, rvars=e.rvars, stack=[b'a.txt'])
e2.start()
check('kept in EdData', e2.word(W['U_WRAP']) == 1, e2.word(W['U_WRAP']))

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
