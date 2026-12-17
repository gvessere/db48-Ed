#!/usr/bin/env python3
"""The snippets of tools/snippets.py: each one assembles (with DB48x's
assembler, db48asm, and with GNU as, to the same bytes) in a program made
from the `prog` snippet, and a program made of the routines runs in a
Cortex-M4 emulator with a fake DMCP and RPL, with the results checked.
"""
import os
import re
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import gamebuild                    # noqa: E402
import snippets                     # noqa: E402
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_MODE_MCLASS, \
    UC_HOOK_CODE                    # noqa: E402
from unicorn.arm_const import *     # noqa: E402,F403

DB48ASM = os.environ.get('DB48ASM', 'db48asm')
MODEL = os.environ.get('CALC_MODEL', 'dm42n')
RAW = {n: t for n, _, t in snippets.entries()}
SNIP = {n: t.replace(snippets.CURSOR, '') for n, t in RAW.items()}
FAILS = []


def check(name, ok, info=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else '  ' + info))
    if not ok:
        FAILS.append(name)


def is_routine(text):
    """A snippet that is a routine (or definitions) and goes after the
    program, rather than code inside it."""
    for line in text.split('\n'):
        s = line.strip()
        if not s or s.startswith('@'):
            continue
        return bool(re.match(r'^[A-Za-z_]\w*:', line)) or s.startswith('.equ')
    return False


def program(body, routines):
    fpu = '        .fpu fpv4-sp-d16        @ (for GNU as)\n'
    prog = RAW['prog'].replace('        ' + snippets.CURSOR, body, 1)
    assert snippets.CURSOR not in prog
    return fpu + SNIP['keys'] + prog + ''.join(routines)


def db48asm(src):
    with tempfile.TemporaryDirectory() as d:
        open(d + '/s', 'w').write(src)
        r = subprocess.run([DB48ASM, d + '/s', d + '/o'],
                           capture_output=True, text=True)
        if r.returncode:
            return None, r.stderr.strip()
        return open(d + '/o', 'rb').read(), ''


def gnu_as(src):
    with tempfile.TemporaryDirectory() as d:
        code, _ = gamebuild.assemble(src, d, 'snip')
        return code


def assemble(src):
    """Assemble, adding a stub for each label the snippet branches to
    but leaves to the program (quit is there; too_few, ky_up... are not)"""
    stubs = ''
    for _ in range(12):
        code, err = db48asm(src + stubs)
        m = re.search(r'Undefined symbol (\w+)', err)
        if code is not None or not m:
            return code, err, src + stubs
        stubs += f'{m.group(1)}:\n        bx lr\n'
    return None, err, src + stubs


# --------------------------------------------------------- each assembles
DEPS = {'rpl.pushtext': ['str.len'], 'rpl.load': ['str.len'],
        'power.wait': ['key.wait']}
for name, text in sorted(SNIP.items()):
    if name in ('prog', 'keys'):
        continue
    if name == 'dmcp.all':          # instead of prog's DMCP names
        code, err, _ = assemble(text + 'start:\n        bx lr\n')
        check(name, code is not None, err)
        continue
    deps = [SNIP[d] for d in DEPS.get(name, [])]
    if is_routine(text):
        src = program('', [text] + deps)
    else:
        src = program(text, deps)
    code, err, full = assemble(src)
    if code is None:
        check(name, False, err)
        continue
    if re.search(r'#\w+ - \w+', text):
        check(name, True)           # (a length as a forward difference of
        continue                    # labels: GNU as makes the mov wider;
                                    # the run below checks it)
    g = gnu_as(full)                # (GNU as pads the end with a nop)
    same = g[:len(code)] == code and g[len(code):] in (b'', b'\0\xbf')
    check(name, same, 'GNU as gives other bytes')

# ---------------------------------- DMCP names: as dmcp.all has them
ALL = dict(re.findall(r'\.equ (\w+), (\d+)', SNIP['dmcp.all']))
DMCPN = set(ALL)
odd = [(n, v) for t in SNIP.values() for n, v in
       re.findall(r'\.equ (\w+), (\d+)', t)
       if n in DMCPN and ALL[n] != v]
check('DMCP names: the same offsets as dmcp.all', not odd, odd)
check('dmcp.all: 193 functions at least', len(ALL) >= 193, len(ALL))

# ------------------------------------------------------------ it runs
BODY = '''
        bl clear_screen
        movs r0, #10            @ A black rectangle
        movs r1, #20
        movs r2, #100
        movs r3, #50
        movs r12, #1
        bl fill_rect
        movs r0, #30            @ A white pixel in it
        movs r1, #30
        movs r2, #0
        bl pixel
        bl refresh
        bl wait_key             @ Push the key
        rpl PushInteger
        addw r0, r11, #U_BUF    @ "-1234 is 1234" as a text
        ldr r1, =-1234
        bl put_num
        ldr r1, =TXT_IS
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        bl put_str
        movw r1, #1234
        bl put_num
        addw r0, r11, #U_BUF
        bl push_cstr
        movs r0, #7             @ A random number 0..6
        bl random
        rpl PushInteger
        ldr r0, =SRC_LOAD       @ A variable, and one that is not there
        bl load_int
        rpl PushInteger
        ldr r0, =SRC_LOAD2
        bl load_int
        rpl PushInteger
        rpl Depth
        rpl PushInteger
        ldr r0, =SRC_NAME       @ RPL: 1 2 +
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        movs r1, #SRC_NAME_END - SRC_NAME
        rpl Evaluate
        movs r4, #77            @ Quit storing 77
        b store_quit
'''
ROUTINES = ['str.len', 'str.copy', 'str.num', 'scr.clear', 'scr.rect',
            'scr.pixel', 'scr.show', 'key.wait', 'rpl.pushtext', 'rand',
            'rpl.load', 'rpl.store']
EXTRA = '''
TXT_IS:         .asciz " is "
SRC_LOAD2:      .asciz "IFERR 'Gone' RCL THEN DROP 0 END"
SRC_NAME:       .ascii "1 2 +"
SRC_NAME_END:
        .align 2
'''
src = program(BODY, [SNIP[r] for r in ROUTINES] + [EXTRA]).replace(
    "'Best'", "'Score'")
code, err = db48asm(src)
check('run: assembles', code is not None, err)

CPUID = 0x410FC241 if MODEL == 'dm42' else 0x411FD210
DMCP = 0x08000201 if MODEL == 'dm42' else 0x08000301
SDB = 0x10002000 if MODEL == 'dm42' else 0x20000000
FUNCS = {40: 'LINE_ADDR', 52: 'FORCED_REFRESH', 380: 'KEY_EMPTY',
         392: 'KEY_POP', 536: 'SYS_SLEEP', 524: 'CURRENT_MS'}
CODE, LCD, STACK, TABLE, RET = 0x20100000, 0x20180005, 0x20080000, \
    0x30001000, 0x20000100


class Run:
    def __init__(self, code):
        mu = self.mu = Uc(UC_ARCH_ARM, UC_MODE_THUMB | UC_MODE_MCLASS)
        mu.mem_map(0x08000000, 0x10000)
        mu.mem_map(0x20000000, 0x200000)
        mu.mem_map(0x30000000, 0x10000)
        if SDB < 0x20000000:
            mu.mem_map(SDB & ~0xFFFF, 0x10000)
        mu.mem_map(0xE000E000, 0x1000)
        mu.mem_write(0xE000ED00, struct.pack('<I', CPUID))
        mu.mem_write(CODE, code)
        mu.mem_write(LCD - 2, b'\0' * (52 * 241))
        for off in FUNCS:
            mu.mem_write(DMCP - 1 + off, b'\x70\x47')
        mu.hook_add(UC_HOOK_CODE, self.dmcp, begin=DMCP - 1,
                    end=DMCP + 700)
        api = gamebuild.API
        for i in range(len(api)):
            mu.mem_write(0x30000000 + 4 * i, b'\x70\x47\x00\xbf')
            mu.mem_write(TABLE + 4 * i,
                         struct.pack('<I', (0x30000000 + 4 * i) | 1))
        mu.hook_add(UC_HOOK_CODE, self.api, begin=0x30000000,
                    end=0x30000000 + 4 * len(api) - 1)
        mu.mem_write(RET, b'\x00\xbf\x00\xbf')
        mu.reg_write(UC_ARM_REG_SP, STACK)
        mu.reg_write(UC_ARM_REG_R0, TABLE)
        mu.reg_write(UC_ARM_REG_LR, RET | 1)
        self.keys = [26, 0]
        self.stack = []
        self.vars = {'Score': 42}
        self.shown = None
        self.ms = 0
        mu.emu_start(CODE | 1, RET, count=5_000_000)
        self.r0 = mu.reg_read(UC_ARM_REG_R0)

    def dmcp(self, mu, addr, size, ud):
        name = FUNCS[addr - DMCP + 1]
        res = 0
        if name == 'LINE_ADDR':
            res = LCD + 52 * mu.reg_read(UC_ARM_REG_R0)
        elif name == 'FORCED_REFRESH':
            self.shown = bytes(mu.mem_read(LCD, 52 * 240))
        elif name == 'KEY_EMPTY':
            res = 0 if self.keys else 1
        elif name == 'KEY_POP':
            res = self.keys.pop(0) if self.keys else 0
        elif name == 'CURRENT_MS':
            self.ms += 1
            res = self.ms
        mu.reg_write(UC_ARM_REG_R0, res & 0xFFFFFFFF)

    def api(self, mu, addr, size, ud):
        name = gamebuild.API[(addr - 0x30000000) // 4]
        r0, r1 = (mu.reg_read(r) for r in (UC_ARM_REG_R0, UC_ARM_REG_R1))
        res = 0
        if name == 'Depth':
            res = len(self.stack)
        elif name == 'PushInteger':
            self.stack.append(struct.unpack('<i', struct.pack('<I', r0))[0])
        elif name == 'PopInteger':
            if self.stack and isinstance(self.stack[-1], int):
                mu.mem_write(r0, struct.pack('<i', self.stack.pop()))
            else:
                res = 1
        elif name == 'PushText':
            self.stack.append(bytes(mu.mem_read(r0, r1)).decode())
        elif name == 'Evaluate':
            src = bytes(mu.mem_read(r0, r1)).decode()
            m = re.fullmatch(r"IFERR '(\w+)' RCL THEN DROP (\d+) END", src)
            if m:
                self.stack.append(self.vars.get(m.group(1), int(m.group(2))))
            elif src == '1 2 +':
                self.stack.append(3)
            elif re.fullmatch(r"'\w+' STO", src):
                self.vars[src.split("'")[1]] = self.stack.pop()
            else:
                raise RuntimeError('rpl: ' + src)
        else:
            raise RuntimeError('unexpected API ' + name)
        mu.reg_write(UC_ARM_REG_R0, res)

    def black(self, x, y):
        b = 399 - x
        return not (self.shown[52 * y + (b >> 3)] >> (b & 7)) & 1


if code is not None:
    r = Run(code)
    check('run: returns 0', r.r0 == 0, str(r.r0))
    st = r.stack
    check("run: stack", len(st) == 7 and st[0] == 26
          and st[1] == '-1234 is 1234' and 0 <= st[2] <= 6
          and st[3:] == [42, 0, 5, 3], str(st))
    check('run: stored', r.vars.get('Score') == 77, str(r.vars))
    check('run: screen', r.shown is not None and r.black(10, 20)
          and r.black(109, 69) and not r.black(110, 69)
          and not r.black(9, 20) and not r.black(30, 30)
          and r.black(31, 30) and not r.black(200, 200))

print('FAILED:', ' '.join(FAILS) if FAILS else 'none')
sys.exit(1 if FAILS else 0)
