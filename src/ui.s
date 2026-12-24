@ ============================================================================
@  Prompts, lists (catalog, labels, help) and the catalog itself
@ ============================================================================

@ ----------------------------------------------------------------------------
@  prompt: r0 = label of the question, r1= 1 to start typing digits
@  -> r0 = 1 if ENTER, 0 if EXIT. The text is in U_PROMPT (it starts
@  with what is there), its length in U_PROMPTN. Typed with the EDIT key
@  maps; shown on the status bar.
@    r4 question   r5 mode before   r6 letters/digits before
@ ----------------------------------------------------------------------------
prompt:
        push {r4-r8, lr}
        sub sp, sp, #4
        mov r4, r0
        ldr r5, [r11, #U_MODE]
        ldr r6, [r11, #U_NUM]
        str r1, [r11, #U_NUM]
        movs r0, #1
        str r0, [r11, #U_MODE]
        addw r0, r11, #U_PROMPT
        bl cstrlen
        str r0, [r11, #U_PROMPTN]
pr_draw:
        bl render_draw
        movs r0, #0             @ The status bar: question, text, cursor
        movs r1, #0
        movw r2, #400
        ldr r3, [r11, #U_TOPH]
        subs r3, #1
        movs r12, #1
        bl rect
        bl top_font
        movs r0, #1
        str r0, [r11, #D_INK]
        movs r0, #2
        movs r1, #1
        mov r2, r4
        bl draw_lbl
        addw r2, r11, #U_PROMPT
        bl draw_str
        mov r7, r0
        movs r1, #0             @ cursor: a white bar
        movs r2, #2
        ldr r3, [r11, #U_TOPH]
        subs r3, #1
        movs r12, #0
        bl rect
        addw r0, r11, #U_TMP    @ abc / 123 on the right
        bl mode_name
        addw r2, r11, #U_TMP
        bl str_pix
        rsb r0, r0, #398
        movs r1, #1
        addw r2, r11, #U_TMP
        bl draw_str
        movs r0, #0
        str r0, [r11, #D_INK]
        bl refresh
pr_key:
        bl wait_key_plain
        bl key_command
        cmp r0, #0
        beq pr_draw
        cmp r0, #C_FIRST
        bhs pr_cmd
        ldr r1, [r11, #U_PROMPTN] @ A character
        cmp r1, #60
        bge pr_draw
        addw r2, r11, #U_PROMPT
        strb r0, [r2, r1]
        adds r1, #1
        str r1, [r11, #U_PROMPTN]
        movs r0, #0
        strb r0, [r2, r1]
        b pr_draw
pr_cmd:
        cmp r0, #C_BKSP
        bne pr_nobk
        ldr r1, [r11, #U_PROMPTN]
        cmp r1, #0
        beq pr_draw
        subs r1, #1
        str r1, [r11, #U_PROMPTN]
        addw r2, r11, #U_PROMPT
        movs r0, #0
        strb r0, [r2, r1]
        b pr_draw
pr_nobk:
        cmp r0, #C_NEWLINE
        beq pr_ok
        cmp r0, #C_NAVMODE
        beq pr_cancel
        cmp r0, #C_NUMMODE
        it eq
        bleq cmd_nummode
        cmp r0, #C_CAPS
        it eq
        bleq cmd_caps
        b pr_draw
pr_ok:
        movs r7, #1
        b pr_end
pr_cancel:
        movs r7, #0
pr_end:
        str r5, [r11, #U_MODE]
        str r6, [r11, #U_NUM]
        mov r0, r7
        add sp, sp, #4
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  The catalog (EdData.bin): CAT_N entries in its CATT section, sorted by
@  name in lower case
@ ----------------------------------------------------------------------------
@ cat_text: r0 = entry -> r0 = name, r1 = syntax
cat_text:
        push {r4, lr}
        bl cat_name
        mov r4, r0
        bl ct_next              @ The syntax is packed: unpacked into
        addw r1, r11, #U_DEC1   @ U_DEC1
        bl unpack
        mov r0, r4
        addw r1, r11, #U_DEC1
        pop {r4, pc}

@ cat_desc: r0 = entry -> r0 = its one-line description, unpacked into
@ U_DEC2 (read from EdARM.bin when the entry is not U_HDENT's: the help
@ line asks at each redraw); 0 if it can't be read
cat_desc:
        push {r4, lr}
        mov r4, r0
        ldr r0, [r11, #U_HDENT]
        subs r0, #1
        cmp r0, r4
        beq cds_have
        movs r0, #0             @ (the spare room may have changed since:
        str r0, [r11, #U_XENT]  @ read it again)
        addw r1, r11, #U_DEC2
        strb r0, [r1]
        adds r0, r4, #1
        str r0, [r11, #U_HDENT]
        mov r0, r4
        bl cat_more
        cmp r0, #0
        beq cds_have
        addw r1, r11, #U_DEC2
        bl unpack
cds_have:
        addw r0, r11, #U_DEC2
        ldrb r1, [r0]
        cmp r1, #0
        it eq
        moveq r0, #0
        pop {r4, pc}

@ cat_name: r0 = entry -> r0 = its name (the syntax and description,
@ packed, follow it)
cat_name:
        ldr r12, [r11, #U_XDATA] @ (the catalog is in EdARM.bin)
        movw r1, #X_CATT
        add r1, r1, r12
        ldrh r0, [r1, r0, lsl #2]
        movw r1, #X_CATS
        add r1, r1, r12
        add r0, r0, r1
        bx lr

@ cat_more: r0 = entry -> r0 = its block (description and details,
@ paragraphs packed, each with a zero, then an empty one), read from
@ EdARM.bin into the spare room and checked; 0 if it can't be (U_XWHY:
@ why). Kept for the next call (U_XENT) while the list is up.
@    r4 entry   r5 where in the file   r6 how many
cat_more:
        push {r4-r6, lr}
        mov r4, r0
        ldr r0, [r11, #U_XENT]  @ Already there?
        subs r0, #1
        cmp r0, r4
        beq cm_there
        movs r0, #0
        str r0, [r11, #U_XENT]
        ldr r12, [r11, #U_XDATA] @ Its block: from its start (CATT) to
        movw r1, #X_CATT        @ the next one's, or the file's end
        add r1, r1, r12
        add r1, r1, r4, lsl #2
        ldrh r5, [r1, #2]
        ubfx r5, r5, #0, #14
        lsl r5, r5, #2
        ldr r6, =X_SIZE - X_DET
        adds r0, r4, #1
        cmp r0, #CAT_N
        bge cm_len
        ldrh r6, [r1, #6]
        ubfx r6, r6, #0, #14
        lsl r6, r6, #2
cm_len:
        sub r2, r6, r5
        ldr r0, =X_DET
        add r1, r5, r0
        mov r6, r2
        ldr r0, =STR_ARMF
        ldr r3, =X_SIZE
        bl fetch_part
        cmp r0, #0
        beq cm_none
        mov r5, r0              @ Its CRC
        add r0, r5, #4
        sub r1, r6, #4
        bl crc32
        ldr r1, [r5]
        subs r1, r0, r1
        movs r0, #3
        cmp r1, #0
        bne cm_fail
        adds r0, r4, #1
        str r0, [r11, #U_XENT]
cm_there:
        ldr r0, [r11, #U_BUF]
        ldr r1, [r11, #U_XBLK]
        add r0, r0, r1
        adds r0, #4
        pop {r4-r6, pc}
cm_fail:
        str r0, [r11, #U_XWHY]
        movs r0, #0
cm_none:
        pop {r4-r6, pc}

@ fetch_part: r0 = a file of DATA (its name's label), r1 = where in it,
@ r2 = how many bytes, r3 = the file's size -> r0 = them, read into the
@ spare room, U_XBLK = where (from the buffer); 0 if they can't be:
@ U_XWHY = 1 no room, 2 no file, 3 a file of another size
fetch_part:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
        bl spare_room           @ Room for it?
        cmp r1, r6
        bhs fp_room
        movs r0, #1
        str r0, [r11, #U_XWHY]
        movs r0, #0
        pop {r4-r8, pc}
fp_room:
        str r0, [r11, #U_XBLK]
        ldr r1, [r11, #U_BUFOFF]
        add r0, r0, r1
        str r0, [r11, #U_RDST]
        mov r0, r4
        mov r1, r5
        mov r2, r6
        mov r3, r7
        pop {r4-r8, lr}
@ read_into: as fetch_part, into the scratch at U_RDST (an offset); r3 =
@ -1: a file of any size; its size in U_DLEN
@    r4 name   r5 where   r6 how many   r7 size, then result   r8 sp
read_into:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
        mov r8, sp              @ (sp 8-byte aligned for the calls)
        sub r0, sp, #8
        bic r0, r0, #7
        mov sp, r0
        str r5, [sp]            @ args: from, room
        str r6, [sp, #4]
        ldr r1, [r11, #U_BASE]
        add r0, r4, r1
        movs r1, #1             @ (the scratch is level 1)
        ldr r2, [r11, #U_RDST]
        mov r3, sp
        rpl ReadFileAt
        mov r5, r0
        ldr r6, [sp, #4]        @ (the file's size)
        cmp r5, #0
        beq fp_read
        ldr r0, =SRC_CLRERR
        bl eval_lbl
fp_read:
        mov sp, r8
        bl relocate
        movs r0, #2
        cmp r5, #0
        bne fp_fail
        str r6, [r11, #U_DLEN]
        movs r0, #3
        cmn r7, #1              @ (size -1: any)
        beq fp_any
        cmp r6, r7
        bne fp_fail
fp_any:
        ldr r0, [r11, #U_SCR]
        ldr r1, [r11, #U_RDST]
        add r0, r0, r1
        pop {r4-r8, pc}
fp_fail:
        str r0, [r11, #U_XWHY]
        movs r0, #0
        pop {r4-r8, pc}

@ spare_room: -> r0 = where (an offset from the buffer, as the gap's), r1
@ = how many bytes: the gap, or the undo log's unused end if bigger (big
@ texts leave a small gap; nothing is logged while a list is up)
spare_room:
        ldr r0, [r11, #U_GE]
        ldr r1, [r11, #U_GS]
        sub r2, r0, r1
        ldr r0, [r11, #U_UNDOSZ]
        ldr r3, [r11, #U_ULEN]
        sub r0, r0, r3
        cmp r0, r2
        bls sr_gap
        mov r2, r0
        ldr r1, [r11, #U_SCR]
        ldr r0, [r11, #U_BUF]
        sub r1, r1, r0
        movw r0, #S_UNDO
        add r1, r1, r0
        add r1, r1, r3
sr_gap:
        mov r0, r1
        mov r1, r2
        bx lr

@ cat_why: -> r0 = why the details are missing, a line to show after the
@ description (0: they are there, or nothing to say)
cat_why:
        push {r4, lr}
        movs r0, #0
        ldr r4, [r11, #U_XWHY]
        cmp r4, #0
        beq cw_done
        ldr r0, =STR_XWHY
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
cw_next:
        subs r4, #1
        beq cw_done
        bl ct_next
        b cw_next
cw_done:
        pop {r4, pc}

@ cat_count: -> r0 = entries in the catalog (0 without EdARM.bin)
cat_count:
        ldr r0, [r11, #U_XDATA]
        cmp r0, #0
        it ne
        movwne r0, #CAT_N
        bx lr

@ unpack: r0 = packed text (zero-terminated), r1 = where to write it ->
@ r0 = the zero written at its end. A byte c with a pair in BPE_TAB (our code)
@ stands for its two bytes, each maybe a pair again (a stack of them).
unpack:
        ldr r2, =BPE_TAB
        ldr r3, [r11, #U_BASE]
        add r2, r2, r3
@ unpack_with: r0, r1 as unpack, r2 = the pairs (BPE, or XBPE of EdARM.bin)
unpack_with:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r12, sp             @ (the stack's bottom)
up_next:
        ldrb r0, [r4], #1
        cmp r0, #0
        beq up_end
        push {r0}
up_pop:
        cmp sp, r12
        beq up_next
        pop {r0}
        add r1, r6, r0, lsl #1
        ldrb r2, [r1]
        cmp r2, #0
        beq up_lit
        ldrb r3, [r1, #1]       @ A pair: its second, then its first
        push {r3}
        push {r2}
        b up_pop
up_lit:
        strb r0, [r5], #1
        b up_pop
up_end:
        movs r0, #0
        strb r0, [r5]
        mov r0, r5
        pop {r4-r6, pc}
ct_next:                        @ r0 = text -> r0 = after its zero
        ldrb r3, [r0], #1
        cmp r3, #0
        bne ct_next
        bx lr

@ cat_kind: r0 = entry -> r0 = category (0 instruction, 1 directive,
@ 2 rpl API, 3 note)
cat_kind:
        ldr r12, [r11, #U_XDATA]
        movw r1, #X_CATT
        add r1, r1, r12
        add r1, r1, r0, lsl #2
        ldrh r0, [r1, #2]
        lsrs r0, r0, #14
        bx lr

@ casecmp: r0, r1 = texts -> r0 < 0, 0, > 0 as r0 sorts before, the same
@ as, after r1, ignoring case. r1 may end with a zero or a space.
casecmp:
        push {r4-r6, lr}
cc_loop:
        ldrb r4, [r0], #1
        ldrb r5, [r1], #1
        sub r2, r4, #'A'
        cmp r2, #26
        it lo
        addlo r4, #32
        sub r2, r5, #'A'
        cmp r2, #26
        it lo
        addlo r5, #32
        subs r2, r4, r5
        bne cc_done
        cmp r4, #0
        bne cc_loop
cc_done:
        mov r0, r2
        pop {r4-r6, pc}

@ cat_find: r0 = name (zero-terminated) -> r0 = entry, -1 if none
@    r4 name   r5 low   r6 high (excluded)
cat_find:
        push {r4-r8, lr}
        mov r4, r0
        bl cat_count
        mov r6, r0
        movs r5, #0
cf_loop:
        cmp r5, r6
        bge cf_none
        add r7, r5, r6
        lsrs r7, r7, #1
        mov r0, r7
        bl cat_name
        mov r1, r0
        mov r0, r4
        bl casecmp
        cmp r0, #0
        beq cf_found
        blt cf_low
        adds r5, r7, #1
        b cf_loop
cf_low:
        mov r6, r7
        b cf_loop
cf_found:
        mov r0, r7
        pop {r4-r8, pc}
cf_none:
        mvn r0, #0
        pop {r4-r8, pc}

@ lookup_mnem: r0 = buffer with a name (lower case, may be changed)
@ -> r0 = its entry, or that of the instruction it is a form of
@ (add.w, adds, addeq, addseq, itte...), -1 if none; U_LMCOND = the
@ condition cut off + 1 (0: none)
@    r4 buffer   r5 length of the base (before any dot)
lookup_mnem:
        push {r4-r6, lr}
        mov r4, r0
        movs r0, #0
        str r0, [r11, #U_LMCOND]
        mov r0, r4
        bl cat_find             @ As it is
        cmp r0, #0
        bge lm_done
        mov r0, r4              @ Cut at a dot (not a first one)
        movs r5, #1
lm_dot:
        ldrb r1, [r4, r5]
        cmp r1, #0
        beq lm_base
        cmp r1, #'.'
        beq lm_cut
        adds r5, #1
        b lm_dot
lm_cut:
        movs r1, #0
        strb r1, [r4, r5]
        mov r0, r4
        bl cat_find
        cmp r0, #0
        bge lm_done
lm_base:
        ldrb r1, [r4]           @ it, itt, ite, itte...
        cmp r1, #'i'
        bne lm_cond
        ldrb r1, [r4, #1]
        cmp r1, #'t'
        bne lm_cond
        movs r2, #2
lm_it:
        ldrb r1, [r4, r2]
        cmp r1, #0
        beq lm_isit
        cmp r1, #'t'
        beq lm_itn
        cmp r1, #'e'
        bne lm_cond
lm_itn:
        adds r2, #1
        b lm_it
lm_isit:
        movs r1, #0
        strb r1, [r4, #2]
        mov r0, r4
        bl cat_find
        b lm_done
lm_cond:
        cmp r5, #3              @ A condition at the end?
        blt lm_s
        sub r0, r5, #2
        add r0, r0, r4
        bl is_cond
        cmp r0, #0
        beq lm_s
        str r0, [r11, #U_LMCOND] @ (which one: the help line says it)
        sub r6, r5, #2
        ldrb r0, [r4, r6]       @ (keep the two letters to put back)
        push {r0}
        movs r1, #0
        strb r1, [r4, r6]
        mov r0, r4
        bl cat_find
        cmp r0, #0
        bge lm_condok
        subs r1, r6, #1         @ and an s before it?
        ldrb r2, [r4, r1]
        cmp r2, #'s'
        bne lm_condno
        movs r2, #0
        strb r2, [r4, r1]
        mov r0, r4
        bl cat_find
        cmp r0, #0
        bge lm_condok
        subs r1, r6, #1
        movs r2, #'s'
        strb r2, [r4, r1]
lm_condno:
        pop {r0}
        strb r0, [r4, r6]
        movs r0, #0
        str r0, [r11, #U_LMCOND]
        b lm_s
lm_condok:
        add sp, sp, #4
        b lm_done
lm_s:
        subs r1, r5, #1         @ An s at the end
        ble lm_none
        ldrb r2, [r4, r1]
        cmp r2, #'s'
        bne lm_none
        movs r2, #0
        strb r2, [r4, r1]
        mov r0, r4
        bl cat_find
        b lm_done
lm_none:
        mvn r0, #0
lm_done:
        pop {r4-r6, pc}

@ is_cond: r0 = two letters -> r0 = its number in CONDS + 1 if a
@ condition code, else 0
is_cond:
        ldrb r1, [r0]
        ldrb r2, [r0, #1]
        orr r1, r1, r2, lsl #8
        ldr r12, [r11, #U_BASE]
        ldr r0, =CONDS
        add r0, r0, r12
        mov r3, r0
ic_loop:
        ldrh r2, [r0], #2
        cmp r2, #0
        beq ic_no
        cmp r2, r1
        bne ic_loop
        sub r0, r0, r3          @ (its number + 1)
        lsrs r0, r0, #1
        bx lr
ic_no:
        movs r0, #0
        bx lr

@ lookup_prompt: the catalog entry for the name in U_PROMPT, -1 if none
lookup_prompt:
        push {r4, lr}
        sub sp, sp, #24
        mov r0, sp
        addw r1, r11, #U_PROMPT
        movs r2, #20
        bl lower_copy
        mov r0, sp
        bl lookup_mnem
        add sp, sp, #24
        pop {r4, pc}

@ lower_copy: r0 = to, r1 = from, r2 = most bytes: copy in lower case
@ up to a zero (written)
lower_copy:
        ldrb r3, [r1], #1
        sub r12, r3, #'A'
        cmp r12, #26
        it lo
        addlo r3, #32
        strb r3, [r0], #1
        cmp r3, #0
        beq lc_done
        subs r2, #1
        bne lower_copy
        movs r3, #0
        strb r3, [r0]
lc_done:
        bx lr

@ lookup_line: -> r0 = catalog entry of the instruction or directive
@ on the cursor's line (after a label), the API name after rpl, -1
@    r4 position   r5 buffer
lookup_line:
        ldr r0, [r11, #U_LANG]  @ (assembly only)
        cmp r0, #1
        itt ne
        mvnne r0, #0
        bxne lr
        push {r4, lr}
        bl cursor
        bl lookup_at
        pop {r4, pc}

@ lookup_at: the same for the line at r0
lookup_at:
        push {r4-r6, lr}
        sub sp, sp, #24
        mov r5, sp
        bl line_start
        bl skip_blank
        mov r4, r0
        bl read_word            @ r0 = after it, in the buffer at r5
        mov r4, r0
        bl chr
        cmp r0, #':'            @ A label: the next word
        bne ll_word
        adds r0, r4, #1
        bl skip_blank
        mov r4, r0
        bl read_word
        mov r4, r0
ll_word:
        ldrb r0, [r5]
        cmp r0, #0
        beq ll_none
        ldr r0, [r5]            @ rpl Name: the name
        ldr r1, =0x006C7072     @ "rpl" and its zero
        cmp r0, r1
        bne ll_find
        mov r0, r4
        bl skip_blank
        mov r4, r0
        bl read_word
        mov r0, r5
        bl cat_find
        b ll_done
ll_find:
        mov r0, r5
        bl lookup_mnem
        b ll_done
ll_none:
        mvn r0, #0
ll_done:
        add sp, sp, #24
        pop {r4-r6, pc}

@ read_word: r4 = position, r5 = buffer (20 bytes) -> the name there in
@ lower case in the buffer, r0 = position after it
read_word:
        push {r4-r6, lr}
        movs r6, #0
rw_loop:
        mov r0, r4
        bl chr
        mov r2, r0
        bl is_word
        cmp r0, #0
        beq rw_end
        mov r0, r2
        bl lower
        cmp r6, #19
        bge rw_skip
        strb r0, [r5, r6]
        adds r6, #1
rw_skip:
        adds r4, #1
        b rw_loop
rw_end:
        movs r0, #0
        strb r0, [r5, r6]
        mov r0, r4
        pop {r4-r6, pc}
        .ltorg

CONDS:  .ascii "eqnecsccmiplvsvchilsgeltgtlealhslo"
        .hword 0
        .align 2

@ cond_text: r0 = a condition's number + 1 (is_cond) -> r0 = what it
@ means, for the help line
cond_text:
        push {r4, lr}
        mov r4, r0
        ldr r0, =COND_TXT
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
ctx_next:
        subs r4, #1
        beq ctx_done
        bl ct_next
        b ctx_next
ctx_done:
        pop {r4, pc}

@ ============================================================================
@  Lists: catalog, labels, help
@ ============================================================================
@  The items are 8-byte entries at S_LIST in the scratch: for the catalog
@  its entry number, for the labels their position and line, for the
@  help the line's offset in the HELP section, for Open the offset of a variable's
@  name at S_POOL (-1: files in DATA, -2: back to the previous one).
@  U_LFLT filters the catalog, the labels and Open: only names starting
@  with it (ignoring case).

        .equ LST_Y, 13          @ First item
        .equ LST_H, 11          @ Item height
        .equ CAT_DET, 4         @ Lines of description under the catalog

@ cmd_catalog: the catalog, on the name typed before the cursor
cmd_catalog:
        push {r4, lr}
        bl word_before          @ The start of a name before the cursor
        subs r2, r1, r0
        cmp r2, #20
        it gt
        movgt r2, #0
        str r2, [r11, #U_LINS]
        str r2, [r11, #U_LFN]
        mov r1, r0
        add r2, r0, r2
        addw r0, r11, #U_LFLT
        push {r1, r2}
        bl copy_text
        pop {r1, r2}
        sub r0, r2, r1
        addw r1, r11, #U_LFLT
        movs r2, #0
        strb r2, [r1, r0]
        movs r0, #0
        str r0, [r11, #U_LCAT]
        movs r0, #0
        bl list_run
        pop {r4, pc}

@ list_catalog_on: the catalog on the name in U_PROMPT, just to read
list_catalog_on:
        push {r4, lr}
        addw r0, r11, #U_LFLT
        addw r1, r11, #U_PROMPT
        movs r2, #20
        bl lower_copy
        addw r0, r11, #U_LFLT
        bl cstrlen
        str r0, [r11, #U_LFN]
        mvn r0, #0              @ ENTER does not insert
        str r0, [r11, #U_LINS]
        movs r0, #0
        str r0, [r11, #U_LCAT]
        movs r0, #0
        bl list_run
        pop {r4, pc}

@ cmd_labels: the labels; ENTER goes there in NAV, completes the name
@ before the cursor in EDIT
cmd_labels:
        push {r4, lr}
        movs r0, #0
        str r0, [r11, #U_LFN]
        str r0, [r11, #U_LFLT]
        str r0, [r11, #U_LINS]
        ldr r0, [r11, #U_MODE]
        cmp r0, #0
        beq lb_run
        bl word_before          @ EDIT: on the name before the cursor
        subs r2, r1, r0
        cmp r2, #20
        it gt
        movgt r2, #0
        str r2, [r11, #U_LINS]
        str r2, [r11, #U_LFN]
        mov r1, r0
        add r2, r0, r2
        addw r0, r11, #U_LFLT
        push {r1, r2}
        bl copy_text
        pop {r1, r2}
        sub r0, r2, r1
        addw r1, r11, #U_LFLT
        movs r2, #0
        strb r2, [r1, r0]
lb_run:
        movs r0, #1
        bl list_run
        pop {r4, pc}

@ cmd_settings: the settings, each with its value: ENTER, 6 or + the
@ next value, 4 or - the one before, EXIT done (kept in EdData)
cmd_settings:
        push {r4, lr}
        movs r0, #0
        str r0, [r11, #U_LFN]
        str r0, [r11, #U_LFLT]
        movs r0, #5
        bl list_run
        pop {r4, pc}

@ set_rec: r0 = setting -> r0 = its record in SET_TAB (field, values,
@ hook, label, values)
set_rec:
        push {r4, r5, lr}
        mov r4, r0
        ldr r0, =SET_TAB
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
srec_next:
        cmp r4, #0
        beq srec_done
        ldrb r5, [r0, #2]       @ Past its label and values
        adds r0, #4
        bl ct_next
srec_val:
        adds r0, #1
        bl ct_next
        subs r5, #1
        bne srec_val
        adds r0, #1             @ (.align 1)
        bic r0, r0, #1
        subs r4, #1
        b srec_next
srec_done:
        pop {r4, r5, pc}

@ set_value: r0 = setting -> r0 = the index of its value (0 if the field
@ holds none of them), r1 = its name, r2 = the label
set_value:
        push {r4-r7, lr}
        bl set_rec
        ldrh r1, [r0]
        ldr r4, [r11, r1]       @ r4 = the field
        ldrb r5, [r0, #2]       @ r5 = values
        adds r0, #4
        mov r7, r0              @ r7 = label
        bl ct_next
        movs r6, #0             @ r6 = index
        mov r2, r0              @ (value 0's name, if none matches)
        adds r2, #1
        push {r2}
sval_find:
        ldrb r1, [r0]
        cmp r1, r4
        beq sval_found
        adds r0, #1
        bl ct_next
        adds r6, #1
        cmp r6, r5
        blo sval_find
        pop {r1}
        movs r0, #0
        mov r2, r7
        pop {r4-r7, pc}
sval_found:
        add sp, sp, #4
        adds r1, r0, #1
        mov r0, r6
        mov r2, r7
        pop {r4-r7, pc}

@ set_change: r0 = setting, r1 = +1 or -1: its next or previous value
set_change:
        push {r4-r7, lr}
        mov r4, r0
        mov r5, r1
        bl set_value
        adds r6, r0, r5         @ r6 = the new index, round the values
        mov r0, r4
        bl set_rec
        mov r7, r0
        ldrb r1, [r7, #2]
        cmp r6, #0
        it lt
        sublt r6, r1, #1
        cmp r6, r1
        it ge
        movge r6, #0
        add r0, r7, #4          @ Its value
        bl ct_next
sch_skip:
        cmp r6, #0
        beq sch_set
        adds r0, #1
        bl ct_next
        subs r6, #1
        b sch_skip
sch_set:
        ldrb r0, [r0]
        ldrh r1, [r7]
        str r0, [r11, r1]
        ldrb r0, [r7, #3]       @ Hook 1: menus and bars resized
        cmp r0, #1
        bne sch_h2
        bl ui_metrics
        b sch_done
sch_h2:
        cmp r0, #2              @ Hook 2: the busy icon hidden now
        bne sch_done
        bl no_busy
sch_done:
        bl fonts_sync           @ (a font chosen: read it)
        pop {r4-r7, pc}

@ no_busy: if U_NOBUSY, freeze DB48x's header (1 FREEZE): it draws its
@ busy icon there while RPL runs (builds, loads, garbage collection),
@ over Ed's status bar, unless the header is frozen. The exit command
@ lifts it when Ed quits or runs a program (0 FREEZE, see exit_command).
no_busy:
        ldr r0, [r11, #U_NOBUSY]
        cmp r0, #0
        it eq
        bxeq lr
        ldr r0, =SRC_FREEZE
        b eval_lbl

@ cmd_snippets: the snippets of EdSnippets.txt (in DATA), read into the
@ gap of the buffer while the list is up; ENTER inserts one at the start
@ of the cursor's line
cmd_snippets:
        push {r4, lr}
        bl snip_load
        cmp r0, #0
        beq csn_done
        movs r0, #0
        str r0, [r11, #U_LFN]
        str r0, [r11, #U_LFLT]
        movs r0, #4
        bl list_run
csn_done:
        pop {r4, pc}

@ snip_load: index EdSnippets.txt (DATA), read a piece at a time into the
@ spare room (ReadFileAt): for each "@@ " line, a record at S_POOL: where
@ the line is in the file, where the text after it starts and ends (the
@ next "@@ " line, or the file's end), then the line without "@@ " (name
@ and description), zero-terminated, the record padded to 4 bytes.
@ -> r0 = 1 if done (U_SNIPN records, U_SNIPO the file's size); else 0
@ and a message. (Offsets only: each read may move the scratch.)
@    r4 where in the file   r5 piece size   r6 the piece   r7 its end
@    r8 the pool's next record   r10 the last record + 1 (0: none)
@    [sp] the line being looked at
snip_load:
        push {r4-r8, r10, lr}
        sub sp, sp, #4
        bl spare_room           @ Pieces of 8 KB at most, in the spare
        movs r5, r1             @ room
        cmp r5, #512
        blo sld_room
        movw r1, #8192
        cmp r5, r1
        it hi
        movhi r5, r1
        ldr r1, [r11, #U_BUFOFF]
        add r0, r0, r1
        str r0, [r11, #U_RDST]
        movs r4, #0
        movs r8, #0
        movs r10, #0
        str r4, [r11, #U_SNIPN]
sld_piece:
        ldr r0, =STR_SNIPF
        mov r1, r4
        mov r2, r5
        mvn r3, #0
        bl read_into
        cmp r0, #0
        beq sld_none
        mov r6, r0
        ldr r1, [r11, #U_DLEN]  @ The file's size; this piece's bytes
        str r1, [r11, #U_SNIPO]
        sub r1, r1, r4
        cmp r1, r5
        it hi
        movhi r1, r5
        add r7, r6, r1
        str r6, [sp]
sld_line:
        ldr r0, [sp]
        cmp r0, r7
        bhs sld_more
        mov r1, r7
        bl to_eol               @ r0 = its newline, or the piece's end
        cmp r0, r7
        blo sld_full
        ldr r1, [sp]            @ Cut by the piece's end: read again from
        cmp r1, r6              @ it (unless the file ends there, or the
        beq sld_full            @ line fills the piece)
        sub r1, r7, r6
        add r1, r1, r4
        ldr r2, [r11, #U_SNIPO]
        cmp r1, r2
        bhs sld_full
        ldr r1, [sp]
        sub r1, r1, r6
        add r4, r4, r1
        b sld_piece
sld_full:
        ldr r1, [sp]            @ r1 = the line, r0 = its end
        sub r2, r0, r1
        cmp r2, #3
        blt sld_next
        ldrb r2, [r1]
        cmp r2, #64             @ "@@ "
        bne sld_next
        ldrb r2, [r1, #1]
        cmp r2, #64
        bne sld_next
        ldrb r2, [r1, #2]
        cmp r2, #' '
        bne sld_next
        ldr r2, [r11, #U_SNIPN] @ Room for another record?
        movw r3, #LISTN / 2
        cmp r2, r3
        bge sld_done
        movw r3, #POOLN - 176
        cmp r8, r3
        bgt sld_done
        sub r1, r1, r6          @ r1 = the line's place in the file
        add r1, r1, r4
        ldr r12, [r11, #U_SCR]
        movw r3, #S_POOL
        add r12, r12, r3        @ r12 = the pool
        cmp r10, #0             @ The last one's text ends here
        beq sld_first
        add r3, r12, r10
        str r1, [r3, #7]
sld_first:
        add r3, r12, r8         @ The record: the line, the text, its end
        str r1, [r3]
        sub r2, r0, r6
        add r2, r2, r4
        adds r2, #1
        str r2, [r3, #4]
        ldr r2, [r11, #U_SNIPO]
        str r2, [r3, #8]
        add r10, r8, #1
        ldr r1, [sp]            @ and the line, without "@@ " and CR
        adds r1, #3
        adds r3, #12
        movs r12, #150
sld_copy:
        cmp r1, r0
        bhs sld_end
        ldrb r2, [r1], #1
        cmp r2, #13
        beq sld_copy
        strb r2, [r3], #1
        subs r12, #1
        bne sld_copy
sld_end:
        movs r2, #0
        strb r2, [r3], #1
        adds r3, #3
        bic r3, r3, #3
        ldr r12, [r11, #U_SCR]
        movw r2, #S_POOL
        add r12, r12, r2
        sub r8, r3, r12
        ldr r2, [r11, #U_SNIPN]
        adds r2, #1
        str r2, [r11, #U_SNIPN]
sld_next:
        adds r0, #1             @ The next line
        str r0, [sp]
        b sld_line
sld_more:
        sub r1, r7, r6          @ The next piece, if any
        add r4, r4, r1
        ldr r1, [r11, #U_SNIPO]
        cmp r4, r1
        blo sld_piece
sld_done:
        movs r0, #1
        add sp, sp, #4
        pop {r4-r8, r10, pc}
sld_none:
        ldr r0, [r11, #U_XWHY]  @ No file (or no room)
        cmp r0, #1
        beq sld_room
        ldr r0, =STR_NOSNIP
        b sld_msg
sld_room:
        ldr r0, =STR_SNIPROOM
sld_msg:
        bl set_msg
        movs r0, #0
        add sp, sp, #4
        pop {r4-r8, r10, pc}

@ snip_rec: r0 = item -> r0 = its record (snip_load)
snip_rec:
        ldr r1, [r11, #U_SCR]
        movw r12, #S_LIST
        add r1, r1, r12
        ldr r0, [r1, r0, lsl #3]
        ldr r1, [r11, #U_SCR]
        movw r12, #S_POOL
        add r1, r1, r12
        add r0, r0, r1
        bx lr

@ snip_text: r0 = item -> r0 = its text, read from EdSnippets.txt into
@ the spare room, r1 = its end; r0 = 0 if it can't be (U_XWHY: why).
@ Kept for the next call (U_XENT: its record + 1, the items change with
@ the filter) while the list is up.
@    r4 its record's offset + 1   r5 length
snip_text:
        push {r4, r5, r6, lr}
        ldr r1, [r11, #U_SCR]
        movw r12, #S_LIST
        add r1, r1, r12
        ldr r4, [r1, r0, lsl #3]
        adds r4, #1
        ldr r1, [r11, #U_XENT]
        cmp r1, r4
        beq stx_have
        movs r1, #0
        str r1, [r11, #U_XENT]
        bl snip_rec
        ldr r1, [r0, #4]        @ From its text to its end
        ldr r2, [r0, #8]
        subs r5, r2, r1
        it lt
        movlt r5, #0
        mov r2, r5
        ldr r0, =STR_SNIPF
        ldr r3, [r11, #U_SNIPO]
        bl fetch_part
        cmp r0, #0
        beq stx_none
        str r5, [r11, #U_SNLEN]
        str r4, [r11, #U_XENT]
stx_have:
        ldr r0, [r11, #U_BUF]
        ldr r1, [r11, #U_XBLK]
        add r0, r0, r1
        ldr r1, [r11, #U_SNLEN]
        add r1, r1, r0
        pop {r4, r5, r6, pc}
stx_none:
        movs r0, #0
        mov r1, r0
        pop {r4, r5, r6, pc}

cmd_help:
        push {r4, lr}
        movs r0, #0
        str r0, [r11, #U_LFN]
        str r0, [r11, #U_LFLT]
        movs r0, #2
        bl list_run
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  list_run: r0 = kind (0 catalog, 1 labels, 2 help, 3 open, 4 snippets):
@  show the list and act on the keys until ENTER or EXIT
@    r4 key   r5 mode before   r6 shift for this key   r7 shift of the
@    held key (its repeats move as it did)   r8 U_BDIRTY before
@ ----------------------------------------------------------------------------
list_run:
        push {r4-r8, lr}
        str r0, [r11, #U_LKIND]
        movs r0, #0
        str r0, [r11, #U_LSEL]
        str r0, [r11, #U_LTOP]
        str r0, [r11, #U_SHIFT]
        str r0, [r11, #U_HELD]
        str r0, [r11, #U_PVTOP]
        str r0, [r11, #U_MARQI]
        str r0, [r11, #U_XENT]  @ (the spare room may have changed)
        str r0, [r11, #U_HDENT] @ (U_DEC2 is used for the list)
        ldr r8, [r11, #U_BDIRTY] @ No auto build while the list is up:
        str r0, [r11, #U_BDIRTY] @ wait_key only repeats the arrows
        ldr r5, [r11, #U_MODE]  @ (typing in the filter uses EDIT maps)
        ldr r0, [r11, #U_INLIST] @ The list's fonts in the room of the
        adds r0, #1             @ editor's (read back as it comes back)
        str r0, [r11, #U_INLIST]
        bl fonts_sync           @ (its rows may be read into the gap: the
        movs r0, #1             @ room grows now if it must, not once
        str r0, [r11, #U_NOGROW] @ they are, until the last list goes)
lr_build:
        bl list_items
lr_draw:
        bl list_draw
        bl marq_start           @ The selected row too wide: it scrolls
lr_key:
        bl wait_key
        cmp r0, #0
        bne lr_got
        ldr r0, [r11, #U_MARQAT]
        cmp r0, #0
        beq lr_key
        bl marq_tick
        b lr_key
lr_got:
        mov r4, r0
        ldr r0, [r11, #U_REPN]  @ A held arrow repeating
        cmp r0, #0
        beq lr_fresh
        mov r6, r7
        b lr_keys
lr_fresh:
        cmp r4, #K_SHIFT
        bne lr_noshift
        ldr r0, [r11, #U_SHIFT]
        adds r0, #1
        cmp r0, #3
        it eq
        moveq r0, #0
        str r0, [r11, #U_SHIFT]
        b lr_draw
lr_noshift:
        ldr r6, [r11, #U_SHIFT]
        mov r7, r6
        movs r0, #0
        str r0, [r11, #U_SHIFT]
lr_keys:
        cmp r4, #K_EXIT
        beq lr_done
        ldr r0, [r11, #U_LKIND] @ Settings: change the value
        cmp r0, #5
        bne lr_klist
        movs r1, #1
        cmp r4, #K_ENTER
        beq lr_set
        cmp r4, #26             @ 6
        beq lr_set
        cmp r4, #37             @ +
        beq lr_set
        mvn r1, #0
        cmp r4, #24             @ 4
        beq lr_set
        cmp r4, #32             @ -
        beq lr_set
        cmp r4, #K_LEFT
        beq lr_up
        cmp r4, #K_RIGHT
        beq lr_down
        b lr_key
lr_set:
        ldr r0, [r11, #U_LSEL]
        bl set_change
        b lr_draw
lr_klist:
        cmp r4, #K_ENTER
        beq lr_enter
        cmp r4, #K_LEFT
        beq lr_up
        cmp r4, #K_RIGHT
        beq lr_down
        cmp r4, #K_BSP
        beq lr_bksp
        ldr r0, [r11, #U_LKIND] @ Snippets, catalog: F5 F6 scroll the
        cmp r0, #4              @ preview
        it ne
        cmpne r0, #0
        bne lr_kcat
        cmp r4, #K_F1 + 4
        beq lr_pvup
        cmp r4, #K_F1 + 5
        beq lr_pvdown
lr_kcat:
        cmp r4, #K_F1           @ F1..F4 in the catalog: kinds
        blt lr_type
        cmp r4, #K_F1 + 3
        bgt lr_key
        ldr r0, [r11, #U_LKIND]
        cmp r0, #0
        bne lr_key
        sub r0, r4, #K_F1
        str r0, [r11, #U_LCAT]
        b lr_reset
lr_up:
        bl list_step            @ A line, a page with SHIFT, the first
        ldr r0, [r11, #U_LSEL]  @ with SHIFT SHIFT
        subs r0, r0, r1
        it lt
        movlt r0, #0
        b lr_moved
lr_down:
        bl list_step
        ldr r0, [r11, #U_LSEL]
        add r0, r0, r1
        ldr r1, [r11, #U_LN]
        cmp r0, r1
        it ge
        subge r0, r1, #1
        cmp r0, #0
        it lt
        movlt r0, #0
lr_moved:
        ldr r1, [r11, #U_LSEL]  @ Another one: its preview from the top
        cmp r0, r1
        itt ne
        movne r1, #0
        strne r1, [r11, #U_PVTOP]
        str r0, [r11, #U_LSEL]
        str r4, [r11, #U_HELD]  @ Held, the key repeats
        b lr_draw
lr_pvup:
        ldr r0, [r11, #U_PVTOP] @ (ld_snip keeps it in range)
        subs r0, #1
        it lt
        movlt r0, #0
        b lr_pv
lr_pvdown:
        ldr r0, [r11, #U_PVTOP]
        adds r0, #1
lr_pv:
        str r0, [r11, #U_PVTOP]
        str r4, [r11, #U_HELD]  @ Held, the key repeats
        b lr_draw
lr_pgup:
        movs r6, #1
        b lr_up
lr_pgdn:
        movs r6, #1
        b lr_down
lr_bksp:
        ldr r0, [r11, #U_LFN]
        cmp r0, #0
        beq lr_key
        subs r0, #1
        str r0, [r11, #U_LFN]
        addw r1, r11, #U_LFLT
        movs r2, #0
        strb r2, [r1, r0]
        b lr_reset
lr_type:
        ldr r0, [r11, #U_LKIND] @ Help: 8 and 2 scroll too, 9 and 3 page
        cmp r0, #2
        bne lr_char
        cmp r4, #20
        beq lr_up
        cmp r4, #30
        beq lr_down
        cmp r4, #21
        beq lr_pgup
        cmp r4, #31
        beq lr_pgdn
        b lr_key
lr_char:
        str r6, [r11, #U_SHIFT] @ A character for the filter
        movs r0, #1
        str r0, [r11, #U_MODE]
        mov r0, r4
        bl key_command
        str r5, [r11, #U_MODE]
        cmp r0, #C_FIRST
        bhs lr_mode
        cmp r0, #' '
        bls lr_key
        ldr r1, [r11, #U_LFN]
        cmp r1, #20
        bge lr_key
        addw r2, r11, #U_LFLT
        strb r0, [r2, r1]
        adds r1, #1
        str r1, [r11, #U_LFN]
        movs r0, #0
        strb r0, [r2, r1]
lr_reset:
        movs r0, #0
        str r0, [r11, #U_PVTOP]
        str r0, [r11, #U_LSEL]
        str r0, [r11, #U_LTOP]
        b lr_build
lr_mode:
        cmp r0, #C_NUMMODE      @ abc / 123
        bne lr_key
        bl cmd_nummode
        b lr_draw
lr_enter:
        ldr r0, [r11, #U_LN]
        cmp r0, #0
        bne lr_item
        ldr r0, [r11, #U_LKIND] @ Open, nothing matches: the name typed
        cmp r0, #3
        bne lr_done
        addw r0, r11, #U_PROMPT
        addw r1, r11, #U_LFLT
        bl sb_str
        b lr_done
lr_item:
        bl list_enter
lr_done:
        ldr r0, [r11, #U_INLIST]
        subs r0, #1
        str r0, [r11, #U_INLIST]
        cmp r0, #0
        it eq
        streq r0, [r11, #U_NOGROW]
        bl fonts_sync           @ The editor's fonts back
        bl ui_metrics           @ The bars' font back
        str r5, [r11, #U_MODE]
        movs r0, #0
        str r0, [r11, #U_MARQAT]
        str r0, [r11, #U_HELD]
        str r0, [r11, #U_REPN]
        ldr r0, [r11, #U_BDIRTY] @ (ENTER may have changed the text)
        orr r0, r0, r8
        str r0, [r11, #U_BDIRTY]
        pop {r4-r8, pc}

@ list_step: r6 = shift -> r1 = items to move: 1, a page (the items shown
@ less one) with SHIFT, all of them with SHIFT SHIFT
list_step:
        movs r1, #1
        cmp r6, #1
        blo lst_done
        bhi lst_all
        ldr r1, [r11, #U_LROWS]
        subs r1, #1
        cmp r1, #1
        it lt
        movlt r1, #1
        bx lr
lst_all:
        ldr r1, [r11, #U_LN]
lst_done:
        bx lr

@ list_enter: act on the selected item
list_enter:
        push {r4-r6, lr}
        ldr r0, [r11, #U_LSEL]
        ldr r1, [r11, #U_SCR]
        movw r12, #S_LIST
        add r1, r1, r12
        add r4, r1, r0, lsl #3
        ldr r0, [r11, #U_LKIND]
        cmp r0, #1
        beq lse_label
        cmp r0, #3
        beq lse_open
        cmp r0, #4
        beq lse_snip
        cmp r0, #0
        bne lse_done
        ldr r0, [r11, #U_LINS]  @ Catalog: insert the name (the rest of
        cmp r0, #0              @ it after what was typed), and a space
        blt lse_done             @ after an instruction or directive
        ldr r0, [r4]
        bl cat_kind
        mov r6, r0
        ldr r0, [r4]
        bl cat_text
        b lse_insert
lse_label:
        ldr r0, [r11, #U_MODE]  @ Labels: go there in NAV
        cmp r0, #0
        bne lse_lins
        ldr r0, [r4]
        bl jump
        b lse_done
lse_lins:
        movs r6, #2             @ (no space after)
        sub sp, sp, #24         @ Complete the name in EDIT
        mov r5, sp
        ldr r4, [r4]
        bl read_word_case
        mov r0, sp
        bl le_ins_name
        add sp, sp, #24
        b lse_done
lse_insert:
        bl le_ins_name
lse_done:
        pop {r4-r6, pc}
lse_snip:
        ldr r0, [r11, #U_LSEL]
        bl snip_insert
        pop {r4-r6, pc}
lse_open:                       @ Open: the name chosen goes in U_PROMPT
        ldr r0, [r4]
        adds r1, r0, #1
        beq lse_files
        adds r1, r0, #2
        beq lse_back
        ldr r1, [r11, #U_SCR]   @ A variable
        movw r12, #S_POOL
        add r1, r1, r12
        add r1, r1, r0
        addw r0, r11, #U_PROMPT
        movs r2, #63
lse_vcopy:
        ldrb r3, [r1], #1
        strb r3, [r0], #1
        cmp r3, #0
        beq lse_done
        subs r2, #1
        bne lse_vcopy
        movs r3, #0
        strb r3, [r0]
        b lse_done
lse_back:
        addw r0, r11, #U_PROMPT @ The previous one
        addw r1, r11, #U_PREV
        bl sb_str
        b lse_done
lse_files:
        bl pick_file
        b lse_done

@ pick_file: the system's file selection screen, in DATA, for .txt files;
@ with native API 3 it also offers a new file -> r0 = 1 if a name was
@ chosen (in U_PROMPT, else emptied)
pick_file:
        push {r4, lr}
        ldr r12, [r11, #U_BASE]
        ldr r0, =STR_OPENT
        add r0, r0, r12
        ldr r1, =STR_DATADIR
        add r1, r1, r12
        ldr r2, =STR_TXTEXT
        add r2, r2, r12
        addw r3, r11, #U_PROMPT
        rpl SelectNewFile
        mov r4, r0
        bl flush_keys
        cmp r4, #0
        bne pkf_none
        movs r0, #1
        pop {r4, pc}
pkf_none:
        movs r0, #0             @ (nothing chosen)
        strb r0, [r11, #U_PROMPT]
        pop {r4, pc}
        .ltorg

@ le_ins_name: r0 = name, r6 = kind: insert what is not typed yet, and
@ a space for kinds 0 and 1
le_ins_name:
        push {r4-r6, lr}
        mov r4, r0
        ldr r1, [r11, #U_LINS]
        cmp r1, #0
        ble lin_all
        bl word_before          @ Does the name start with what was typed?
        mov r5, r0
        ldr r2, [r11, #U_LINS]
        movs r3, #0
lin_cmp:
        cmp r3, r2
        bge lin_rest
        add r0, r5, r3
        bl chr
        bl lower
        mov r1, r0
        ldrb r0, [r4, r3]
        push {r1, r2, r3}
        bl lower
        pop {r1, r2, r3}
        cmp r0, r1
        bne lin_all
        adds r3, #1
        b lin_cmp
lin_rest:
        add r4, r4, r2          @ Yes: the rest of it
lin_all:
        mov r0, r4
        bl cstrlen
        mov r1, r0
        mov r0, r4
        bl type_bytes
        cmp r6, #2
        bge lin_done
        movs r0, #' '
        bl type_char
lin_done:
        pop {r4-r6, pc}

@ read_word_case: r4 = position, r5 = buffer: the name there as it is
read_word_case:
        push {r4-r6, lr}
        movs r6, #0
rwc_loop:
        mov r0, r4
        bl chr
        mov r2, r0
        bl is_word
        cmp r0, #0
        beq rwc_end
        cmp r6, #19
        bge rwc_skip
        strb r2, [r5, r6]
        adds r6, #1
rwc_skip:
        adds r4, #1
        b rwc_loop
rwc_end:
        movs r0, #0
        strb r0, [r5, r6]
        pop {r4-r6, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  list_items: fill S_LIST for the kind and the filter, U_LN items
@ ----------------------------------------------------------------------------
list_items:
        push {r4-r8, r10, r11, lr}
        sub sp, sp, #24
        ldr r4, [r11, #U_SCR]
        movw r12, #S_LIST     @ r4 = next item
        add r4, r4, r12
        movs r5, #0             @ r5 = items
        ldr r0, [r11, #U_LKIND]
        cmp r0, #1
        beq li_labels
        cmp r0, #2
        beq li_help
        cmp r0, #3
        beq li_open
        cmp r0, #4
        beq li_snip
        cmp r0, #5
        beq li_set
        movs r6, #0             @ Catalog: r6 = entry
li_cat:
        bl cat_count
        cmp r6, r0
        bge li_cform
        ldr r0, [r11, #U_LCAT]  @ Of the kind chosen (F2-F4)?
        cmp r0, #0
        beq li_catf
        mov r0, r6
        bl cat_kind
        cmp r0, #3              @ (notes go with the directives)
        it eq
        moveq r0, #1
        ldr r1, [r11, #U_LCAT]
        subs r1, #1
        cmp r0, r1
        bne li_catn
li_catf:
        mov r0, r6
        bl cat_name
        bl prefix_ok
        cmp r0, #0
        beq li_catn
        str r6, [r4], #8
        adds r5, #1
li_catn:
        adds r6, #1
        b li_cat
li_cform:
        cmp r5, #0              @ Nothing starts so: an instruction's form
        bne li_end              @ (movlt, adds.w, vcmp.f32): its entry
        addw r1, r11, #U_LFLT
        ldrb r0, [r1]
        cmp r0, #0
        beq li_end
        sub sp, sp, #24
        mov r2, sp
        movs r3, #20
li_cflow:
        ldrb r0, [r1], #1       @ (in lower case, 20 characters at most)
        sub r12, r0, #'A'
        cmp r12, #26
        it lo
        addlo r0, #32
        strb r0, [r2], #1
        cmp r0, #0
        beq li_cfnd
        subs r3, #1
        bne li_cflow
        movs r0, #0
        strb r0, [r2]
li_cfnd:
        mov r0, sp
        bl lookup_mnem
        add sp, sp, #24
        movs r6, r0
        bmi li_end
        ldr r0, [r11, #U_LCAT]  @ (of the kind chosen)
        cmp r0, #0
        beq li_cfadd
        mov r0, r6
        bl cat_kind
        cmp r0, #3
        it eq
        moveq r0, #1
        ldr r1, [r11, #U_LCAT]
        subs r1, #1
        cmp r0, r1
        bne li_end
li_cfadd:
        str r6, [r4], #8
        adds r5, #1
        b li_end
li_help:
        bl spare_room           @ Help: each line of its text (in our
        movw r2, #HELP_N        @ code) copied into the spare room, as
        cmp r1, r2              @ the details or snippets read there
        blo li_hnone
        str r0, [r11, #U_XBLK]
        ldr r1, [r11, #U_BUFOFF]
        add r0, r0, r1
        ldr r1, [r11, #U_SCR]
        add r6, r0, r1
        ldr r1, =HELP_TXT
        ldr r3, [r11, #U_BASE]
        add r1, r1, r3
        mov r3, r6
li_hcopy:
        ldrb r0, [r1], #1
        strb r0, [r3], #1
        subs r2, #1
        bne li_hcopy
        b li_hline
li_hnone:
        ldr r0, =STR_NOHELP
        bl set_msg
        b li_end
li_hline:
        ldrb r0, [r6]           @ Two empty lines end it
        cmp r0, #0
        bne li_hadd
        ldrb r0, [r6, #1]
        cmp r0, #0
        beq li_end
li_hadd:
        ldr r0, [r11, #U_BUF]   @ (kept as an offset: the help is in the
        sub r0, r6, r0          @ scratch, which may move)
        str r0, [r4], #8
        adds r5, #1
li_hskip:
        ldrb r0, [r6], #1
        cmp r0, #0
        bne li_hskip
        movw r0, #LISTN
        cmp r5, r0
        blt li_hline
        b li_end
li_labels:
        movs r6, #0             @ Labels: r6 = line start, r7 = line,
        movs r7, #1             @ r8 = text length
        bl text_len
        mov r8, r0
        mov r10, sp             @ name buffer
li_line:
        mov r0, r6
        bl skip_blank
        str r0, [sp, #20]       @ (after the name buffer)
        bl chr
        bl is_word
        cmp r0, #0
        beq li_lnext
        push {r4, r5}           @ Read the name
        ldr r4, [sp, #28]
        mov r5, r10
        bl read_word_case
        pop {r4, r5}
        ldr r1, [sp, #20]
        bl li_after             @ r0 = 1 if a colon follows (a label) or
        cmp r0, #0              @ it is .equ name / name =, r1 = where
        beq li_lnext
        str r1, [sp, #20]
        mov r0, r10
        bl prefix_ok
        cmp r0, #0
        beq li_lnext
        ldr r2, [sp, #20]
        str r2, [r4]
        str r7, [r4, #4]
        adds r4, #8
        adds r5, #1
        movw r0, #LISTN
        cmp r5, r0
        bge li_end
li_lnext:
        mov r0, r6
        bl next_line
        mov r6, r0
        adds r7, #1
        cmp r1, #0
        bne li_line
        b li_end
li_snip:
        ldr r7, [r11, #U_SCR]   @ Snippets: their records (snip_load), r6
        movw r0, #S_POOL        @ = the next one's offset, r8 = left
        add r7, r7, r0
        movs r6, #0
        ldr r8, [r11, #U_SNIPN]
li_srec:
        cmp r8, #0
        beq li_end
        add r0, r7, r6
        adds r0, #12
        bl prefix_ok
        cmp r0, #0
        beq li_snext
        str r6, [r4], #8
        adds r5, #1
li_snext:
        add r0, r7, r6
        adds r0, #12
        bl ct_next
        adds r0, #3
        bic r0, r0, #3
        sub r6, r0, r7
        subs r8, #1
        b li_srec
li_set:
        movs r0, #0             @ Settings: 0 .. NSET-1
li_sone2:
        str r0, [r4], #8
        adds r0, #1
        cmp r0, #NSET
        blt li_sone2
        movs r5, #NSET
li_end:
        str r5, [r11, #U_LN]
        add sp, sp, #24
        pop {r4-r8, r10, r11, pc}
li_open:
        ldr r0, [r11, #U_LFN]   @ Open: with nothing typed, the files and
        cmp r0, #0              @ the previous one first
        bne li_vars
        mvn r0, #0
        str r0, [r4], #8
        adds r5, #1
        addw r0, r11, #U_PREV
        ldrb r0, [r0]
        cmp r0, #0
        beq li_vars
        mvn r0, #1
        str r0, [r4], #8
        adds r5, #1
li_vars:
        ldr r6, [r11, #U_SCR]   @ then the variables: r6 = name, r7 = end,
        movw r12, #S_POOL       @ r8 = the names' start
        add r6, r6, r12
        mov r8, r6
        ldr r7, [r11, #U_VPOOL]
        add r7, r7, r6
li_vname:
        cmp r6, r7
        bhs li_end
        mov r0, r6
        bl prefix_ok
        cmp r0, #0
        beq li_vskip
        sub r0, r6, r8
        str r0, [r4], #8
        adds r5, #1
        movw r0, #LISTN / 2     @ (the items use the first half)
        cmp r5, r0
        bge li_end
li_vskip:
        ldrb r0, [r6], #1
        cmp r0, #0
        bne li_vskip
        b li_vname

@ li_after: r1 = position of a name, r10 = it -> r0 = 1 if it is
@ defined there: name: or name = , or the name is .equ/.set and the
@ next one is (then r10 and r1 change to that one)
li_after:
        push {r4-r6, lr}
        mov r4, r1
        mov r0, r10
        bl cstrlen
        add r0, r0, r4
        mov r5, r0
        bl skip_blank
        bl chr
        cmp r0, #':'
        beq la_yes
        cmp r0, #'='
        beq la_yes
        ldr r0, [r10]           @ .equ or .set: then the next name
        ldr r1, =0x7571652E     @ ".equ"
        cmp r0, r1
        beq la_equ
        ldr r1, =0x7465732E     @ ".set"
        cmp r0, r1
        bne la_no
la_equ:
        ldrb r0, [r10, #4]
        cmp r0, #0
        bne la_no
        mov r0, r5
        bl skip_blank
        mov r4, r0
        mov r5, r10
        push {r4}
        bl read_word_case
        pop {r1}
        ldrb r0, [r10]
        cmp r0, #0
        beq la_no
        movs r0, #1
        pop {r4-r6, pc}
la_yes:
        mov r1, r4
        movs r0, #1
        pop {r4-r6, pc}
la_no:
        movs r0, #0
        pop {r4-r6, pc}

@ prefix_ok: r0 = name -> r0 = 1 if it starts with U_LFLT (ignoring case)
prefix_ok:
        push {r4, lr}
        addw r1, r11, #U_LFLT
po_loop:
        ldrb r2, [r1], #1
        cmp r2, #0
        beq po_yes
        ldrb r3, [r0], #1
        sub r12, r2, #'A'
        cmp r12, #26
        it lo
        addlo r2, #32
        sub r12, r3, #'A'
        cmp r12, #26
        it lo
        addlo r3, #32
        cmp r2, r3
        beq po_loop
        movs r0, #0
        pop {r4, pc}
po_yes:
        movs r0, #1
        pop {r4, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  list_draw: title, items, and for the catalog the selected one's
@  syntax and description
@    r4 item   r5 y   r6 last y   r7 items area rows
@ ----------------------------------------------------------------------------
list_draw:
        push {r4-r8, r10, r11, lr}
        sub sp, sp, #4
        bl fonts_sync           @ Its fonts (SIN, Settings may change them)
        bl list_metrics         @ (again each time: Settings may change it)
        bl clear_screen
        bl top_font             @ Title bar (the Status bar setting)
        movs r0, #0
        movs r1, #0
        movw r2, #400
        ldr r3, [r11, #U_TOPH]
        subs r3, #1
        movs r12, #1
        bl rect
        movs r0, #1
        str r0, [r11, #D_INK]
        addw r0, r11, #U_TMP
        ldr r1, [r11, #U_LKIND]
        cmp r1, #1
        beq ld_tlab
        cmp r1, #2
        beq ld_thelp
        cmp r1, #3
        beq ld_topen
        cmp r1, #4
        beq ld_tsnip
        cmp r1, #5
        beq ld_tset
        ldr r1, =STR_CATALOG
        bl sb_lbl
        ldr r1, [r11, #U_LCAT]
        ldr r2, =STR_CATS       @ all, instructions...: 14 bytes each
        movs r3, #14
        mla r1, r1, r3, r2
        bl sb_lbl
        b ld_tflt
ld_tlab:
        ldr r1, =STR_LABELS
        bl sb_lbl
        b ld_tflt
ld_topen:
        ldr r1, =STR_OPENT
        bl sb_lbl
        b ld_tflt
ld_tsnip:
        ldr r1, =STR_SNIPT
        bl sb_lbl
        b ld_tflt
ld_tset:
        ldr r1, =STR_SETT       @ (no filter: ENTER, 4, 6 change values)
        bl sb_lbl
        ldr r1, =STR_SETKEYS
        bl sb_lbl
        b ld_tdraw
ld_thelp:
        ldr r1, =STR_HELPT
        bl sb_lbl
        b ld_tdraw
ld_tflt:
        movs r1, #' '
        strb r1, [r0], #1
        strb r1, [r0], #1
        addw r1, r11, #U_LFLT
        bl sb_str
        movs r1, #'_'
        strb r1, [r0], #1
        movs r1, #0
        strb r1, [r0]
        ldr r1, [r11, #U_LN]    @ and the count
        push {r1}
        ldr r1, =STR_SPACE2
        bl sb_lbl
        pop {r1}
        bl sb_num
        ldr r1, [r11, #U_LKIND] @ Snippets, catalog: the preview's keys
        cmp r1, #4
        it ne
        cmpne r1, #0
        bne ld_tdraw
        ldr r1, =STR_PVKEYS
        bl sb_lbl
ld_tdraw:
        addw r0, r11, #U_TMP + 300 @ abc/123 on the right (at U_TMP's
        bl mode_name            @ end), the title cut short of it
        addw r2, r11, #U_TMP + 300
        bl str_pix
        rsb r0, r0, #398 - 6
        str r0, [r11, #D_XMAX]
        movs r0, #2
        movs r1, #1
        addw r2, r11, #U_TMP
        bl draw_str
        ldr r0, [r11, #D_XMAX]
        adds r0, #6
        movs r1, #0
        str r1, [r11, #D_XMAX]
        movs r1, #1
        addw r2, r11, #U_TMP + 300
        bl draw_str
        movs r0, #0
        str r0, [r11, #D_INK]
@ How many rows: the catalog keeps CAT_DET lines for the description
        bl ui_font              @ (the rows: the list's font)
        ldr r6, [r11, #U_UIH]   @ r6 = row height
        movs r7, #239
        ldr r0, [r11, #U_TOPH]
        subs r7, r7, r0
        ldr r0, [r11, #U_LKIND]
        cmp r0, #0
        beq ld_det
        cmp r0, #4
        bne ld_rows
ld_det:
        movs r0, #CAT_DET
        mul r0, r0, r6
        subs r7, r7, r0
        subs r7, #3
ld_rows:
        udiv r7, r7, r6
        str r7, [r11, #U_LROWS]
        ldr r0, [r11, #U_LSEL]  @ Keep the selection in view
        ldr r1, [r11, #U_LTOP]
        cmp r0, r1
        it lt
        movlt r1, r0
        add r2, r1, r7
        cmp r0, r2
        it ge
        subge r1, r0, r7
        it ge
        addge r1, #1
        str r1, [r11, #U_LTOP]
        mov r4, r1
        ldr r5, [r11, #U_TOPH]  @ (below the title bar)
        adds r5, #1
        movs r8, #0
ld_item:
        cmp r8, r7
        bge ld_detail
        ldr r0, [r11, #U_LN]
        cmp r4, r0
        bge ld_detail
        mov r0, r4
        mov r1, r5
        bl list_row
        ldr r0, [r11, #U_LSEL]  @ Selected: inverted
        cmp r0, r4
        bne ld_next
        movs r0, #0
        sub r1, r5, #1
        movw r2, #400
        mov r3, r6
        movs r12, #2
        bl rect
ld_next:
        adds r4, #1
        add r5, r5, r6
        adds r8, #1
        b ld_item
ld_detail:
        ldr r0, [r11, #U_LN]
        cmp r0, #0
        beq ld_done
        ldr r0, [r11, #U_LKIND]
        cmp r0, #4
        beq ld_snip
        cmp r0, #0
        bne ld_done
        movs r0, #CAT_DET       @ A line, then the text
        mul r0, r0, r6
        rsb r8, r0, #240        @ r8 = y of the syntax
        sub r0, r8, #2
        movs r1, #0
        movw r2, #399
        movs r3, #1
        bl hspan
        ldr r0, [r11, #U_LSEL]
        ldr r1, [r11, #U_SCR]
        movw r12, #S_LIST
        add r1, r1, r12
        ldr r0, [r1, r0, lsl #3]
        mov r1, r8              @ Syntax, description, details
        bl cat_detail
        b ld_done
ld_snip:
        movs r0, #CAT_DET       @ A line, then the snippet's first lines
        mul r0, r0, r6
        rsb r8, r0, #240        @ r8 = y of its first line
        sub r0, r8, #2
        movs r1, #0
        movw r2, #399
        movs r3, #1
        bl hspan
        ldr r0, [r11, #U_LSEL]
        bl snip_text            @ (read from the file)
        mov r4, r0              @ r4 = the text, r10 = its end
        mov r10, r1
        cmp r4, #0
        beq ld_done
        movs r7, #0             @ Its lines: PVTOP at most lines - CAT_DET
        mov r0, r4
ld_scount:
        cmp r0, r10
        bhs ld_sclamp
        mov r1, r10
        bl to_eol
        adds r0, #1
        adds r7, #1
        b ld_scount
ld_sclamp:
        subs r7, #CAT_DET
        it lt
        movlt r7, #0
        ldr r0, [r11, #U_PVTOP]
        cmp r0, r7
        it gt
        movgt r0, r7
        str r0, [r11, #U_PVTOP]
        mov r7, r0
ld_sskip:
        cmp r7, #0              @ Skip the lines scrolled off
        beq ld_sshow
        mov r0, r4
        mov r1, r10
        bl to_eol
        adds r4, r0, #1
        subs r7, #1
        b ld_sskip
ld_sshow:
        movs r7, #CAT_DET       @ r7 = lines left
ld_sline:
        cmp r4, r10
        bhs ld_done
        addw r0, r11, #U_TMP    @ One line, its indentation made 2
        mov r1, r4
        mov r2, r10
        bl snip_line
        mov r4, r0
        movs r0, #2
        mov r1, r8
        addw r2, r11, #U_TMP
        bl draw_str
        add r8, r8, r6
        subs r7, #1
        bne ld_sline
ld_done:
        bl refresh
        add sp, sp, #4
        pop {r4-r8, r10, r11, pc}

@ to_eol: r0 = a position in memory, r1 = the end -> r0 = the newline
@ after it, or the end
to_eol:
        cmp r0, r1
        bhs te_done
        ldrb r2, [r0]
        cmp r2, #10
        beq te_done
        adds r0, #1
        b to_eol
te_done:
        bx lr

@ snip_name: r0 = item: its name, then two spaces and its description,
@ zero-terminated, in U_TMP
snip_name:
        push {r4, lr}
        bl snip_rec
        adds r0, #12
        addw r1, r11, #U_TMP
        movs r3, #150
sn_copy:
        ldrb r2, [r0], #1
        strb r2, [r1], #1
        cmp r2, #0
        beq sn_done
        subs r3, #1
        bne sn_copy
        movs r2, #0
        strb r2, [r1]
sn_done:
        pop {r4, pc}

@ snip_insert: r0 = item: insert the snippet at the start of the
@ cursor's line, and put the cursor where the snippet has <> (else
@ after it). Copied without the <> to S_LIST first (the list is done).
@    r4 text   r5 its end   r6 length   r7 cursor in it (-1: none)
@    r8 the copy
snip_insert:
        push {r4-r8, lr}
        bl snip_text            @ (read from the file)
        cmp r0, #0
        beq si_none
        bl snip_rename          @ Its labels that the text has already:
                                @ renamed, at S_LIST + SN_TXT
        cmp r1, #0              @ Too big for that: say so, insert nothing
        bne si_big
        mov r5, r0              @ (r0 = end of the renamed text)
        ldr r4, [r11, #U_SCR]
        movw r12, #S_LIST + SN_TXT
        add r4, r4, r12
        mov r8, r4              @ Without <>, in place (never longer)
        movs r6, #0
        mvn r7, #0
si_copy:
        cmp r4, r5
        bhs si_ins
        ldrb r0, [r4], #1
        cmp r0, #13             @ (PC line ends)
        beq si_copy
        cmp r0, #'<'            @ <>: the cursor goes there
        bne si_put
        cmp r4, r5
        bhs si_put
        ldrb r1, [r4]
        cmp r1, #'>'
        bne si_put
        cmp r7, #0
        bge si_put
        adds r4, #1
        mov r7, r6
        b si_copy
si_put:
        strb r0, [r8, r6]
        adds r6, #1
        b si_copy
si_big:
        ldr r0, =STR_SNIPBIG
        bl set_msg
        pop {r4-r8, pc}
si_none:
        ldr r0, [r11, #U_XWHY]
        cmp r0, #1
        ite eq
        ldreq r0, =STR_SNIPROOM
        ldrne r0, =STR_NOSNIP
        bl set_msg
        pop {r4-r8, pc}
si_ins:
        bl cursor
        bl line_start
        mov r5, r0
        mov r1, r8
        mov r2, r6
        bl insert
        cmp r0, #0
        beq si_done
        cmp r7, #0
        blt si_done
        add r0, r5, r7
        bl go
si_done:
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  Labels of a snippet that the text defines already get a new number:
@  lp_next becomes lp_next2 (then 3...), jt_0 jt_1 (or the next free).
@  Every use of the name in the snippet changes with it.
@ ----------------------------------------------------------------------------
@  (S_LIST then holds at SN_TAB the labels, SN_N entries of 40 bytes:
@  name, length, new length, new name at SN_NEW; at SN_TXT the renamed
@  text, at most SN_MAX bytes. See head.s.)

@ snip_rename: r0 = snippet text, r1 = its end -> r0 = the end of its
@ copy, at S_LIST + SN_TXT, with labels renamed; r1 = 1 if it did not
@ fit (cut)
@    r4 text   r5 end   r6 table   r7 labels   r8 out   r10 entry
snip_rename:
        push {r4-r8, r10, r11, lr}
        mov r4, r0
        mov r5, r1
        ldr r6, [r11, #U_SCR]
        movw r12, #S_LIST + SN_TAB
        add r6, r6, r12
        movs r7, #0
        mov r10, r4             @ Its labels: a name and a colon at the
sr_line:                        @ start of a line
        cmp r10, r5
        bhs sr_names
        mov r0, r10
sr_word:
        cmp r0, r5
        bhs sr_names
        ldrb r1, [r0]
        push {r0}
        mov r0, r1
        bl is_word
        mov r1, r0
        pop {r0}
        cmp r1, #0
        beq sr_wend
        adds r0, #1
        b sr_word
sr_wend:
        sub r1, r0, r10         @ r1 = its length
        cmp r1, #0
        beq sr_next
        cmp r1, #20             @ (long names are left alone)
        bgt sr_next
        ldrb r2, [r0]
        cmp r2, #':'
        bne sr_next
        cmp r7, #SN_N
        bge sr_next
        movs r2, #40
        mla r2, r7, r2, r6
        str r10, [r2]
        str r1, [r2, #4]
        movs r3, #0
        str r3, [r2, #8]
        adds r7, #1
sr_next:
        mov r0, r10             @ The next line
        mov r1, r5
        bl to_eol
        adds r10, r0, #1
        b sr_line
sr_names:
        movs r10, #0            @ Each one the text defines: a new name
sr_each:
        cmp r10, r7
        bge sr_copy
        movs r0, #40
        mla r0, r10, r0, r6
        ldr r1, [r0, #4]
        ldr r0, [r0]
        bl label_defined
        cmp r0, #0
        beq sr_enext
        mov r0, r10
        mov r1, r6
        mov r2, r7
        bl snip_newname
sr_enext:
        adds r10, #1
        b sr_each
sr_copy:
        ldr r8, [r11, #U_SCR]   @ Copy, the names changed
        movw r12, #S_LIST + SN_TXT
        add r8, r8, r12
        movw r12, #SN_MAX - 32
        add r12, r8, r12
        push {r12}              @ [sp] = where the copy must stop
        movs r10, #0            @ r10 = 1 if the last character was of a
src_loop:                       @ name
        cmp r4, r5
        bhs src_done
        ldr r12, [sp]
        cmp r8, r12
        bhs src_done
        ldrb r0, [r4]
        bl is_word
        cmp r0, #0
        beq src_char
        cmp r10, #0
        bne src_char
        mov r0, r4              @ A name starts: one to rename?
        mov r1, r5
        mov r2, r6
        mov r3, r7
        bl snip_match           @ -> r0 = entry, or 0; r1 = name end
        cmp r0, #0
        beq src_char
        mov r4, r1
        ldr r1, [r0, #8]        @ The new name
        ldr r3, [r0, #4]
        sub r3, r1, r3          @ r3 = how much longer
        add r0, r0, #SN_NEW
src_new:
        ldrb r2, [r0], #1
        strb r2, [r8], #1
        subs r1, #1
        bne src_new
src_sp:                         @ as many spaces less after it (keeping
        cmp r3, #0              @ one): the comments stay aligned
        ble src_named
        add r0, r4, #1
        cmp r0, r5
        bhs src_named
        ldrb r0, [r4]
        cmp r0, #' '
        bne src_named
        ldrb r0, [r4, #1]
        cmp r0, #' '
        bne src_named
        adds r4, #1
        subs r3, #1
        b src_sp
src_named:
        movs r10, #1
        b src_loop
src_char:
        ldrb r0, [r4], #1
        strb r0, [r8], #1
        bl is_word
        mov r10, r0
        b src_loop
src_done:
        add sp, sp, #4
        mov r0, r8
        movs r1, #0             @ All of it copied?
        cmp r4, r5
        it lo
        movlo r1, #1
        pop {r4-r8, r10, r11, pc}

@ snip_match: r0 = start of a name, r1 = end of the text, r2 = table,
@ r3 = entries -> r0 = the entry with that name and a new one, else 0;
@ r1 = the end of the name
snip_match:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
        mov r8, r4              @ r8 = end of the name
smt_end:
        cmp r8, r5
        bhs smt_scan
        ldrb r0, [r8]
        bl is_word
        cmp r0, #0
        beq smt_scan
        adds r8, #1
        b smt_end
smt_scan:
        sub r3, r8, r4          @ r3 = its length
smt_each:
        subs r7, #1
        blt smt_none
        movs r0, #40
        mla r0, r7, r0, r6
        ldr r1, [r0, #8]        @ (renamed ones only)
        cmp r1, #0
        beq smt_each
        ldr r1, [r0, #4]
        cmp r1, r3
        bne smt_each
        ldr r1, [r0]
        movs r2, #0
smt_cmp:
        cmp r2, r3
        beq smt_found
        ldrb r12, [r1, r2]
        push {r3}
        ldrb r3, [r4, r2]
        cmp r12, r3
        pop {r3}
        bne smt_each
        adds r2, #1
        b smt_cmp
smt_found:
        mov r1, r8
        pop {r4-r8, pc}
smt_none:
        movs r0, #0
        mov r1, r8
        pop {r4-r8, pc}

@ snip_newname: r0 = entry, r1 = table, r2 = entries: its new name, the
@ stem (without the digits it ends with) and the next free number:
@ not defined in the text, nor a name of the snippet, nor given already
@    r4 entry   r5 stem length   r6 number   r7 table   r8 entries
snip_newname:
        push {r4-r8, r10, r11, lr}
        movs r3, #40
        mla r4, r0, r3, r1
        mov r7, r1
        mov r8, r2
        ldr r0, [r4]            @ The digits at its end: their value
        ldr r5, [r4, #4]
        movs r6, #0
        movs r10, #1            @ (r10 = their weight)
        movs r11, #0            @ (r11 = 1 if there are any)
snn_dig:
        cmp r5, #1
        ble snn_stem
        sub r1, r5, #1
        ldrb r1, [r0, r1]
        subs r1, #'0'
        cmp r1, #9
        bhi snn_stem
        mla r6, r1, r10, r6
        movs r2, #10
        mul r10, r10, r2
        movs r11, #1
        subs r5, #1
        b snn_dig
snn_stem:
        cmp r11, #0             @ No digits: name2 first, else n + 1
        it eq
        moveq r6, #1
        ldr r11, [sp, #24]      @ (r11 back: the work area)
snn_try:
        adds r6, #1
        add r0, r4, #SN_NEW     @ stem + number
        ldr r1, [r4]
        mov r2, r5
snn_cp:
        ldrb r3, [r1], #1
        strb r3, [r0], #1
        subs r2, #1
        bne snn_cp
        mov r1, r6
        bl sb_num
        add r1, r4, #SN_NEW
        sub r0, r0, r1
        str r0, [r4, #8]        @ (its length: the entry is renamed)
        mov r1, r0              @ Free?
        add r0, r4, #SN_NEW
        bl label_defined
        cmp r0, #0
        bne snn_try
        mov r0, r4
        mov r1, r7
        mov r2, r8
        bl snip_taken
        cmp r0, #0
        bne snn_try
        pop {r4-r8, r10, r11, pc}

@ snip_taken: r0 = entry (its new name), r1 = table, r2 = entries ->
@ r0 = 1 if another entry has that name, or already that new name
snip_taken:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        ldr r7, [r4, #8]        @ r7 = length
stk_each:
        subs r6, #1
        blt stk_no
        movs r0, #40
        mla r8, r6, r0, r5
        cmp r8, r4
        beq stk_each
        ldr r0, [r8, #4]        @ Its name
        ldr r1, [r8]
        bl stk_same
        cmp r0, #0
        bne stk_yes
        ldr r0, [r8, #8]        @ Its new name
        cmp r0, #0
        beq stk_each
        add r1, r8, #SN_NEW
        bl stk_same
        cmp r0, #0
        bne stk_yes
        b stk_each
stk_yes:
        movs r0, #1
        pop {r4-r8, pc}
stk_no:
        movs r0, #0
        pop {r4-r8, pc}
stk_same:                       @ r0 = length, r1 = name: same as r4's
        cmp r0, r7              @ new name?
        bne sts_no
        add r2, r4, #SN_NEW
sts_loop:
        subs r0, #1
        blt sts_yes
        ldrb r3, [r1, r0]
        ldrb r12, [r2, r0]
        cmp r3, r12
        beq sts_loop
sts_no:
        movs r0, #0
        bx lr
sts_yes:
        movs r0, #1
        bx lr

@ label_defined: r0 = name, r1 = length -> r0 = 1 if a line of the text
@ starts with it (indented or not) and a colon
@    r4 name   r5 length   r6 line   r7 where the name would be
label_defined:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        movs r6, #0
ldf_line:
        mov r0, r6
        bl skip_blank
        mov r7, r0
        movs r8, #0
ldf_cmp:
        cmp r8, r5
        beq ldf_colon
        add r0, r7, r8
        bl chr
        ldrb r1, [r4, r8]
        cmp r0, r1
        bne ldf_next
        adds r8, #1
        b ldf_cmp
ldf_colon:
        add r0, r7, r5
        bl chr
        cmp r0, #':'
        bne ldf_next
        movs r0, #1
        pop {r4-r8, pc}
ldf_next:
        mov r0, r6
        bl next_line
        mov r6, r0
        cmp r1, #0
        bne ldf_line
        movs r0, #0
        pop {r4-r8, pc}

@ snip_line: r0 = buffer, r1 = a line of a snippet, r2 = the text's end:
@ copy it (at most 48 characters, 8 spaces of indentation shown as 2,
@ <> left out) -> r0 = the next line
snip_line:
        push {r4, lr}
        movs r3, #48
        sub r12, r2, r1         @ Indented 8: shown as 2
        cmp r12, #8
        blt sl_copy
        ldr r12, [r1]
        ldr r4, =0x20202020
        cmp r12, r4
        bne sl_copy
        ldr r12, [r1, #4]
        cmp r12, r4
        bne sl_copy
        adds r1, #6
sl_copy:
        cmp r1, r2
        bhs sl_end
        ldrb r4, [r1], #1
        cmp r4, #10
        beq sl_end
        cmp r4, #13
        beq sl_copy
        cmp r4, #'<'
        bne sl_put
        ldrb r12, [r1]
        cmp r12, #'>'
        bne sl_put
        adds r1, #1
        b sl_copy
sl_put:
        cmp r3, #0
        beq sl_copy
        strb r4, [r0], #1
        subs r3, #1
        b sl_copy
sl_end:
        movs r4, #0
        strb r4, [r0]
        mov r0, r1
        pop {r4, pc}

@ list_row: r0 = item, r1 = y: draw it
list_row:
        push {r4-r6, lr}
        mov r5, r1
        ldr r1, [r11, #U_SCR]
        movw r12, #S_LIST
        add r1, r1, r12
        add r4, r1, r0, lsl #3
        ldr r0, [r11, #U_LKIND]
        cmp r0, #1
        beq lw_label
        cmp r0, #2
        beq lw_help
        cmp r0, #3
        beq lw_open
        cmp r0, #4
        beq lw_snip
        cmp r0, #5
        beq lw_set
        ldr r0, [r4]            @ Catalog: name, syntax at column 12
        bl cat_text
        mov r6, r1
        mov r2, r0
        movs r0, #2
        mov r1, r5
        bl draw_str
        ldr r0, [r11, #D_FW]    @ syntax at column 12
        movs r1, #12
        mul r0, r0, r1
        adds r0, #2
        mov r1, r5
        mov r2, r6
        bl draw_str
        pop {r4-r6, pc}
lw_help:
        ldr r0, [r4]            @ (packed: unpacked first)
        ldr r1, [r11, #U_BUF]
        add r0, r0, r1
        addw r1, r11, #U_DEC1
        bl unpack
        movs r0, #2
        mov r1, r5
        addw r2, r11, #U_DEC1
        bl draw_str
        pop {r4-r6, pc}
lw_set:
        ldr r0, [r4]            @ Setting: label, its value at column 20
        bl set_value
        mov r6, r1
        movs r0, #2
        mov r1, r5
        bl draw_str
        ldr r0, [r11, #D_FW]
        movs r1, #20
        mul r0, r0, r1
        adds r0, #2
        mov r1, r5
        mov r2, r6
        bl draw_str
        pop {r4-r6, pc}
lw_snip:
        sub r0, r4, r1          @ Snippet: its row (scrolled if selected)
        lsr r6, r0, #3
        mov r0, r6
        bl snip_row
        movs r2, #0             @ (scrolled: only the row it is for)
        ldr r1, [r11, #U_MARQI]
        subs r1, #1
        cmp r1, r6
        it eq
        ldreq r2, [r11, #U_MARQ]
        cmp r2, r0
        it hi
        movhi r2, r0
        movs r0, #2
        mov r1, r5
        addw r12, r11, #U_DEC1
        add r2, r2, r12
        bl draw_str
        pop {r4-r6, pc}

@ snip_row: r0 = item -> its row in U_DEC1 (the name, the description
@ from column 14), r0 = its length
snip_row:
        push {r4, lr}
        bl snip_name            @ "name  description" in U_TMP
        addw r0, r11, #U_TMP
        addw r1, r11, #U_DEC1
        movs r4, #14            @ r4 = columns to column 14
srw_name:
        ldrb r2, [r0]
        cmp r2, #0
        beq srw_end
        cmp r2, #' '
        beq srw_pad
        strb r2, [r1], #1
        adds r0, #1
        subs r4, #1
        b srw_name
srw_pad:
        movs r2, #' '           @ Spaces to column 14 (one at least)
        strb r2, [r1], #1
        subs r4, #1
        bgt srw_pad
srw_sp:
        ldrb r2, [r0]
        cmp r2, #' '
        it eq
        addeq r0, #1
        beq srw_sp
srw_desc:
        ldrb r2, [r0], #1
        strb r2, [r1], #1
        cmp r2, #0
        bne srw_desc
        subs r1, #1
srw_end:
        movs r2, #0
        strb r2, [r1]
        addw r0, r11, #U_DEC1
        sub r0, r1, r0
        pop {r4, pc}

@ marq_start: in Snippets, the selected row from its start; if it is
@ wider than the screen, it scrolls (U_MARQN characters, after a pause)
marq_start:
        push {r4, lr}
        ldr r0, [r11, #U_LKIND]
        cmp r0, #4
        bne mqs_off
        ldr r0, [r11, #U_LN]
        cmp r0, #0
        beq mqs_off
        ldr r0, [r11, #U_LSEL]  @ The same row (the preview scrolled, say):
        ldr r1, [r11, #U_MARQI] @ it goes on
        subs r1, #1
        cmp r0, r1
        bne mqs_new
        ldr r1, [r11, #U_MARQAT]
        cmp r1, #0
        bne mqs_done
mqs_new:
        adds r1, r0, #1
        str r1, [r11, #U_MARQI]
        movs r1, #0
        str r1, [r11, #U_MARQ]
        str r1, [r11, #U_MARQAT]
        bl snip_row
        mov r4, r0
        bl ui_font              @ Characters that fit (the list font)
        movw r0, #398
        ldr r1, [r11, #D_FW]
        udiv r0, r0, r1
        subs r4, r4, r0
        ble mqs_done
        str r4, [r11, #U_MARQN]
        bl now_ms
        add r0, r0, #MARQ_PAUSE
        str r0, [r11, #U_MARQAT]
mqs_done:
        pop {r4, pc}
mqs_off:
        movs r0, #0
        str r0, [r11, #U_MARQAT]
        str r0, [r11, #U_MARQI]
        pop {r4, pc}

@ marq_tick: the next step of the selected row's scrolling, drawn: a
@ character more, or after a pause at the end, back to its start
marq_tick:
        push {r4-r6, lr}
        ldr r4, [r11, #U_MARQ]
        ldr r0, [r11, #U_MARQN]
        movw r5, #MARQ_STEP
        cmp r4, r0
        ite hs
        movhs r4, #0
        addlo r4, #1
        cmp r4, r0              @ At either end: a pause
        it hs
        movwhs r5, #MARQ_PAUSE
        cmp r4, #0
        it eq
        movweq r5, #MARQ_PAUSE
        str r4, [r11, #U_MARQ]
        bl now_ms
        add r0, r0, r5
        str r0, [r11, #U_MARQAT]
        bl ui_font
        ldr r6, [r11, #U_UIH]   @ The row: y = 1 + title + height * row
        ldr r0, [r11, #U_LSEL]
        ldr r1, [r11, #U_LTOP]
        sub r0, r0, r1
        mul r5, r0, r6
        ldr r0, [r11, #U_TOPH]
        add r5, r5, r0
        movs r0, #0             @ White, the text, inverted
        mov r1, r5
        movw r2, #400
        mov r3, r6
        movs r12, #0
        bl rect
        ldr r0, [r11, #U_LSEL]
        adds r1, r5, #1
        bl list_row
        movs r0, #0
        mov r1, r5
        movw r2, #400
        mov r3, r6
        movs r12, #2
        bl rect
        mov r0, r5
        add r1, r5, r6
        bl send_rows
        pop {r4-r6, pc}
lw_open:
        ldr r0, [r4]
        adds r1, r0, #1
        beq lw_files
        adds r1, r0, #2
        beq lw_back
        ldr r2, [r11, #U_SCR]   @ A variable's name
        movw r12, #S_POOL
        add r2, r2, r12
        add r2, r2, r0
        movs r0, #2
        mov r1, r5
        bl draw_str
        pop {r4-r6, pc}
lw_files:
        ldr r2, =STR_FILES
        movs r0, #2
        mov r1, r5
        bl draw_lbl
        pop {r4-r6, pc}
lw_back:
        sub sp, sp, #80         @ "Back to: name"
        mov r0, sp
        ldr r1, =STR_BACKTO
        bl sb_lbl
        addw r1, r11, #U_PREV
        bl sb_str
        movs r0, #2
        mov r1, r5
        mov r2, sp
        bl draw_str
        add sp, sp, #80
        pop {r4-r6, pc}
lw_label:
        sub sp, sp, #24         @ Label: its name, its line on the right
        push {r4, r5}
        ldr r4, [r4]
        add r5, sp, #8
        bl read_word_case
        pop {r4, r5}
        movs r0, #2
        mov r1, r5
        mov r2, sp
        bl draw_str
        mov r0, sp
        movs r1, #'L'
        strb r1, [r0], #1
        ldr r1, [r4, #4]
        bl sb_num
        mov r2, sp
        bl str_width
        ldr r1, [r11, #D_FW]
        mul r0, r0, r1
        rsb r0, r0, #396
        mov r1, r5
        mov r2, sp
        bl draw_str
        add sp, sp, #24
        pop {r4-r6, pc}

@ wrap_lines: r0 = text, r1 = y, r2 = lines to draw, r3 = lines to skip
@ first: the text in lines as wide as the screen, broken at spaces, the
@ first r3 not drawn, then at most r2 drawn (row height U_UIH) -> r0 =
@ lines in the text (all of them), r1 = y after, r2, r3 = those left
@    r4 text   r5 y   r6 to draw   r7 characters   r8 the break
@    r10 characters a line   [sp] lines counted   [sp, #4] to skip
wrap_lines:
        push {r4-r8, r10, r11, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        movs r0, #0
        push {r0, r3}
        ldr r0, [r11, #D_FW]    @ r10 = characters in a line
        movw r10, #398
        udiv r10, r10, r0
dw_line:
        ldrb r0, [r4]
        cmp r0, #0
        beq dw_done
        movs r7, #0             @ Find the break: the last space within
        movs r8, #0             @ a line, r8 = its index
dw_scan:
        ldrb r0, [r4, r7]
        cmp r0, #0
        beq dw_all
        cmp r0, #' '
        it eq
        moveq r8, r7
        adds r7, #1
        cmp r7, r10
        blt dw_scan
        ldrb r0, [r4, r7]       @ (a full line that ends the text: whole)
        cmp r0, #0
        beq dw_all
        cmp r8, #0              @ No space: cut
        it eq
        moveq r8, r7
        b dw_draw
dw_all:
        mov r8, r7
dw_draw:
        ldr r0, [sp]            @ One more line
        adds r0, #1
        str r0, [sp]
        ldr r0, [sp, #4]        @ Skipped?
        cmp r0, #0
        itt ne
        subne r0, #1
        strne r0, [sp, #4]
        bne dw_next
        cmp r6, #0              @ Or no room: only counted
        beq dw_next
        movs r0, #2
        mov r1, r5
        mov r2, r4
        mov r3, r8
        bl draw_strn
        ldr r0, [r11, #U_UIH]
        add r5, r5, r0
        subs r6, #1
dw_next:
        add r4, r4, r8
        ldrb r0, [r4]           @ (skip the space)
        cmp r0, #' '
        it eq
        addeq r4, #1
        b dw_line
dw_done:
        pop {r0, r3}
        mov r1, r5
        mov r2, r6
        pop {r4-r8, r10, r11, pc}

@ cat_detail: r0 = entry, r1 = y: its syntax (in memory), then its
@ description and details (its block, read from EdARM.bin) in CAT_DET
@ lines, U_PVTOP of them scrolled off (kept in range)
@    r4 entry   r5 y   r6 lines to draw   r7 to skip   r8 a packed text
cat_detail:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        movs r7, #1             @ Count the lines: the syntax, then each
        mov r0, r4              @ paragraph of the block

        bl cat_more
        mov r8, r0
cdt_count:
        cmp r8, #0
        beq cdt_cwhy
        ldrb r0, [r8]
        cmp r0, #0
        beq cdt_clamp
        mov r0, r8
        addw r1, r11, #U_DEC2
        bl unpack
        mov r0, r8
        bl ct_next
        mov r8, r0
        addw r0, r11, #U_DEC2
        movs r1, #0
        movs r2, #0
        movs r3, #0
        bl wrap_lines
        add r7, r7, r0
        b cdt_count
cdt_cwhy:
        bl cat_why              @ (or the line saying why there are none)
        cmp r0, #0
        beq cdt_clamp
        movs r1, #0
        movs r2, #0
        movs r3, #0
        bl wrap_lines
        add r7, r7, r0
cdt_clamp:
        subs r7, #CAT_DET       @ PVTOP at most lines - CAT_DET
        it lt
        movlt r7, #0
        ldr r0, [r11, #U_PVTOP]
        cmp r0, r7
        it gt
        movgt r0, r7
        str r0, [r11, #U_PVTOP]
        mov r7, r0
        mov r0, r4              @ (the syntax in U_DEC1)
        bl cat_text
        movs r6, #CAT_DET
        cmp r7, #0              @ The syntax, unless scrolled off
        itt ne
        subne r7, #1
        bne cdt_desc
        movs r0, #2
        mov r1, r5
        addw r2, r11, #U_DEC1
        bl draw_str
        ldr r0, [r11, #U_UIH]
        add r5, r5, r0
        subs r6, #1
cdt_desc:
        mov r0, r4
        bl cat_more
        mov r8, r0
cdt_text:
        cmp r6, #0
        beq cdt_done
        cmp r8, #0
        beq cdt_why
        ldrb r0, [r8]
        cmp r0, #0
        beq cdt_done
        mov r0, r8
        addw r1, r11, #U_DEC2
        bl unpack
        mov r0, r8
        bl ct_next
        mov r8, r0
        addw r0, r11, #U_DEC2
        mov r1, r5
        mov r2, r6
        mov r3, r7
        bl wrap_lines
        mov r5, r1
        mov r6, r2
        mov r7, r3
        b cdt_text
cdt_why:
        bl cat_why
        cmp r0, #0
        beq cdt_done
        mov r1, r5
        mov r2, r6
        mov r3, r7
        bl wrap_lines
cdt_done:
        pop {r4-r8, pc}
        .ltorg
