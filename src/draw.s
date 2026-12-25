@ ============================================================================
@  Drawing
@ ============================================================================
@  The screen is 400 x 240 pixels, one bit each, 0 = black. Line y is 52
@  bytes at U_LCD + 52 * y (DMCP's buffer: two header bytes come before
@  each line). In a line, pixel x is bit (399 - x) counting from bit 0 of
@  byte 0: byte (399 - x) / 8, bit (399 - x) % 8.

@ ----------------------------------------------------------------------------
@  Fonts: Ed's (0 to NEDF - 1, read from EdData.bin) and DB48x's (from
@  NEDF, drawn by DB48x with ->Grob: fw_render), each where U_FOFS says
@  in the scratch (0: not in memory), its sizes in U_FDESC. None is in
@  our code: a font not in memory is drawn with the basic font (the
@  bars'), else with any there, else not at all.
@  set_font: r0 = font: drawing font for draw_glyph and the strings
@  font_info: r0 = font -> r0 = width, r1 = line height, r2 = rows of a
@  glyph, r3 = its glyphs, r12 = bytes of a glyph row
@  font_eff: r0 = font -> r0 = the font used for it: without EdData.bin,
@  DB48x's standing for Ed's (EDSUB)
@  font_res: r0 = font -> r0 = the font in memory drawn for it (-1: none)
@ ----------------------------------------------------------------------------
set_font:
        push {r4, lr}
        mov r4, r0
        movs r0, #0             @ (fixed cells, until a bar asks)
        str r0, [r11, #D_PROP]
        mov r0, r4
        bl font_info
        str r0, [r11, #D_FW]
        str r2, [r11, #D_GH]
        str r3, [r11, #D_GLY]
        str r12, [r11, #D_GB]
        str r0, [r11, #D_GW]    @ (its glyphs' width: the step, or more)
        mov r0, r4              @ DB48x's: the widths after the glyphs
        bl font_res
        movs r1, #0
        cmp r0, #0
        blt sf_wid
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r2, [r3]
        str r2, [r11, #D_GW]
        cmp r0, #NEDF
        blt sf_wid
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r1, [r3, #4]
        ldrh r2, [r3, #6]
        mul r1, r1, r2
        movw r2, #NGLYPH
        mul r1, r1, r2
        addw r2, r11, #U_FOFS
        ldr r2, [r2, r0, lsl #2]
        add r1, r1, r2
        ldr r2, [r11, #U_SCR]
        add r1, r1, r2
sf_wid:
        str r1, [r11, #D_WID]
        pop {r4, pc}

font_info:
        push {r4, lr}
        bl font_res
        cmp r0, #0
        blt fi_none
        addw r1, r11, #U_FOFS
        ldr r4, [r1, r0, lsl #2]
        addw r3, r11, #U_FADV   @ (its step, if not its width)
        ldrh r2, [r3, r0, lsl #1]
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r0, [r3]
        cmp r2, #0
        it ne
        movne r0, r2
        ldrh r1, [r3, #2]
        ldrh r2, [r3, #4]
        ldrh r12, [r3, #6]
        ldr r3, [r11, #U_SCR]
        add r3, r3, r4
        pop {r4, pc}
fi_none:                        @ No font at all: nothing drawn
        movs r0, #8
        movs r1, #16
        movs r2, #0
        movs r3, #0
        movs r12, #1
        pop {r4, pc}

font_eff:
        cmp r0, #NEDF
        bhs fe_done
        ldr r1, [r11, #U_DATA]
        cmp r1, #0
        bne fe_done
        ldr r1, =EDSUB
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        ldrb r0, [r1, r0]
        adds r0, #NEDF
fe_done:
        bx lr

font_res:
        push {r4, lr}
        bl font_eff
        addw r1, r11, #U_FOFS
        ldr r2, [r1, r0, lsl #2]
        cmp r2, #0
        bne frs_done
        movs r0, #UIBIG         @ The basic font
        bl font_eff
        addw r1, r11, #U_FOFS
        ldr r2, [r1, r0, lsl #2]
        cmp r2, #0
        bne frs_done
        movs r0, #0             @ Any
frs_any:
        ldr r2, [r1, r0, lsl #2]
        cmp r2, #0
        bne frs_done
        adds r0, #1
        cmp r0, #NFONTS
        blt frs_any
        mvn r0, #0
frs_done:
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  fonts_need: -> r0 = the fonts the screen up uses (bit n: font n): the
@  editor, its text's, the status and help line's (the basic font), the
@  menus' and the top bar's; a list (U_INLIST), its rows' and its title
@  bar's. (Each is read or drawn as the screen comes up, into the same
@  room: fonts_sync.)
@  fonts_size: r0 = fonts (bits) -> r0 = their room, each on 4 bytes
@  font_bytes: r0 = font -> r0 = its room, on 4 bytes (0: not known)
@  fonts_room: -> r0 = the room set aside at first: what Ed's fonts take
@  on a screen at most (8x16, 10x20, 14x28); more as needed (scr_grow)
@ ----------------------------------------------------------------------------
fonts_need:
        push {r4-r6, lr}
        movs r4, #0
        ldr r5, [r11, #U_INLIST]
        cmp r5, #0
        ite eq
        ldreq r0, [r11, #U_FONT]
        ldrne r0, [r11, #U_LISTF]
        bl fn_add
        ldr r0, [r11, #U_BARF]  @ The top bar: 8x16 or 10x20
        cmp r0, #0
        it ne
        movne r0, #UIBIG + 1
        bl fn_add
        cmp r5, #0
        bne fnd_done
        movs r0, #UIBIG         @ The status and help line
        bl fn_add
        ldr r0, [r11, #U_UISZ]  @ The menus: 10x20 if large
        cmp r0, #0
        ite eq
        moveq r0, #UIBIG + 1
        movne r0, #UIBIG
        bl fn_add
fnd_done:
        mov r0, r4
        pop {r4-r6, pc}
fn_add:                         @ r0 = font: its bit (as used) in r4
        push {r0, lr}
        bl font_eff
        movs r1, #1
        lsl r1, r1, r0
        orr r4, r4, r1
        pop {r0, pc}

fonts_size:
        push {r4-r6, lr}
        mov r4, r0
        movs r5, #0
        movs r6, #0
fsz_loop:
        lsr r1, r4, r6
        tst r1, #1
        beq fsz_next
        mov r0, r6
        bl font_bytes
        add r5, r5, r0
fsz_next:
        adds r6, #1
        cmp r6, #NFONTS
        blt fsz_loop
        mov r0, r5
        pop {r4-r6, pc}

font_bytes:
        mov r12, r0
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r0, [r3]
        movw r1, #0xFFFF
        cmp r0, r1
        beq fb_zero
        ldrh r0, [r3, #4]
        ldrh r1, [r3, #6]
        mul r0, r0, r1
        movw r1, #NGLYPH
        mul r0, r0, r1
        cmp r12, #NEDF          @ (DB48x's: their glyphs' widths after
        it hs                   @ them, a byte each)
        addhs r0, r0, r1
        adds r0, #3
        bic r0, r0, #3
        bx lr
fb_zero:
        movs r0, #0
        bx lr

fonts_room:
        movw r0, #((D_FNT0N + 3) & ~3) + ((D_FNT1N + 3) & ~3) + ((D_FNT3N + 3) & ~3)
        bx lr

@ ed_descs: Ed's fonts' sizes from FONTS if EdData.bin is there, else
@ none (font_eff gives DB48x's for them)
ed_descs:
        push {r4, lr}
        ldr r1, =FONTS
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        addw r2, r11, #U_FDESC
        ldr r4, [r11, #U_DATA]
        movs r3, #NEDF * 2      @ (words)
ed_copy:
        ldr r0, [r1], #4
        cmp r4, #0
        it eq
        moveq r0, #0
        str r0, [r2], #4
        subs r3, #1
        bne ed_copy
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  fonts_sync: the fonts the screen up uses, in their room if they are
@  not there yet: Ed's read from EdData.bin (each checked: its CRC),
@  DB48x's drawn (measured first, once: fw_probe). If they don't fit, the
@  scratch grows; if it can't, a message, the fonts in memory standing
@  for the others.
@    r4 fonts   r5 font   r6 where next   r7 where its place is kept
@    r8 its room, then its entry in FONTN
@ ----------------------------------------------------------------------------
fonts_sync:
        push {r4-r8, lr}
        bl fonts_need
        mov r4, r0
        ldr r1, [r11, #U_FMASK]
        cmp r0, r1
        beq fsy_done
        ldr r1, [r11, #U_FASK]  @ (asked already: no message again)
        cmp r0, r1
        beq fsy_done
        str r0, [r11, #U_FASK]
        movs r0, #0
        str r0, [r11, #U_FWSLOW]
        movs r5, #NEDF          @ DB48x's: measured if not yet; those it
fsy_probe:                      @ can't draw are left out
        lsr r0, r4, r5
        tst r0, #1
        beq fsy_pnext
        addw r3, r11, #U_FDESC
        add r3, r3, r5, lsl #3
        ldrh r0, [r3]
        cmp r0, #0
        bne fsy_known
        mov r0, r5
        bl fw_probe
        addw r3, r11, #U_FDESC
        add r3, r3, r5, lsl #3
        ldrh r0, [r3]
fsy_known:
        movw r1, #0xFFFF
        cmp r0, r1
        bne fsy_pnext
        movs r0, #1
        lsl r0, r0, r5
        bic r4, r4, r0
fsy_pnext:
        adds r5, #1
        cmp r5, #NFONTS
        blt fsy_probe
        mov r0, r4
        bl fonts_size
        ldr r1, [r11, #U_FRES]
        cmp r0, r1
        bls fsy_fit
        subs r0, r0, r1         @ More room: from the room to type in
        bl scr_grow
        cmp r0, #0
        beq fsy_fit
        ldr r0, =STR_FONTROOM
        bl set_msg
        movs r0, #1
        str r0, [r11, #U_FRMSG]
        b fsy_done
fsy_fit:
        ldr r0, [r11, #U_FRMSG] @ They fit now: no room said before, no
        cmp r0, #0              @ more
        beq fsy_fit1
        movs r0, #0
        str r0, [r11, #U_FRMSG]
        str r0, [r11, #U_MSG]
fsy_fit1:
        str r4, [r11, #U_FMASK]
        ldr r6, [r11, #U_FOFF]
        movs r5, #0
fsy_next:
        addw r7, r11, #U_FOFS
        add r7, r7, r5, lsl #2
        lsr r0, r4, r5
        tst r0, #1
        bne fsy_want
        movs r0, #0             @ Not used here: dropped (its room reused)
        str r0, [r7]
        b fsy_skip
fsy_want:
        mov r0, r5
        bl font_bytes
        mov r8, r0
        ldr r0, [r7]            @ In memory at this place: kept there
        cmp r0, r6              @ (the fonts before it are the same as
        beq fsy_adv             @ before, it wasn't written over)
        movs r0, #0
        str r0, [r7]
        cmp r5, #NEDF
        bhs fsy_draw
        push {r8}
        bl fsy_entry
        str r6, [r11, #U_RDST]
        ldr r0, =STR_DATAF
        ldr r1, [r8]
        ldr r2, [r8, #4]
        movw r3, #D_SIZE
        bl read_into
        cmp r0, #0
        beq fsy_bad
        ldr r1, [r8, #4]
        bl crc32
        ldr r1, [r8, #8]
        pop {r8}
        cmp r0, r1
        bne fsy_badc
        b fsy_got
fsy_draw:
        mov r0, r5
        mov r1, r6
        bl fw_render
        cmp r0, #0
        beq fsy_got
        ldr r0, =STR_FWBAD
        bl set_msg
        b fsy_skip
fsy_got:
        str r6, [r7]
fsy_adv:
        add r6, r6, r8
        b fsy_skip
fsy_bad:
        pop {r8}
fsy_badc:
        ldr r0, =STR_BADDATA
        bl set_msg
fsy_skip:
        adds r5, #1
        cmp r5, #NFONTS
        blt fsy_next
        bl ui_metrics           @ (the bars' and menus' heights)
        ldr r0, [r11, #U_FWSLOW] @ MaximumShowHeight slowed it: said, if
        cmp r0, #0              @ nothing else is
        beq fsy_done
        ldr r0, [r11, #U_MSG]
        cmp r0, #0
        bne fsy_done
        ldr r0, =STR_FWSLOW
        bl set_msg
fsy_done:
        pop {r4-r8, pc}

@ fsy_entry: r5 = font -> r8 = its entry in FONTN (place in EdData.bin,
@ size, CRC)
fsy_entry:
        ldr r0, =FONTN
        ldr r1, [r11, #U_BASE]
        add r0, r0, r1
        add r0, r0, r5, lsl #3
        add r8, r0, r5, lsl #2
        bx lr

@ ----------------------------------------------------------------------------
@  DB48x's fonts, drawn with ->Grob: each of our glyphs on a line of a
@  text, so that the bitmap ->Str gives back ("bitmap W H hex", see
@  bm_raw) has a glyph every line height. Each glyph is put in the middle of a cell as wide as the
@  widest of "MWmw@%&#" (+1); wider, its middle kept.
@  fw_probe: r0 = font: its sizes into U_FDESC (width 0xFFFF: can't be
@  drawn)
@  fw_render: r0 = font, r1 = its place in the scratch -> r0 = 0 if drawn
@ ----------------------------------------------------------------------------
fw_probe:
        push {r4-r10, lr}
        mov r10, r0             @ r10 = the font
        mov r12, sp             @ (sp 8-byte aligned for the RPL calls)
        bic r0, r12, #7
        sub r0, r0, #8
        mov sp, r0
        str r12, [sp]
        bl fw_begin
        cmp r0, #0
        bne fwp_nobuf
        ldr r0, =STR_FWPROBE    @ Ten 0s: its step, its line height
        bl fw_probe_text
        cmp r0, #0
        beq fwp_bad
        mov r5, r0
        movs r3, #10
        udiv r0, r0, r3
        push {r0, r3}           @ (the 0s' step; sp stays aligned)
        mov r6, r1              @ r6 = line height
        ldr r0, =STR_FWWIDE     @ Its widest letters, a line each
        bl fw_probe_text
        cmp r0, #0
        beq fwp_bad1
        mov r5, r0              @ r5 width   r7 hex   r8 widest   r4 line
        mov r7, r2
        movs r8, #0
        movs r4, #0
fwp_line:
        mov r0, r7
        mov r1, r5
        mul r2, r4, r6
        mov r3, r6
        bl bm_ink               @ -> r0 = first column, r1 = ink width
        cmp r1, r8
        it gt
        movgt r8, r1
        adds r4, #1
        cmp r4, #8
        blt fwp_line
        pop {r7, r12}           @ r7 = the step
        bl fw_end
        cmp r6, #4
        blt fwp_none
        adds r8, #1             @ The cell: widest + 1, 4 to 32
        cmp r8, #4
        it lt
        movlt r8, #4
        cmp r8, #32
        it gt
        movgt r8, #32
        addw r3, r11, #U_FDESC
        add r3, r3, r10, lsl #3
        strh r8, [r3]
        strh r6, [r3, #2]
        strh r6, [r3, #4]
        movs r0, #1
        cmp r8, #8
        it gt
        movgt r0, #2
        cmp r8, #16
        it gt
        movgt r0, #4
        strh r0, [r3, #6]
        cmp r7, r8              @ Its step: the 0's (a glyph wider than
        it gt                   @ it overlaps its neighbours' margins),
        movgt r7, r8            @ at most the glyphs' width, at least 4
        cmp r7, #4
        it lt
        movlt r7, #4
        addw r3, r11, #U_FADV
        strh r7, [r3, r10, lsl #1]
        b fwp_ret
fwp_bad1:
        pop {r0, r12}
fwp_bad:
        bl fw_end
fwp_nobuf:
fwp_none:
        addw r3, r11, #U_FDESC  @ Can't be drawn: left out
        add r3, r3, r10, lsl #3
        movw r0, #0xFFFF
        strh r0, [r3]
fwp_ret:
        ldr r1, [sp]
        mov sp, r1
        pop {r4-r10, pc}

@ fw_probe_text: r0 = label of a text, r10 = font -> r0 = the width of
@ its bitmap (0: not drawn), r1 = its height, r2 = its hex
fw_probe_text:
        push {r4, lr}
        ldr r1, [r11, #U_BASE]
        add r4, r0, r1
        mov r0, r4
        bl cstrlen
        mov r1, r0
        mov r0, r4
        bl push_text
        cmp r0, #0
        bne fpt_no
        mov r0, r10
        movw r1, #9 * 40        @ (9 lines, 40 px at most)
        bl fw_eval
        cmp r0, #0
        bne fpt_no
        mov r0, r1
        bl bm_head
        pop {r4, pc}
fpt_no:
        movs r0, #0
        pop {r4, pc}

@ fw_eval: r0 = font, r1 = the drawing's height at most (px), the text
@ to draw on the stack, fw_begin's data
@ object under it -> r0 = 0 (r1 = the text of its bitmap, in that data
@ object, until the next RPL call; r2 = its length), 2 if it doesn't fit
@ there, else 1 (the stack as before the text). Call with sp 8-byte
@ aligned.
@ fw_begin: -> r0 = 0 if a data object (U_FWBUF bytes, FWBUF at most,
@ less if memory is short) is pushed for fw_eval to read into, and
@ U_FWMAXH read
@ fw_end: drops it
fw_eval:
        push {r4-r7, lr}
        sub sp, sp, #4
        mov r4, r0
        str r1, [sp]
        rpl Depth
        subs r5, r0, #1         @ r5 = the depth without the text
        addw r0, r11, #U_TMP
        ldr r1, [sp]            @ Taller than MaximumShowHeight shows: it
        ldr r2, [r11, #U_FWMAXH] @ is raised for it, then as it was
        cmp r1, r2              @ (slow: DB48x takes about 0.25 s to
        bls fwe_src             @ change it)
        movs r1, #1
        str r1, [r11, #U_FWSLOW]
        ldr r1, =SRC_FWDRAW1
        bl sb_lbl
fwe_src:
        ldr r1, =FW_ID
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        sub r2, r4, #NEDF
        ldrb r1, [r1, r2]
        bl sb_num
        ldr r1, [sp]
        ldr r2, [r11, #U_FWMAXH]
        cmp r1, r2
        ite ls
        ldrls r1, =SRC_FWDRAW3
        ldrhi r1, =SRC_FWDRAW2
        bl sb_lbl
        addw r0, r11, #U_TMP
        bl eval_src
        cmp r0, #0
        bne fwe_bad
        movs r0, #2             @ The text into the data object below it
        addw r1, r11, #U_INT    @ (fw_begin)
        addw r2, r11, #U_TLEN
        rpl DataBytes
        cmp r0, #0
        bne fwe_bad
        ldr r7, [r11, #U_INT]   @ r7 = where
        ldr r6, [r11, #U_FWBUF] @ (r6: room, a byte left for a zero)
        subs r6, #1
        mov r0, r7
        mov r1, r6
        bl pop_text
        cmp r0, #0
        bne fwe_err
        cmp r1, r6
        bhi fwe_long
        mov r0, r7
        movs r3, #0
        strb r3, [r0, r1]
        mov r2, r1
        mov r1, r0
        movs r0, #0
        b fwe_ret
fwe_long:
        movs r0, #2
        b fwe_ret
fwe_err:
        ldr r0, =SRC_CLRERR     @ (not a text: an error set)
        bl eval_lbl
fwe_bad:
        mov r0, r5
        bl drop_to
        movs r0, #1
fwe_ret:
        add sp, sp, #4
        pop {r4-r7, pc}

fw_begin:
        push {r4, lr}
        movw r4, #FWBUF
fb_try:
        mov r0, r4
        rpl NewData
        cmp r0, #0
        beq fb_ok
        ldr r0, =SRC_CLRERR     @ (no memory: smaller)
        bl eval_lbl
        lsr r4, r4, #1
        cmp r4, #1024
        bhs fb_try
        movs r0, #1
        pop {r4, pc}
fb_ok:
        str r4, [r11, #U_FWBUF]
        bl relocate
        movs r0, #0             @ MaximumShowHeight (0: unknown, raised
        str r0, [r11, #U_FWMAXH] @ for each drawing)
        ldr r0, =SRC_FWMAXH
        bl eval_lbl
        cmp r0, #0
        bne fb_ret
        bl pop_int
        cmp r0, #0
        it eq
        streq r1, [r11, #U_FWMAXH]
fb_ret:
        movs r0, #0
        pop {r4, pc}

fw_end:
        push {r4, lr}
        ldr r0, =SRC_DROP
        bl eval_lbl
        pop {r4, pc}

@ bm_head: r0 = "bitmap W H hex" -> r0 = W (0: not one), r1 = H, r2 = the
@ hex; U_FWBG = the bit of its first pixel (the background)
bm_head:
        push {r4-r6, lr}
        mov r4, r0
        bl bm_num
        mov r5, r0
        bl bm_num
        mov r6, r0
        ldrb r0, [r4]           @ (one space before the hex)
        cmp r0, #' '
        it eq
        addeq r4, #1
        cmp r5, #0
        beq bmh_bad
        cmp r6, #0
        beq bmh_bad
        mov r0, r4
        mov r1, r5
        movs r2, #0
        movs r3, #0
        bl bm_raw
        str r0, [r11, #U_FWBG]
        mov r0, r5
        mov r1, r6
        mov r2, r4
        pop {r4-r6, pc}
bmh_bad:
        movs r0, #0
        pop {r4-r6, pc}
bm_num:                         @ r4 = text -> r0 = next number, r4 after
        movs r0, #0
bmn_skip:
        ldrb r1, [r4]
        cmp r1, #0
        beq bmn_done
        sub r1, r1, #'0'
        cmp r1, #9
        bls bmn_dig
        adds r4, #1
        b bmn_skip
bmn_dig:
        ldrb r1, [r4]
        sub r1, r1, #'0'
        cmp r1, #9
        bhi bmn_done
        movs r2, #10
        mla r0, r0, r2, r1
        adds r4, #1
        b bmn_dig
bmn_done:
        bx lr

@ bm_raw: r0 = hex, r1 = width, r2 = row, r3 = column -> r0 = its bit:
@ bit row * width + width - 1 - column, packed (no padding), the lowest
@ bit of a byte first
bm_raw:
        mla r2, r2, r1, r1
        subs r2, #1
        sub r3, r2, r3          @ r3 = its bit
        lsr r2, r3, #3
        add r0, r0, r2, lsl #1  @ its two hex digits
        ldrb r1, [r0]
        ldrb r2, [r0, #1]
        orr r1, r1, #0x20
        sub r1, r1, #'0'
        cmp r1, #9
        it hi
        subhi r1, r1, #39       @ ('a' - '0' - 10)
        orr r2, r2, #0x20
        sub r2, r2, #'0'
        cmp r2, #9
        it hi
        subhi r2, r2, #39
        orr r1, r2, r1, lsl #4
        and r3, r3, #7
        lsr r0, r1, r3
        and r0, r0, #1
        bx lr

@ bm_ink: r0 = hex, r1 = width, r2 = first row, r3 = rows -> r0 = the
@ first column with ink, r1 = from it to the last (0: none)
@    r4 hex   r5 width   r6 row   r7 rows   r8 x   r10 first   r12 last
bm_ink:
        push {r4-r8, r10, lr}
        sub sp, sp, #4
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
        mov r10, r1             @ (first: none yet)
        mvn r0, #0
        str r0, [sp]            @ last
        movs r8, #0
bi_col:
        cmp r8, r5
        bge bi_done
        movs r3, #0
bi_row:
        cmp r3, r7
        bge bi_next
        push {r3}
        mov r0, r4
        mov r1, r5
        add r2, r6, r3
        mov r3, r8
        bl bm_raw
        pop {r3}
        ldr r1, [r11, #U_FWBG]
        cmp r0, r1
        bne bi_ink
        adds r3, #1
        b bi_row
bi_ink:
        cmp r8, r10
        it lt
        movlt r10, r8
        str r8, [sp]
bi_next:
        adds r8, #1
        b bi_col
bi_done:
        ldr r1, [sp]
        cmp r1, #0
        blt bi_none
        sub r1, r1, r10
        adds r1, #1
        mov r0, r10
        add sp, sp, #4
        pop {r4-r8, r10, pc}
bi_none:
        movs r0, #0
        movs r1, #0
        add sp, sp, #4
        pop {r4-r8, r10, pc}

@ fw_render: our glyphs in chunks, a glyph a line, drawn by DB48x
@ (fw_eval), each put in its cell (fw_glyph); then the box
@   [sp+4] font   [sp+8] place   [sp+12] first glyph   [sp+16] most
@   in a chunk   [sp+20..51] fw_glyph's block   [sp] the old sp
fw_render:
        push {r4-r10, lr}
        mov r12, sp
        bic r2, r12, #7
        sub r2, r2, #56
        mov sp, r2
        str r12, [sp]
        str r0, [sp, #4]
        str r1, [sp, #8]
        bl font_bytes           @ Its glyphs zeroed
        ldr r1, [r11, #U_SCR]
        ldr r2, [sp, #8]
        add r1, r1, r2
        movs r2, #0
frn_zero:
        subs r0, #4
        blt frn_zeroed
        str r2, [r1], #4
        b frn_zero
frn_zeroed:
        bl fw_begin             @ (a data object to read into)
        cmp r0, #0
        bne frn_nobuf
        ldr r0, [sp, #4]        @ Glyphs a chunk: as U_FWBUF allows (a
        addw r3, r11, #U_FDESC  @ line as wide as two cells: a hex digit
        add r3, r3, r0, lsl #3  @ for 4 pixels), 1 to 60 (->Grob draws
        ldrh r0, [r3]           @ 255 bytes of text at most)
        ldrh r1, [r3, #2]
        mul r4, r0, r1
        lsr r4, r4, #1          @ r4 = a glyph's text
        adds r4, #1
        ldr r1, [r11, #U_FWBUF]
        subs r1, #64
        udiv r0, r1, r4
        cmp r0, #60
        it gt
        movgt r0, #60
        ldr r1, [sp, #4]        @ and as many lines as MaximumShowHeight
        addw r3, r11, #U_FDESC  @ shows (changing it takes DB48x long)
        add r3, r3, r1, lsl #3
        ldrh r1, [r3, #2]
        ldr r2, [r11, #U_FWMAXH]
        udiv r2, r2, r1
        cmp r2, #8              @ (if it shows too few, changed for it)
        blt frn_slow
        cmp r0, r2
        ble frn_n
        mov r0, r2
        ldr r1, [r11, #U_FWMAXH] @ (said only if below DB48x's default)
        cmp r1, #1280
        bhs frn_n
frn_slow:
        movs r1, #1             @ (fewer lines a call, or the setting
        str r1, [r11, #U_FWSLOW] @ changed: slower)
frn_n:
        cmp r0, #1
        blt frn_fail
        str r0, [sp, #16]
        movs r0, #0
        str r0, [sp, #12]
frn_chunk:
        ldr r4, [sp, #12]       @ r4 first, r5 how many
        movw r0, #NGLYPH - 1
        subs r5, r0, r4
        ble frn_box
        ldr r0, [sp, #16]
        cmp r5, r0
        it gt
        movgt r5, r0
        mov r0, r4
        mov r1, r5
        bl fw_text              @ -> r0 = its length, in U_TMP
        mov r1, r0
        addw r0, r11, #U_TMP
        bl push_text
        cmp r0, #0
        bne frn_fail
        ldr r0, [sp, #4]
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r1, [r3, #2]
        mul r1, r1, r5          @ (its height)
        bl fw_eval
        cmp r0, #0              @ Too long, or no memory: half as many
        bne frn_halve
        mov r0, r1
        bl bm_head              @ r6 width   r7 hex   r8 band height
        cmp r0, #0
        beq frn_fail
        mov r6, r0
        mov r7, r2
        udiv r8, r1, r5
        movs r10, #0            @ r10 = line
frn_glyph:
        cmp r10, r5
        bge frn_next
        str r7, [sp, #20]       @ fw_glyph's block: hex, width, first
        str r6, [sp, #24]       @ row, rows to copy, bytes a row, cell
        mul r0, r10, r8         @ width, rows a glyph, where it goes
        str r0, [sp, #28]
        ldr r0, [sp, #4]
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r0, [r3, #4]
        cmp r0, r8
        it gt
        movgt r0, r8
        str r0, [sp, #32]
        ldrh r2, [r3, #6]
        str r2, [sp, #36]
        ldrh r1, [r3]
        str r1, [sp, #40]
        ldrh r1, [r3, #4]
        str r1, [sp, #44]
        mul r1, r1, r2          @ The glyph's place: font + glyph * rows
        add r0, r4, r10         @ * bytes a row
        mul r1, r1, r0
        ldr r0, [sp, #8]
        add r1, r1, r0
        ldr r0, [r11, #U_SCR]
        add r1, r1, r0
        str r1, [sp, #48]
        add r0, sp, #20
        bl fw_glyph             @ -> r0 = its width (in the table after
        ldr r1, [sp, #44]       @ the glyphs: font + rows * bytes *
        ldr r2, [sp, #36]       @ NGLYPH + glyph)
        mul r1, r1, r2
        movw r2, #NGLYPH
        mul r1, r1, r2
        ldr r2, [sp, #8]
        add r1, r1, r2
        ldr r2, [r11, #U_SCR]
        add r1, r1, r2
        add r2, r4, r10
        strb r0, [r1, r2]
        adds r10, #1
        b frn_glyph
frn_next:
        add r4, r4, r5
        str r4, [sp, #12]
        b frn_chunk
frn_halve:
        ldr r0, [sp, #16]
        lsrs r0, r0, #1
        beq frn_fail
        str r0, [sp, #16]
        b frn_chunk
frn_box:
        bl fw_end
        ldr r0, [sp, #4]
        ldr r1, [sp, #8]
        bl fw_box
        movs r0, #0
        b frn_ret
frn_fail:
        bl fw_end
frn_nobuf:
        movs r0, #1
frn_ret:
        ldr r1, [sp]
        mov sp, r1
        pop {r4-r10, pc}
@ fw_glyph: r0 = block (hex, width, first row, rows, bytes a row, cell
@ width, rows a glyph, where): the glyph in the bitmap's rows, its ink
@ in the middle of the cell
@    r4 block   r5 first column   r6 ink width   r7 its place in the
@    cell   r8 row   r10 the row's bits   [sp] column
fw_glyph:
        push {r4-r8, r10, lr}
        sub sp, sp, #4
        mov r4, r0
        ldr r0, [r4]
        ldr r1, [r4, #4]
        ldr r2, [r4, #8]
        ldr r3, [r4, #12]
        bl bm_ink
        movs r6, #0             @ (r6: the width it gets, the result)
        cmp r1, #0
        beq fg_done
        mov r5, r0
        mov r6, r1
        ldr r2, [r4, #20]
        cmp r6, r2
        ble fg_fits
        sub r0, r6, r2          @ Wider: its middle
        add r5, r5, r0, lsr #1
        mov r6, r2
fg_fits:
        sub r7, r2, r6
        lsr r7, r7, #1
        movs r8, #0
fg_row:
        ldr r0, [r4, #12]
        cmp r8, r0
        bge fg_done
        movs r10, #0
        movs r0, #0
        str r0, [sp]
fg_x:
        ldr r3, [sp]
        cmp r3, r6
        bge fg_store
        ldr r0, [r4]
        ldr r1, [r4, #4]
        ldr r2, [r4, #8]
        add r2, r2, r8
        add r3, r3, r5
        bl bm_raw
        ldr r1, [r11, #U_FWBG]
        cmp r0, r1
        beq fg_xnext
        ldr r3, [sp]            @ Bit (cell width - 1 - x)
        ldr r2, [r4, #20]
        add r3, r3, r7
        sub r2, r2, #1
        sub r2, r2, r3
        movs r1, #1
        lsl r1, r1, r2
        orr r10, r10, r1
fg_xnext:
        ldr r3, [sp]
        adds r3, #1
        str r3, [sp]
        b fg_x
fg_store:
        ldr r0, [r4, #28]
        ldr r1, [r4, #16]
        mul r2, r8, r1
        add r0, r0, r2
        cmp r1, #1
        bne fg_st2
        strb r10, [r0]
        b fg_rnext
fg_st2:
        cmp r1, #2
        bne fg_st4
        strh r10, [r0]
        b fg_rnext
fg_st4:
        str r10, [r0]
fg_rnext:
        adds r8, #1
        b fg_row
fg_done:
        mov r0, r6
        add sp, sp, #4
        pop {r4-r8, r10, pc}

@ fw_box: r0 = font, r1 = its place: its last glyph, the box (for
@ characters without a glyph)
fw_box:
        push {r4-r8, lr}
        addw r3, r11, #U_FDESC
        add r3, r3, r0, lsl #3
        ldrh r4, [r3]           @ r4 cell width   r5 rows   r6 bytes a row
        ldrh r5, [r3, #4]
        ldrh r6, [r3, #6]
        mul r0, r5, r6
        movw r2, #NGLYPH - 1
        mul r0, r0, r2
        ldr r2, [r11, #U_SCR]
        add r0, r0, r2
        add r7, r0, r1          @ r7 = the glyph
        movs r0, #1             @ r8 = columns 1 to width - 2: bits 1 to
        sub r1, r4, #1          @ width - 2
        lsl r0, r0, r1
        subs r0, #1
        bic r8, r0, #1
        sub r1, r4, #2          @ (r1: width - 2)
        movs r2, #2             @ rows 2 to rows - 3
fbx_row:
        sub r0, r5, #2
        cmp r2, r0
        bge fbx_done
        mov r3, r8
        sub r0, r5, #3
        cmp r2, #2
        beq fbx_put
        cmp r2, r0
        beq fbx_put
        movs r3, #1             @ Its sides: bits 1 and width - 2
        lsl r3, r3, r1
        orr r3, r3, #2
fbx_put:
        mul r0, r2, r6
        add r0, r0, r7
        cmp r6, #1
        bne fbx_2
        strb r3, [r0]
        b fbx_next
fbx_2:
        cmp r6, #2
        bne fbx_4
        strh r3, [r0]
        b fbx_next
fbx_4:
        str r3, [r0]
fbx_next:
        adds r2, #1
        b fbx_row
fbx_done:
        mul r0, r5, r6          @ Its width, the cell's - 2, in the table
        add r0, r0, r7          @ after the glyphs (the box: the last)
        movw r1, #NGLYPH - 1
        sub r2, r4, #2
        strb r2, [r0, r1]
        pop {r4-r8, pc}

@ fw_text: r0 = first glyph, r1 = how many -> r0 = length of their
@ characters, a line each, in U_TMP
fw_text:
        push {r4-r6, lr}
        mov r4, r0
        add r5, r0, r1
        addw r6, r11, #U_TMP
fwt_loop:
        cmp r4, r5
        bge fwt_done
        mov r0, r4
        bl glyph_cp
        mov r1, r0
        mov r0, r6
        bl utf8_put
        mov r6, r0
        adds r4, #1
        cmp r4, r5
        bge fwt_done
        movs r1, #10
        strb r1, [r6], #1
        b fwt_loop
fwt_done:
        movs r1, #0
        strb r1, [r6]
        addw r0, r11, #U_TMP
        sub r0, r6, r0
        pop {r4-r6, pc}

@ glyph_cp: r0 = glyph -> r0 = its character
glyph_cp:
        cmp r0, #95
        bhs gcp_x
        adds r0, #32
        bx lr
gcp_x:
        sub r0, r0, #95
        ldr r1, =EXTRA_CP
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        ldrh r0, [r1, r0, lsl #1]
        bx lr

@ utf8_put: r0 = where, r1 = character -> r0 = after its UTF-8
utf8_put:
        cmp r1, #0x80
        bhs u8_2
        strb r1, [r0], #1
        bx lr
u8_2:
        cmp r1, #0x800
        bhs u8_3
        lsr r2, r1, #6
        orr r2, r2, #0xC0
        strb r2, [r0], #1
        and r2, r1, #0x3F
        orr r2, r2, #0x80
        strb r2, [r0], #1
        bx lr
u8_3:
        lsr r2, r1, #12
        orr r2, r2, #0xE0
        strb r2, [r0], #1
        lsr r2, r1, #6
        and r2, r2, #0x3F
        orr r2, r2, #0x80
        strb r2, [r0], #1
        and r2, r1, #0x3F
        orr r2, r2, #0x80
        strb r2, [r0], #1
        bx lr

@ scr_grow: r0 = bytes more for the fonts -> r0 = 0 if done: taken from
@ the room to type in (the gap), at least GAPMIN left. What follows the
@ gap (the text after it, EdData.bin's and EdARM.bin's first parts, the
@ fonts) moves down by as much; the fonts' room ends with the scratch.
scr_grow:
        push {r4-r6, lr}
        ldr r1, [r11, #U_NOGROW]
        cmp r1, #0
        bne sg_fail
        adds r0, #3
        bic r4, r0, #3          @ r4 = how much
        ldr r0, [r11, #U_GE]
        ldr r1, [r11, #U_GS]
        sub r0, r0, r1
        sub r0, r0, r4
        movw r1, #GAPMIN
        subs r0, r1, r0         @ Short of GAPMIN by r0: the undo log
        ble sg_gap              @ gives it (its oldest records go), if it
        bl undo_give            @ keeps UNDOMIN
        cmp r0, #0
        bne sg_fail
sg_gap:
        ldr r5, [r11, #U_BUFOFF] @ r5 = what moves: from the gap's end
        ldr r0, [r11, #U_GE]
        add r5, r5, r0
        ldr r2, [r11, #U_SCRN]
        sub r2, r2, r5
        ldr r1, [r11, #U_SCR]
        add r1, r1, r5
        sub r0, r1, r4
        bl memcopy              @ (r0 = to, r1 = from, r2 = count)
        ldr r0, [r11, #U_GE]
        sub r0, r0, r4
        str r0, [r11, #U_GE]
        ldr r0, [r11, #U_CAP]
        sub r0, r0, r4
        str r0, [r11, #U_CAP]
        ldr r0, [r11, #U_DOFF]
        sub r0, r0, r4
        str r0, [r11, #U_DOFF]
        ldr r0, [r11, #U_XOFF]
        sub r0, r0, r4
        str r0, [r11, #U_XOFF]
        ldr r0, [r11, #U_FOFF]
        sub r0, r0, r4
        str r0, [r11, #U_FOFF]
        ldr r0, [r11, #U_FRES]
        add r0, r0, r4
        str r0, [r11, #U_FRES]
        addw r1, r11, #U_FOFS   @ The fonts in memory moved too
        movs r2, #NFONTS
sg_font:
        ldr r0, [r1]
        cmp r0, #0
        it ne
        subne r0, r0, r4
        str r0, [r1], #4
        subs r2, #1
        bne sg_font
        movs r0, #0             @ (what was read into the gap: gone)
        str r0, [r11, #U_XENT]
        str r0, [r11, #U_HDENT]
        ldr r0, [r11, #U_SCR]   @ EdData.bin's and EdARM.bin's pointers
        bl scr_at
        movs r0, #0
        pop {r4-r6, pc}
sg_fail:
        movs r0, #1
        pop {r4-r6, pc}

@ ui_font: the bar font as drawing font -> r0 = row height of the bars
ui_font:
        push {r4, lr}
        ldr r0, [r11, #U_UIF]
        bl set_font
        ldr r0, [r11, #U_UIH]
        pop {r4, pc}

@ list_metrics: while a list is up, its rows and bars use U_LISTF
list_metrics:
        push {r4, lr}
        ldr r0, [r11, #U_LISTF]
        str r0, [r11, #U_UIF]
        bl font_info
        adds r1, #2
        str r1, [r11, #U_UIH]
        pop {r4, pc}

@ menu_font: the menu font as drawing font -> r0 = row height of menus
menu_font:
        push {r4, lr}
        ldr r0, [r11, #U_MENUF]
        bl set_font
        ldr r0, [r11, #U_MENUH]
        pop {r4, pc}

@ ui_metrics: fonts and row heights of the bars and menus for U_UISZ:
@ 0 large (menus Terminus 20, bars Terminus 16: like DB48x), 1 medium
@ (all Terminus 16), 2 small (all Ctrld 10). A row is the font's line + 2.
ui_metrics:
        push {r4, lr}
        ldr r0, [r11, #U_UISZ]  @ Large: menus in Terminus 20; medium:
        movs r1, #UIBIG         @ them too in Terminus 16
        movs r2, #UIBIG + 1
        cmp r0, #0
        it ne
        movne r2, #UIBIG
        str r1, [r11, #U_UIF]
        str r2, [r11, #U_MENUF]
        mov r0, r1
        bl font_info
        adds r1, #2
        str r1, [r11, #U_UIH]
        ldr r0, [r11, #U_MENUF]
        bl font_info
        adds r1, #2
        str r1, [r11, #U_MENUH]
        ldr r0, [r11, #U_BARF]  @ The top bars: the Status bar setting
        cmp r0, #1
        it hi
        movhi r0, #1
        str r0, [r11, #U_TOPF]
        bl font_info
        adds r1, #2
        str r1, [r11, #U_TOPH]
        pop {r4, pc}

@ top_font: the top bars' font as drawing font -> r0 = their height
@ (DB48x's fonts spaced as they are wide)
top_font:
        push {r4, lr}
        ldr r0, [r11, #U_TOPF]
        bl set_font
        movs r0, #1
        str r0, [r11, #D_PROP]
        ldr r0, [r11, #U_TOPH]
        pop {r4, pc}

@ glyph_of: r0 = byte (ASCII) -> r0 = glyph index
glyph_of:
        sub r0, r0, #32
        cmp r0, #95
        it hs
        movhs r0, #NGLYPH - 1   @ The box
        bx lr

@ ----------------------------------------------------------------------------
@  draw_glyph: r0 = x, r1 = y, r2 = glyph index, in the drawing font
@  Black on white (D_INK 0: clears the bits) or white on black (sets
@  them). Only the glyph's own pixels change.
@  r4 glyph rows   r5 rows left   r6 line address   r7 byte   r8 shift
@ ----------------------------------------------------------------------------
draw_glyph:
        push {r4-r8, lr}
        ldr r3, [r11, #D_GW]    @ Wider than the step: centred on it
        ldr r12, [r11, #D_FW]
        subs r12, r3, r12
        it gt
        subgt r0, r0, r12, lsr #1
        mvn r12, #0
        str r12, [r11, #D_MASK]
        cmp r0, #0              @ Left of the screen: its columns from
        bge dg_x                @ x = 0 on
        adds r3, r3, r0
        ble dg_done
        movs r12, #1
        lsl r12, r12, r3
        subs r12, #1
        str r12, [r11, #D_MASK]
        movs r0, #0
dg_x:
        add r4, r0, r3          @ s = 400 - x - width: where the glyph's
        rsbs r4, r4, #400       @ last pixel goes in the bit string
        bge dg_in
        add r12, r4, r3         @ Past the right edge: its pixels that
        cmp r12, #0             @ fit (r8 < 0: each row shifted right)
        ble dg_done
        movs r7, #0
        mov r8, r4
        b dg_at
dg_in:
        lsr r7, r4, #3
        and r8, r4, #7
dg_at:
        ldr r5, [r11, #D_GH]
        mul r3, r2, r5          @ glyph = glyphs + index * rows * bytes
        ldr r2, [r11, #D_GB]    @ (bytes of a row: r3 below)
        mul r3, r3, r2
        ldr r4, [r11, #D_GLY]
        add r4, r4, r3
        mov r3, r2
        cmp r1, #0              @ Above the screen (text sliding up): its
        bge dg_ytop             @ rows from y = 0
        add r5, r5, r1
        cmp r5, #0
        ble dg_done
        mls r4, r1, r3, r4      @ (r4 - y * bytes)
        movs r1, #0
dg_ytop:
        ldr r6, [r11, #U_LCD]
        movs r12, #52           @ (r3 keeps the bytes of a row)
        mla r6, r1, r12, r6
        add r6, r6, r7          @ r6 = first byte touched, row 0
        rsb r12, r1, #240       @ rows on the screen
        cmp r5, r12
        it gt
        movgt r5, r12
        ldr r12, [r11, #D_INK]
        ldr r2, [r11, #U_HEAVY]
dg_row:
        subs r5, #1
        blt dg_done
        cmp r3, #2              @ A row: 1, 2 or 4 bytes
        bhi dg_ld4
        ldrh r0, [r4]
        it lo
        andlo r0, r0, #255
        b dg_ld
dg_ld4:
        ldr r0, [r4]
dg_ld:
        add r4, r4, r3
        ldr lr, [r11, #D_MASK]
        and r0, r0, lr
        cmp r0, #0
        beq dg_next
        cmp r2, #0              @ Heavier: each pixel also on its right
        it ne
        orrne r0, r0, r0, lsr #1
        cmp r8, #0
        bge dg_shl
        rsb r1, r8, #0          @ (cut at the right edge)
        lsr r0, r0, r1
        movs r7, #0
        b dg_bytes
dg_shl:
        rsb r1, r8, #32         @ r7 = the bits shifted past 32 (a row
        lsr r7, r0, r1          @ of 4 bytes), for the 5th byte
        lsl r0, r0, r8
dg_bytes:
        movs r1, #0
dg_byte:
        ldrb lr, [r6, r1]       @ Black: clear the bits; white: set them
        cmp r12, #0
        ite eq
        biceq lr, lr, r0
        orrne lr, lr, r0
        strb lr, [r6, r1]
        adds r1, #1
        lsrs r0, r0, #8
        bne dg_byte
        cmp r7, #0
        beq dg_next
        ldrb lr, [r6, #4]
        cmp r12, #0
        ite eq
        biceq lr, lr, r7
        orrne lr, lr, r7
        strb lr, [r6, #4]
dg_next:
        adds r6, #52
        b dg_row
dg_done:
        pop {r4-r8, pc}

@ ----------------------------------------------------------------------------
@  hspan: r0 = y, r1 = x0, r2 = x1 (included), r3 = 0 white, 1 black,
@  2 invert. Clipped to the screen.
@ ----------------------------------------------------------------------------
hspan:
        push {r4-r8, lr}
        cmp r0, #240
        bhs hs_done
        cmp r1, #0
        it lt
        movlt r1, #0
        movw r12, #399
        cmp r2, r12
        it gt
        movgt r2, r12
        cmp r1, r2
        bgt hs_done
        ldr r4, [r11, #U_LCD]
        movs r5, #52
        mla r4, r0, r5, r4      @ r4 = the line
        sub r5, r12, r2         @ r5 = lowest bit, r6 = highest
        sub r6, r12, r1
        lsr r7, r5, #3          @ r7 = byte
hs_byte:
        movs r0, #0xFF
        lsr r1, r5, #3
        cmp r7, r1
        bne hs_hi
        and r1, r5, #7          @ First byte: from bit lo
        lsl r0, r0, r1
        and r0, r0, #0xFF
hs_hi:
        lsr r1, r6, #3
        cmp r7, r1
        bne hs_apply
        and r1, r6, #7          @ Last byte: up to bit hi
        movs r2, #2
        lsl r2, r2, r1
        subs r2, #1
        and r0, r0, r2
hs_apply:
        ldrb r2, [r4, r7]
        cmp r3, #1
        beq hs_black
        bhi hs_inv
        orr r2, r2, r0
        b hs_store
hs_black:
        bic r2, r2, r0
        b hs_store
hs_inv:
        eor r2, r2, r0
hs_store:
        strb r2, [r4, r7]
        adds r7, #1
        lsr r1, r6, #3
        cmp r7, r1
        bls hs_byte
hs_done:
        pop {r4-r8, pc}

@ rect: r0 = x, r1 = y, r2 = width, r3 = height, r12 = mode (as hspan)
rect:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        add r6, r0, r2
        subs r6, #1             @ r6 = last x
        add r7, r1, r3          @ r7 = end y
        mov r8, r12
rc_loop:
        cmp r5, r7
        bge rc_done
        mov r0, r5
        mov r1, r4
        mov r2, r6
        mov r3, r8
        bl hspan
        adds r5, #1
        b rc_loop
rc_done:
        pop {r4-r8, pc}

@ vdots: r0 = x, r1 = y0, r2 = y1: dotted vertical line (every other
@ pixel black)
vdots:
        movs r3, #0
@ vdots_w: the same, r3 = pixels more to the right (1: 2 pixels wide)
vdots_w:
        push {r4-r7, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
vd_loop:
        cmp r5, r6
        bge vd_done
        mov r0, r5
        mov r1, r4
        add r2, r4, r7
        movs r3, #1
        bl hspan
        adds r5, #2
        b vd_loop
vd_done:
        pop {r4-r7, pc}

@ clear_screen: all white
clear_screen:
        ldr r0, [r11, #U_LCD]
        movs r1, #240
        mvn r2, #0
cs_line:
        movs r3, #50            @ 50 bytes as 25 halfwords (the lines
cs_half:                        @ are only halfword-aligned)
        subs r3, #2
        strh r2, [r0, r3]
        bne cs_half
        adds r0, #52
        subs r1, #1
        bne cs_line
        bx lr

@ clear_band: r0 = y0, r1 = y1: lines y0..y1-1 white
clear_band:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
cb_loop:
        cmp r4, r5
        bge cb_done
        mov r0, r4
        movs r1, #0
        movw r2, #399
        movs r3, #0
        bl hspan
        adds r4, #1
        b cb_loop
cb_done:
        pop {r4-r6, pc}

@ refresh: send the whole screen to the LCD. (What it shows is not the
@ text view render keeps track of, for sliding: render notes it after.)
refresh:
        movs r3, #0
        str r3, [r11, #U_DTOPLN]
        str r3, [r11, #U_SLIDING]
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #FORCED_REFRESH
        bx r3

@ ----------------------------------------------------------------------------
@  Strings, in the drawing font. UTF-8: « and » have glyphs, other
@  characters above 127 show as a box, continuation bytes are skipped.
@ ----------------------------------------------------------------------------
@ draw_str: r0 = x, r1 = y, r2 = zero-terminated text -> r0 = x after it
draw_str:
        mvn r3, #0
@ draw_strn: r0 = x, r1 = y, r2 = text, r3 = at most this many
@ characters -> r0 = x after
draw_strn:
        push {r4-r8, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
ds_loop:
        cmp r7, #0
        beq ds_done
        ldrb r0, [r6], #1
        cmp r0, #0
        beq ds_done
        bl glyph_utf8           @ r0 = glyph, -1 to skip
        cmp r0, #0
        blt ds_loop
        mov r2, r0
        mov r0, r4
        mov r1, r5
        bl glyph_step           @ -> r0 = its step, r1 = its shift left
        mov r8, r0
        cmp r1, r4              @ (not left of the screen)
        it hi
        movhi r1, r4
        ldr r3, [r11, #D_XMAX]  @ (no further than D_XMAX)
        cmp r3, #0
        beq ds_any
        add r12, r4, r8
        cmp r12, r3
        bgt ds_done
ds_any:
        sub r0, r4, r1
        mov r1, r5
        bl draw_glyph
        add r4, r4, r8
        subs r7, #1
        b ds_loop

@ glyph_step: r2 = glyph -> r0 = the step after it, r1 = how far left
@ of x it is drawn (keeps r2): the font's width; narrower (D_STEP), its
@ middle in the middle of the step; spaced as wide as it is (D_PROP,
@ DB48x's fonts: its ink + 1, a space a third of the cell)
glyph_step:
        ldr r0, [r11, #D_PROP]
        cmp r0, #0
        beq gs_step
        ldr r3, [r11, #D_WID]
        cmp r3, #0
        beq gs_step
        ldrb r0, [r3, r2]       @ its ink's width (in the middle of its
        ldr r3, [r11, #D_FW]    @ cell)
        sub r1, r3, r0
        lsr r1, r1, #1
        cmp r0, #0
        ittt eq
        moveq r0, #3
        udiveq r0, r3, r0
        bxeq lr
        adds r0, #1
        bx lr
gs_step:
        ldr r0, [r11, #D_STEP]
        movs r1, #0
        cmp r0, #0
        it eq
        ldreq r0, [r11, #D_FW]
        beq gs_done
        ldr r3, [r11, #D_FW]
        sub r1, r3, r0
        asr r1, r1, #1
gs_done:
        bx lr

@ str_pix: r2 = text -> r0 = its width in pixels, as draw_str draws it
str_pix:
        push {r4-r6, lr}
        mov r6, r2
        movs r4, #0
spx_loop:
        ldrb r0, [r6], #1
        cmp r0, #0
        beq spx_done
        bl glyph_utf8
        cmp r0, #0
        blt spx_loop
        mov r2, r0
        bl glyph_step
        add r4, r4, r0
        b spx_loop
spx_done:
        mov r0, r4
        pop {r4-r6, pc}
ds_done:
        mov r0, r4
        pop {r4-r8, pc}

@ glyph_utf8: r0 = byte, r6 = address of the next byte -> r0 = glyph,
@ or -1 for a byte that is not drawn (continuation byte). A character of
@ 2 or 3 bytes in EXTRA_CP (« » × ÷ and the overlay's key symbols) is
@ glyph 95 on, r6 past it; any other, the box.
glyph_utf8:
        cmp r0, #0x80
        blo glyph_of
        cmp r0, #0xC0
        blo gu_skip
        cmp r0, #0xE0
        blo gu_two
        cmp r0, #0xF0
        bhs gu_box
        and r0, r0, #0x0F       @ 3 bytes
        ldrb r1, [r6]
        and r1, r1, #0x3F
        orr r0, r1, r0, lsl #6
        ldrb r1, [r6, #1]
        and r1, r1, #0x3F
        orr r0, r1, r0, lsl #6
        adds r6, #2
        b gu_look
gu_two:
        and r0, r0, #0x1F
        ldrb r1, [r6]
        and r1, r1, #0x3F
        orr r0, r1, r0, lsl #6
        adds r6, #1
gu_look:
        ldr r1, =EXTRA_CP
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        movs r2, #0
gu_find:
        cmp r2, #NEXTRA
        bge gu_box
        ldrh r3, [r1, r2, lsl #1]
        cmp r3, r0
        beq gu_hit
        adds r2, #1
        b gu_find
gu_hit:
        ldr r1, =EXTRA_GI       @ (its glyph: its own, or another's)
        ldr r3, [r11, #U_BASE]
        add r1, r1, r3
        ldrb r0, [r1, r2]
        bx lr
gu_box:
        movs r0, #NGLYPH - 1
        bx lr
gu_skip:
        mvn r0, #0
        bx lr

@ str_width: r2 = zero-terminated text -> r0 = characters (as drawn)
str_width:
        push {r4-r6, lr}
        mov r6, r2
        movs r4, #0
sw_loop:
        ldrb r0, [r6], #1
        cmp r0, #0
        beq sw_done
        bl glyph_utf8
        cmp r0, #0
        it ge
        addge r4, #1
        b sw_loop
sw_done:
        mov r0, r4
        pop {r4-r6, pc}

@ draw_lbl: r0 = x, r1 = y, r2 = label of a text: draw_str
draw_lbl:
        ldr r12, [r11, #U_BASE]
        add r2, r2, r12
        b draw_str
        .ltorg
