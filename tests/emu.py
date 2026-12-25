#!/usr/bin/env python3
"""Run EdCore (build/edcore.bin) in Unicorn with a fake DMCP and a small
RPL: enough of DB48x for what the editor evaluates. ASM runs the host
build of DB48x's assembler (DB48ASM, default db48asm on the PATH)
so its error messages are the real ones.

Memory model: the code at CODE, objects after it. Texts of 4 KB or more
are "real" objects in emulated memory (the scratch, the text pushed to
build or save) at increasing addresses with some garbage between; ASM
"collects garbage": every real object moves down, as on the calculator.
"""
import os
import re
import struct
import dbfonts
import subprocess
import sys
import tempfile
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, \
    UC_HOOK_CODE
from unicorn.arm_const import *
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.environ.get('ED_BIN', os.path.join(ROOT, 'build', 'edcore.bin'))
DATA_BIN = os.path.join(os.path.dirname(BIN), 'EdData.bin')
ARM_BIN = os.path.join(os.path.dirname(BIN), 'EdARM.bin')
DB48ASM = os.environ.get('DB48ASM', 'db48asm')
MODEL = os.environ.get('CALC_MODEL', 'dm42n')
CPUID = 0x410FC241 if MODEL == 'dm42' else 0x411FD210
DMCP = 0x08000201 if MODEL == 'dm42' else 0x08000301
SDB = 0x10002000 if MODEL == 'dm42' else 0x20000000
FUNCS = {24: 'LCD_POWER_ON', 28: 'LCD_POWER_OFF', 228: 'RTC_WAKEUP_DELAY',
         500: 'SYS_TIMER_DISABLE', 528: 'SYS_CRITICAL_START',
         532: 'SYS_CRITICAL_END', 536: 'SYS_SLEEP', 648: 'LCD_REFRESH_WAIT',
         32: 'LCD_WRITE_LINE', 40: 'LINE_ADDR', 52: 'FORCED_REFRESH',
         380: 'KEY_EMPTY', 392: 'KEY_POP', 516: 'SYS_DELAY',
         524: 'CURRENT_MS'}
CODE, FB, STACK_TOP = 0x20100000, 0x201F0000, 0x20080000
STUB0 = DMCP - 1
API = ['Version', 'Depth', 'PushInteger', 'PopInteger', 'PushUnsigned',
       'PushReal', 'PopReal', 'PushFloat', 'PopFloat', 'PushText', 'PopText',
       'Evaluate', 'Error', 'Interrupted', 'ReadFile', 'WriteFile', 'Assemble', 'SelectFile',
       'SelectNewFile', 'ReadFileAt', 'NewData', 'DataBytes', 'ResizeData']
TABLE, ASTUB = 0x30001000, 0x30000000
REAL = 4096                    # texts this big live in emulated memory

K = dict(SIGMA=1, INV=2, SQRT=3, LOG=4, LN=5, XEQ=6, STO=7, RCL=8, RDN=9,
         SIN=10, COS=11, TAN=12, ENTER=13, SWAP=14, CHS=15, EEX=16, BSP=17,
         UP=18, K7=19, K8=20, K9=21, DIV=22, DOWN=23, K4=24, K5=25, K6=26,
         MUL=27, SHIFT=28, K1=29, K2=30, K3=31, SUB=32, EXIT=33, K0=34,
         DOT=35, RUN=36, ADD=37, F1=38, F2=39, F3=40, F4=41, F5=42, F6=43)
# The same keys as the DB48X overlay labels them
K.update(GEAR=1, POW=4, MTH=5, QUOTE=6, VAR=8, STK=9, XEQY=14, E10=16,
         LEFT=18, RIGHT=23, EQ=36)
LETTERS = {'a': 1, 'b': 2, 'c': 3, 'd': 4, 'e': 5, 'f': 6, 'g': 7, 'h': 8,
           'i': 9, 'j': 10, 'k': 11, 'l': 12, 'm': 14, 'n': 15, 'o': 16,
           'p': 19, 'q': 20, 'r': 21, 's': 22, 't': 24, 'u': 25, 'v': 26,
           'w': 27, 'x': 29, 'y': 30, 'z': 31, '_': 32, ':': 34, ',': 35,
           ' ': 36}
NUMS = {'[': 1, ']': 2, '{': 3, '}': 4, '(': 5, ')': 6, '=': 7, ':': 8,
        '!': 9, '"': 10, '@': 11, ';': 12, '<': 14, '>': 15, '#': 16,
        '7': 19, '8': 20, '9': 21, '/': 22, '4': 24, '5': 25, '6': 26,
        '*': 27, '1': 29, '2': 30, '3': 31, '-': 32, '0': 34}

STORE = ("WHILE DUP SIZE REPEAT DUP TAIL SWAP 1 GET → n « SWAP PATH SWAP IFERR 'n' RCL RCL "
         "THEN DROP ELSE DROP WHILE IFERR PATH 'n' RCL 1 ToList + RCL THEN DROP PATH SIZE 1 > "
         "ELSE DROP 0 END REPEAT UPDIR END END 'n' RCL STO WHILE DUP SIZE REPEAT DUP 1 GET EVAL "
         "TAIL END DROP » END DROP")


def plain_sto(src):
    """The command that stores { names } where each was found, among the
    enclosing directories, as plain STOs: there are no directories here
    (t_dirs.py tries it in the real DB48x)."""
    if '→ n' not in src:
        return src
    m = re.search(r'\{ ([^{}]*?) \} ' + re.escape(STORE), src)
    assert m, src
    return src[:m.start()] + ' '.join(f"'{n}' STO" for n in m.group(1).split()) + src[m.end():]


class RplError(Exception):
    pass


class Real:
    """A text object in emulated memory"""
    def __init__(self, addr, size):
        self.addr, self.size = addr, size


class Data(Real):
    """A data object (API 5) in emulated memory. Stored in a variable, it
    is kept as ('data', bytes)"""


def ed_data(state, clip=b''):
    """EdData as Ed stores it: the state text's length, the state text,
    then the clipboard"""
    if isinstance(state, str):
        state = state.encode()
    return ('data', struct.pack('<I', len(state)) + state + bytes(clip))


def ed_state(value):
    """The state text and the clipboard in an EdData value (None if none)"""
    if not (isinstance(value, tuple) and value[0] == 'data'):
        return None, None
    b = value[1]
    n = struct.unpack('<I', b[:4])[0]
    return b[4:4 + n].decode(), b[4 + n:]


class Ed:
    def __init__(self, files=None, rvars=None, stack=None, free=200000,
                 gap=37, ms_step=3, api=5):
        self.rpl_errors = []     # (source, error) of failed Evaluates
        self.code = open(BIN, 'rb').read()
        self.mu = mu = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
        mu.mem_map(0x08000000, 0x100000)
        mu.mem_map(0x20000000, 0x400000)
        if SDB < 0x20000000:
            mu.mem_map(SDB & ~0xFFFF, 0x10000)
        mu.mem_map(0xE000E000, 0x1000)
        mu.mem_write(0xE000ED00, struct.pack('<I', CPUID))
        mu.mem_write(CODE, self.code)
        # Something recognisable in the flash (the scratch is found by it)
        mu.mem_write(0x08001000, bytes((i * 37 + 11) & 255 for i in range(0xF000)))
        mu.mem_write(0x08000000, bytes((i * 53 + 7) & 255 for i in range(0x1000)))
        for off in FUNCS:
            mu.mem_write(STUB0 + off, b'\x70\x47')
        mu.hook_add(UC_HOOK_CODE, self.hook, begin=STUB0, end=STUB0 + 700)
        mu.mem_map(0x30000000, 0x10000)
        for i in range(len(API)):
            mu.mem_write(ASTUB + 4 * i, b'\x70\x47\x00\xbf')
            mu.mem_write(TABLE + 4 * i, struct.pack('<I', (ASTUB + 4 * i) | 1))
        mu.mem_write(TABLE, struct.pack('<I', api))  # API version
        # Answers of the file selection screen, in order ('' = EXIT); the
        # calls made, as (API name, title, folder, extension)
        self.picks, self.pickcalls = [], []
        mu.hook_add(UC_HOOK_CODE, self.api, begin=ASTUB,
                    end=ASTUB + 4 * len(API) - 1)
        mu.mem_write(FB, b'\xff' * (52 * 241))
        self.shown = bytearray(b'\xff' * (52 * 240))
        self.kept = None            # a list: every refresh is kept there
        self.kept_at = []           # (the clock at each kept frame)
        self.lines_written = 0      # LCD_write_line calls
        self.last_line = 0
        self.keys = []
        self.clock = 1000
        self.ms_step = ms_step
        self.frames = 0
        self.reads = []                 # (file, ReadFile or ReadFileAt)
        self.files = {} if files is None else files
        # EdData.bin, EdARM.bin in DATA, as installed (None in files: not
        # there)
        for n, path in (('EdData.bin', DATA_BIN), ('EdARM.bin', ARM_BIN)):
            if self.files.get(n, 0) is None:
                del self.files[n]
            elif n not in self.files:
                self.files[n] = open(path, 'rb').read()
        self.rvars = {} if rvars is None else rvars
        self.rpl = list(stack or [])
        self.free = free
        self.gap = gap
        self.alloc = CODE + len(self.code) + 8 + gap
        self.rlog = []
        self.errm = ''
        self.fracs = 'SmallFractions'      # (DB48x's fraction display)
        self.maxh = 1280                    # (MaximumShowHeight)
        self.maxh_sets = 0                  # (changes: slow on DB48x)
        self.grobs = 0                      # (->Grob calls)
        self.asm_runs = 0
        self.moves = 0

    # ------------------------------------------------------------------ RPL
    def new_real(self, data):
        addr = self.alloc
        self.mu.mem_write(addr, bytes(data))
        self.alloc += len(data) + 4 + self.gap
        return Real(addr, len(data))

    def new_data(self, data):
        addr = self.alloc
        self.mu.mem_write(addr, bytes(data))
        self.alloc += len(data) + 4 + self.gap
        return Data(addr, len(data))

    def state(self):
        """The state text Ed stored in EdData (None if none)"""
        return ed_state(self.rvars.get('EdData'))[0]

    def clip(self):
        """The clipboard Ed stored in EdData (None if none)"""
        return ed_state(self.rvars.get('EdData'))[1]

    def text_of(self, v):
        if isinstance(v, Real):
            return bytes(self.mu.mem_read(v.addr, v.size))
        assert isinstance(v, bytes), v
        return v

    def gc(self):
        """Every real object on the stack moves down to the code's end
        (garbage between goes)"""
        p = CODE + len(self.code) + 8
        for v in self.rpl:
            if isinstance(v, Real):
                data = bytes(self.mu.mem_read(v.addr, v.size))
                if p != v.addr:
                    self.mu.mem_write(v.addr, b'\0' * v.size)
                    self.mu.mem_write(p, data)
                    self.moves += 1
                v.addr = p
                p += v.size + 4
        self.alloc = p + self.gap

    def api(self, mu, addr, size, ud):
        name = API[(addr - ASTUB) // 4]
        r0, r1 = mu.reg_read(UC_ARM_REG_R0), mu.reg_read(UC_ARM_REG_R1)
        sp = mu.reg_read(UC_ARM_REG_SP)
        assert sp % 8 == 0, f'{name}: stack not 8-byte aligned'
        res = 0
        if name == 'Depth':
            res = len(self.rpl)
        elif name == 'PushText':
            data = bytes(mu.mem_read(r0, r1))
            assert r1 + 64 < self.free, ('no memory', r1, self.free)
            self.rpl.append(self.new_real(data) if r1 >= REAL else data)
        elif name == 'PopText':
            if not self.rpl or isinstance(self.rpl[-1], Data) or \
                    not isinstance(self.rpl[-1], (bytes, Real)):
                res = 1
            else:
                b = self.text_of(self.rpl.pop())
                cap = struct.unpack('<I', mu.mem_read(r1, 4))[0]
                mu.mem_write(r0, b[:cap])
                mu.mem_write(r1, struct.pack('<I', len(b)))
        elif name == 'PopInteger':
            v = self.rpl.pop()
            assert isinstance(v, int) and not isinstance(v, bool), v
            mu.mem_write(r0, struct.pack('<i', v))
        elif name == 'PushInteger':
            self.rpl.append(struct.unpack('<i', struct.pack('<I', r0))[0])
        elif name == 'Evaluate':
            src = plain_sto(bytes(mu.mem_read(r0, r1)).decode('utf-8'))
            lr = mu.reg_read(UC_ARM_REG_LR)
            tail = not (CODE <= lr < CODE + len(self.code))
            self.rlog.append((src, tail))
            try:
                self.run_rpl(src)
            except RplError as e:
                self.errm = str(e)
                self.rpl_errors.append((src, str(e)))
                res = 1
        elif name in ('SelectFile', 'SelectNewFile'):
            r2 = mu.reg_read(UC_ARM_REG_R2)
            self.pickcalls.append((name, self.cstr(r0), self.cstr(r1),
                                   self.cstr(r2)))
            pick = self.picks.pop(0) if self.picks else ''
            if pick and name == 'SelectNewFile' and '.' not in pick:
                pick += self.cstr(r2)              # (as the firmware does)
            r3 = mu.reg_read(UC_ARM_REG_R3)
            mu.mem_write(r3, pick.encode()[:63] + b'\0')
            res = 0 if pick else 1
        elif name == 'NewData':
            if r0 + 64 >= self.free:            # (DB48x: Out of memory)
                self.errm = 'Out of memory'
                res = 1
            else:
                self.rpl.append(self.new_data(bytes(r0)))
        elif name == 'DataBytes':
            v = self.rpl[-r0] if 0 < r0 <= len(self.rpl) else None
            if isinstance(v, Data):
                mu.mem_write(r1, struct.pack('<I', v.addr))
                mu.mem_write(mu.reg_read(UC_ARM_REG_R2), struct.pack('<I', v.size))
            else:
                self.errm = 'Bad argument type'
                res = 1
        elif name in ('ReadFile', 'WriteFile', 'Assemble', 'ReadFileAt'):
            res = self.api_buffer(mu, name, r0, r1)
        else:
            raise RuntimeError('unexpected API ' + name)
        mu.reg_write(UC_ARM_REG_R0, res)

    def cstr(self, addr):
        out = b''
        while True:
            c = bytes(self.mu.mem_read(addr + len(out), 1))
            if c == b'\0':
                return out.decode('utf-8')
            out += c

    def buffer_at(self, level, offset, length):
        """Address of bytes in the text at a stack level (DB48x checks
        the same things)"""
        v = self.rpl[-level]
        assert isinstance(v, Real) and offset + length <= v.size, (v, offset, length)
        return v.addr + offset

    def api_buffer(self, mu, name, r0, r1):
        """ReadFile, WriteFile, Assemble: on a text on the stack"""
        r2, r3 = mu.reg_read(UC_ARM_REG_R2), mu.reg_read(UC_ARM_REG_R3)
        if name in ('ReadFile', 'ReadFileAt'):
            fname = self.cstr(r0)
            if fname not in self.files:
                self.errm = 'No such file or directory'
                return 1
            data = self.files[fname]
            self.reads.append((fname, name))
            at = 0                          # ReadFileAt: args = from, room
            if name == 'ReadFileAt':
                at = struct.unpack('<I', mu.mem_read(r3, 4))[0]
                r3 += 4
            room = struct.unpack('<I', mu.mem_read(r3, 4))[0]
            mu.mem_write(r3, struct.pack('<I', len(data)))
            n = min(room, max(0, len(data) - at))
            if n:
                mu.mem_write(self.buffer_at(r1, r2, n), data[at:at + n])
            return 0
        if name == 'WriteFile':
            self.files[self.cstr(r0)] = bytes(mu.mem_read(self.buffer_at(r1, r2, r3), r3))
            return 0
        self.gc()                                   # as DB48x does first
        src = bytes(mu.mem_read(self.buffer_at(r0, r1, r2), r2))
        with tempfile.TemporaryDirectory() as d:
            open(d + '/s', 'wb').write(src)
            r = subprocess.run([DB48ASM, d + '/s', d + '/o'],
                               capture_output=True, text=True)
        if r.returncode:
            msg = r.stderr.strip().split('\n')[0].encode()[:63]
            if r3:
                mu.mem_write(r3, msg + b'\0')
            else:
                self.errm = msg.decode()
            return 1
        return 0

    def tokens(self, src):
        return re.findall(r'"[^"]*"|\'[^\']*\'|\S+', src)

    def run_rpl(self, src):
        self.exec_toks(self.tokens(src))

    def match(self, toks, i):
        depth, th, el = 0, None, None
        for k in range(i + 1, len(toks)):
            t = toks[k]
            if t in ('IF', 'IFERR'):
                depth += 1
            elif t == 'END':
                if depth == 0:
                    return th, el, k
                depth -= 1
            elif depth == 0 and t == 'THEN' and th is None:
                th = k
            elif depth == 0 and t == 'ELSE':
                el = k
        raise RplError('unmatched ' + toks[i])

    def exec_toks(self, toks):
        i = 0
        while i < len(toks):
            t = toks[i]
            if t == '«':                    # A program: pushed as it is
                depth, k = 0, i
                while True:
                    depth += {'«': 1, '»': -1}.get(toks[k], 0)
                    if depth == 0:
                        break
                    k += 1
                self.rpl.append(('program', ' '.join(toks[i:k + 1]).encode()))
                i = k + 1
                continue
            if t in ('IF', 'IFERR'):
                th, el, en = self.match(toks, i)
                if t == 'IFERR':
                    try:
                        self.exec_toks(toks[i + 1:th])
                    except RplError as e:
                        self.errm = str(e)
                        self.exec_toks(toks[th + 1:en])
                else:
                    self.exec_toks(toks[i + 1:th])
                    c = self.rpl.pop()
                    if c:
                        self.exec_toks(toks[th + 1:el if el else en])
                    elif el:
                        self.exec_toks(toks[el + 1:en])
                i = en + 1
                continue
            if t == 'Data' and i + 1 < len(toks) and toks[i + 1] == '""':
                self.rpl.append(self.new_data(b''))     # An empty data object
                i += 2
                continue
            self.cmd(t)
            i += 1

    def cmd(self, t):
        st = self.rpl
        try:
            if t.startswith('"'):
                st.append(t[1:-1].encode())
            elif t.startswith("'"):
                st.append(('name', t[1:-1]))
            elif re.fullmatch(r'-?\d+', t):
                st.append(int(t))
            elif t == 'DUP':
                st.append(st[-1])
            elif t == 'DROP':
                st.pop()
            elif t == 'FREEZE':         # (the screen: nothing to do here)
                st.pop()
            elif t == 'OVER':
                st.append(st[-2])
            elif t == 'SWAP':
                st[-1], st[-2] = st[-2], st[-1]
            elif t == 'TYPE':
                v = st.pop()
                st.append(19 if isinstance(v, Data) else
                          2 if isinstance(v, (bytes, Real)) else
                          8 if isinstance(v, tuple) and v[0] == 'program'
                          else 0)
            elif t == 'RCL' and isinstance(st[-1], tuple) and \
                    st[-1] == ('name', 'MaximumShowHeight'):
                st.pop()
                st.append(self.maxh)
            elif t == 'MaximumShowHeight':
                self.maxh = st.pop()
                self.maxh_sets += 1
            elif t == '→Grob':              # (->Str of it below)
                n, v = st.pop(), st.pop()
                v = self.text_of(v)
                if len(v) > 255:            # (DB48x: nothing drawn)
                    raise RplError('Too long')
                self.grobs += 1
                g = dbfonts.grob_text(v.decode('utf-8'), n)
                h = int(g.split(b' ')[2])
                assert h <= self.maxh, ('cut by MaximumShowHeight', h)
                st.append(('grob', g))
            elif t == '→Str' and isinstance(st[-1], tuple) and \
                    st[-1][0] == 'grob':
                g = st.pop()[1]
                if len(g) + 64 >= self.free:
                    raise RplError('Out of memory')
                st.append(g)
            elif t == 'Modes':              # (the modes: a program that
                st.append(('modes', self.fracs))        # sets them back)
            elif t in ('BigFractions', 'SmallFractions'):
                self.fracs = t
            elif t == 'EVAL' and isinstance(st[-1], tuple) and \
                    st[-1][0] == 'modes':
                self.fracs = st.pop()[1]
            elif t == 'ToText':
                v = st.pop()
                if isinstance(v, tuple) and v[0] == 'program':
                    st.append(v[1])         # (DB48x: its source, re-laid)
                elif isinstance(v, tuple) and v[0] == 'name':
                    st.append(f"'{v[1]}'".encode())     # (a command: its
                elif isinstance(v, tuple) and v[0] == 'list':   # own name)
                    st.append(('{ ' + ' '.join(v[1]) + ' }').encode())
                else:
                    raise RplError('Bad argument type')
            elif t == 'ToList':
                n = st.pop()
                items = st[len(st) - n:]
                del st[len(st) - n:]
                st.append(('list', items))
            elif t == 'TVARS':
                ty = st.pop()
                tys = ty[1] if isinstance(ty, tuple) else [ty]
                def kind(v):
                    return 8 if isinstance(v, tuple) and v[0] == 'program' \
                        else 2 if isinstance(v, bytes) else 0
                st.append(('list', [n for n, v in self.rvars.items()
                                    if kind(v) in tys]))
            elif t == '==':
                y, x = st.pop(), st.pop()
                st.append(x == y)
            elif t == 'NOT':
                st.append(not st.pop())
            elif t == 'FreeMemory':
                used = sum(v.size for v in st if isinstance(v, Real))
                st.append(self.free - used)
            elif t == 'errm':
                st.append(self.errm.encode())
            elif t == 'ClearError':
                self.errm = ''
            elif t == 'GC':
                self.gc()
                st.append(0)
            elif t == 'RCL':
                n = st[-1]
                if isinstance(n, bytes):
                    key = n.decode()
                    if key not in self.files:
                        raise RplError('File not found')
                    st.pop()
                    st.append(self.files[key])
                else:
                    if n[1] not in self.rvars:
                        raise RplError('Undefined name')
                    st.pop()
                    v = self.rvars[n[1]]
                    if isinstance(v, tuple) and v[0] == 'data':
                        v = self.new_data(v[1])
                    st.append(v)
            elif t == 'STO':
                n, v = st[-1], st[-2]
                if isinstance(v, Data):
                    v = ('data', self.text_of(v))
                elif isinstance(v, Real):
                    v = self.text_of(v)
                if isinstance(n, bytes):
                    self.files[n.decode()] = v
                else:
                    self.rvars[n[1]] = v
                st.pop(); st.pop()
            elif t in ('ASM', 'CompileToObject'):
                src = self.text_of(st[-1])
                self.asm_runs += 1
                self.gc()
                if t == 'CompileToObject':
                    if not src.strip().startswith('«'.encode()):
                        raise RplError('Syntax error')
                    st[-1] = ('program', src)
                    return
                with tempfile.TemporaryDirectory() as d:
                    open(d + '/s', 'wb').write(src)
                    r = subprocess.run([DB48ASM, d + '/s', d + '/o'],
                                       capture_output=True, text=True)
                    if r.returncode:
                        raise RplError(r.stderr.strip().split('\n')[0])
                    st[-1] = ('code', open(d + '/o', 'rb').read())
            else:
                raise RplError('rpl: unknown ' + t)
        except (IndexError, KeyError, TypeError) as e:
            raise RplError(f'{t}: {e!r}')

    # ----------------------------------------------------------------- DMCP
    def hook(self, mu, addr, size, ud):
        name = FUNCS[addr - STUB0]
        r0 = mu.reg_read(UC_ARM_REG_R0)
        res = 0
        if name == 'LINE_ADDR':
            res = FB + 2 + 52 * r0
        elif name == 'FORCED_REFRESH':
            self.shown[:] = mu.mem_read(FB, 52 * 240)
            self.sent_lines = 0
            if self.kept is not None:
                self.kept.append(bytes(self.shown))
        elif name == 'LCD_WRITE_LINE':
            hdr = bytes(mu.mem_read(r0, 2))
            y = (r0 - FB) // 52
            assert (r0 - FB) % 52 == 0 and hdr[0] == 1 and hdr[1] == 240 - y, \
                (hex(r0), hdr)
            self.shown[52 * y:52 * y + 52] = mu.mem_read(r0, 52)
            self.lines_written += 1
            if self.kept is not None and y < self.last_line:
                self.kept.append(bytes(self.shown))   # (a new frame began)
                self.kept_at.append(self.clock)
            self.last_line = y
            self.frames += 1
        elif name == 'KEY_EMPTY':
            res = 0 if self.keys else 1
        elif name == 'KEY_POP':
            res = self.keys.pop(0) if self.keys else 0
        elif name in ('SYS_SLEEP',):
            if not self.keys:
                self.idle = True
                mu.emu_stop()
        elif name == 'SYS_DELAY':
            self.clock += r0
            if not self.keys and self.clock > self.until:
                self.idle = True
                mu.emu_stop()
        elif name == 'CURRENT_MS':
            self.clock += self.ms_step
            res = self.clock
            if self.idle_ms and not self.keys and self.clock > self.until:
                self.idle = True        # (held: busy sliding, time is up)
                mu.emu_stop()
        mu.reg_write(UC_ARM_REG_R0, res & 0xFFFFFFFF)

    # -------------------------------------------------------------- running
    def start(self):
        mu = self.mu
        mu.reg_write(UC_ARM_REG_SP, STACK_TOP)
        mu.reg_write(UC_ARM_REG_R0, TABLE)
        mu.reg_write(UC_ARM_REG_R9, TABLE)
        self.ret = 0x20000100
        mu.mem_write(self.ret, b'\x00\xbf\x00\xbf')
        mu.reg_write(UC_ARM_REG_LR, self.ret | 1)
        self.pc = CODE | 1
        self.done = False
        return self.run([])

    def run(self, keys, idle_ms=0):
        """Press the keys (each followed by its release), run until the
        program waits with nothing to do (idle_ms more of waiting)"""
        for k in keys:
            self.keys += [k, 0]
        self.idle = False
        self.idle_ms = idle_ms
        self.until = self.clock + idle_ms
        self.mu.emu_start(self.pc, self.ret, count=200_000_000)
        pc = self.mu.reg_read(UC_ARM_REG_PC)
        if pc == self.ret:
            self.done = True
        else:
            self.pc = pc | 1
            if not self.idle:
                raise RuntimeError(f'stopped at {pc:#x} (not idle)')
        return self

    def hold(self, key, ms):
        """Hold a key down for ms milliseconds, then release it"""
        self.keys.append(key)
        self.run([], idle_ms=ms)
        self.keys.append(0)
        return self.run([])

    def type(self, text):
        """Type text in EDIT mode, from the letters layer (switching to
        123 and back as needed). '.' is SHIFT . in both layers, as on the
        DB48X overlay; CAPS is SHIFT STK."""
        caps = [K['SHIFT'], K['RDN']]
        keys, num = [], False
        for ch in text:
            if ch == '\n':
                keys.append(K['ENTER']); continue
            if ch == '.':
                keys += [K['SHIFT'], 35]; continue
            lower = ch.lower()
            if lower in LETTERS and not (num and lower in ', ') and num:
                keys.append(K['ADD']); num = False  # (back to small letters)
            if ch.isupper():
                keys += caps
            if lower in LETTERS and not (num and lower in ', '):
                keys.append(LETTERS[lower])
            elif ch in NUMS:
                if not num:
                    keys.append(K['ADD']); num = True
                keys.append(NUMS[ch])
            elif ch in ', ' and num:
                keys.append({',': 35, ' ': 36}[ch])
            else:
                raise ValueError(ch)
            if ch.isupper():
                keys += caps
        if num:
            keys.append(K['ADD'])
        return self.run(keys)

    def word(self, off):
        return struct.unpack('<I', self.mu.mem_read(self.r11() + off, 4))[0]

    def r11(self):
        return self.mu.reg_read(UC_ARM_REG_R11)

    def text(self):
        """The text in the gap buffer"""
        buf, cap, gs, ge = (self.word(o) for o in (24, 28, 32, 36))
        m = bytes(self.mu.mem_read(buf, cap))
        return (m[:gs] + m[ge:]).decode('utf-8', 'replace')

    def cursor(self):
        return self.word(32)

    def image(self):
        im = Image.new('L', (400, 240), 255)
        px = im.load()
        for y in range(240):
            line = self.shown[52 * y + 2:52 * y + 52]
            for x in range(400):
                b = 399 - x
                if not (line[b >> 3] >> (b & 7)) & 1:
                    px[x, y] = 0
        return im

    def save(self, path, scale=2):
        self.image().resize((400 * scale, 240 * scale), Image.NEAREST).save(path)
