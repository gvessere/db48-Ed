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
        ldr r3, [r11, #U_UIH]
        subs r3, #1
        movs r12, #1
        bl rect
        bl ui_font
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
        ldr r3, [r11, #U_UIH]
        subs r3, #1
        movs r12, #0
        bl rect
        addw r0, r11, #U_TMP    @ abc / 123 on the right
        bl mode_name
        addw r2, r11, #U_TMP
        ldr r0, [r11, #D_FW]    @ (4 characters from the right)
        lsl r0, r0, #2
        rsb r0, r0, #398
        movs r1, #1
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
@  The catalog: CAT_N entries in CAT_TAB, sorted by name in lower case
@ ----------------------------------------------------------------------------
@ cat_text: r0 = entry -> r0 = name, r1 = syntax, r2 = description
cat_text:
        push {r4, lr}
        ldr r12, [r11, #U_BASE]
        ldr r1, =CAT_TAB
        add r1, r1, r12
        ldrh r0, [r1, r0, lsl #2]
        ldr r1, =CAT_STR
        add r1, r1, r12
        add r0, r0, r1
        mov r4, r0
        bl ct_next
        mov r1, r0
        bl ct_next
        mov r2, r0
        mov r0, r4
        pop {r4, pc}
ct_next:                        @ r0 = text -> r0 = after its zero
        ldrb r3, [r0], #1
        cmp r3, #0
        bne ct_next
        bx lr

@ cat_kind: r0 = entry -> r0 = category (0 instruction, 1 directive,
@ 2 rpl API, 3 note)
cat_kind:
        ldr r12, [r11, #U_BASE]
        ldr r1, =CAT_TAB
        add r1, r1, r12
        add r1, r1, r0, lsl #2
        ldrb r0, [r1, #2]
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
        movs r5, #0
        movw r6, #CAT_N
cf_loop:
        cmp r5, r6
        bge cf_none
        add r7, r5, r6
        lsrs r7, r7, #1
        mov r0, r7
        bl cat_text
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
@ (add.w, adds, addeq, addseq, itte...), -1 if none
@    r4 buffer   r5 length of the base (before any dot)
lookup_mnem:
        push {r4-r6, lr}
        mov r4, r0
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

@ is_cond: r0 = two letters -> r0 = 1 if a condition code
is_cond:
        ldrb r1, [r0]
        ldrb r2, [r0, #1]
        orr r1, r1, r2, lsl #8
        ldr r12, [r11, #U_BASE]
        ldr r0, =CONDS
        add r0, r0, r12
ic_loop:
        ldrh r2, [r0], #2
        cmp r2, #0
        beq ic_no
        cmp r2, r1
        bne ic_loop
        movs r0, #1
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
        push {r4-r6, lr}
        sub sp, sp, #24
        mov r5, sp
        bl cursor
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

@ ============================================================================
@  Lists: catalog, labels, help
@ ============================================================================
@  The items are 8-byte entries at S_LIST in the scratch: for the catalog
@  its entry number, for the labels their position and line, for the
@  help the line's offset in HELP_TXT, for Open the offset of a variable's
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

cmd_help:
        push {r4, lr}
        movs r0, #0
        str r0, [r11, #U_LFN]
        str r0, [r11, #U_LFLT]
        movs r0, #2
        bl list_run
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  list_run: r0 = kind (0 catalog, 1 labels, 2 help, 3 open): show the
@  list and
@  act on the keys until ENTER or EXIT
@ ----------------------------------------------------------------------------
list_run:
        push {r4-r6, lr}
        str r0, [r11, #U_LKIND]
        movs r0, #0
        str r0, [r11, #U_LSEL]
        str r0, [r11, #U_LTOP]
        str r0, [r11, #U_SHIFT]
        ldr r5, [r11, #U_MODE]  @ (typing in the filter uses EDIT maps)
lr_build:
        bl list_items
lr_draw:
        bl list_draw
lr_key:
        bl wait_key_plain
        mov r4, r0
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
        movs r0, #0
        str r0, [r11, #U_SHIFT]
        cmp r4, #K_EXIT
        beq lr_done
        cmp r4, #K_ENTER
        beq lr_enter
        cmp r4, #K_UP
        beq lr_up
        cmp r4, #K_DOWN
        beq lr_down
        cmp r4, #K_BSP
        beq lr_bksp
        cmp r4, #K_F1           @ F1..F5 in the catalog: kinds
        blt lr_type
        cmp r4, #K_F1 + 4
        bgt lr_key
        ldr r0, [r11, #U_LKIND]
        cmp r0, #0
        bne lr_key
        sub r0, r4, #K_F1
        str r0, [r11, #U_LCAT]
        b lr_reset
lr_up:
        movs r1, #1             @ (a page with SHIFT)
        cmp r6, #0
        it ne
        movne r1, #10
        ldr r0, [r11, #U_LSEL]
        subs r0, r0, r1
        it lt
        movlt r0, #0
        str r0, [r11, #U_LSEL]
        b lr_draw
lr_down:
        movs r1, #1
        cmp r6, #0
        it ne
        movne r1, #10
        ldr r0, [r11, #U_LSEL]
        add r0, r0, r1
        ldr r1, [r11, #U_LN]
        cmp r0, r1
        it ge
        subge r0, r1, #1
        cmp r0, #0
        it lt
        movlt r0, #0
        str r0, [r11, #U_LSEL]
        b lr_draw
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
        ldr r0, [r11, #U_LKIND] @ Help: 8 and 2 scroll too
        cmp r0, #2
        bne lr_char
        cmp r4, #20
        beq lr_up
        cmp r4, #30
        beq lr_down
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
        str r5, [r11, #U_MODE]
        pop {r4-r6, pc}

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
        ldr r12, [r11, #U_BASE] @ The system's file selection screen, in
        ldr r0, =STR_OPENT      @ DATA, for .txt files
        add r0, r0, r12
        ldr r1, =STR_DATADIR
        add r1, r1, r12
        ldr r2, =STR_TXTEXT
        add r2, r2, r12
        addw r3, r11, #U_PROMPT
        rpl SelectFile
        cmp r0, #0
        beq lse_fdone
        movs r0, #0             @ (nothing chosen)
        strb r0, [r11, #U_PROMPT]
lse_fdone:
        bl flush_keys
        b lse_done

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
        movs r6, #0             @ Catalog: r6 = entry
li_cat:
        movw r0, #CAT_N
        cmp r6, r0
        bge li_end
        ldr r0, [r11, #U_LCAT]  @ Of the kind chosen (F2-F5)?
        cmp r0, #0
        beq li_catf
        mov r0, r6
        bl cat_kind
        ldr r1, [r11, #U_LCAT]
        subs r1, #1
        cmp r0, r1
        bne li_catn
li_catf:
        mov r0, r6
        bl cat_text
        bl prefix_ok
        cmp r0, #0
        beq li_catn
        str r6, [r4], #8
        adds r5, #1
li_catn:
        adds r6, #1
        b li_cat
li_help:
        ldr r6, [r11, #U_BASE]  @ Help: each line of HELP_TXT
        ldr r0, =HELP_TXT
        add r6, r6, r0
li_hline:
        ldrb r0, [r6]           @ Two empty lines end it
        cmp r0, #0
        bne li_hadd
        ldrb r0, [r6, #1]
        cmp r0, #0
        beq li_end
li_hadd:
        str r6, [r4], #8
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
        bl clear_screen
        bl ui_font
        movs r0, #0             @ Title bar
        movs r1, #0
        movw r2, #400
        ldr r3, [r11, #U_UIH]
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
ld_tdraw:
        movs r0, #2
        movs r1, #1
        addw r2, r11, #U_TMP
        bl draw_str
        addw r0, r11, #U_TMP    @ abc/123 on the right
        bl mode_name
        ldr r0, [r11, #D_FW]    @ (4 characters from the right)
        lsl r0, r0, #2
        rsb r0, r0, #398
        movs r1, #1
        addw r2, r11, #U_TMP
        bl draw_str
        movs r0, #0
        str r0, [r11, #D_INK]
@ How many rows: the catalog keeps CAT_DET lines for the description
        ldr r6, [r11, #U_UIH]   @ r6 = row height
        movs r7, #239
        subs r7, r7, r6
        ldr r0, [r11, #U_LKIND]
        cmp r0, #0
        bne ld_rows
        movs r0, #CAT_DET
        mul r0, r0, r6
        subs r7, r7, r0
        subs r7, #3
ld_rows:
        udiv r7, r7, r6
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
        adds r5, r6, #1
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
        ldr r0, [r11, #U_LKIND]
        cmp r0, #0
        bne ld_done
        ldr r0, [r11, #U_LN]
        cmp r0, #0
        beq ld_done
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
        bl cat_text
        mov r4, r2              @ syntax on the first line, then the
        mov r2, r1              @ description wrapped
        movs r0, #2
        mov r1, r8
        bl draw_str
        mov r0, r4
        add r1, r8, r6
        movs r2, #CAT_DET - 1
        bl draw_wrapped
ld_done:
        bl refresh
        add sp, sp, #4
        pop {r4-r8, r10, r11, pc}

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
        movs r0, #2
        mov r1, r5
        ldr r2, [r4]
        bl draw_str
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

@ draw_wrapped: r0 = text, r1 = y, r2 = most lines: the text in lines
@ of at most 65 characters, broken at spaces
@    r4 text   r5 y   r6 lines left   r7 characters in this line
draw_wrapped:
        push {r4-r8, r10, r11, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        ldr r0, [r11, #D_FW]    @ r10 = characters in a line
        movw r10, #398
        udiv r10, r10, r0
dw_line:
        cmp r6, #0
        beq dw_done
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
        cmp r8, #0              @ No space: cut
        it eq
        moveq r8, r7
        b dw_draw
dw_all:
        mov r8, r7
dw_draw:
        movs r0, #2
        mov r1, r5
        mov r2, r4
        mov r3, r8
        bl draw_strn
        add r4, r4, r8
        ldrb r0, [r4]           @ (skip the space)
        cmp r0, #' '
        it eq
        addeq r4, #1
        ldr r0, [r11, #U_UIH]
        add r5, r5, r0
        subs r6, #1
        b dw_line
dw_done:
        pop {r4-r8, r10, r11, pc}
        .ltorg
