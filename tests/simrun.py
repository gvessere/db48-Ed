"""Run Ed in the real DB48x simulator (db50x built with the Unicorn bridge,
src/native-sim.h) with a key script; collect screens, files, output.

  r = run(keys, commands=['"prog.txt" Ed'], files={'prog.txt': '...'})
  r.out      what the simulator printed (stack after each command)
  r.shots    {name: PIL image}
  r.files    {name: text} of the data folder after the run
"""
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
from emu import K, LETTERS, NUMS  # noqa: E402  (key codes)
from PIL import Image  # noqa: E402

# The simulator of the built-in-assembler branch, built with Unicorn
SIM = os.environ.get('DB50X_SIM', os.path.join(os.path.dirname(__file__), '..', '..', 'db48x', 'db50x'))
HOME = os.path.expanduser('~/.local/share/DB48X/DB48X')
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ED = os.path.join(ROOT, 'dist', 'Ed.48s')
DATA_BIN = os.path.join(ROOT, 'dist', 'EdData.bin')
ARM_BIN = os.path.join(ROOT, 'dist', 'EdARM.bin')
SHOTS = '/tmp/simshots'


class Result:
    pass


def keys_for_text(text):
    """Keys to type text in EDIT mode starting in the letters layer.
    '.' is SHIFT . in both layers, as on the DB48X overlay; CAPS is
    SHIFT STK."""
    caps = [K['SHIFT'], K['RDN']]
    out, num = [], False
    for ch in text:
        if ch == '\n':
            out.append(K['ENTER'])
            continue
        if ch == '.':
            out += [K['SHIFT'], 35]
            continue
        if ch.isupper():
            out += caps
        low = ch.lower()
        if low in LETTERS and not (num and low in ', '):
            if num:
                out.append(K['ADD']); num = False
            out.append(LETTERS[low])
        elif ch in NUMS:
            if not num:
                out.append(K['ADD']); num = True
            out.append(NUMS[ch])
        elif ch == ' ' and num:
            out.append(36)
        elif ch == ',' and num:
            out.append(35)
        else:
            raise ValueError(ch)
        if ch.isupper():
            out += caps
    if num:
        out.append(K['ADD'])
    return out


def run(keys, commands, files=None, keep_files=False, state=None,
        memory=None, trace=False, timeout=300, after=()):
    """keys: list of ints and 'shot:x' / 'wait:n' strings"""
    data = os.path.join(HOME, 'data')
    if not keep_files:
        shutil.rmtree(data, ignore_errors=True)
    os.makedirs(data, exist_ok=True)
    files = dict(files or {})
    for n, path in (('EdData.bin', DATA_BIN), ('EdARM.bin', ARM_BIN)):
        if n not in files:            # as installed (None: not there)
            files[n] = open(path, 'rb').read()
    for n, t in files.items():
        if t is not None:
            open(os.path.join(data, n), 'wb').write(
                t.encode() if isinstance(t, str) else t)
    shutil.rmtree(SHOTS, ignore_errors=True)
    os.makedirs(SHOTS)
    kf = '/tmp/simkeys'
    open(kf, 'w').write(' '.join(str(k) for k in keys) + '\n')
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', ED_KEYS=kf,
               ED_SHOTS=SHOTS)
    if trace:
        env['ED_TRACE'] = '1'
    args = [SIM, '-H', '-N']
    if memory:
        args += ['-m', str(memory)]
    args += ['-F', ED]
    for c in list(state or []) + list(commands) + list(after):
        args += ['-E', c]
    p = subprocess.run(args, env=env, capture_output=True, text=True, errors='replace',
                       timeout=timeout)
    r = Result()
    r.out = p.stdout
    r.err = '\n'.join(l for l in p.stderr.split('\n')
                      if 'file_error' not in l)
    r.shots = {}
    for f in sorted(os.listdir(SHOTS)):
        r.shots[f[:-4]] = Image.open(os.path.join(SHOTS, f)).convert('L')
    r.files = {}
    for f in os.listdir(data):
        if f in ('EdData.bin', 'EdARM.bin'):
            continue
        r.files[f] = open(os.path.join(data, f), 'rb').read().decode(
            'utf-8', 'replace')
    return r


def sheet(images, path, cols=2):
    ims = list(images)
    w, h = 400, 240
    rows = (len(ims) + cols - 1) // cols
    out = Image.new('L', (cols * (w + 10), rows * (h + 10)), 128)
    for i, im in enumerate(ims):
        out.paste(im, ((i % cols) * (w + 10), (i // cols) * (h + 10)))
    out.save(path)
