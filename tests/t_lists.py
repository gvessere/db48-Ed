#!/usr/bin/env python3
"""Lists (help, catalog, snippets): held arrows repeat, SHIFT pages,
SHIFT SHIFT goes to the end; the snippets insert their text; Next (yˣ)
goes on with the text found, or finds the next use of the name at the
cursor."""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from emu import *                   # noqa: E402,F403
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
import snippets                     # noqa: E402
SNIPF = snippets.file_text().encode()

U_MODE, U_LN, U_LSEL, U_LKIND, U_LROWS, U_FINDW = 48, 248, 252, 260, 1236, 1240
fails = []


def check(name, ok, info=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(info)))
    if not ok:
        fails.append(name)


def fresh(src=b'x\n', snipf=SNIPF):
    files = {'a.s.txt': src}            # (assembly: a.s.txt)
    if snipf is not None:
        files['EdSnippets.txt'] = snipf
    e = Ed(files=files, stack=[b'a.s.txt'])
    e.start()
    return e


# Help: a held arrow repeats (380 ms, then every 45 ms), SHIFT pages
e = fresh()
e.run([K['SHIFT'], K['TAN']])
check('help opens', e.word(U_LKIND) == 2 and e.word(U_LN) > 50)
rows = e.word(U_LROWS)
e.hold(K['DOWN'], 1000)
sel = e.word(U_LSEL)
check('held down repeats', 10 <= sel <= 16, sel)
e.run([K['SHIFT'], K['DOWN']])
check('SHIFT down: a page', e.word(U_LSEL) == sel + rows - 1,
      (e.word(U_LSEL), sel, rows))
e.run([K['SHIFT'], K['SHIFT'], K['DOWN']])
check('SHIFT SHIFT down: the end', e.word(U_LSEL) == e.word(U_LN) - 1)
e.run([K['K9']])
check('9 in help: a page up', e.word(U_LSEL) == e.word(U_LN) - rows)
e.hold(K['UP'], 300)
check('a short hold: one step', e.word(U_LSEL) == e.word(U_LN) - rows - 1)
e.run([K['EXIT']])
check('back in the text', e.word(U_LKIND) == 2 and e.text() == 'x\n')

# Catalog: the same keys
e.run([K['SIGMA']])
e.hold(K['DOWN'], 700)
check('catalog: held down repeats', 5 <= e.word(U_LSEL) <= 10,
      e.word(U_LSEL))
e.run([K['EXIT']])

# Snippets: filter, ENTER inserts above the cursor's line, cursor on
# the mark
e = fresh(b'start:\n        bx lr\n')
e.run([K['K2']])
e.run([K['SHIFT'], K['SIGMA']])
check('snippets open', e.word(U_LKIND) == 4 and e.word(U_LN) > 40,
      e.word(U_LN))
e.run([K['K9'], K['K7'], K['TAN'], K['SHIFT'], K['DOT'], K['K7'],
       K['K5'], K['DIV'], K['RCL'], K['RDN']])      # rpl.pushi
check('snippets: filtered', e.word(U_LN) == 1, e.word(U_LN))
e.run([K['ENTER']])
PUSHINT = dict((n, t) for n, _, t in snippets.entries())['rpl.pushint']
want = 'start:\n' + PUSHINT.replace(snippets.CURSOR, '') + '        bx lr\n'
check('snippet inserted', e.text() == want, repr(e.text()))
check('cursor on the mark', e.text()[e.cursor():].startswith('r4 '),
      e.cursor())
e.run([K['DIV']])               # undo (NAV)
check('one undo takes it out', e.text() == 'start:\n        bx lr\n',
      repr(e.text()))

# Every snippet inserts as written
ents = snippets.entries()
bad = []
for i, (name, _, text) in enumerate(ents):
    e = fresh(b'')
    e.run([K['SHIFT'], K['SIGMA']] + [K['DOWN']] * i + [K['ENTER']])
    if e.text() != text.replace(snippets.CURSOR, ''):
        bad.append(name)
    elif snippets.CURSOR in text and e.cursor() != text.index(snippets.CURSOR):
        bad.append(name + ' (cursor)')
check(f'all {len(ents)} snippets insert as written', not bad, bad)

# A snippet too big to insert (over 15 KB): refused, said, nothing cut
huge = b'@@ huge  Too big\n@ big\n' + b'        nop\n' * 1500
e = fresh(b'x\n', huge)
e.run([K['SHIFT'], K['SIGMA'], K['ENTER']])
msg = bytes(e.mu.mem_read(e.r11() + 1056, 64)).split(b'\0')[0]
check('a 16 KB snippet: refused, nothing inserted', e.text() == 'x\n'
      and b'too big' in msg, (len(e.text()), msg))

# Every snippet says what it does in its first lines (the preview)
check('each snippet starts with a comment',
      all(t.startswith('@ ') for _, _, t in ents))

# The selected row scrolls when too wide; F5 F6 scroll the preview
U_MARQ, U_MARQAT, U_PVTOP = 1824, 1832, 1840
e = fresh(b'')
e.run([K['SHIFT'], K['SIGMA']])
e.type('fn.big') if False else None
names = [n for n, _, _ in ents]
i = names.index('fn.big')               # 14 + 44 characters: too wide
e.run([K['DOWN']] * i)
check('a wide row: scrolling set', e.word(U_MARQAT) != 0
      and e.word(U_MARQ) == 0)
row0 = bytes(e.shown)
e.run([], idle_ms=2500)
check('it scrolls after a pause', e.word(U_MARQ) > 3, e.word(U_MARQ))
check('the row is redrawn', bytes(e.shown) != row0)
e.run([], idle_ms=12000)
check('back to its start, at most', e.word(U_MARQ) <= 58 - 39)
e.run([K['UP']])
check('a narrow row: no scrolling', names[i - 1] != 'fn.big'
      and (len(names[i - 1]) and True)
      and (e.word(U_MARQAT) == 0 or 14 + len(ents[i - 1][1]) > 39))
e.run([K['DOWN']])
pv0 = bytes(e.shown)
e.run([K['F6']])
check('F6: the preview a line down', e.word(U_PVTOP) == 1
      and bytes(e.shown) != pv0)
e.run([K['F6']] * 40)
n = ents[i][2].count('\n')
check('F6: no further than its end', e.word(U_PVTOP) == max(0, n - 4),
      (e.word(U_PVTOP), n))
e.run([K['F5']] * 50)
check('F5: back to its top', e.word(U_PVTOP) == 0)
e.run([K['F6'], K['DOWN']])
check('another snippet: its preview from the top', e.word(U_PVTOP) == 0)

# A snippet's labels that the text already has get the next number, and
# their uses with them; what comes out assembles
import subprocess, tempfile                                  # noqa: E402
IDX = {n: i for i, (n, _, _) in enumerate(ents)}


def insert(e, name):
    e.run([K['SHIFT'], K['SIGMA']] + [K['DOWN']] * IDX[name] + [K['ENTER']])
    e.run([K['SHIFT'], K['DOWN']])      # (then the end of the text)


def assembles(text):
    with tempfile.TemporaryDirectory() as d:
        open(d + '/s', 'w').write('        .equ U_BASE, 0\nstart:\n' + text + '        bx lr\n')
        r = subprocess.run([os.environ.get('DB48ASM', 'db48asm'), d + '/s',
                            d + '/o'], capture_output=True, text=True)
        return r.returncode == 0, r.stderr


e = fresh(b'')
for name in ('loop', 'loop', 'loop', 'jump.table', 'jump.table', 'fn', 'fn'):
    insert(e, name)
t = e.text()
labels = [ln[:-1] for ln in t.split('\n') if ln.endswith(':')]
check('labels renamed: lp_next2, lp_next3...',
      labels[:6] == ['lp_next', 'lp_done', 'lp_next2', 'lp_done2',
                     'lp_next3', 'lp_done3'], labels)
check('labels renamed: jt_0 then jt_3, jt_4, jt_5', 'jt_tab2' in labels
      and labels.count('jt_3') == 1 and 'jt_5' in labels
      and '        .word jt_3, jt_4, jt_5  @ The cases (offsets)' in t, labels)
check('labels renamed: name2', labels[-2:] == ['name', 'name2'], labels)
check('uses renamed with them', 'b lp_next3' in t and 'bge lp_done2' in t
      and 'bhi jt_done2' in t)
check('no label twice', len(labels) == len(set(labels)), labels)
ok, err = assembles(t)
check('it all assembles', ok, err)
e = fresh(b'lp_next:\n        nop\n  lp_done:  @ (indented)\n')
e.run([K['SHIFT'], K['DOWN']])
insert(e, 'loop')
check('labels of the text itself count, indented too',
      'lp_next2:' in e.text() and 'lp_done2:' in e.text(), e.text())

# A file of one's own, with PC line ends; no file; no room in the gap
own = (b'@ mine\r\n@@ hi  Say hi\r\n  movs r0, #<>1\r\n'
       b'@@ bye  The end\r\n  bx lr\r\n')
e = fresh(b'', own)
e.run([K['SHIFT'], K['SIGMA']])
check('own file: two snippets', e.word(U_LN) == 2, e.word(U_LN))
e.run([K['DOWN'], K['ENTER']])
check('own file: the second, no CR', e.text() == '  bx lr\n', repr(e.text()))
e.run([K['SHIFT'], K['SIGMA'], K['ENTER']])
check('own file: the cursor on <>', e.text() == '  bx lr\n  movs r0, #1\n'
      and e.cursor() == len('  bx lr\n  movs r0, #'),
      (repr(e.text()), e.cursor()))
e = fresh(b'x\n', None)
e.run([K['SHIFT'], K['SIGMA']])
check('no file: a message, no list', e.word(U_LKIND) != 4
      and e.text() == 'x\n' and e.word(164) == 1)
e = fresh(b'x\n', b'@@ big  Too big\n' + b'nop\n' * 40000)
e.run([K['SHIFT'], K['SIGMA']])
check('a snippet bigger than the room: listed', e.word(U_LKIND) == 4
      and e.word(U_LN) == 1, (e.word(U_LKIND), e.word(U_LN)))
e.run([K['ENTER']])
check('a snippet bigger than the room: a message, nothing inserted',
      e.text() == 'x\n' and e.word(164) == 1, repr(e.text()[:20]))

# A big text leaves a small gap: the snippets go in the undo log's
# unused end when it is bigger
big = b''.join(b'        movs r%d, #%d\n' % (i % 8, i % 200) for i in range(9000))
for free in range(220000, 600000, 20000):
    e = Ed(files={'a.s.txt': big, 'EdSnippets.txt': SNIPF}, stack=[b'a.s.txt'],
           free=free)
    e.start()
    gap = e.word(36) - e.word(32)
    undo = e.word(1172) - e.word(120)
    if gap < len(SNIPF) < undo:
        break
check('big text: the gap too small, the undo log big enough',
      gap < len(SNIPF) < undo, (gap, undo, len(SNIPF)))
e.run([K['SHIFT'], K['SIGMA']])
check('big text: the snippets list', e.word(U_LKIND) == 4
      and e.word(U_LN) == len(snippets.SNIPPETS), e.word(U_LN))
e.run([K['ENTER']])
check('big text: a snippet inserted', e.text() != big.decode()
      and e.text().endswith(big.decode()[-100:]), len(e.text()))

# Read a piece at a time: a file bigger than all the spare room still
# lists every snippet, and each one is read alone
big = b'  nop\n' * 10000                         # (60 KB)
for free in range(136000, 200000, 2000):
    e = Ed(files={'a.s.txt': big, 'EdSnippets.txt': SNIPF},
           stack=[b'a.s.txt'], free=free)
    e.start()
    if e.word(276):                             # (no room for the text)
        continue
    gap = e.word(36) - e.word(32)
    undo = e.word(1172) - e.word(120)
    if 1000 < max(gap, undo) < len(SNIPF) // 4:
        break
check('the spare room a quarter of the file at most',
      1000 < max(gap, undo) < len(SNIPF) // 4, (gap, undo, len(SNIPF)))
e.run([K['SHIFT'], K['SIGMA']])
check('all the snippets listed', e.word(U_LKIND) == 4
      and e.word(U_LN) == len(snippets.SNIPPETS), e.word(U_LN))
n = e.reads.count(('EdSnippets.txt', 'ReadFileAt'))
check('read in pieces', n > 4, n)
e.run([K['ENTER']])
check('the first inserted', e.text() != big.decode()
      and e.text().endswith(big.decode()))

# Next (yˣ, F6): not on a found text, the next use of the name at the
# cursor, as a whole name, from the top after the end; then on with it
src = (b'start:\n  movs r4, #1\n  adds r40, r4, #2\n  @ r4x\n'
       b'  subs r4, r4, #1\n  bne start\n')
e = fresh(src)
e.run([K['K2']] + [K['K6']] * 8)    # on r4 of the movs
seen = []
for _ in range(4):
    e.run([K['POW']])
    seen.append(e.cursor())
want = [src.index(b'r4, #2'), src.index(b'r4, r4'),
        src.index(b'r4, #1\n  bne'), src.index(b'r4, #1')]
check('Next on a name: whole names, wrapping', seen == want, (seen, want))
check('the name becomes the text to find', e.word(U_FINDW) == 1)
e.run([K['F6']])
check('F6 is Next', e.cursor() == want[0], e.cursor())

# After Find, Next goes on with the text found, anywhere (r40, r4x too)
e = fresh(src)
e.run([K['SQRT'], LETTERS['r'], K['ADD'], NUMS['4'], K['ADD'], K['ENTER']])
seen = [e.cursor()]
for _ in range(3):
    e.run([K['POW']])
    seen.append(e.cursor())
want = [src.index(b'r4, #1'), src.index(b'r40'), src.index(b'r4, #2'),
        src.index(b'r4x')]
check('Next after Find: on with the text found', seen == want,
      (seen, want))
# Moved off it onto another name: Next looks for that name
e.run([K['K2'], K['K2'], K['K9']])  # the end of "  bne start"
e.run([K['POW']])
check('moved to another name: Next finds it', e.cursor() == 0
      and e.word(U_FINDW) == 1, e.cursor())

# Open (VAR in NAV): the file screen first, offering a new file; EXIT
# there shows Ed's Open list. Firmware without SelectNewFile: SelectFile.
U_NAME = 384


def name(e):
    return bytes(e.mu.mem_read(e.r11() + U_NAME, 64)).split(b'\0')[0]


e = Ed(files={'a.txt': b'x\n', 'b.txt': b'bee\n'}, stack=[b'a.txt'],
       free=2000000)
e.start()
e.run([K['VAR']])
check("Open: Ed's list first, not the file screen", e.word(U_LKIND) == 3
      and not e.pickcalls and e.word(U_LSEL) == 0, e.pickcalls)
e.run([K['EXIT']])
check('EXIT on the list: back in the same text', e.text() == 'x\n'
      and name(e) == b'a.txt' and not e.pickcalls)
e.picks = ['b.txt']
e.run([K['VAR'], K['ENTER']])           # its first entry: Files in DATA
check('Open: the file screen, b.txt opened', name(e) == b'b.txt'
      and e.text() == 'bee\n' and e.pickcalls[-1][0] == 'SelectNewFile'
      and e.pickcalls[-1][2:] == ('/data', '.txt'), (name(e), e.pickcalls))
e.picks = ['fresh']
e.run([K['VAR'], K['ENTER']])
check('Open: a new file named there', name(e) == b'fresh.txt'
      and e.text() == '', (name(e), e.text()))
e.picks = ['']
e.run([K['VAR'], K['ENTER']])
check('EXIT on the file screen: the Open list', e.word(U_LKIND) == 3)
e.run([K['EXIT']])
e = Ed(files={'a.txt': b'x\n'}, stack=[b'a.txt'], api=4)
e.start()
check('API 4: Ed stops, saying what it needs', e.word(276) != 0
      and b'native API 5' in bytes(e.mu.mem_read(e.r11() + 1056, 64)))

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
