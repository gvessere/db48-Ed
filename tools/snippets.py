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

DMCP_FIND = '''\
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
'''

SNIPPETS = [
# ------------------------------------------------------------ program
('prog', 'A whole program: start, work area, DMCP, quit', '''\
@ A program: saves DB48x's registers,
@ r11 = work area, r9 = API table (keep
@ both), finds DMCP and the screen;
@ the cursor is where your code goes.
@ Labels are offsets from the start: add U_BASE to get an address.

@ DMCP: entry offsets, added to U_DMCP
        .equ LCD_WRITE_LINE, 32 @ Send one line to the LCD
        .equ LCD_LINE_ADDR, 40 @ Address of a screen line
        .equ LCD_FORCED_REFRESH, 52 @ Send the whole screen
        .equ START_BUZZER_FREQ, 244 @ Beeper on: r0 = frequency in mHz
        .equ STOP_BUZZER, 248 @ Beeper off
        .equ KEY_EMPTY, 380 @ 1 if no key is waiting
        .equ KEY_POP, 392 @ Next key event (0: a key came up)
        .equ SYS_DELAY, 516 @ Wait r0 milliseconds
        .equ SYS_CURRENT_MS, 524 @ Milliseconds since power-up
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
        addw r3, r3, #LCD_LINE_ADDR @ + the entry: LCD_LINE_ADDR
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
('keys', 'Key codes K_..., named as on the overlay', '''\
@ Key codes, as KEY_POP gives them
@ (0: a key came up), named after the
@ DB48X overlay's labels: K_EXIT...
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
('fn', 'Routine that calls others, saving r4-r6', '''\
@ name: what it takes -> what it gives
@ (calls others: r4-r6 and lr saved,
@ restored when it returns)
name:
        push {r4-r6, lr} @ Save what we use, and the return address
        \x01
        pop {r4-r6, pc} @ Restore them and return
'''),
('fn.big', 'Routine saving r4-r8, r10, r11, with locals', '''\
@ name: what it takes -> what it gives
@ (7 registers and lr saved: sp stays
@ 8-aligned; 8 bytes of locals at sp)
@    r4 ...   r5 ...
@    r4 ...   r5 ...
name:
        push {r4-r8, r10, r11, lr} @ 8 registers: sp stays 8-aligned
        \x01
        pop {r4-r8, r10, r11, pc} @ (r9, the API table, is never changed)
'''),
('fn.leaf', 'Routine that calls nothing (no push)', '''\
@ name: r0 = ... -> r0 = ...
@ (calls nothing: no push needed;
@ r0-r3 and r12 are free to use)
name:
        \x01
        bx lr @ Return (lr is still ours: nothing called)
'''),
('loop', 'Count r4 from 0 to r5 - 1', '''\
@ Loop: r4 = 0, 1, ... r5 - 1 (no turn
@ at all if r5 <= 0)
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
@ Loop r4 times (r4 > 0) counting down:
@ subs sets the flags that bne tests
lp_again:
        \x01
        subs r4, #1 @ One less (sets the flags)
        bne lp_again @ Again until 0
'''),
('if', 'if r0 == r1 then ... else ...', '''\
@ if r0 == r1: ... else: ... (other
@ tests: blt bgt ble bge; unsigned:
@ blo bhi; beq for the opposite)
        cmp r0, r1 @ r0 == r1?
        bne if_else
        \x01
        b if_done @ (skip the else part)
if_else:
if_done:
'''),
('ite', 'Choose without branching (it / ite)', '''\
@ r2 = the larger of r0 and r1, no
@ branch: ite runs the next 2, the
@ first if gt, the second if not
        cmp r0, r1 @ r2 = the larger of r0 and r1
        ite gt @ The next 2 run if gt, then if not
        movgt r2, r0
        movle r2, r1
'''),
('clamp', 'Keep r0 between 0 and r1', '''\
@ Keep r0 between 0 and r1 (signed)
        cmp r0, #0 @ Below 0: 0
        it lt
        movlt r0, #0
        cmp r0, r1 @ Above r1: r1
        it gt
        movgt r0, r1
'''),
('jump.table', 'Branch on r0 = 0, 1, 2... (a switch)', '''\
@ Branch to case r0 = 0, 1, 2; others
@ go to jt_done. The table holds
@ offsets: + U_BASE, bit 0 set: Thumb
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
('addr', 'Address of a label (offset + U_BASE)', '''\
@ r0 = the address of a label: ldr =
@ gives its offset from the start, +
@ U_BASE where the program is now
        ldr r0, =\x01LABEL @ The label's offset from the start
        ldr r1, [r11, #U_BASE] @ + the address of the start
        add r0, r0, r1 @ = its address
'''),
('table', 'Read word r0 of a table in the program', '''\
@ r0 = word r0 of TABLE, a table of
@ words in the program (put it after
@ the code, or after a .ltorg)
        ldr r1, =TABLE @ The table's address: its offset
        ldr r2, [r11, #U_BASE] @ + U_BASE
        add r1, r1, r2
        ldr r0, [r1, r0, lsl #2] @ Word r0 of it (4 bytes each)
        \x01
@ (with the data:)
        .align 2 @ Words on a multiple of 4
TABLE:  .word 1, 2, 3
'''),
('text', 'A text in the program, zero-terminated', '''\
@ A zero-terminated text in the
@ program (its address: the addr
@ snippet); .align after it
TXT_NAME:       .asciz "\x01"
        .align 2 @ Code or words after it: back to a multiple of 4
'''),
# ---------------------------------------------------------------- DMCP
('dmcp.all', 'Every DMCP function: .equ offsets, arguments', '''\
@ Every DMCP function: its offset
@ from U_DMCP; after it, its arguments
@ (r0, r1...) and -> r0 if it returns
@ one. Replaces prog's DMCP .equ lines
@ (same names). The last 2: DM32 only.
        .equ MALLOC, 0 @ size -> r0
        .equ FREE, 4 @ p
        .equ CALLOC, 8 @ n, size -> r0
        .equ REALLOC, 12 @ p, size -> r0
        .equ _WRITE, 16 @ fd, s, len -> r0
        .equ LCD_CLEAR, 20
        .equ LCD_POWER_ON, 24
        .equ LCD_POWER_OFF, 28 @ clear
        .equ LCD_WRITE_LINE, 32 @ buf
        .equ BITBLT24, 36 @ x, dx, y, val, blt_op, fill
        .equ LCD_LINE_ADDR, 40 @ y -> r0
        .equ LCD_CLEAR_BUF, 44
        .equ LCD_REFRESH, 48
        .equ LCD_FORCED_REFRESH, 52
        .equ LCD_REFRESH_LINES, 56 @ ln, cnt
        .equ LCD_FILL_RECT, 60 @ x, y, dx, dy, val
        .equ LCD_DRAW_IMG, 64 @ img, xo, yo, x, y
        .equ LCD_DRAW_IMG_DIRECT, 68 @ img, xo, yo, x, y
        .equ LCD_DRAW_IMG_PART, 72 @ img, xo, yo, x, y, dx
        .equ LCD_FILLLINE, 76 @ ln, val
        .equ LCD_FILLLINES, 80 @ ln, val, cnt
        .equ LCD_SET_BUF_CLEARED, 84 @ val
        .equ LCD_GET_BUF_CLEARED, 88 @ -> r0
        .equ LCD_WRITENL, 92 @ ds
        .equ LCD_PREVLN, 96 @ ds
        .equ LCD_WRITECLR, 100 @ ds
        .equ LCD_SETLINE, 104 @ ds, ln_nr
        .equ LCD_SETXY, 108 @ ds, x, y
        .equ LCD_LINEHEIGHT, 112 @ ds -> r0
        .equ LCD_BASEHEIGHT, 116 @ ds -> r0
        .equ LCD_FONTWIDTH, 120 @ ds -> r0
        .equ LCD_WRITETEXT, 124 @ ds, text
        .equ LCD_TEXTWIDTH, 128 @ ds, text -> r0
        .equ LCD_CHARWIDTH, 132 @ ds, c -> r0
        .equ LCD_TEXTTOWIDTH, 136 @ ds, text, expected_width, plen -> r0
        .equ LCD_WRITETEXTWIDTH, 140 @ ds, text
        .equ LCD_TEXTFORWIDTH, 144 @ ds, text, expected_width, plen -> r0
        .equ LCD_NEXTFONTNR, 148 @ nr -> r0
        .equ LCD_PREVFONTNR, 152 @ nr -> r0
        .equ LCD_SWITCHFONT, 156 @ ds, nr
        .equ LCD_TOGGLEFONTT, 160 @ nr -> r0
        .equ LCD_DRAW_MENU_BG, 164
        .equ LCD_DRAW_MENU_KEY, 168 @ n, s, highlight
        .equ LCD_DRAW_MENU_KEYS, 172 @ keys
        .equ LCD_PRINT, 176 @ ds, fmt, ...
        .equ LCD_FOR_CALC, 180 @ what -> r0
        .equ GET_WDAY_SHORTCUT, 184 @ day -> r0
        .equ GET_MONTH_SHORTCUT, 188 @ month -> r0
        .equ JULIAN_DAY, 192 @ d -> r0
        .equ JULIAN_TO_DATE, 196 @ julian_day, d
        .equ GET_HW_ID, 200 @ -> r0
        .equ RTC_READ, 204 @ tm, dt
        .equ RTC_WRITE, 208 @ tm, dt
        .equ RTC_READ_CENTURY, 212 @ -> r0
        .equ RTC_WRITE_CENTURY, 216 @ cent
        .equ RTC_READ_MIN, 220 @ -> r0
        .equ RTC_READ_SEC, 224 @ -> r0
        .equ RTC_WAKEUP_DELAY, 228
        .equ READ_POWER_VOLTAGE, 232 @ -> r0
        .equ GET_LOWBAT_STATE, 236 @ -> r0
        .equ GET_VBAT, 240 @ -> r0
        .equ START_BUZZER_FREQ, 244 @ freq
        .equ STOP_BUZZER, 248
        .equ BEEP_VOLUME_UP, 252
        .equ BEEP_VOLUME_DOWN, 256
        .equ GET_BEEP_VOLUME, 260 @ -> r0
        .equ MARK_REGION, 264 @ id -> r0
        .equ NO_REGION, 268
        .equ SET_RESET_MAGIC, 272 @ value
        .equ IS_RESET_STATE_FILE, 276 @ -> r0
        .equ GET_RESET_STATE_FILE, 280 @ -> r0
        .equ SET_RESET_STATE_FILE, 284 @ str
        .equ USB_POWERED, 288 @ -> r0
        .equ AUX_BUF_PTR, 292 @ -> r0
        .equ WRITE_BUF_PTR, 296 @ -> r0
        .equ PRINT_BYTE, 300 @ b
        .equ PRINTER_GET_DELAY, 304 @ -> r0
        .equ PRINTER_SET_DELAY, 308 @ val
        .equ PRINTER_ADVANCE_BUF, 312 @ what
        .equ PRINTER_BUSY_FOR, 316 @ what -> r0
        .equ RTC_CHECK_UNSET, 320
        .equ RUN_SET_TIME, 324
        .equ RUN_SET_DATE, 328
        .equ DISP_DISK_INFO, 332 @ hdr
        .equ FILE_SELECTION_SCREEN, 336 @ title, base_dir, ext, sel_fn, disp_new, overwrite_check, data -> r0
        .equ POWER_CHECK_SCREEN, 340 @ -> r0
        .equ HANDLE_MENU, 344 @ menu_id, action, cur_line -> r0
        .equ RB_STR, 348 @ val -> r0
        .equ SEL_STR, 352 @ val -> r0
        .equ OPT_STR, 356 @ s, txt, val -> r0
        .equ DATE_STR, 360 @ s, txt -> r0
        .equ TIME_STR, 364 @ s, txt -> r0
        .equ READ_FILE_ITEMS, 368 @ file lists (see dmcp.h)
        .equ SORT_FILE_ITEMS, 372 @ file lists (see dmcp.h)
        .equ CREATE_SCREENSHOT, 376 @ report_error -> r0
        .equ KEY_EMPTY, 380 @ -> r0
        .equ KEY_PUSH, 384 @ k1 -> r0
        .equ KEY_TAIL, 388 @ -> r0
        .equ KEY_POP, 392 @ -> r0
        .equ KEY_POP_LAST, 396 @ -> r0
        .equ KEY_POP_ALL, 400
        .equ KEY_TO_NR, 404 @ key -> r0
        .equ WAIT_FOR_KEY_PRESS, 408
        .equ RUNNER_GET_KEY, 412 @ repeat -> r0
        .equ RUNNER_GET_KEY_DELAY, 416 @ repeat, timeout, rep0, rep1, rep1tout -> r0
        .equ WAIT_FOR_KEY_RELEASE, 420 @ tout
        .equ RUNNER_KEY_TOUT_VALUE, 424 @ first -> r0
        .equ RUNNER_KEY_TOUT_INIT, 428 @ slow
        .equ TOGGLE_SLOW_AUTOREPEAT, 432 @ -> r0
        .equ IS_SLOW_AUTOREPEAT, 436 @ -> r0
        .equ RESET_AUTO_OFF, 440
        .equ IS_AUTO_OFF, 444 @ -> r0
        .equ IS_MENU_AUTO_OFF, 448 @ -> r0
        .equ SYS_AUTO_OFF_CNT, 452 @ -> r0
        .equ PRINT_DMY_DATE, 456 @ s, sz, dt, append, shortmon, sep_arg
        .equ PRINT_CLK24_TIME, 460 @ t, sz, tm, disp_sec, disp_dow
        .equ CHECK_CREATE_DIR, 464 @ dir -> r0
        .equ SET_FAT_LABEL, 468 @ label
        .equ FILE_EXISTS, 472 @ fn -> r0
        .equ SYS_DISK_OK, 476 @ -> r0
        .equ SYS_DISK_WRITE_ENABLE, 480 @ val -> r0
        .equ SYS_DISK_CHECK_VALID, 484
        .equ SYS_IS_DISK_WRITE_ENABLE, 488 @ -> r0
        .equ SYS_CLEAR_WRITE_BUF_USED, 492
        .equ SYS_WRITE_BUF_USED, 496 @ -> r0
        .equ SYS_TIMER_DISABLE, 500 @ timer_ix
        .equ SYS_TIMER_START, 504 @ timer_ix, ms_value
        .equ SYS_TIMER_ACTIVE, 508 @ timer_ix -> r0
        .equ SYS_TIMER_TIMEOUT, 512 @ timer_ix -> r0
        .equ SYS_DELAY, 516 @ ms_delay
        .equ SYS_TICK_COUNT, 520 @ -> r0
        .equ SYS_CURRENT_MS, 524 @ -> r0
        .equ SYS_CRITICAL_START, 528
        .equ SYS_CRITICAL_END, 532
        .equ SYS_SLEEP, 536
        .equ SYS_FREE_MEM, 540 @ -> r0
        .equ SYS_RESET, 544
        .equ SYS_LAST_KEY, 548 @ -> r0
        .equ RUN_HELP, 552
        .equ DRAW_POWER_OFF_IMAGE, 556 @ allow_errors
        .equ RESET_OFF_IMAGE_CYCLE, 560
        .equ F_OPEN, 564 @ fp, path, mode -> r0
        .equ F_CLOSE, 568 @ fp -> r0
        .equ F_READ, 572 @ fp, buff, btr, br -> r0
        .equ F_WRITE, 576 @ fp, buff, btw, bw -> r0
        .equ F_LSEEK, 580 @ fp, ofs -> r0
        .equ RUN_HELP_FILE, 584 @ help_file
        .equ SET_BUZZER, 588 @ pin1val, pin2val
        .equ READ_KEY, 592 @ k1, k2 -> r0
        .equ GET_TIM1_TIMER, 596 @ -> r0
        .equ UPDATE_BMP_FILE_HEADER, 600 @ fp, width, height, bg_color -> r0
        .equ MAKE_DATE_FILENAME, 604 @ str, dir, ext
        .equ REVERSE_BYTE, 608 @ x -> r0
        .equ F_RENAME, 612 @ path_old, path_new -> r0
        .equ FILE_SIZE, 616 @ fn -> r0
        .equ START_TIMER2, 620 @ div32
        .equ START_TIMER3, 624 @ div16
        .equ STOP_TIMER2, 628
        .equ STOP_TIMER3, 632
        .equ SUSPENDED_BG_KEY_READ, 636
        .equ RESUME_BG_KEY_READ, 640
        .equ LCD_REFRESH_DMA, 644
        .equ LCD_REFRESH_WAIT, 648
        .equ LCD_TEXTTOBOX, 652 @ ds, x, width, text, from_right, align_right
        .equ ITEM_SEL_INIT, 656 @ st
        .equ ITEM_SEL_REINIT, 660 @ st
        .equ ITEM_SEL_HEADER, 664 @ st, update
        .equ ITEM_SEL_ENGINE, 668 @ st, upd -> r0
        .equ SYS_FLASHING_INIT, 672 @ writes flash: not for programs
        .equ SYS_FLASHING_FINISH, 676 @ writes flash: not for programs
        .equ SYS_FLASH_ERASE_BLOCK, 680 @ writes flash: not for programs
        .equ SYS_FLASH_WRITE_BLOCK, 684 @ writes flash: not for programs
        .equ MSG_BOX, 688 @ ds, txt, inv
        .equ WRITE_BUF_SIZE, 692 @ -> r0
        .equ GET_RTC_TICKS, 696 @ -> r0
        .equ RTC_UPDATE_TICKS, 700 @ -> r0
        .equ RTC_SET_ALARM, 704 @ tm, dt
        .equ RTC_CANCEL_ALARM, 708
        .equ RTC_UPDATE_TIME_SEC, 712 @ delta_sec
        .equ RUN_HELP_FILE_STYLE, 716 @ help_file, user_style_fn
        .equ PRINT_BUFFER, 720 @ buf, cnt
        .equ PRINT_IS_READY, 724 @ -> r0
        .equ RUN_MENU_ITEM_SYS, 728 @ line_id -> r0
        .equ LCD_FILL_PTRN, 732 @ x, y, dx, dy, ptrn1, ptrn2
        .equ USB_ACM_ON, 736
        .equ USB_TURN_OFF, 740
        .equ USB_IS_ON, 744 @ -> r0
        .equ ACM_PUTS, 748 @ str
        .equ SWITCH_USB_POWERED_FREQ, 752 @ -> r0
        .equ QSPI_USER_WRITE, 756 @ data, size, offset, erase -> r0
        .equ QSPI_USER_ADDR, 760 @ -> r0
        .equ QSPI_USER_SIZE, 764 @ -> r0
        .equ F_UNLINK, 768 @ path -> r0
        .equ SYS_LAST_SCAN, 772 @ k1, k2 -> r0
        .equ SYS_LARGEST_FREE_MEM, 776 @ -> r0
'''),
('dmcp', 'Call a DMCP function (U_DMCP + offset)', '''\
@ Call DMCP: U_DMCP + the function's
@ offset (.equ in prog), e.g.
@ SYS_DELAY with r0 = ms. r0-r3 in, r0
@ out; r0-r3 and r12 are lost
        ldr r3, [r11, #U_DMCP] @ DMCP for this calculator
        addw r3, r3, #\x01SYS_DELAY @ + the entry's offset
        blx r3 @ Call it (r0-r3 in, r0 out; r0-r3, r12 lost)
'''),
# ----------------------------------------------------------------- RPL
('rpl.depth', 'Need N objects on the RPL stack', '''\
@ Go to too_few unless the RPL stack
@ has 2 objects at least
        rpl Depth @ r0 = objects on the RPL stack
        cmp r0, #2 @ At least 2?
        blt \x01too_few
'''),
('rpl.pushint', 'Push an integer on the RPL stack', '''\
@ Push the integer in r4 on the RPL
@ stack (r0 = 0 if it worked)
        mov r0, \x01r4 @ The integer
        rpl PushInteger @ r0 = 0 if it worked
'''),
('rpl.popint', 'Pop an integer from the RPL stack', '''\
@ Pop an integer from the RPL stack
@ into r0; not_int if it is not one,
@ or the stack is empty
        sub sp, sp, #8 @ Room for the value
        mov r0, sp @ PopInteger writes it there
        rpl PopInteger @ r0 = 0 if it worked
        cmp r0, #0 @ (the flags survive the next 2)
        ldr r0, [sp] @ r0 = the integer
        add sp, sp, #8
        bne \x01not_int @ Not an integer, or no object
'''),
('rpl.pushtext', 'Push a text on the RPL stack', '''\
@ push_cstr: r0 = a zero-terminated
@ text: push it on the RPL stack ->
@ r0 = 0 if it worked (needs str.len)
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
@ pop_into: r0 = buffer, r1 = room:
@ pop a text into it, a zero after ->
@ r0 = 0 if done, r1 = its full length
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
('rpl.pushreal', 'Push a float (s0) as a number', '''\
@ Push s0 (a float) on the RPL stack
@ as a decimal number
        sub sp, sp, #8 @ PushFloat takes the float's address
        vstr s0, [sp] @ s0 there
        mov r0, sp
        rpl PushFloat @ r0 = 0 if it worked
        add sp, sp, #8
'''),
('rpl.popreal', 'Pop a number into s0 (a float)', '''\
@ Pop a number from the RPL stack
@ into s0, as a float
        sub sp, sp, #8 @ Room for the float
        mov r0, sp
        rpl PopFloat @ r0 = 0 if it worked
        vldr s0, [sp] @ s0 = the number
        add sp, sp, #8
'''),
('rpl.eval', 'Evaluate RPL from the program', '''\
@ Run RPL from the program: the text
@ at SRC_NAME (here 1 2 +); its results
@ stay on the stack; r0 = 0: no error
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
('rpl.load', 'Read a variable, a default if none', '''\
@ load_int: r0 = label of RPL giving
@ an integer (a variable, 0 if none)
@ -> r0 = it, -1 if anything failed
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
@ Quit storing r4 in a variable:
@ storing moves objects, this code
@ too, so it is a tail call to
@ Evaluate, the very last thing done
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
@ Quit with an error message that
@ DB48x shows (MSG_ERR's text)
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
@ Quit if EXIT was pressed (check it
@ in long loops)
        rpl Interrupted @ EXIT pressed? (it sets the error)
        cmp r0, #0
        bne \x01quit
'''),
('rpl.writefile', 'Write a buffer to a file in DATA', '''\
@ write_file: r0 = name, r1 = bytes,
@ r2 = count: write them to a file in
@ DATA -> r0 = 0 if it worked
@ (the bytes go through a text on the
@ RPL stack, dropped afterwards)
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
@ pixel: r0 = x, r1 = y, r2 = 1 black,
@ 0 white. Drawn, not sent: scr.show
@ or scr.line sends it (needs U_LCD)
@ (lines of 52 bytes, x from the right:
@ bit (399 - x) & 7 of byte (399 - x) / 8;
@ a set bit is white)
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
('scr.rect', 'Fill a rectangle, black or white', '''\
@ fill_rect: r0 = x, r1 = y, r2 = w,
@ r3 = h, r12 = 1 black, 0 white;
@ clipped to the screen; not sent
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
@ clear_screen: every pixel white
@ (not sent: scr.show sends it)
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
('scr.show', 'Send the whole screen to the LCD', '''\
@ refresh: send the whole screen to
@ the LCD, after drawing
refresh:
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_FORCED_REFRESH
        bx r3 @ DMCP returns to our caller
'''),
('scr.line', 'Send one line of the screen', '''\
@ write_line: r0 = a screen line: send
@ just it (faster than the whole
@ screen for a small change)
@ (its 2-byte header, before the line's
@ pixels: byte 0 = 1 to write it, byte 1
@ = 240 - line; byte 0 back to 0 after)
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
('key.wait', 'Wait for a key, sleeping meanwhile', '''\
@ wait_key: -> r0 = the next key; it
@ sleeps meanwhile (power.wait in its
@ loop: it switches off in time too)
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
@ poll_key: -> r0 = a key pressed if
@ one is waiting, else 0: no waiting,
@ for games that keep moving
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
@ (before a question, or after a long
@ computation)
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
('key.held', 'Keys held down now (two at once too)', '''\
@ keys_held: -> r0 = keys held down
@ now (0-2), r1 and r2 = which: for
@ held keys and two keys at once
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
@ Act on the key in r0: a cmp and beq
@ for each key (codes: the keys
@ snippet)
        cmp r0, #K_EXIT @ (key codes: the keys snippet)
        beq \x01quit
        cmp r0, #K_ENTER
        beq ky_enter
        cmp r0, #K_LEFT
        beq ky_left
        cmp r0, #K_RIGHT
        beq ky_right
'''),
('time.ms', 'Milliseconds since power-up (now_ms)', '''\
@ now_ms: -> r0 = milliseconds since
@ power-up (one DMCP call: bx, so
@ DMCP returns straight to our caller)
now_ms:
        ldr r3, [r11, #U_DMCP] @ DMCP for this calculator
        addw r3, r3, #SYS_CURRENT_MS @ + the entry
        bx r3 @ Jump: DMCP returns straight to our caller
'''),
('time.frame', 'Loop at a steady rate (frames)', '''\
@ A loop whose turns start FRAME_MS
@ apart, however long each one takes
@ (it sleeps the time left)
        .equ FRAME_MS, 20
        ldr r3, [r11, #U_DMCP] @ Now
        addw r3, r3, #SYS_CURRENT_MS
        blx r3
        mov r4, r0 @ r4 = when the next turn starts
fr_loop:
        \x01
        add r4, r4, #FRAME_MS @ The turn after
fr_wait:
        ldr r3, [r11, #U_DMCP] @ Now
        addw r3, r3, #SYS_CURRENT_MS
        blx r3
        subs r0, r4, r0 @ Time left
        ble fr_loop @ None: go
        ldr r3, [r11, #U_DMCP] @ Wait for it
        addw r3, r3, #SYS_DELAY
        blx r3
        b fr_loop
'''),
('beep', 'Beep: r0 = Hz, r1 = ms', '''\
@ beep: r0 = frequency in Hz, r1 = how
@ many milliseconds (waits meanwhile)
beep:
        push {r4, lr}
        mov r4, r1 @ r4 = how long
        mov r1, #1000 @ START_BUZZER_FREQ takes mHz
        mul r0, r0, r1
        ldr r3, [r11, #U_DMCP] @ On
        addw r3, r3, #START_BUZZER_FREQ
        blx r3
        mov r0, r4 @ Wait
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_DELAY
        blx r3
        ldr r3, [r11, #U_DMCP] @ Off
        addw r3, r3, #STOP_BUZZER
        blx r3
        pop {r4, pc}
'''),
('power.wait', 'Sleep until a key, switch off at auto-off', '''\
@ power_wait: sleep until a key comes;
@ off at DMCP's auto-off time, as DB48x
@ does. Call it in wait_key before
@ KEY_POP (needs U_SDB)
@ (with dmcp.all, drop the .equ of DMCP functions below: it has them)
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
        addw r3, r3, #LCD_FORCED_REFRESH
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
('rpl.readfile', 'Read a file of DATA into a buffer', '''\
@ read_file: r0 = name, r1 = buffer,
@ r2 = room: read a file of DATA into
@ the buffer -> r0 = 0 if it worked,
@ r1 = the file's length (all of it)
read_file:
        push {r4-r6, lr}
        sub sp, sp, #8 @ [sp]: room in, size out; [sp, 4]: size
        mov r4, r0 @ r4 = name
        mov r5, r1 @ r5 = buffer
        mov r6, r2 @ r6 = room
        mov r0, r1 @ A text of room bytes to read into
        mov r1, r2 @ (its bytes: the buffer, for now)
        rpl PushText
        cmp r0, #0
        bne rf_done
        str r6, [sp] @ ReadFile: r0 = name, r1 = the text's level,
        mov r0, r4 @ r2 = from its start, r3 = &room
        movs r1, #1
        movs r2, #0
        mov r3, sp
        rpl ReadFile
        mov r4, r0 @ r4 = its result
        ldr r0, [sp] @ The file's length
        str r0, [sp, #4]
        str r6, [sp] @ The text into the buffer (popped)
        mov r0, r5
        mov r1, sp
        rpl PopText
        mov r0, r4 @ ReadFile's result, the length
        ldr r1, [sp, #4]
rf_done:
        add sp, sp, #8
        pop {r4-r6, pc}
'''),
('str.int', 'Read a decimal number from a text', '''\
@ get_int: r0 = a text -> r0 = the
@ decimal number at its start (a minus
@ allowed), r1 = just after it (r0
@ there if no digit: nothing read)
get_int:
        movs r2, #0 @ r2 = the number so far
        movs r12, #0 @ r12 = 1 if negative
        ldrb r3, [r0]
        cmp r3, #0x2D @ A minus first?
        itt eq
        moveq r12, #1
        addeq r0, #1
gi_digit:
        ldrb r3, [r0]
        subs r3, #0x30 @ A digit: 0 to 9
        cmp r3, #9
        bhi gi_end
        movs r1, #10
        mla r2, r2, r1, r3 @ number * 10 + the digit
        adds r0, #1
        b gi_digit
gi_end:
        mov r1, r0 @ r1 = after it
        cmp r12, #0
        ite ne
        rsbne r0, r2, #0
        moveq r0, r2
        bx lr
'''),
('str.len', 'Length of a zero-terminated text', '''\
@ cstrlen: r0 = a zero-terminated
@ text -> r0 = its length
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
@ same_text: r0, r1 = two
@ zero-terminated texts -> r0 = 1 if
@ they are equal, else 0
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
@ put_str: r0 = where to write, r1 = a
@ zero-terminated text -> r0 = the
@ end of it there, to add more
put_str:
        ldrb r2, [r1], #1 @ A byte
        strb r2, [r0], #1 @ copied
        cmp r2, #0 @ until the zero (copied too)
        bne put_str
        subs r0, #1 @ r0 = the zero
        bx lr
'''),
('str.num', 'Write a number in decimal', '''\
@ put_num: r0 = where to write, r1 = a
@ number (signed) -> r0 = the end, a
@ zero there (str.int reads one)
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
@ memcopy: r0 = destination, r1 =
@ source, r2 = bytes (forward: fine
@ when the destination is lower)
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
@ memfill: r0 = address, r1 = a byte,
@ r2 = how many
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
('math.mod', 'Divide: r0 / r1 and the remainder', '''\
@ r2 = r0 / r1, r3 = the remainder
@ (unsigned; sdiv for signed)
        udiv r2, r0, r1 @ r2 = r0 / r1 (sdiv if signed)
        mls r3, r2, r1, r0 @ r3 = r0 - r2 * r1, the remainder
'''),
('math.abs', 'r0 = |r0|', '''\
@ r0 = |r0| (signed)
        cmp r0, #0 @ Negative?
        it lt
        rsblt r0, r0, #0 @ Then 0 - r0
'''),
('math.fixed', 'Multiply 16.16 fixed point', '''\
@ r0 = r0 * r1 in 16.16 fixed point
@ (16 bits of fraction): the 64-bit
@ product, its middle 32 bits kept
        smull r0, r1, r0, r1 @ r1:r0 = r0 * r1, 64 bits (32.32)
        lsr r0, r0, #16 @ The middle 32 bits: 16.16
        orr r0, r0, r1, lsl #16
'''),
('rand', 'Random number 0..r0-1', '''\
@ random: r0 = n -> r0 = 0..n-1
@ (xorshift32, needs U_SEED: seed it
@ once, with the time say; not 0)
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
@ Integer to float (s0), and back
@ (rounding toward 0)
        vmov s0, r0 @ s0 = r0 as a float:
        vcvt.f32.s32 s0, s0 @ the bits moved, then converted
        \x01
        vcvt.s32.f32 s0, s0 @ and back (toward 0)
        vmov r0, s0
'''),
]

# prog has find_dmcp
_P = [k for k, e in enumerate(SNIPPETS) if e[0] == 'prog'][0]
SNIPPETS[_P] = SNIPPETS[_P][:2] + (SNIPPETS[_P][2].replace(
    '{DMCP_FIND}', DMCP_FIND),)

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
        assert len(desc) <= 60, (name, desc)
        head = text.split('\n')[:4]  # the list's preview: what it does
        assert head[0].startswith('@ '), name
        assert '<>' not in text, name   # (the file's cursor mark)
        assert all(len(h) <= 39 for h in head
                   if h.startswith('@ ') and not h.startswith('@    ')), name
        assert text.count(CURSOR) <= 1, name
    return sorted(((n, d, align(t)) for n, d, t in SNIPPETS),
                  key=lambda e: e[0])
