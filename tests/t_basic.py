import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from emu import *
OUT = os.path.join(os.path.dirname(__file__), 'out')
os.makedirs(OUT, exist_ok=True)
src = open(os.path.join(os.path.dirname(__file__), 'sample.txt')).read().encode()
e = Ed(files={'blink.txt': src}, stack=[b'blink.txt'])
e.start()
assert e.text() == src.decode()
e.run([], idle_ms=2000)       # auto build
print('asm runs', e.asm_runs, 'moves', e.moves, 'bstat', e.word(100), 'err', e.word(96))
e.save(OUT + '/01_open.png')
# go down 4 lines, to "push", EDIT mode at line end, type a line
e.run([K['K2']] * 4 + [K['K9'], K['ENTER']])
e.type('\nadds r0, r1, #3')
print(repr(e.text()[:120]))
e.run([], idle_ms=2000)
print('bstat', e.word(100), 'err line', e.word(96))
e.save(OUT + '/02_typed.png')
# error: type a bad instruction
e.type('\nfoo r1')
e.run([], idle_ms=2000)
print('bstat', e.word(100), 'err line', e.word(96))
e.save(OUT + '/03_error.png')
# undo twice-ish
e.run([K['EXIT']] + [K['DIV']] * 3)
print(repr(e.text()[:140]))
e.save(OUT + '/04_undo.png')
