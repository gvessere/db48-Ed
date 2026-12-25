@ ============================================================================
@  Talking to DB48x: the name, EdData, the scratch memory, loading,
@  saving, building and leaving
@ ============================================================================

@ ----------------------------------------------------------------------------
@  Calling the native API. Each call that can allocate RPL memory is
@  followed by relocate, since a garbage collection may have moved the
@  scratch.
@ ----------------------------------------------------------------------------
@ eval_src: r0 = zero-terminated RPL source -> r0 = 0 if no error
eval_src:
        push {r4, lr}
        mov r4, r0
        bl keep_keys            @ (DB48x must not see the keys)
        mov r0, r4
        bl cstrlen
        mov r1, r0
        mov r0, r4
        rpl Evaluate
        mov r4, r0
        cmp r4, #0              @ Failed (no memory, or EXIT pressed while
        beq es_ok               @ it ran: Interrupted): we deal with it, so
        ldr r0, =SRC_CLRERR     @ the error must not stay set (the next
        ldr r1, [r11, #U_BASE]  @ calls, and our exit, would fail too)
        add r0, r0, r1
        movs r1, #10
        rpl Evaluate
es_ok:
        bl relocate
        mov r0, r4
        pop {r4, pc}

@ eval_lbl: r0 = label of the source
eval_lbl:
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        b eval_src

@ push_text: r0 = bytes, r1 = count -> r0 = 0 if done
push_text:
        push {r4, lr}
        rpl PushText
        mov r4, r0
        bl relocate
        mov r0, r4
        pop {r4, pc}

@ pop_text: r0 = buffer, r1 = room -> r0 = 0 if done, r1 = full length
pop_text:
        push {r4, lr}
        str r1, [r11, #U_TLEN]
        addw r1, r11, #U_TLEN
        rpl PopText
        ldr r1, [r11, #U_TLEN]
        pop {r4, pc}

@ pop_int: -> r0 = 0 if done, r1 = the integer
pop_int:
        push {r4, lr}
        addw r0, r11, #U_INT
        rpl PopInteger
        ldr r1, [r11, #U_INT]
        pop {r4, pc}

@ drop_to: r0 = depth: drop what is above it
drop_to:
        push {r4, lr}
        mov r4, r0
dto_loop:
        rpl Depth
        cmp r0, r4
        ble dto_done
        ldr r0, =SRC_DROP
        bl eval_lbl
        cmp r0, #0
        beq dto_loop
dto_done:
        pop {r4, pc}

@ cstrlen: r0 = zero-terminated text -> r0 = its length
cstrlen:
        mov r1, r0
csl_loop:
        ldrb r2, [r1], #1
        cmp r2, #0
        bne csl_loop
        subs r0, r1, r0
        subs r0, #1
        bx lr

@ ----------------------------------------------------------------------------
@  The scratch (a data object: DataBytes gives its address)
@  Its first 16 bytes are a signature: SIG0, r11, U_BASE, SIG1 ^ r11.
@  None of it is a constant of the program, so only the scratch has it.
@ ----------------------------------------------------------------------------
        .equ SIG0, 0x2A456421   @ "!dE*"
        .equ SIG1, 0x6D654D21

@ sig_at: r0 = address -> r0 = 1 if the signature is there
sig_at:
        ldr r1, [r0]
        ldr r2, =SIG0
        cmp r1, r2
        bne sa_no
        ldr r1, [r0, #4]
        cmp r1, r11
        bne sa_no
        ldr r1, [r0, #8]
        ldr r2, [r11, #U_BASE]
        cmp r1, r2
        bne sa_no
        ldr r1, [r0, #12]
        ldr r2, =SIG1
        eor r2, r2, r11
        cmp r1, r2
        bne sa_no
        movs r0, #1
        bx lr
sa_no:
        movs r0, #0
        bx lr

@ sign: write the signature at U_SCR
sign:
        ldr r0, [r11, #U_SCR]
        ldr r1, =SIG0
        str r1, [r0]
        str r11, [r0, #4]
        ldr r1, [r11, #U_BASE]
        str r1, [r0, #8]
        ldr r1, =SIG1
        eor r1, r1, r11
        str r1, [r0, #12]
        bx lr

@ relocate: find the scratch again if it moved (it only moves down,
@ toward our code, when garbage before it is collected)
relocate:
        push {r4-r6, lr}
        ldr r4, [r11, #U_SCR]
        cmp r4, #0
        beq rl_done
        mov r0, r4
        bl sig_at
        cmp r0, #0
        bne rl_done
        ldr r5, [r11, #U_BASE]  @ Look from the end of our code up
        ldr r0, =CODE_END
        add r5, r5, r0
rl_scan:
        cmp r5, r4
        bhs rl_lost
        mov r0, r5
        bl sig_at
        cmp r0, #0
        bne rl_found
        adds r5, #1
        b rl_scan
rl_found:
        mov r0, r5
        bl scr_at
        b rl_done
rl_lost:
        movs r0, #0             @ Lost: nothing more can be done
        str r0, [r11, #U_SCR]
        ldr r0, =STR_LOST
        bl abort_msg
rl_done:
        pop {r4-r6, pc}

@ scr_at: r0 = the scratch's new address (moved, or grown: scr_grow):
@ what points into it with it
scr_at:
        str r0, [r11, #U_SCR]
        ldr r12, [r11, #U_BUFOFF]
        add r1, r0, r12
        str r1, [r11, #U_BUF]
        ldr r1, [r11, #U_XDATA] @ EdARM.bin moved with it
        cmp r1, #0
        beq sa_data
        ldr r12, [r11, #U_XOFF]
        add r1, r0, r12
        str r1, [r11, #U_XDATA]
sa_data:
        ldr r1, [r11, #U_DATA]  @ EdData.bin moved with it
        cmp r1, #0
        beq sa_done
        ldr r12, [r11, #U_DOFF]
        add r1, r0, r12
        str r1, [r11, #U_DATA]
sa_done:
        bx lr

@ abort_msg: r0 = label of the message: stop with it (see main_abort)
abort_msg:
        push {r4, lr}
        bl set_msg
        movs r0, #1
        str r0, [r11, #U_ABORT]
        pop {r4, pc}

@ ot_abort: r0 = label of the message: the text could not be opened. Stop
@ with it, and leave EdData naming the previous text (see fail_state):
@ else the next start would try this one again, and stop again
ot_abort:
        movs r1, #1
        str r1, [r11, #U_OFAIL]
        b abort_msg

@ fail_state: after ot_abort, push the EdData that opens the previous
@ text next time (none: the Open list) -> U_EXIT 5 if it could be pushed
fail_state:
        push {r4, lr}
        addw r0, r11, #U_PREV   @ The same name: none
        addw r1, r11, #U_NAME
        bl str_eq
        cmp r0, #0
        itt ne
        movne r0, #0
        strbne r0, [r11, #U_PREV]
        addw r0, r11, #U_PROMPT
        addw r1, r11, #U_PREV
        bl sb_str
        movs r0, #1             @ (from its top, its language found again)
        str r0, [r11, #U_OPENED]
        bl state_text
        movs r0, #1             @ (the clipboard of last time, as it was)
        bl data_push
        cmp r0, #0
        bne fs_done
        movs r0, #5
        str r0, [r11, #U_EXIT]
fs_done:
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  read_args: the name at level 1 (if it is a text) and EdData
@ ----------------------------------------------------------------------------
read_args:
        push {r4-r6, lr}
        rpl Depth
        cmp r0, #0
        beq ra_state
        ldr r0, =SRC_ISTEXT     @ Level 1 a text?
        bl eval_lbl
        cmp r0, #0
        bne ra_state
        bl pop_int
        cmp r1, #0
        beq ra_state
        movs r0, #1
        str r0, [r11, #U_D0]
        ldr r0, =SRC_DUP        @ Copy it (it stays there until we leave)
        bl eval_lbl
        addw r0, r11, #U_NAME
        movs r1, #63
        bl pop_text
        cmp r1, #63
        it gt
        movgt r1, #63
        addw r0, r11, #U_NAME
        movs r2, #0
        strb r2, [r0, r1]
ra_state:
        ldr r0, [r9]            @ No data objects before API 5 (Ed stops
        cmp r0, #5              @ then: see start)
        blt ra_done
        bl data_get             @ EdData: r0 = its bytes, r1 = how many
        cmp r1, #0
        blt ra_done
        cmp r1, #4
        blt ra_drop
        ldr r2, [r0]            @ The state text's length (at most what
        subs r1, #4             @ follows, and what U_TMP holds)
        cmp r2, r1
        it hi
        movhi r2, r1
        movw r12, #TMPN - 1
        cmp r2, r12
        it gt
        movgt r2, r12
        mov r6, r2
        adds r1, r0, #4
        addw r0, r11, #U_TMP
        bl memcopy
        addw r4, r11, #U_TMP
        movs r0, #0
        strb r0, [r4, r6]
        ldr r0, =SRC_DROP       @ (the data object)
        bl eval_lbl
        mov r1, r6
        cmp r1, #0
        beq ra_done
@ name, cursor, top, font, menus, column width, flags, previous name
        addw r5, r11, #U_PREV   @ The name of last time: in U_PREV first
        mov r0, r4
        mov r1, r5
        bl get_line
        mov r4, r0
        bl get_num
        mov r6, r1              @ cursor
        bl get_num
        str r1, [r11, #U_TOP]
        mov r4, r0
        addw r0, r11, #U_NAME   @ Same name as last time (or none)?
        ldrb r1, [r0]
        cmp r1, #0
        beq ra_same
        mov r1, r5
        bl str_eq
        cmp r0, #0
        bne ra_cursor
        movs r0, #0             @ Another one: start at the top, and last
        str r0, [r11, #U_TOP]   @ time's is the previous one (in U_PREV)
        mov r0, r4
        bl ra_options
        movs r0, #0             @ (its language: found again)
        str r0, [r11, #U_LANGST]
        b ra_done
ra_same:
        addw r0, r11, #U_NAME   @ None given: last time's
        mov r1, r5
        bl sb_str
ra_cursor:
        str r6, [r11, #U_GS]    @ (the cursor once loaded, see open_text)
        mov r0, r4
        bl ra_options
        mov r1, r5              @ and the previous name of last time
        bl get_line
        b ra_done               @ (the data object is dropped already)
ra_drop:
        ldr r0, =SRC_DROP       @ (the data object)
        bl eval_lbl
ra_done:
        pop {r4-r6, pc}

@ ra_options: r0 = state text at the font -> r0 = after the flags
ra_options:
        push {r4, lr}
        bl get_num
        cmp r1, #NFONTS
        it lo
        strlo r1, [r11, #U_FONT]
        bl get_num
        cmp r1, #3
        it ls
        strls r1, [r11, #U_MENUS]
        bl get_num
        cmp r1, #NCOLWS
        it lo
        strlo r1, [r11, #U_COLW]
        bl get_num
        and r2, r1, #1
        str r2, [r11, #U_HELPL]
        ubfx r2, r1, #1, #1
        str r2, [r11, #U_LNUM]
        ubfx r2, r1, #2, #1
        str r2, [r11, #U_AUTOB]
        ubfx r2, r1, #3, #1
        str r2, [r11, #U_MODE]
        ubfx r2, r1, #4, #1
        str r2, [r11, #U_NUM]
        ubfx r2, r1, #5, #1
        str r2, [r11, #U_CAPS]
        ubfx r2, r1, #6, #2     @ Size of menus and bars (small, gone,
        cmp r2, #2              @ becomes medium)
        it hs
        movhs r2, #1
        str r2, [r11, #U_UISZ]
        ubfx r2, r1, #8, #1     @ Heavier glyphs
        str r2, [r11, #U_HEAVY]
        mov r4, r0              @ The line after the previous name: more
        bl skip_line            @ settings, + 1 (0 or none: the defaults)
        bl get_num
        subs r1, #1
        blt rao_done
        and r2, r1, #3
        str r2, [r11, #U_SMOOTH]
        ubfx r2, r1, #2, #2
        str r2, [r11, #U_REPD]
        ubfx r2, r1, #4, #3
        cmp r2, #4
        it hi
        movhi r2, #2
        str r2, [r11, #U_REPR]
        ubfx r2, r1, #7, #2
        str r2, [r11, #U_BDLY]
        ubfx r2, r1, #9, #1
        str r2, [r11, #U_PAIR]
        ubfx r2, r1, #10, #1
        str r2, [r11, #U_INDENT]
        ubfx r2, r1, #11, #1
        eor r2, r2, #1
        str r2, [r11, #U_NOBUSY]
        ubfx r2, r1, #12, #2    @ List font (kept ^ 1: 0, the default, is
        eor r2, r2, #1          @ Terminus 20), its 2 low bits; the
        ubfx r3, r1, #20, #3    @ others from bit 20
        orr r2, r2, r3, lsl #2
        cmp r2, #NFONTS
        it lo
        strlo r2, [r11, #U_LISTF]
        ubfx r2, r1, #14, #1
        str r2, [r11, #U_CLINE]
        ubfx r2, r1, #15, #3
        cmp r2, #5
        it hi
        movhi r2, #0
        str r2, [r11, #U_LANGST]
        ubfx r2, r1, #18, #1
        str r2, [r11, #U_BARF]
        ubfx r2, r1, #19, #1
        str r2, [r11, #U_WRAP]
rao_done:
        mov r0, r4
        pop {r4, pc}

@ skip_line: r0 = text -> r0 = the start of its next line (or its end)
skip_line:
        ldrb r2, [r0]
        cmp r2, #0
        beq skl_done
        adds r0, #1
        cmp r2, #10
        bne skip_line
skl_done:
        bx lr

@ get_line: r0 = text, r1 = where to copy its first line (63 bytes at
@ most) -> r0 = start of the next line
get_line:
        movs r3, #0
gli_loop:
        ldrb r2, [r0]
        cmp r2, #0
        beq gli_end
        adds r0, #1
        cmp r2, #10
        beq gli_end
        cmp r3, #63
        bge gli_loop
        strb r2, [r1, r3]
        adds r3, #1
        b gli_loop
gli_end:
        movs r2, #0
        strb r2, [r1, r3]
        bx lr

@ get_num: r0 = text -> r1 = the number on its first line, r0 = next line
get_num:
        movs r1, #0
gn_loop:
        ldrb r2, [r0]
        cmp r2, #0
        beq gn_end
        adds r0, #1
        cmp r2, #10
        beq gn_end
        subs r2, #'0'
        cmp r2, #10
        bhs gn_loop
        movs r3, #10
        mla r1, r1, r3, r2
        b gn_loop
gn_end:
        bx lr

@ str_eq: r0, r1 = zero-terminated texts -> r0 = 1 if the same
str_eq:
        ldrb r2, [r0], #1
        ldrb r3, [r1], #1
        cmp r2, r3
        bne se_no
        cmp r2, #0
        bne str_eq
        movs r0, #1
        bx lr
se_no:
        movs r0, #0
        bx lr

@ ----------------------------------------------------------------------------
@  open_text: load the file or variable U_NAME into a new scratch
@    r4 its length   r5 free memory, then the scratch size
@ ----------------------------------------------------------------------------
open_text:
        push {r4-r8, lr}
        addw r0, r11, #U_NAME   @ No name (the first time): the variable
        ldrb r0, [r0]           @ Untitled, and the Open list at once
        cmp r0, #0              @ (EXIT there: Untitled, Open at hand)
        bne ot_named
        addw r0, r11, #U_NAME
        ldr r1, =STR_UNTITLED
        bl sb_lbl
        movs r0, #1
        str r0, [r11, #U_AUTOOPEN]
ot_named:
        movs r0, #0
        str r0, [r11, #U_ISPGM]
        bl name_kind            @ File (.txt) or variable?
        cmp r0, #0
        blt ot_badname
        str r0, [r11, #U_ISVAR]
        cmp r0, #0
        beq ot_file
        addw r0, r11, #U_NAME   @ A variable: not a command's name
        bl var_name_ok
        cmp r0, #0
        beq ot_cmdname
ot_file:
        ldr r0, [r11, #U_GS]    @ (the cursor from EdData, kept in
        str r0, [r11, #U_CX]    @ U_CX for now)
        movs r0, #0
        str r0, [r11, #U_GS]
        str r0, [r11, #U_LOADF]
        ldr r0, [r11, #U_ISVAR]
        cmp r0, #0
        bne ot_rcl
@ A file is read by ReadFile straight into the buffer: RCL would make a
@ text of it first, and the buffer a second copy. Here its size first.
        str r0, [r11, #U_TLEN]  @ (no room: only the size)
        addw r0, r11, #U_NAME
        movs r1, #0
        movs r2, #0
        addw r3, r11, #U_TLEN
        rpl ReadFile
        cmp r0, #0
        bne ot_fnew
        ldr r4, [r11, #U_TLEN]
        movs r0, #1
        str r0, [r11, #U_LOADF]
        b ot_free
ot_fnew:
        ldr r0, =SRC_ERRMCLR    @ Not there (its message on the stack)
        bl eval_lbl
        b ot_newmsg
ot_rcl:
        addw r0, r11, #U_TMP    @ A variable: IFERR name RCL ... (no copy:
                                @ RCL gives the variable's own text)
        ldr r1, =SRC_IFERR
        bl sb_lbl
        bl sb_name
        ldr r1, =SRC_LOAD2
        bl sb_lbl
        addw r0, r11, #U_TMP
        bl eval_src
        cmp r0, #0
        bne ot_nomem
        bl pop_int              @ 0 loaded, 1 not there (or another error,
        cmp r1, #0              @ its message is on the stack), 2 not a
        beq ot_loaded           @ text, 3 a program (its source loaded)
        cmp r1, #2
        beq ot_nottext
        cmp r1, #3
        bne ot_newmsg
        movs r0, #1
        str r0, [r11, #U_ISPGM]
        b ot_loaded
ot_newmsg:
        addw r0, r11, #U_MSGBUF @ "New file (message)"
        ldr r1, =STR_NEWFILE
        bl sb_lbl
        mov r4, r0
        movs r1, #40
        mov r0, r4
        bl pop_text
        cmp r1, #40
        it gt
        movgt r1, #40
        movs r0, #')'
        strb r0, [r4, r1]
        adds r1, #1
        movs r0, #0
        strb r0, [r4, r1]
        movs r0, #1
        str r0, [r11, #U_MSG]
        ldr r0, =SRC_EMPTY      @ and an empty text instead
        bl eval_lbl
ot_loaded:
        ldr r0, =SRC_DUP        @ Its length
        bl eval_lbl
        addw r0, r11, #U_TMP
        movs r1, #0
        bl pop_text
        mov r4, r1
ot_free:
        ldr r0, =SRC_FREE       @ Free memory
        bl eval_lbl
        cmp r0, #0
        bne ot_nomem
        bl pop_int
        mov r5, r1
@ Size: S_UNDO + undo log + text + room to type. Set aside first:
@ RESERVE, and what building takes (Assemble works on the buffer: its
@ tables and output, about half the text plus 16K).
@ Of the rest a quarter is room to type (SLACKMIN to SLACKMAX), the
@ rest the undo log. The whole is at most SCRMAX (it is copied from the
@ flash when pushed).
        movw r0, #RESERVE + 64
        subs r5, r5, r0
        movw r0, #S_UNDO
        subs r5, r5, r0
        bl fonts_room           @ At the scratch's end: EdData.bin's and
                                @ EdARM.bin's first parts, then the fonts
        str r0, [r11, #U_FRES]  @ in use, whatever the text's (others are
        movw r1, #D_RES + X_RES @ read only if they fit: fonts_sync)
        add r0, r0, r1
        subs r5, r5, r0
        subs r5, r5, r4         @ r5 = room after the text
        lsr r1, r4, #1          @ What building needs
        add r1, r1, #16384
        subs r6, r5, r1         @ r6 = the rest
        movw r0, #SLACKMIN + UNDOMIN
        cmp r6, r0
        bge ot_share
        cmp r5, r0              @ Tight: the least of each, building
        blt ot_nomem            @ may run out of memory
        movw r7, #SLACKMIN
        movw r8, #UNDOMIN
        b ot_size
ot_share:
        lsr r7, r6, #2          @ A quarter to type in
        movw r0, #SLACKMIN
        cmp r7, r0
        it lt
        movlt r7, r0
        ldr r0, =SLACKMAX
        cmp r7, r0
        it gt
        movgt r7, r0
        sub r8, r6, r7          @ the rest for undo, less FWFREE (RPL
        ldr r0, =UNDOFW + FWFREE @ memory left free: DB48x draws fonts
        cmp r8, r0              @ in it, in a few calls) if it keeps
        bls ot_fw1              @ UNDOFW (fonts may need it); not more
        sub r8, r8, #FWFREE     @ than SCRMAX in all
        b ot_fw2
ot_fw1:
        ldr r0, =UNDOFW
        cmp r8, r0
        it hi
        movhi r8, r0
ot_fw2:
        ldr r0, =SCRMAX
        movw r1, #S_UNDO
        subs r0, r0, r1
        subs r0, r0, r4
        subs r0, r0, r7
        movw r1, #D_RES + X_RES
        subs r0, r0, r1
        ldr r1, [r11, #U_FRES]
        subs r0, r0, r1
        cmp r8, r0
        it gt
        movgt r8, r0
        movw r0, #UNDOMIN
        cmp r8, r0
        it lt
        movlt r8, r0
ot_size:
        str r8, [r11, #U_UNDOSZ]
        movw r0, #S_UNDO
        add r0, r0, r8
        str r0, [r11, #U_BUFOFF]
        add r5, r0, r4          @ Scratch size, EdData.bin at its end
        add r5, r5, r7
        movw r0, #D_RES + X_RES
        add r5, r5, r0
        ldr r0, [r11, #U_FRES]
        add r5, r5, r0
        mov r0, r5              @ A data object (a runtime buffer, never
        rpl NewData             @ stored), whose bytes DataBytes gives
        cmp r0, #0
        bne ot_nomem
        movs r0, #1
        addw r1, r11, #U_INT
        addw r2, r11, #U_TLEN
        rpl DataBytes
        cmp r0, #0
        bne ot_lost
        ldr r0, [r11, #U_INT]
        str r0, [r11, #U_SCR]
        str r5, [r11, #U_SCRN]
        bl sign
        ldr r0, [r11, #U_SCR]
        ldr r12, [r11, #U_BUFOFF]
        add r0, r0, r12
        str r0, [r11, #U_BUF]
        movs r0, #0
        str r0, [r11, #U_XDATA]
        str r0, [r11, #U_FMASK] @ (no font read yet)
        str r0, [r11, #U_FASK]
        addw r1, r11, #U_FOFS   @ (no font in memory)
        movs r2, #NFONTS
ot_nofont:
        str r0, [r1], #4
        subs r2, #1
        bne ot_nofont
        ldr r0, [r11, #U_FRES]
        sub r0, r5, r0
        str r0, [r11, #U_FOFF]
        movw r1, #X_RES
        sub r0, r0, r1
        str r0, [r11, #U_XOFF]
        movw r1, #D_RES
        sub r0, r0, r1
        str r0, [r11, #U_DOFF]
        ldr r1, [r11, #U_BUFOFF]
        sub r0, r0, r1
        str r0, [r11, #U_CAP]
        sub r1, r0, r4          @ The text at the end of the buffer
        str r1, [r11, #U_GE]
        movs r0, #0
        str r0, [r11, #U_GS]
        bl nl_reset
        ldr r0, [r11, #U_LOADF]
        cmp r0, #0
        beq ot_pop
        str r4, [r11, #U_TLEN]  @ The file, read into the end of the
        addw r0, r11, #U_NAME   @ buffer (the scratch is level 1)
        movs r1, #1
        ldr r2, [r11, #U_BUFOFF]
        ldr r3, [r11, #U_GE]
        add r2, r2, r3
        addw r3, r11, #U_TLEN
        rpl ReadFile
        mov r6, r0
        bl relocate
        cmp r6, #0
        bne ot_readerr
        ldr r0, [r11, #U_TLEN]  @ (changed meanwhile?)
        cmp r0, r4
        bne ot_readerr
        b ot_read
ot_pop:
        ldr r0, =SRC_SWAP       @ The text (it is under the scratch)
        bl eval_lbl
        ldr r0, [r11, #U_BUF]
        ldr r1, [r11, #U_GE]
        add r0, r0, r1
        mov r1, r4
        bl pop_text
        cmp r0, #0
        bne ot_lost
ot_read:
        bl data_load            @ EdData.bin (fonts, help)
        bl xdata_load           @ EdARM.bin's first part (the catalog)
        bl fonts_sync           @ The fonts in use
        bl no_crlf              @ PC line ends: CR LF -> LF
        bl no_tabs              @ (a program's source: tabs -> spaces)
        bl text_kind            @ RPL?
        bl lang_find            @ Which language (the catalog helps)
        bl xdata_say            @ (assembly: no catalog said)
        ldr r0, [r11, #U_CX]    @ The cursor where it was
        bl move_gap
        ldr r0, [r11, #U_TOP]
        bl text_len
        ldr r1, [r11, #U_TOP]
        cmp r1, r0
        it hi
        movhi r1, r0
        mov r0, r1
        bl line_start
        str r0, [r11, #U_TOP]
        movs r0, #1             @ Build it once the keys stop
        str r0, [r11, #U_BDIRTY]
        bl now_ms
        str r0, [r11, #U_TKEY]
ot_quiet:
        pop {r4-r8, pc}
ot_readerr:
        ldr r0, =SRC_CLRERR
        bl eval_lbl
        ldr r0, =STR_READFAIL
        bl ot_abort
        pop {r4-r8, pc}
ot_badname:
        ldr r0, =STR_BADNAME
        bl ot_abort
        pop {r4-r8, pc}
ot_cmdname:
        ldr r0, =STR_CMDNAME
        bl ot_abort
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  data_load: EdData.bin (DATA folder) read into the scratch's end and
@  checked: its CRC-32 must be the one this Ed was built with (the file
@  comes from the same build). Read once more if not. It has only fonts
@  (its header in memory, each font read when used): without it, Ed has
@  DB48x's.
@    r4 tries left   r5 result, then the data
@ ----------------------------------------------------------------------------
data_load:
        push {r4, r5, r6, lr}
        movs r4, #2
dlo_try:
        movw r0, #D_RES
        str r0, [r11, #U_DLEN]
        ldr r0, =STR_DATAF
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        movs r1, #1             @ (the scratch is level 1)
        ldr r2, [r11, #U_DOFF]
        addw r3, r11, #U_DLEN
        rpl ReadFile
        mov r5, r0
        bl relocate
        cmp r5, #0
        bne dlo_missing
        ldr r0, [r11, #U_DLEN]
        movw r1, #D_SIZE
        cmp r0, r1
        bne dlo_bad
        ldr r5, [r11, #U_SCR]
        ldr r0, [r11, #U_DOFF]
        add r5, r5, r0
        ldr r0, [r5]            @ "EdD1"
        ldr r1, =0x31446445
        cmp r0, r1
        bne dlo_bad
        add r0, r5, #8          @ The CRC of what follows the header: the
        movw r1, #D_RES - 8     @ first part's, header's and ours
        bl crc32
        ldr r1, [r5, #4]
        cmp r0, r1
        bne dlo_bad
        ldr r1, =D_CRC
        cmp r0, r1
        bne dlo_bad
        str r5, [r11, #U_DATA]
        bl ed_descs             @ Ed's fonts can be read
        bl ui_metrics
        pop {r4, r5, r6, pc}
dlo_bad:
        subs r4, #1
        bne dlo_try
        ldr r0, =STR_BADDATA
        b dlo_none
dlo_missing:
        ldr r0, =SRC_CLRERR
        bl eval_lbl
        ldr r0, =STR_NODATA
dlo_none:
        bl set_msg
        movs r0, #0
        str r0, [r11, #U_DATA]
        bl ed_descs             @ (none: DB48x's fonts instead)
        bl ui_metrics
        pop {r4, r5, r6, pc}

@ ----------------------------------------------------------------------------
@  xdata_load: the first part of EdARM.bin (DATA), the assembly language's
@  catalog, read into the scratch after EdData.bin's header (the pairs in
@  our code unpack its texts) and checked as EdData.bin. Without it, no catalog (a message if
@  the text is assembly); its details are read one entry at a time
@  (cat_more).
@    r5 result, then the data
@ ----------------------------------------------------------------------------
xdata_load:
        push {r4, r5, r6, lr}
        movs r0, #0
        str r0, [r11, #U_XDATA]
        str r0, [r11, #U_XENT]
        str r0, [r11, #U_XWHY]
        str r0, [r11, #U_HDENT]
        movw r0, #X_RES
        str r0, [r11, #U_DLEN]
        ldr r0, =STR_ARMF
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        movs r1, #1             @ (the scratch is level 1)
        ldr r2, [r11, #U_XOFF]
        addw r3, r11, #U_DLEN
        rpl ReadFile
        mov r5, r0
        bl relocate
        cmp r5, #0
        bne xl_missing
        ldr r0, [r11, #U_DLEN]  @ (the whole file's size)
        ldr r1, =X_SIZE
        cmp r0, r1
        bne xl_bad
        ldr r5, [r11, #U_SCR]
        ldr r0, [r11, #U_XOFF]
        add r5, r5, r0
        ldr r0, [r5]            @ "EdA1"
        ldr r1, =0x31416445
        cmp r0, r1
        bne xl_bad
        add r0, r5, #8
        movw r1, #X_RES - 8
        bl crc32
        ldr r1, =X_CRC
        cmp r0, r1
        bne xl_bad
        str r5, [r11, #U_XDATA]
xl_done:
        pop {r4, r5, r6, pc}
xl_missing:
        ldr r0, =SRC_CLRERR
        bl eval_lbl
        movs r0, #2
        b xl_why
xl_bad:
        movs r0, #3
xl_why:
        str r0, [r11, #U_XWHY]
        pop {r4, r5, r6, pc}

@ xdata_say: if the text is assembly and EdARM.bin could not be read,
@ say so on the help line (U_XWHY: 2 missing, 3 damaged or another)
xdata_say:
        ldr r0, [r11, #U_XDATA]
        cmp r0, #0
        bne xs_done
        ldr r0, [r11, #U_LANG]
        cmp r0, #1
        bne xs_done
        ldr r1, [r11, #U_XWHY]
        ldr r0, =STR_NOARM
        cmp r1, #2
        beq set_msg
        ldr r0, =STR_BADARM
        cmp r1, #3
        beq set_msg
xs_done:
        bx lr

@ crc32: r0 = bytes, r1 = count -> r0 = their CRC-32 (as zlib's)
crc32:
        push {r4, lr}
        ldr r4, =0xEDB88320
        mvn r2, #0
crc_byte:
        subs r1, #1
        bmi crc_end
        ldrb r3, [r0], #1
        eor r2, r2, r3
        movs r12, #8
crc_bit:
        lsrs r2, r2, #1
        it cs
        eorcs r2, r2, r4
        subs r12, #1
        bne crc_bit
        b crc_byte
crc_end:
        mvn r0, r2
        pop {r4, pc}
        .ltorg

@ var_name_ok: r0 = a name (valid characters, < 32 bytes) -> r0 = 1 if
@ RPL takes it as a variable name, not a command (bar is BarPlot)
var_name_ok:
        push {r4, lr}
        sub sp, sp, #96
        mov r4, r0
        mov r0, sp              @ IF 'name' ToText "'name'" == THEN 1 ...
        ldr r1, =SRC_ISNAME1    @ (a command shows as its own name,
        bl sb_lbl               @ e.g. 'BarPlot' for 'bar')
        mov r1, r4
        bl sb_str
        ldr r1, =SRC_ISNAME2
        bl sb_lbl
        mov r1, r4
        bl sb_str
        ldr r1, =SRC_ISNAME3
        bl sb_lbl
        mov r0, sp
        bl eval_src
        cmp r0, #0
        bne vno_no
        bl pop_int
        mov r0, r1
        add sp, sp, #96
        pop {r4, pc}
vno_no:
        movs r0, #0
        add sp, sp, #96
        pop {r4, pc}
ot_nomem:
        ldr r0, =STR_NOMEMORY
        bl ot_abort
        pop {r4-r8, pc}
ot_lost:
        ldr r0, =STR_LOST
        bl ot_abort
        pop {r4-r8, pc}
ot_nottext:
        ldr r0, =STR_NOTTEXT
        bl ot_abort
        pop {r4-r8, pc}

@ no_crlf: the text is all after the gap: remove each CR before a LF
@ (moving the text up, the gap grows)
no_crlf:
        push {r4-r6, lr}
        ldr r4, [r11, #U_BUF]
        ldr r0, [r11, #U_GE]
        add r5, r4, r0          @ r5 = start of the text
        ldr r0, [r11, #U_CAP]
        add r4, r4, r0          @ r4 = read pointer (from the end)
        mov r6, r4              @ r6 = write pointer
        movs r3, #0             @ r3 = the byte after this one
nc_loop:
        cmp r4, r5
        bls nc_done
        ldrb r2, [r4, #-1]!
        cmp r2, #13
        bne nc_keep
        cmp r3, #10
        beq nc_loop             @ (drop it, r3 stays LF)
nc_keep:
        strb r2, [r6, #-1]!
        mov r3, r2
        b nc_loop
nc_done:
        ldr r0, [r11, #U_BUF]
        sub r0, r6, r0
        str r0, [r11, #U_GE]
        pop {r4-r6, pc}

@ no_tabs: a program's source (U_ISPGM: from ToText, which indents with
@ tabs) gets two spaces for each tab. The text is all after the gap; it
@ is copied to the gap's start, so its growth must fit in the gap (else
@ the tabs stay).
@    r4 read   r5 end   r6 write   r7 tabs
no_tabs:
        push {r4-r7, lr}
        ldr r0, [r11, #U_ISPGM]
        cmp r0, #0
        beq nt_done
        ldr r4, [r11, #U_BUF]   @ Tabs, and room for them?
        ldr r0, [r11, #U_GE]
        add r4, r4, r0
        ldr r5, [r11, #U_BUF]
        ldr r0, [r11, #U_CAP]
        add r5, r5, r0
        movs r7, #0
        mov r0, r4
nt_count:
        cmp r0, r5
        bhs nt_room
        ldrb r1, [r0], #1
        cmp r1, #9
        it eq
        addeq r7, #1
        b nt_count
nt_room:
        cmp r7, #0
        beq nt_done
        ldr r0, [r11, #U_GE]    @ (the gap: from 0 to GE)
        cmp r7, r0
        bhs nt_done
        ldr r6, [r11, #U_BUF]   @ Copied to the start, tabs expanded:
nt_copy:                        @ the writes stay behind the reads
        cmp r4, r5
        bhs nt_end
        ldrb r1, [r4], #1
        cmp r1, #9
        itt eq
        moveq r1, #' '
        strbeq r1, [r6], #1
        strb r1, [r6], #1
        b nt_copy
nt_end:
        ldr r0, [r11, #U_BUF]   @ The text before the gap now, the gap to
        sub r0, r6, r0          @ the end
        str r0, [r11, #U_GS]
        ldr r0, [r11, #U_CAP]
        str r0, [r11, #U_GE]
        movs r0, #0             @ (the cursor goes back to the start)
        bl move_gap
        bl nl_reset             @ (positions moved: lines counted again)
nt_done:
        pop {r4-r7, pc}

@ ----------------------------------------------------------------------------
@  lang_find: U_LANG for the text loaded. Kept in EdData for the same
@  text (U_LANGST); else a second extension in a file name (x.s.txt,
@  x.asm.txt: assembly; x.c.txt, x.h.txt: C; x.rs.txt: Rust); else
@  assembly for RPL, or when lines of the first 40 start with an
@  instruction or directive of the catalog (2, or 1 in a text of 2 lines
@  at most); else text.
@    r4 position   r5 lines   r6 hits   r7 lines not blank
@ ----------------------------------------------------------------------------
lang_find:
        push {r4-r8, lr}
        movs r0, #4             @ A program variable: RPL
        ldr r1, [r11, #U_ISPGM]
        cmp r1, #0
        bne lf_set
        ldr r0, [r11, #U_LANGST]
        subs r0, #1
        bge lf_set
        bl lang_ext
        cmp r0, #0
        bge lf_set
        movs r0, #4             @ A program text: RPL
        ldr r1, [r11, #U_RPL]
        cmp r1, #0
        bne lf_set
        movs r4, #0
        movs r5, #40
        movs r6, #0
        movs r7, #0
lf_line:
        mov r0, r4
        bl skip_blank
        bl chr
        cmp r0, #10
        beq lf_next
        cmp r0, #0
        beq lf_next
        adds r7, #1
        mov r0, r4
        bl lookup_at
        cmp r0, #0
        it ge
        addge r6, #1
lf_next:
        mov r0, r4
        bl next_line
        mov r4, r0
        cmp r1, #0
        beq lf_count
        subs r5, #1
        bne lf_line
lf_count:
        movs r0, #1
        cmp r6, #2
        bhs lf_set
        cmp r6, #1
        bne lf_text
        cmp r7, #2
        bls lf_set
lf_text:
        movs r0, #0
lf_set:
        str r0, [r11, #U_LANG]
        pop {r4-r8, pc}

@ lang_ext: -> r0 = the language of U_NAME's second extension, -1 if none
@    r4 name   r5 last dot   r6 the dot before
lang_ext:
        push {r4-r6, lr}
        addw r4, r11, #U_NAME
        movs r5, #0
        movs r6, #0
        mov r0, r4
lx_scan:
        ldrb r1, [r0]
        cmp r1, #0
        beq lx_end
        cmp r1, #'.'
        itt eq
        moveq r6, r5
        moveq r5, r0
        adds r0, #1
        b lx_scan
lx_end:
        mvn r0, #0
        cmp r6, #0
        beq lx_done
        adr r4, lx_tab          @ Each: language, the extension, 0
lx_try:
        ldrb r0, [r4], #1
        cmp r0, #0xFF
        beq lx_none
        adds r1, r6, #1         @ Same letters, any case, up to the dot?
lx_cmp:
        ldrb r2, [r4], #1
        ldrb r3, [r1], #1
        cmp r2, #0
        beq lx_end2
        orr r3, r3, #0x20
        cmp r2, r3
        beq lx_cmp
lx_skip:
        ldrb r2, [r4], #1       @ No: the rest of this one
        cmp r2, #0
        bne lx_skip
        b lx_try
lx_end2:
        cmp r3, #'.'
        bne lx_try
        pop {r4-r6, pc}
lx_none:
        mvn r0, #0
lx_done:
        pop {r4-r6, pc}
lx_tab:
        .byte 1, 's', 0, 1, 'a', 's', 'm', 0, 2, 'c', 0, 2, 'h', 0
        .byte 3, 'r', 's', 0, 4, 'r', 'p', 'l', 0, 0xFF
        .align 1

@ text_kind: U_RPL = 1 if the text starts with « (after spaces)
text_kind:
        push {r4, lr}
        movs r4, #0
        str r4, [r11, #U_RPL]
tk_skip:
        mov r0, r4
        bl chr
        cmp r0, #' '
        beq tk_next
        cmp r0, #10
        beq tk_next
        cmp r0, #9
        bne tk_test
tk_next:
        adds r4, #1
        b tk_skip
tk_test:
        cmp r0, #0xC2
        bne tk_done
        adds r0, r4, #1
        bl chr
        cmp r0, #0xAB
        bne tk_done
        movs r0, #1
        str r0, [r11, #U_RPL]
tk_done:
        pop {r4, pc}

@ name_kind: -> r0 = 1 variable, 0 file (a name with a dot, which must
@ end with .txt), -1 a bad name
name_kind:
        addw r0, r11, #U_NAME
        movs r2, #0             @ r2 = last dot + 1
        mov r3, r0
nk_loop:
        ldrb r1, [r3], #1
        cmp r1, #0
        beq nk_end
        cmp r1, #0x22
        beq nk_bad
        cmp r1, #0x27           @ '
        beq nk_bad
        cmp r1, #'.'
        it eq
        moveq r2, r3
        b nk_loop
nk_end:
        cmp r2, #0
        beq nk_var
        subs r3, #1             @ after the dot: txt
        subs r3, r3, r2
        cmp r3, #3
        bne nk_bad
        ldrb r1, [r2]
        orr r1, r1, #0x20
        cmp r1, #'t'
        bne nk_bad
        ldrb r1, [r2, #1]
        orr r1, r1, #0x20
        cmp r1, #'x'
        bne nk_bad
        ldrb r1, [r2, #2]
        orr r1, r1, #0x20
        cmp r1, #'t'
        bne nk_bad
        movs r0, #0
        bx lr
nk_var:                         @ A variable: a letter first, then
        addw r3, r11, #U_NAME   @ letters and digits (UTF-8 letters too:
        movs r2, #0             @ any byte from 128). RPL refuses _ and
nk_vloop:                       @ spaces in names. r2 = 1 after the first
        ldrb r1, [r3], #1
        cmp r1, #0
        beq nk_vok
        cmp r1, #0x80           @ UTF-8
        bhs nk_vnext
        orr r12, r1, #0x20      @ A letter
        sub r12, r12, #0x61
        cmp r12, #26
        blo nk_vnext
        cmp r2, #0              @ A digit, not first
        beq nk_bad
        sub r12, r1, #0x30
        cmp r12, #10
        bhs nk_bad
nk_vnext:
        movs r2, #1
        b nk_vloop
nk_vok:
        cmp r2, #0
        beq nk_bad
        movs r0, #1
        bx lr
nk_bad:
        mvn r0, #0
        bx lr

@ sb_name: r0 = buffer: the name as RPL: "name.txt" or 'Name'
sb_name:
        push {r4, lr}
        ldr r1, [r11, #U_ISVAR]
        cmp r1, #0
        ite eq
        moveq r4, #0x22
        movne r4, #0x27
        strb r4, [r0], #1
        addw r1, r11, #U_NAME
        bl sb_str
        strb r4, [r0], #1
        movs r1, #0
        strb r1, [r0]
        pop {r4, pc}

@ ask_name: prompt for a name -> r0 = 1 if one was given (in U_NAME,
@ or the previous one if nothing was typed)
ask_name:
        push {r4, lr}
        movs r0, #0
        strb r0, [r11, #U_PROMPT]
        ldr r0, =STR_OPENP
        movs r1, #0
        bl prompt
        cmp r0, #0
        beq an_done
        addw r1, r11, #U_PROMPT
        ldrb r0, [r1]
        cmp r0, #0
        bne an_copy
        addw r1, r11, #U_PREV
        ldrb r0, [r1]
        cmp r0, #0
        beq an_done
an_copy:
        addw r0, r11, #U_NAME
        bl sb_str
        movs r0, #1
an_done:
        pop {r4, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Saving. A file is stored at once. A variable cannot be stored while
@  we run (it would move us): we leave, the exit command stores it, and
@  the Ed loop starts us again where we were.
@ ----------------------------------------------------------------------------
cmd_save:
        push {r4, lr}
        ldr r0, [r11, #U_ISVAR]
        cmp r0, #0
        beq svf_file
        movs r0, #2             @ Variable: store it and come back
        str r0, [r11, #U_EXIT]
        pop {r4, pc}
svf_file:
        bl save_file
        cmp r0, #0
        bne svf_done
        ldr r0, =STR_SAVED
        bl set_msg
svf_done:
        pop {r4, pc}

@ save_file: -> r0 = 0 if the file was stored (else a message is set)
@ WriteFile writes it straight from the buffer (the gap moved to the end
@ meanwhile): no copy of the text.
@    r4 length   r5 cursor   r6 result
save_file:
        push {r4-r6, lr}
        bl cursor
        mov r5, r0
        bl text_len
        mov r4, r0
        bl move_gap
        addw r0, r11, #U_NAME   @ (the scratch is level 1)
        movs r1, #1
        ldr r2, [r11, #U_BUFOFF]
        mov r3, r4
        rpl WriteFile
        mov r6, r0
        bl relocate
        mov r0, r5
        bl move_gap
        cmp r6, #0
        bne sf_err
        movs r0, #0
        str r0, [r11, #U_DIRTY]
        pop {r4-r6, pc}
sf_err:
        rpl Depth
        mov r4, r0
        ldr r0, =SRC_ERRMCLR    @ The error message
        bl eval_lbl
        addw r0, r11, #U_MSGBUF
        movs r1, #63
        bl pop_text
        cmp r1, #63
        it gt
        movgt r1, #63
        addw r0, r11, #U_MSGBUF
        movs r2, #0
        strb r2, [r0, r1]
        movs r0, #1
        str r0, [r11, #U_MSG]
        mov r0, r4
        bl drop_to
        movs r0, #1
        pop {r4-r6, pc}

@ push_all: push the whole text as an RPL text -> r0 = 0 if done
@ (the gap goes to the end for that, and comes back)
push_all:
        push {r4-r6, lr}
        bl cursor
        mov r5, r0
        bl text_len
        mov r4, r0
        bl move_gap
        ldr r0, [r11, #U_BUF]
        mov r1, r4
        bl push_text
        mov r4, r0
        mov r0, r5
        bl move_gap
        mov r0, r4
        pop {r4-r6, pc}

@ ----------------------------------------------------------------------------
@  Building: ASM (or Text→Object for RPL) on the text. The result is
@  dropped: this only checks it. The error comes as "Line N: message".
@    r4 depth   r5 start time
@ ----------------------------------------------------------------------------
cmd_build:
        push {r4, lr}
        bl do_build
        ldr r0, [r11, #U_BSTAT] @ An error: go to it
        cmp r0, #2
        bne cbd_done
        ldr r0, [r11, #U_ERRLINE]
        cmp r0, #0
        beq cbd_done
        ldr r1, [r11, #U_CURLN]
        cmp r0, r1
        beq cbd_done
        bl goto_line
cbd_done:
        pop {r4, pc}

do_build:
        push {r4-r6, lr}
        bl show_building
        rpl Depth
        mov r4, r0
        bl now_ms
        mov r5, r0
        movs r0, #0
        str r0, [r11, #U_BDIRTY]
        ldr r0, [r11, #U_LANG]  @ RPL: CompileToObject; else Assemble
        cmp r0, #4
        beq db_rpl
@ Assembly: Assemble works on the buffer itself (the gap moved to the
@ end meanwhile), the error message comes in U_ERRMSG
        bl cursor
        mov r6, r0
        bl text_len
        str r0, [r11, #U_TLEN]
        bl move_gap
        movs r0, #0
        strb r0, [r11, #U_ERRMSG]
        movs r0, #1             @ (the scratch is level 1)
        ldr r1, [r11, #U_BUFOFF]
        ldr r2, [r11, #U_TLEN]
        addw r3, r11, #U_ERRMSG
        rpl Assemble
        str r0, [r11, #U_TLEN]
        bl relocate
        mov r0, r6
        bl move_gap
        ldr r0, [r11, #U_TLEN]
        cmp r0, #0
        beq db_ok
        ldrb r0, [r11, #U_ERRMSG]
        cmp r0, #0
        bne db_errmsg
        ldr r0, =SRC_CLRERR     @ Not the source's error (no memory)
        bl eval_lbl
        b db_nomem
db_rpl:
        bl push_all             @ RPL: CompileToObject on a copy
        cmp r0, #0
        bne db_nomem
        ldr r0, =SRC_BUILDRPL
        bl eval_lbl
        cmp r0, #0
        bne db_nomem
        bl pop_int
        cmp r1, #0
        bne db_err
db_ok:
        movs r0, #1
        str r0, [r11, #U_BSTAT]
        movs r0, #0
        str r0, [r11, #U_ERRLINE]
        b db_out
db_err:
        addw r0, r11, #U_ERRMSG
        movs r1, #63
        bl pop_text
        cmp r1, #63
        it gt
        movgt r1, #63
        addw r0, r11, #U_ERRMSG
        movs r2, #0
        strb r2, [r0, r1]
db_errmsg:
        movs r0, #2
        str r0, [r11, #U_BSTAT]
        bl error_line            @ "Line N" in it
        str r0, [r11, #U_ERRLINE]
        b db_out
db_nomem:
        bl key_ready            @ A key waiting: EXIT stopped it (EXIT is
        cmp r0, #0              @ left for us): not built yet, it builds
        beq db_nomem2           @ again when the keys stop
        movs r0, #1
        str r0, [r11, #U_BDIRTY]
        b db_out
db_nomem2:
        movs r0, #3
        str r0, [r11, #U_BSTAT]
        movs r0, #0
        str r0, [r11, #U_ERRLINE]
db_out:
        mov r0, r4
        bl drop_to
        bl now_ms
        subs r0, r0, r5
        str r0, [r11, #U_BTIME]
        pop {r4-r6, pc}

@ error_line: -> r0 = the number after "Line " in U_ERRMSG, 0 if none
error_line:
        addw r0, r11, #U_ERRMSG
el_find:
        ldrb r1, [r0]
        cmp r1, #0
        beq el_none
        cmp r1, #'L'
        bne el_next
        ldrb r1, [r0, #1]
        cmp r1, #'i'
        bne el_next
        ldrb r1, [r0, #2]
        cmp r1, #'n'
        bne el_next
        ldrb r1, [r0, #3]
        cmp r1, #'e'
        bne el_next
        ldrb r1, [r0, #4]
        cmp r1, #' '
        bne el_next
        adds r0, #5
        movs r1, #0
el_digit:
        ldrb r2, [r0], #1
        subs r2, #'0'
        cmp r2, #10
        bhs el_done
        movs r3, #10
        mla r1, r1, r3, r2
        b el_digit
el_done:
        mov r0, r1
        bx lr
el_next:
        adds r0, #1
        b el_find
el_none:
        movs r0, #0
        bx lr

@ show_building: "build..." in the status bar while ASM runs
show_building:
        push {r4, lr}
        bl top_font
        ldr r2, =STR_BUILDING   @ At the right, as wide as it is
        ldr r1, [r11, #U_BASE]
        add r2, r2, r1
        bl str_pix
        rsb r4, r0, #398        @ (r4 = its x)
        sub r0, r4, #2
        movs r1, #0
        ldr r3, [r11, #U_TOPH]
        subs r3, #1
        movs r12, #1
        bl rect
        movs r0, #1
        str r0, [r11, #D_INK]
        mov r0, r4
        movs r1, #1
        ldr r2, =STR_BUILDING
        bl draw_lbl
        movs r0, #0
        str r0, [r11, #D_INK]
        bl refresh
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  Run: build, then leave with the program for the Ed loop to run
@ ----------------------------------------------------------------------------
cmd_run:
        push {r4, lr}
        ldr r0, [r11, #U_BDIRTY] @ Built as it is now?
        cmp r0, #0
        bne rn_build
        ldr r0, [r11, #U_BSTAT]
        cmp r0, #1
        beq rn_ok
rn_build:
        bl cmd_build
        ldr r0, [r11, #U_BSTAT]
        cmp r0, #1
        bne rn_done
rn_ok:
        ldr r0, [r11, #U_ISVAR] @ A file is saved now
        cmp r0, #0
        bne rn_go
        ldr r0, [r11, #U_DIRTY]
        cmp r0, #0
        beq rn_go
        bl save_file
        cmp r0, #0
        bne rn_done
rn_go:
        movs r0, #3
        str r0, [r11, #U_EXIT]
rn_done:
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  Open another file: save this one, leave, come back with the new one.
@  Ed's Open list first; its first entry brings the system's file screen
@ ----------------------------------------------------------------------------
@ (cmd_openlist: the same, at the first start)
cmd_open:
cmd_openlist:
        push {r4, lr}
op_list:
        movs r0, #0             @ EXIT there: the Open list: files, the
                                @ previous one, the variables holding a
        strb r0, [r11, #U_PROMPT] @ text; the name chosen or typed comes
        str r0, [r11, #U_LFN]   @ in U_PROMPT
        str r0, [r11, #U_LFLT]
        str r0, [r11, #U_LINS]
        bl load_vars
        movs r0, #3
        bl list_run
op_new:
        addw r0, r11, #U_PROMPT
        ldrb r0, [r0]
        cmp r0, #0
        beq op_done
        addw r0, r11, #U_TMP    @ A valid name? (name_kind on U_NAME:
        addw r1, r11, #U_NAME   @ swap it in for a moment)
        bl sb_str
        addw r0, r11, #U_NAME
        addw r1, r11, #U_PROMPT
        bl sb_str
        bl name_kind
        mov r4, r0
        addw r0, r11, #U_NAME
        addw r1, r11, #U_TMP
        bl sb_str
        cmp r4, #0
        bge op_valid
        ldr r0, =STR_BADNAME
        bl set_msg
        b op_done
op_valid:
        cmp r4, #0              @ A variable: not a command's name
        beq op_valid2
        addw r0, r11, #U_PROMPT
        bl var_name_ok
        cmp r0, #0
        bne op_valid2
        ldr r0, =STR_CMDNAME
        bl set_msg
        b op_done
op_valid2:
        ldr r0, [r11, #U_DIRTY] @ Unchanged: open it here
        cmp r0, #0
        beq op_here
        ldr r0, [r11, #U_ISVAR] @ A changed variable: leave to store it
        cmp r0, #0
        bne op_go
        bl save_file            @ A changed file: save it, open here
        cmp r0, #0
        bne op_done
op_here:                        @ Room for the new one without collecting
        ldr r0, =SRC_FREE       @ garbage (a collection could move this
        bl eval_lbl             @ code if garbage lies below it)? Else
        cmp r0, #0              @ leave and start again with it, which
        bne op_go               @ frees everything
        bl pop_int
        ldr r0, [r11, #U_SCRN]
        add r0, r0, #0x10000
        cmp r1, r0
        blo op_go
        bl open_here
        b op_done
op_go:
        movs r0, #1             @ (the exit stores a changed variable)
        str r0, [r11, #U_OPENED]
        movs r0, #2
        str r0, [r11, #U_EXIT]
op_done:
        pop {r4, pc}

@ open_here: open U_PROMPT in place of the text: drop the scratch, load
@ the new one in a new scratch. The clipboard comes along (kept on the
@ stack meanwhile); the history and undo log start again.
open_here:
        push {r4-r6, lr}
        sub sp, sp, #CLIPSZ
        ldr r4, [r11, #U_CLEN]
        mov r0, sp
        ldr r1, [r11, #U_SCR]
        movw r12, #S_CLIP
        add r1, r1, r12
        mov r2, r4
        bl memcopy
        addw r0, r11, #U_PREV   @ This one becomes the previous one
        addw r1, r11, #U_NAME
        bl sb_str
        addw r0, r11, #U_NAME
        addw r1, r11, #U_PROMPT
        bl sb_str
        ldr r0, =SRC_DROP       @ Drop the scratch (on top of the stack)
        bl eval_lbl
        movs r0, #0
        str r0, [r11, #U_SCR]
        str r0, [r11, #U_GS]    @ (no cursor to restore: from the top)
        bl nl_reset             @ (a new text: line counts again)
        str r0, [r11, #U_TOP]
        str r0, [r11, #U_HN]
        str r0, [r11, #U_HPOS]
        str r0, [r11, #U_ULEN]
        str r0, [r11, #U_UPOS]
        str r0, [r11, #U_UMERGE]
        str r0, [r11, #U_BSTAT]
        str r0, [r11, #U_ERRLINE]
        str r0, [r11, #U_DIRTY]
        str r0, [r11, #U_HILEN]
        str r0, [r11, #U_CLEN]
        str r0, [r11, #U_LANGST] @ (its language: found)
        mvn r0, #0
        str r0, [r11, #U_GOAL]
        bl open_text
        ldr r0, [r11, #U_ABORT] @ Opened: the clipboard back
        cmp r0, #0
        bne oh_done
        ldr r0, [r11, #U_SCR]
        cmp r0, #0
        beq oh_done
        movw r12, #S_CLIP
        add r0, r0, r12
        mov r1, sp
        mov r2, r4
        bl memcopy
        str r4, [r11, #U_CLEN]
oh_done:
        add sp, sp, #CLIPSZ
        pop {r4-r6, pc}

@ load_vars: the names of the variables holding a text, at S_POOL, each
@ with a zero (TVARS, as a text: { A B } -> A, B)
@    r4 depth   r5 names   r6 end of the text read
load_vars:
        push {r4-r6, lr}
        movs r0, #0
        str r0, [r11, #U_VPOOL]
        rpl Depth
        mov r4, r0
        ldr r0, =SRC_TVARS
        bl eval_lbl
        cmp r0, #0
        bne lv_done
        ldr r5, [r11, #U_SCR]
        movw r12, #S_POOL
        add r5, r5, r12
        mov r0, r5
        movw r1, #POOLN - 1
        bl pop_text
        cmp r0, #0
        bne lv_done
        movw r2, #POOLN - 1
        cmp r1, r2
        it gt
        movgt r1, r2
        add r6, r5, r1
        mov r2, r5              @ r2 = read, r3 = write
        mov r3, r5
lv_loop:
        cmp r2, r6
        bhs lv_end
        ldrb r0, [r2], #1
        cmp r0, #' '            @ Spaces, braces and quotes separate
        bls lv_sep
        cmp r0, #'{'
        beq lv_sep
        cmp r0, #'}'
        beq lv_sep
        cmp r0, #0x27
        beq lv_sep
        cmp r0, #0x22
        beq lv_sep
        strb r0, [r3], #1
        b lv_loop
lv_sep:
        cmp r3, r5
        beq lv_loop
        ldrb r0, [r3, #-1]
        cmp r0, #0
        beq lv_loop
        movs r0, #0
        strb r0, [r3], #1
        b lv_loop
lv_end:
        cmp r3, r5
        beq lv_store
        ldrb r0, [r3, #-1]
        cmp r0, #0
        beq lv_store
        movs r0, #0
        strb r0, [r3], #1
lv_store:
        sub r0, r3, r5
        str r0, [r11, #U_VPOOL]
lv_done:
        mov r0, r4
        bl drop_to
        pop {r4-r6, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Quit. If the text changed: ENTER saves it, backspace does not,
@  EXIT stays.
@ ----------------------------------------------------------------------------
cmd_quit:
        push {r4, lr}
        ldr r0, [r11, #U_DIRTY]
        cmp r0, #0
        beq qu_go
        ldr r0, =STR_ASKSAVE
        bl set_msg
        bl render
qu_key:
        bl wait_key_plain
        cmp r0, #K_EXIT
        beq qu_stay
        cmp r0, #K_BSP
        beq qu_nosave
        cmp r0, #K_ENTER
        bne qu_key
        ldr r0, [r11, #U_ISVAR]
        cmp r0, #0
        bne qu_go
        bl save_file
        cmp r0, #0
        bne qu_done
        b qu_go
qu_nosave:
        movs r0, #0
        str r0, [r11, #U_DIRTY]
qu_go:
        movs r0, #1
        str r0, [r11, #U_EXIT]
qu_done:
        pop {r4, pc}
qu_stay:
        movs r0, #0
        str r0, [r11, #U_MSG]
        pop {r4, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Leaving
@  prepare_exit pushes what the exit command stores: EdData (and the
@  text of a variable that changed). If memory is short we stay.
@  -> r0 = 1 to leave, 0 to stay
@ ----------------------------------------------------------------------------
prepare_exit:
        push {r4, lr}
        ldr r0, [r11, #U_EXIT]
        cmp r0, #4
        beq pe_yes              @ Leaving without storing anything
        ldr r0, [r11, #U_SCR]
        cmp r0, #0
        beq pe_yes
        bl pgm_check            @ A changed program that does not compile:
        cmp r0, #0              @ stay (nothing stored)
        beq pe_stay
        bl state_text           @ EdData: the state and the clipboard
        movs r0, #0
        bl data_push
        cmp r0, #0
        bne pe_nomem
        ldr r0, [r11, #U_ISVAR] @ The variable
        cmp r0, #0
        beq pe_clip
        ldr r0, [r11, #U_DIRTY]
        cmp r0, #0
        beq pe_clip
        bl push_all
        cmp r0, #0
        bne pe_nomem2
pe_clip:
pe_yes:
        movs r0, #1
        pop {r4, pc}
pe_nomem2:
        ldr r0, =SRC_DROP       @ (EdData)
        bl eval_lbl
pe_nomem:
        ldr r0, =STR_NOMEMEXIT
        bl set_msg
pe_stay:
        movs r0, #0
        str r0, [r11, #U_EXIT]
        pop {r4, pc}

@ pgm_check: a variable that held a program, changed, is stored back
@ compiled: built first (if not built as it is) -> r0 = 1 if it compiles
@ (or there is nothing to check), else 0 and a message
pgm_check:
        push {r4, lr}
        ldr r0, [r11, #U_ISPGM]
        cmp r0, #0
        beq pc_yes
        ldr r0, [r11, #U_DIRTY]
        cmp r0, #0
        beq pc_yes
        ldr r0, [r11, #U_BDIRTY] @ Built as it is now?
        ldr r1, [r11, #U_BSTAT]
        cmp r1, #0
        it eq
        moveq r0, #1
        cmp r0, #0
        beq pc_built
        bl do_build
pc_built:
        ldr r0, [r11, #U_BSTAT]
        cmp r0, #1
        beq pc_yes
        ldr r0, =STR_PGMERR
        bl set_msg
        movs r0, #0
        pop {r4, pc}
pc_yes:
        movs r0, #1
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  EdData: what is kept between runs, in a data object (DB48X API 5): the
@  length of the state text (4 bytes), the state text (see state_text),
@  then the clipboard. Runtime buffers (the scratch) are other objects.
@ ----------------------------------------------------------------------------
@ data_get: EdData pushed (an empty data object if there is none) ->
@ r0 = its bytes, r1 = how many; r1 = -1 if nothing could be pushed
data_get:
        push {r4, lr}
        ldr r0, =SRC_DATA
        bl eval_lbl
        cmp r0, #0
        bne dg_none
        movs r0, #1
        addw r1, r11, #U_INT
        addw r2, r11, #U_TLEN
        rpl DataBytes
        cmp r0, #0
        bne dg_empty
        ldr r0, [r11, #U_INT]
        ldr r1, [r11, #U_TLEN]
        pop {r4, pc}
dg_empty:
        movs r1, #0
        pop {r4, pc}
dg_none:
        mvn r1, #0
        pop {r4, pc}

@ data_push: push a new EdData: the state text in U_TMP (from state_text),
@ and the clipboard: r0 = 0 the one in the scratch, 1 the one in EdData
@ now (not loaded yet) -> r0 = 0 if pushed
@    r4 state length   r5 clipboard length   r6 where to write
data_push:
        push {r4-r8, lr}        @ (r8: the stack stays 8-byte aligned)
        mov r7, r0
        addw r0, r11, #U_TMP
        bl cstrlen
        mov r4, r0
        movs r5, #0
        cmp r7, #0
        bne dp_old
        ldr r0, [r11, #U_SCR]
        cmp r0, #0
        it ne
        ldrne r5, [r11, #U_CLEN]
        b dp_new
dp_old:                         @ The clipboard of EdData now: below the
        bl data_get             @ new one while it is copied
        cmp r1, #0
        blt dp_fail
        mov r7, #2              @ (its stack level, once the new one is
        cmp r1, #4              @ pushed)
        blt dp_new
        ldr r2, [r0]
        subs r1, #4
        cmp r2, r1
        bhi dp_new
        subs r5, r1, r2
        movw r12, #CLIPSZ
        cmp r5, r12
        it hi
        movhi r5, #0
dp_new:
        adds r0, r4, r5
        adds r0, #4
        rpl NewData
        mov r6, r0
        bl relocate             @ (the scratch may have moved)
        cmp r6, #0
        bne dp_drop
        movs r0, #1
        addw r1, r11, #U_INT
        addw r2, r11, #U_TLEN
        rpl DataBytes
        cmp r0, #0
        bne dp_drop
        ldr r6, [r11, #U_INT]
        str r4, [r6], #4        @ The state text
        mov r0, r6
        addw r1, r11, #U_TMP
        mov r2, r4
        bl memcopy
        add r6, r6, r4
        cmp r5, #0
        beq dp_done
        cmp r7, #2
        beq dp_fromold
        mov r0, r6              @ The clipboard, from the scratch
        ldr r1, [r11, #U_SCR]
        movw r12, #S_CLIP
        add r1, r1, r12
        mov r2, r5
        bl memcopy
        b dp_done
dp_fromold:                     @ The clipboard, from the old EdData
        movs r0, #2             @ (it may have moved: asked again)
        addw r1, r11, #U_INT
        addw r2, r11, #U_TLEN
        rpl DataBytes
        cmp r0, #0
        bne dp_done
        ldr r1, [r11, #U_INT]
        ldr r2, [r11, #U_TLEN]
        add r1, r1, r2
        sub r1, r1, r5
        mov r0, r6
        mov r2, r5
        bl memcopy
dp_done:
        cmp r7, #2              @ The old one goes
        bne dp_ok
        ldr r0, =SRC_SWAPDROP
        bl eval_lbl
dp_ok:
        movs r0, #0
        pop {r4-r8, pc}
dp_drop:
        cmp r7, #2              @ (the old one)
        bne dp_fail
        ldr r0, =SRC_DROP
        bl eval_lbl
dp_fail:
        movs r0, #1
        pop {r4-r8, pc}

@ clip_load: the clipboard from EdData (up to CLIPSZ bytes; none, or
@ longer: empty)
clip_load:
        push {r4, lr}
        movs r0, #0
        str r0, [r11, #U_CLEN]
        ldr r0, [r11, #U_SCR]
        cmp r0, #0
        beq clp_done
        bl data_get
        cmp r1, #0
        blt clp_done
        cmp r1, #4
        blt clp_drop
        ldr r2, [r0]            @ After the state text
        subs r1, #4
        cmp r2, r1
        bhi clp_drop
        subs r1, r1, r2
        movw r12, #CLIPSZ
        cmp r1, r12
        bhi clp_drop
        str r1, [r11, #U_CLEN]
        adds r0, #4
        add r0, r0, r2
        mov r2, r1              @ memcopy: r0 = to, r1 = from, r2 = count
        mov r1, r0
        ldr r0, [r11, #U_SCR]   @ (DataBytes allocates nothing: U_SCR is
        movw r12, #S_CLIP       @ still right)
        add r0, r0, r12
        bl memcopy
clp_drop:
        ldr r0, =SRC_DROP       @ (the data object)
        bl eval_lbl
clp_done:
        pop {r4, pc}

@ state_text: the state text in U_TMP: name, cursor, top, font, menus, column
@ width, flags, previous name, one per line
state_text:
        push {r4-r6, lr}
        addw r0, r11, #U_TMP
        ldr r5, [r11, #U_OPENED]
        cmp r5, #0
        bne st_opened
        addw r1, r11, #U_NAME
        bl sb_str
        bl st_nl
        bl cursor
        mov r1, r0
        addw r0, r11, #U_TMP
        bl sb_end
        bl sb_num
        bl st_nl
        ldr r1, [r11, #U_TOP]
        bl sb_num
        b st_opts
st_opened:
        addw r1, r11, #U_PROMPT @ The new one, from its top
        bl sb_str
        ldr r1, =STR_NL00
        bl sb_lbl
st_opts:
        bl st_nl
        ldr r1, [r11, #U_FONT]
        bl sb_num
        bl st_nl
        ldr r1, [r11, #U_MENUS]
        bl sb_num
        bl st_nl
        ldr r1, [r11, #U_COLW]
        bl sb_num
        bl st_nl
        ldr r1, [r11, #U_HELPL] @ Flags
        ldr r2, [r11, #U_LNUM]
        orr r1, r1, r2, lsl #1
        ldr r2, [r11, #U_AUTOB]
        orr r1, r1, r2, lsl #2
        ldr r2, [r11, #U_MODE]
        orr r1, r1, r2, lsl #3
        ldr r2, [r11, #U_NUM]
        orr r1, r1, r2, lsl #4
        ldr r2, [r11, #U_CAPS]
        orr r1, r1, r2, lsl #5
        ldr r2, [r11, #U_UISZ]
        orr r1, r1, r2, lsl #6
        ldr r2, [r11, #U_HEAVY]
        orr r1, r1, r2, lsl #8
        bl sb_num
        bl st_nl
        addw r1, r11, #U_PREV   @ Previous: the one we leave if another
        cmp r5, #0              @ is opened
        beq st_prev
        addw r1, r11, #U_NAME
st_prev:
        bl sb_str
        bl st_nl
        ldr r1, [r11, #U_SMOOTH] @ More settings, + 1 (0: none, older)
        ldr r2, [r11, #U_REPD]
        orr r1, r1, r2, lsl #2
        ldr r2, [r11, #U_REPR]
        orr r1, r1, r2, lsl #4
        ldr r2, [r11, #U_BDLY]
        orr r1, r1, r2, lsl #7
        ldr r2, [r11, #U_PAIR]
        orr r1, r1, r2, lsl #9
        ldr r2, [r11, #U_INDENT]
        orr r1, r1, r2, lsl #10
        ldr r2, [r11, #U_NOBUSY] @ (kept inverted: 0, the default, is on)
        eor r2, r2, #1
        orr r1, r1, r2, lsl #11
        ldr r2, [r11, #U_LISTF] @ (kept ^ 1 too: its 2 low bits here,
        eor r3, r2, #1          @ the others from bit 20)
        and r3, r3, #3
        orr r1, r1, r3, lsl #12
        lsr r2, r2, #2
        orr r1, r1, r2, lsl #20
        ldr r2, [r11, #U_CLINE] @ (the clipboard holds whole lines)
        orr r1, r1, r2, lsl #14
        ldr r2, [r11, #U_LANG]  @ The language + 1, for this text only (0
        adds r2, #1             @ when another one is opened next)
        cmp r5, #0
        it ne
        movne r2, #0
        orr r1, r1, r2, lsl #15
        ldr r2, [r11, #U_BARF]  @ The status bar's size
        orr r1, r1, r2, lsl #18
        ldr r2, [r11, #U_WRAP]  @ Wrap long lines
        orr r1, r1, r2, lsl #19
        adds r1, #1
        bl sb_num
        bl st_nl
        pop {r4-r6, pc}
st_nl:
        movs r1, #10
        strb r1, [r0], #1
        movs r1, #0
        strb r1, [r0]
        bx lr
@ sb_end: r0 = text -> r0 = its terminating zero
sb_end:
        ldrb r2, [r0]
        cmp r2, #0
        it ne
        addne r0, #1
        bne sb_end
        bx lr

@ exit_command: -> r0, r1 = the RPL source to evaluate last, and its
@ length. The stack is [name] scratch [EdData [text]].
exit_command:
        push {r4-r6, lr}
        addw r0, r11, #U_EXCMD
        movs r1, #0
        strb r1, [r0]
        ldr r4, [r11, #U_EXIT]
        cmp r4, #4
        beq ec_drops
        cmp r4, #5              @ Could not open it: only EdData
        beq ec_state
        ldr r1, [r11, #U_SCR]
        cmp r1, #0
        beq ec_drops
        movs r5, #0             @ r5 = 1: the variable too
        ldr r1, [r11, #U_ISVAR]
        cmp r1, #0
        beq ec_list
        ldr r1, [r11, #U_DIRTY]
        cmp r1, #0
        beq ec_list
        movs r5, #1
        ldr r1, [r11, #U_ISPGM] @ (a program: its source compiled)
        cmp r1, #0
        beq ec_list
        ldr r1, =SRC_COMPILE
        bl sb_lbl
        b ec_list
ec_state:
        movs r5, #0
ec_list:                        @ { Name EdData }, and store them
        ldr r1, =SRC_LIST
        bl sb_lbl
        cmp r5, #0
        beq ec_nlist
        addw r1, r11, #U_NAME   @ (U_NAME: the one being edited, also
        bl sb_str               @ when another is opened next)
        ldr r1, =SRC_SPACE
        bl sb_lbl
ec_nlist:
        ldr r1, =SRC_STOSTATE
        bl sb_lbl
ec_drops:
        ldr r1, [r11, #U_SCR]   @ The scratch
        cmp r1, #0
        beq ec_d0
        ldr r1, =SRC_DROPSP
        bl sb_lbl
ec_d0:
        ldr r1, [r11, #U_D0]    @ The name we were given
        cmp r1, #0
        beq ec_flag
        ldr r1, =SRC_DROPSP
        bl sb_lbl
ec_flag:
        cmp r4, #2              @ Not starting again: DB48x's screen back
        beq ec_again            @ (header unfrozen, all of it redrawn)
        ldr r1, =SRC_UNFREEZE
        bl sb_lbl
ec_again:
        cmp r4, #3
        beq ec_run
        cmp r4, #2
        ite eq
        moveq r1, #'1'          @ Start again
        movne r1, #'0'          @ Quit
        strb r1, [r0], #1
        movs r1, #0
        strb r1, [r0]
        b ec_len
ec_run:
        bl sb_name              @ name RCL ASM 2
        ldr r1, [r11, #U_LANG]
        cmp r1, #4
        ite ne
        ldrne r1, =SRC_RUN
        ldreq r1, =SRC_RUNRPL
        bl sb_lbl
ec_len:
        addw r0, r11, #U_EXCMD
        bl cstrlen
        mov r1, r0
        addw r0, r11, #U_EXCMD
        pop {r4-r6, pc}
        .ltorg
