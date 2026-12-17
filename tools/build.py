#!/usr/bin/env python3
"""Build Ed: dist/Ed.48s (EdCore and the Ed loop), dist/EdCore_src.txt,
dist/EdData.bin (fonts, catalog, help) and dist/EdSnippets.txt
(tools/snippets.py).

  python3 tools/build.py

Also regenerates src/consts.s and src/data.s (tools/gendata.py).
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import gamebuild                    # noqa: E402

SOURCES = ['consts.s', 'head.s', 'buffer.s', 'draw.s', 'view.s', 'keys.s',
           'cmds.s', 'rplio.s', 'ui.s', 'strings.s', 'data.s', 'end.s']

# Before the code runs, nothing below it may become garbage later: the
# garbage collection of ASM would move the running code (a hard fault).
# The error information counts as live for DB48x's collector, so clear it
# first. (Stale return-stack entries used to count too; DB48x's collector
# now skips them, so the program nested 24 deep that overwrote them is
# gone: this loop needs a DB48x with that collector.)

# DB48x redraws its menu only when told it changed, so after Ed drew over
# it, it stayed blank. Setting any setting refreshes the current menu on
# its page; this one is given the value it has. (Ed's exit command also
# ends with 0 FREEZE, which on a DB48x from December 17 on redraws
# everything: see exit_command in rplio.s.)
REMENU = "'BusyIndicatorRefresh' RCL BusyIndicatorRefresh"

# The RPL loop that runs EdCore (see head.s)
LOOP = ('« WHILE ClearError EdCore DUP REPEAT IF 2 == THEN EVAL END "" '
        'END DROP ' + REMENU + ' »')


def main():
    subprocess.check_call([sys.executable, os.path.join(HERE, 'gendata.py')])
    game = gamebuild.Game(name='EdCore', var='EdCore', root=ROOT,
                          sources=SOURCES)
    gamebuild.build(game, os.path.join(ROOT, 'dist'),
                    os.path.join(ROOT, 'build'))
    # GNU as takes an unknown label for an external symbol: refuse that
    undef = subprocess.run(['arm-none-eabi-nm', '-u',
                            os.path.join(ROOT, 'build', 'edcore.o')],
                           capture_output=True, text=True).stdout.split()
    undef = [u for u in undef if u != 'U']
    if undef:
        sys.exit('build: undefined symbols: ' + ' '.join(undef))
    # Ed.48s: ONE program, the loop with the code inside it. A library
    # entry runs only the first object of its file, and the code must run
    # from inside a program: run at the outer level, DB48x saves the last
    # arguments of the commands Ed evaluates, the old ones become garbage
    # below the running code, and the garbage collection of ASM moves the
    # code while it runs. Inside a program that does not happen.
    dist = os.path.join(ROOT, 'dist')
    code = open(os.path.join(dist, 'EdCore.48s')).read()
    literal = code.split("'EdCore' STO")[0].strip()
    assert literal.startswith('Code ')
    prog = LOOP.replace(' EdCore DUP', ' ' + literal + ' EVAL DUP')
    assert prog != LOOP
    with open(os.path.join(dist, 'Ed.48s'), 'w', encoding='utf-8') as f:
        f.write(prog + "\n'Ed' STO\n")
    with open(os.path.join(dist, 'Ed_loop.txt'), 'w', encoding='utf-8') as f:
        f.write(LOOP + '\n')
    os.remove(os.path.join(dist, 'EdCore.48s'))
    import snippets
    with open(os.path.join(dist, 'EdSnippets.txt'), 'w', encoding='utf-8') as f:
        f.write(snippets.file_text())
    import shutil
    shutil.copy(os.path.join(ROOT, 'build', 'EdData.bin'), dist)
    print('  dist/Ed.48s (Ed: the loop with the code inside)')
    print('  dist/EdData.bin (its fonts, catalog and help: in DATA)')


if __name__ == '__main__':
    main()
