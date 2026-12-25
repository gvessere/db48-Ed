#!/usr/bin/env python3
"""Settings (SHIFT SHIFT ⚙, SHIFT SHIFT F2): values change in place,
take effect, and come back from EdData; smooth scrolling slides the
text in pixel steps, and jumps when keys are waiting."""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from emu import *                   # noqa: E402,F403

U_MODE, U_FONT, U_MENUS, U_UISZ, U_UIH = 48, 64, 68, 1220, 1188
U_HEAVY = 1224
U_LISTF, U_MENUH = 1748, 1216
U_LN, U_LSEL, U_LKIND = 248, 252, 260
U_SMOOTH, U_REPD, U_REPR, U_BDLY, U_PAIR, U_INDENT = \
    1252, 1256, 1260, 1264, 1268, 1272
U_DTOPLN = 1284
SETTINGS = [K['SHIFT'], K['SHIFT'], K['SIGMA']]
# Rows of the Settings list
LANG, FONT, LISTF, BARF, UISZ, HEAVY, MENUS, COLW, LNUM, HELPL, SMOOTH, \
    WRAP, REPD, REPR, AUTOB, BDLY, PAIR, INDENT, NOBUSY, SLSHOW = range(20)
U_BARF, U_TOPH, L_Y0 = 1920, 1928, 196
fails = []


def check(name, ok, info=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(info)))
    if not ok:
        fails.append(name)


def fresh(src=b'x\n', **kw):
    e = Ed(files={'a.txt': src}, stack=[b'a.txt'], **kw)
    e.start()
    return e


def setting(e, row, keys):
    """Open Settings, go to a row, press keys there, leave"""
    e.run(SETTINGS + [K['DOWN']] * row + keys + [K['EXIT']])


# Defaults, and the list
e = fresh()
check('defaults', [e.word(a) for a in (U_SMOOTH, U_REPD, U_REPR, U_BDLY,
                                         U_PAIR, U_INDENT)]
      == [2, 1, 2, 1, 1, 1])
e.run(SETTINGS)
check('settings open', e.word(U_LKIND) == 5 and e.word(U_LN) == 20,
      (e.word(U_LKIND), e.word(U_LN)))
e.run([K['DOWN']])                  # (the first row: Language)
font = e.word(U_FONT)
check('default font: the biggest', font == 3 and e.word(U_HEAVY) == 0)
e.run([K['ENTER']])
check("ENTER: the next in size (DB48x's Skr mono 18)", e.word(U_FONT) == 7,
      e.word(U_FONT))
e.run([K['K4'], K['K4']])
check('4: back (DB48x reduced, before 14 x 28)', e.word(U_FONT) == 9,
      e.word(U_FONT))
e.run([K['K6']])
check('6: next', e.word(U_FONT) == font)
e.run([K['DOWN']])
check('list font: 12 x 24 by default, used by the list',
      e.word(U_LISTF) == 2 and e.word(U_UIH) == 26, e.word(U_UIH))
e.run([K['K4']] * 6)                # (Mono 20, 18, 17, help, 10 x 20)
check('list font: 8 x 16 at once', e.word(U_LISTF) == 0 and e.word(U_UIH) == 18,
      e.word(U_UIH))
e.run([K['K6']] * 6)
e.run([K['DOWN'], K['ENTER']])
check('status bar: 10 x 20, the list\'s title too', e.word(U_BARF) == 1
      and e.word(U_TOPH) == 22, (e.word(U_BARF), e.word(U_TOPH)))
e.run([K['ENTER']])
check('status bar: back to 8 x 16', e.word(U_TOPH) == 18)
e.run([K['DOWN'], K['ADD']])
check('menu and bar size: medium, menus changed',
      e.word(U_UISZ) == 1 and e.word(U_MENUH) < 22, e.word(U_MENUH))
e.run([K['DOWN'], K['DOWN']])
menus = []
for _ in range(3):
    e.run([K['ENTER']])
    menus.append(e.word(U_MENUS))
check('menu rows: 3, none, 1', menus == [3, 0, 1], menus)
e.run([K['EXIT']])
check('EXIT: back in the text', e.text() == 'x\n' and e.word(U_LKIND) == 5)
check('EXIT: the bars in their own font again', e.word(U_UIH) == 18,
      e.word(U_UIH))
setting(e, BARF, [K['ENTER']])
check('status bar 10 x 20: the text below it', e.word(U_TOPH) == 22
      and e.word(L_Y0) == 23, (e.word(U_TOPH), e.word(L_Y0)))
e.run([K['EXIT']], idle_ms=2000)
e2 = Ed(files=e.files, rvars=e.rvars, stack=[b'a.txt'])
e2.start()
check('status bar: kept in EdData', e2.word(U_BARF) == 1
      and e2.word(U_TOPH) == 22)

# Pairing and indenting off
e = fresh(b'')
setting(e, PAIR, [K['ENTER']])
e.run([K['ENTER']])                 # EDIT
e.run([K['SHIFT'], K['XEQ']])       # (
check('pairing off: ( alone', e.text() == '(', repr(e.text()))
e = fresh(b'        nop\n')
setting(e, INDENT, [K['ENTER']])
e.run([K['K9'], K['ENTER'], K['ENTER']])  # NAV line end, EDIT, newline
check('indenting off: column 0', e.text() == '        nop\n\n', repr(e.text()))
e = fresh(b'        nop\n')
e.run([K['K9'], K['ENTER'], K['ENTER']])
check('indenting on (default)', e.text() == '        nop\n        \n',
      repr(e.text()))

# Key repeat: after 700 ms, a 500 ms hold is one step; after 250 ms, more
src = b''.join(b'line %d\n' % i for i in range(100))
e = fresh(src)
setting(e, REPD, [K['K6'], K['K6']])
check('repeat after: 700 ms', e.word(U_REPD) == 3)
e.hold(K['K2'], 500)
one = e.cursor()
e = fresh(src)
setting(e, REPD, [K['K4']])
e.hold(K['K2'], 500)
check('held 0.5 s: repeats after 250 ms, not after 700',
      one == src.index(b'line 1') and e.cursor() > src.index(b'line 3'),
      (one, e.cursor()))

# EdData keeps them
e = fresh()
setting(e, SMOOTH, [K['K4']])                   # slow
setting(e, REPR, [K['K6'], K['K6']])            # 100 ms
setting(e, BDLY, [K['ENTER'], K['ENTER']])      # 3 s
setting(e, PAIR, [K['ENTER']])                  # off
e.run([K['EXIT']], idle_ms=2000)
st = e.state()
e2 = Ed(files=e.files, rvars=e.rvars, stack=[b''])
e2.start()
check('EdData brings them back',
      [e2.word(a) for a in (U_SMOOTH, U_REPR, U_BDLY, U_PAIR, U_INDENT)]
      == [1, 4, 3, 0, 1], (st, [e2.word(a) for a in (U_SMOOTH, U_REPR,
                                                      U_BDLY, U_PAIR)]))
# Started with no name, on an empty stack: EdData's file again, and
# leaving evaluates nothing that fails (EdData read and dropped once),
# and leaves only the quit flag (0) for Ed's loop
e4 = Ed(files=e.files, rvars=e.rvars, stack=[])
e4.start()
e4.run([K['EXIT']], idle_ms=2000)
check('no name, empty stack: no RPL error, only the quit flag left',
      not e4.rpl_errors and e4.rpl == [0], (e4.rpl_errors, e4.rpl))
old = st.rsplit('\n', 2)[0] + '\n' if st else None
e3 = Ed(files=e.files, rvars=dict(e.rvars, EdData=ed_data(old)),
        stack=[b''])
e3.start()
check('an older state text: the defaults',
      [e3.word(a) for a in (U_SMOOTH, U_REPR, U_PAIR)] == [2, 2, 1])

# Smooth scrolling: a column's move slides in pixel steps; the screen it
# ends on is the one drawn without sliding
src = b''.join(b'        movs r0, #%d\n' % i for i in range(300))


def steps(e, keys):
    """Each key alone (keys typed fast stop a slide)"""
    for k in keys:
        e.run([k])


def screen_without_slide(keys, font_keys=()):
    e = fresh(src)
    if font_keys:
        setting(e, FONT, list(font_keys))
    setting(e, SMOOTH, [K['K4'], K['K4']])          # off
    steps(e, keys)
    return pixels(e.shown)


def pixels(frame):
    """The pixels of each line (not the 2 bytes before them)"""
    return b''.join(frame[52 * y + 2:52 * y + 52] for y in range(240))


def text_rows(frame, y0, y1):
    return [frame[52 * y + 2:52 * y + 52] for y in range(y0, y1)]


for name, keys, fk in (('a line down past the end', [K['K2']] * 32, ()),
                       ('page down, page up', [K['K2']] * 32 + [K['SHIFT'], K['K8']], ()),
                       ('the biggest font', [K['K2']] * 12, ())):
    e = fresh(src)
    if fk:
        setting(e, FONT, list(fk))
    steps(e, keys[:-1])
    e.kept = []
    e.lines_written = 0
    e.run([keys[-1]])
    passes = len(e.kept)
    check(f'{name}: slides ({passes} frames)', passes >= 6, passes)
    y0, rows, fh = e.word(196), e.word(200), e.word(192)
    if passes >= 3:
        mid = e.kept[passes // 2]
        check(f'{name}: a frame in between', text_rows(mid, y0, y0 + rows * fh)
              != text_rows(bytes(e.shown), y0, y0 + rows * fh))
        # (kept[0]: the screen before the bars were sent, kept[1] on)
        bars = all(text_rows(f, 0, y0) == text_rows(e.kept[1], 0, y0)
                   for f in e.kept[1:])
        check(f'{name}: the bars do not move', bars)
    check(f'{name}: ends as drawn without sliding',
          pixels(e.shown) == screen_without_slide(keys, fk))

# Held, one column (each line moves the view): once it repeats, the text
# keeps moving, no pause between the repeats
e = fresh(src)
setting(e, COLW, [K['K6']] * 4)                 # whole screen
steps(e, [K['K2']] * 20)
e.kept, e.kept_at = [], []
t0 = e.clock
e.hold(K['K2'], 1500)
at = [t - t0 for t in e.kept_at if t - t0 > 450]  # (repeating from 380 ms)
gaps = [b - a for a, b in zip(at, at[1:])]
check(f'held: continuous ({len(at)} frames, longest gap '
      f'{max(gaps) if gaps else 0} ms)',
      len(at) > 50 and gaps and max(gaps) <= 20, gaps[:40])

# The cursor (a block at column 0, where the text has none) moves with
# its line and leaves no trail: in every frame, at most a line's height
# of rows has it, in each column
def cursor_rows(frame, x0, y0, y1, fw):
    rows = 0
    for y in range(y0, y1):
        line = frame[52 * y + 2:52 * y + 52]
        if all(not (line[(399 - x) >> 3] >> ((399 - x) & 7)) & 1
               for x in range(x0 + 1, x0 + fw - 1)):
            rows += 1
    return rows


for cols, name in ((0, 'two columns'), (4, 'one column')):
    e = fresh(src)
    if cols:
        setting(e, COLW, [K['K6']] * cols)
    steps(e, [K['K2']] * 20)
    e.kept = []
    e.hold(K['K2'], 1200)
    e.run([K['K8']] * 3)                # and back up, while it slides
    y0, rows, fh, fw = e.word(196), e.word(200), e.word(192), e.word(188)
    pitch = e.word(212) + 8
    worst = max((cursor_rows(f, x, y0, y0 + rows * fh, fw)
                 for f in e.kept[1:] + [bytes(e.shown)]
                 for x in (0, pitch) if x < 400), default=0)
    check(f'cursor, {name}: no trail ({len(e.kept)} frames)',
          worst <= fh, (worst, fh))
    check(f'cursor, {name}: one at the end',
          cursor_rows(bytes(e.shown), 0, y0, y0 + rows * fh, fw)
          + (cursor_rows(bytes(e.shown), pitch, y0, y0 + rows * fh, fw)
             if pitch < 400 else 0) == fh)

# Hide busy icon: on by default, 1 FREEZE evaluated at the start (DB48x
# then leaves its header, where the busy icon goes, alone); kept in EdData
e = fresh()
check('hide busy icon: on, FREEZE at the start', e.word(1744) == 1
      and any('1 FREEZE' in str(x) for x in e.rlog), e.rlog[:6])
setting(e, NOBUSY, [K['ENTER']])
e.run([K['EXIT']], idle_ms=2000)
e2 = Ed(files=e.files, rvars=e.rvars, stack=[b''])
e2.start()
check('hide busy icon: off kept, no FREEZE', e2.word(1744) == 0
      and not any('1 FREEZE' in str(x) for x in e2.rlog))

# Quitting gives DB48x its screen back: the exit command (the last RPL,
# a tail call) has 0 FREEZE, before the 0 that ends the Ed loop
e = fresh()
e.run([K['EXIT']], idle_ms=1000)
last = e.rlog[-1][0].decode() if isinstance(e.rlog[-1][0], bytes) \
    else str(e.rlog[-1][0])
check('quit: 0 FREEZE in the exit command, then 0', e.rlog[-1][1]
      and last.rstrip().endswith('0 FREEZE 0'), last)

# The speeds: lines scrolled while an arrow is held 2 s
moved = []
for speed in ([K['K4']], [], [K['K6']]):       # slow, medium, fast
    e = fresh(src)
    setting(e, COLW, [K['K6']] * 4)
    setting(e, SMOOTH, speed)
    steps(e, [K['K2']] * 20)
    top = e.word(232)
    e.hold(K['K2'], 2000)
    moved.append(e.word(232) - top)
check(f'speeds: slow < medium < fast, about twice each {moved}',
      moved[0] * 1.5 < moved[1] < moved[2] / 1.5, moved)

e = fresh(src)
steps(e, [K['K2']] * 31)
e.lines_written = 0
e.run([K['K2']] * 40)               # typed fast: each stops the slide
check('keys waiting: the slides stop at once',
      e.lines_written < 40 * 3 * 240, e.lines_written)
check('keys waiting: ends where it should', pixels(e.shown)
      == screen_without_slide([K['K2']] * 71))

e = fresh(src)
setting(e, SLSHOW, [K['ENTER']])
steps(e, [K['K2']] * 32)
msg = bytes(e.mu.mem_read(e.r11() + 1056, 40)).split(b'\0')[0]
check('show slide speed: a message', e.word(164) == 1
      and msg.startswith(b'Slide: ') and b' frames in ' in msg, msg)

e = fresh(src)
setting(e, SMOOTH, [K['K4'], K['K4']])          # off
steps(e, [K['K2']] * 31)
e.lines_written = 0
e.run([K['K2']])
check('smooth off: no slide', e.lines_written == 0, e.lines_written)

# SIN in NAV: every font from the smallest to the biggest, Ed's (Terminus
# 16, 20, 24, 28) each then bold, DB48x's 13 not bold; then the smallest
e = fresh()
seen = []
for _ in range(22):
    seen.append((e.word(U_FONT), e.word(U_HEAVY)))
    e.run([K['SIN']])
check("SIN: 28, 28 bold, the bigger DB48x's, 16, 16 bold, ... 28", seen ==
      [(3, 0), (3, 1), (7, 0), (11, 0), (12, 0), (14, 0), (13, 0), (15, 0),
       (16, 0), (0, 0), (0, 1), (1, 0), (1, 1), (4, 0), (5, 0), (6, 0),
       (8, 0), (2, 0), (2, 1), (10, 0), (9, 0), (3, 0)], seen)
e.run([K['COS']])
check('COS: nothing', (e.word(U_FONT), e.word(U_HEAVY)) == (3, 1))

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
