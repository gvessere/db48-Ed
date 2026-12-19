"""The catalog's longer descriptions: paragraphs shown after an entry's
one-line description (which the help line shows alone), scrolled with F5
and F6 in the catalog. In EdARM.bin after its first part: Ed reads an
entry's when it shows it (ReadFileAt), not into memory with the rest.

Each paragraph is under 190 bytes (Ed unpacks one at a time into 192
bytes). Plain ASCII. Flags: N negative, Z zero, C carry, V overflow.
The assembler picks a 16-bit encoding when it can and a 32-bit one
otherwise; .n and .w force one.
"""

# Shared paragraphs
OP2 = ('Op2 is a register, a shifted register (r1, lsl #2) or an immediate. '
       'Immediates must be modified immediates (see imm): a byte rotated, or '
       'a repeated byte pattern.')
FLAGS_LOGIC = ('With s: N and Z from the result, C from the shifter (when Op2 '
               'is shifted), V unchanged.')
FLAGS_ARITH = ('With s: N and Z from the result, C the unsigned carry out '
               '(for a subtraction: 1 if no borrow), V the signed overflow.')
NARROW = ('16 bits needs r0-r7, and the s form outside an it block (no s '
          'inside one); otherwise the 32-bit encoding is used.')
EXT_ROT = ('The optional ror #8, #16 or #24 rotates Rm first, to pick another '
           'byte or halfword: uxtb r0, r1, ror #8 takes bits 8-15.')
LDST_ADDR = ('Addressing: [Rn] ; [Rn, #off] (0-4095 up, 0-255 down) ; '
             '[Rn, #off]! adds off to Rn first ; [Rn], #off after ; '
             '[Rn, Rm{, lsl #0-3}].')
LDM_LIST = ('The registers are stored lowest number at the lowest address, '
            'whatever their order in the list. Rlist may hold ranges: '
            '{r4-r7, lr}.')
FP_REGS = ('The FPU (FPv4-SP) has single precision only: s0-s31 (.f32). '
           'AAPCS: s0-s15 scratch, s16-s31 to be saved by the code that '
           'uses them.')
FP_NAN = ('Results follow IEEE 754: overflow gives an infinity, invalid '
          'operations a NaN, no fault. Default rounding: to nearest.')
DIV0 = ('There is no fault on division by zero on the calculator: the '
        'result is 0. Test the divisor first when 0 is possible.')
MUL64 = ('RdLo gets bits 0-31 and RdHi bits 32-63. RdLo and RdHi must be '
         'different registers. No flags.')

D = {
# ---------------------------------------------------------------------------
# Data processing
'adc': [
    'Adds Op2 and the carry flag to Rn. The carry is the C left by an '
    'earlier adds, adcs, cmp... so adc chains additions wider than 32 bits.',
    '64-bit add of r1:r0 and r3:r2: adds r0, r0, r2 ; adc r1, r1, r3.',
    FLAGS_ARITH, OP2],
'add': [
    'Rd = Rn + Op2, modulo 2^32: the same bits for signed and unsigned '
    'numbers. add r0, r1 means add r0, r0, r1.',
    FLAGS_ARITH,
    'Immediates: a modified immediate, or use addw for any 0-4095. '
    'add Rd, sp, #n and add sp, #n (n a multiple of 4) have 16-bit forms.',
    NARROW],
'addw': [
    'A 32-bit encoding with a plain 12-bit immediate: any value 0-4095, '
    'where add only takes modified immediates (addw r0, r1, #1000).',
    'It never sets flags and cannot shift. Rn may be sp or pc: addw r0, '
    'pc, #8 is an address (adr does that for labels).'],
'adr': [
    'Rd = the address of a label, computed from pc, so the code works '
    'wherever it is loaded. Use it to reach tables and texts in the code.',
    'The 16-bit form reaches 0-1020 bytes forward, from a word-aligned '
    'pc, to a word-aligned label (.align 2). Otherwise the 32-bit form, '
    'up to 4095 bytes either way.',
    'Example: adr r0, msg ; rpl Error ... msg: .asciz "Oops".'],
'and': [
    'Each bit of Rd is 1 where both Rn and Op2 have a 1. Use it to keep '
    'some bits: and r0, r0, #0xFF keeps the low byte.',
    FLAGS_LOGIC,
    'To clear bits, bic is often shorter; to test bits without '
    'keeping the result, tst.', NARROW],
'asr': [
    'Shifts right, copying the sign bit into the top: a signed divide by '
    '2^n rounded toward minus infinity (-7 asr 1 is -4, not -3).',
    'n is 1-32 (#32 gives 0 or -1), or a register Rs: its low byte '
    'counts. With s, C is the last bit shifted out.',
    'asr is also an Op2 shift: add r0, r1, r2, asr #4.'],
'bfc': [
    'Clears width bits of Rd, from bit lsb up; the other bits stay. '
    'bfc r0, #8, #4 clears bits 8-11.',
    'lsb is 0-31 and width 1-(32-lsb). No flags.'],
'bfi': [
    'Copies the low width bits of Rn into Rd at bit lsb; the other bits '
    'of Rd stay. bfi r0, r1, #8, #4 puts r1 bits 0-3 into r0 bits 8-11.',
    'Packs a field into a word. To read one back: ubfx or sbfx. No flags.'],
'bic': [
    'Rd = Rn AND NOT Op2: clears in Rn the bits set in Op2. '
    'bic r0, r0, #3 clears the two low bits (rounds down to a multiple of 4).',
    FLAGS_LOGIC, NARROW],
'clz': [
    'Counts the zero bits above the highest 1: 0 for a negative number, '
    '31 for 1, 32 for 0.',
    'Bit length of r1: clz r0, r1 ; rsb r0, r0, #32. Normalising: '
    'lsl by the clz moves the top bit to bit 31. No flags.'],
'cmn': [
    'Sets the flags as adds would for Rn + Op2, and keeps no result. '
    'It compares Rn with -Op2: cmn r0, #1 tests whether r0 is -1.',
    'Then a conditional branch or an it block uses the flags.'],
'cmp': [
    'Sets the flags as subs would for Rn - Op2, and keeps no result. '
    'Nothing else changes.',
    'After cmp r0, r1: eq ne equal or not; unsigned hi hs lo ls; '
    'signed gt ge lt le. Example: cmp r0, #10 ; bge big.',
    'The 16-bit form needs a low register and #0-255, or two registers.'],
'eor': [
    'Each bit of Rd is 1 where Rn and Op2 differ: eor r0, r0, #1 flips '
    'bit 0; eor r0, r1, r1 is 0.',
    'Swap two registers without a third: eor r0, r0, r1 ; eor r1, r1, r0 '
    '; eor r0, r0, r1.', FLAGS_LOGIC, NARROW],
'lsl': [
    'Shifts left by n, zeros entering at the bottom: a multiply by 2^n '
    '(modulo 2^32).',
    'n is 0-31, or a register Rs whose low byte counts (32 and more give '
    '0). With s, C is the last bit shifted out.',
    'lsl is also an Op2 shift, often free: add r0, r1, r2, lsl #2 is '
    'r1 + 4 * r2 (an index of words).'],
'lsr': [
    'Shifts right by n, zeros entering at the top: an unsigned divide by '
    '2^n.', 'n is 1-32 (#32 gives 0), or a register Rs whose low byte '
    'counts. With s, C is the last bit shifted out.',
    'Take a field: lsr r0, r1, #8 ; and r0, r0, #0xFF (or ubfx r0, r1, '
    '#8, #8).'],
'mov': [
    'Copies Op2 into Rd. mov r0, r1 copies a register; mov r0, #imm '
    'loads a modified immediate (see imm).',
    'Other constants: movw (0-65535), movw plus movt (any 32 bits), mvn '
    '(the inverted value), or ldr r0, =value.',
    'movs r0, #0-255 (low register, outside it) is 16 bits. mov with a '
    'shift (mov r0, r1, lsl #2) is lsl.', FLAGS_LOGIC],
'movt': [
    'Writes the 16-bit value into bits 16-31 of Rd; bits 0-15 stay. '
    'No flags.',
    'Any 32-bit constant in two instructions: movw r0, #0x5678 ; movt '
    'r0, #0x1234 gives 0x12345678.'],
'movw': [
    'Loads 0-65535 into Rd, clearing bits 16-31. 32 bits, no flags.',
    'Use it for constants mov cannot encode, such as 1000 or 0x1234. '
    'Add movt for the top half.'],
'mvn': [
    'Rd = NOT Op2, every bit flipped. mvn r0, #0 is -1 (0xFFFFFFFF); '
    'mvn r0, r1 gives -r1 - 1.',
    'Loads constants mov cannot: mvn r0, #0xFF is 0xFFFFFF00.',
    FLAGS_LOGIC],
'neg': [
    'Rd = -Rm (two\'s complement). The same instruction as rsb Rd, Rm, #0.',
    'With s (negs): the flags of 0 - Rm; C is 1 only when Rm is 0. '
    '-0x80000000 stays 0x80000000 and sets V.'],
'orn': [
    'Rd = Rn OR NOT Op2. orn r0, r0, #0xFF sets every bit but the low '
    'byte; orn r0, r1, r1 is -1.', FLAGS_LOGIC,
    '32-bit only (Thumb has no 16-bit orn).'],
'orr': [
    'Each bit of Rd is 1 where Rn or Op2 has a 1: sets bits. '
    'orr r0, r0, #0x80 sets bit 7.',
    'Combine fields: orr r0, r0, r1, lsl #8 puts r1 above the low byte.',
    FLAGS_LOGIC, NARROW],
'rbit': [
    'Bit 0 becomes bit 31, bit 1 bit 30, and so on. No flags.',
    'With clz it counts trailing zeros: rbit r0, r1 ; clz r0, r0 (32 '
    'for 0).'],
'rev': [
    'Swaps the bytes of a word: 0x11223344 becomes 0x44332211. No flags.',
    'The Cortex-M4 is little-endian: rev reads big-endian data, such as '
    'network numbers or some file formats.'],
'rev16': [
    'Swaps the two bytes of each halfword: 0x11223344 becomes '
    '0x22114433. No flags.',
    'For two big-endian 16-bit values held in one word.'],
'revsh': [
    'Swaps the two low bytes, then sign-extends: 0x000012F0 gives '
    '0xFFFFF012. No flags.',
    'Reads a signed big-endian halfword after ldrh.'],
'ror': [
    'Rotates right: the bits shifted out at the bottom enter at the top. '
    'ror r0, r0, #8 moves the low byte to the top.',
    'n is 1-31, or a register Rs (its low byte, modulo 32). With s, C is '
    'bit 31 of the result. Rotate left by n: ror by 32 - n.'],
'rrx': [
    'Shifts right by one, the carry flag entering at bit 31. With s, the '
    'bit shifted out becomes C.',
    'Shift a 64-bit value right: lsrs r1, r1, #1 ; rrx r0, r0.'],
'rsb': [
    'Rd = Op2 - Rn: subtract with the operands reversed, useful with an '
    'immediate. rsb r0, r0, #100 gives 100 - r0; rsb r0, r0, #0 negates.',
    FLAGS_ARITH,
    'With a shift it multiplies: rsb r0, r1, r1, lsl #4 is r1 * 15.'],
'sbc': [
    'Rd = Rn - Op2 - (1 - C): subtracts the borrow left by an earlier '
    'subs. Chains subtractions wider than 32 bits.',
    '64-bit r1:r0 - r3:r2: subs r0, r0, r2 ; sbc r1, r1, r3.',
    FLAGS_ARITH],
'sbfx': [
    'Takes width bits of Rn from bit lsb, puts them at the bottom of Rd '
    'and extends their top bit: a signed field.',
    'sbfx r0, r1, #4, #8 reads bits 4-11 of r1 as -128..127. No flags.'],
'sub': [
    'Rd = Rn - Op2, modulo 2^32. sub r0, #1 means sub r0, r0, #1.',
    FLAGS_ARITH,
    'subs Rd, Rn, #0 copies and compares with 0 in one. Immediates: a '
    'modified immediate, or subw for 0-4095. sub sp, #n reserves room.',
    NARROW],
'subw': [
    'Subtracts any 0-4095 (sub only takes modified immediates). 32 bits, '
    'never sets flags.',
    'Rn may be sp: subw sp, sp, #1000 reserves 1000 bytes of stack.'],
'sxtb': [
    'Rd = the low byte of Rm, bit 7 copied into bits 8-31: 0x80 gives '
    '-128 (0xFFFFFF80). No flags.', EXT_ROT,
    'Loading a signed byte from memory: ldrsb does both.'],
'sxth': [
    'Rd = the low halfword of Rm, bit 15 copied into bits 16-31: 0x8000 '
    'gives -32768. No flags.', EXT_ROT],
'teq': [
    'Sets N and Z from Rn XOR Op2, keeps no result. eq: Rn equals Op2. '
    'C from the shifter, V unchanged.',
    'teq r0, r1 ; bmi differ tests whether two numbers have different '
    'signs. 32-bit only.'],
'tst': [
    'Sets N and Z from Rn AND Op2, keeps no result: are any of these bits '
    'set? ne: at least one is.',
    'tst r0, #1 ; bne odd. tst r0, #0x80000000 is the sign. C from the '
    'shifter, V unchanged.'],
'ubfx': [
    'Takes width bits of Rn from bit lsb and puts them at the bottom of '
    'Rd, the rest 0: an unsigned field.',
    'ubfx r0, r1, #8, #8 is (r1 >> 8) & 0xFF in one instruction. '
    'lsb 0-31, width 1-(32-lsb). No flags.'],
'uxtb': [
    'Rd = the low byte of Rm, bits 8-31 cleared (as and #0xFF). No flags.',
    EXT_ROT, 'The 16-bit form needs r0-r7 and no rotation.'],
'uxth': [
    'Rd = the low halfword of Rm, bits 16-31 cleared. and cannot encode '
    '#0xFFFF, so this is the usual way. No flags.', EXT_ROT],
# ---------------------------------------------------------------------------
# Multiply and divide
'mla': [
    'Multiplies Rn by Rm and adds Ra: the low 32 bits. Signed and '
    'unsigned give the same low bits. No flags.',
    'Index into rows: mla r0, r1, r2, r3 is r3 + r1 * r2 (base + row * '
    'size).'],
'mls': [
    'Rd = Ra - Rn * Rm, low 32 bits. No flags.',
    'The remainder after a division: udiv r2, r0, r1 ; mls r3, r2, r1, '
    'r0 gives r3 = r0 mod r1.'],
'mul': [
    'The low 32 bits of Rn * Rm (the same for signed and unsigned). '
    'mul r0, r1 means mul r0, r0, r1. One cycle.',
    'For all 64 bits of the product: smull or umull. muls (16-bit, low '
    'registers, Rd = Rm) sets N and Z only.'],
'sdiv': [
    'Signed division, the quotient rounded toward zero: -7 / 2 is -3. '
    'Takes 2-12 cycles. No flags.', DIV0,
    'The remainder: mls (it has the sign of Rn). -0x80000000 / -1 gives '
    '-0x80000000.'],
'smlal': [
    'Multiplies Rn by Rm as signed numbers into 64 bits and adds them to '
    'the 64-bit RdHi:RdLo.', MUL64,
    'For sums of products that overflow 32 bits (dot products, '
    'fixed-point filters).'],
'smull': [
    'All 64 bits of a signed Rn * Rm.', MUL64,
    'Fixed point: with numbers scaled by 2^16, smull r0, r1, r2, r3 then '
    'lsr r0, #16 ; orr r0, r0, r1, lsl #16 is the scaled product.'],
'udiv': [
    'Unsigned division, the quotient rounded down: 7 / 2 is 3. 2-12 '
    'cycles. No flags.', DIV0,
    'The remainder: udiv r2, r0, r1 ; mls r3, r2, r1, r0. Dividing by '
    'a power of 2: lsr is faster.'],
'umlal': [
    'Multiplies Rn by Rm as unsigned numbers into 64 bits and adds them '
    'to RdHi:RdLo.', MUL64,
    'Building multi-word products: each partial product added to a '
    'running 64-bit sum.'],
'umull': [
    'All 64 bits of an unsigned Rn * Rm.', MUL64,
    'Divide by a constant: umull with a reciprocal, RdHi is the '
    'quotient (scaled). Or a 32x32 to 64-bit product for big numbers.'],
# ---------------------------------------------------------------------------
# Memory
'ldm': [
    'Loads consecutive words from the address in Rn into the listed '
    'registers, from Rn up. With !, Rn then points past the last word.',
    LDM_LIST,
    'ldm r0!, {r1-r4} reads 16 bytes and moves r0 on: copying blocks. '
    'A list with pc returns or jumps.'],
'ldmdb': [
    'Loads the words just below the address in Rn: the last register '
    'from Rn - 4, the others below. With !, Rn ends at the lowest one.',
    LDM_LIST, 'Reads back what stmia wrote, from its end. 32 bits.'],
'ldr': [
    'Loads the 32-bit word at an address. The address should be a '
    'multiple of 4 (unaligned works, more slowly, except for ldm and ldrd).',
    LDST_ADDR,
    'ldr r0, =value loads any constant or label address: it goes into a '
    'literal pool at the end of the code or at the next .ltorg (4 KB reach).',
    'ldr r0, label reads a word of the code (pc-relative). The 16-bit '
    'forms: low registers with [Rn, #0-124], or [sp, #0-1020].'],
'ldrb': [
    'Loads one byte, bits 8-31 cleared (0-255). Any address.',
    LDST_ADDR,
    'Reading a text: ldrb r1, [r0], #1 takes the next character and '
    'moves r0 on. For a signed byte: ldrsb.'],
'ldrd': [
    'Loads two words: Rt from the address, Rt2 from 4 bytes higher. The '
    'address must be a multiple of 4.',
    'Offsets: a multiple of 4 in -1020..1020; [Rn, #off]! and [Rn], #off '
    'work too. Rt and Rt2 must differ. Reads 64-bit values.'],
'ldrh': [
    'Loads a halfword (2 bytes), bits 16-31 cleared (0-65535). The '
    'address should be even.', LDST_ADDR,
    'UTF-16 or 16-bit tables. For signed halfwords: ldrsh.'],
'ldrsb': [
    'Loads a byte and sign-extends it: 0x80-0xFF read as -128..-1.',
    LDST_ADDR],
'ldrsh': [
    'Loads a halfword and sign-extends it: -32768..32767.', LDST_ADDR],
'pop': [
    'Loads the listed registers from the stack (sp up) and moves sp past '
    'them: ldmia sp!, {list}. The lowest register comes from the lowest '
    'address.',
    'pop {r4-r7, pc} restores what push {r4-r7, lr} saved and returns '
    'in one: the usual end of a function.',
    'The 16-bit form takes r0-r7 and pc. Pop exactly what was pushed.'],
'push': [
    'Stores the listed registers below sp and moves sp down: stmdb sp!, '
    '{list}. 4 bytes each.',
    'push {r4-r7, lr} at the start of a function saves the registers it '
    'will change (AAPCS: r4-r11 must be kept) and its return address.',
    'Keep sp a multiple of 8 before a bl or an rpl call: push an even '
    'number of registers. The 16-bit form takes r0-r7 and lr.'],
'stm': [
    'Stores the listed registers to consecutive words from the address '
    'in Rn up. With !, Rn then points past the last word.',
    LDM_LIST, 'stm r0!, {r1-r4} writes 16 bytes and moves r0 on.'],
'stmdb': [
    'Stores the listed registers just below the address in Rn, the last '
    'one at Rn - 4. With !, Rn ends at the lowest: a push on any stack.',
    LDM_LIST],
'str': [
    'Stores the 32-bit Rt at an address (a multiple of 4 is fastest).',
    LDST_ADDR,
    'Rt may not be pc. str r0, [r1, #4]! stores at r1 + 4 and leaves r1 '
    'there. Writing into the code object itself works (it is in RAM).'],
'strb': [
    'Stores the low byte of Rt; the other 3 bytes of memory are '
    'untouched. Any address.', LDST_ADDR,
    'Building a text: strb r2, [r0], #1 stores a character and moves on.'],
'strd': [
    'Stores Rt at the address and Rt2 4 bytes higher. The address must '
    'be a multiple of 4.',
    'Offsets: a multiple of 4 in -1020..1020, with ! or post-index too.'],
'strh': [
    'Stores the low halfword of Rt (2 bytes). The address should be '
    'even.', LDST_ADDR],
# ---------------------------------------------------------------------------
# Branches
'b': [
    'Jumps to the label. b{c} jumps only if the condition holds: '
    'cmp r0, #0 ; beq zero.',
    'Reach: b is 16 bits up to 2 KB, b{c} up to 256 bytes; otherwise 32 '
    'bits (b up to 16 MB, b{c} 1 MB). The assembler widens as needed.',
    'A conditional branch inside an it block must be its last '
    'instruction.'],
'bkpt': [
    'Stops the processor for a debugger. On the calculator, with none '
    'attached, it faults (the calculator resets).',
    'Do not use it in a program to be run.'],
'bl': [
    'Calls the code at the label: lr = the address after the bl (with '
    'bit 0 set), then jumps. The code returns with bx lr or pop {.., pc}.',
    'bl changes lr: a function that calls others saves lr first (push '
    '{r4, lr}). 32 bits, +-16 MB.',
    'AAPCS: arguments in r0-r3, the result in r0 (r1 too for 64 bits); '
    'r0-r3 and r12 may be changed by the callee.'],
'blx': [
    'Calls the address in Rm: lr = the return address, then jumps. Bit 0 '
    'of Rm must be 1 (Thumb); on the Cortex-M4 0 faults.',
    'Function pointers: DMCP calls (ldr r3, =ADDRESS ; blx r3) and the '
    'DB48x API (rpl does ldr ip, [r9, #4n] ; blx ip).',
    '16 bits.'],
'bx': [
    'Jumps to the address in Rm (bit 0 set for Thumb). No link.',
    'bx lr returns from a function that did not save lr. A jump table: '
    'ldr r1, [r2, r0, lsl #2] then bx r1 (the table holding addresses + 1).'],
'cbnz': [
    'If Rn is not zero, jumps forward to the label; flags untouched. '
    'A test and branch in 16 bits.',
    'Only r0-r7, only forward, 4-130 bytes from it. Not inside an it '
    'block. Otherwise: cmp Rn, #0 ; bne label.'],
'cbz': [
    'If Rn is zero, jumps forward to the label; flags untouched.',
    'Only r0-r7, only forward, 4-130 bytes from it. Not inside an it '
    'block. Typical: bl func ; cbz r0, ok (r0 = 0 for success).'],
'it': [
    'Makes the next 1-4 instructions conditional. it eq: the next one '
    'runs only if eq. Each extra t (then) or e (else) adds one: itte.',
    't instructions take the condition, e ones the opposite, and each '
    'must be written with its condition: ite gt ; movgt r0, #1 ; movle '
    'r0, #0.',
    'In the block, 16-bit arithmetic does not set flags (add, not adds). '
    'A branch, if any, must come last. cbz and it itself are not allowed.'],
'nop': [
    'Does nothing for one cycle. Pads or keeps an alignment; not '
    'reliable as a delay (the processor may skip it).'],
'svc': [
    'Supervisor call: an exception for the operating system. DMCP does '
    'not use it for its API: call its functions with blx.',
    'Avoid it in calculator programs.'],
'udf': [
    'Always faults (an undefined instruction), which resets the '
    'calculator. Marks code that must never be reached.'],
'rpl': [
    'A call to the DB48x native API, by name: r9 holds the address of '
    'its table, so rpl Name is ldr.w ip, [r9, #4n] ; blx ip.',
    'Arguments in r0-r3 as the entry\'s syntax shows; most return 0 '
    'for success. Like any call, r0-r3, r12 and lr may change.',
    'Keep r9 intact for the whole program, and sp a multiple of 8. The '
    'entries are in the catalog (rpl API, F4).'],
# ---------------------------------------------------------------------------
# Floating point
'vabs': ['Sd = |Sm|: clears the sign bit. Also for infinities and NaN.',
         FP_REGS],
'vadd': ['Sd = Sn + Sm, rounded to single precision (about 7 digits). '
         'One cycle.', FP_NAN, FP_REGS],
'vcmp': [
    'Compares Sd with Sm (or 0), setting the FPU\'s own flags. Then '
    'vmrs APSR_nzcv, fpscr copies them so that b{c} and it can use them.',
    'After that: eq equal ; gt ge greater ; mi less (lt: less or '
    'unordered) ; vs unordered (a NaN). Example: vcmp.f32 s0, #0 ; vmrs APSR_nzcv, fpscr '
    '; blt neg.'],
'vcmpe': [
    'As vcmp, but a NaN operand also raises the Invalid Operation '
    'exception flag in FPSCR (no fault on the calculator).',
    'Then vmrs APSR_nzcv, fpscr as for vcmp.'],
'vcvt': [
    'vcvt.s32.f32 Sd, Sm: float to signed integer, rounded toward 0, '
    'saturated. .u32.f32 to unsigned. The integer stays in an S register.',
    'vcvt.f32.s32 Sd, Sm: an integer in Sm to float (.f32.u32 '
    'unsigned). Move integers between r and s registers with vmov.',
    'int to float: vmov s0, r0 ; vcvt.f32.s32 s0, s0. Back: vcvt.s32.f32 '
    's0, s0 ; vmov r0, s0.'],
'vdiv': ['Sd = Sn / Sm, rounded. 14 cycles; multiplying by a reciprocal '
         'is faster in loops.', FP_NAN],
'vfma': ['Sd = Sd + Sn * Sm with a single rounding at the end: more '
         'accurate than vmul then vadd. Sd is read and written.',
         'For polynomials (Horner) and dot products.'],
'vfms': ['Sd = Sd - Sn * Sm, a single rounding. Sd is read and written.'],
'vldr': [
    'Loads a float (32 bits) from memory into Sd. The address must be a '
    'multiple of 4.',
    'Offsets: a multiple of 4, -1020..1020. vldr s0, label reads one '
    'from the code (pc-relative): put the constant in a .float.'],
'vmla': ['Sd = Sd + Sn * Sm, rounded twice (after the multiply and the '
         'add); vfma rounds once.'],
'vmls': ['Sd = Sd - Sn * Sm, rounded twice; vfms rounds once.'],
'vmov': [
    'vmov Sd, Rt and vmov Rt, Sn copy the 32 bits unchanged between a '
    'core and an FP register: no conversion (vcvt converts).',
    'vmov Sd, Sm copies between FP registers. vmov.f32 Sd, #f loads a '
    'simple constant: +-(16..31)/16 * 2^(-3..4), such as 1.0, 0.5, 10.0.',
    'Other constants: vldr from a .float, or ldr r0, =bits then vmov.',
    FP_REGS],
'vmrs': [
    'Reads FPSCR, the FPU\'s status and control word, into Rt: '
    'exception flags (bits 0-7), rounding mode (22-23), flags N Z C V '
    '(28-31).',
    'vmrs APSR_nzcv, fpscr copies just N Z C V to the core flags: needed '
    'after vcmp before a conditional branch.'],
'vmsr': [
    'Writes Rt to FPSCR: set the rounding mode (bits 22-23: 0 nearest, 1 '
    'up, 2 down, 3 toward zero) or clear the exception flags.',
    'Restore the old value before returning: DB48x and DMCP expect the '
    'default.'],
'vmul': ['Sd = Sn * Sm, rounded. One cycle.', FP_NAN],
'vneg': ['Sd = -Sm: flips the sign bit (also of 0, infinities, NaN).'],
'vnmul': ['Sd = -(Sn * Sm), rounded once.'],
'vpop': [
    'Loads consecutive S registers from the stack and moves sp up: '
    'vpop {s16-s19}. The list is one range.',
    'Pop exactly what vpush saved, in a function that uses s16-s31.'],
'vpush': [
    'Stores consecutive S registers below sp and moves sp down: vpush '
    '{s16-s19}. The list is one range.',
    'AAPCS: a function that changes s16-s31 saves them first. Keep sp a '
    'multiple of 8 (push an even number).'],
'vsqrt': ['Sd = the square root of Sm, rounded. 14 cycles. Negative '
          'gives a NaN (and the Invalid flag).'],
'vstr': [
    'Stores Sd (32 bits) to memory. The address must be a multiple of 4.',
    'Offsets: a multiple of 4, -1020..1020.'],
'vsub': ['Sd = Sn - Sm, rounded. One cycle.', FP_NAN],
# ---------------------------------------------------------------------------
# DSP (those not generated)
'qadd': [
    'Signed 32-bit add that sticks at the limits instead of wrapping: '
    'above 0x7FFFFFFF gives 0x7FFFFFFF, below -0x80000000 gives that.',
    'A saturation sets the Q flag (sticky, in APSR); the other flags stay.',
    'Note the operand order: qadd Rd, Rm, Rn is Rm + Rn.'],
'qsub': ['Signed 32-bit Rm - Rn, saturated at the limits; sets Q if it '
         'saturated.'],
'qdadd': ['Doubles Rn (saturating), adds it to Rm (saturating). Sets Q '
          'if either saturated.', 'For fixed-point Q31 products.'],
'qdsub': ['Doubles Rn (saturating), subtracts it from Rm (saturating). '
          'Sets Q if either saturated.'],
'sel': [
    'Builds Rd byte by byte: where GE bit k is 1, byte k from Rn, '
    'otherwise from Rm.',
    'The GE flags come from the SIMD adds and subtracts (sadd8, usub8, '
    '...): usub8 r2, r0, r1 ; sel r2, r0, r1 is the byte-wise maximum.'],
'usad8': [
    'Adds the absolute differences of the 4 byte pairs of Rn and Rm, as '
    'unsigned bytes: a value 0-1020.',
    'Image and pattern matching: compares 4 pixels at a time.'],
'usada8': ['Ra + the sum of the absolute differences of the 4 byte '
           'pairs of Rn and Rm (as usad8): accumulates over a loop.'],
'smmul': ['The top 32 bits of the signed 64-bit Rn * Rm, the low bits '
          'dropped (rounded down).',
          'Q31 fixed point: a fraction times a fraction (doubled).'],
'smmulr': ['As smmul, but rounded to nearest: adds 0x80000000 before '
           'taking the top 32 bits.'],
'smmla': ['Ra + the top 32 bits of the signed product Rn * Rm (rounded '
          'down). No flags.'],
'smmlar': ['As smmla, rounded to nearest.'],
'smmls': ['Ra - the top 32 bits of the signed product Rn * Rm. No '
          'flags.'],
'smmlsr': ['As smmls, rounded to nearest.'],
'smuad': ['Rd = Rn.bottom * Rm.bottom + Rn.top * Rm.top, each half a '
          'signed 16-bit number. Q set on overflow.',
          'Two multiplies of a 16-bit dot product at once.'],
'smuadx': ['Rd = Rn.bottom * Rm.top + Rn.top * Rm.bottom (Rm\'s halves '
           'exchanged). Complex products.'],
'smusd': ['Rd = Rn.bottom * Rm.bottom - Rn.top * Rm.top (signed halves). '
          'The real part of a complex product.'],
'smusdx': ['Rd = Rn.bottom * Rm.top - Rn.top * Rm.bottom.'],
'smlad': ['Rd = Ra + Rn.bottom * Rm.bottom + Rn.top * Rm.top (signed '
          'halves). Q set on overflow.',
          'A 16-bit dot product loop, two terms an instruction.'],
'smladx': ['Rd = Ra + Rn.bottom * Rm.top + Rn.top * Rm.bottom.'],
'smlsd': ['Rd = Ra + Rn.bottom * Rm.bottom - Rn.top * Rm.top.'],
'smlsdx': ['Rd = Ra + Rn.bottom * Rm.top - Rn.top * Rm.bottom.'],
'smlald': ['RdHi:RdLo += Rn.bottom * Rm.bottom + Rn.top * Rm.top '
           '(signed halves), a 64-bit sum that cannot overflow in practice.'],
'smlaldx': ['RdHi:RdLo += Rn.bottom * Rm.top + Rn.top * Rm.bottom.'],
'smlsld': ['RdHi:RdLo += Rn.bottom * Rm.bottom - Rn.top * Rm.top.'],
'smlsldx': ['RdHi:RdLo += Rn.bottom * Rm.top - Rn.top * Rm.bottom.'],
'umaal': [
    'RdHi:RdLo = Rn * Rm + RdLo + RdHi, all unsigned. The result always '
    'fits in 64 bits.',
    'The core of big-number multiplication: product plus carry-in plus '
    'the digit already there.'],
'sxtb16': ['Sign-extends byte 0 of Rm into bits 0-15 of Rd and byte 2 '
           'into bits 16-31.', EXT_ROT],
'uxtb16': ['Zero-extends byte 0 of Rm into bits 0-15 of Rd and byte 2 '
           'into bits 16-31: unpacks bytes for 16-bit SIMD.', EXT_ROT],
'sxtab': ['Rd = Rn + the sign-extended low byte of Rm (after the '
          'optional rotation).', EXT_ROT],
'sxtah': ['Rd = Rn + the sign-extended low halfword of Rm.', EXT_ROT],
'sxtab16': ['Each half of Rd = that half of Rn + a sign-extended byte '
            'of Rm (byte 0 for the bottom, byte 2 for the top).'],
'uxtab': ['Rd = Rn + the low byte of Rm, zero-extended: adds a byte '
          'index to a base.', EXT_ROT],
'uxtah': ['Rd = Rn + the low halfword of Rm, zero-extended.', EXT_ROT],
'uxtab16': ['Each half of Rd = that half of Rn + a zero-extended byte '
            'of Rm (byte 0 for the bottom, byte 2 for the top).'],
'pkhbt': ['Rd bits 0-15 = Rn bits 0-15, bits 16-31 = the top half of Rm '
          'after lsl #n (0-31).',
          'pkhbt r0, r1, r2, lsl #16 joins two halfwords: r1 low, r2 high.'],
'pkhtb': ['Rd bits 16-31 = Rn bits 16-31, bits 0-15 = the bottom half of '
          'Rm after asr #n (1-32).'],
'ssat': [
    'Clamps the signed value of Rm (shifted first, if a shift is given: '
    'lsl #0-31 or asr #1-31) to n bits: -2^(n-1) .. 2^(n-1) - 1.',
    'ssat r0, #8, r1 keeps r1 within -128..127. Sets Q if it clamped.'],
'usat': [
    'Clamps the signed value of Rm (optionally shifted) to 0 .. 2^n - 1: '
    'negatives become 0.',
    'usat r0, #8, r1 gives a 0-255 pixel value. Sets Q if it clamped.'],
'ssat16': ['Clamps each signed halfword of Rm to n bits (1-16). Sets Q '
           'if any clamped.'],
'usat16': ['Clamps each signed halfword of Rm to 0 .. 2^n - 1 (n 0-15). '
           'Sets Q if any clamped.'],
# ---------------------------------------------------------------------------
# Aliases
'ldmia': ['ia: increment after, the default. Loads from Rn up.'],
'ldmfd': ['fd: a full descending stack, where sp points at the last '
          'item and grows down: popping loads from it up, as ldmia.'],
'ldmea': ['ea: an empty ascending stack: popping reads below Rn, as '
          'ldmdb.'],
'stmia': ['Stores from Rn up (increment after).'],
'stmea': ['ea: an empty ascending stack: pushing stores from Rn up, as '
          'stmia.'],
'stmfd': ['fd: a full descending stack: pushing stores below Rn, as '
          'stmdb. push is stmfd sp!.'],
# ---------------------------------------------------------------------------
# Directives
'.align': [
    'Pads with zeros until the address is a multiple of 2^n: .align 2 for '
    'words (4 bytes), .align 3 for 8.',
    'Put it before .word tables read with ldr, and before labels reached '
    'by the 16-bit adr or ldr Rt, label. Text and bytes need none.'],
'.ascii': [
    'The characters as bytes, UTF-8 for others. Escapes: \\n newline, '
    '\\t tab, \\r return, \\0 zero; \\ before any other character keeps it: \\" \\\\.',
    'Without a zero at the end: give the length yourself, or use .asciz '
    'for zero-terminated texts.'],
'.asciz': [
    'The characters followed by a zero byte: the text format of the '
    'API\'s Error, Evaluate names, and most C-like routines.',
    'msg: .asciz "Hello" ; then adr r0, msg (after a .align 2 if adr is '
    'the 16-bit one).'],
'.balign': ['Pads with zeros to a multiple of the given number of bytes '
            '(a power of 2): .balign 4 is .align 2.'],
'.byte': [
    'Bytes, separated by commas: numbers 0-255 (or -128..127), '
    'characters such as \'A\', expressions of constants.',
    'Tables of small values: read them with ldrb.'],
'.end': ['Ends the source: the assembler ignores what follows, which can '
         'hold notes or old code.'],
'.equ': [
    'Gives a name to a value, used anywhere a number is: .equ SIZE, 64 '
    'then mov r0, #SIZE. It takes no room in the code.',
    'Expressions: + - * / % << >> & | ^ ~ ! and parentheses, with '
    'numbers, other names and labels (label differences give sizes).'],
'.float': [
    'Single-precision floats, 4 bytes each: .float 1.5, -2e-3. Read them '
    'with vldr (align them with .align 2).'],
'.hword': ['16-bit values, 2 bytes each (little-endian). Read with ldrh '
           'or ldrsh; keep them at even addresses.'],
'.ltorg': [
    'Emits here the constants waiting from ldr Rt, =value. Without it '
    'they go at the end of the code.',
    'ldr reaches its constant only 4 KB away: in a long program put a '
    '.ltorg every few KB, after an unconditional branch or a pop {.., '
    'pc} so that it is never executed.'],
'.space': ['Reserves n bytes, zeros or the fill byte: buffers and '
           'variables inside the code (it is in RAM and can be written).'],
'.word': [
    '32-bit values, 4 bytes each, little-endian. A label gives its '
    'offset from the start of the code, not an address.',
    'For an address at run time add the code\'s own: with base: on its '
    'first line, adr r2, base ; ldr r0, [r1] ; add r0, r0, r2.'],
'.thumb': ['These directives come from GNU as sources: the code is '
           'always Thumb-2, unified syntax, for the Cortex-M4 with FPU, '
           'so Ed\'s assembler accepts and skips them.'],
# ---------------------------------------------------------------------------
# The rpl API
'Version': [
    'The first word of the table r9 points to. Check it before using an '
    'entry added later: ldr r0, [r9] ; cmp r0, #2 ; blt old.'],
'Depth': ['Takes no argument; r0 = how many objects. The program\'s '
          'arguments are among them, from level 1 up.'],
'PushInteger': [
    'Makes a DB48x integer from r0 (signed) and pushes it. Returns 1 if '
    'memory ran out (an error is set).'],
'PopInteger': [
    'r0 = where to write the 32-bit result. Takes level 1 off the stack '
    'if it converts to a 32-bit integer.',
    'Returns 0 for success, 1 for an error (wrong type, empty stack): '
    'the error is set, so returning non-zero shows it.'],
'PushUnsigned': ['As PushInteger, r0 read as unsigned (0..4294967295).'],
'PushReal': ['r0 = the address of an 8-byte double (keep it 8-byte '
             'aligned, on the stack: sub sp, #8). Pushes a decimal '
             'number, 0 for success.'],
'PopReal': ['r0 = where to write an 8-byte double. Takes a real or an '
            'integer off level 1; 0 for success.',
            'The FPU is single precision: doubles are for passing values, '
            'compute in s registers after vcvt... or use integers.'],
'PushFloat': ['r0 = the address of a 4-byte float. Pushes it as a '
              'decimal number; 0 for success.'],
'PopFloat': ['r0 = where to write a 4-byte float. Takes level 1 off the '
             'stack; 0 for success. Then vldr s0, [r0].'],
'PushText': ['r0 = the bytes (UTF-8), r1 = how many (no zero needed). '
             'Pushes a new text; 0 for success.'],
'PopText': [
    'r0 = a buffer, r1 = the address of its size. Takes the text off '
    'level 1, copies at most that many bytes, writes the full length.',
    'No zero is added: store one yourself if needed. A longer text is '
    'cut, but its length tells how much room was needed.'],
'Evaluate': [
    'r0 = RPL source, r1 = its length. Runs it as if typed, on the same '
    'stack: "2 3 +", "\'X\' RCL", "PURGE"... 0 for success, else an error.',
    'The code may be moved by memory changes during it (STO, PURGE, '
    'big objects): call it last, as a tail call (pop then b), or only '
    'with commands that do not store.'],
'Error': ['r0 = a zero-terminated message. DB48x shows it when the '
          'program returns non-zero: movs r0, #1 ; pop {r4, pc}.'],
'Interrupted': ['Call it in long loops: if EXIT was pressed it returns '
                '1 and sets the error "Interrupted"; return non-zero then.'],
'ReadFile': [
    'r0 = a file name in the DATA folder, r1 = the stack level of a text '
    'to read into, r2 = the byte of that text to start at, r3 = &len.',
    'len in: the room there; out: the file size. Reads at most the room, '
    'always from the start of the file. len 0 only asks the size.',
    'Make room first with a text of the right size (PushText of spaces, '
    'or Evaluate). 0 for success.'],
'WriteFile': [
    'r0 = a file name in the DATA folder, r1 = the level of a text, '
    'r2 = its first byte to write, r3 = how many. Replaces the file.',
    '0 for success, 1 with the error set (no room on the disk, name not '
    'allowed).'],
'Assemble': [
    'r0 = the stack level of a text holding assembler source, r1 = the '
    'byte it starts at, r2 = its length.',
    'r3 = a 64-byte buffer: only checks, and writes the first error '
    'there (line and message), or empty. r3 = 0: pushes the code object.'],
'SelectFile': [
    'Shows the calculator\'s file screen in dir, listing names ending in '
    'ext. The name chosen (at most 64 bytes, with its folder) goes to r3.',
    'r0 = the title. 0 if a file was chosen, else 1 (EXIT).'],
'ReadFileAt': [
    'r3 points to two words: the byte of the file to start from, then '
    'the room (in) and the file\'s size (out). Reads at most the room, '
    'less near the end, none past it.',
    'Reads part of a big file into a small buffer, a record at a time. '
    'Older DB48x: check Version is 4 first, or ReadFile from the start.'],
'SelectNewFile': ['As SelectFile, with a line to type a new name: ext '
                  'is added if the name has none. For "save as".'],
# ---------------------------------------------------------------------------
# Notes
'@': [
    '@ and // start a comment, to the end of the line; /* */ is not '
    'accepted. ; puts two statements on one line: push {lr} ; bl f.',
    'Labels end with a colon: loop: subs r0, #1 ; bne loop. A label may '
    'stand alone on its line.'],
'cond': [
    'eq Z=1 equal ; ne Z=0 ; cs/hs C=1 unsigned >= ; cc/lo C=0 unsigned < '
    '; mi N=1 negative ; pl N=0 ; vs V=1 overflow ; vc V=0.',
    'hi C=1 and Z=0 unsigned > ; ls unsigned <= ; ge N=V signed >= ; '
    'lt N!=V signed < ; gt Z=0 and N=V signed > ; le signed <= ; al always.',
    'Outside an it block only branches take a condition (beq). Inside, '
    'every instruction does (moveq). Add s before it: addseq.'],
'regs': [
    'r0-r3: arguments and results, changed by calls. r4-r11: kept by '
    'calls (save them if you use them). r12 (ip): scratch.',
    'sp (r13) the stack, lr (r14) the return address, pc (r15) the '
    'current instruction + 4.',
    'In Ed\'s programs r9 holds the rpl API: keep it. 16-bit '
    'instructions mostly reach only r0-r7.'],
'imm': [
    'A modified immediate is an 8-bit value rotated (0xFF000000, 0x3FC), '
    'or one byte repeated as 0x00XY00XY, 0xXY00XY00 or 0xXYXYXYXY.',
    'Not encodable (1000, 0x12345678): addw/subw for 0-4095 when adding, '
    'movw (0-65535), movw with movt, mvn of the inverse, or ldr Rt, =value.',
    'Numbers: 42, -1, 0x2A, 0b101010, 0o52, \'A\', \'\\n\', and .equ names.'],
'shift': [
    'Many instructions shift Op2 for free: add r0, r1, r2, lsl #2 is '
    'r1 + r2 * 4. lsl #0-31, lsr and asr #1-32, ror #1-31, rrx.',
    'Shifting by a register is only in lsl/lsr/asr/ror themselves: lsl '
    'r0, r1, r2.'],
'.w': [
    'add.w forces the 32-bit encoding, add.n the 16-bit one (an error if '
    'it does not fit). Without either the assembler picks 16 bits when '
    'it can.',
    'Rarely needed: to keep code the same size between builds, or to '
    'align a table.'],
}


def details(name, syntax, desc):
    """The paragraphs after desc for the entry: those above, or those
    the DSP groups share (see dsp_details)."""
    if name in D:
        return D[name]
    return dsp_details(name)


def dsp_details(name):
    """Shared paragraphs for the generated SIMD and halfword multiplies."""
    lanes8 = name.endswith('8')
    simd = [(p, o) for p in ('s', 'q', 'sh', 'u', 'uq', 'uh')
            for o in ('add16', 'sub16', 'asx', 'sax', 'add8', 'sub8')
            if name == p + o]
    if simd:
        pre = simd[0][0]
        how = {
            's': 'The results wrap. Each lane sets its GE flags (result '
                 '>= 0), which sel uses.',
            'u': 'The results wrap. Each lane sets its GE flags (a carry '
                 'out, or no borrow), which sel uses.',
            'q': 'Each result sticks at the lane\'s signed limits instead '
                 'of wrapping. No flags.',
            'uq': 'Each result sticks at 0 or the lane\'s maximum instead '
                  'of wrapping. No flags.',
            'sh': 'Each result is halved (shifted right one), so it '
                  'never overflows: an average. No flags.',
            'uh': 'Each result is halved (shifted right one), so it '
                  'never overflows: an average. No flags.',
        }[pre]
        lanes = ('Rn and Rm are read as 4 separate bytes, lane k = bits '
                 '8k..8k+7, each lane computed on its own.' if lanes8 else
                 'Rn and Rm are read as two halfwords, bottom = bits 0-15 '
                 'and top = bits 16-31, each computed on its own.')
        out = [lanes, how]
        if name.endswith(('asx', 'sax')):
            out.append('asx: top = Rn.top + Rm.bottom, bottom = Rn.bottom '
                       '- Rm.top. sax: top = Rn.top - Rm.bottom, bottom = '
                       'Rn.bottom + Rm.top.')
        return out
    if name.startswith(('smul', 'smla')) and name[-2:] in ('bb', 'bt', 'tb',
                                                           'tt'):
        out = ['b takes bits 0-15, t bits 16-31, each as a signed 16-bit '
               'number; the first letter for Rn, the second for Rm.']
        if name.startswith('smlal'):
            out.append('The 32-bit product is added to the 64-bit '
                       'RdHi:RdLo. No flags.')
        elif name.startswith('smla'):
            out.append('Rd = Ra + the product. Q is set if the addition '
                       'overflows.')
        else:
            out.append('The product always fits in 32 bits. No flags.')
        return out
    if name.startswith(('smulw', 'smlaw')):
        return ['Multiplies all 32 bits of Rn by a signed half of Rm (b '
                'bits 0-15, t bits 16-31) and keeps bits 16-47 of the '
                '48-bit product.',
                'For Q15 coefficients applied to 32-bit values.' +
                (' Q is set if adding Ra overflows.' if name[3] == 'a'
                 else '')]
    return []
