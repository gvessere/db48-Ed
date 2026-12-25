@ ============================================================================
@  Commands: moving, typing, deleting, lines, options
@ ============================================================================
@  Each cmd_ routine is called by dispatch (see CMD_TAB in data.s) with
@  no arguments. They move the cursor with go (or move_gap) and change
@  the text with insert and delete.

@ go: r0 = position: move the cursor there, forget the column wanted
go:
        push {r4, lr}
        bl move_gap
        mvn r0, #0
        str r0, [r11, #U_GOAL]
        pop {r4, pc}

cmd_left:
        push {r4, lr}
        bl cursor
        cmp r0, #0
        beq cl_done
        subs r0, #1
        bl skip_cont
        bl go
cl_done:
        pop {r4, pc}

cmd_right:
        push {r4, lr}
        bl cursor
        bl char_end
        bl go
        pop {r4, pc}

@ char_end: r0 = pos -> r0 = position after the character there
char_end:
        push {r4-r6, lr}
        mov r4, r0
        bl text_len
        mov r5, r0
        cmp r4, r5
        bhs ce_done
        adds r4, #1
ce_loop:
        cmp r4, r5
        bhs ce_done
        mov r0, r4
        bl chr
        and r0, r0, #0xC0
        cmp r0, #0x80
        bne ce_done
        adds r4, #1
        b ce_loop
ce_done:
        mov r0, r4
        pop {r4-r6, pc}

@ goal: -> r0 = column wanted for up and down (set from the cursor)
goal:
        push {r4, lr}
        ldr r0, [r11, #U_GOAL]
        cmp r0, #0
        bge go_done
        bl cursor
        bl col_of
        str r0, [r11, #U_GOAL]
go_done:
        pop {r4, pc}

@ vmove: r0 = start of the line to go to: the goal column on it
vmove:
        push {r4, lr}
        mov r4, r0
        bl goal
        mov r1, r0
        mov r0, r4
        bl pos_at_col
        bl move_gap             @ (keeps the goal)
        pop {r4, pc}

cmd_up:
        push {r4, lr}
        ldr r0, [r11, #U_WRAP]
        cmp r0, #0
        bne cu_wrap
        bl cursor
        bl line_start
        cmp r0, #0
        beq cu_top
        bl cursor
        bl prev_line
        bl vmove
        pop {r4, pc}
cu_top:
        bl go                   @ First line: to its start
        pop {r4, pc}
cu_wrap:                        @ Wrapping: a row up, in this line or the
        bl cur_row              @ last row of the one before
        subs r4, r0, #1
        bge cuw_same
        bl cursor
        bl line_start
        cmp r0, #0
        beq cu_top
        bl prev_line
        mov r4, r0
        bl line_rows
        subs r1, r0, #1
        mov r0, r4
        bl wrap_go
        pop {r4, pc}
cuw_same:
        bl cursor
        bl line_start
        mov r1, r4
        bl wrap_go
        pop {r4, pc}

cmd_down:
        push {r4, lr}
        ldr r0, [r11, #U_WRAP]
        cmp r0, #0
        bne cdn_wrap
        bl cursor
        bl next_line
        cmp r1, #0
        beq cdn_end
        bl vmove
        pop {r4, pc}
cdn_end:
        bl go                   @ Last line: to its end
        pop {r4, pc}
cdn_wrap:                       @ Wrapping: a row down, in this line or
        bl cur_row              @ the first row of the next
        mov r4, r0
        bl cursor
        bl line_rows
        subs r0, #1
        cmp r4, r0
        bhs cdw_next
        bl cursor
        bl line_start
        adds r1, r4, #1
        bl wrap_go
        pop {r4, pc}
cdw_next:
        bl cursor
        bl next_line
        cmp r1, #0
        beq cdn_end
        movs r1, #0
        bl wrap_go
        pop {r4, pc}

@ wrap_go: r0 = line start, r1 = row of it: the cursor on that row at
@ the column wanted, within a row (keeps it)
wrap_go:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        bl goal
        ldr r1, [r11, #L_CCH]
        udiv r2, r0, r1
        mls r0, r2, r1, r0      @ goal % L_CCH
        mla r1, r5, r1, r0
        mov r0, r4
        bl pos_at_col
        bl move_gap             @ (keeps the goal)
        pop {r4-r6, pc}

@ page: -> r0 = lines in a page (all the lines on the screen, less one)
page:
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_NCOL]
        mul r0, r0, r1
        subs r0, #1
        cmp r0, #1
        it lt
        movlt r0, #1
        bx lr

cmd_pgup:
        push {r4, lr}
        bl page
        mov r4, r0
        ldr r0, [r11, #U_TOP]   @ The view moves as much as the cursor
        mov r1, r4
        bl up_lines
        str r0, [r11, #U_TOP]
        bl cursor
        mov r1, r4
        bl up_lines
        bl vmove
        pop {r4, pc}

cmd_pgdn:
        push {r4, lr}
        bl page
        mov r4, r0
        bl cursor
        mov r1, r4
        bl down_lines
        mov r4, r1              @ (as far as the cursor could go)
        bl vmove
        ldr r0, [r11, #U_TOP]
        mov r1, r4
        bl down_lines
        str r0, [r11, #U_TOP]
        pop {r4, pc}

@ cmd_home: to the first character that is not a space, or if already
@ there, to the start of the line
cmd_home:
        push {r4-r6, lr}
        bl cursor
        mov r5, r0
        bl line_start
        mov r4, r0
        bl skip_blank
        cmp r0, r5
        it eq
        moveq r0, r4
        bl go
        pop {r4-r6, pc}

@ skip_blank: r0 = pos -> r0 = first position from there that is not a
@ space or tab
skip_blank:
        push {r4, lr}
        mov r4, r0
sb_loop:
        mov r0, r4
        bl chr
        cmp r0, #' '
        beq sb_next
        cmp r0, #9
        bne sb_done
sb_next:
        adds r4, #1
        b sb_loop
sb_done:
        mov r0, r4
        pop {r4, pc}

cmd_end:
        push {r4, lr}
        bl cursor
        bl line_end
        bl go
        pop {r4, pc}

cmd_top:
        push {r4, lr}
        bl hist_push
        movs r0, #0
        bl go
        pop {r4, pc}

cmd_bottom:
        push {r4, lr}
        bl hist_push
        bl text_len
        bl go
        pop {r4, pc}

@ cmd_wleft: back to the start of the name before the cursor
cmd_wleft:
        push {r4-r6, lr}
        bl cursor
        mov r4, r0
wl_skip:                        @ Over what is not a name
        cmp r4, #0
        beq wl_done
        subs r0, r4, #1
        bl chr
        bl is_word
        cmp r0, #0
        bne wl_word
        subs r4, #1
        b wl_skip
wl_word:
        cmp r4, #0
        beq wl_done
        subs r0, r4, #1
        bl chr
        bl is_word
        cmp r0, #0
        beq wl_done
        subs r4, #1
        b wl_word
wl_done:
        mov r0, r4
        bl go
        pop {r4-r6, pc}

@ cmd_wright: on to the start of the next name (stops at a line end)
cmd_wright:
        push {r4-r6, lr}
        bl cursor
        mov r4, r0
        bl text_len
        mov r5, r0
wr_word:
        cmp r4, r5
        bhs wr_done
        mov r0, r4
        bl chr
        bl is_word
        cmp r0, #0
        beq wr_skip
        adds r4, #1
        b wr_word
wr_skip:
        cmp r4, r5
        bhs wr_done
        mov r0, r4
        bl chr
        cmp r0, #10
        beq wr_nl
        bl is_word
        cmp r0, #0
        bne wr_done
        adds r4, #1
        b wr_skip
wr_nl:
        bl cursor               @ At a line end: on to the next line
        cmp r4, r0
        bne wr_done
        adds r4, #1
wr_done:
        mov r0, r4
        bl go
        pop {r4-r6, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Typing and deleting
@ ----------------------------------------------------------------------------
@ type_char: r0 = character: insert it at the cursor. As in DB48X, an
@ opening ( [ { or " types its pair with the cursor in between, and a
@ closing one (or ") typed just before the same character steps over it.
type_char:
        push {r4-r6, lr}
        sub sp, sp, #8
        mov r4, r0
        strb r0, [sp]
        bl cursor
        mov r5, r0
        ldr r0, [r11, #U_PAIR]  @ Pairing off (Settings): just the one
        cmp r0, #0
        beq tc_one
        cmp r4, #41             @ )
        beq tc_close
        cmp r4, #93             @ ]
        beq tc_close
        cmp r4, #125            @ }
        beq tc_close
        cmp r4, #34             @ "
        bne tc_open
tc_close:
        mov r0, r5              @ Same character next: step over it
        bl chr
        cmp r0, r4
        bne tc_open
        bl cmd_right
        b tc_done
tc_open:
        movs r6, #1             @ r6 = bytes to insert
        movs r1, #41
        cmp r4, #40             @ ( )
        beq tc_pair
        movs r1, #93
        cmp r4, #91             @ [ ]
        beq tc_pair
        movs r1, #125
        cmp r4, #123            @ { }
        beq tc_pair
        movs r1, #34
        cmp r4, #34             @ " "
        bne tc_ins
        b tc_pair
tc_one:
        movs r6, #1
        b tc_ins
tc_pair:
        strb r1, [sp, #1]
        movs r6, #2
tc_ins:
        mov r0, r5
        mov r1, sp
        mov r2, r6
        bl insert
        cmp r0, #0              @ No room: nothing typed
        beq tc_done
        cmp r6, #2              @ A pair: cursor between the two
        bne tc_done
        adds r0, r5, #1
        bl go
tc_done:
        add sp, sp, #8
        pop {r4-r6, pc}

@ type_bytes: r0 = bytes, r1 = count: insert them at the cursor
type_bytes:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        bl cursor
        mov r1, r4
        mov r2, r5
        bl insert
        pop {r4-r6, pc}

cmd_laquo:
        movw r0, #0xABC2        @ « in UTF-8: C2 AB
        b type_two
cmd_raquo:
        movw r0, #0xBBC2        @ »: C2 BB
type_two:
        push {r4, lr}
        sub sp, sp, #8
        strh r0, [sp]
        mov r0, sp
        movs r1, #2
        bl type_bytes
        add sp, sp, #8
        pop {r4, pc}

@ cmd_bksp: delete the character before the cursor. In the indentation
@ of a line (only spaces before the cursor), back to the previous
@ multiple of 8.
cmd_bksp:
        push {lr}             @ A selection: delete it
        bl sel_get
        pop {lr}
        bne cmd_delsel
        push {r4-r6, lr}
        bl cursor
        mov r4, r0
        cmp r4, #0
        beq bk_done
        bl line_start
        mov r5, r0
        mov r6, r5              @ Only spaces from the start?
bk_sp:
        cmp r6, r4
        bhs bk_indent
        mov r0, r6
        bl chr
        cmp r0, #' '
        bne bk_char
        adds r6, #1
        b bk_sp
bk_indent:
        subs r0, r4, r5         @ Column (all spaces): back to (col-1) & ~7
        cmp r0, #0
        beq bk_char
        subs r1, r0, #1
        bic r1, r1, #7
        subs r1, r0, r1         @ spaces to delete
        sub r0, r4, r1
        bl delete
        b bk_done
bk_char:
        subs r0, r4, #1
        bl skip_cont
        sub r1, r4, r0
        bl delete
bk_done:
        pop {r4-r6, pc}

cmd_del:
        push {lr}             @ A selection: delete it
        bl sel_get
        pop {lr}
        bne cmd_delsel
        push {r4, lr}
        bl cursor
        mov r4, r0
        bl char_end
        sub r1, r0, r4
        mov r0, r4
        bl delete
        pop {r4, pc}

@ cmd_newline: a new line, indented like this one. After a label alone
@ on its line (no indentation), the next line is indented by 8.
@    r4 cursor   r5 line start   r6 end of the indentation
cmd_newline:
        push {r4-r8, lr}
        sub sp, sp, #44
        bl cursor
        mov r4, r0
        bl line_start
        mov r5, r0
        bl skip_blank
        cmp r0, r4              @ (not beyond the cursor)
        it hi
        movhi r0, r4
        mov r6, r0
        movs r0, #10
        strb r0, [sp]
        mov r0, sp              @ The indentation, at most 40 bytes
        adds r0, #1
        mov r1, r5
        sub r2, r6, r5
        cmp r2, #40
        it gt
        movgt r2, #40
        ldr r0, [r11, #U_INDENT] @ Indenting off (Settings): none
        cmp r0, #0
        it eq
        moveq r2, #0
        add r7, r2, #1          @ r7 = bytes to insert
        add r2, r2, r5
        mov r0, sp
        adds r0, #1
        bl copy_text
        ldr r0, [r11, #U_INDENT]
        cmp r0, #0
        beq nl_ins
        cmp r6, r5              @ Not indented: a label alone?
        bne nl_ins
        mov r0, r5
        bl is_label_line
        cmp r0, #0
        beq nl_ins
        mov r0, sp
        movs r1, #' '
        movs r2, #8
nl_sp:
        strb r1, [r0, r2]
        subs r2, #1
        bne nl_sp
        movs r7, #9
nl_ins:
        mov r0, r4
        mov r1, sp
        mov r2, r7
        bl insert
        add sp, sp, #44
        pop {r4-r8, pc}

@ is_label_line: r0 = line start -> r0 = 1 if the line is a name and a
@ colon, maybe followed by spaces or a comment
is_label_line:
        push {r4, lr}
        mov r4, r0
        bl chr
        bl is_word
        cmp r0, #0
        beq il_no
il_word:
        mov r0, r4
        bl chr
        bl is_word
        cmp r0, #0
        beq il_colon
        adds r4, #1
        b il_word
il_colon:
        mov r0, r4
        bl chr
        cmp r0, #':'
        bne il_no
        adds r0, r4, #1
        bl skip_blank
        bl chr
        cmp r0, #10
        beq il_yes
        cmp r0, #0
        beq il_yes
        cmp r0, #0x40
        beq il_yes
il_no:
        movs r0, #0
        pop {r4, pc}
il_yes:
        movs r0, #1
        pop {r4, pc}

@ cmd_tab: spaces to the next multiple of 8
cmd_tab:
        push {r4, lr}
        sub sp, sp, #8
        bl cursor
        bl col_of
        and r0, r0, #7
        rsb r4, r0, #8
        mov r0, sp
        movs r1, #' '
        mov r2, r4
tb_fill:
        subs r2, #1
        strb r1, [r0, r2]
        bne tb_fill
        mov r0, sp
        mov r1, r4
        bl type_bytes
        add sp, sp, #8
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  Whole lines: cut, copy, paste, duplicate, comment
@ ----------------------------------------------------------------------------
@ this_line: -> r0 = start, r1 = end of the cursor's line (after its
@ newline if it has one)
this_line:
        push {r4, lr}
        bl cursor
        bl line_start
        mov r4, r0
        bl next_line
        mov r1, r0
        mov r0, r4
        pop {r4, pc}

@ clip_add: r0 = from, r1 = to: copy the text to the clipboard, after
@ what is there if the last command was the same as this one
@ -> r0 = 1 done, 0 too big
clip_add:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        ldr r0, [r11, #U_LASTCMD]
        ldr r1, [r11, #U_THISCMD]
        cmp r0, r1
        beq ca_keep
        movs r0, #0
        str r0, [r11, #U_CLEN]
ca_keep:
        ldr r6, [r11, #U_CLEN]
        sub r0, r5, r4
        add r0, r0, r6
        cmp r0, #CLIPSZ
        bhi ca_big
        str r0, [r11, #U_CLEN]
        ldr r0, [r11, #U_SCR]
        movw r12, #S_CLIP
        add r0, r0, r12
        add r0, r0, r6
        mov r1, r4
        mov r2, r5
        bl copy_text
        movs r0, #1
        pop {r4-r6, pc}
ca_big:
        ldr r0, =STR_CLIPBIG
        bl set_msg
        movs r0, #0
        pop {r4-r6, pc}

cmd_cutline:
        push {r4-r6, lr}
        bl sel_get              @ A selection: it, else the line
        beq cut_line
        mov r4, r0
        mov r5, r1
        bl clip_sel
        cmp r0, #0
        beq cut_done
        b cut_del
cut_line:
        bl this_line
        mov r4, r0
        mov r5, r1
        bl clip_add
        cmp r0, #0
        beq cut_done
        movs r0, #1
        str r0, [r11, #U_CLINE]
cut_del:
        mov r0, r4
        sub r1, r5, r4
        bl delete
        mov r0, r4
        bl go
cut_done:
        pop {r4-r6, pc}

@ cmd_copyline: copy the line and go to the next one (so that copying
@ again adds the next line)
cmd_copyline:
        push {r4-r6, lr}
        bl sel_get              @ A selection: it, else the line
        beq cpy_line
        bl clip_sel
        cmp r0, #0
        beq cpy_done
        movs r0, #0
        str r0, [r11, #U_MARK]
        ldr r0, =STR_COPIED
        bl set_msg
        pop {r4-r6, pc}
cpy_line:
        bl this_line
        mov r4, r0
        mov r5, r1
        bl clip_add
        cmp r0, #0
        beq cpy_done
        movs r0, #1
        str r0, [r11, #U_CLINE]
        bl cursor
        bl next_line
        bl vmove
        ldr r0, =STR_COPIED
        bl set_msg
cpy_done:
        pop {r4-r6, pc}

@ cmd_paste: the clipboard at the start of the cursor's line
cmd_paste:
        push {r4, lr}
        ldr r4, [r11, #U_CLEN]
        cmp r4, #0
        beq ps_done
        bl sel_get              @ Over a selection: in its place (one
        beq ps_nosel            @ undo)
        bl grp_begin
        bl cmd_delsel
        bl cursor
        ldr r1, [r11, #U_SCR]
        movw r12, #S_CLIP
        add r1, r1, r12
        mov r2, r4
        bl insert
        bl grp_end
        pop {r4, pc}
ps_nosel:
        bl cursor               @ Lines: at the start of the cursor's
        ldr r1, [r11, #U_CLINE] @ line; else at the cursor
        cmp r1, #0
        it ne
        blne line_start
        ldr r1, [r11, #U_SCR]
        movw r12, #S_CLIP
        add r1, r1, r12
        mov r2, r4
        bl insert
ps_done:
        pop {r4, pc}

cmd_dupline:
        push {r4-r6, lr}
        bl this_line
        mov r4, r0
        mov r5, r1
        bl text_len             @ The last line has no newline: add one
        cmp r5, r0
        blo dup_ok
        mov r0, r5
        bl chr                  @ (unless the line ends with one)
        subs r0, r5, #1
        bl chr
        cmp r0, #10
        beq dup_ok
        sub sp, sp, #8
        movs r0, #10
        strb r0, [sp]
        mov r0, r5
        mov r1, sp
        movs r2, #1
        bl insert
        add sp, sp, #8
        adds r5, #1
dup_ok:
        sub r6, r5, r4          @ Copy the line to the clipboard area's
        cmp r6, #CLIPSZ         @ end? No: through the list area, which
        bhi dup_done            @ is free while no list is shown
        ldr r0, [r11, #U_SCR]
        movw r12, #S_LIST
        add r0, r0, r12
        mov r1, r4
        mov r2, r5
        bl copy_text
        bl cursor               @ (the cursor goes to the same place
        sub r4, r0, r4          @ on the copy)
        mov r0, r5
        ldr r1, [r11, #U_SCR]
        movw r12, #S_LIST
        add r1, r1, r12
        mov r2, r6
        bl insert
        add r0, r5, r4
        bl go
dup_done:
        pop {r4-r6, pc}

@ cmd_comment: "@ " in front of the line (after its indentation), or
@ take it away if it is there
@ (the line's comment mark: "@" in assembly and RPL, "//" in C and Rust)
cmd_comment:
        push {r4-r6, lr}
        movs r5, #0x40          @ r5 = the mark's character (@, or /), r6
                                @ its length
        movs r6, #1
        ldr r0, [r11, #U_LANG]  @ (C and Rust: //)
        subs r0, #2
        cmp r0, #1
        itt ls
        movls r5, #0x2F
        movls r6, #2
        bl cursor
        bl line_start
        bl skip_blank
        mov r4, r0
        bl chr
        cmp r0, r5
        bne cm_add
        cmp r6, #1
        beq cm_del
        adds r0, r4, #1
        bl chr
        cmp r0, r5
        bne cm_add
cm_del:
        adds r0, r4, r6         @ Remove the mark and one space after it
        bl chr
        mov r1, r6
        cmp r0, #' '
        it eq
        addeq r1, #1
        mov r0, r4
        bl delete
        pop {r4-r6, pc}
cm_add:
        sub sp, sp, #8
        strb r5, [sp]           @ The mark and a space
        strb r5, [sp, #1]
        movs r0, #' '
        strb r0, [sp, r6]
        mov r0, r4
        mov r1, sp
        adds r2, r6, #1
        bl insert
        add sp, sp, #8
        pop {r4-r6, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Modes and options
@ ----------------------------------------------------------------------------
cmd_navmode:
        movs r0, #0
        str r0, [r11, #U_MODE]
        bx lr
cmd_editmode:
        movs r0, #1
        str r0, [r11, #U_MODE]
        bx lr
cmd_togglemode:
        ldr r0, [r11, #U_MODE]
        eor r0, r0, #1
        str r0, [r11, #U_MODE]
        bx lr
@ cmd_nummode (+): numbers, or back to lower case letters (held in EDIT:
@ capitals, as SHIFT held; see dispatch)
cmd_nummode:
        ldr r0, [r11, #U_NUM]
        ldr r1, [r11, #U_CAPS]
        orr r2, r0, r1, lsl #1
        str r2, [r11, #U_PNUM]
        cmp r0, #0
        ite eq
        moveq r0, #1
        movne r0, #0
        movs r1, #0
        str r0, [r11, #U_NUM]
        it eq                   @ (numbers -> lower case: CAPS off)
        streq r1, [r11, #U_CAPS]
        bx lr
cmd_caps:
        ldr r0, [r11, #U_CAPS]
        eor r0, r0, #1
        str r0, [r11, #U_CAPS]
        bx lr

@ cmd_fontup: each of Ed's fonts, then it bold (heavier); then DB48x's
@ (not bold); then Ed's first again. Without EdData.bin, DB48x's only.
@ cmd_fontup: the next font in size (BYSIZE), each of Ed's normal then
@ bold; Ed's only with EdData.bin
cmd_fontup:
        ldr r1, [r11, #U_FONT]
        cmp r1, #NEDF
        bhs fu_next
        ldr r0, [r11, #U_DATA]
        cmp r0, #0
        beq fu_next
        ldr r0, [r11, #U_HEAVY]
        eors r0, r0, #1
        str r0, [r11, #U_HEAVY]
        it ne
        bxne lr                 @ Now bold: same size
fu_next:
        movs r0, #0
        str r0, [r11, #U_HEAVY]
        ldr r2, =BYSIZE
        ldr r0, [r11, #U_BASE]
        add r2, r2, r0
        movs r3, #0             @ r3 = its place (none: the first)
fu_find:
        ldrb r0, [r2, r3]
        cmp r0, r1
        beq fu_step
        adds r3, #1
        cmp r3, #NFONTS
        blt fu_find
        mov r3, #-1
fu_step:
        adds r3, #1
        cmp r3, #NFONTS
        it ge
        movge r3, #0
        ldrb r1, [r2, r3]
        cmp r1, #NEDF
        bhs fu_set
        ldr r0, [r11, #U_DATA]
        cmp r0, #0
        beq fu_step
fu_set:
        str r1, [r11, #U_FONT]
        bx lr

@ cmd_menus: 1 -> 3 -> 0 -> 1 rows
cmd_menus:
        ldr r0, [r11, #U_MENUS]
        cmp r0, #1
        beq mu_3
        cmp r0, #3
        ite eq
        moveq r0, #0
        movne r0, #1
        str r0, [r11, #U_MENUS]
        bx lr
mu_3:
        movs r0, #3
        str r0, [r11, #U_MENUS]
        bx lr

cmd_cols:
        push {r4, lr}
        ldr r0, [r11, #U_COLW]
        adds r0, #1
        cmp r0, #NCOLWS
        it ge
        movge r0, #0
        str r0, [r11, #U_COLW]
        mov r4, r0              @ Say which
        addw r0, r11, #U_MSGBUF
        ldr r1, =STR_COLW
        bl sb_lbl
        ldr r2, [r11, #U_BASE]
        ldr r1, =COLWS
        add r1, r1, r2
        ldrb r1, [r1, r4]
        cmp r1, #0
        beq co_full
        bl sb_num
        ldr r1, =STR_CHARS
        bl sb_lbl
        b co_msg
co_full:
        ldr r1, =STR_FULLW
        bl sb_lbl
co_msg:
        movs r0, #1
        str r0, [r11, #U_MSG]
        pop {r4, pc}

@ cmd_uifont: size of the menus and bars: large (as DB48x) <-> medium
cmd_uifont:
        push {r4, lr}
        ldr r0, [r11, #U_UISZ]
        eor r0, r0, #1
        str r0, [r11, #U_UISZ]
        bl ui_metrics
        pop {r4, pc}

@ cmd_heavy: glyphs of every size one pixel wider, or back
cmd_heavy:
        ldr r0, [r11, #U_HEAVY]
        eor r0, r0, #1
        str r0, [r11, #U_HEAVY]
        bx lr

cmd_linenum:
        ldr r0, [r11, #U_LNUM]
        eor r0, r0, #1
        str r0, [r11, #U_LNUM]
        bx lr
cmd_helpline:
        ldr r0, [r11, #U_HELPL]
        eor r0, r0, #1
        str r0, [r11, #U_HELPL]
        bx lr
cmd_autobuild:
        push {r4, lr}
        ldr r0, [r11, #U_AUTOB]
        eor r0, r0, #1
        str r0, [r11, #U_AUTOB]
        cmp r0, #0
        ite eq
        ldreq r0, =STR_ABOFF
        ldrne r0, =STR_ABON
        bl set_msg
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  History: where we were before each jump (go to label, find, go to
@  line...), for Back and Forward, like a web browser. U_HN positions in
@  U_HIST, U_HPOS = where Back goes from (U_HN when not inside it).
@ ----------------------------------------------------------------------------
hist_push:                      @ Note the cursor before a jump
        push {r4, lr}
        ldr r0, [r11, #U_HPOS]  @ Forget the positions after this one
        str r0, [r11, #U_HN]
        cmp r0, #HISTN          @ Full: drop the oldest
        blt hp_add
        addw r0, r11, #U_HIST
        adds r1, r0, #4
        movs r2, #(HISTN - 1) * 4
        bl memcopy
        movs r0, #HISTN - 1
hp_add:
        mov r4, r0
        bl cursor
        addw r1, r11, #U_HIST
        str r0, [r1, r4, lsl #2]
        adds r4, #1
        str r4, [r11, #U_HN]
        str r4, [r11, #U_HPOS]
        pop {r4, pc}

cmd_back:
        push {r4, lr}
        ldr r4, [r11, #U_HPOS]
        cmp r4, #0
        beq hb_none
        ldr r0, [r11, #U_HN]    @ Leaving the newest: note where we are
        cmp r4, r0              @ so that Forward comes back here
        bne hb_go
        bl hist_push
        ldr r4, [r11, #U_HPOS]
        subs r4, #1
hb_go:
        subs r4, #1
        str r4, [r11, #U_HPOS]
        addw r1, r11, #U_HIST
        ldr r0, [r1, r4, lsl #2]
        bl go
        pop {r4, pc}
hb_none:
        ldr r0, =STR_NOBACK
        bl set_msg
        pop {r4, pc}

cmd_fwd:
        push {r4, lr}
        ldr r4, [r11, #U_HPOS]
        adds r4, #1
        ldr r0, [r11, #U_HN]
        cmp r4, r0
        bge hf_none
        str r4, [r11, #U_HPOS]
        addw r1, r11, #U_HIST
        ldr r0, [r1, r4, lsl #2]
        bl go
        pop {r4, pc}
hf_none:
        ldr r0, =STR_NOFWD
        bl set_msg
        pop {r4, pc}

@ jump: r0 = position: note the cursor in the history, go there
jump:
        push {r4, lr}
        mov r4, r0
        bl hist_push
        mov r0, r4
        bl go
        pop {r4, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Go to the definition of the name under the cursor
@  A definition is a line starting with the name and a colon (maybe
@  indented), ".equ name," or ".set name,", or "name =". If there is
@  none and the name is an instruction, the catalog opens on it.
@    r4 name start   r5 name length   r6 line   r7 text length
@ ----------------------------------------------------------------------------
cmd_gotodef:
        push {r4-r8, lr}
        bl cursor
        bl word_at
        mov r4, r0
        subs r5, r1, r0
        beq gd_none
        cmp r5, #31             @ Copy it (for the catalog and messages)
        it gt
        movgt r5, #31
        addw r0, r11, #U_PROMPT
        mov r1, r4
        add r2, r4, r5
        bl copy_text
        addw r0, r11, #U_PROMPT
        movs r1, #0
        strb r1, [r0, r5]
        bl text_len
        mov r7, r0
        movs r6, #0
gd_line:
        mov r0, r6
        bl skip_blank
        mov r8, r0
        bl match_name           @ name here?
        cmp r0, #0
        beq gd_equ
        add r0, r8, r5          @ followed by : or =
        bl skip_blank
        bl chr
        cmp r0, #':'
        beq gd_found
        cmp r0, #'='
        beq gd_found
gd_equ:
        mov r0, r8              @ .equ / .set name
        bl chr
        cmp r0, #'.'
        bne gd_next
        adds r0, r8, #1
        bl chr
        orr r0, r0, #0x20
        cmp r0, #'e'
        beq gd_e
        cmp r0, #'s'
        bne gd_next
gd_e:
        adds r0, r8, #4         @ (".equ" and ".set" are 4 long)
        bl chr
        cmp r0, #' '
        beq gd_e2
        cmp r0, #9
        bne gd_next
gd_e2:
        adds r0, r8, #4
        bl skip_blank
        mov r8, r0
        bl match_name
        cmp r0, #0
        beq gd_next
        add r0, r8, r5
        bl chr
        bl is_word
        cmp r0, #0
        beq gd_found
gd_next:
        mov r0, r6
        bl next_line
        mov r6, r0
        cmp r1, #0
        bne gd_line
        bl lookup_prompt        @ Not defined: an instruction?
        cmp r0, #0
        blt gd_notfound
        movs r0, #0             @ Open the catalog on it
        bl list_catalog_on
        pop {r4-r8, pc}
gd_found:
        mov r0, r8
        bl jump
        pop {r4-r8, pc}
gd_notfound:
        addw r0, r11, #U_MSGBUF
        ldr r1, =STR_NODEF
        bl sb_lbl
        addw r1, r11, #U_PROMPT
        bl sb_str
        movs r0, #1
        str r0, [r11, #U_MSG]
gd_none:
        pop {r4-r8, pc}

@ match_name: r0 = pos, r4 = name start, r5 = length -> r0 = 1 if the
@ text at pos is that name, not followed by more of a name
match_name:
        push {r4-r8, lr}
        mov r6, r0
        movs r7, #0
mn_loop:
        cmp r7, r5
        bge mn_end
        add r0, r6, r7
        bl chr
        mov r1, r0
        add r0, r4, r7
        push {r1}
        bl chr
        pop {r1}
        cmp r0, r1
        bne mn_no
        adds r7, #1
        b mn_loop
mn_end:
        add r0, r6, r5
        bl chr
        bl is_word
        eor r0, r0, #1
        pop {r4-r8, pc}
mn_no:
        movs r0, #0
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  Find, and find and replace
@ ----------------------------------------------------------------------------
cmd_find:
        push {r4, lr}
        bl ask_find
        cmp r0, #0
        beq fd_done
        bl find_next
fd_done:
        pop {r4, pc}

@ ask_find: prompt for the text to find (the last one to start with;
@ ENTER alone takes the name at the cursor) -> r0 = 1 if given, in
@ U_FIND / U_FINDN
ask_find:
        push {r4, lr}
        addw r0, r11, #U_PROMPT
        addw r1, r11, #U_FIND
        bl sb_str
        ldr r0, =STR_FINDP
        movs r1, #0
        bl prompt
        cmp r0, #0
        beq af_done
        ldr r0, [r11, #U_PROMPTN]
        cmp r0, #0
        bne af_set
        bl cursor               @ Nothing typed: the name at the cursor
        bl word_at
        subs r2, r1, r0
        beq af_none
        cmp r2, #31
        it gt
        movgt r2, #31
        mov r1, r0
        add r2, r1, r2
        addw r0, r11, #U_PROMPT
        push {r1, r2}
        bl copy_text
        pop {r1, r2}
        sub r0, r2, r1
        str r0, [r11, #U_PROMPTN]
        addw r1, r11, #U_PROMPT
        movs r2, #0
        strb r2, [r1, r0]
af_set:
        movs r0, #0             @ Typed: found inside names too
        str r0, [r11, #U_FINDW]
        ldr r0, [r11, #U_PROMPTN]
        cmp r0, #31
        it gt
        movgt r0, #31
        str r0, [r11, #U_FINDN]
        addw r1, r11, #U_PROMPT
        movs r2, #0
        strb r2, [r1, r0]
        addw r0, r11, #U_FIND
        bl sb_str
        movs r0, #1
af_done:
        pop {r4, pc}
af_none:
        movs r0, #0
        pop {r4, pc}

@ cmd_findnext: Next. With the text to find at the cursor (just found),
@ the next place it is; otherwise the next use of the name at the cursor
cmd_findnext:
        push {r4, lr}
        ldr r0, [r11, #U_FINDN]
        cmp r0, #0
        beq fnx_name
        bl cursor
        mov r4, r0
        bl search_from
        cmp r0, r4
        beq fnx_next
fnx_name:
        bl cursor
        bl word_at
        cmp r0, r1
        beq fnx_next            @ No name here: the text to find, if any
        pop {r4, lr}
        b cmd_findword
fnx_next:
        pop {r4, lr}
        b find_next

@ cmd_findword: the next place the name at the cursor is used, as a
@ whole name; it becomes the text to find, so find next goes on with it
cmd_findword:
        push {r4, lr}
        bl cursor
        bl word_at
        subs r2, r1, r0
        beq fw_done
        cmp r2, #31
        it gt
        movgt r2, #31
        str r2, [r11, #U_FINDN]
        mov r1, r0
        add r2, r1, r2
        addw r0, r11, #U_FIND
        push {r1, r2}
        bl copy_text
        pop {r1, r2}
        sub r0, r2, r1
        addw r1, r11, #U_FIND
        movs r2, #0
        strb r2, [r1, r0]
        movs r0, #1
        str r0, [r11, #U_FINDW]
        bl find_next
fw_done:
        pop {r4, pc}

@ find_next: the next U_FIND after the cursor, from the top after the
@ end, ignoring case. It is shown inverted until the next key.
find_next:
        push {r4, lr}
        ldr r0, [r11, #U_FINDN]
        cmp r0, #0
        beq fn_done
        bl cursor
        adds r0, #1
        bl search_from
        cmp r0, #0
        bge fn_found
        movs r0, #0             @ From the top
        bl search_from
        cmp r0, #0
        blt fn_none
fn_found:
        bl jump
        ldr r0, [r11, #U_FINDN]
        str r0, [r11, #U_HILEN]
        b fn_done
fn_none:
        addw r0, r11, #U_MSGBUF
        ldr r1, =STR_NOTFOUND
        bl sb_lbl
        addw r1, r11, #U_FIND
        bl sb_str
        movs r0, #1
        str r0, [r11, #U_MSG]
fn_done:
        pop {r4, pc}

@ search_from: r0 = position -> r0 = position of U_FIND from there on
@ (ignoring case), -1 if none up to the end
@    r4 position   r5 last position it can start at   r7 length
search_from:
        push {r4-r8, lr}
        mov r4, r0
        ldr r7, [r11, #U_FINDN]
        bl text_len
        sub r5, r0, r7
sf_try:
        cmp r4, r5
        bgt sf_none
        movs r8, #0
sf_cmp:
        cmp r8, r7
        bge sf_found
        add r0, r4, r8
        bl chr
        bl lower
        mov r6, r0
        addw r0, r11, #U_FIND
        ldrb r0, [r0, r8]
        bl lower
        cmp r0, r6
        bne sf_next
        adds r8, #1
        b sf_cmp
sf_next:
        adds r4, #1
        b sf_try
sf_found:
        ldr r0, [r11, #U_FINDW] @ Whole names only: no name character
        cmp r0, #0              @ just before or just after
        beq sf_ok
        cmp r4, #0
        beq sf_after
        subs r0, r4, #1
        bl chr
        bl is_word
        cmp r0, #0
        bne sf_next
sf_after:
        add r0, r4, r7
        bl chr
        cmp r0, #0
        beq sf_ok
        bl is_word
        cmp r0, #0
        bne sf_next
sf_ok:
        mov r0, r4
        pop {r4-r8, pc}
sf_none:
        mvn r0, #0
        pop {r4-r8, pc}

@ cmd_replace: find and replace, from the cursor to the end. Each
@ match is shown and asked: ENTER replace, <- skip it, + replace all
@ the rest, EXIT stop.
@    r4 where to look from   r5 replacement length   r6 replaced
@    r7 1 to replace all
cmd_replace:
        push {r4-r8, lr}
        bl ask_find
        cmp r0, #0
        beq rp_out
        addw r0, r11, #U_PROMPT @ The replacement (the last one first)
        addw r1, r11, #U_REPL
        bl sb_str
        ldr r0, =STR_REPLP
        movs r1, #0
        bl prompt
        cmp r0, #0
        beq rp_out
        ldr r5, [r11, #U_PROMPTN]
        cmp r5, #31
        it gt
        movgt r5, #31
        addw r1, r11, #U_PROMPT
        movs r0, #0
        strb r0, [r1, r5]
        addw r0, r11, #U_REPL
        bl sb_str
        movs r6, #0
        movs r7, #0
        bl cursor
        mov r4, r0
rp_next:
        mov r0, r4
        bl search_from
        cmp r0, #0
        blt rp_done
        mov r8, r0
        bl jump
        cmp r7, #0
        bne rp_do
        ldr r0, [r11, #U_FINDN] @ Show it and ask
        str r0, [r11, #U_HILEN]
        ldr r0, =STR_REPASK
        bl set_msg
        bl render
rp_key:
        bl wait_key_plain
        cmp r0, #K_EXIT
        beq rp_done
        cmp r0, #K_BSP
        beq rp_skip
        cmp r0, #37             @ +
        beq rp_all
        cmp r0, #K_ENTER
        bne rp_key
        b rp_do
rp_all:
        movs r7, #1
rp_do:
        mov r0, r8
        ldr r1, [r11, #U_FINDN]
        bl delete
        mov r0, r8
        addw r1, r11, #U_REPL
        mov r2, r5
        bl insert
        cmp r0, #0
        beq rp_done
        adds r6, #1
        add r4, r8, r5
        b rp_next
rp_skip:
        adds r4, r8, #1
        b rp_next
rp_done:
        movs r0, #0
        str r0, [r11, #U_HILEN]
        addw r0, r11, #U_MSGBUF @ "N replaced"
        mov r1, r6
        bl sb_num
        ldr r1, =STR_REPLACED
        bl sb_lbl
        movs r0, #1
        str r0, [r11, #U_MSG]
rp_out:
        pop {r4-r8, pc}

@ lower: r0 = byte -> r0 = in lower case
lower:
        sub r1, r0, #'A'
        cmp r1, #26
        it lo
        addlo r0, #32
        bx lr

@ ----------------------------------------------------------------------------
@  Go to a line, go to the error
@ ----------------------------------------------------------------------------
cmd_gotoline:
        push {r4, lr}
        movs r0, #0
        strb r0, [r11, #U_PROMPT]
        ldr r0, =STR_LINEP
        movs r1, #1             @ (digits)
        bl prompt
        cmp r0, #0
        beq gl_done
        addw r0, r11, #U_PROMPT @ The number
        movs r4, #0
gl_digit:
        ldrb r1, [r0], #1
        subs r1, #'0'
        cmp r1, #10
        bhs gl_go
        movs r2, #10
        mla r4, r4, r2, r1
        b gl_digit
gl_go:
        mov r0, r4
        bl goto_line
gl_done:
        pop {r4, pc}

@ goto_line: r0 = line number (from 1): jump to its start
goto_line:
        push {r4, lr}
        subs r1, r0, #1
        it lt
        movlt r1, #0
        movs r0, #0
        bl down_lines
        bl jump
        pop {r4, pc}

cmd_gotoerr:
        push {r4, lr}
        ldr r0, [r11, #U_BSTAT]
        cmp r0, #2
        bne ge_none
        ldr r0, [r11, #U_ERRLINE]
        bl goto_line
        pop {r4, pc}
ge_none:
        ldr r0, =STR_NOERR
        bl set_msg
        pop {r4, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  Selection: from U_MARK - 1 to the cursor. The Edit menu.
@ ----------------------------------------------------------------------------
@ sel_get: -> r0 = start, r1 = end of the selection, flags: eq if there
@ is none (r0 = r1 = 0)
sel_get:
        push {r4, lr}
        ldr r4, [r11, #U_MARK]
        cmp r4, #0
        beq sg_none
        subs r4, #1
        bl cursor
        mov r1, r4
        cmp r0, r1
        bls sg_ok
        mov r1, r0
        mov r0, r4
sg_ok:
        cmp r0, r1
        pop {r4, pc}
sg_none:
        movs r0, #0
        movs r1, #0
        cmp r0, r1
        pop {r4, pc}

@ mark_at: r0 = position: the selection's other end
mark_at:
        adds r0, #1
        str r0, [r11, #U_MARK]
        bx lr

@ grp_begin, grp_end: the changes between them are undone as one
grp_begin:
        movs r0, #1
        str r0, [r11, #U_UGRP]
        bx lr
grp_end:
        movs r0, #0
        str r0, [r11, #U_UGRP]
        bx lr

@ clip_sel: r0 = start, r1 = end: the clipboard holds that text (not
@ whole lines) -> r0 = 1 done, 0 too big
clip_sel:
        push {r4, lr}
        movs r2, #0             @ (start again: not after the last copy)
        str r2, [r11, #U_LASTCMD]
        bl clip_add
        cmp r0, #0
        beq cs_done
        movs r1, #0
        str r1, [r11, #U_CLINE]
cs_done:
        pop {r4, pc}

@ cmd_select: the selection starts at the cursor (again: none)
cmd_select:
        ldr r0, [r11, #U_MARK]
        cmp r0, #0
        beq sel_start
        movs r0, #0
        str r0, [r11, #U_MARK]
        bx lr
sel_start:
        push {r4, lr}
        bl cursor
        bl mark_at
        ldr r0, =STR_SELMSG
        bl set_msg
        pop {r4, pc}

@ cmd_selline: the cursor's line selected; again, the next one too
cmd_selline:
        push {r4, lr}
        ldr r0, [r11, #U_MARK]
        cmp r0, #0
        bne sll_more
        bl this_line
        mov r4, r1
        bl mark_at
        mov r0, r4
        bl go
        pop {r4, pc}
sll_more:
        bl cursor
        bl next_line
        bl go
        pop {r4, pc}

@ cmd_selword: the name at the cursor selected
cmd_selword:
        push {r4, lr}
        bl cursor
        bl word_at
        cmp r0, r1
        beq slw_done
        mov r4, r1
        bl mark_at
        mov r0, r4
        bl go
slw_done:
        pop {r4, pc}

@ cmd_selall: all the text selected
cmd_selall:
        push {r4, lr}
        movs r0, #0
        bl mark_at
        bl text_len
        bl go
        pop {r4, pc}

@ cmd_delsel: the selection deleted
cmd_delsel:
        push {r4, lr}
        bl sel_get
        beq dls_none
        sub r1, r1, r0
        bl delete
        pop {r4, pc}
dls_none:
        ldr r0, =STR_NOSEL
        bl set_msg
        pop {r4, pc}

@ sel_lines: -> r0 = start, r1 = end of the selection's whole lines (the
@ cursor's line if none; a selection ending at a line's start leaves
@ that line out)
sel_lines:
        push {r4, r5, lr}
        bl sel_get
        beq sln_one
        mov r4, r0
        mov r5, r1
        cmp r5, r4
        beq sln_end
        subs r0, r5, #1
        bl chr
        cmp r0, #10
        beq sln_start
sln_end:
        mov r0, r5
        bl next_line
        mov r5, r0
sln_start:
        mov r0, r4
        bl line_start
        mov r1, r5
        pop {r4, r5, pc}
sln_one:
        bl this_line
        pop {r4, r5, pc}

@ cmd_upper, cmd_lower: the selection (or the name at the cursor) in
@ capitals, in small letters; cmd_indent, cmd_outdent: its lines (or
@ the cursor's) 8 spaces right, up to 8 left. One undo each; the text
@ changed stays selected.
cmd_upper:
        movs r0, #0
        b xform
cmd_lower:
        movs r0, #1
        b xform
cmd_indent:
        movs r0, #2
        b xform
cmd_outdent:
        movs r0, #3
        b xform

        .equ XFMAX, LISTN * 8 - 16

@ xform: r0 = 0 upper, 1 lower, 2 indent, 3 outdent
@    r4 start   r5 end   r6 new text (S_LIST)   r7 its length
@    r8 kind    r10 position   [sp] 1 at a line's start
xform:
        push {r4-r8, r10, lr}
        sub sp, sp, #8
        mov r8, r0
        cmp r8, #2
        bhs xf_lines
        bl sel_get
        bne xf_go
        bl cursor               @ No selection: the name at the cursor
        bl word_at
        cmp r0, r1
        beq xf_done
        b xf_go
xf_lines:
        bl sel_lines
xf_go:
        mov r4, r0
        mov r5, r1
        ldr r6, [r11, #U_SCR]
        movw r12, #S_LIST
        add r6, r6, r12
        movs r7, #0
        mov r10, r4
        movs r0, #1
        str r0, [sp]
xf_loop:
        cmp r10, r5
        bhs xf_put
        movw r0, #XFMAX
        cmp r7, r0
        bhs xf_big
        ldr r0, [sp]            @ A line's start, for indent / outdent
        cmp r0, #0
        beq xf_char
        movs r0, #0
        str r0, [sp]
        cmp r8, #2
        blo xf_char
        bne xf_out
        mov r0, r10             @ Indent: 8 spaces (not on empty lines)
        bl chr
        cmp r0, #10
        beq xf_char
        movs r0, #' '
        movs r1, #8
xf_sp:
        strb r0, [r6, r7]
        adds r7, #1
        subs r1, #1
        bne xf_sp
        b xf_char
xf_out:
        movs r1, #0             @ Outdent: up to 8 spaces, or a tab
xf_osp:
        cmp r10, r5
        bhs xf_put
        push {r1}
        mov r0, r10
        bl chr
        pop {r1}
        cmp r0, #9
        bne xf_onotab
        cmp r1, #0
        bne xf_char
        adds r10, #1
        b xf_char
xf_onotab:
        cmp r0, #' '
        bne xf_char
        cmp r1, #8
        bhs xf_char
        adds r1, #1
        adds r10, #1
        b xf_osp
xf_char:
        cmp r10, r5
        bhs xf_put
        mov r0, r10
        bl chr
        adds r10, #1
        cmp r8, #1
        bhi xf_store
        sub r1, r0, #'a'        @ Upper: a-z; lower: A-Z
        cmp r8, #0
        it ne
        subne r1, r0, #'A'
        cmp r1, #26
        bhs xf_store
        eor r0, r0, #32
xf_store:
        strb r0, [r6, r7]
        adds r7, #1
        cmp r0, #10
        bne xf_loop
        movs r0, #1
        str r0, [sp]
        b xf_loop
xf_put:
        bl grp_begin            @ The text in its place, as one change
        mov r0, r4
        sub r1, r5, r4
        bl delete
        mov r0, r4
        mov r1, r6
        mov r2, r7
        bl insert
        bl grp_end
        mov r0, r4              @ It stays selected
        bl mark_at
        add r0, r4, r7
        bl go
xf_done:
        add sp, sp, #8
        pop {r4-r8, r10, pc}
xf_big:
        ldr r0, =STR_SELBIG
        bl set_msg
        b xf_done

@ cmd_editmenu, cmd_menuback: the Edit menu, the main menus
cmd_editmenu:
        movs r0, #1
        str r0, [r11, #U_MSET]
        bx lr
cmd_menuback:
        movs r0, #0
        str r0, [r11, #U_MSET]
        bx lr
        .ltorg
