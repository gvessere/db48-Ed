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
        ldr r0, [r11, #U_TOPH]  @ (below the status bar)
        adds r0, #1
        str r0, [r11, #L_Y0]
        ldr r3, [r11, #U_UIH]   @ (r3: the help line's height)
        ldr r1, [r11, #U_MENUS]
        ldr r2, [r11, #U_MENUH]
        mul r1, r1, r2
        rsb r1, r1, #240
        ldr r2, [r11, #U_HELPL]
        cmp r2, #0
        it ne
        subne r1, r1, r3
        str r1, [r11, #L_YB]
        subs r1, r1, r0         @ r1 = the text's height
        ldr r2, [r11, #L_FH]
        udiv r3, r1, r2         @ r3 = lines
        cmp r2, #24             @ Big fonts: lines one pixel closer (no
        blo lo_rows             @ blank row between glyphs) if that
        subs r2, #1             @ fits one more line
        udiv r0, r1, r2
        cmp r0, r3
        itt hi
        movhi r3, r0
        strhi r2, [r11, #L_FH]
lo_rows:
        cmp r3, #1
        it lt
        movlt r3, #1
        str r3, [r11, #L_ROWS]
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
        movw r1, #TEXTW + GAP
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
        rsb r0, r0, #TEXTW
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
        push {r4-r6, lr}
        bl layout
        bl cursor_info
        bl scroll_view
        ldr r0, [r11, #L_FH]    @ r4 = where the new view is, in pixels
        ldr r1, [r11, #U_TOPLN] @ (the columns' text as one strip)
        subs r1, #1
        mul r4, r0, r1
        ldr r0, [r11, #U_DTOPLN] @ The screen shows the text, with this
        cmp r0, #0              @ layout?
        beq rd_draw
        bl layout_key
        ldr r1, [r11, #U_DLAY]
        cmp r0, r1
        bne rd_draw
        ldr r0, [r11, #U_WRAP]  @ (wrapping: the view's pixel row is not
        cmp r0, #0              @ known without counting rows from the
        bne rd_draw             @ start of the text: no slide)
        ldr r0, [r11, #U_SMOOTH] @ Smooth scrolling, and a move of at
        cmp r0, #0              @ most a column from where it shows
        beq rd_draw
        ldr r5, [r11, #U_VPIX]
        subs r0, r4, r5
        beq rd_draw
        it lt
        rsblt r0, r0, #0
        ldr r1, [r11, #L_ROWS]
        ldr r2, [r11, #L_FH]
        mul r1, r1, r2
        cmp r0, r1
        bhi rd_draw
        bl slide_start          @ Then it slides there, while the keys
        b rd_shown              @ are waited for (slide_step)
rd_draw:
        bl render_draw
        bl refresh
        movs r0, #0
        str r0, [r11, #U_SLIDING]
        str r4, [r11, #U_VPIX]
rd_shown:
        movs r0, #1             @ The screen shows the text view now
        str r0, [r11, #U_DTOPLN]
        bl layout_key
        str r0, [r11, #U_DLAY]
        pop {r4-r6, pc}

@ layout_key: -> r0 = the layout in a word (line height, rows, columns,
@ top of the text): sliding needs the screen drawn with the same one
layout_key:
        ldr r0, [r11, #L_FH]
        ldr r1, [r11, #L_ROWS]
        orr r0, r0, r1, lsl #8
        ldr r1, [r11, #L_NCOL]
        orr r0, r0, r1, lsl #16
        ldr r1, [r11, #L_Y0]
        orr r0, r0, r1, lsl #24
        bx lr

@ ----------------------------------------------------------------------------
@  Smooth scrolling. The text of the columns is seen as one strip of
@  pixel rows; U_VPIX is the row of it at the top of the screen now, and
@  U_TPIX where it is going. slide_start keeps the new screen's text area
@  in S_LIST (drawn once) and the screen as it is; then each slide_step,
@  called while the keys are waited for, shifts the text area towards it
@  and copies in the rows of the new text that come into view. Only the
@  text area's lines are sent to the LCD. A key that moves the view
@  again just changes where it goes: the text keeps moving. Each step
@  covers part of the distance left for the time spent (U_SMOOTH: a time
@  constant), so held arrows scroll at an even pace. The columns share
@  the rows, so they shift together, the text flowing from one to the
@  next.
@ ----------------------------------------------------------------------------
SLIDE_LPS:      .hword 0, 8, 16, 32 @ Lines a second: slow, medium, fast
        .equ SLIDE_CATCH, 80    @ More than a quarter of the text area to
        .align 1                @ go: also left * ms / SLIDE_CATCH

@ slide_start: r4 = where to go (pixels): the new screen kept, the bars
@ sent; the slide starts or goes on
slide_start:
        push {r4-r8, lr}
        bl cursor_off           @ (the screen without its cursor)
        str r4, [r11, #U_TPIX]
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_FH]
        mul r5, r0, r1          @ r5 = H, rows of text
        ldr r7, [r11, #U_SCR]   @ r7 = S_LIST
        movw r0, #S_LIST
        add r7, r7, r0
        mov r0, r7              @ The text area as it is,
        movs r1, #0
        mov r2, r5
        bl rows_out
        movs r0, #52            @ the bars as they are (after it),
        mla r6, r5, r0, r7
        mov r0, r6
        movs r1, #0
        bl bars_io
        movs r0, #1             @ the new screen, without the cursor,
        str r0, [r11, #U_NOCUR]
        bl render_draw
        movs r0, #0
        str r0, [r11, #U_NOCUR]
        mov r0, r7              @ swap: the screen as it was, the new
        mov r1, r5              @ text area kept
        bl rows_swap
        mov r0, r6              @ the bars' lines that changed sent
        movs r1, #1
        bl bars_io
        ldr r0, [r11, #U_SLIDING] @ A new slide: its start
        cmp r0, #0
        bne sst_on
        bl now_ms
        str r0, [r11, #U_SLAST]
        str r0, [r11, #U_SLT0]
        movs r0, #0
        str r0, [r11, #U_SLFR]
        str r0, [r11, #U_SACC]
        movs r0, #1
        str r0, [r11, #U_SLIDING]
sst_on:
        ldr r0, [r11, #U_TPIX]  @ The cursor where its line is now
        ldr r1, [r11, #U_VPIX]
        sub r0, r0, r1
        bl cursor_on
        pop {r4-r8, pc}

@ cursor_on: r0 = pixels down: the cursor of the last screen drawn
@ (U_KT...), that much lower (its line is not there yet); noted
cursor_on:
        push {r4, lr}
        ldr r1, [r11, #U_KTX]
        cmp r1, #0
        blt con_done
        str r1, [r11, #U_KDX]
        ldr r1, [r11, #U_KTY]
        str r1, [r11, #U_KDY]
        ldr r1, [r11, #U_KTW]
        str r1, [r11, #U_KW]
        str r0, [r11, #U_KDEL]
        movs r0, #1
        str r0, [r11, #U_KON]
        bl cursor_place
con_done:
        pop {r4, pc}

@ cursor_off: the cursor on the screen, if any, taken off (inverted
@ again: it is drawn by inverting)
cursor_off:
        ldr r0, [r11, #U_KON]
        cmp r0, #0
        it eq
        bxeq lr
        movs r0, #0
        str r0, [r11, #U_KON]
        b cursor_place

@ cursor_place: invert the cursor noted (U_KD..., U_KW), U_KDEL pixels
@ lower, within the text area: what goes past a column's bottom shows at
@ the top of the next, as its text does
cursor_place:
        push {r4-r8, lr}
        ldr r4, [r11, #U_KDX]
        ldr r5, [r11, #U_KDY]
        ldr r0, [r11, #U_KDEL]
        add r5, r5, r0
        ldr r6, [r11, #U_KW]
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_FH]
        mul r7, r0, r1          @ r7 = H
        ldr r8, [r11, #L_CPX]   @ r8 = from one column to the next
        adds r8, #GAP
        mov r0, r4
        mov r1, r5
        mov r2, r6
        bl box_xor
        add r0, r4, r8
        sub r1, r5, r7
        mov r2, r6
        bl box_xor
        sub r0, r4, r8
        add r1, r5, r7
        mov r2, r6
        bl box_xor
        pop {r4-r8, pc}

@ box_xor: r0 = x, r1 = y, r2 = width: invert a line's height from y,
@ only in the rows of the text area
box_xor:
        push {r4-r8, lr}
        mov r4, r0
        add r6, r0, r2
        subs r6, #1
        ldr r0, [r11, #L_FH]
        add r7, r1, r0          @ r7 = end
        ldr r0, [r11, #L_Y0]
        cmp r1, r0
        it lt
        movlt r1, r0
        mov r5, r1
        ldr r1, [r11, #L_ROWS]
        ldr r2, [r11, #L_FH]
        mla r8, r1, r2, r0      @ r8 = the text area's end
        cmp r7, r8
        it gt
        movgt r7, r8
bx_loop:
        cmp r5, r7
        bge bx_done
        mov r0, r5
        mov r1, r4
        mov r2, r6
        movs r3, #2
        bl hspan
        adds r5, #1
        b bx_loop
bx_done:
        pop {r4-r8, pc}

@ bars_io: r0 = buffer, r1 = 0: copy the screen's lines outside the text
@ area (r5 = its rows) there; 1: send those that differ from it
@    r4 screen line   r6 buffer row   r7 mode   r8 text area's first line
bars_io:
        push {r4-r8, lr}
        mov r6, r0
        mov r7, r1
        ldr r8, [r11, #L_Y0]
        movs r4, #0
bio_line:
        cmp r4, r8              @ Skip the text area
        it eq
        addeq r4, r4, r5
        cmp r4, #240
        bge bio_done
        ldr r0, [r11, #U_LCD]
        movs r1, #52
        mla r0, r4, r1, r0
        cmp r7, #0
        bne bio_cmp
        mov r1, r0              @ Copy it
        mov r0, r6
        bl copy50
        b bio_next
bio_cmp:
        mov r1, r6              @ Send it if it changed
        movs r2, #50
bio_byte:
        subs r2, #1
        blt bio_next
        ldrb r3, [r0, r2]
        ldrb r12, [r1, r2]
        cmp r3, r12
        beq bio_byte
        mov r0, r4
        adds r1, r4, #1
        bl send_rows
bio_next:
        adds r6, #52
        adds r4, #1
        b bio_line
bio_done:
        pop {r4-r8, pc}

@ slide_step: one frame of the slide (when U_SLIDING)
@    r4 H   r5 the rows moved   r6 where it is   r7 S_LIST   r8 left
@    r10 where it goes
slide_step:
        push {r4-r8, r10, r11, lr}
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_FH]
        mul r4, r0, r1
        ldr r7, [r11, #U_SCR]
        movw r0, #S_LIST
        add r7, r7, r0
        ldr r6, [r11, #U_VPIX]
        ldr r10, [r11, #U_TPIX]
        subs r8, r10, r6        @ r8 = |left|
        it lt
        rsblt r8, r8, #0
        bl now_ms               @ r3 = ms since the last step
        ldr r1, [r11, #U_SLAST]
        str r0, [r11, #U_SLAST]
        sub r3, r0, r1
        ldr r1, =SLIDE_LPS      @ An even speed: line height * lines a
        ldr r2, [r11, #U_BASE]  @ second * ms, in 1/1000 pixels, the
        add r1, r1, r2          @ fraction kept for the next step
        ldr r2, [r11, #U_SMOOTH]
        ldrh r1, [r1, r2, lsl #1]
        ldr r2, [r11, #L_FH]
        mul r1, r1, r2
        mul r1, r1, r3
        ldr r2, [r11, #U_SPEEDX] @ (faster while up/down is held)
        cmp r2, #1
        it hi
        mulhi r1, r1, r2
        ldr r2, [r11, #U_SACC]
        add r1, r1, r2
        movw r2, #1000
        udiv r5, r1, r2
        mls r1, r5, r2, r1
        str r1, [r11, #U_SACC]
        lsr r0, r4, #2          @ Far behind (a page): catch up faster
        cmp r8, r0
        bls sls_even
        mul r0, r8, r3
        movs r1, #SLIDE_CATCH
        udiv r0, r0, r1
        cmp r0, r5
        it gt
        movgt r5, r0
sls_even:
        cmp r5, r8
        it gt
        movgt r5, r8
        cmp r5, #0              @ Less than a pixel yet: a short wait
        bne sls_move
        movs r0, #2
        bl delay_ms
        b sls_done
sls_move:
        bl cursor_off
        cmp r10, r6
        blt sls_down
        mov r0, r5              @ Text up: rows in at the bottom
        bl shift_up
        add r6, r6, r5
        add r1, r6, r4          @ from the new text's (where + H -
        sub r1, r1, r5          @ rows - target)
        sub r1, r1, r10
        sub r2, r4, r5
        b sls_in
sls_down:
        mov r0, r5              @ Text down: rows in at the top
        bl shift_down
        sub r6, r6, r5
        sub r1, r6, r10         @ from (where - target)
        movs r2, #0
sls_in:
        mov r3, r5
        mov r0, r7
        bl rows_in
        str r6, [r11, #U_VPIX]
        ldr r0, [r11, #U_SLFR]
        adds r0, #1
        str r0, [r11, #U_SLFR]
        cmp r6, r10             @ There: the new text exactly
        bne sls_cur
        mov r0, r7
        movs r1, #0
        movs r2, #0
        mov r3, r4
        bl rows_in
        movs r0, #0
        str r0, [r11, #U_SLIDING]
        movs r0, #1
        str r0, [r11, #U_SPEEDX]
sls_cur:
        sub r0, r10, r6         @ The cursor, where its line is now
        bl cursor_on
sls_send:
        ldr r0, [r11, #U_VPIX]  @ The position bar, as the text is now
        bl sbar_draw
        ldr r0, [r11, #L_Y0]    @ Send the text area
        add r1, r0, r4
        bl send_rows
        ldr r0, [r11, #U_SLIDING]
        cmp r0, #0
        bne sls_done
        ldr r0, [r11, #U_SLSHOW] @ Show slide speed: "Slide: N frames
        cmp r0, #0              @ in M ms", drawn as usual
        beq sls_done
        bl now_ms
        ldr r1, [r11, #U_SLT0]
        sub r4, r0, r1
        addw r0, r11, #U_MSGBUF
        ldr r1, =STR_SLIDE
        bl sb_lbl
        ldr r1, [r11, #U_SLFR]
        bl sb_num
        ldr r1, =STR_SLIDE2
        bl sb_lbl
        mov r1, r4
        bl sb_num
        ldr r1, =STR_MS
        bl sb_lbl
        movs r0, #1
        str r0, [r11, #U_MSG]
        bl render
sls_done:
        pop {r4-r8, r10, r11, pc}

@ text_row: r0 = row of the text area -> r0 = its 50 bytes of pixels
text_row:
        ldr r1, [r11, #L_Y0]
        add r0, r0, r1
        ldr r1, [r11, #U_LCD]
        movs r2, #52
        mla r0, r0, r2, r1
        bx lr

@ copy50: r0 = to, r1 = from: 50 bytes (a row's pixels), by words
@ (unaligned word access works on the Cortex-M, as the undo log uses)
copy50:
        ldrh r3, [r1, #48]
        strh r3, [r0, #48]
        movs r2, #48
c50_loop:
        subs r2, #4
        ldr r3, [r1, r2]
        str r3, [r0, r2]
        bne c50_loop
        bx lr

@ rows_out: r0 = buffer (rows of 52), r1 = first row, r2 = rows: copy
@ the text area's rows r1.. into the buffer's rows r1..
rows_out:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        add r6, r1, r2
ro_loop:
        cmp r5, r6
        bge ro_done
        mov r0, r5
        bl text_row
        mov r1, r0
        movs r0, #52
        mla r0, r5, r0, r4
        bl copy50
        adds r5, #1
        b ro_loop
ro_done:
        pop {r4-r6, pc}

@ rows_in: r0 = buffer, r1 = its first row, r2 = first row of the text
@ area, r3 = rows: copy them in
rows_in:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
ri_loop:
        subs r7, #1
        blt ri_done
        mov r0, r6
        bl text_row
        movs r1, #52
        mla r1, r5, r1, r4
        bl copy50
        adds r5, #1
        adds r6, #1
        b ri_loop
ri_done:
        pop {r4-r8, pc}

@ rows_swap: r0 = buffer, r1 = rows: swap them with the text area's
rows_swap:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        movs r6, #0
rs_loop:
        cmp r6, r5
        bge rs_done
        mov r0, r6
        bl text_row
        movs r1, #52
        mla r1, r6, r1, r4
        ldrh r3, [r0, #48]      @ By words (unaligned is fine)
        ldrh r12, [r1, #48]
        strh r12, [r0, #48]
        strh r3, [r1, #48]
        movs r2, #48
rs_word:
        subs r2, #4
        ldr r3, [r0, r2]
        ldr r12, [r1, r2]
        str r12, [r0, r2]
        str r3, [r1, r2]
        bne rs_word
rs_next:
        adds r6, #1
        b rs_loop
rs_done:
        pop {r4-r6, pc}

@ copy50h: as copy50, for rows of the screen: when 2 bytes past a word
@ (they are), a halfword then 12 words by blocks
copy50h:
        orr r2, r0, r1
        and r2, r2, #3
        cmp r2, #2
        bne copy50
        push {r4, r5}
        ldrh r2, [r1], #2
        strh r2, [r0], #2
        ldmia r1!, {r2-r5}
        stmia r0!, {r2-r5}
        ldmia r1!, {r2-r5}
        stmia r0!, {r2-r5}
        ldmia r1!, {r2-r5}
        stmia r0!, {r2-r5}
        pop {r4, r5}
        bx lr

@ shift_up: r0 = n: the text area's rows (r4 of them, in slide_step) move up
@ by n; the last n are left as they were (rows_in fills them)
shift_up:
        push {r0, r4-r6, lr}
        mov r5, r0
        movs r6, #0
su_loop:
        add r0, r6, r5
        cmp r0, r4
        bge su_done
        bl text_row
        mov r1, r0
        push {r1}
        mov r0, r6
        bl text_row
        pop {r1}
        bl copy50h
        adds r6, #1
        b su_loop
su_done:
        pop {r0, r4-r6, pc}

@ shift_down: r0 = n: the rows move down by n (from the bottom up)
shift_down:
        push {r0, r4-r6, lr}
        mov r5, r0
        sub r6, r4, #1
sdn_loop:
        cmp r6, r5
        blt sdn_done
        sub r0, r6, r5
        bl text_row
        mov r1, r0
        push {r1}
        mov r0, r6
        bl text_row
        pop {r1}
        bl copy50h
        subs r6, #1
        b sdn_loop
sdn_done:
        pop {r0, r4-r6, pc}

@ send_rows: r0 = first screen line, r1 = the line after the last: send
@ them to the LCD, as DB48x does: LCD_write_line takes the line's 2-byte
@ header, before its pixels (byte 0 = 1: write, byte 1 = 240 - line)
send_rows:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
sr_loop:
        cmp r4, r5
        bge sr_done
        ldr r6, [r11, #U_LCD]
        movs r0, #52
        mla r6, r4, r0, r6
        subs r6, #2
        movs r0, #1
        strb r0, [r6]
        rsb r0, r4, #240
        strb r0, [r6, #1]
        mov r0, r6
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_WRITE_LINE
        blx r3
        movs r0, #0
        strb r0, [r6]
        adds r4, #1
        b sr_loop
sr_done:
        pop {r4-r6, pc}

@ render_draw: the same without sending it to the screen
render_draw:
        push {r4, lr}
        bl layout
        bl cursor_info
        bl scroll_view
        bl clear_screen
        bl draw_text
        ldr r0, [r11, #L_FH]
        ldr r1, [r11, #U_TOPLN]
        subs r1, #1
        mul r0, r0, r1
        bl sbar_draw
        bl draw_status
        bl draw_help
        bl draw_menus
        pop {r4, pc}

@ cursor_info: line and column of the cursor
cursor_info:
        push {r4, r5, lr}
        bl cursor
        mov r4, r0
        bl col_of
        str r0, [r11, #U_CURCOL]
        ldr r5, [r11, #U_LCPOS] @ The line: counted from the last place
        cmp r5, #0              @ counted (the cache), not from the top
        beq ci_top
        subs r5, #1
        cmp r4, r5
        blo ci_back
        mov r0, r5
        mov r1, r4
        mvn r2, #0
        bl count_nl
        ldr r1, [r11, #U_LCLN]
        add r0, r0, r1
        b ci_line
ci_back:
        mov r0, r4
        mov r1, r5
        mvn r2, #0
        bl count_nl
        ldr r1, [r11, #U_LCLN]
        sub r0, r1, r0
        b ci_line
ci_top:
        movs r0, #0
        mov r1, r4
        mvn r2, #0
        bl count_nl
ci_line:
        str r0, [r11, #U_LCLN]
        adds r1, r4, #1
        str r1, [r11, #U_LCPOS]
        adds r0, #1
        str r0, [r11, #U_CURLN]
        ldr r0, [r11, #U_NLINES] @ Lines in the text: counted once, then
        cmp r0, #0              @ kept up to date by the changes
        bne ci_done
        bl text_len
        mov r1, r0
        mov r0, r4
        mvn r2, #0
        bl count_nl
        ldr r1, [r11, #U_CURLN]
        add r0, r0, r1
        str r0, [r11, #U_NLINES]
ci_done:
        pop {r4, r5, pc}

@ ----------------------------------------------------------------------------
@  sbar_draw: r0 = the pixel row of the text at the top: right of the text,
@  a line the height of the text area with a dot where the view is in the
@  text (none when it all shows)
@    r4 top pixel   r5 area height   r6 text pixels left to show   r7 y
@ ----------------------------------------------------------------------------
sbar_draw:
        push {r4-r8, lr}
        mov r4, r0
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_FH]
        mul r5, r0, r1
        ldr r0, [r11, #U_NLINES] @ Text pixels beyond one view: none, no
        ldr r1, [r11, #L_FH]    @ bar (r7 = -100: no dot either)
        mul r6, r0, r1
        ldr r0, [r11, #L_NCOL]
        mul r0, r0, r5
        subs r6, r6, r0
        mvn r7, #99
        mov r8, #0x3F           @ r8 = the row's bits: blank (mov: the
        ble sb_rows             @ flags are the subtraction's)
        mov r8, #0x3B           @ the line (x = TEXTW + 3)
        cmp r4, r6              @ The dot: top / (beyond) of the height
        it hi                   @ less the dot's
        movhi r4, r6
        subs r0, r5, #5
        mul r0, r0, r4
        udiv r7, r0, r6         @ r7 = its first row, in the text area
sb_rows:
@ Pixel x of a row is bit (399 - x): the bar's 6 pixels are the low 6
@ bits of its first byte (0 black). Written a byte per row: a frame of a
@ slide redraws it.
        ldr r0, [r11, #L_Y0]
        ldr r1, [r11, #U_LCD]
        movs r2, #52
        mla r1, r0, r2, r1      @ r1 = the first row's pixels
        movs r2, #0             @ r2 = row
sb_row:
        cmp r2, r5
        bge sbr_done
        mov r3, r8
        sub r0, r2, r7          @ In the dot: narrow on its first and
        cmp r0, #4              @ last rows, wide between
        bhi sb_put
        movs r3, #0x20
        cmp r0, #0
        it eq
        moveq r3, #0x31
        cmp r0, #4
        it eq
        moveq r3, #0x31
sb_put:
        ldrb r0, [r1]
        and r0, r0, #0xC0
        orr r0, r0, r3
        strb r0, [r1]
        adds r1, #52
        adds r2, #1
        b sb_row
sbr_done:
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  scroll_view: move U_TOP so that the cursor shows. With one column the
@  text moves a line at a time, with several a column at a time. A far
@  jump puts the cursor a third of the way down the first column.
@    r4 cursor line start   r5 top   r6 lines shown   r7 step
@ ----------------------------------------------------------------------------
scroll_view:
        push {r4-r8, lr}
        ldr r0, [r11, #U_WRAP]
        cmp r0, #0
        bne sv_wrap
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
        bl cursor               @ Line number of the top: the cursor's
        mov r1, r0              @ (cursor_info) less the lines between,
        ldr r0, [r11, #U_TOP]   @ not counted from the start
        cmp r0, r1
        bhi sv_fromtop
        mvn r2, #0
        bl count_nl
        ldr r1, [r11, #U_CURLN]
        sub r0, r1, r0
        str r0, [r11, #U_TOPLN]
        pop {r4-r8, pc}
sv_fromtop:
        mov r1, r0
        movs r0, #0
        mvn r2, #0
        bl count_nl
        adds r0, #1
        str r0, [r11, #U_TOPLN]
        pop {r4-r8, pc}

@ Wrapping: the view moves a row at a time, a row being a line's part
@ that fits (L_CCH characters); its top is a line (U_TOP) and a row of it
@ (U_TSEG). A far jump puts the cursor a third of the way down.
@    r4 cursor line   r5 top line   r6 top row   r7 cursor row   r8 rows
sv_wrap:
        bl cursor
        bl line_start
        mov r4, r0
        bl cur_row
        mov r7, r0
        bl top_seg
        mov r6, r0
        ldr r5, [r11, #U_TOP]
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_NCOL]
        mul r8, r0, r1
        cmp r4, r5
        blo svw_above
        bne svw_below
        cmp r7, r6
        blo svw_above
svw_below:
        mov r0, r5              @ Rows from the top to the cursor's
        mov r1, r6
        mov r2, r4
        mov r3, r7
        bl rows_between
        cmp r0, r8
        blo svw_keep
        lsl r1, r8, #1
        cmp r0, r1
        bhs svw_jump
        sub r2, r0, r8          @ Too far down by this much + 1
        adds r2, #1
        mov r0, r5
        mov r1, r6
        bl rows_down
        b svw_set
svw_above:
        mov r0, r4              @ Above: its row at the top, if near
        mov r1, r7
        mov r2, r5
        mov r3, r6
        bl rows_between
        cmp r0, r8
        bhi svw_jump
        mov r0, r4
        mov r1, r7
        b svw_set
svw_jump:
        ldr r2, [r11, #L_ROWS]
        movs r1, #3
        udiv r2, r2, r1
        mov r0, r4
        mov r1, r7
        bl rows_up
svw_set:
        str r0, [r11, #U_TOP]
        str r0, [r11, #U_TSEGAT]
        str r1, [r11, #U_TSEG]
        b sv_done
svw_keep:
        str r5, [r11, #U_TSEGAT]
        str r6, [r11, #U_TSEG]
        b sv_done

@ ----------------------------------------------------------------------------
@  Wrapping: rows of lines
@  line_rows: r0 = pos -> r0 = rows its line takes (1 at least)
@  cur_row: -> r0 = the row of its line the cursor is on
@  top_seg: -> r0 = the row of U_TOP's line at the top (0 unless wrapping)
@  rows_down, rows_up: r0 = line start, r1 = row, r2 = rows -> r0, r1:
@  that many rows down or up (as far as the text goes)
@  rows_between: r0, r1 = a line start and a row, r2, r3 = a later one ->
@  r0 = rows from the first to the second (at most twice a screen + 2)
@ ----------------------------------------------------------------------------
line_rows:
        push {r4, lr}
        bl line_end
        bl col_of
        ldr r1, [r11, #L_CCH]
        subs r0, #1             @ (columns - 1) / L_CCH + 1: a line of
        it lt                   @ L_CCH characters is one row, its
        movlt r0, #0            @ cursor at its end
        udiv r0, r0, r1
        adds r0, #1
        pop {r4, pc}

cur_row:
        push {r4, lr}
        bl cursor
        bl line_rows
        subs r4, r0, #1
        bl cursor
        bl col_of
        ldr r1, [r11, #L_CCH]
        udiv r0, r0, r1
        cmp r0, r4
        it hi
        movhi r0, r4
        pop {r4, pc}

top_seg:
        ldr r0, [r11, #U_WRAP]
        cmp r0, #0
        beq tsg_zero
        ldr r0, [r11, #U_TSEGAT]
        ldr r1, [r11, #U_TOP]
        cmp r0, r1
        bne tsg_zero
        ldr r0, [r11, #U_TSEG]
        bx lr
tsg_zero:
        movs r0, #0
        bx lr

rows_down:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
rdn_loop:
        cmp r6, #0
        ble rdn_done
        mov r0, r4
        bl line_rows
        subs r0, #1             @ r0 = its last row
        cmp r5, r0
        bhs rdn_next
        subs r0, r0, r5         @ Rows left in it
        cmp r0, r6
        it hi
        movhi r0, r6
        add r5, r5, r0
        subs r6, r6, r0
        b rdn_loop
rdn_next:
        mov r0, r4
        bl next_line
        cmp r1, #0
        beq rdn_done
        mov r4, r0
        movs r5, #0
        subs r6, #1
        b rdn_loop
rdn_done:
        mov r0, r4
        mov r1, r5
        pop {r4-r6, pc}

rows_up:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
rup_loop:
        cmp r6, #0
        ble rup_done
        cmp r5, #0
        beq rup_prev
        cmp r5, r6
        ite ls
        movls r0, r5
        movhi r0, r6
        subs r5, r5, r0
        subs r6, r6, r0
        b rup_loop
rup_prev:
        cmp r4, #0
        beq rup_done
        mov r0, r4
        bl prev_line
        mov r4, r0
        bl line_rows
        subs r5, r0, #1
        subs r6, #1
        b rup_loop
rup_done:
        mov r0, r4
        mov r1, r5
        pop {r4-r6, pc}

rows_between:
        push {r4-r8, lr}
        mov r4, r0
        mov r6, r2
        mov r7, r3
        rsb r5, r1, #0          @ r5 = rows: less the first line's above
        ldr r0, [r11, #L_ROWS]
        ldr r1, [r11, #L_NCOL]
        mul r8, r0, r1
        lsl r8, r8, #1
        adds r8, #2             @ r8 = the most worth counting
rb_loop:
        cmp r4, r6
        bhs rb_last
        mov r0, r4
        bl line_rows
        add r5, r5, r0
        cmp r5, r8
        bge rb_done
        mov r0, r4
        bl next_line
        cmp r1, #0
        beq rb_done
        mov r4, r0
        b rb_loop
rb_last:
        add r5, r5, r7
rb_done:
        mov r0, r5
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  draw_text: the columns of text, the cursor, the error mark
@  Locals on the stack: [sp] column, [sp+4] row, [sp+8] column x
@    r4 position   r5 line number   r6 y   r7 hscroll   r8 cursor line
@ ----------------------------------------------------------------------------
draw_text:
        push {r4-r8, r10, r11, lr}
        sub sp, sp, #20
        bl sel_get              @ Inverted: the selection, else the text
        bne dt_hl               @ found
        ldr r0, [r11, #U_GS]
        ldr r1, [r11, #U_HILEN]
        add r1, r1, r0
dt_hl:
        str r0, [r11, #U_HLO]
        str r1, [r11, #U_HHI]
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
        bl top_seg              @ [sp+12]: wrapping, the column the row
        ldr r1, [r11, #L_CCH]   @ starts at in its line
        mul r0, r0, r1
        str r0, [sp, #12]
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
        ldr r0, [r11, #L_GUT]   @ Line number in the gutter (not on the
        cmp r0, #0              @ rows a line wraps to)
        beq dt_nonum
        ldr r0, [sp, #12]
        cmp r0, #0
        bne dt_nonum
        ldr r0, [sp, #8]
        mov r1, r6
        mov r2, r5
        bl draw_lnum
dt_nonum:
        ldr r0, [r11, #U_WRAP]  @ Wrapping: from the row's column
        cmp r0, #0
        beq dt_side
        ldr r7, [sp, #12]
        b dt_line
dt_side:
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
        mov r10, r1             @ (r2 = 1: wrapped, the same line next)
        str r2, [sp, #16]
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
        ldr r0, [sp, #16]
        cmp r0, #0
        beq dt_nextln
        ldr r0, [sp, #12]       @ Its next row
        ldr r1, [r11, #L_CCH]
        add r0, r0, r1
        str r0, [sp, #12]
        b dt_rowdone
dt_nextln:
        movs r0, #0
        str r0, [sp, #12]
        adds r5, #1
dt_rowdone:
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
        bl cursor_geom          @ The cursor: a block in NAV, a bar in
        str r0, [r11, #U_KTX]   @ EDIT, inverted (left out when sliding:
        str r1, [r11, #U_KTY]   @ slide_step puts it on its own)
        str r2, [r11, #U_KTW]
        ldr r3, [r11, #U_NOCUR]
        cmp r3, #0
        bne dt_done
        cmp r0, #0
        ite lt
        movlt r3, #0
        movge r3, #1
        str r3, [r11, #U_KON]
        blt dt_done
        str r0, [r11, #U_KDX]
        str r1, [r11, #U_KDY]
        str r2, [r11, #U_KW]
        movs r3, #0
        str r3, [r11, #U_KDEL]
        ldr r3, [r11, #L_FH]
        movs r12, #2
        bl rect
dt_done:
        add sp, sp, #20
        pop {r4-r8, r10, r11, pc}

@ cursor_geom: -> r0 = x of the cursor (-1: not shown), r1 = y, r2 =
@ width: a block in NAV, a bar in EDIT (and before the text found)
cursor_geom:
        ldr r0, [r11, #U_CX]
        cmp r0, #0
        blt cg_done
        ldr r1, [r11, #U_CY]
        ldr r2, [r11, #U_MODE]
        cmp r2, #0
        bne cg_bar
        ldr r2, [r11, #U_HILEN]
        cmp r2, #0
        bne cg_bar
        ldr r2, [r11, #L_FW]
cg_done:
        bx lr
cg_bar:
        subs r0, #1
        movs r2, #2
        bx lr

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
@  that does not fit gets a dotted mark at its right end; wrapping, it
@  ends there: r0 = the same line start, r1 = 1, r2 = 1 (else r2 = 0).
@  Its next row is drawn with hscroll + L_CCH.
@    r4 position   r5 column   r6 x   r7 y   r8 hscroll   r10 length
@ ----------------------------------------------------------------------------
draw_line:
        push {r4-r8, r10, r11, lr}
        sub sp, sp, #4
        mov r6, r0
        mov r7, r1
        mov r4, r2
        str r2, [sp]            @ (the line start)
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
        cmp r0, #0xF0           @ (4 bytes: none of ours)
        bhs dl_box
        mov r3, r0              @ A character of 2 or 3 bytes: its code
        adds r0, r4, #1         @ point (chr keeps r1-r3), then its glyph
        bl chr                  @ (EXTRA_CP, see glyph_utf8)
        and r1, r0, #0x3F
        cmp r3, #0xE0
        blo dl_u2
        adds r0, r4, #2
        bl chr
        and r0, r0, #0x3F
        and r3, r3, #0x0F
        orr r0, r0, r1, lsl #6
        orr r0, r0, r3, lsl #12
        b dl_ulook
dl_u2:
        and r3, r3, #0x1F
        orr r0, r1, r3, lsl #6
dl_ulook:
        bl gu_look
        mov r2, r0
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
        ldr r0, [r11, #U_HLO]   @ Selected or found: inverted
        cmp r4, r0
        blo dl_next1
        ldr r0, [r11, #U_HHI]
        cmp r4, r0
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
        ldr r0, [r11, #L_CCH]   @ Too long: mark the end (2 pixels wide),
        ldr r1, [r11, #L_FW]    @ skip the rest
        mla r0, r0, r1, r6
        mov r1, r7
        ldr r2, [r11, #L_FH]
        add r2, r2, r7
        movs r3, #1
        bl vdots_w
        ldr r0, [r11, #U_WRAP]  @ Wrapping: the rest on the next row
        cmp r0, #0
        beq dl_rest
        ldr r0, [sp]
        movs r1, #1
        movs r2, #1
        b dl_ret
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
        ldr r0, [r11, #U_HLO]   @ A selected newline: one cell inverted
        cmp r4, r0
        blo dl_eol2
        ldr r0, [r11, #U_HHI]
        cmp r4, r0
        bhs dl_eol2
        subs r0, r5, r8
        blt dl_eol2
        ldr r1, [r11, #L_CCH]
        cmp r0, r1
        bge dl_eol2
        ldr r2, [r11, #L_FW]
        mla r0, r0, r2, r6
        mov r1, r7
        ldr r3, [r11, #L_FH]
        movs r12, #2
        bl rect
dl_eol2:
        adds r0, r4, #1
        movs r1, #1
        movs r2, #0
        b dl_ret
dl_eof:
        mov r0, r10
        movs r1, #0
        movs r2, #0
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
        ldr r3, [r11, #U_TOPH]
        subs r3, #1
        movs r12, #1
        bl rect
        bl top_font
        movs r0, #1
        str r0, [r11, #D_INK]
        addw r4, r11, #U_TMP
        mov r0, r4
        bl mode_name            @ NAV, abc, ABC, 123
        ldr r1, [r11, #U_MARK]  @ SEL while selecting
        cmp r1, #0
        beq ds_nosel
        ldr r1, =STR_SEL
        bl sb_lbl
ds_nosel:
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
        bl str_pix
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
        ldr r1, [r11, #U_LANG]  @ (assembly and RPL only)
        cmp r1, #1
        it ne
        cmpne r1, #4
        bne bt_none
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
        cmp r1, #0              @ (no line given: "error" alone)
        itt eq
        subeq r0, #2
        beq bt_cut
        bl sb_num
        b bt_end
bt_cut:
        movs r1, #0
        strb r1, [r0]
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
        movs r0, #1             @ (DB48x's fonts spaced as they are wide)
        str r0, [r11, #D_PROP]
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
        mov r6, r0
        bl cat_text             @ r0 = name, r1 = syntax
        mov r5, r1
        mov r0, r6              @ r6 = the description (0: none)
        bl cat_desc
        mov r6, r0
        ldr r0, [r11, #U_LMCOND] @ A condition: "if signed <: " first,
        cmp r0, #0              @ in U_TMP
        beq dh_syn
        bl cond_text
        addw r1, r11, #U_TMP
        movw r3, #300           @ (U_TMP: 320 bytes)
dh_ccpy:
        ldrb r2, [r0], #1
        cmp r2, #0
        beq dh_cdesc
        strb r2, [r1], #1
        subs r3, #1
        b dh_ccpy
dh_cdesc:
        movs r2, #':'
        strb r2, [r1], #1
        movs r2, #' '
        strb r2, [r1], #1
        subs r3, #2
        cmp r6, #0
        beq dh_cend
dh_dcpy:
        ldrb r2, [r6], #1
        strb r2, [r1], #1
        cmp r2, #0
        beq dh_cset
        subs r3, #1
        bgt dh_dcpy
dh_cend:
        movs r2, #0
        strb r2, [r1]
dh_cset:
        addw r6, r11, #U_TMP
dh_syn:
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
        cmp r6, #0
        beq dh_done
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
        ldr r3, [r11, #U_TOPH]
        subs r3, #1
        movs r12, #1
        bl rect
        bl top_font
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
        ldr r0, [r11, #U_MSHOW] @ (a menu key held: its row)
        cmp r0, #0
        beq dm_one
        subs r0, #1
        movs r1, #6
        udiv r0, r0, r1
        movs r1, #3
        udiv r2, r0, r1
        mls r4, r2, r1, r0
dm_one:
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

@ key_corner: r0 = key (0-5), r1 = its y, r2 = 1 black, 0 framed: its
@ top right corner cut (a menu behind it), the cut edged when framed
        .equ KCORNER, 9
key_corner:
        push {r4-r7, lr}
        mov r4, r1
        adds r0, #1             @ Its last x, as drawn
        movw r3, #400
        mul r0, r0, r3
        movs r3, #6
        udiv r0, r0, r3
        subs r5, r0, #2
        mov r6, r2
        movs r7, #0
kcr_row:
        add r0, r4, r7          @ Row k: from the diagonal to the edge
        sub r1, r5, #KCORNER - 1
        add r1, r1, r7
        mov r2, r5
        movs r3, #0
        bl hspan
        cmp r6, #0
        bne kcr_next
        add r0, r4, r7          @ Framed: the diagonal drawn
        sub r1, r5, #KCORNER - 1
        add r1, r1, r7
        mov r2, r1
        movs r3, #1
        bl hspan
kcr_next:
        adds r7, #1
        cmp r7, #KCORNER
        blt kcr_row
        pop {r4-r7, pc}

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
        ldr r0, [r11, #U_MSET]  @ A key that opens a menu: a corner cut
        add r0, r0, r0, lsl #1
        add r0, r0, r4
        movs r1, #6
        mul r0, r0, r1
        add r0, r0, r6
        ldr r1, [r11, #U_BASE]
        ldr r2, =MENU_CMD
        add r2, r2, r1
        ldrb r0, [r2, r0]
        push {r0, r1}
        bl cmd_ok               @ Not for this language: no label
        mov r1, r0
        pop {r0, r2}
        cmp r1, #0
        beq dmr_end
        cmp r0, #C_EDITMENU
        bne dmr_label
        mov r0, r6
        mov r1, r5
        mov r2, r8
        bl key_corner
dmr_label:
        str r8, [r11, #D_INK]   @ White text on black, black on white
        ldr r0, [r11, #U_MSET]  @ The label, centred (rows 3-5: the Edit
        add r0, r0, r0, lsl #1  @ menu)
        add r0, r0, r4
        movs r1, #6
        mul r0, r0, r1
        add r0, r0, r6
        movs r1, #12
        mul r0, r0, r1
        ldr r1, [r11, #U_BASE]
        ldr r2, =MENU_LBL
        movs r3, #12            @ This key held: its shortcut, if any
        udiv r3, r0, r3         @ (r0 = its slot * 12)
        ldr r12, [r11, #U_MSHOW]
        subs r12, #1
        cmp r12, r3
        bne dmr_lbl
        ldr r3, [r11, #U_MODE]
        cmp r3, #0
        ite eq
        ldreq r3, =MENU_SCN
        ldrne r3, =MENU_SCE
        add r3, r3, r1
        ldrb r12, [r3, r0]
        cmp r12, #0
        beq dmr_lbl
        add r2, r3, r0
        b dmr_got
dmr_lbl:
        add r2, r2, r1
        add r2, r2, r0
dmr_got:
        push {r2, r3}
        bl menu_font            @ The menu font, or the bar font if the
        movs r0, #1             @ label is too wide for the key (DB48x's
        str r0, [r11, #D_PROP]  @ fonts: letters as wide as they are)
        ldr r2, [sp]
        bl str_pix
        cmp r0, #62
        ble dmr_fits
        bl ui_font
        movs r0, #1
        str r0, [r11, #D_PROP]
        ldr r2, [sp]
        bl str_pix
        cmp r0, #62             @ Still too wide: a narrower step, to fit
        ble dmr_fits
        movs r0, #0
        str r0, [r11, #D_PROP]
        ldr r2, [sp]
        bl str_width
        movs r2, #62
        udiv r2, r2, r0
        str r2, [r11, #D_STEP]
        mul r0, r0, r2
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
        str r0, [r11, #D_STEP]
        str r0, [r11, #D_PROP]
dmr_end:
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
        movs r1, #0             @ (not fonts_sync's no room message)
        str r1, [r11, #U_FRMSG]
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
