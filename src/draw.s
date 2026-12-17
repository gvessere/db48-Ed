@ ============================================================================
@  Drawing
@ ============================================================================
@  The screen is 400 x 240 pixels, one bit each, 0 = black. Line y is 52
@  bytes at U_LCD + 52 * y (DMCP's buffer: two header bytes come before
@  each line). In a line, pixel x is bit (399 - x) counting from bit 0 of
@  byte 0: byte (399 - x) / 8, bit (399 - x) % 8.

@ ----------------------------------------------------------------------------
@  set_font: r0 = font: drawing font for draw_glyph and the strings
@  font_info: r0 = font -> r0 = width, r1 = line height, r2 = rows of a
@  glyph, r3 = its glyphs
@ ----------------------------------------------------------------------------
set_font:
        push {r4, lr}
        mov r4, r0
        bl font_info
        str r0, [r11, #D_FW]
        str r2, [r11, #D_GH]
        str r3, [r11, #D_GLY]
        ldr r12, [r11, #U_DATA] @ and the bytes of a glyph row: 1 or 2
        cmp r12, #0             @ (the first font without EdData.bin)
        it eq
        moveq r4, #0
        ldr r12, [r11, #U_BASE]
        ldr r1, =FONTS
        add r1, r1, r12
        add r0, r4, r4, lsl #1
        add r1, r1, r0, lsl #2
        ldrh r0, [r1, #6]
        str r0, [r11, #D_GB]
        pop {r4, pc}

font_info:
        ldr r12, [r11, #U_DATA] @ Fonts past the first are in EdData.bin:
        cmp r12, #0             @ without it, the first
        it eq
        moveq r0, #0
        ldr r12, [r11, #U_BASE]
        ldr r3, =FONTS
        add r3, r3, r12
        add r0, r0, r0, lsl #1  @ 12 bytes a font
        add r3, r3, r0, lsl #2
        ldrh r0, [r3]
        ldrh r1, [r3, #2]
        ldrh r2, [r3, #4]
        ldr r3, [r3, #8]        @ (offset of the glyphs: in our code, or
        tst r3, #0x80000000     @ with the top bit in EdData.bin)
        itt ne
        bicne r3, r3, #0x80000000
        ldrne r12, [r11, #U_DATA]
        add r3, r3, r12
        bx lr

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
        ldr r3, [r11, #D_FW]
        add r4, r0, r3          @ s = 400 - x - width: where the glyph's
        rsbs r4, r4, #400       @ last pixel goes in the bit string
        blt dg_done             @ (off the right edge)
        lsr r7, r4, #3
        and r8, r4, #7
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
        ldrh r0, [r4]           @ A row: 1 or 2 bytes
        add r4, r4, r3
        cmp r3, #1
        it eq
        andeq r0, r0, #255
        cmp r0, #0
        beq dg_next
        cmp r2, #0              @ Heavier: each pixel also on its right
        it ne
        orrne r0, r0, r0, lsr #1
        lsl r0, r0, r8
        cmp r12, #0
        bne dg_white
        ldrb r1, [r6]           @ Black: clear the bits, 3 bytes
        bic r1, r1, r0
        strb r1, [r6]
        lsrs r0, r0, #8
        beq dg_next
        ldrb r1, [r6, #1]
        bic r1, r1, r0
        strb r1, [r6, #1]
        lsrs r0, r0, #8
        beq dg_next
        ldrb r1, [r6, #2]
        bic r1, r1, r0
        strb r1, [r6, #2]
        b dg_next
dg_white:
        ldrb r1, [r6]           @ White: set them
        orr r1, r1, r0
        strb r1, [r6]
        lsrs r0, r0, #8
        beq dg_next
        ldrb r1, [r6, #1]
        orr r1, r1, r0
        strb r1, [r6, #1]
        lsrs r0, r0, #8
        beq dg_next
        ldrb r1, [r6, #2]
        orr r1, r1, r0
        strb r1, [r6, #2]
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
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
vd_loop:
        cmp r5, r6
        bge vd_done
        mov r0, r5
        mov r1, r4
        mov r2, r4
        movs r3, #1
        bl hspan
        adds r5, #2
        b vd_loop
vd_done:
        pop {r4-r6, pc}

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
        bl draw_glyph
        ldr r0, [r11, #D_FW]
        add r4, r4, r0
        subs r7, #1
        b ds_loop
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
        add r0, r2, #95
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
