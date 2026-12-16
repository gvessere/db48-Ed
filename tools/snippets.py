"""Snippets: pieces of code that Ed inserts from its Snippets list.

They are the patterns that recur in the games (Tetris, Bolt, Mochi,
Chess) and in Ed itself: the start of a program, calls to DMCP and to
the RPL API, the screen, keys, time and power, small routines. Each
entry is (name, description, text). The list shows the name and the
description (keep it under 36 characters), and the first lines of the
text under them.

The snippets follow the games' conventions, set up by the `prog`
snippet: r11 = the work area (never changes), r9 = DB48x's API table
(never changes), r4-r8, r10 saved by whoever uses them. U_BASE is the
address of offset 0 (labels are offsets: add U_BASE to get an
address), U_DMCP and U_SDB DMCP and its system data for the calculator
the program runs on, U_LCD screen line 0. Routines that need more name
it in their first comment line.

In the text, CURSOR marks where the cursor goes once it is inserted.
tools/build.py writes them to dist/EdSnippets.txt (file_text), where
CURSOR becomes <>; Ed reads that file from the DATA folder.
"""

CURSOR = '\x01'
I = '        '                   # indentation of instructions

SNIPPETS = [
# ------------------------------------------------------------ program
('prog', 'Program: start, work area, quit', '''\
@ ============================================================================
@  r11 = work area (never changes), r9 = DB48x's API table (keep it).
@  Labels are offsets from the start: add U_BASE to get an address.
@ ============================================================================

@ DMCP: entry offsets, added to U_DMCP
        .equ LCD_WRITE_LINE, 32 @ Send one line to the LCD
        .equ LINE_ADDR, 40 @ Address of a screen line
        .equ FORCED_REFRESH, 52 @ Send the whole screen
        .equ BUZZER_ON, 244 @ Beeper on: r0 = frequency in mHz
        .equ BUZZER_OFF, 248 @ Beeper off
        .equ KEY_EMPTY, 380 @ 1 if no key is waiting
        .equ KEY_POP, 392 @ Next key event (0: a key came up)
        .equ SYS_DELAY, 516 @ Wait r0 milliseconds
        .equ CURRENT_MS, 524 @ Milliseconds since power-up
        .equ SYS_SLEEP, 536 @ Sleep until something happens
        .equ READ_KEY, 592 @ Keys held now: r0 = &k1, r1 = &k2

@ Work area: offsets from r11
        .equ U_BASE, 0 @ Address of offset 0
        .equ U_DMCP, 4 @ DMCP for this calculator
        .equ U_SDB, 8 @ and its system data
        .equ U_LCD, 12 @ Screen line 0
        .equ U_SEED, 16 @ Random numbers
        .equ U_BUF, 32 @ 64 bytes for texts
        .equ WORK, 256 @ Size (a multiple of 8)

start:
        push {r3-r11, lr} @ Save DB48x's registers (10: sp stays 8-aligned)
        mov r9, r0 @ r9 = the API table DB48x passes in r0
        sub sp, sp, #WORK @ The work area, on the stack
        mov r11, sp @ r11 = the work area
        movs r0, #0 @ Clear it: r0 = 0 to store,
        movs r1, #0 @ r1 = offset
st_clear:
        str r0, [r11, r1] @ One word
        adds r1, #4 @ Next word
        cmp r1, #WORK @ Up to the end
        blt st_clear
        adr r0, here @ r0 = the real address of here
        ldr r1, =here @ r1 = its offset from the start
        subs r0, r0, r1 @ The difference: the address of offset 0
        str r0, [r11, #U_BASE]
        b here
        .align 2 @ (adr needs here on a multiple of 4)
here:
        bl find_dmcp @ U_DMCP and U_SDB for this calculator
        movs r0, #0 @ Screen line 0
        ldr r3, [r11, #U_DMCP] @ DMCP for this calculator
        addw r3, r3, #LINE_ADDR @ + the entry: LINE_ADDR
        blx r3 @ r0 = the address of line 0's pixels
        str r0, [r11, #U_LCD]

        \x01

quit:
        movs r0, #0 @ 0: no error
        add sp, sp, #WORK @ Drop the work area
        pop {r3-r11, pc} @ Back to DB48x

''' + '{DMCP_FIND}' + '''
        .ltorg @ The ldr = values above go here
'''),
('dmcp.find', 'DMCP for this model (prog has it)', '''\
@ find_dmcp: set U_DMCP and U_SDB, DMCP and its system data for the
@ calculator the program runs on. CPUID tells: the original DM42 has a
@ Cortex-M4 (part number 0xC24); the DM42n and the DM32 have a
@ Cortex-M33, and DMCP at the same addresses.
        .equ DMCP_DM42N, 0x08000301 @ DMCP on the DM42n and DM32 (Thumb: +1)
        .equ DMCP_DM42, 0x08000201 @ DMCP on the original DM42
        .equ SDB_DM42N, 0x20000000 @ DMCP's system data, DM42n and DM32
        .equ SDB_DM42, 0x10002000 @ on the original DM42
find_dmcp:
        ldr r0, =0xE000ED00 @ CPUID, in the System Control Block
        ldr r0, [r0]
        ubfx r0, r0, #4, #12 @ Its part number: bits 4 to 15
        movw r1, #0xC24 @ Cortex-M4: the original DM42
        cmp r0, r1
        ldr r0, =DMCP_DM42N @ (ldr = does not change the flags)
        ldr r1, =SDB_DM42N
        bne fd_set @ Not an M4: DM42n or DM32
        ldr r0, =DMCP_DM42
        ldr r1, =SDB_DM42
fd_set:
        str r0, [r11, #U_DMCP]
        str r1, [r11, #U_SDB]
        bx lr
'''),
('keys', 'Key codes (.equ K_...)', '''\
@ Key codes, as KEY_POP gives them (0: a key came up), named after
@ the DB48X overlay's labels
        .equ K_GEAR, 1 @ ⚙ (DM42: Σ+)
        .equ K_INV, 2 @ 1/x
        .equ K_SQRT, 3 @ √x
        .equ K_POW, 4 @ yˣ (DM42: LOG)
        .equ K_MTH, 5 @ MTH (DM42: LN)
        .equ K_QUOTE, 6 @ '() (DM42: XEQ)
        .equ K_STO, 7 @ STO
        .equ K_VAR, 8 @ VAR (DM42: RCL)
        .equ K_STK, 9 @ STK (DM42: R↓)
        .equ K_SIN, 10 @ SIN
        .equ K_COS, 11 @ COS
        .equ K_TAN, 12 @ TAN
        .equ K_ENTER, 13 @ ENTER
        .equ K_SWAP, 14 @ X⇆Y
        .equ K_CHS, 15 @ +/-
        .equ K_E10, 16 @ ×10ⁿ (DM42: EEX)
        .equ K_BSP, 17 @ ←
        .equ K_LEFT, 18 @ ◀ (DM42: ▲)
        .equ K_7, 19 @ 7
        .equ K_8, 20 @ 8
        .equ K_9, 21 @ 9
        .equ K_DIV, 22 @ ÷
        .equ K_RIGHT, 23 @ ▶ (DM42: ▼)
        .equ K_4, 24 @ 4
        .equ K_5, 25 @ 5
        .equ K_6, 26 @ 6
        .equ K_MUL, 27 @ ×
        .equ K_SHIFT, 28 @ the yellow shift
        .equ K_1, 29 @ 1
        .equ K_2, 30 @ 2
        .equ K_3, 31 @ 3
        .equ K_SUB, 32 @ −
        .equ K_EXIT, 33 @ EXIT
        .equ K_0, 34 @ 0
        .equ K_DOT, 35 @ .
        .equ K_EQ, 36 @ = (DM42: R/S)
        .equ K_ADD, 37 @ +
        .equ K_F1, 38 @ F1
        .equ K_F2, 39 @ F2
        .equ K_F3, 40 @ F3
        .equ K_F4, 41 @ F4
        .equ K_F5, 42 @ F5
        .equ K_F6, 43 @ F6
'''),
('fn', 'Routine saving r4-r6', '''\
@ name: what it does
name:
        push {r4-r6, lr} @ Save what we use, and the return address
        \x01
        pop {r4-r6, pc} @ Restore them and return
'''),
('fn.big', 'Routine saving r4-r8, r10, r11', '''\
@ name: what it does
@    r4 ...   r5 ...
name:
        push {r4-r8, r10, r11, lr} @ 8 registers: sp stays 8-aligned
        \x01
        pop {r4-r8, r10, r11, pc} @ (r9, the API table, is never changed)
'''),
('fn.leaf', 'Routine that calls nothing', '''\
@ name: r0 = ... -> r0 = ... (uses r0-r3, r12)
name:
        \x01
        bx lr @ Return (lr is still ours: nothing called)
'''),
('fn.local', 'Routine with 8 bytes on the stack', '''\
@ name: what it does
name:
        push {r4, lr}
        sub sp, sp, #8 @ [sp]: 8 bytes (keep sp a multiple of 8)
        \x01
        add sp, sp, #8 @ Give them back
        pop {r4, pc}
'''),
('loop', 'Count r4 from 0 to r5', '''\
        movs r4, #0 @ r4 = 0, 1, ... r5 - 1
lp_next:
        cmp r4, r5 @ Done?
        bge lp_done
        \x01
        adds r4, #1 @ Next
        b lp_next
lp_done:
'''),
('loop.down', 'Do it r4 times (r4 > 0)', '''\
lp_again:
        \x01
        subs r4, #1 @ One less (sets the flags)
        bne lp_again @ Again until 0
'''),
('if', 'if r0 == r1 ... else ...', '''\
        cmp r0, r1 @ r0 == r1?
        bne if_else
        \x01
        b if_done @ (skip the else part)
if_else:
if_done:
'''),
('ite', 'Choose without branching', '''\
        cmp r0, r1 @ r2 = the larger of r0 and r1
        ite gt @ The next 2 run if gt, then if not
        movgt r2, r0
        movle r2, r1
'''),
('clamp', 'r0 kept between 0 and r1', '''\
        cmp r0, #0 @ Below 0: 0
        it lt
        movlt r0, #0
        cmp r0, r1 @ Above r1: r1
        it gt
        movgt r0, r1
'''),
('jump.table', 'Branch on r0 = 0, 1, 2...', '''\
        cmp r0, #2 @ r0 = 0..2: one of the cases
        bhi jt_done @ (unsigned: negative is above too)
        adr r1, jt_tab @ The table's address
        ldr r1, [r1, r0, lsl #2] @ Entry r0: the case's offset
        ldr r2, [r11, #U_BASE] @ Offset + U_BASE = its address
        add r1, r1, r2
        orr r1, r1, #1 @ Thumb code: bit 0 set
        bx r1 @ Go there
        .align 2
jt_tab:
        .word jt_0, jt_1, jt_2 @ The cases (offsets)
jt_0:
        \x01
        b jt_done
jt_1:
        b jt_done
jt_2:
jt_done:
'''),
('addr', 'Address of a label (+ U_BASE)', '''\
        ldr r0, =\x01LABEL @ The label's offset from the start
        ldr r1, [r11, #U_BASE] @ + the address of the start
        add r0, r0, r1 @ = its address
'''),
('table', 'Read entry r0 of a table of words', '''\
        ldr r1, =TABLE @ The table's address: its offset
        ldr r2, [r11, #U_BASE] @ + U_BASE
        add r1, r1, r2
        ldr r0, [r1, r0, lsl #2] @ Word r0 of it (4 bytes each)
        \x01
@ (with the data:)
        .align 2 @ Words on a multiple of 4
TABLE:  .word 1, 2, 3
'''),
('text', 'A text in the program', '''\
TXT_NAME:       .asciz "\x01"
        .align 2 @ Code or words after it: back to a multiple of 4
'''),
('equ', 'A constant', '''\
        .equ NAME, \x010 @ what it is
'''),
('ltorg', 'Literal pool (every 4 KB of code)', '''\
        .ltorg @ ldr =value literals go here (within 4 KB)
'''),
# ---------------------------------------------------------------- DMCP
('dmcp', 'Call DMCP (needs U_DMCP)', '''\
        ldr r3, [r11, #U_DMCP] @ DMCP for this calculator
        addw r3, r3, #\x01SYS_DELAY @ + the entry's offset
        blx r3 @ Call it (r0-r3 in, r0 out; r0-r3, r12 lost)
'''),
('dmcp.tail', 'Routine that is one DMCP call', '''\
@ now_ms: -> r0 = milliseconds since power-up
now_ms:
        ldr r3, [r11, #U_DMCP] @ DMCP for this calculator
        addw r3, r3, #CURRENT_MS @ + the entry
        bx r3 @ Jump: DMCP returns straight to our caller
'''),
# ----------------------------------------------------------------- RPL
('rpl.depth', 'Need N objects on the stack', '''\
        rpl Depth @ r0 = objects on the RPL stack
        cmp r0, #2 @ At least 2?
        blt \x01too_few
'''),
('rpl.pushint', 'Push an integer', '''\
        mov r0, \x01r4 @ The integer
        rpl PushInteger @ r0 = 0 if it worked
'''),
('rpl.popint', 'Pop an integer into r0', '''\
        sub sp, sp, #8 @ Room for the value
        mov r0, sp @ PopInteger writes it there
        rpl PopInteger @ r0 = 0 if it worked
        cmp r0, #0 @ (the flags survive the next 2)
        ldr r0, [sp] @ r0 = the integer
        add sp, sp, #8
        bne \x01not_int @ Not an integer, or no object
'''),
('rpl.pushtext', 'Push a text (r0 = its address)', '''\
@ push_cstr: r0 = address of a zero-terminated text: push it on the RPL
@ stack -> r0 = 0 if it worked (needs cstrlen)
push_cstr:
        push {r4, lr}
        mov r4, r0 @ r4 = the text
        bl cstrlen @ r0 = its length
        mov r1, r0 @ PushText: r0 = bytes, r1 = length
        mov r0, r4
        rpl PushText @ (copies them into a text object)
        pop {r4, pc}
'''),
('rpl.poptext', 'Pop a text into a buffer', '''\
@ pop_into: r0 = buffer, r1 = room: pop a text into the buffer, at most
@ r1 bytes and a zero after them -> r0 = 0 if it worked, r1 = its full
@ length
pop_into:
        push {r4, r5, lr}
        sub sp, sp, #12 @ [sp]: room in, length out
        mov r4, r0 @ r4 = buffer
        mov r5, r1 @ r5 = room
        str r1, [sp] @ PopText: r0 = buffer, r1 = &room
        mov r1, sp
        rpl PopText @ Copies at most room bytes
        cmp r0, #0
        bne pi_done @ Not a text, or no object
        ldr r1, [sp] @ r1 = its full length
        cmp r1, r5 @ The zero after what was kept:
        ite hi
        movhi r2, r5 @ at room if it was cut,
        movls r2, r1 @ else after the text
        movs r3, #0
        strb r3, [r4, r2]
pi_done:
        add sp, sp, #12
        pop {r4, r5, pc}
'''),
('rpl.pushreal', 'Push a float (s0)', '''\
        sub sp, sp, #8 @ PushFloat takes the float's address
        vstr s0, [sp] @ s0 there
        mov r0, sp
        rpl PushFloat @ r0 = 0 if it worked
        add sp, sp, #8
'''),
('rpl.popreal', 'Pop a number into s0 (float)', '''\
        sub sp, sp, #8 @ Room for the float
        mov r0, sp
        rpl PopFloat @ r0 = 0 if it worked
        vldr s0, [sp] @ s0 = the number
        add sp, sp, #8
'''),
('rpl.eval', 'Evaluate RPL in the program', '''\
        ldr r0, =SRC_\x01NAME @ The RPL text below: its offset
        ldr r1, [r11, #U_BASE] @ + U_BASE: its address
        add r0, r0, r1
        movs r1, #SRC_NAME_END - SRC_NAME @ Its length
        rpl Evaluate @ Run it; r0 = 0 if no error
@ (with the text:)
SRC_NAME:       .ascii "1 2 +"
SRC_NAME_END:
        .align 2
'''),
('rpl.load', 'Read a variable, default if none', '''\
@ load_int: r0 = label of RPL that leaves an integer -> r0 = it, or -1
@ if anything failed (needs cstrlen)
load_int:
        push {r4, lr}
        sub sp, sp, #8 @ Room for the integer
        ldr r1, [r11, #U_BASE] @ The label's address
        add r0, r1
        mov r4, r0
        bl cstrlen @ Its length
        mov r1, r0
        mov r0, r4
        rpl Evaluate @ Run the RPL
        cmp r0, #0
        bne li_fail
        mov r0, sp @ Pop what it left
        rpl PopInteger
        cmp r0, #0
        bne li_fail
        ldr r0, [sp] @ r0 = the integer
        add sp, sp, #8
        pop {r4, pc}
li_fail:
        mvn r0, #0 @ -1
        add sp, sp, #8
        pop {r4, pc}

@ The variable, or 0 if there is none
SRC_LOAD:       .asciz "IFERR '\x01Best' RCL THEN DROP 0 END"
        .align 2
'''),
('rpl.store', 'Store a variable when quitting', '''\
@ Storing moves objects in RPL memory, the running code included: it
@ is the very last thing, a tail call to Evaluate that returns to DB48x
store_quit:
        mov r0, \x01r4 @ The value to store
        rpl PushInteger
        ldr r0, =SRC_SAVE @ The RPL that stores it: address
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        movs r1, #SRC_SAVE_END - SRC_SAVE @ and length
        ldr r12, [r9, #Evaluate] @ Evaluate's address, from the table
        add sp, sp, #WORK @ Leave as quit does...
        pop {r3-r11, lr} @ ...with lr = DB48x's return address
        bx r12 @ Evaluate returns to DB48x, not here

SRC_SAVE:       .ascii "'Best' STO"
SRC_SAVE_END:
        .align 2
'''),
('rpl.error', 'Quit with an error message', '''\
error_quit:
        ldr r0, =MSG_\x01ERR @ The message: its address
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        rpl Error @ Sets the message, r0 = 1
        add sp, sp, #WORK @ Leave as quit does
        pop {r3-r11, pc} @ (r0 not 0: DB48x shows the error)

MSG_ERR:        .asciz "Bad argument"
        .align 2
'''),
('rpl.exit', 'Stop when EXIT is pressed', '''\
        rpl Interrupted @ EXIT pressed? (it sets the error)
        cmp r0, #0
        bne \x01quit
'''),
('rpl.file', 'Write a buffer to a file in DATA', '''\
@ write_file: r0 = name (zero-terminated), r1 = bytes, r2 = count: write
@ them to that file of the DATA folder -> r0 = 0 if it worked. They go
@ through a text on the RPL stack, dropped afterwards.
write_file:
        push {r4-r6, lr}
        mov r4, r0 @ r4 = the name
        mov r6, r2 @ r6 = count
        mov r0, r1 @ Push the bytes as a text
        mov r1, r2
        rpl PushText
        cmp r0, #0
        bne wf_done
        mov r0, r4 @ WriteFile: r0 = name,
        movs r1, #1 @ r1 = the text's level, r2 = from its start,
        movs r2, #0 @ r3 = bytes
        mov r3, r6
        rpl WriteFile
        mov r5, r0 @ r5 = its result
        sub sp, sp, #8 @ Drop the text: PopText of 0 bytes
        movs r0, #0
        str r0, [sp] @ Room: 0
        add r0, sp, #4 @ (a buffer, unused)
        mov r1, sp
        rpl PopText
        add sp, sp, #8
        mov r0, r5 @ WriteFile's result
wf_done:
        pop {r4-r6, pc}
'''),
# -------------------------------------------------------------- screen
('scr.pixel', 'Set a pixel: r0 = x, r1 = y', '''\
@ pixel: r0 = x, r1 = y, r2 = 1 black, 0 white (needs U_LCD; not sent)
@ Lines of 52 bytes, x from the right: bit (399 - x) & 7 of byte
@ (399 - x) / 8; a set bit is white.
pixel:
        ldr r3, [r11, #U_LCD] @ Line 0
        movs r12, #52
        mla r3, r1, r12, r3 @ + 52 * y: line y
        movw r12, #399
        sub r0, r12, r0 @ r0 = 399 - x
        add r3, r3, r0, lsr #3 @ Its byte
        and r0, r0, #7 @ and bit
        movs r12, #1
        lsl r12, r12, r0 @ r12 = the bit's mask
        ldrb r0, [r3]
        cmp r2, #0
        ite ne
        bicne r0, r0, r12 @ Black: the bit cleared
        orreq r0, r0, r12 @ White: set
        strb r0, [r3]
        bx lr
'''),
('scr.rect', 'Fill a rectangle', '''\
@ fill_rect: r0 = x, r1 = y, r2 = width, r3 = height, r12 = colour (1
@ black, 0 white), clipped to the screen (needs U_LCD; not sent)
@    r4 x   r5 y   r6 width   r7 last y + 1   r8 colour
@    r10 the byte   r12 the bit in it   r3 pixels left in the row
fill_rect:
        push {r4-r8, r10, r11, lr}
        mov r8, r12 @ r8 = colour
        cmp r0, #0 @ Left of the screen: cut it
        itt lt
        addlt r2, r2, r0 @ (narrower by the part outside)
        movlt r0, #0
        cmp r1, #0 @ Above: cut it
        itt lt
        addlt r3, r3, r1
        movlt r1, #0
        add r12, r0, r2 @ Past the right edge (400)
        cmp r12, #400
        itt gt
        movgt r2, #400
        subgt r2, r2, r0
        add r12, r1, r3 @ Past the bottom (240)
        cmp r12, #240
        itt gt
        movgt r3, #240
        subgt r3, r3, r1
        cmp r2, #0 @ Nothing left to fill?
        ble fr_done
        cmp r3, #0
        ble fr_done
        mov r4, r0
        mov r5, r1
        mov r6, r2
        add r7, r1, r3 @ r7 = the line after the last
fr_y:
        cmp r5, r7 @ All lines done?
        bge fr_done
        ldr r0, [r11, #U_LCD] @ Line r5's bytes
        movs r1, #52
        mla r0, r5, r1, r0
        movw r1, #399 @ Pixel x: bit (399 - x) & 7
        sub r1, r1, r4 @ of byte (399 - x) / 8
        add r10, r0, r1, lsr #3
        and r1, r1, #7
        movs r2, #1
        lsl r12, r2, r1 @ r12 = its bit
        mov r3, r6 @ r3 = pixels to do on this line
fr_x:
        ldrb r0, [r10]
        cmp r8, #0
        ite eq
        orreq r0, r0, r12 @ White: set
        bicne r0, r0, r12 @ Black: clear
        strb r0, [r10]
        lsrs r12, r12, #1 @ The next pixel: the bit to the right
        bne fr_same
        mov r12, #0x80 @ Past bit 0: bit 7 of the byte before
        sub r10, r10, #1
fr_same:
        subs r3, #1
        bne fr_x
        adds r5, #1 @ Next line
        b fr_y
fr_done:
        pop {r4-r8, r10, r11, pc}
'''),
('scr.clear', 'Clear the screen (white)', '''\
@ clear_screen: every pixel white (needs U_LCD; not sent)
clear_screen:
        ldr r0, [r11, #U_LCD] @ r0 = a line
        movs r1, #240 @ r1 = lines left
        mvn r2, #0 @ r2 = 0xFF: 8 white pixels
cs_line:
        movs r3, #50 @ 50 bytes of pixels a line
cs_byte:
        subs r3, #1
        strb r2, [r0, r3] @ (strb keeps the flags of subs)
        bne cs_byte
        adds r0, #52 @ Next line: 52 bytes on
        subs r1, #1
        bne cs_line
        bx lr
'''),
('scr.show', 'Send the whole screen', '''\
@ refresh: send the whole screen to the LCD
refresh:
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #FORCED_REFRESH
        bx r3 @ DMCP returns to our caller
'''),
('scr.line', 'Send one line of the screen', '''\
@ write_line: r0 = screen line: send it to the LCD. LCD_write_line takes
@ the line's 2-byte header, just before its pixels: byte 0 = 1 (write),
@ byte 1 = 240 - line. Byte 0 goes back to 0 afterwards.
write_line:
        push {r4, lr}
        ldr r1, [r11, #U_LCD] @ The line's pixels
        movs r2, #52
        mla r4, r0, r2, r1
        subs r4, #2 @ r4 = its header
        movs r1, #1 @ Byte 0: 1, write it
        strb r1, [r4]
        rsb r1, r0, #240 @ Byte 1: 240 - line
        strb r1, [r4, #1]
        mov r0, r4
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_WRITE_LINE
        blx r3
        movs r1, #0 @ Byte 0 back to 0
        strb r1, [r4]
        pop {r4, pc}
'''),
# ---------------------------------------------------------- keys, time
('key.wait', 'Wait for a key (sleeping)', '''\
@ wait_key: -> r0 = the next key pressed; sleeps meanwhile. (Without
@ power.wait the calculator does not switch itself off while waiting.)
wait_key:
        push {r4, lr}
wk_loop:
        ldr r3, [r11, #U_DMCP] @ A key waiting?
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        beq wk_pop @ Yes
        ldr r3, [r11, #U_DMCP] @ No: sleep until something happens
        addw r3, r3, #SYS_SLEEP
        blx r3
        b wk_loop
wk_pop:
        ldr r3, [r11, #U_DMCP] @ Take it
        addw r3, r3, #KEY_POP
        blx r3
        cmp r0, #0 @ 0: a key came up (-1: none)
        ble wk_loop
        cmp r0, #44 @ Above 44: not a key
        bgt wk_loop
        pop {r4, pc}
'''),
('key.poll', 'A key if one is waiting, else 0', '''\
@ poll_key: -> r0 = the key pressed if one is waiting, else 0
poll_key:
        push {r4, lr}
pk_loop:
        ldr r3, [r11, #U_DMCP] @ A key waiting?
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        bne pk_none @ No
        ldr r3, [r11, #U_DMCP] @ Take it
        addw r3, r3, #KEY_POP
        blx r3
        cmp r0, #0
        ble pk_loop @ A key came up: the next one
        cmp r0, #44
        bgt pk_loop
        pop {r4, pc}
pk_none:
        movs r0, #0
        pop {r4, pc}
'''),
('key.flush', 'Forget the keys waiting', '''\
@ flush_keys: forget the keys waiting
flush_keys:
        push {r4, lr}
fk_loop:
        ldr r3, [r11, #U_DMCP] @ Any left?
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        bne fk_done @ No: done
        ldr r3, [r11, #U_DMCP] @ Take one, and forget it
        addw r3, r3, #KEY_POP
        blx r3
        b fk_loop
fk_done:
        pop {r4, pc}
'''),
('key.held', 'Keys held down now', '''\
@ keys_held: -> r0 = keys held now (0-2), r1 = the first, r2 = the second
keys_held:
        push {r4, lr}
        sub sp, sp, #8 @ READ_KEY writes the two keys
        mov r0, sp @ at [sp]
        add r1, sp, #4 @ and [sp, 4]
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #READ_KEY
        blx r3 @ r0 = how many
        ldr r1, [sp]
        ldr r2, [sp, #4]
        add sp, sp, #8
        pop {r4, pc}
'''),
('key.case', 'Act on the key in r0', '''\
        cmp r0, #K_EXIT @ (key codes: the keys snippet)
        beq \x01quit
        cmp r0, #K_ENTER
        beq ky_enter
        cmp r0, #K_LEFT
        beq ky_left
        cmp r0, #K_RIGHT
        beq ky_right
'''),
('time.ms', 'Milliseconds since power-up', '''\
        ldr r3, [r11, #U_DMCP] @ r0 = milliseconds since power-up
        addw r3, r3, #CURRENT_MS
        blx r3
'''),
('time.wait', 'Wait r0 milliseconds', '''\
        movs r0, #\x0150 @ Wait 50 ms
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_DELAY
        blx r3
'''),
('time.frame', 'Loop at a steady rate', '''\
@ A loop that runs FRAME_MS apart, whatever each turn takes
        .equ FRAME_MS, 20
        ldr r3, [r11, #U_DMCP] @ Now
        addw r3, r3, #CURRENT_MS
        blx r3
        mov r4, r0 @ r4 = when the next turn starts
fr_loop:
        \x01
        add r4, r4, #FRAME_MS @ The turn after
fr_wait:
        ldr r3, [r11, #U_DMCP] @ Now
        addw r3, r3, #CURRENT_MS
        blx r3
        subs r0, r4, r0 @ Time left
        ble fr_loop @ None: go
        ldr r3, [r11, #U_DMCP] @ Wait for it
        addw r3, r3, #SYS_DELAY
        blx r3
        b fr_loop
'''),
('beep', 'Beep: r0 = Hz, r1 = ms', '''\
@ beep: r0 = frequency in Hz, r1 = milliseconds
beep:
        push {r4, lr}
        mov r4, r1 @ r4 = how long
        mov r1, #1000 @ BUZZER_ON takes mHz
        mul r0, r0, r1
        ldr r3, [r11, #U_DMCP] @ On
        addw r3, r3, #BUZZER_ON
        blx r3
        mov r0, r4 @ Wait
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_DELAY
        blx r3
        ldr r3, [r11, #U_DMCP] @ Off
        addw r3, r3, #BUZZER_OFF
        blx r3
        pop {r4, pc}
'''),
('power.wait', 'Sleep until a key, auto-off', '''\
@ power_wait: sleep until a key comes, and switch off when DMCP's auto-off
@ time is up, as DB48x does (ON wakes it up). Call it before KEY_POP in
@ wait_key. Needs U_SDB and the DMCP names below.
@    r4 DMCP's system data   r5 its state flags
        .equ LCD_POWER_ON, 24
        .equ LCD_POWER_OFF, 28
        .equ RTC_WAKEUP_DELAY, 228
        .equ SYS_TIMER_DISABLE, 500
        .equ SYS_CRITICAL_START, 528
        .equ SYS_CRITICAL_END, 532
        .equ LCD_REFRESH_WAIT, 648
        .equ ST_RUNNING, 0x2 @ State flags, the first word of U_SDB
        .equ ST_SUSPENDED, 0x4
        .equ ST_OFF, 0x10
        .equ ST_PGM_END, 0x200 @ Auto-off time is up
        .equ ST_CLK_WKUP_FLAG, 0x1000
        .equ ST_POWER_CHANGE, 0x8000
power_wait:
        push {r4, r5, r6, lr}
        ldr r4, [r11, #U_SDB]
pw_loop:
        ldr r5, [r4] @ The state
        tst r5, #ST_PGM_END @ Time to switch off?
        beq pw_keys
        tst r5, #ST_SUSPENDED @ Already off: sleep on
        bne pw_sleep
        b pw_state
pw_keys:
        ldr r3, [r11, #U_DMCP] @ A key waiting: done
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        beq pw_state
pw_sleep:
        ldr r0, [r4] @ Not running: sleep until something happens
        bic r0, r0, #ST_RUNNING
        str r0, [r4]
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_SLEEP
        blx r3
pw_state:
        ldr r5, [r4] @ Why did it wake?
        movw r0, #ST_PGM_END | ST_SUSPENDED
        tst r5, r0
        beq pw_other
        tst r5, #ST_SUSPENDED @ Still off: back to sleep
        bne pw_loop
        ldr r3, [r11, #U_DMCP] @ Time to switch off: the screen done,
        addw r3, r3, #LCD_REFRESH_WAIT
        blx r3
        ldr r3, [r11, #U_DMCP] @ no interrupts,
        addw r3, r3, #SYS_CRITICAL_START
        blx r3
        ldr r0, [r4] @ suspended,
        orr r0, r0, #ST_SUSPENDED
        str r0, [r4]
        movs r0, #0 @ the LCD off,
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_POWER_OFF
        blx r3
        bl pw_timers @ the timers off,
        ldr r0, [r4] @ off
        orr r0, r0, #ST_OFF
        str r0, [r4]
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_CRITICAL_END
        blx r3
        b pw_loop
pw_other:
        tst r5, #ST_CLK_WKUP_FLAG @ The clock woke it: just clear that
        beq pw_power
        ldr r0, [r4]
        bic r0, r0, #ST_CLK_WKUP_FLAG
        str r0, [r4]
        b pw_loop
pw_power:
        tst r5, #ST_POWER_CHANGE @ USB plugged or not: clear, timers off
        beq pw_awake
        ldr r0, [r4]
        bic r0, r0, #ST_POWER_CHANGE
        str r0, [r4]
        bl pw_timers
        b pw_loop
pw_awake:
        ldr r0, [r4] @ A key: running again
        orr r0, r0, #ST_RUNNING
        str r0, [r4]
        tst r0, #ST_OFF @ Was it off?
        beq pw_done
        ldr r3, [r11, #U_DMCP] @ Switched on again: the LCD on,
        addw r3, r3, #LCD_POWER_ON
        blx r3
        ldr r3, [r11, #U_DMCP] @ the clock's wake-up,
        addw r3, r3, #RTC_WAKEUP_DELAY
        blx r3
        ldr r0, [r4] @ not off,
        bic r0, r0, #ST_OFF
        str r0, [r4]
        ldr r3, [r11, #U_DMCP] @ and the screen shown again
        addw r3, r3, #FORCED_REFRESH
        blx r3
pw_done:
        ldr r0, [r4] @ Not suspended
        bic r0, r0, #ST_SUSPENDED
        str r0, [r4]
        pop {r4, r5, r6, pc}
pw_timers:
        push {r4, lr} @ Both DMCP timers off
        movs r0, #0
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_TIMER_DISABLE
        blx r3
        movs r0, #1
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_TIMER_DISABLE
        blx r3
        pop {r4, pc}
'''),
# ----------------------------------------------------- texts, numbers
('str.len', 'Length of a zero-terminated text', '''\
@ cstrlen: r0 = address of a zero-terminated text -> r0 = its length
cstrlen:
        mov r1, r0 @ r1 walks along it
csl_loop:
        ldrb r2, [r1], #1 @ A byte, r1 to the next
        cmp r2, #0
        bne csl_loop @ Until the zero
        sub r0, r1, r0 @ Bytes read, the zero included
        subs r0, #1 @ less the zero
        bx lr
'''),
('str.eq', 'Are two texts the same?', '''\
@ same_text: r0, r1 = two zero-terminated texts -> r0 = 1 if equal
same_text:
        ldrb r2, [r0], #1 @ A byte of each
        ldrb r3, [r1], #1
        cmp r2, r3
        bne stx_diff @ Different
        cmp r2, #0 @ Both ended: equal
        bne same_text
        movs r0, #1
        bx lr
stx_diff:
        movs r0, #0
        bx lr
'''),
('str.copy', 'Copy a text, -> its end', '''\
@ put_str: r0 = where to write, r1 = a zero-terminated text -> r0 = the
@ end of what was written (the zero there), to add more after it
put_str:
        ldrb r2, [r1], #1 @ A byte
        strb r2, [r0], #1 @ copied
        cmp r2, #0 @ until the zero (copied too)
        bne put_str
        subs r0, #1 @ r0 = the zero
        bx lr
'''),
('str.num', 'Write a number in decimal', '''\
@ put_num: r0 = where to write, r1 = number (signed) -> r0 = the end (a
@ zero written there)
put_num:
        cmp r1, #0 @ Negative: a minus, then the opposite
        bge pn_pos
        movs r2, #'-'
        strb r2, [r0], #1
        rsbs r1, r1, #0
pn_pos:
        mov r12, r0 @ The digits backwards, then reversed
pn_digit:
        movs r3, #10
        udiv r2, r1, r3 @ r2 = r1 / 10
        mls r3, r2, r3, r1 @ r3 = r1 - 10 * r2: the last digit
        adds r3, #'0'
        strb r3, [r0], #1
        movs r1, r2 @ Then the rest, until 0
        bne pn_digit
        movs r2, #0 @ The zero at the end
        strb r2, [r0]
        sub r1, r0, #1 @ Reverse the digits: r12 first, r1 last
pn_rev:
        cmp r12, r1
        bhs pn_done
        ldrb r2, [r12] @ Swap them
        ldrb r3, [r1]
        strb r3, [r12], #1
        strb r2, [r1], #-1
        b pn_rev
pn_done:
        bx lr
'''),
('mem.copy', 'Copy r2 bytes from r1 to r0', '''\
@ memcopy: r0 = destination, r1 = source, r2 = bytes (forward)
memcopy:
        cmp r2, #0 @ Nothing to copy
        beq mc_done
mc_loop:
        ldrb r3, [r1], #1 @ A byte
        strb r3, [r0], #1
        subs r2, #1
        bne mc_loop
mc_done:
        bx lr
'''),
('mem.fill', 'Fill r2 bytes at r0 with r1', '''\
@ memfill: r0 = address, r1 = byte, r2 = bytes
memfill:
        cmp r2, #0 @ Nothing to fill
        beq mf_done
mf_loop:
        strb r1, [r0], #1 @ A byte
        subs r2, #1
        bne mf_loop
mf_done:
        bx lr
'''),
('math.mod', 'r0 / r1 and the remainder', '''\
        udiv r2, r0, r1 @ r2 = r0 / r1 (sdiv if signed)
        mls r3, r2, r1, r0 @ r3 = r0 - r2 * r1, the remainder
'''),
('math.abs', 'r0 = |r0|', '''\
        cmp r0, #0 @ Negative?
        it lt
        rsblt r0, r0, #0 @ Then 0 - r0
'''),
('math.fixed', 'Multiply 16.16 fixed point', '''\
        smull r0, r1, r0, r1 @ r1:r0 = r0 * r1, 64 bits (32.32)
        lsr r0, r0, #16 @ The middle 32 bits: 16.16
        orr r0, r0, r1, lsl #16
'''),
('rand', 'Random number 0..r0-1', '''\
@ random: r0 = n -> r0 = 0..n-1 (xorshift32, needs U_SEED; seed it with
@ the time once: any value but 0)
random:
        ldr r1, [r11, #U_SEED]
        cmp r1, #0 @ 0 would stay 0
        it eq
        moveq r1, #1
        eor r1, r1, r1, lsl #13 @ xorshift32: 3 shifts and xors
        eor r1, r1, r1, lsr #17
        eor r1, r1, r1, lsl #5
        str r1, [r11, #U_SEED]
        lsrs r1, r1, #8 @ The upper bits are the better ones
        udiv r2, r1, r0 @ The remainder of / n
        mls r0, r2, r0, r1
        bx lr
'''),
('fp.int', 'Integer <-> float', '''\
        vmov s0, r0 @ s0 = r0 as a float:
        vcvt.f32.s32 s0, s0 @ the bits moved, then converted
        \x01
        vcvt.s32.f32 s0, s0 @ and back (toward 0)
        vmov r0, s0
'''),
]

# prog has find_dmcp, the same as the dmcp.find snippet
_P = [k for k, e in enumerate(SNIPPETS) if e[0] == 'prog'][0]
SNIPPETS[_P] = SNIPPETS[_P][:2] + (SNIPPETS[_P][2].replace(
    '{DMCP_FIND}', [t for n, _, t in SNIPPETS if n == 'dmcp.find'][0]),)

HEADER = """\
@ EdSnippets.txt: the snippets Ed lists (SHIFT ⚙ in NAV mode, or the
@ Snippets menu). Ed reads this file from the DATA folder when the list
@ opens. Each snippet starts with a line "@@ name description" and runs
@ to the next such line; <> marks where the cursor goes once it is
@ inserted. Change them, or add your own.
@
@ They follow the conventions of the prog snippet: r11 = the work area,
@ r9 = DB48x's API table (keep both). U_BASE is the address of offset 0
@ (labels are offsets: add U_BASE for an address), U_DMCP and U_SDB are
@ DMCP and its system data for the calculator the program runs on,
@ U_LCD screen line 0.

"""


def file_text():
    """EdSnippets.txt, the file Ed reads"""
    out = HEADER
    for name, desc, text in entries():
        out += f'@@ {name}  {desc}\n' + text.replace(CURSOR, '<>')
    return out


def align(text):
    """Comments after code start at column 32, as in the games"""
    out = []
    for line in text.split('\n'):
        i = line.find(' @ ')
        if (line.startswith(' ') and i > 0 and '"' not in line[:i]
                and line[:i].strip()):
            code = line[:i].rstrip()
            line = code.ljust(31) + ' ' + line[i + 1:]
        out.append(line)
    return '\n'.join(out)


def entries():
    """The snippets, sorted by name, with CURSOR in their text."""
    names = [n for n, _, _ in SNIPPETS]
    assert len(names) == len(set(names)), 'two snippets with one name'
    for name, desc, text in SNIPPETS:
        assert len(name) <= 13, name
        assert len(desc) <= 36, (name, desc)
        assert text.count(CURSOR) <= 1, name
    return sorted(((n, d, align(t)) for n, d, t in SNIPPETS),
                  key=lambda e: e[0])
