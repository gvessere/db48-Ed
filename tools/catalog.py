"""The cheat sheet shown by the editor's catalog and on its help line.

One entry per mnemonic accepted by DB48x's ASM (src/assembler.cc), plus
the directives, the rpl API and a few notes. Each entry is
(name, syntax, description). The help line shows "name syntax", the
catalog also shows the description (wrapped), then the details of
tools/catdetail.py. Keep syntax under about 36 characters and descriptions
under about 120. All in EdARM.bin: these in its first part (in memory),
the details after it (read one entry at a time).

Notation: Rd destination, Rn first operand, Rm second, Rt transferred,
Op2 = Rm{, shift #n} or #imm (modified immediate), {s} sets flags,
{c} condition (eq ne cs cc mi pl vs vc hi ls ge lt gt le).
"""

INSTR = [
# Data processing
('adc', 'adc{s} Rd, Rn, Op2', 'Add with carry: Rd = Rn + Op2 + C. Use for 64-bit adds after adds.'),
('add', 'add{s} Rd, Rn, Op2', 'Add: Rd = Rn + Op2. adds sets flags. Rn may be sp or pc.'),
('addw', 'addw Rd, Rn, #imm12', 'Add a 12-bit immediate (0-4095), any value, no flags.'),
('adr', 'adr Rd, label', 'Address of a label (pc-relative, +-4095). Target word-aligned for the 16-bit form.'),
('and', 'and{s} Rd, Rn, Op2', 'Bitwise AND: Rd = Rn & Op2.'),
('asr', 'asr{s} Rd, Rm, #n|Rs', 'Arithmetic shift right (sign kept): Rd = Rm >> n.'),
('bfc', 'bfc Rd, #lsb, #width', 'Bit field clear: zero width bits of Rd starting at lsb.'),
('bfi', 'bfi Rd, Rn, #lsb, #width', 'Bit field insert: low width bits of Rn into Rd at lsb.'),
('bic', 'bic{s} Rd, Rn, Op2', 'Bit clear: Rd = Rn & ~Op2.'),
('clz', 'clz Rd, Rm', 'Count leading zeros (32 if Rm is 0).'),
('cmn', 'cmn Rn, Op2', 'Compare negative: flags of Rn + Op2.'),
('cmp', 'cmp Rn, Op2', 'Compare: flags of Rn - Op2. Then b{c} or it.'),
('eor', 'eor{s} Rd, Rn, Op2', 'Exclusive OR: Rd = Rn ^ Op2.'),
('lsl', 'lsl{s} Rd, Rm, #n|Rs', 'Logical shift left: Rd = Rm << n.'),
('lsr', 'lsr{s} Rd, Rm, #n|Rs', 'Logical shift right (zeros in): Rd = Rm >> n.'),
('mov', 'mov{s} Rd, Op2', 'Move a register or modified immediate. movs r0, #0-255 is 16-bit.'),
('movt', 'movt Rd, #imm16', 'Set the top 16 bits of Rd, keep the low half. Pair with movw.'),
('movw', 'movw Rd, #imm16', 'Load a 16-bit immediate (0-65535), clear the top half.'),
('mvn', 'mvn{s} Rd, Op2', 'Move NOT: Rd = ~Op2. mvn r0, #0 gives -1.'),
('neg', 'neg{s} Rd, Rm', 'Negate: Rd = 0 - Rm (rsbs Rd, Rm, #0).'),
('orn', 'orn{s} Rd, Rn, Op2', 'Bitwise OR NOT: Rd = Rn | ~Op2.'),
('orr', 'orr{s} Rd, Rn, Op2', 'Bitwise OR: Rd = Rn | Op2.'),
('rbit', 'rbit Rd, Rm', 'Reverse the 32 bits of Rm.'),
('rev', 'rev Rd, Rm', 'Reverse byte order (endianness swap of a word).'),
('rev16', 'rev16 Rd, Rm', 'Reverse the bytes of each halfword.'),
('revsh', 'revsh Rd, Rm', 'Reverse bytes of the low halfword and sign-extend.'),
('ror', 'ror{s} Rd, Rm, #n|Rs', 'Rotate right.'),
('rrx', 'rrx{s} Rd, Rm', 'Rotate right by one through the carry flag.'),
('rsb', 'rsb{s} Rd, Rn, Op2', 'Reverse subtract: Rd = Op2 - Rn. rsb r0, r0, #0 negates.'),
('sbc', 'sbc{s} Rd, Rn, Op2', 'Subtract with carry: Rd = Rn - Op2 - !C.'),
('sbfx', 'sbfx Rd, Rn, #lsb, #width', 'Signed bit field extract: width bits at lsb, sign-extended.'),
('sub', 'sub{s} Rd, Rn, Op2', 'Subtract: Rd = Rn - Op2. subs sets flags.'),
('subw', 'subw Rd, Rn, #imm12', 'Subtract a 12-bit immediate (0-4095), no flags.'),
('sxtb', 'sxtb Rd, Rm{, ror #8|16|24}', 'Sign-extend the low byte to 32 bits.'),
('sxth', 'sxth Rd, Rm{, ror #8|16|24}', 'Sign-extend the low halfword to 32 bits.'),
('teq', 'teq Rn, Op2', 'Test equivalence: flags of Rn ^ Op2.'),
('tst', 'tst Rn, Op2', 'Test bits: flags of Rn & Op2. tst r0, #1 ; bne odd.'),
('ubfx', 'ubfx Rd, Rn, #lsb, #width', 'Unsigned bit field extract: width bits at lsb, zero-extended.'),
('uxtb', 'uxtb Rd, Rm{, ror #8|16|24}', 'Zero-extend the low byte (Rd = Rm & 255).'),
('uxth', 'uxth Rd, Rm{, ror #8|16|24}', 'Zero-extend the low halfword (Rd = Rm & 65535).'),
# Multiply and divide
('mla', 'mla Rd, Rn, Rm, Ra', 'Multiply-accumulate: Rd = Ra + Rn * Rm (low 32 bits).'),
('mls', 'mls Rd, Rn, Rm, Ra', 'Multiply-subtract: Rd = Ra - Rn * Rm.'),
('mul', 'mul{s} Rd, Rn, Rm', 'Multiply, low 32 bits: Rd = Rn * Rm.'),
('sdiv', 'sdiv Rd, Rn, Rm', 'Signed divide: Rd = Rn / Rm, rounded toward 0. Rm = 0 gives 0.'),
('smlal', 'smlal RdLo, RdHi, Rn, Rm', 'Signed 64-bit multiply-accumulate: RdHi:RdLo += Rn * Rm.'),
('smull', 'smull RdLo, RdHi, Rn, Rm', 'Signed 64-bit multiply: RdHi:RdLo = Rn * Rm.'),
('udiv', 'udiv Rd, Rn, Rm', 'Unsigned divide: Rd = Rn / Rm. Rm = 0 gives 0.'),
('umlal', 'umlal RdLo, RdHi, Rn, Rm', 'Unsigned 64-bit multiply-accumulate: RdHi:RdLo += Rn * Rm.'),
('umull', 'umull RdLo, RdHi, Rn, Rm', 'Unsigned 64-bit multiply: RdHi:RdLo = Rn * Rm.'),
# Memory
('ldm', 'ldm Rn{!}, {Rlist}', 'Load multiple, increment after (ldmia, ldmfd). ! writes the address back.'),
('ldmdb', 'ldmdb Rn{!}, {Rlist}', 'Load multiple, decrement before (ldmea).'),
('ldr', 'ldr Rt, [Rn{, #off}] | =value', 'Load word. [Rn, #o]! pre-index, [Rn], #o post, [Rn, Rm, lsl #2]. ldr Rt, =v uses the literal pool.'),
('ldrb', 'ldrb Rt, [Rn{, #off}]', 'Load byte, zero-extended. Same addressing as ldr.'),
('ldrd', 'ldrd Rt, Rt2, [Rn{, #off}]', 'Load two words (offset multiple of 4, +-1020).'),
('ldrh', 'ldrh Rt, [Rn{, #off}]', 'Load halfword, zero-extended.'),
('ldrsb', 'ldrsb Rt, [Rn{, #off}]', 'Load byte, sign-extended.'),
('ldrsh', 'ldrsh Rt, [Rn{, #off}]', 'Load halfword, sign-extended.'),
('pop', 'pop {Rlist}', 'Pop registers from the stack. pop {r4, pc} returns.'),
('push', 'push {Rlist}', 'Push registers on the stack. Keep sp 8-byte aligned for calls.'),
('stm', 'stm Rn{!}, {Rlist}', 'Store multiple, increment after (stmia, stmea).'),
('stmdb', 'stmdb Rn{!}, {Rlist}', 'Store multiple, decrement before (stmfd).'),
('str', 'str Rt, [Rn{, #off}]', 'Store word. Same addressing as ldr.'),
('strb', 'strb Rt, [Rn{, #off}]', 'Store the low byte.'),
('strd', 'strd Rt, Rt2, [Rn{, #off}]', 'Store two words.'),
('strh', 'strh Rt, [Rn{, #off}]', 'Store the low halfword.'),
# Branches
('b', 'b{c} label', 'Branch. b{c} is +-1 MB (+-254 bytes narrow); in an it block use b.w.'),
('bkpt', 'bkpt #imm8', 'Breakpoint. Stops the processor: avoid on the calculator.'),
('bl', 'bl label', 'Branch with link: call, return address in lr (+-16 MB).'),
('blx', 'blx Rm', 'Call the address in Rm (bit 0 set for Thumb). Used for DMCP and the API.'),
('bx', 'bx Rm', 'Branch to Rm. bx lr returns.'),
('cbnz', 'cbnz Rn, label', 'Branch forward 0-126 bytes if Rn != 0. Low registers only, not in it.'),
('cbz', 'cbz Rn, label', 'Branch forward 0-126 bytes if Rn == 0. Low registers only, not in it.'),
('it', 'it{x{y{z}}} c', 'If-then: next 1-4 instructions conditional. t = same cond, e = opposite: ite eq ; moveq ; movne.'),
('nop', 'nop', 'No operation.'),
('svc', 'svc #imm8', 'Supervisor call.'),
('udf', 'udf #imm8', 'Undefined instruction (always faults).'),
('rpl', 'rpl Name', 'Call the DB48x native API entry Name through r9: ldr.w ip, [r9, #4n] ; blx ip. Keep r9 intact.'),
# Floating point
('vabs', 'vabs.f32 Sd, Sm', 'Floating-point absolute value.'),
('vadd', 'vadd.f32 Sd, Sn, Sm', 'Floating-point add.'),
('vcmp', 'vcmp.f32 Sd, Sm|#0', 'Compare, then vmrs APSR_nzcv, fpscr to use the flags.'),
('vcmpe', 'vcmpe.f32 Sd, Sm|#0', 'Compare, exception on NaN.'),
('vcvt', 'vcvt.s32.f32 Sd, Sm', 'Convert: .s32.f32 / .u32.f32 float to integer (toward 0), .f32.s32 / .f32.u32 back.'),
('vdiv', 'vdiv.f32 Sd, Sn, Sm', 'Floating-point divide.'),
('vfma', 'vfma.f32 Sd, Sn, Sm', 'Fused multiply-add: Sd += Sn * Sm (one rounding).'),
('vfms', 'vfms.f32 Sd, Sn, Sm', 'Fused multiply-subtract: Sd -= Sn * Sm.'),
('vldr', 'vldr Sd, [Rn{, #off}]', 'Load a float (offset multiple of 4, +-1020).'),
('vmla', 'vmla.f32 Sd, Sn, Sm', 'Multiply-accumulate: Sd += Sn * Sm.'),
('vmls', 'vmls.f32 Sd, Sn, Sm', 'Multiply-subtract: Sd -= Sn * Sm.'),
('vmov', 'vmov Sd, Rt | Rt, Sn | Sd, #f', 'Move between core and FP registers, or a float immediate.'),
('vmrs', 'vmrs Rt|APSR_nzcv, fpscr', 'Read FPSCR; APSR_nzcv copies the FP flags for b{c}.'),
('vmsr', 'vmsr fpscr, Rt', 'Write FPSCR.'),
('vmul', 'vmul.f32 Sd, Sn, Sm', 'Floating-point multiply.'),
('vneg', 'vneg.f32 Sd, Sm', 'Floating-point negate.'),
('vnmul', 'vnmul.f32 Sd, Sn, Sm', 'Negated multiply: Sd = -(Sn * Sm).'),
('vpop', 'vpop {Slist}', 'Pop FP registers (save s16-s31 if you use them).'),
('vpush', 'vpush {Slist}', 'Push FP registers.'),
('vsqrt', 'vsqrt.f32 Sd, Sm', 'Square root.'),
('vstr', 'vstr Sd, [Rn{, #off}]', 'Store a float.'),
('vsub', 'vsub.f32 Sd, Sn, Sm', 'Floating-point subtract.'),
]

# The DSP extension (ARMv7E-M): grouped descriptions
def _dsp():
    out = []
    par = [('sadd16', 'signed add'), ('ssub16', 'signed subtract'),
           ('sasx', 'signed add top, subtract bottom (exchanged)'),
           ('ssax', 'signed subtract top, add bottom (exchanged)')]
    for pre, what in (('s', 'GE flags'), ('q', 'saturating'), ('sh', 'halving'),
                      ('u', 'GE flags'), ('uq', 'unsigned saturating'),
                      ('uh', 'unsigned halving')):
        for op, lanes, desc in (('add16', '2x16', 'add'), ('sub16', '2x16', 'subtract'),
                                ('asx', '2x16', 'add top / sub bottom, halves exchanged'),
                                ('sax', '2x16', 'sub top / add bottom, halves exchanged'),
                                ('add8', '4x8', 'add'), ('sub8', '4x8', 'subtract')):
            kind = {'s': 'signed', 'q': 'signed', 'sh': 'signed', 'u': 'unsigned',
                    'uq': 'unsigned', 'uh': 'unsigned'}[pre]
            out.append((pre + op, pre + op + ' Rd, Rn, Rm',
                        f'SIMD {lanes}-bit {kind} {desc} ({what}).'))
    out += [
        ('qadd', 'qadd Rd, Rm, Rn', 'Saturating add (signed 32-bit, sets Q).'),
        ('qsub', 'qsub Rd, Rm, Rn', 'Saturating subtract: Rd = sat(Rm - Rn).'),
        ('qdadd', 'qdadd Rd, Rm, Rn', 'Rd = sat(Rm + sat(2 * Rn)).'),
        ('qdsub', 'qdsub Rd, Rm, Rn', 'Rd = sat(Rm - sat(2 * Rn)).'),
        ('sel', 'sel Rd, Rn, Rm', 'Select each byte from Rn or Rm by the GE flags.'),
        ('usad8', 'usad8 Rd, Rn, Rm', 'Sum of absolute differences of 4 unsigned bytes.'),
        ('usada8', 'usada8 Rd, Rn, Rm, Ra', 'usad8 plus accumulate: Rd = Ra + sum|Rn.b - Rm.b|.'),
        ('smmul', 'smmul Rd, Rn, Rm', 'Top 32 bits of the signed 64-bit product.'),
        ('smmulr', 'smmulr Rd, Rn, Rm', 'smmul, rounded.'),
        ('smmla', 'smmla Rd, Rn, Rm, Ra', 'Ra + top 32 bits of Rn * Rm.'),
        ('smmlar', 'smmlar Rd, Rn, Rm, Ra', 'smmla, rounded.'),
        ('smmls', 'smmls Rd, Rn, Rm, Ra', 'Ra - top 32 bits of Rn * Rm.'),
        ('smmlsr', 'smmlsr Rd, Rn, Rm, Ra', 'smmls, rounded.'),
        ('smuad', 'smuad Rd, Rn, Rm', 'Dual 16x16 multiply, add the products.'),
        ('smuadx', 'smuadx Rd, Rn, Rm', 'smuad with Rm halves exchanged.'),
        ('smusd', 'smusd Rd, Rn, Rm', 'Dual 16x16 multiply, bottom product minus top.'),
        ('smusdx', 'smusdx Rd, Rn, Rm', 'smusd with Rm halves exchanged.'),
        ('smlad', 'smlad Rd, Rn, Rm, Ra', 'Ra + both 16x16 products.'),
        ('smladx', 'smladx Rd, Rn, Rm, Ra', 'smlad with Rm halves exchanged.'),
        ('smlsd', 'smlsd Rd, Rn, Rm, Ra', 'Ra + bottom product - top product.'),
        ('smlsdx', 'smlsdx Rd, Rn, Rm, Ra', 'smlsd with Rm halves exchanged.'),
        ('smlald', 'smlald RdLo, RdHi, Rn, Rm', '64-bit accumulate of both 16x16 products.'),
        ('smlaldx', 'smlaldx RdLo, RdHi, Rn, Rm', 'smlald with Rm halves exchanged.'),
        ('smlsld', 'smlsld RdLo, RdHi, Rn, Rm', '64-bit accumulate of bottom minus top product.'),
        ('smlsldx', 'smlsldx RdLo, RdHi, Rn, Rm', 'smlsld with Rm halves exchanged.'),
        ('umaal', 'umaal RdLo, RdHi, Rn, Rm', 'RdHi:RdLo = Rn * Rm + RdLo + RdHi (unsigned).'),
        ('sxtb16', 'sxtb16 Rd, Rm{, ror #n}', 'Sign-extend bytes 0 and 2 to two halfwords.'),
        ('uxtb16', 'uxtb16 Rd, Rm{, ror #n}', 'Zero-extend bytes 0 and 2 to two halfwords.'),
        ('sxtab', 'sxtab Rd, Rn, Rm{, ror #n}', 'Rd = Rn + sign-extended byte of Rm.'),
        ('sxtah', 'sxtah Rd, Rn, Rm{, ror #n}', 'Rd = Rn + sign-extended halfword of Rm.'),
        ('sxtab16', 'sxtab16 Rd, Rn, Rm{, ror #n}', 'Add sign-extended bytes 0 and 2 of Rm to the halves of Rn.'),
        ('uxtab', 'uxtab Rd, Rn, Rm{, ror #n}', 'Rd = Rn + zero-extended byte of Rm.'),
        ('uxtah', 'uxtah Rd, Rn, Rm{, ror #n}', 'Rd = Rn + zero-extended halfword of Rm.'),
        ('uxtab16', 'uxtab16 Rd, Rn, Rm{, ror #n}', 'Add zero-extended bytes 0 and 2 of Rm to the halves of Rn.'),
        ('pkhbt', 'pkhbt Rd, Rn, Rm{, lsl #n}', 'Pack: bottom half of Rn, top half of shifted Rm.'),
        ('pkhtb', 'pkhtb Rd, Rn, Rm{, asr #n}', 'Pack: top half of Rn, bottom half of shifted Rm.'),
        ('ssat', 'ssat Rd, #n, Rm{, shift}', 'Saturate signed to n bits (1-32).'),
        ('usat', 'usat Rd, #n, Rm{, shift}', 'Saturate unsigned to n bits (0-31).'),
        ('ssat16', 'ssat16 Rd, #n, Rm', 'Saturate both signed halfwords to n bits.'),
        ('usat16', 'usat16 Rd, #n, Rm', 'Saturate both halfwords unsigned to n bits.'),
    ]
    for x in ('bb', 'bt', 'tb', 'tt'):
        out.append(('smul' + x, f'smul{x} Rd, Rn, Rm', f'16x16 signed multiply of halves ({x[0]} of Rn, {x[1]} of Rm).'))
        out.append(('smla' + x, f'smla{x} Rd, Rn, Rm, Ra', f'Ra + 16x16 product ({x[0]} of Rn, {x[1]} of Rm).'))
        out.append(('smlal' + x, f'smlal{x} RdLo, RdHi, Rn, Rm', f'64-bit accumulate of a 16x16 product ({x}).'))
    for x in ('b', 't'):
        out.append(('smulw' + x, f'smulw{x} Rd, Rn, Rm', f'Top 32 bits of Rn * {x} half of Rm (32x16).'))
        out.append(('smlaw' + x, f'smlaw{x} Rd, Rn, Rm, Ra', f'Ra + top 32 bits of Rn * {x} half of Rm.'))
    return out

ALIASES = [
('ldmia', 'ldmia Rn{!}, {Rlist}', 'Same as ldm.'),
('ldmfd', 'ldmfd Rn{!}, {Rlist}', 'Same as ldm (pop from a full descending stack).'),
('ldmea', 'ldmea Rn{!}, {Rlist}', 'Same as ldmdb.'),
('stmia', 'stmia Rn{!}, {Rlist}', 'Same as stm.'),
('stmea', 'stmea Rn{!}, {Rlist}', 'Same as stm.'),
('stmfd', 'stmfd Rn{!}, {Rlist}', 'Same as stmdb (push on a full descending stack).'),
]

DIRECTIVES = [
('.align', '.align n', 'Align to 2^n bytes (pad with zeros). .balign takes bytes.'),
('.ascii', '.ascii "text"', 'Text bytes, no terminating zero. \\n \\t \\" \\\\ escapes.'),
('.asciz', '.asciz "text"', 'Text bytes plus a zero (also .string).'),
('.balign', '.balign bytes', 'Align to a number of bytes.'),
('.byte', '.byte v, v, ...', 'Bytes.'),
('.end', '.end', 'End of the source: the rest is ignored.'),
('.equ', '.equ NAME, expr', 'Define a constant (also .set, or NAME = expr).'),
('.float', '.float 1.5, ...', 'Single-precision floats (also .single).'),
('.hword', '.hword v, ...', 'Halfwords (also .short, .2byte).'),
('.ltorg', '.ltorg', 'Place pending ldr =value literals here (also .pool). Needed every 4 KB of code.'),
('.space', '.space n{, fill}', 'Reserve n bytes (also .skip, .zero).'),
('.word', '.word v, label, ...', 'Words (also .long, .4byte). Labels are offsets from the start.'),
('.thumb', '.syntax unified', 'Accepted and ignored: .thumb .syntax .text .global .type .cpu .fpu .arch ...'),
]

API = [
('Version', 'ldr r0, [r9, #0]', 'Word 0 of the API table: the API version (ReadFile... 2, SelectNewFile 3, ReadFileAt 4).'),
('Depth', 'rpl Depth -> r0', 'Number of objects on the RPL stack.'),
('PushInteger', 'r0 = int32 ; rpl PushInteger', 'Push a signed integer. r0 = 0 if done, 1 on error.'),
('PopInteger', 'r0 = &int32 ; rpl PopInteger', 'Pop level 1 as a signed 32-bit integer into [r0].'),
('PushUnsigned', 'r0 = uint32 ; rpl PushUnsigned', 'Push an unsigned integer.'),
('PushReal', 'r0 = &double ; rpl PushReal', 'Push the double at [r0] as a decimal number.'),
('PopReal', 'r0 = &double ; rpl PopReal', 'Pop a real number as a double into [r0].'),
('PushFloat', 'r0 = &float ; rpl PushFloat', 'Push the float at [r0].'),
('PopFloat', 'r0 = &float ; rpl PopFloat', 'Pop a real number as a float into [r0].'),
('PushText', 'r0 = addr, r1 = len ; rpl PushText', 'Push len bytes at r0 as a text.'),
('PopText', 'r0 = buf, r1 = &len ; rpl PopText', 'Pop a text: copies up to [r1] bytes into buf, [r1] = full length.'),
('Evaluate', 'r0 = src, r1 = len ; rpl Evaluate', 'Parse and run RPL source, e.g. "DUP *". 0 if no error. STO/PURGE move the code: only as a tail call.'),
('Error', 'r0 = message ; rpl Error', 'Set the error message (zero-terminated). Then return non-zero.'),
('Interrupted', 'rpl Interrupted', 'r0 = 1 if EXIT was pressed (and sets the error).'),
('ReadFile', 'r0=name r1=lvl r2=off r3=&len', 'Read a DATA file into the text at stack level r1, from byte r2: [r3] = room in, file size out. API 2.'),
('WriteFile', 'r0=name r1=lvl r2=off r3=len', 'Write r3 bytes of the text at level r1, from byte r2, to a DATA file. API 2.'),
('Assemble', 'r0=lvl r1=off r2=len r3=err', 'Assemble source in the text at level r0. r3 = 64-byte buffer: check only, error there; 0: push the code. API 2.'),
('SelectFile', 'r0=title r1=dir r2=ext r3=name', 'The file screen: name (64 bytes) = the file chosen, 0 if done. dir e.g. "/data", ext ".txt". API 2.'),
('SelectNewFile', 'r0=title r1=dir r2=ext r3=name', 'As SelectFile, with an entry to name a new file (ext added if none). API 3.'),
('ReadFileAt', 'r0=name r1=lvl r2=off r3=args', 'As ReadFile, from byte args[0] of the file: args[1] = room in, file size out. API 4.'),
]

NOTES = [
('@', '@ comment  // comment', 'Comments run to the end of the line. ; separates statements.'),
('cond', 'eq ne cs/hs cc/lo mi pl', 'Conditions: vs vc hi ls ge lt gt le al. Suffix: addeq, addseq, beq.'),
('regs', 'r0-r12 sp lr pc', 'Aliases ip=r12 fp=r11 sl=r10 sb=r9. AAPCS: r0-r3, r12 scratch; r4-r11 saved.'),
('imm', '#imm  Op2', 'Modified immediates: a byte shifted, or 0x00XY00XY 0xXY00XY00 0xXYXYXYXY. Else ldr =v or movw/movt.'),
('shift', 'Rm, lsl #n', 'Op2 shifts: lsl lsr asr ror #n, rrx.'),
('.w', 'add.w / b.w / ldr.n', '.w forces the 32-bit encoding, .n the 16-bit one.'),
]


def entries():
    """All entries, sorted by name (case-insensitive), names unique."""
    allv = INSTR + _dsp() + ALIASES + DIRECTIVES + API + NOTES
    seen, out = set(), []
    for e in allv:
        k = e[0].lower()
        if k in seen:
            raise SystemExit('catalog: duplicate ' + e[0])
        seen.add(k)
        out.append(e)
    out.sort(key=lambda e: e[0].lower().encode())
    return out


def category(name):
    if name.startswith('.'):
        return 1
    if name[0].isupper():
        return 2
    if name in ('@', 'cond', 'regs', 'imm', 'shift', '.w'):
        return 3
    return 0
