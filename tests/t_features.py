import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from emu import *
OUT = os.path.join(os.path.dirname(__file__), 'out')
os.makedirs(OUT, exist_ok=True)
# A big source: CHESS_SRC, the Chess game's Chess_src.txt
if not os.environ.get('CHESS_SRC'):
    sys.exit('t_features: set CHESS_SRC to the Chess game\'s Chess_src.txt')
chess = open(os.environ['CHESS_SRC']).read().encode()
e = Ed(files={'chess.txt': chess}, stack=[b'chess.txt'], free=600000)
e.start()
e.run([], idle_ms=3000)
print('chess build', e.word(100), e.word(96), 'ms', e.word(284), 'undo', e.word(1172))
e.save(OUT + '/10_chess.png')
S = K['SHIFT']
# fonts
for i in range(5):
    e.run([K['COS']])
    e.save(OUT + f'/11_font{(i+2)%5}.png')
# go to line 400, tiny font, line numbers
e.run([K['LN']]); e.run([K['ADD'] if False else K['K4'], K['K0'], K['K0'], K['ENTER']])
print('line', e.word(224))
e.run([K['SIN']] * 1)  # font down
e.save(OUT + '/12_line400.png')
# gotodef on a label: find "bl " line
e.run([K['COS']])
e.run([K['F3']])
e.save(OUT + '/13_gotodef.png')
e.run([K['K0']])        # back
e.save(OUT + '/14_back.png')
# catalog
e.run([K['SIGMA']])
e.save(OUT + '/15_catalog.png')
e.run([LETTERS['l'], LETTERS['d'], LETTERS['r'], K['DOWN'], K['DOWN']])
e.save(OUT + '/16_catalog_ldr.png')
e.run([K['EXIT']])
# labels
e.run([K['INV']])
e.save(OUT + '/17_labels.png')
e.run([LETTERS['d'], LETTERS['r'], LETTERS['a']])
e.save(OUT + '/18_labels_dra.png')
e.run([K['ENTER']])
e.save(OUT + '/19_label_jump.png')
# menus 3 rows, shifted
e.run([K['TAN']])
e.run([S])
e.save(OUT + '/20_menus3.png')
e.run([S, S, K['TAN'], K['TAN']])   # (shift shift -> 0) then menus 3 -> 0
e.save(OUT + '/21_menus0.png')
# help
e.run([S, K['TAN']])
e.save(OUT + '/22_help.png')
e.run([K['EXIT'], K['TAN']])
# find
e.run([K['SQRT']] + [LETTERS[c] for c in 'draw'] + [K['ENTER']])
e.save(OUT + '/23_find.png')
print('find at', e.word(224))
