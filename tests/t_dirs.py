"""Ed in a subdirectory, in the real DB48x: EdData and an edited variable
found in an enclosing directory go back there, not in a copy (RCL looks in
the enclosing directories, STO does not), and we are where we were."""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
from simrun import K, keys_for_text, run  # noqa: E402

bad = 0


def check(name, layout, name_edited, after, want):
    global bad
    first, typed = ([K['K2']], '10 ') if name_edited == 'Prg' else ([], 'z')
    keys = ['wait:1000'] + first + [K['ENTER']] + keys_for_text(typed) + \
        [K['EXIT'], K['EXIT'], K['ENTER'], 'wait:500']
    r = run(keys, [f"HOME 'DA' CRDIR DA 'DB' CRDIR DB 'DC' CRDIR HOME {layout}",
                   f"CLEAR \"{name_edited}\" Ed", 'CLEAR ' + after], memory=2000)
    out = [x.replace('HomeDirectory', 'HOME') for x in r.out.strip().splitlines()]
    n = len(want)
    ok = out[-n:] == want
    bad += not ok
    print('ok  ' if ok else 'FAIL', name, '' if ok else (out[-n - 2:], want))


check('text in DA, EdData new, from DA/DB', "\"abc\" DA 'Txt' STO DB", 'Txt',
      "PATH VARS 'Txt' RCL UPDIR VARS",
      ['{ HOME DA DB }', '{ EdData DC }', '"zabc"', '{ Txt DB }'])
check('text in DA, EdData in HOME, from DA/DB/DC',
      "Data \"\" 'EdData' STO \"abc\" DA 'Txt' STO DB DC", 'Txt',
      "PATH VARS HOME 'EdData' RCL SIZE 0 > DA VARS 'Txt' RCL",
      ['{ HOME DA DB DC }', '{ }', 'True', '{ Txt DB }', '"zabc"'])
check('a new text stays here', "Data \"\" 'EdData' STO DA", 'New',
      "PATH VARS 'New' RCL", ['{ HOME DA }', '{ New DB }', '"z"'])
check('a program', "Data \"\" 'EdData' STO « 1 2 + » DA 'Prg' STO DB", 'Prg',
      'PATH VARS Prg UPDIR VARS',
      ['{ HOME DA DB }', '{ DC }', '10', '3', '{ Prg DB }'])
print('PASS' if not bad else 'FAIL')
sys.exit(bad > 0)
