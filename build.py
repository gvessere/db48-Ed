#!/usr/bin/env python3
"""Build Ed into dist/, the files attached to a GitHub release.

  python3 build.py              # build
  python3 build.py --test       # build, then run the tests

Ed gives four files in dist/: Ed.48s, EdCore_src.txt, Ed_loop.txt and
EdSnippets.txt (see tools/build.py). --test runs the tests twice: as on
the DM42n (whose addresses the DM32 shares) and as on the original DM42.

The tests need db48x's assembler on the PC: db48asm on the PATH, or
DB48ASM=path/to/db48asm. Without either, --test builds it into
build/db48asm from a checkout of gvessere/db48x (branch
built-in-assembler): DB48X=path/to/db48x, default ../db48x.

Two tests run only when what they need is there: t_features.py with
CHESS_SRC (the Chess game's Chess_src.txt), t_sim.py with DB50X_SIM (the
DB48x simulator with tools/db48x-patches/, see the README).
"""
import argparse
import glob
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
MODELS = ['dm42n', 'dm42']     # CALC_MODEL for the emulator in tests/
NEEDS = {'t_features.py': 'CHESS_SRC', 't_sim.py': 'DB50X_SIM',
         't_dirs.py': 'DB50X_SIM'}


def run(cmd, cwd=ROOT, env=None):
    shown = ['python3' if c == sys.executable else
             os.path.relpath(c, ROOT) if c.startswith(ROOT) else c for c in cmd]
    extra = {k: v for k, v in (env or {}).items() if os.environ.get(k) != v}
    print('$', ' '.join([f'{k}={v}' for k, v in extra.items()] + shown),
          flush=True)
    subprocess.run(cmd, cwd=cwd, check=True, env=dict(os.environ, **extra))


def db48asm():
    """The path of db48asm, built from DB48x's sources if need be."""
    if os.environ.get('DB48ASM'):
        return os.environ['DB48ASM']
    if shutil.which('db48asm'):
        return shutil.which('db48asm')
    db48x = os.environ.get('DB48X', os.path.join(ROOT, '..', 'db48x'))
    asm = os.path.join(db48x, 'src', 'assembler.cc')
    if not os.path.isfile(asm):
        sys.exit('build: the tests need db48asm: put it on the PATH, set '
                 'DB48ASM, or set DB48X to a checkout of gvessere/db48x '
                 '(branch built-in-assembler)')
    out = os.path.join(ROOT, 'build', 'db48asm')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    run([os.environ.get('CXX', 'c++'), '-O2', '-o', out,
         '-I', os.path.join(db48x, 'src'),
         os.path.join(ROOT, 'tools', 'db48asm.cc'), asm])
    return out


def main():
    ap = argparse.ArgumentParser(description='Build Ed for a release.')
    ap.add_argument('--test', action='store_true', help='run the tests too')
    args = ap.parse_args()

    dist = os.path.join(ROOT, 'dist')
    shutil.rmtree(dist, ignore_errors=True)
    run([sys.executable, os.path.join(ROOT, 'tools', 'build.py')])
    if args.test:
        env = {'DB48ASM': os.path.abspath(db48asm())}
        for t in sorted(glob.glob(os.path.join(ROOT, 'tests', 't_*.py'))):
            need = NEEDS.get(os.path.basename(t))
            if need and not os.environ.get(need):
                print(f'skip {os.path.basename(t)} (set {need})')
                continue
            models = ['dm42n'] if need == 'DB50X_SIM' else MODELS
            for model in models:
                run([sys.executable, t], env=dict(env, CALC_MODEL=model))
    print('dist/: ' + '  '.join(sorted(os.listdir(dist))))


if __name__ == '__main__':
    main()
