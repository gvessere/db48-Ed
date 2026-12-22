#!/usr/bin/env python3
"""The catalog, in EdARM.bin: its first part (names, syntax, one-line
descriptions) read into memory with EdData.bin; an entry's details read
from the file when it is shown (ReadFileAt, native API 4), into the spare
room. Without them a last line says why. F5 F6 scroll; F1-F4 the kinds,
F3 the directives and the notes."""
import os
import re
import sys
sys.path.insert(0, os.path.dirname(__file__))
from emu import *                   # noqa: E402,F403
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
import catalog                      # noqa: E402
import catdetail                    # noqa: E402

U_LN, U_LSEL, U_LKIND, U_LCAT, U_MSGBUF = 248, 252, 260, 264, 1056
U_PVTOP, U_LANG, U_XDATA, U_XWHY, U_XENT = 1840, 1816, 1856, 1868, 1872
SETTINGS = [K['SHIFT'], K['SHIFT'], K['SIGMA']]
ENTS = catalog.entries()
NAMES = [n for n, _, _ in ENTS]
ARM = open(ARM_BIN, 'rb').read()
DATA = open(DATA_BIN, 'rb').read()
CONSTS = dict(re.findall(r'\.equ (\w+), (\w+)', open(os.path.join(
    os.path.dirname(__file__), '..', 'src', 'consts.s')).read()))
X_RES, X_DET = int(CONSTS['X_RES']), int(CONSTS['X_DET'])
WHY = {1: '(No details: no room to read them.)',
       2: '(No details: no EdARM.bin in DATA.)',
       3: '(No details: EdARM.bin is damaged or from another Ed.)'}
OUT = os.path.join(os.path.dirname(__file__), 'out')
os.makedirs(OUT, exist_ok=True)
fails = []


def check(name, ok, info=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(info)))
    if not ok:
        fails.append(name)


def ed(name=b'a.s.txt', api=5, **files):
    fs = {name.decode(): b'x\n'}
    fs.update(files)
    e = Ed(files=fs, stack=[name], api=api)
    e.start()
    return e


def message(e):
    return bytes(e.mu.mem_read(e.r11() + U_MSGBUF, 64)).split(b'\0')[0] \
        .decode('utf-8', 'replace')


def wrapped(text, n=398 // 12):                # (the lists in 12x24)
    """Lines of text as wrap_lines breaks it (n characters a line)"""
    lines, t = 0, text.encode()
    while t:
        brk = 0
        for i in range(min(n, len(t))):
            if t[i] == 32:
                brk = i
        if len(t) <= n:
            brk = len(t)
        elif brk == 0:
            brk = n
        lines += 1
        t = t[brk:]
        if t[:1] == b' ':
            t = t[1:]
    return lines


def lines(name, details=True, why=None):
    """The syntax, then the block: description and details (or why not)"""
    syn, desc = [(s, d) for n, s, d in ENTS if n == name][0]
    out = 1
    if details:
        out += wrapped(desc) + sum(wrapped(p) for p in
                                   catdetail.details(name, syn, desc))
    if why:
        out += wrapped(WHY[why])
    return out


def scroll_end(e):
    e.run([K['F6']] * 80)
    return e.word(U_PVTOP)


def at_ldr(e):
    e.run([K['SIGMA']] + [K['DOWN']] * NAMES.index('ldr'))


def at_arm(e):
    return e.reads.count(('EdARM.bin', 'ReadFileAt'))


# Memory: EdData.bin and EdARM.bin's first part hold what EdData.bin did
# (fonts, help, the catalog without details); the split costs a header
X_CATS = int(CONSTS['X_CATS'])
# (28000: with the glyphs of RPL's signs, about 6 KB in the 4 fonts)
check('EdData.bin: fonts and help only', len(DATA) < 28000, len(DATA))
check('in memory: the catalog, plus a header', X_CATS - 4 * len(ENTS) <= 40,
      X_CATS - 4 * len(ENTS))

# The catalog from EdARM.bin's first part; the details read when shown
e = ed()
check('EdARM.bin read (its first part)', e.word(U_XDATA) != 0
      and ('EdARM.bin', 'ReadFile') in e.reads)
check('no details read yet', at_arm(e) == 0)
at_ldr(e)
check('the catalog: all of it, ldr selected', e.word(U_LKIND) == 0
      and e.word(U_LN) == len(ENTS) and e.word(U_LSEL) == NAMES.index('ldr'))
e.save(OUT + '/c1_ldr.png')
n0 = at_arm(e)
check('details read for the entries shown', 1 <= n0 <= NAMES.index('ldr') + 1,
      n0)
pv0 = bytes(e.shown)
e.run([K['F6']])
check('F6: a line down', e.word(U_PVTOP) == 1 and bytes(e.shown) != pv0)
e.save(OUT + '/c2_ldr_down.png')
end = scroll_end(e)
check('F6: no further than the details\' end', end == lines('ldr') - 4,
      (end, lines('ldr')))
e.save(OUT + '/c3_ldr_end.png')
check('scrolling reads them once', at_arm(e) == n0, at_arm(e) - n0)
e.run([K['F5']] * 100)
check('F5: back to the top', e.word(U_PVTOP) == 0
      and bytes(e.shown) == pv0)
check('F5 F6 leave the kind alone', e.word(U_LCAT) == 0)
e.run([K['F6'], K['F6'], K['DOWN']])
check('another entry: from its top, its details read',
      e.word(U_PVTOP) == 0 and e.word(U_XENT) == NAMES.index('ldr') + 2)
e.hold(K['F6'], 1500)
check('F6 held repeats', e.word(U_PVTOP) >= 3, e.word(U_PVTOP))

# Every entry's details come back whole (their CRC, their line count)
e.run([K['SHIFT'], K['SHIFT'], K['UP']])
bad = []
for k, (n, s, d) in enumerate(ENTS):
    end = scroll_end(e)
    if end != max(0, lines(n) - 4) or e.word(U_XENT) != k + 1:
        bad.append((n, end, lines(n), e.word(U_XWHY)))
    e.run([K['DOWN']])
check('every entry: all of its details', not bad, bad[:5])

# F1-F4: the kinds; F3 the directives with the notes
e.run([K['F3']])
want = sum(1 for n, _, _ in ENTS if catalog.category(n) in (1, 3))
check('F3: directives and notes', e.word(U_LCAT) == 2
      and e.word(U_LN) == want, (e.word(U_LN), want))
e.run([K['F4']])
want = sum(1 for n, _, _ in ENTS if catalog.category(n) == 2)
check('F4: the rpl API', e.word(U_LCAT) == 3 and e.word(U_LN) == want)
e.run([K['F2']])
want = sum(1 for n, _, _ in ENTS if catalog.category(n) == 0)
check('F2: instructions', e.word(U_LN) == want)
e.run([K['F1']])
check('F1: all', e.word(U_LN) == len(ENTS))
e.run([K['EXIT']])


def basic(e, why, code):
    """No block: the syntax, then why"""
    at_ldr(e)
    e.save(OUT + f'/c4_why{code}.png')
    end = scroll_end(e)
    want = lines('ldr', False, code) - 4
    check(why + ': the syntax, then why', end == max(0, want)
          and e.word(U_XWHY) == code, (end, want, e.word(U_XWHY)))
    e.save(OUT + f'/c5_why{code}_end.png')
    e.run([K['EXIT']])
    check(why + ': still editing', e.word(U_LKIND) == 0 and e.text() == 'x\n')


# The details part damaged: no details, the catalog still there
blk = bytearray(ARM)
for k in range(X_DET, len(blk), 7):
    blk[k] ^= 0x55
basic(ed(**{'EdARM.bin': bytes(blk)}), 'details damaged', 3)
# The file gone after it was read: no details
e = ed()
del e.files['EdARM.bin']
basic(e, 'file gone', 2)


def nocat(e, why, msg):
    check(why + ': no catalog', e.word(U_XDATA) == 0, e.word(U_XDATA))
    check(why + ': said on the help line', msg in message(e), message(e))
    e.run([K['SIGMA']])
    check(why + ': the catalog is empty', e.word(U_LN) == 0, e.word(U_LN))
    e.run([K['EXIT']])
    check(why + ': still editing', e.text() == 'x\n')


nocat(ed(**{'EdARM.bin': None}), 'missing', 'No EdARM.bin in DATA')
first = bytearray(ARM)
first[X_RES // 2] ^= 0xFF
nocat(ed(**{'EdARM.bin': bytes(first)}), 'first part damaged',
      'EdARM.bin is damaged or from another Ed')
nocat(ed(**{'EdARM.bin': ARM + b'x'}), 'another size',
      'EdARM.bin is damaged or from another Ed')
e = ed(b'n.txt', **{'EdARM.bin': None})
check('a text without it: nothing said', 'EdARM' not in message(e),
      message(e))

# The help line: the syntax (in memory) and the description, read once
# for the instruction under the cursor, again only for another one
U_HDENT, U_DEC2 = 1876, 1552
ldr = NAMES.index('ldr')
mov = NAMES.index('mov')
desc = [d for n, s, d in ENTS if n == 'ldr'][0]
SRC3 = b'  ldr r0, [r1]\n  ldr r2, [r3]\n  mov r0, r1\n'


def dec(e):
    return bytes(e.mu.mem_read(e.r11() + U_DEC2, 192)).split(b'\0')[0]


e = Ed(files={'h.s.txt': SRC3}, stack=[b'h.s.txt'])
e.start()                                       # (line 1: ldr)
n = at_arm(e)
check('help line: ldr\'s description, read', n == 1
      and e.word(U_HDENT) == ldr + 1 and dec(e) == desc.encode(),
      (n, e.word(U_HDENT), dec(e)))
e.save(OUT + '/c6_helpline.png')
e.run([K['K2']])                                # (8 and 2: a line)
check('help line: another ldr, not read again', at_arm(e) == n,
      at_arm(e) - n)
e.run([K['K2']])
check('help line: mov, read', at_arm(e) == n + 1
      and e.word(U_HDENT) == mov + 1, (at_arm(e) - n, e.word(U_HDENT)))
del e.files['EdARM.bin']
e.run([K['K8']])
check('help line, the file gone: the syntax alone, no error',
      e.word(U_HDENT) == ldr + 1 and dec(e) == b''
      and e.text() == SRC3.decode(), (e.word(U_HDENT), dec(e)))
e.save(OUT + '/c7_helpline_nofile.png')

# An instruction's forms: the help line finds its entry (movlt: mov) and
# says what the condition means; the catalog's filter lists that entry
# when nothing starts with what was typed
U_LMCOND, U_TMP, U_LFLT = 1916, 736, 268
FORMS = [('movlt', 'mov', 'if signed <'), ('addseq', 'add', 'if equal'),
         ('bls', 'b', 'if unsigned <='), ('bleq', 'bl', 'if equal'),
         ('lsls', 'lsl', None), ('vcmp.f32', 'vcmp', None),
         ('mls', 'mls', None), ('itte', 'it', None), ('ldrbne', 'ldrb',
                                                       'if not equal')]
src = ''.join(f'  {w} r0\n' for w, _, _ in FORMS).encode()
e = Ed(files={'f.s.txt': src}, stack=[b'f.s.txt'])
e.start()
bad = []
for w, n, c in FORMS:
    got = e.word(U_HDENT) - 1
    tmp = bytes(e.mu.mem_read(e.r11() + U_TMP, 80)).split(b'\0')[0].decode()
    if NAMES[got] != n or (c and not tmp.startswith(c + ': ')) \
            or (not c and e.word(U_LMCOND)):
        bad.append((w, NAMES[got], e.word(U_LMCOND), tmp[:30]))
    e.run([K['K2']])
check('help line: each form, its entry and condition', not bad, bad)
e.run([K['K8']] * 9)
e.save(OUT + '/c8_movlt.png')


def filt(e, text):
    """Type text in the catalog's filter -> (rows, the first row's entry)"""
    e.run([K['SIGMA']])
    e.type(text)
    e.save(OUT + f'/c9_filter_{text.replace(".", "_")}.png')
    first = e.word(U_XENT) - 1 if e.word(U_LN) else None  # (its block)
    return e.word(U_LN), first


for w, n, c in FORMS:
    got, first = filt(ed(), w)
    check(f'filter {w}: {n} first', got >= 1 and first == NAMES.index(n),
          (got, first and NAMES[first]))
e = ed()
check('filter xyzzy: nothing', filt(e, 'xyzzy')[0] == 0)
e = ed()
e.run([K['SIGMA'], K['F4']])
e.type('movlt')
check('filter movlt in the rpl API: nothing', e.word(U_LN) == 0)

# A text: the catalog is read too; Settings -> assembly shows it
e = ed(b'n.txt')
check('text: catalog read too', e.word(U_LANG) == 0 and e.word(U_XDATA) != 0)
e.run(SETTINGS + [K['ENTER'], K['EXIT']])
check('Settings: assembly', e.word(U_LANG) == 1)
at_ldr(e)
check('and its catalog, in detail', scroll_end(e) == lines('ldr') - 4)

check('paragraphs under 190 bytes', all(
    len(p.encode()) < 190 for n, s, d in ENTS
    for p in catdetail.details(n, s, d)))

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
