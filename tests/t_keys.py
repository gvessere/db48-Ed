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
