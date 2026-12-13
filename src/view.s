@ ============================================================================
@  The screen: status bar, text in columns, help line, menus
@ ============================================================================
@
@   +--------------------------------------------------------------+
@   | NAV  prog.txt*   L120:9                          ok 1234 B   |  status
@   | text column 1          :  text column 2          :           |
@   |  ...                   :   ...                   :           |
@   | ldr Rt, [Rn{, #off}]  Load word. [Rn, #o]! pre-index ...     |  help
@   | [Build] [Catalog] [Go def] [Back] [Find] [Edit/Nav]          |  menus
@   +--------------------------------------------------------------+
@
@ The text flows from one column to the next like a newspaper: column 2
@ starts with the line after the last line of column 1. How many columns
@ depends on the font and the column width chosen (COLWS): as many as fit.

COLWS:  .byte 32, 40, 48, 64, 0, 16, 8, 0 @ Column widths; 0 = whole screen
        .equ NCOLWS, 7
        .equ MAXCOLS, 8

@ ----------------------------------------------------------------------------
@  layout: the L_ values for the font and the options
@ ----------------------------------------------------------------------------
layout:
        push {r4-r8, lr}
        ldr r0, [r11, #U_FONT]
        bl font_info
        str r0, [r11, #L_FW]
        str r1, [r11, #L_FH]
        mov r4, r0              @ r4 = font width
        ldr r3, [r11, #U_UIH]
        adds r0, r3, #1
        str r0, [r11, #L_Y0]
        ldr r1, [r11, #U_MENUS]
        ldr r2, [r11, #U_MENUH]
        mul r1, r1, r2
        rsb r1, r1, #240
        ldr r2, [r11, #U_HELPL]
        cmp r2, #0
        it ne
        subne r1, r1, r3
        str r1, [r11, #L_YB]
        subs r1, r1, r0
        ldr r2, [r11, #L_FH]
        udiv r1, r1, r2
        cmp r1, #1
        it lt
        movlt r1, #1
        str r1, [r11, #L_ROWS]
        ldr r5, [r11, #U_LNUM]  @ Gutter: 5 characters for line numbers
        cmp r5, #0
        it ne
        movne r5, #5
        str r5, [r11, #L_GUT]
        ldr r0, [r11, #U_COLW]
        ldr r1, [r11, #U_BASE]
        ldr r2, =COLWS
        add r1, r1, r2
        ldrb r6, [r1, r0]       @ r6 = characters wanted
        movs r7, #1             @ r7 = columns
        cmp r6, #0
        beq lo_cols
        add r0, r6, r5          @ (wanted + gutter) * width + GAP
        mul r0, r0, r4
        adds r0, #GAP
        movw r1, #400 + GAP
        udiv r7, r1, r0
        cmp r7, #1
        it lt
        movlt r7, #1
        cmp r7, #MAXCOLS
        it gt
        movgt r7, #MAXCOLS
lo_cols:
        str r7, [r11, #L_NCOL]
        subs r0, r7, #1         @ Column pixels: (400 - gaps) / columns
        movs r1, #GAP
        mul r0, r0, r1
        rsb r0, r0, #400
        udiv r0, r0, r7
        str r0, [r11, #L_CPX]
        udiv r0, r0, r4         @ and characters
        subs r0, r0, r5
        cmp r0, #4
        it lt
        movlt r0, #4
        str r0, [r11, #L_CCH]
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  render: draw everything and send it to the screen
@ ----------------------------------------------------------------------------
render:
        push {r4, lr}
        bl render_draw
        bl refresh
        pop {r4, pc}

@ render_draw: the same without sending it to the screen
render_draw:
        push {r4, lr}
        bl layout
        bl cursor_info
        bl scroll_view
        bl clear_screen
        bl draw_text
        bl draw_status
        bl draw_help
        bl draw_menus
        pop {r4, pc}

@ cursor_info: line and column of the cursor
cursor_info:
        push {r4, lr}
        bl cursor
        mov r4, r0
        bl col_of
        str r0, [r11, #U_CURCOL]
        movs r0, #0
        mov r1, r4
        mvn r2, #0
        bl count_nl
        adds r0, #1
        str r0, [r11, #U_CURLN]
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  scroll_view: move U_TOP so that the cursor shows. With one column the
@  text moves a line at a time, with several a column at a time. A far
@  jump puts the cursor a third of the way down the first column.
@    r4 cursor line start   r5 top   r6 lines shown   r7 step
@ ----------------------------------------------------------------------------
scroll_view:
        push {r4-r8, lr}
        bl cursor
        bl line_start
        mov r4, r0
        ldr r5, [r11, #U_TOP]
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_NCOL]
        mul r6, r0, r1
        movs r7, #1
        cmp r1, #1
        it ne
        movne r7, r0
        cmp r4, r5
        bhs sv_below
        mov r0, r4              @ Above the top: how far?
        mov r1, r5
        adds r2, r6, #1
        bl count_nl
        cmp r0, r6
        bhi sv_jump
        add r0, r0, r7          @ Round up to whole steps
        subs r0, #1
        udiv r0, r0, r7
        mul r1, r0, r7
        mov r0, r5
        bl up_lines
        b sv_set
sv_below:
        mov r0, r5              @ Lines from the top to the cursor (up
        mov r1, r4              @ to twice a screen: more is a jump)
        lsl r2, r6, #1
        adds r2, #1
        bl count_nl
        cmp r0, r6
        blo sv_done
        subs r0, r0, r6         @ Too far down by this much + 1
        adds r0, #1
        cmp r0, r6
        bhi sv_jump
        add r0, r0, r7
        subs r0, #1
        udiv r0, r0, r7
        mul r1, r0, r7
        mov r0, r5
        bl down_lines
        b sv_set
sv_jump:
        ldr r1, [r11, #L_ROWS]
        movs r2, #3
        udiv r1, r1, r2
        mov r0, r4
        bl up_lines
sv_set:
        str r0, [r11, #U_TOP]
sv_done:
        ldr r0, [r11, #U_TOP]   @ Line number of the top
        mov r1, r0
        movs r0, #0
        mvn r2, #0
        bl count_nl
        adds r0, #1
        str r0, [r11, #U_TOPLN]
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  draw_text: the columns of text, the cursor, the error mark
@  Locals on the stack: [sp] column, [sp+4] row, [sp+8] column x
@    r4 position   r5 line number   r6 y   r7 hscroll   r8 cursor line
@ ----------------------------------------------------------------------------
draw_text:
        push {r4-r8, r10, r11, lr}
        sub sp, sp, #20
        ldr r0, [r11, #U_FONT]
        bl set_font
        movs r0, #0
        str r0, [r11, #D_INK]
        mvn r0, #0
        str r0, [r11, #U_CX]
        bl cursor               @ r8 = start of the cursor's line
        bl line_start
        mov r8, r0
        ldr r4, [r11, #U_TOP]
        ldr r5, [r11, #U_TOPLN]
        movs r0, #0
        str r0, [sp]
        str r0, [r11, #U_SHOWN]
dt_col:
        ldr r0, [sp]
        ldr r1, [r11, #L_NCOL]
        cmp r0, r1
        bge dt_end
        ldr r1, [r11, #L_CPX]   @ x of the column
        adds r1, #GAP
        mul r1, r1, r0
        str r1, [sp, #8]
        cmp r0, #0              @ A dotted line between columns
        beq dt_rows
        sub r0, r1, #GAP / 2 + 1
        ldr r1, [r11, #L_Y0]
        ldr r2, [r11, #L_ROWS]
        ldr r3, [r11, #L_FH]
        mul r2, r2, r3
        add r2, r2, r1
        bl vdots
dt_rows:
        movs r0, #0
        str r0, [sp, #4]
dt_row:
        ldr r0, [sp, #4]
        ldr r1, [r11, #L_ROWS]
        cmp r0, r1
        bge dt_ncol
        ldr r1, [r11, #L_FH]
        ldr r6, [r11, #L_Y0]
        mla r6, r0, r1, r6      @ r6 = y
        ldr r0, [r11, #L_GUT]   @ Line number in the gutter
        cmp r0, #0
        beq dt_nonum
        ldr r0, [sp, #8]
        mov r1, r6
        mov r2, r5
        bl draw_lnum
dt_nonum:
        movs r7, #0             @ Scrolled sideways if the cursor is
        cmp r4, r8              @ beyond the column
        bne dt_line
        ldr r0, [r11, #U_CURCOL]
        ldr r1, [r11, #L_CCH]
        cmp r0, r1
        blo dt_line
        subs r7, r0, r1         @ hs = col - cch + 1 + cch / 4
        adds r7, #1
        add r7, r7, r1, lsr #2
dt_line:
        ldr r0, [r11, #L_GUT]
        ldr r1, [r11, #L_FW]
        mul r0, r0, r1
        ldr r1, [sp, #8]
        add r0, r0, r1          @ x of the text
        mov r1, r6
        mov r2, r4
        mov r3, r7
        bl draw_line            @ -> r0 = next line, r1 = 1 if there is one
        mov r10, r1
        ldr r1, [r11, #U_BSTAT] @ The error line: underlined
        cmp r1, #2
        bne dt_noerr
        ldr r1, [r11, #U_ERRLINE]
        cmp r1, r5
        bne dt_noerr
        mov r4, r0
        ldr r0, [r11, #L_FH]
        add r0, r0, r6
        subs r0, #1
        ldr r1, [sp, #8]
        ldr r2, [r11, #L_CPX]
        add r2, r2, r1
        subs r2, #1
        movs r3, #1
        bl hspan
        mov r0, r4
dt_noerr:
        mov r4, r0
        adds r5, #1
        ldr r0, [r11, #U_SHOWN]
        adds r0, #1
        str r0, [r11, #U_SHOWN]
        cmp r10, #0
        beq dt_end
        ldr r0, [sp, #4]
        adds r0, #1
        str r0, [sp, #4]
        b dt_row
dt_ncol:
        ldr r0, [sp]
        adds r0, #1
        str r0, [sp]
        b dt_col
dt_end:
        ldr r0, [r11, #U_CX]    @ The cursor: a block in NAV, a bar in
        cmp r0, #0              @ EDIT, inverted
        blt dt_done
        ldr r1, [r11, #U_CY]
        ldr r3, [r11, #L_FH]
        movs r12, #2
        ldr r2, [r11, #U_MODE]
        cmp r2, #0
        bne dt_bar
        ldr r2, [r11, #U_HILEN] @ (a bar before the text found)
        cmp r2, #0
        bne dt_bar
        ldr r2, [r11, #L_FW]
        bl rect
        b dt_done
dt_bar:
        subs r0, #1
        movs r2, #2
        bl rect
dt_done:
        add sp, sp, #20
        pop {r4-r8, r10, r11, pc}

@ draw_lnum: r0 = x, r1 = y, r2 = number: right-aligned in 4 characters
draw_lnum:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        sub sp, sp, #16
        mov r0, sp
        mov r1, r2
        bl sb_num
        mov r2, sp
        bl str_width
        rsb r0, r0, #4
        cmp r0, #0
        it lt
        movlt r0, #0
        ldr r1, [r11, #L_FW]
        mla r0, r0, r1, r4
        mov r1, r5
        mov r2, sp
        bl draw_str
        add sp, sp, #16
        pop {r4-r6, pc}

@ ----------------------------------------------------------------------------
@  draw_line: r0 = x, r1 = y, r2 = line start, r3 = hscroll ->
@  r0 = next line start, r1 = 1 if there is a next line
@  Draws at most L_CCH characters from column hscroll on. Tabs go to the
@  next multiple of 8. Notes where the cursor is (U_CX, U_CY). A line
@  that does not fit gets a dotted mark at its right end.
@    r4 position   r5 column   r6 x   r7 y   r8 hscroll   r10 length
@ ----------------------------------------------------------------------------
draw_line:
        push {r4-r8, r10, r11, lr}
        sub sp, sp, #4
        mov r6, r0
        mov r7, r1
        mov r4, r2
        mov r8, r3
        movs r5, #0
        bl text_len
        mov r10, r0
dl_ch:
        ldr r0, [r11, #U_GS]    @ The cursor is here?
        cmp r4, r0
        bne dl_get
        subs r0, r5, r8
        blt dl_get
        ldr r1, [r11, #L_CCH]
        cmp r0, r1
        bgt dl_get
        ldr r1, [r11, #L_FW]
        mla r0, r0, r1, r6
        str r0, [r11, #U_CX]
        str r7, [r11, #U_CY]
dl_get:
        cmp r4, r10
        bhs dl_eof
        mov r0, r4
        bl chr
        cmp r0, #10
        beq dl_eol
        cmp r0, #9
        beq dl_tab
        cmp r0, #0x80
        blo dl_ascii
        cmp r0, #0xC0
        blo dl_skip             @ Continuation byte
        cmp r0, #0xC2
        bne dl_box
        adds r0, r4, #1         @ « and »
        bl chr
        cmp r0, #0xAB
        beq dl_laq
        cmp r0, #0xBB
        bne dl_box
        movs r2, #96
        b dl_glyph
dl_laq:
        movs r2, #95
        b dl_glyph
dl_box:
        movs r2, #NGLYPH - 1
        b dl_glyph
dl_ascii:
        bl glyph_of
        mov r2, r0
dl_glyph:
        subs r0, r5, r8         @ Visible?
        blt dl_next1
        ldr r1, [r11, #L_CCH]
        cmp r0, r1
        bge dl_over
        ldr r1, [r11, #L_FW]
        mla r0, r0, r1, r6
        mov r1, r7
        bl draw_glyph
        ldr r0, [r11, #U_HILEN] @ Part of the text found: inverted
        cmp r0, #0
        beq dl_next1
        ldr r1, [r11, #U_GS]
        subs r1, r4, r1
        blo dl_next1
        cmp r1, r0
        bhs dl_next1
        subs r0, r5, r8
        ldr r2, [r11, #L_FW]
        mla r0, r0, r2, r6
        mov r1, r7
        ldr r3, [r11, #L_FH]
        movs r12, #2
        bl rect
dl_next1:
        adds r5, #1
dl_skip:
        adds r4, #1
        b dl_ch
dl_tab:
        adds r5, #8
        bic r5, r5, #7
        adds r4, #1
        b dl_ch
dl_over:
        ldr r0, [r11, #L_CCH]   @ Too long: mark the end, skip the rest
        ldr r1, [r11, #L_FW]
        mla r0, r0, r1, r6
        mov r1, r7
        ldr r2, [r11, #L_FH]
        add r2, r2, r7
        bl vdots
dl_rest:
        cmp r4, r10             @ (the cursor may be further on)
        bhs dl_eof
        mov r0, r4
        bl chr
        cmp r0, #10
        beq dl_eol
        adds r4, #1
        b dl_rest
dl_eol:
        adds r0, r4, #1
        movs r1, #1
        b dl_ret
dl_eof:
        mov r0, r10
        movs r1, #0
dl_ret:
        add sp, sp, #4
        pop {r4-r8, r10, r11, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  draw_status: the bar at the top, white on black:
@  mode, shift, name, * if changed, line:column ... build result
@ ----------------------------------------------------------------------------
draw_status:
        push {r4-r6, lr}
        movs r0, #0
        movs r1, #0
        movw r2, #400
        ldr r3, [r11, #U_UIH]
        subs r3, #1
        movs r12, #1
        bl rect
        bl ui_font
        movs r0, #1
        str r0, [r11, #D_INK]
        addw r4, r11, #U_TMP
        mov r0, r4
        bl mode_name            @ NAV, abc, ABC, 123
        ldr r1, [r11, #U_SHIFT]
        cmp r1, #0
        beq ds_noshift
        movs r2, #'^'
        strb r2, [r0], #1
        cmp r1, #2
        it eq
        strbeq r2, [r0], #1
ds_noshift:
        movs r1, #' '
        strb r1, [r0], #1
        strb r1, [r0], #1
        addw r1, r11, #U_NAME
        bl sb_str
        ldr r1, [r11, #U_DIRTY]
        cmp r1, #0
        beq ds_clean
        movs r1, #'*'
        strb r1, [r0], #1
ds_clean:
        ldr r1, =STR_LINE       @ "  L"
        bl sb_lbl
        ldr r1, [r11, #U_CURLN]
        bl sb_num
        movs r1, #':'
        strb r1, [r0], #1
        ldr r1, [r11, #U_CURCOL]
        adds r1, #1
        bl sb_num
        movs r1, #0
        strb r1, [r0]
        movs r0, #2
        movs r1, #1
        mov r2, r4
        bl draw_str
        mov r0, r4              @ Right: the build
        bl build_text
        mov r2, r4
        bl str_width
        ldr r1, [r11, #D_FW]
        mul r0, r0, r1
        rsb r0, r0, #398
        movs r1, #1
        mov r2, r4
        bl draw_str
        movs r0, #0
        str r0, [r11, #D_INK]
        pop {r4-r6, pc}

@ mode_name: r0 = buffer -> r0 = after "NAV", "abc", "ABC" or "123"
mode_name:
        ldr r1, [r11, #U_MODE]
        cmp r1, #0
        bne mn_edit
        ldr r1, =STR_NAV
        b sb_lbl
mn_edit:
        ldr r1, [r11, #U_NUM]
        cmp r1, #0
        beq mn_abc
        ldr r1, =STR_123
        b sb_lbl
mn_abc:
        ldr r1, [r11, #U_CAPS]
        cmp r1, #0
        ite eq
        ldreq r1, =STR_ABCL
        ldrne r1, =STR_ABCU
        b sb_lbl

@ build_text: r0 = buffer: what the last build gave, as text
build_text:
        push {r4, lr}
        mov r4, r0
        ldr r1, [r11, #U_BDIRTY]
        ldr r2, [r11, #U_BSTAT]
        cmp r2, #0
        beq bt_none
        cmp r1, #0
        bne bt_old
        cmp r2, #1
        beq bt_ok
        cmp r2, #3
        beq bt_nomem
        ldr r1, =STR_ERRL       @ "error L"
        bl sb_lbl
        ldr r1, [r11, #U_ERRLINE]
        bl sb_num
        b bt_end
bt_ok:
        ldr r1, =STR_OK
        bl sb_lbl
        ldr r1, [r11, #U_BTIME]
        bl sb_num
        ldr r1, =STR_MS
        bl sb_lbl
        b bt_end
bt_nomem:
        ldr r1, =STR_NOMEM
        bl sb_lbl
        b bt_end
bt_old:
        ldr r1, [r11, #U_AUTOB] @ Changed since: "..." if it will be
        cmp r1, #0              @ built soon
        beq bt_none
        ldr r1, =STR_DOTS
        bl sb_lbl
        b bt_end
bt_none:
        movs r1, #0
        strb r1, [r0]
bt_end:
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  draw_help: the help line above the menus, if shown. In order: a
@  message, the build error if the cursor is on its line, the syntax and
@  description of the instruction on the cursor's line, the build error.
@ ----------------------------------------------------------------------------
draw_help:
        push {r4-r6, lr}
        ldr r0, [r11, #U_HELPL]
        cmp r0, #0
        beq dh_hidden
        bl ui_font
        ldr r4, [r11, #L_YB]
        mov r0, r4              @ A line above it
        movs r1, #0
        movw r2, #399
        movs r3, #1
        bl hspan
        adds r4, #2             @ r4 = y of the text
        ldr r0, [r11, #U_MSG]
        cmp r0, #0
        beq dh_err
        addw r2, r11, #U_MSGBUF
        b dh_text
dh_err:
        bl error_here           @ On the error line?
        cmp r0, #0
        bne dh_error
        bl lookup_line          @ r0 = catalog entry, -1 if none
        cmp r0, #0
        blt dh_err2
        bl cat_text             @ r0 = name, r1 = syntax, r2 = description
        mov r5, r1
        mov r6, r2
        movs r0, #2             @ Syntax, inverted
        mov r1, r4
        mov r2, r5
        bl draw_str
        mov r12, r0
        movs r0, #1
        sub r1, r4, #1
        sub r2, r12, #1
        ldr r3, [r11, #U_UIH]
        subs r3, #1
        mov r5, r12
        movs r12, #2
        bl rect
        add r0, r5, #6          @ then the description
        mov r1, r4
        mov r2, r6
        bl draw_str
        b dh_done
dh_err2:
        ldr r0, [r11, #U_BSTAT]
        cmp r0, #2
        bne dh_done
dh_error:
        addw r0, r11, #U_TMP    @ "Line 12: message"
        bl error_text
        addw r2, r11, #U_TMP
dh_text:
        movs r0, #2
        mov r1, r4
        bl draw_str
dh_done:
        pop {r4-r6, pc}
dh_hidden:                      @ No help line: a message goes over the
        ldr r0, [r11, #U_MSG]   @ status bar
        cmp r0, #0
        beq dh_done
        movs r0, #0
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
        addw r2, r11, #U_MSGBUF
        bl draw_str
        movs r0, #0
        str r0, [r11, #D_INK]
        b dh_done

@ error_here: -> r0 = 1 if the last build failed on the cursor's line
error_here:
        ldr r0, [r11, #U_BSTAT]
        cmp r0, #2
        bne eh_no
        ldr r0, [r11, #U_ERRLINE]
        ldr r1, [r11, #U_CURLN]
        cmp r0, r1
        bne eh_no
        movs r0, #1
        bx lr
eh_no:
        movs r0, #0
        bx lr

@ error_text: r0 = buffer: the build error as "message" (it starts with
@ "Line N:")
error_text:
        addw r1, r11, #U_ERRMSG
        b sb_str

@ ----------------------------------------------------------------------------
@  draw_menus: 0, 1 or 3 rows. With 3 rows the top is SHIFT SHIFT, the
@  middle SHIFT, the bottom no shift; the row the F keys run now is black.
@  With 1 row, the row of the current shift.
@    r4 row   r5 y   r6 rows left
@ ----------------------------------------------------------------------------
draw_menus:
        push {r4-r6, lr}
        ldr r6, [r11, #U_MENUS]
        cmp r6, #0
        beq dm_done
        ldr r0, [r11, #U_MENUH]
        mul r0, r0, r6          @ y of the first row
        rsb r5, r0, #240
        ldr r4, [r11, #U_SHIFT]
        cmp r6, #1
        beq dm_row
        movs r4, #2
dm_row:
        mov r0, r4
        mov r1, r5
        bl draw_menu_row
        ldr r0, [r11, #U_MENUH]
        add r5, r5, r0
        subs r4, #1
        subs r6, #1
        bne dm_row
dm_done:
        pop {r4-r6, pc}

@ draw_menu_row: r0 = row (shift), r1 = y
@    r4 row   r5 y   r6 key   r7 x   r8 black (1) or framed (0)
draw_menu_row:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        ldr r0, [r11, #U_SHIFT]
        cmp r0, r4
        ite eq
        moveq r8, #1
        movne r8, #0
        movs r6, #0
dmr_key:
        movw r0, #400           @ x = key * 400 / 6
        mul r0, r0, r6
        movs r1, #6
        udiv r7, r0, r1
        adds r0, r6, #1
        movw r1, #400
        mul r0, r0, r1
        movs r1, #6
        udiv r0, r0, r1
        sub r2, r0, r7          @ width
        subs r2, #2
        adds r0, r7, #1
        mov r1, r5
        ldr r3, [r11, #U_MENUH]
        subs r3, #1
        mov r12, r8
        cmp r8, #0
        bne dmr_box
        push {r0-r3}            @ Framed: top and bottom, sides
        movs r12, #1
        movs r3, #1
        bl rect
        ldm sp, {r0-r3}
        add r1, r1, r3
        subs r1, #1
        movs r12, #1
        movs r3, #1
        bl rect
        ldm sp, {r0-r3}
        movs r2, #1
        movs r12, #1
        bl rect
        pop {r0-r3}
        add r0, r0, r2
        subs r0, #1
        movs r2, #1
        movs r12, #1
dmr_box:
        bl rect
        str r8, [r11, #D_INK]   @ White text on black, black on white
        movs r0, #6             @ The label, centred
        mul r0, r0, r4
        add r0, r0, r6
        movs r1, #12
        mul r0, r0, r1
        ldr r1, [r11, #U_BASE]
        ldr r2, =MENU_LBL
        add r2, r2, r1
        add r2, r2, r0
        push {r2, r3}
        bl menu_font            @ The menu font, or the bar font if the
        ldr r2, [sp]            @ label is too wide for the key
        bl str_width
        ldr r1, [r11, #D_FW]
        mul r0, r0, r1
        cmp r0, #62
        ble dmr_fits
        bl ui_font
        ldr r2, [sp]
        bl str_width
        ldr r1, [r11, #D_FW]
        mul r0, r0, r1
dmr_fits:
        movw r1, #400           @ (key width - text width) / 2
        movs r2, #6
        udiv r1, r1, r2
        subs r1, r1, r0
        asrs r1, r1, #1
        add r0, r7, r1
        ldr r1, [r11, #U_MENUH] @ y: centred too
        ldr r2, [r11, #D_GH]
        subs r1, r1, r2
        asrs r1, r1, #1
        add r1, r1, r5
        pop {r2, r3}
        bl draw_str
        movs r0, #0
        str r0, [r11, #D_INK]
        adds r6, #1
        cmp r6, #6
        blt dmr_key
        pop {r4-r8, pc}
        .ltorg

@ ----------------------------------------------------------------------------
@  render_abort: the fatal message alone, then "press a key"
@ ----------------------------------------------------------------------------
render_abort:
        push {r4, lr}
        bl clear_screen
        bl ui_font
        movs r0, #0
        str r0, [r11, #D_INK]
        movs r0, #10
        movs r1, #100
        addw r2, r11, #U_MSGBUF
        bl draw_str
        movs r0, #10
        movs r1, #120
        ldr r2, =STR_PRESSKEY
        bl draw_lbl
        bl refresh
        pop {r4, pc}

@ ============================================================================
@  Building texts: r0 = where to write, returns r0 = after what was
@  written (on the terminating zero, which is written too)
@ ============================================================================
@ sb_str: r1 = zero-terminated text
sb_str:
        ldrb r2, [r1], #1
        strb r2, [r0]
        cmp r2, #0
        it ne
        addne r0, #1
        bne sb_str
        bx lr

@ sb_lbl: r1 = label of a text
sb_lbl:
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        b sb_str

@ sb_num: r1 = number (unsigned) in decimal
sb_num:
        push {r4-r6, lr}
        sub sp, sp, #16
        mov r4, sp              @ Digits backwards on the stack
        movs r5, #10
sn_div:
        udiv r2, r1, r5
        mls r3, r2, r5, r1
        adds r3, #'0'
        strb r3, [r4], #1
        movs r1, r2
        bne sn_div
sn_out:
        ldrb r2, [r4, #-1]!
        strb r2, [r0], #1
        cmp r4, sp
        bne sn_out
        movs r2, #0
        strb r2, [r0]
        add sp, sp, #16
        pop {r4-r6, pc}

@ sb_mem: r1 = bytes, r2 = count (no zero in it)
sb_mem:
        cmp r2, #0
        beq sm_end
sm_loop:
        ldrb r3, [r1], #1
        strb r3, [r0], #1
        subs r2, #1
        bne sm_loop
sm_end:
        movs r3, #0
        strb r3, [r0]
        bx lr

@ set_msg: r0 = label of a message for the help line (or status)
set_msg:
        mov r1, r0
        addw r0, r11, #U_MSGBUF
        push {r4, lr}
        bl sb_lbl
        movs r0, #1
        str r0, [r11, #U_MSG]
        pop {r4, pc}

msg_full:
        ldr r0, =STR_FULL
        b set_msg
msg_noundo:
        ldr r0, =STR_NOUNDO
        b set_msg
msg_noredo:
        ldr r0, =STR_NOREDO
        b set_msg
        .ltorg
