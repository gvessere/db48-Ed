import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from emu import *
S = K['SHIFT']

def fresh():
    e = Ed(files={'k.txt': b''}, stack=[b'k.txt']); e.start()
    e.run([K['ENTER']])                     # EDIT mode
    return e

# Pairs: typing the closer steps over it, so text comes out as typed
for s in ['ldr r0, [r1, #4]', 'push {r4, lr}', 'x = (a)', '"ab" "" ()',
          'label: .word 1.5']:
    e = fresh(); e.type(s)
    assert e.text() == s, (s, e.text())
print('typed as written with pairing: ok')

# An opener alone leaves its pair with the cursor in between
e = fresh(); e.type('['); assert e.text() == '[]', e.text()
e.type('r1'); assert e.text() == '[r1]', e.text()
print('pair and cursor inside: ok')

# DB48X overlay characters: SHIFT and SHIFT SHIFT layers
want = {(S, 6): '()', (S, 10): '<', (S, 11): '=', (S, 12): '>',
        (S, 8): '%', (S, 2): '^', (S, 5): ')', (S, 3): '\\',
        (S, S, 6): "'", (S, S, 13): '""', (S, S, 19): '?',
        (S, S, 21): '[]', (S, S, 20): ']', (S, S, 24): '#',
        (S, S, 26): '|', (S, S, 29): '&', (S, S, 30): '@', (S, S, 31): '$',
        (S, S, 34): ';', (S, S, 36): '{}', (S, S, 35): '}', (S, S, 37): '!',
        (S, S, 14): '~', (34,): ':', (35,): ','}
for ks, out in want.items():
    e = fresh(); e.run(list(ks))
    assert e.text() == out, (ks, e.text(), out)
print('overlay characters: ok')

# Held in EDIT: SHIFT toggles CAPS (and is no SHIFT); a letter becomes
# its capital (or, with CAPS, its small letter), once, without repeats.
U_CAPS, U_SHIFT = 56, 60
e = fresh()
e.hold(S, 900)
assert e.word(U_CAPS) == 1 and e.word(U_SHIFT) == 0, (e.word(U_CAPS), e.word(U_SHIFT))
e.type('ab')
assert e.text() == 'AB', e.text()
e.hold(S, 900)
assert e.word(U_CAPS) == 0, e.word(U_CAPS)
e.run([S])
assert e.word(U_SHIFT) == 1 and e.word(U_CAPS) == 0, 'a tap is still SHIFT'
e.run([S, S])
e = fresh()
e.type('m')
e.hold(LETTERS['y'], 1500)
e.type('var')
assert e.text() == 'mYvar', e.text()
e.hold(S, 900)
e.hold(LETTERS['q'], 1500)
assert e.text() == 'mYvarq', e.text()
e = fresh()
e.hold(LETTERS['k'], 150)
assert e.text() == 'k', e.text()
print('hold SHIFT for CAPS, a letter for its capital: ok')

# + in EDIT: a tap goes to numbers, and from them back to small letters
# (CAPS off); held, capitals (CAPS toggled from before the press, as SHIFT
# held). In NAV, + held does nothing of that.
P = K['ADD']
U_NUM = 52
e = fresh()
e.run([P])
assert (e.word(U_NUM), e.word(U_CAPS)) == (1, 0), 'tap: numbers'
e.run([P])
assert (e.word(U_NUM), e.word(U_CAPS)) == (0, 0), 'tap: small letters'
e.hold(P, 900)
assert (e.word(U_NUM), e.word(U_CAPS)) == (0, 1), ('held: capitals',
                                                  e.word(U_NUM), e.word(U_CAPS))
e.type('a')                                   # (type: CAPS toggled round
assert e.text() == 'A', e.text()              # capitals only)
e.run([P])
assert (e.word(U_NUM), e.word(U_CAPS)) == (1, 0), 'capitals, tap: numbers'
e.run([P])
assert (e.word(U_NUM), e.word(U_CAPS)) == (0, 0), 'then small letters'
e.run([P])                                    # numbers, then held:
e.hold(P, 900)                                # capitals
assert (e.word(U_NUM), e.word(U_CAPS)) == (0, 1), 'numbers, held: capitals'
e.hold(P, 900)
assert (e.word(U_NUM), e.word(U_CAPS)) == (0, 0), 'held again: CAPS off'
e = Ed(files={'k.txt': b''}, stack=[b'k.txt']); e.start()   # NAV
e.hold(P, 900)
assert e.word(U_CAPS) == 0, 'NAV: + held, no CAPS'
print('+: tap numbers / small letters, held capitals (EDIT only): ok')

# A menu key: its command when it comes up; held, its keyboard shortcut in
# its slot (SHIFT F2 Open: VAR), nothing run
U_MSHOW, U_INLIST, U_LKIND = 2212, 1932, 260
F2 = 39
e = Ed(files={'k.txt': b'x\n'}, stack=[b'k.txt']); e.start()
e.run([S, F2])
assert (e.word(U_INLIST), e.word(U_LKIND)) == (1, 3), 'a tap: Open'
e.run([K['EXIT']])
e.run([S])
e.keys.append(F2)
e.run([], idle_ms=900)
assert e.word(U_MSHOW) == 6 + 1 + 1 and e.word(U_INLIST) == 0, \
    ('held: its shortcut shown', e.word(U_MSHOW))
e.save(os.path.join(os.path.dirname(__file__), 'out', 'menu_shortcut.png'))
e.keys.append(0)
e.run([])
assert e.word(U_MSHOW) == 0 and e.word(U_INLIST) == 0, 'up: nothing run'
e.run([S])                          # Held, then another key: Open first
e.keys.append(F2)
e.run([], idle_ms=100)
e.run([K['EXIT']])
assert e.word(U_INLIST) == 0 and e.word(U_MSHOW) == 0, 'then EXIT: closed'
print('menu keys: run when up, held their shortcut: ok')

# Held, a SHIFTed key repeats its SHIFTed command: SHIFT ▶ in EDIT goes
# on down line after line (not right), SHIFT ◀ up
text = b''.join(b'line %d\n' % i for i in range(60))
e = Ed(files={'k.txt': text}, stack=[b'k.txt']); e.start()
e.run([K['ENTER']])
e.run([S])
e.hold(K['RIGHT'], 1500)
line = text[:e.cursor()].count(b'\n')
col = e.cursor() - text.rfind(b'\n', 0, e.cursor()) - 1
assert line > 3 and col == 0, (line, col)
e.run([S])
e.hold(K['LEFT'], 1500)
assert text[:e.cursor()].count(b'\n') < line - 3, e.cursor()
print('held SHIFT ▶ / ◀: on down / up:', line, 'lines: ok')

# The position bar, right of the text: a line, and a dot where the view
# is (top at the start, bottom at the end); none when it all shows
def text_rows(e):
    y0 = e.word(196)                      # L_Y0, L_ROWS * L_FH
    return range(y0, y0 + e.word(200) * e.word(192))


def dot_y(e):
    px = e.image().load()
    ys = [y for y in text_rows(e) if px[395, y] == 0]
    return (sum(ys) // len(ys)) if ys else None


def bar_rows(e):
    px = e.image().load()
    return sum(1 for y in text_rows(e) if px[397, y] == 0)


text = b''.join(b'line %d\n' % i for i in range(300))
e = Ed(files={'k.txt': text}, stack=[b'k.txt']); e.start()
top = dot_y(e)
assert top is not None and bar_rows(e) > 100, (top, bar_rows(e))
e.run([K['ENTER'], S, S, K['INV']], idle_ms=2000)     # EDIT, the end
bottom = dot_y(e)
assert bottom is not None and bottom > top + 100, (top, bottom)
e.run([S, S, K['SIGMA']], idle_ms=2000)              # the start again
assert dot_y(e) == top, (dot_y(e), top)
e = Ed(files={'k.txt': b'short\n'}, stack=[b'k.txt']); e.start()
assert dot_y(e) is None and bar_rows(e) == 0, 'no bar when it all shows'
print('position bar: dot at', top, 'then', bottom, ': ok')

# Held ▶ (page down in NAV) goes faster and faster: in 4 s, much more
# than 4 times the lines of the first second (smooth scrolling and not)
text = b''.join(b'line %d\n' % i for i in range(6000))


def held_lines(ms, smooth):
    e = Ed(files={'k.txt': text}, stack=[b'k.txt']); e.start()
    if not smooth:
        e.mu.mem_write(e.r11() + 1252, (0).to_bytes(4, 'little'))
    e.hold(K['RIGHT'], ms)
    return text[:e.cursor()].count(b'\n')


for smooth in (True, False):
    one, four = held_lines(1000, smooth), held_lines(4000, smooth)
    assert four > 8 * one, (smooth, one, four)
    print('held ▶, smooth' if smooth else 'held ▶, not smooth', ':', one,
          'lines in 1 s,', four, 'in 4 s: ok')

# The line counts are kept up to date, not recounted: after typing,
# deleting, cutting, pasting, undo and redo, the cursor's line, the
# top's and the total are still right
import random
rnd = random.Random(7)
text = b''.join(b'l%d\n' % i for i in range(400))
e = Ed(files={'k.txt': text}, stack=[b'k.txt'], free=2000000); e.start()
ops = ([K['K2']] * 5 + [K['K8']] * 3 + [K['RIGHT'], K['LEFT']]
       + [K['CHS'], K['EEX'], K['XEQY'], K['DIV'], K['MUL']])
bad = []
for step in range(120):
    k = rnd.choice(ops + ['type', 'nl'])
    if k == 'type':
        e.run([K['ENTER']]); e.type('ab'); e.run([K['EXIT']])
    elif k == 'nl':
        e.run([K['ENTER'], K['ENTER'], K['EXIT']])     # a new line
    else:
        e.run([k])
    t = e.text()
    cur = t[:e.cursor()].count('\n') + 1
    top = t[:e.word(40)].count('\n') + 1
    if (e.word(1752), e.word(224), e.word(232)) != (t.count('\n') + 1, cur, top):
        bad.append((step, k, e.word(1752), t.count('\n') + 1, e.word(224),
                    cur, e.word(232), top))
assert not bad, bad[:3]
print('line counts kept up to date through 120 edits and moves: ok')
