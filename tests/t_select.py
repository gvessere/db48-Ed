#!/usr/bin/env python3
"""Selection and the Edit menu (Edit: SHIFT F5, its ↑ F6 back): select,
copy, cut, paste (in place of a selection), delete, typing over it,
select line / word / all, upper / lower, indent / outdent, one undo for
each, EXIT drops it; the arrows ◀ ▶ (page up / down) speed up when
held in NAV, 8 and 2 (line up / down) keep an even pace."""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from emu import *                   # noqa: E402,F403

U_MARK, U_MSET, U_CLINE = 1764, 1772, 1776
S = K['SHIFT']
fails = []


def check(name, ok, info=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(info)))
    if not ok:
        fails.append(name)


TEXT = b'alpha beta\ngamma delta\n    eps zeta\nlast\n'


def fresh(text=TEXT):
    e = Ed(files={'a.txt': text}, stack=[b'a.txt'], free=2000000)
    e.start()
    e.run([S, K['F5']])                 # The Edit menu
    return e


def edit(e, row, key):
    """A key of the Edit menu: row 0 (F keys), 1 (SHIFT), 2 (SHIFT SHIFT)"""
    e.run([S] * row + [K['F%d' % key]])


# The Edit menu, and back; Find and Replace are in it
e = fresh()
check('SHIFT F5: the Edit menu', e.word(U_MSET) == 1)
e.run([K['F6']])
check('its F6 (↑): the menus back', e.word(U_MSET) == 0)
e.run([S, K['F5']])

# Find (Edit F5) and Replace (SHIFT F5) are in the Edit menu, Fwd next
# to Back in the main one
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
import gendata                      # noqa: E402
check('menus: Back, Fwd at F4, F5; Find, Replace, Comment in Edit',
      [c for _, c in gendata.MENUS[0][3:5]] == ['back', 'fwd']
      and gendata.MENUS[3][4][1] == 'find'
      and gendata.MENUS[4][4][1] == 'replace'
      and gendata.MENUS[5][4][1] == 'comment'
      and all(c not in ('find', 'replace', 'comment')
              for r in gendata.MENUS[:3] for _, c in r))

# Select, move, copy, paste at the cursor (not at a line's start)
edit(e, 0, 1)                           # Select
check('Select: started', e.word(U_MARK) == 1)
e.run([K['K6']] * 5)                    # NAV 6: right x5 -> "alpha"
edit(e, 0, 2)                           # Copy
check('Copy: the selection, then none', e.word(U_MARK) == 0
      and e.word(U_CLINE) == 0)
e.run([K['K2'], K['K6'], K['K6']])      # line 2, column 2... (NAV 2: down)
edit(e, 0, 4)                           # Paste
check('Paste: at the cursor', e.text().split('\n')[1].count('alpha') == 1
      and not e.text().split('\n')[1].startswith('alpha'), e.text())
edit(e, 2, 6)                           # Undo
check('undo the paste', e.text() == TEXT.decode(), e.text())

# Cut, then paste over a selection: one undo puts it back
e = fresh()
edit(e, 0, 1)
e.run([K['K6']] * 5)
edit(e, 0, 3)                           # Cut "alpha"
check('Cut: the selection gone', e.text().startswith(' beta'), e.text())
e.run([K['K2']])                        # line 2
edit(e, 1, 2)                           # Word: "gamma"
edit(e, 0, 4)                           # Paste over it
check('Paste over a selection: in its place',
      e.text().split('\n')[1] == 'alpha delta', e.text())
edit(e, 2, 6)                           # Undo: one step
check('one undo: the word back', e.text().split('\n')[1] == 'gamma delta',
      e.text())
e.run([K['MUL']])                       # Redo (× in NAV): one step
check('one redo: the paste again',
      e.text().split('\n')[1] == 'alpha delta', e.text())

# Typing over a selection, ← on a selection
e = fresh()
edit(e, 1, 2)                           # Word: alpha
e.run([K['ENTER']])                     # EDIT
e.type('x')
check('typing replaces the selection', e.text().startswith('x beta'), e.text())
e.run([S, S, K['LOG']])                 # SHIFT SHIFT yˣ: undo
check('one undo: alpha back', e.text() == TEXT.decode(), e.text())
e.run([K['EXIT']])                      # NAV
edit(e, 1, 2)
e.run([K['BSP']])
check('← deletes the selection', e.text().startswith(' beta'), e.text())

# Select line twice, Delete; select all, Delete
e = fresh()
edit(e, 1, 1)
edit(e, 1, 1)
check('Line, Line: two lines', e.word(U_MARK) == 1)
edit(e, 1, 4)
check('Delete: both lines gone', e.text() == '    eps zeta\nlast\n', e.text())
edit(e, 1, 3)                           # All
edit(e, 1, 4)
check('All, Delete: empty', e.text() == '', e.text())

# Upper / lower: the selection, else the name at the cursor
e = fresh()
edit(e, 2, 1)                           # Upper, no selection: the name
check('Upper: the name at the cursor', e.text().startswith('ALPHA beta'),
      e.text())
edit(e, 1, 3)
edit(e, 2, 1)
check('Upper: all', e.text() == TEXT.decode().upper(), e.text())
edit(e, 2, 2)
check('Lower: all (still selected)', e.text() == TEXT.decode().lower(),
      e.text())
edit(e, 2, 6)
check('one undo each', e.text() == TEXT.decode().upper(), e.text())

# Indent / outdent the selected lines (or the cursor's)
e = fresh()
edit(e, 1, 1)
edit(e, 1, 1)
edit(e, 2, 3)                           # Indent
check('Indent: 8 spaces on each line',
      e.text().startswith('        alpha beta\n        gamma delta\n    eps'),
      e.text())
edit(e, 2, 4)
edit(e, 2, 4)                           # Outdent twice: back, then no more
check('Outdent: back', e.text() == TEXT.decode(), e.text())
edit(e, 0, 1)                           # Select: no selection (it was
edit(e, 2, 4)                           # still on); the cursor's line: 3
check('Outdent the cursor line: its 4 spaces',
      e.text().split('\n')[2] == 'eps zeta', e.text())

# EXIT drops the selection (and stays)
e = fresh()
edit(e, 0, 1)
e.run([K['K6']] * 3)
e.run([K['EXIT']])
check('EXIT: no selection', e.word(U_MARK) == 0 and e.word(48) == 0)

# The selection drawn inverted
e = fresh()
before = e.image()
edit(e, 1, 1)                           # Line
after = e.image()
diff = sum(1 for y in range(240) for x in range(394)
           if before.getpixel((x, y)) != after.getpixel((x, y)))
check('the selection inverted on the screen', diff > 1000, diff)

# The Edit key (SHIFT F5) has its top right corner cut: a menu behind it
e = Ed(files={'a.txt': b'x\n'}, stack=[b'a.txt'])
e.start()
e.run([K['TAN'], S])                    # 3 rows, the SHIFT row black
px = e.image().load()
xr = 5 * 400 // 6 - 2                   # Edit's last column
top = 240 - 2 * e.word(1216)            # The SHIFT row: 2nd from the bottom
check('Edit: its corner cut, the key black below it',
      px[xr, top] == 255 and px[xr - 12, top] == 0 and px[xr, top + 10] == 0,
      top)
xl = 6 * 400 // 6 - 2                   # Line (F6): no cut
check('Line: no corner cut', px[xl, top] == 0)

# Held in NAV: ◀ ▶ (pages) speed up, 8 and 2 (lines) keep an even pace
big = b''.join(b'line %d\n' % i for i in range(6000))


def held(key, ms):
    e = Ed(files={'k.txt': big}, stack=[b'k.txt'])
    e.start()
    e.hold(key, ms)
    return big[:e.cursor()].count(b'\n')


r1, r4 = held(K['RIGHT'], 1000), held(K['RIGHT'], 4000)
check('held ▶ (page down) speeds up', r4 > 8 * r1, (r1, r4))
d1, d4 = held(K['K2'], 1000), held(K['K2'], 4000)
check('held 2 keeps its pace', d4 < 6 * d1 and d4 >= 3 * d1, (d1, d4))
e = Ed(files={'k.txt': big}, stack=[b'k.txt'])
e.start()
e.run([K['RIGHT']])
page = big[:e.cursor()].count(b'\n')
check('▶ is page down (a screenful of lines)', page > 4, page)

print('FAILED:', fails or 'none')
sys.exit(1 if fails else 0)
