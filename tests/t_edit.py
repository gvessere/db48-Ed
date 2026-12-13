import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from emu import *
OUT = os.path.join(os.path.dirname(__file__), 'out')
os.makedirs(OUT, exist_ok=True)
S = K['SHIFT']
src = open(os.path.join(os.path.dirname(__file__), 'sample.txt')).read()
def new(**kw):
    e = Ed(files={'blink.txt': src.encode()}, stack=[b'blink.txt'], **kw); e.start(); return e

# --- replace all r4 -> r5 (confirm first, then all)
e = new()
e.run([S, K['SQRT']] + [LETTERS['r'], K['ADD'], NUMS['4'], K['ADD'], K['ENTER']]
      + [LETTERS['r'], K['ADD'], NUMS['5'], K['ADD'], K['ENTER']])
e.save(OUT + '/30_replace_ask.png')
e.run([K['ENTER']])            # first one
e.run([K['ADD']])              # all the rest
t = e.text()
assert 'r4' not in t and t.count('r5') == src.count('r4'), t
print('replace ok:', src.count('r4'), 'replaced;', e.shown and 'msg')
e.save(OUT + '/31_replaced.png')
# undo all the way back, then redo all
n = 0
while e.text() != src and n < 50:
    e.run([K['DIV']]); n += 1
assert e.text() == src, 'undo did not get back'
print('undo back to the start in', n, 'steps')
e.run([K['MUL']] * n)
assert e.text() == t
print('redo ok')

# --- typing a lot, then undo everything (history from the start)
e = new()
e.run([K['ENTER']])                     # EDIT at line 1 col 0
for i in range(40):
    e.type('mov r0, r1\n')
typed = e.text()
e.run([K['EXIT']])
k = 0
while e.text() != src and k < 400:
    e.run([K['DIV']]); k += 1
assert e.text() == src, repr(e.text()[:200])
print('undid 40 typed lines in', k, 'undos; undo log used', e.word(120))

# --- cut 2 lines, paste them lower, dup, comment
e = new()
e.run([K['K2']] * 4 + [K['CHS'], K['CHS']])     # cut push, movs
assert 'push {r4, lr}' not in e.text()
e.run([K['K2']] * 3 + [K['EEX']])               # paste
lines = e.text().split('\n')
print('after paste:', lines[3:10])
e.run([S, K['SWAP']])                           # dup line
e.run([S, K['EEX']])                            # comment
print('dup+comment:', e.text().split('\n')[6:10])

# --- save: file stored; quit: exit command
e = new()
e.run([K['ENTER']]); e.type('@ hello\n'); e.run([K['EXIT']])
e.run([K['STO']])
assert e.files['blink.txt'].decode().startswith('@ hello\n'), e.files['blink.txt'][:20]
print('saved ok, dirty', e.word(88))
e.run([K['EXIT']], idle_ms=2000)       # (Ed waits for the keys to stop)
print('done', e.done, 'tail:', e.rlog[-1], 'stack', [type(x).__name__ for x in e.rpl])
state = e.rvars.get('EdState')
print('EdState', state)

# --- start again with "": same file, cursor restored
e2 = Ed(files=e.files, rvars=e.rvars, stack=[b''])
e2.start()
print('reopen cursor', e2.cursor(), 'name', bytes(e2.mu.mem_read(e2.r11()+384, 12)))

# --- quit with changes: ask, <- = discard
e = new()
e.run([K['ENTER']]); e.type('xx'); e.run([K['EXIT'], K['EXIT']])
e.save(OUT + '/32_asksave.png')
e.run([K['BSP']], idle_ms=2000)
print('discard: done', e.done, e.files['blink.txt'][:5], e.rlog[-1][0])

# --- run: builds, saves, leaves with ASM 2
e = new()
e.run([K['RDN']], idle_ms=2000)
print('run:', e.done, e.rlog[-1][0])

# --- a variable
e = Ed(rvars={'Prog': src.encode()}, stack=[b'Prog']); e.start()
e.run([K['ENTER']]); e.type('@ v\n'); e.run([K['EXIT'], K['STO']], idle_ms=2000)
print('var save: done', e.done, 'tail', e.rlog[-1][0])
