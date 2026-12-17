#!/usr/bin/env python3
"""Languages: text, ARM assembly, C, Rust, RPL. Found from EdState
(the same text), a second extension (x.s.txt, x.c.txt, x.rs.txt), or the
text itself; set in Settings. Assembly's commands (Build, Run, Catalog,
Labels, Go def, Snippets) and auto build only in assembly; Comment with
@ there, // in C and Rust, not in text."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu import *                   # noqa: E402,F403

U_LANG, U_MSG, U_MSGBUF, U_LKIND, U_LN = 1816, 164, 1056, 260, 248
U_BSTAT = 100                       # 0: not built
S = K['SHIFT']
SETTINGS = [S, S, K['SIGMA']]
ASM = b'start:\n        movs r0, #1\n        bx lr\n'
fails = []


def check(name, ok, info=''):
    print(('ok  ' if ok else 'FAIL'), name, '' if ok else info)
    if not ok:
        fails.append(name)


def ed(name, text, **kw):
    files, rvars = {}, {}
    if b'.' in name:
        files[name.decode()] = text
    else:
        rvars[name.decode()] = text
    e = Ed(files=files, rvars=rvars, stack=[name], free=2000000, **kw)
    e.start()
    return e


def message(e):
    return bytes(e.mu.mem_read(e.r11() + U_MSGBUF, 64)).split(b'\0')[0]


# Found from the name or the text
for name, text, want in (
        (b'a.txt', b'Dear Sam,\nsee you at noon.\n', 0),
        (b'a.txt', b'', 0),
        (b'a.txt', ASM, 1),
        (b'a.txt', b'@ a header\n@ more\n  ldr r0, =x\n  .word 3\n', 1),
        (b'a.txt', b'nop\n', 1),
        (b'a.txt', '« 1 2 + »\n'.encode(), 4),
        (b'a.rpl.txt', b'', 4),
        (b'Notes', b'buy milk\n', 0),
        (b'a.s.txt', b'hello\n', 1),
        (b'a.ASM.txt', b'', 1),
        (b'main.c.txt', ASM, 2),
        (b'x.h.txt', b'', 2),
        (b'lib.rs.txt', b'', 3),
        (b'my.notes.txt', ASM, 1)):
    e = ed(name, text)
    check(f'{name.decode()} {text[:12]!r}: language {want}',
          e.word(U_LANG) == want, e.word(U_LANG))

# Text: no assembly commands (a message), no labels on their keys, no
# auto build, no Comment
e = ed(b'n.txt', b'hello\n')
asm = e.asm_runs
e.run([K['ENTER']])
e.type('x')
e.run([K['EXIT']], idle_ms=3000)
check('text: no auto build', e.asm_runs == asm, e.asm_runs)
e.run([K['F1']])                    # Build
check('text: Build says it is not for this language', e.word(U_MSG) == 1
      and b'language' in message(e) and e.word(U_BSTAT) == 0, message(e))
e.run([K['F2']])                    # Catalog
check('text: no catalog', e.word(U_LKIND) != 0 or e.word(U_LN) == 0
      or b'language' in message(e))
before = e.text()
e.run([S, K['F5'], S, S, K['F5'], K['F6']])     # Edit menu: Comment
check('text: no Comment', e.text() == before, e.text())
plain = bytes(e.shown)

# The same text in assembly: the labels are back
e2 = ed(b'n.s.txt', b'hello\n')
check('the menu labels differ', bytes(e2.shown)[-52 * 30:] != plain[-52 * 30:])
e2.run([K['F1']])
check('assembly: Build builds', e2.word(U_BSTAT) != 0)

# Comment: @ in assembly, // in C and Rust, removed again
for name, mark in ((b'c.s.txt', '@ '), (b'c.c.txt', '// '),
                   (b'c.rs.txt', '// ')):
    e = ed(name, b'    x = 1;\n')
    e.run([S, K['F5'], S, S, K['F5']])
    one = e.text()
    e.run([S, S, K['F5']])
    check(f'{name.decode()}: Comment adds {mark!r}, then removes it',
          one == '    ' + mark + 'x = 1;\n' and e.text() == '    x = 1;\n',
          (one, e.text()))

# Settings: Language (the first row) changes it; EdState keeps it for the
# same text, another text is found again
e = ed(b'n.txt', b'hello\n')
e.run(SETTINGS + [K['ENTER'], K['EXIT']])
check('Settings: text -> assembly', e.word(U_LANG) == 1)
e.run([K['F1']])
check('then Build works', e.word(U_BSTAT) != 0)
e.run([K['EXIT']], idle_ms=2000)
e2 = Ed(files=e.files, rvars=e.rvars, stack=[b''])
e2.start()
check('EdState: the same text keeps it', e2.word(U_LANG) == 1)
e3 = Ed(files=dict(e.files, **{'m.txt': b'hello\n'}), rvars=e.rvars,
        stack=[b'm.txt'])
e3.start()
check('another text: found again (text)', e3.word(U_LANG) == 0)

print('FAILED:', ' '.join(fails) if fails else 'none')
sys.exit(1 if fails else 0)
