#!/usr/bin/env python3
"""RPL: a language of its own (Build and Run with CompileToObject, no
ARM catalog); a variable holding a program opens as its source and is
stored back compiled, not while it has an error."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu import *                   # noqa: E402,F403

U_LANG, U_ISPGM, U_MSG, U_MSGBUF = 1816, 1848, 164, 1056
U_LKIND, U_LN, U_BSTAT = 260, 248, 100
S = K['SHIFT']
fails = []


def check(name, ok, info=''):
    print(('ok  ' if ok else 'FAIL'), name, '' if ok else info)
    if not ok:
        fails.append(name)


def message(e):
    return bytes(e.mu.mem_read(e.r11() + U_MSGBUF, 64)).split(b'\0')[0]


def last_src(e):
    src, tail = e.rlog[-1]
    return src if isinstance(src, str) else src.decode(), tail


SRC = '«\n\tIF DUP 3 > THEN\n\t\t"big"\n\tEND\n»'.encode()
SHOWN = '«\n  IF DUP 3 > THEN\n    "big"\n  END\n»'
PGM = ('program', SRC)

# A program variable: its source, tabs as two spaces, RPL
e = Ed(rvars={'Big': PGM}, stack=[b'Big'])
e.start()
check('a program opens as its source', e.text() == SHOWN, repr(e.text()))
check('marked a program, in RPL', e.word(U_ISPGM) == 1
      and e.word(U_LANG) == 4, (e.word(U_ISPGM), e.word(U_LANG)))
check('the cursor at its start', e.cursor() == 0, e.cursor())

# Unchanged: nothing compiled or stored
e.run([K['EXIT']], idle_ms=500)
src, tail = last_src(e)
check('unchanged: quits, stores nothing', e.done and tail
      and 'Big' not in src and e.rvars['Big'] == PGM, src)

# Changed: compiled, then stored
e = Ed(rvars={'Big': PGM}, stack=[b'Big'])
e.start()
e.run([K['DOWN'], K['ENTER']])
e.type('1 DROP ')
e.run([K['EXIT'], K['EXIT'], K['ENTER']], idle_ms=2000)   # save: yes
src, tail = last_src(e)
check('changed: CompileToObject then STO', e.done and tail
      and "CompileToObject 'Big' STO" in src, src)
v = e.rvars.get('Big')
check('stored as a program, the change in it', isinstance(v, tuple)
      and v[0] == 'program' and b'1 DROP' in v[1], v)

# An error: not stored, Ed stays and says so
e = Ed(rvars={'Big': PGM}, stack=[b'Big'])
e.start()
e.run([K['ENTER'], S, K['BSP']])        # EDIT, SHIFT ←: delete the «
check('the « removed', not e.text().startswith('«'), repr(e.text()[:8]))
e.run([K['EXIT'], K['EXIT'], K['ENTER']], idle_ms=2000)   # save: yes
check('an error: Ed stays', not e.done)
check('it says why', b'Not stored' in message(e), message(e))
check('the variable as it was', e.rvars['Big'] == PGM)
e.run([K['EXIT'], K['BSP']], idle_ms=2000)   # save: no
check('then quitting without storing works', e.done
      and e.rvars['Big'] == PGM)

# The Open list has programs and texts, not numbers
e = Ed(rvars={'Big': PGM, 'Note': b'hi\n', 'N': 3}, stack=[b'Note'])
e.start()
e.run([K['VAR']])
check('Open: texts and programs listed', e.word(U_LKIND) == 3
      and e.word(U_LN) == 3, e.word(U_LN))

# RPL text in a file: by its first «, or x.rpl.txt; Build compiles it
for name, text in ((b'p.txt', '« 1 2 + »\n'.encode()),
                   (b'p.rpl.txt', b'1 2 +\n')):
    e = Ed(files={name.decode(): text}, stack=[name])
    e.start()
    check(f'{name.decode()}: RPL', e.word(U_LANG) == 4, e.word(U_LANG))
e = Ed(files={'p.txt': '« 1 2 + »\n'.encode()}, stack=[b'p.txt'])
e.start()
e.run([K['F1']], idle_ms=500)
check('Build: compiled', e.word(U_BSTAT) == 1, e.word(U_BSTAT))
e.run([K['SIGMA']])
check('no ARM catalog in RPL', e.word(U_LKIND) != 0
      or b'language' in message(e), message(e))
e.run([K['ENTER']])
e.type('x')
e.run([K['EXIT'], S, K['F5'], S, S, K['F5']])
check('Comment: @', e.text().startswith('@ '), repr(e.text()[:6]))

# Run on a program variable: RCL gives the program, run as it is
e = Ed(rvars={'Big': PGM}, stack=[b'Big'])
e.start()
e.run([S, S, K['F1']], idle_ms=1500)    # Run (SHIFT SHIFT F1)
src, tail = last_src(e)
check('Run: the program, compiled only if it is a text',
      'RCL IF DUP TYPE "" TYPE == THEN CompileToObject END 2' in src, src)

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
