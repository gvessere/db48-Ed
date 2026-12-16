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
