"""Scenarios on the real DB48x simulator (see simrun.py)"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from simrun import DATA_BIN  # noqa: E402
from simrun import *
import re
import simrun

# EdData (a data object) printed as its text form, decoded back into what
# 'EdClip' RCL 'EdState' RCL printed before: the clipboard (if any), then
# the state text
EDDATA = "'EdData' RCL ToStr"


def decode_eddata(out):
    m = re.search(r'"Data ""[^"]*""(?: ([0-9A-F]*))?"', out)
    if not m:
        return out
    b = bytes.fromhex(m.group(1) or '')
    n = int.from_bytes(b[:4], 'little') if len(b) >= 4 else 0
    state, clip = b[4:4 + n].decode(), b[4 + n:].decode()
    text = (f'"{clip}"\n' if clip else '') + f'"{state}"'
    return out[:m.start()] + text + out[m.end():]


def run(*args, **kw):
    r = simrun.run(*args, **kw)
    r.out = decode_eddata(r.out)
    return r


SAMPLE = open(os.path.join(os.path.dirname(__file__), 'sample.txt')).read()
OUT = os.path.join(os.path.dirname(__file__), 'out')
os.makedirs(OUT, exist_ok=True)
S, EXIT, ENTER = K['SHIFT'], K['EXIT'], K['ENTER']
fails = []
def check(name, cond, info=''):
    print(('ok   ' if cond else 'FAIL ') + name + ('' if cond else '  ' + str(info)[:300]))
    if not cond: fails.append(name)

# 1. Open an existing file, look, quit
r = run(['wait:1500', 'shot:open', EXIT], ['"prog.txt" Ed', 'DEPTH'], {'prog.txt': SAMPLE})
check('open: no error', 'rror' not in r.out, r.out + r.err)
check('open: stack empty after', r.out.strip().endswith('0'), r.out)
r.shots['open'].save(OUT + '/s1_open.png')

# 2. New file: type, save, quit
r = run(['wait:300', 'shot:new0', ENTER] + keys_for_text('movs r0, #1\nbx lr') +
        ['wait:1500', 'shot:new1', EXIT, K['STO'], 'shot:new2', EXIT],
        ['"new.txt" Ed', 'DEPTH'])
check('new: no error', 'rror' not in r.out, r.out + r.err)
check('new: file written', r.files.get('new.txt') == 'movs r0, #1\nbx lr', r.files)
sheet([r.shots[k] for k in ('new0', 'new1', 'new2')], OUT + '/s2_new.png')

# 3. New file, quit with ENTER (= save) at the question
r = run(['wait:300', ENTER] + keys_for_text('nop') + [EXIT, EXIT, 'shot:ask', ENTER],
        ['"q.txt" Ed', 'DEPTH'])
check('quit-save: no error', 'rror' not in r.out, r.out + r.err)
check('quit-save: file', r.files.get('q.txt') == 'nop', r.files)

# 4. Ed alone without state: the prompt, type a name
r = run(['wait:200', 'shot:prompt'] + keys_for_text('prog.txt')[0:] + [ENTER, 'wait:500', 'shot:opened', EXIT],
        ['Ed', 'DEPTH'], {'prog.txt': SAMPLE})
check('prompt: no error', 'rror' not in r.out, r.out + r.err)
sheet([r.shots['prompt'], r.shots['opened']], OUT + '/s4_prompt.png')

# 5. Two runs: EdData brings back the file and the cursor
r = run(['wait:100'] + [K['K2']] * 5 + [EXIT, 'wait:100', 'shot:again', EXIT],
        ['"prog.txt" Ed', 'Ed', 'DEPTH', EDDATA], {'prog.txt': SAMPLE})
check('state: no error', 'rror' not in r.out, r.out + r.err)
check('state: kept', 'prog.txt' in r.out, r.out)
r.shots['again'].save(OUT + '/s5_again.png')

# 6. A variable: edit, save (leaves and comes back), quit
r = run(['wait:100', ENTER] + keys_for_text('@ hi\n') + [EXIT, K['STO'], 'wait:200', 'shot:var', EXIT],
        ['"nop" \'Prog\' STO', '"Prog" Ed', "'Prog' RCL", 'DEPTH'])
check('var: no error', 'rror' not in r.out, r.out + r.err)
check('var: stored', '@ hi' in r.out, r.out)
r.shots['var'].save(OUT + '/s6_var.png')

# 7. Run a program: builds, saves, runs it, comes back
prog = 'push {r4, lr}\nmovs r0, #42\nrpl PushInteger\nmovs r0, #0\npop {r4, pc}\n'
r = run(['wait:1500', K['RDN'], 'wait:300', 'shot:back', EXIT],
        ['"p.txt" Ed', 'DEPTH'], {'p.txt': prog})
check('run: no error', 'rror' not in r.out, r.out + r.err)
check('run: result 42 on the stack', '42' in r.out, r.out)
r.shots['back'].save(OUT + '/s7_run.png')

# 8. Build error and go to it
r = run(['wait:1500', 'shot:err', K['ADD'], 'shot:goerr', EXIT, K['BSP']],
        ['"e.txt" Ed', 'DEPTH'], {'e.txt': 'nop\nnop\nfoo r1\nnop\n'})
check('error: no rpl error', 'rror' not in r.out, r.out + r.err)
sheet([r.shots['err'], r.shots['goerr']], OUT + '/s8_err.png')

# 9. Open another file from inside (VAR: EXIT on the file screen, then
# the Open list), then back to the first with VAR, EXIT, ENTER. Keys
# typed before the file screen closes are dropped, as on the calculator.
r = run(['wait:100', K['RCL'], 'wait:300'] + keys_for_text('e.txt') + [ENTER, 'wait:300', 'shot:other',
         K['RCL'], 'wait:300', ENTER, 'wait:300', 'shot:prev', EXIT],
        ['"prog.txt" Ed', 'DEPTH'], {'prog.txt': SAMPLE, 'e.txt': 'nop\n'})
check('open other: no error', 'rror' not in r.out, r.out + r.err)
sheet([r.shots['other'], r.shots['prev']], OUT + '/s9_other.png')

# 10. The Chess source: build, labels, catalog, small memory
# (a big source: CHESS_SRC, the Chess game's Chess_src.txt; skipped without)
if os.environ.get('CHESS_SRC'):
    chess = open(os.environ['CHESS_SRC']).read()
    r = run(['wait:3000', 'shot:chess', K['INV'], 'shot:labels', EXIT, K['SIGMA'], 'shot:cat', EXIT, EXIT],
            ['"chess.txt" Ed', 'DEPTH'], {'chess.txt': chess})
    check('chess: no error', 'rror' not in r.out, r.out + r.err)
    sheet([r.shots[k] for k in ('chess', 'labels', 'cat')], OUT + '/s10_chess.png')
else:
    print('skip chess (set CHESS_SRC)')

# 11. CRLF file
r = run(['wait:1500', 'shot:crlf', K['STO'], EXIT], ['"w.txt" Ed', 'DEPTH'],
        {'w.txt': 'nop\r\nnop\r\n'})
check('crlf: converted', r.files.get('w.txt') == 'nop\nnop\n', repr(r.files.get('w.txt')))

# 12. Little memory (like a full calculator)
for mem in (200, 300):
    r = run(['wait:1500', 'shot:m', EXIT], ['"prog.txt" Ed', 'DEPTH'], {'prog.txt': SAMPLE}, memory=mem)
    check(f'memory {mem}K: no crash', 'crash' not in r.err and 'rror' not in r.out, r.out + r.err[-500:])
    r.shots.get('m') and r.shots['m'].save(OUT + f'/s12_mem{mem}.png')

# 13. Edit a variable chosen in the Open list shown at the first start
# (typed: the list narrows to it), open another variable from inside
# (the first is stored on the way), edit, quit saving
keys=(['wait:1500'] + keys_for_text('foo') + [ENTER, 'wait:300', ENTER] + keys_for_text('n') +
      [EXIT, K['RCL'], 'wait:300'] + keys_for_text('baz') + [ENTER, 'wait:300', ENTER] + keys_for_text('m') +
      [EXIT, EXIT, ENTER, 'wait:100'])
r = run(keys, ['"x" \'foo\' STO', '"y" \'baz\' STO', 'Ed', 'DEPTH', "'foo' RCL", "'baz' RCL"])
check('var->var: both stored, stack clean', r.out.strip().split('\n')[-3:] == ['0', '"nx"', '"my"'], r.out)

# 14. Names RPL refuses: a command's name (bar is BarPlot), an underscore
for nm in ('bar', 'my_prog'):
    r = run(['wait:100', K['RCL'], 'wait:300'] + keys_for_text(nm) + [ENTER, 'wait:100', EXIT],
            ['"prog.txt" Ed', 'DEPTH'], {'prog.txt': 'nop\n'})
    check(f'open {nm}: refused, stack clean', r.out.strip().split('\n')[-1] == '0', r.out)

# 15. Without the firmware pin (stock DB48x): nothing may become garbage
# below the running code. Ed with no name after editing a variable used to
# crash at the first build (stale return-stack entries kept an object of
# the last run alive through the collection before the copy).
os.environ['ED_NOPIN'] = '1'
os.environ['ED_GCDBG'] = '1'
r = run(['wait:2500', EXIT, 'wait:500', 'wait:2500', EXIT, 'wait:3000'],
        ['"nop" \'Prog\' STO', '"Prog" Ed'], after=['Ed', 'DEPTH'])
bad = [l for l in r.err.split('\n') if 'garbage below' in l or 'MOVED' in l or 'stopped at' in l]
check('no pin: Ed after a variable, nothing moves', not bad and r.out.strip().split('\n')[-1] == '0', '\n'.join(bad[:3]) + r.out)
del os.environ['ED_NOPIN'], os.environ['ED_GCDBG']

# 16. EXIT pressed while a build is pending or running. The build runs no
# RPL (Assemble works on Ed's buffer), so nothing can interrupt it: the
# EXIT waits in the queue (rkey:33 types it into DB48x's own queue) and
# Ed reads it as a key (quit: it asks to save, ENTER saves). At every
# counter position, the file must end saved and the stack clean.
bad = []
for n in range(0, 32, 4):
    pre = '« ' + ' '.join(['1 DROP'] * n) + ' »' if n else '« »'
    r = run(['wait:1500', ENTER] + keys_for_text('x') + [EXIT, 'rkey:33', 'wait:2500', ENTER, 'wait:2500'],
            [pre + ' EVAL "a.txt" Ed', 'DEPTH'], {'a.txt': 'nop\n'})
    if r.out.strip().split('\n')[-1:] != ['0'] or r.files.get('a.txt') != 'xnop\n':
        bad.append(n)
check('EXIT during a build: saved, clean', not bad, f'bad {bad}')

# 17. A big file with little memory: ReadFile, WriteFile and Assemble work
# on Ed's buffer, so a file needs about its size, not twice. 145 KB opens,
# builds and saves with about 228 KB free (it needed 341 KB to open).
# (The limit moves with Ed's own size, which is in memory twice while it
# runs: 335 KB since the Edit menu and the selection.)
big, i = '', 0
while len(big) < 145 * 1024:
    big += SAMPLE.replace('start', f'start{i}').replace('loop', f'loop{i}') \
                 .replace('step', f'step{i}').replace('COUNT', f'COUNT{i}')
    i += 1
r = run(['wait:4000', 'shot:big', ENTER] + keys_for_text('@') + [EXIT, K['STO'], 'wait:500', EXIT, 'wait:2000'],
        ['"big.txt" Ed', 'DEPTH'], {'big.txt': big}, memory=335, trace=True)
built = any('API 16' in l and l.endswith('-> 0') for l in r.err.split('\n'))
check('big file, little memory: opens, builds, saves',
      built and r.files.get('big.txt') == '@' + big and r.out.strip().split('\n')[-1] == '0',
      r.out[-300:])

# 18. Open: Ed's list first (variables holding a text, filtered as
# typed); its first entry brings the system's file selection screen
# (with a new file). select:F answers the next file selection screen in
# the simulator (F empty: EXIT). A number variable is not listed.
RCL = K['RCL']
setup = ['"nop" \'Prog\' STO', '"mov r0, r1" \'Loop\' STO', "3 'Count' STO"]
files = {'a.txt': 'nop\n', 'b.txt': '@ file b\nnop\n'}
cases = {
    'list':     ([RCL, 'wait:300', 'shot:list', EXIT], 'a.txt'),
    'variable': ([RCL, 'wait:300'] + keys_for_text('l') + [ENTER],
                 'Loop'),
    'file':     (['select:b.txt', RCL, 'wait:300', ENTER, 'wait:300'],
                 'b.txt'),
    'new file': (['select:newf', RCL, 'wait:300', ENTER, 'wait:300'],
                 'newf.txt'),
    'new':      ([RCL, 'wait:300'] + keys_for_text('newt.txt')
                 + [ENTER], 'newt.txt'),
    'cancel':   ([RCL, 'wait:300', EXIT], 'a.txt'),
    'file screen, EXIT': (['select:', RCL, 'wait:300', ENTER, 'wait:300',
                           EXIT], 'a.txt'),
}
for name, (keys, want) in cases.items():
    r = run(['wait:1500'] + keys + ['wait:1500', EXIT, 'wait:1500'],
            setup + ['"a.txt" Ed', 'DEPTH', EDDATA], files)
    out = r.out.strip().split('\n')
    check(f'open {name}: {want}, stack clean',
          out[:1] == ['0'] and '"' + want + '\n' in r.out, r.out[-200:])
    if name == 'list':
        r.shots['list'].save(OUT + '/s18_open.png')

# 19. Snippets: EdSnippets.txt read into the gap by ReadFile, filtered,
# inserted, saved
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
import snippets
r = run(['wait:1500', K['K2'], S, K['SIGMA'], 'wait:300', 'shot:snips']
        + [K['K9'], K['K7'], K['TAN'], S, K['DOT'], K['K7'], K['K5'],
           K['DIV'], K['RCL'], K['RDN']]
        + ['wait:300', 'shot:snip1', ENTER, 'wait:300', 'shot:snip2',
           K['STO'], 'wait:500', EXIT, 'wait:1000'],
        ['"s.txt" Ed', 'DEPTH'],
        {'s.txt': 'start:\n        bx lr\n',
         'EdSnippets.txt': snippets.file_text()})
check('snippets: inserted and saved',
      r.files.get('s.txt') == 'start:\n' + dict((n, t) for n, _, t in
          snippets.entries())['rpl.pushint'].replace(snippets.CURSOR, '')
      + '        bx lr\n'
      and r.out.strip().split('\n')[-1] == '0', repr(r.files.get('s.txt')) + r.out[-200:])
sheet([r.shots[k] for k in ('snips', 'snip1', 'snip2')], OUT + '/s19_snippets.png')

# 20. Settings on the real runtime: change some, quit, they come back
r = run(['wait:1500', S, S, K['SIGMA'], 'wait:300', 'shot:set',
         K['DOWN'], K['DOWN'], K['DOWN'], K['DOWN'], K['DOWN'], K['DOWN'],
         ENTER, K['DOWN'], K['DOWN'], K['DOWN'], K['DOWN'], ENTER,
         EXIT, 'wait:300', 'shot:after', EXIT, 'wait:1000'],
        ['"s.txt" Ed', 'DEPTH', EDDATA], {'s.txt': 'nop\n'})
# Menu rows 1 -> 3; smooth scrolling medium -> fast: the last line of
# EdData's state is 1 + (3 | 380 ms << 2 | 45 ms << 4 | 0.9 s << 7 | pairs << 9
# | indent << 10 | (12x24 ^ 1) << 12 | (assembly + 1) << 15) = 79528
lines = r.out.replace('\\n', '\n')
check('settings: no error, kept in EdData', 'rror' not in r.out
      and '79528' in lines and '\n3\n' in lines, r.out[-300:])
sheet([r.shots['set'], r.shots['after']], OUT + '/s20_settings.png')

# 21. Leaving Ed refreshes DB48x's menu (Ed drew over it): the same
# menu, nothing left on the stack, and no menu at all is fine too
for pre, want in ((['MathMenu'], 'MathMenu'), ([], '0')):
    r = run(['wait:1500', EXIT, 'wait:500'],
            pre + ['"m.txt" Ed', 'RecallMenu DEPTH'], {'m.txt': 'x\n'})
    check(f'menu refreshed on exit ({want})',
          r.out.strip().split('\n')[-2:] == [want, '1'], r.out[-200:])

# 22. Started with no name and no EdData: Untitled, and Ed's Open list
# at once. Its first entry, the file screen: a new file named there.
r = run(['select:first', 'wait:1500', ENTER, 'wait:500', K['STO'],
         'wait:500', EXIT, 'wait:1000'], ['Ed', 'DEPTH', EDDATA], {})
check('first start: the Open list, then a new file', 'first.txt' in r.files
      and '"first.txt\n' in r.out, (sorted(r.files), r.out[-200:]))
# EXIT on that list: Untitled, with Open (VAR) at hand
r = run(['wait:1500', EXIT, 'wait:300', 'select:b.txt', K['RCL'],
         'wait:300', ENTER, 'wait:500', EXIT, 'wait:1000'], ['Ed', 'DEPTH', EDDATA],
        {'b.txt': 'nop\n'})
check('first start, EXIT: Untitled, then Open works',
      r.out.startswith('0\n0\n"b.txt\n') and '\nUntitled\n' in r.out,
      r.out[-200:])

# 23. EdData.bin missing or damaged in DATA: Ed goes on (8x16 font, no
# help or catalog), saves as usual
for name, data in (('missing', None),
                   ('damaged', open(DATA_BIN, 'rb').read()[:9000])):
    r = run(['wait:1500', 'shot:' + name, S, K['TAN'], 'wait:300', EXIT,
             K['SIGMA'], 'wait:300', EXIT, K['STO'], 'wait:500', EXIT,
             'wait:1000'], ['"d.txt" Ed', 'DEPTH'],
            {'d.txt': 'nop\n', 'EdData.bin': data})
    check(f'EdData.bin {name}: Ed runs, saves', 'rror' not in r.out
          and r.out.strip().split('\n')[-1] == '0'
          and r.files.get('d.txt') == 'nop\n', r.out[-200:])
    sheet([r.shots[name]], OUT + f'/s23_data_{name}.png')

# 24. The clipboard is kept in EdData: copied in one run (a whole line),
# pasted in the next, on another file, as a line
r = run(['wait:1500', 14, 'wait:300', EXIT, 'wait:1500', 16, 'wait:300',
         K['STO'], 'wait:500', EXIT, 'wait:1000'],
        ['"a.txt" Ed', '"b.txt" Ed', 'DEPTH', EDDATA], {'a.txt': 'line one\nline two\n', 'b.txt': 'x\n'})
st = [l for l in r.out.strip().split('\n') if l.strip('"').isdigit()]
flags = int(st[-1]) - 1 if st else 0     # the state's last number
check('clipboard kept between runs: pasted as a line', r.files.get('b.txt')
      == 'line one\nx\n' and '"line one\n' in r.out.replace('\\n', '\n')
      and flags >> 14 & 1, (r.files.get('b.txt'), r.out[-300:]))

# 25. Languages on the real runtime: a variable holding assembly, one
# holding plain text; EdData keeps the language + 1 in bits 15-17
for var, text, want in (('MyCode', 'start:\n  movs r0, #1\n  bx lr\n', 1),
                        ('Notes', 'buy milk\n', 0)):
    r = run(['wait:1500', EXIT, 'wait:1000'],
            [f'"{text}" \'{var}\' STO', f'"{var}" Ed', EDDATA], {})
    st = [l for l in r.out.strip().split('\n') if l.strip('"').isdigit()]
    got = ((int(st[-1]) - 1) >> 15) - 1 if st else None
    check(f'language of {var}: {want}', got == want, r.out[-200:])

# 26. A program in a variable: opened as its source (here «, then
# "  1 2 +", then »), changed on its second line, stored back compiled:
# still a program, and running it gives 10 and 3
r = run(['wait:1500', K['K2'], ENTER] + keys_for_text('10 ')
        + [EXIT, EXIT, ENTER, 'wait:1500'],
        ["« 1 2 + » 'Pg' STO", '"Pg" Ed', 'DEPTH',
         "'Pg' RCL TYPE « » TYPE ==", 'Pg'], {})
out = r.out.strip().split('\n')
check('program variable: stored back as a program that runs',
      'rror' not in r.out and out[-3:] == ['True', '10', '3'], r.out[-300:])
# And with an error (the » taken out): not stored, the program as it was
r = run(['wait:1500', K['RIGHT'], ENTER, S, K['BSP'], S, K['BSP'],
         EXIT, EXIT, ENTER, 'wait:800', 'shot:pgmerr', EXIT, K['BSP'],
         'wait:1500'],
        ["« 1 2 + » 'Pg' STO", '"Pg" Ed', 'Pg'], {})
out = r.out.strip().split('\n')
check('a program with an error: not stored, Ed says so',
      out[-1:] == ['3'], r.out[-300:])
sheet([r.shots['pgmerr']], OUT + '/s26_pgmerr.png')

# 26b. A program with fractions (shown as ¹/₄ on the stack: Ed's source has
# 1/4, which compiles) and DB48x's signs (²₃ⅈ⁳→√, each with its glyph):
# opened without an error, stored back as it was
r = run(['wait:1500', 'shot:pgmsigns', K['RIGHT'], 'wait:300', EXIT, EXIT,
         ENTER, 'wait:1500'],
        ["« 1/4 4 × 1.5E30 DROP 'x²+y₃' DROP 2+3ⅈ DROP » 'Pg' STO",
         '"Pg" Ed', 'DEPTH', "'Pg' RCL TYPE « » TYPE ==", 'Pg'], {})
out = r.out.strip().split('\n')
check('program with fractions and signs: opened, stored back, runs',
      'rror' not in r.out and out[-3:] == ['0', 'True', '1'], r.out[-300:])
sheet([r.shots['pgmsigns']], OUT + '/s26_pgmsigns.png')

# 26c. Fanning, from DB48x's library (config/library.csv): laid out on
# four lines, stored back unchanged
FAN = open(os.path.join(os.environ.get('DB48X', '/home/claude/db48x'),
                        'config/library.csv'), encoding='utf-8').read()
FAN = FAN[FAN.index('«', FAN.index('"Fanning"')):]
FAN = FAN[:FAN.index('»') + 1]
r = run(['wait:1500', 'shot:fanning', K['K2'], K['K2'], 'wait:300',
         'shot:fanning3', EXIT, EXIT, ENTER, 'wait:1500'],
        [FAN + " DUP 'Fan' STO 'Fan0' STO", '"Fan" Ed', 'DEPTH',
         "'Fan' RCL →Str 'Fan0' RCL →Str =="], {})
out = r.out.strip().split('\n')
check('Fanning: opened, stored back the same', 'rror' not in r.out
      and out[-1:] == ['True'], r.out[-300:])
sheet([r.shots['fanning'], r.shots['fanning3']], OUT + '/s26_fanning.png')

# 27. A file too big to open, chosen from inside Ed: the message, a key,
# Ed stops; EdData names the text before it, so Ed starts again on that
# one (and not on the big one, which would stop it at every start)
huge = 'nop\n' * (300 * 1024 // 4)
r = run(['wait:1500', 'select:huge.txt', K['RCL'], 'wait:300', ENTER,
         'wait:3000', 'shot:toobig', ENTER, 'wait:2000', 'shot:again', EXIT,
         'wait:1500'],
        ['"a.txt" Ed', 'Ed', 'DEPTH', EDDATA],
        {'a.txt': 'line one\n', 'huge.txt': huge}, memory=300)
check('too big to open: EdData back on the previous text, Ed starts on it',
      '"a.txt\n' in r.out and 'rror' not in r.out, r.out[-300:])
sheet([r.shots[k] for k in ('toobig', 'again') if k in r.shots],
      OUT + '/s27_toobig.png')

# 28. The catalog's details, read one entry at a time with the real
# ReadFileAt: F6 scrolls past the description into them; with EdARM.bin's
# details damaged, it shows why instead
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
import catalog                                              # noqa: E402
import re as _re                                            # noqa: E402
down = [K['DOWN']] * [n for n, _, _ in catalog.entries()].index('ldr')
keys = ['wait:1500', K['SIGMA'], 'wait:500'] + down + \
    [K['F6']] * 4 + ['wait:500', 'shot:cat', EXIT, EXIT, 'wait:1500']
X_DET = int(_re.search(r'X_DET, (\d+)', open(os.path.join(
    os.path.dirname(__file__), '..', 'src', 'consts.s')).read()).group(1))
arm = open(ARM_BIN, 'rb').read()
bad = bytes(b ^ 0x55 if k >= X_DET else b for k, b in enumerate(arm))
pane = []
for name, f in (('whole', arm), ('details damaged', bad)):
    r = run(keys, ['"d.s.txt" Ed', 'DEPTH'],
            {'d.s.txt': 'nop\n', 'EdARM.bin': f})
    check(f'catalog details, EdARM.bin {name}: no error',
          'rror' not in r.out and 'cat' in r.shots, r.out[-300:])
    im = r.shots.get('cat')
    pane.append(im.crop((0, im.height * 2 // 3, im.width, im.height))
                .tobytes() if im else b'')
    if im:
        im.save(OUT + f'/s28_catalog_{name.split()[0]}.png')
check('catalog details: read from the file', pane[0] != pane[1])

print('FAILED:', fails if fails else 'none')
sys.exit(1 if fails else 0)
