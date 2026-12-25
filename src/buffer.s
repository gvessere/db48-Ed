@ ============================================================================
@  The text: a gap buffer
@ ============================================================================
@  The text is U_CAP bytes at U_BUF with a gap in it: bytes 0..GS-1 are
@  the text before the cursor, GE..CAP-1 the text after it. The cursor is
@  always at the gap, so typing is just a store. Positions ("pos") count
@  text bytes from 0 to the length, ignoring the gap.

@ text_len: -> r0 = length of the text
text_len:
        ldr r0, [r11, #U_CAP]
        ldr r1, [r11, #U_GE]
        ldr r2, [r11, #U_GS]
        subs r0, r0, r1
        adds r0, r0, r2
        bx lr

@ chr: r0 = pos -> r0 = byte there, 0 past the end (r1-r3 kept)
chr:
        push {r1, r2}
        ldr r1, [r11, #U_GS]
        cmp r0, r1
        blo chr_get
        ldr r2, [r11, #U_GE]    @ After the gap: skip it
        subs r2, r2, r1
        adds r0, r0, r2
        ldr r1, [r11, #U_CAP]
        cmp r0, r1
        bhs chr_none
chr_get:
        ldr r1, [r11, #U_BUF]
        ldrb r0, [r1, r0]
        pop {r1, r2}
        bx lr
chr_none:
        movs r0, #0
        pop {r1, r2}
        bx lr

@ move_gap: r0 = pos: put the cursor (the gap) there
move_gap:
        push {r4-r6, lr}
        mov r4, r0
        bl text_len
        cmp r4, r0              @ Not past the end
        it hi
        movhi r4, r0
        cmp r4, #0
        it lt
        movlt r4, #0
        ldr r5, [r11, #U_BUF]
        ldr r1, [r11, #U_GS]
        ldr r2, [r11, #U_GE]
        cmp r4, r1
        beq mg_done
        blo mg_left
@ Right: text GE.. moves down to GS.., (pos - GS) bytes
        subs r3, r4, r1         @ bytes to move
        add r0, r5, r1          @ to GS
        add r1, r5, r2          @ from GE
        add r6, r2, r3          @ new GE
        bl copy_up              @ (r0 = dst < r1 = src, r3 bytes)
        str r4, [r11, #U_GS]
        str r6, [r11, #U_GE]
        b mg_done
@ Left: text pos..GS-1 moves up to end at GE
mg_left:
        subs r3, r1, r4         @ bytes to move
        subs r6, r2, r3         @ new GE
        add r0, r5, r6          @ to new GE
        add r1, r5, r4          @ from pos
        bl copy_down            @ (r0 = dst > r1 = src, r3 bytes)
        str r4, [r11, #U_GS]
        str r6, [r11, #U_GE]
mg_done:
        pop {r4-r6, pc}

@ copy_up: r0 = dst, r1 = src, r3 = bytes, dst below src (forwards)
copy_up:
        cmp r3, #0
        beq cu_done
cu_loop:
        ldrb r2, [r1], #1
        strb r2, [r0], #1
        subs r3, #1
        bne cu_loop
cu_done:
        bx lr

@ copy_down: r0 = dst, r1 = src, r3 = bytes, dst above src (backwards)
copy_down:
        cmp r3, #0
        beq cd_done
        add r0, r0, r3
        add r1, r1, r3
cd_loop:
        ldrb r2, [r1, #-1]!
        strb r2, [r0, #-1]!
        subs r3, #1
        bne cd_loop
cd_done:
        bx lr

@ memcopy: r0 = dst, r1 = src, r2 = bytes, either direction
memcopy:
        mov r3, r2
        cmp r0, r1
        bls copy_up
        b copy_down

@ cursor: -> r0 = cursor position
cursor:
        ldr r0, [r11, #U_GS]
        bx lr

@ ----------------------------------------------------------------------------
@  Lines
@ ----------------------------------------------------------------------------
@ line_start: r0 = pos -> r0 = start of its line
line_start:
        push {r4, lr}
        mov r4, r0
ls_loop:
        cmp r4, #0
        beq ls_done
        subs r0, r4, #1
        bl chr
        cmp r0, #10
        beq ls_done
        subs r4, #1
        b ls_loop
ls_done:
        mov r0, r4
        pop {r4, pc}

@ line_end: r0 = pos -> r0 = position of the newline ending its line,
@ or the length if it is the last line
line_end:
        push {r4-r6, lr}
        mov r4, r0
        bl text_len
        mov r5, r0
le_loop:
        cmp r4, r5
        bhs le_done
        mov r0, r4
        bl chr
        cmp r0, #10
        beq le_done
        adds r4, #1
        b le_loop
le_done:
        mov r0, r4
        pop {r4-r6, pc}

@ next_line: r0 = pos -> r0 = start of the next line, r1 = 1, or
@ r0 = length and r1 = 0 if it is the last line
next_line:
        push {r4, lr}
        bl line_end
        mov r4, r0
        bl text_len
        cmp r4, r0
        bhs nl_last
        adds r0, r4, #1
        movs r1, #1
        pop {r4, pc}
nl_last:
        movs r1, #0
        pop {r4, pc}

@ prev_line: r0 = pos -> r0 = start of the line before its line (0 if
@ it is the first line)
prev_line:
        push {r4, lr}
        bl line_start
        cmp r0, #0
        beq pl_done
        subs r0, #1
        bl line_start
pl_done:
        pop {r4, pc}

@ down_lines: r0 = pos, r1 = n -> r0 = start of the line n lines down
@ (stops at the last line), r1 = lines actually moved
down_lines:
        push {r4-r6, lr}
        mov r5, r1
        movs r6, #0
        bl line_start
        mov r4, r0
dl_loop:
        cmp r6, r5
        bge dl_done
        mov r0, r4
        bl next_line
        cmp r1, #0
        beq dl_done
        mov r4, r0
        adds r6, #1
        b dl_loop
dl_done:
        mov r0, r4
        mov r1, r6
        pop {r4-r6, pc}

@ up_lines: r0 = pos, r1 = n -> r0 = start of the line n lines up
up_lines:
        push {r4-r6, lr}
        mov r5, r1
        bl line_start
        mov r4, r0
ul_loop:
        cmp r5, #0
        ble ul_done
        cmp r4, #0
        beq ul_done
        mov r0, r4
        bl prev_line
        mov r4, r0
        subs r5, #1
        b ul_loop
ul_done:
        mov r0, r4
        pop {r4-r6, pc}

@ count_nl: r0 = from, r1 = to, r2 = limit -> r0 = newlines in
@ [from, to), at most limit. Scans the bytes directly, the part before
@ the gap and the part after it, since this runs over the whole text
@ at every key (the line numbers).
count_nl:
        push {r4-r8, lr}
        mov r6, r2              @ r6 = limit
        movs r3, #0             @ r3 = count
        ldr r4, [r11, #U_GS]
        ldr r5, [r11, #U_BUF]
        ldr r8, [r11, #U_GE]
        sub r8, r8, r4          @ r8 = gap size
        cmp r1, r0
        bls cn_done
        cmp r0, r4              @ Before the gap: [from, min(to, GS))
        bhs cn_after
        cmp r1, r4
        ite lo
        movlo r7, r1
        movhs r7, r4
        add r2, r5, r0          @ r2 = pointer, r7 = end pointer
        add r7, r5, r7
        bl cn_scan
        mov r0, r4
cn_after:
        cmp r0, r1              @ After it: [max(from, GS), to) + gap
        bhs cn_done
        add r2, r5, r0
        add r2, r2, r8
        add r7, r5, r1
        add r7, r7, r8
        bl cn_scan
cn_done:
        cmp r3, r6
        it hi
        movhi r3, r6
        mov r0, r3
        pop {r4-r8, pc}
@ cn_scan: count the newlines from r2 to r7 into r3, stop at r6
cn_scan:
        cmp r2, r7
        bhs cns_done
cns_loop:
        ldrb r12, [r2], #1
        cmp r12, #10
        bne cns_next
        adds r3, #1
        cmp r3, r6
        bhs cns_done
cns_next:
        cmp r2, r7
        blo cns_loop
cns_done:
        bx lr

@ col_of: r0 = pos -> r0 = its column (tabs to multiples of 8, UTF-8
@ continuation bytes take no room)
col_of:
        push {r4-r6, lr}
        mov r5, r0
        bl line_start
        mov r4, r0
        movs r3, #0
co_loop:
        cmp r4, r5
        bhs co_done
        mov r0, r4
        bl chr
        adds r4, #1
        cmp r0, #9
        beq co_tab
        and r0, r0, #0xC0
        cmp r0, #0x80
        it ne
        addne r3, #1
        b co_loop
co_tab:
        add r3, r3, #8
        bic r3, r3, #7
        b co_loop
co_done:
        mov r0, r3
        pop {r4-r6, pc}

@ pos_at_col: r0 = line start, r1 = column -> r0 = position on that line
@ at that column or before (or the line end)
pos_at_col:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        movs r6, #0             @ column of r4
pc_loop:
        mov r0, r4
        bl chr
        cmp r0, #10
        beq pc_done
        cmp r0, #0
        beq pc_end
        cmp r0, #9
        bne pc_ch
        add r1, r6, #8          @ Tab: next stop
        bic r1, r1, #7
        b pc_next
pc_ch:
        and r1, r0, #0xC0
        cmp r1, #0x80
        beq pc_cont
        adds r1, r6, #1
pc_next:
        cmp r6, r5              @ This character starts at the column:
        bge pc_done             @ stop here
        cmp r1, r5              @ It covers the column (a tab): stop
        bgt pc_done
        mov r6, r1
pc_cont:
        adds r4, #1
        b pc_loop
pc_end:
        bl text_len             @ (0 is also the end of the text)
        cmp r4, r0
        blo pc_cont
pc_done:
        mov r0, r4
        pop {r4-r6, pc}

@ skip_cont: r0 = pos -> r0 = pos moved back to the start of a UTF-8
@ character (over continuation bytes)
skip_cont:
        push {r4, lr}
        mov r4, r0
sc_loop:
        cmp r4, #0
        beq sc_done
        mov r0, r4
        bl chr
        and r0, r0, #0xC0
        cmp r0, #0x80
        bne sc_done
        subs r4, #1
        b sc_loop
sc_done:
        mov r0, r4
        pop {r4, pc}

@ is_word: r0 = byte -> r0 = 1 if it can be part of a name
@ (letters, digits, _ . $)
is_word:
        cmp r0, #'_'
        beq iw_yes
        cmp r0, #'.'
        beq iw_yes
        cmp r0, #'$'
        beq iw_yes
        sub r1, r0, #'0'
        cmp r1, #10
        blo iw_yes
        orr r1, r0, #0x20
        sub r1, r1, #'a'
        cmp r1, #26
        blo iw_yes
        cmp r0, #0x80           @ UTF-8 letters count too
        bhs iw_yes
        movs r0, #0
        bx lr
iw_yes:
        movs r0, #1
        bx lr

@ word_at: r0 = pos -> r0 = start, r1 = end of the name around pos
@ (or just before it), r0 = r1 if none
word_at:
        push {r4-r6, lr}
        mov r4, r0
        bl chr
        bl is_word
        cmp r0, #0
        bne wa_back
        cmp r4, #0              @ Not on a name: just after one?
        beq wa_none
        subs r0, r4, #1
        bl chr
        bl is_word
        cmp r0, #0
        beq wa_none
        subs r4, #1
wa_back:
        mov r5, r4              @ Back to its start
wa_bl:
        cmp r5, #0
        beq wa_fwd
        subs r0, r5, #1
        bl chr
        bl is_word
        cmp r0, #0
        beq wa_fwd
        subs r5, #1
        b wa_bl
wa_fwd:
        mov r6, r4              @ And on to its end
wa_fl:
        mov r0, r6
        bl chr
        cmp r0, #0
        beq wa_done
        bl is_word
        cmp r0, #0
        beq wa_done
        adds r6, #1
        b wa_fl
wa_done:
        mov r0, r5
        mov r1, r6
        pop {r4-r6, pc}
wa_none:
        mov r0, r4
        mov r1, r4
        pop {r4-r6, pc}

@ word_before: -> r0 = start of the name just before the cursor, r1 =
@ the cursor (r0 = r1 if the cursor does not follow a name)
word_before:
        push {r4-r6, lr}
        bl cursor
        mov r5, r0
        mov r4, r0
wb_loop:
        cmp r4, #0
        beq wb_done
        subs r0, r4, #1
        bl chr
        bl is_word
        cmp r0, #0
        beq wb_done
        subs r4, #1
        b wb_loop
wb_done:
        mov r0, r4
        mov r1, r5
        pop {r4-r6, pc}

@ copy_text: r0 = dst, r1 = from, r2 = to: copy text [from, to) out
copy_text:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
ct_loop:
        cmp r5, r6
        bhs ct_done
        mov r0, r5
        bl chr
        strb r0, [r4], #1
        adds r5, #1
        b ct_loop
ct_done:
        pop {r4-r6, pc}
        .ltorg

@ ============================================================================
@  Changing the text
@ ============================================================================
@  ins_raw and del_raw change the text; insert and delete also keep the
@  undo log, the history and the screen up to date.

@ ins_raw: r0 = pos, r1 = bytes, r2 = count -> r0 = 1 done, 0 no room
ins_raw:
        push {r4-r6, lr}
        mov r5, r1
        mov r6, r2
        ldr r1, [r11, #U_GE]
        ldr r2, [r11, #U_GS]
        subs r1, r1, r2
        cmp r1, r6
        blo ir_full
        bl move_gap
        ldr r4, [r11, #U_BUF]
        ldr r0, [r11, #U_GS]
        add r0, r4, r0
        mov r1, r5
        mov r2, r6
        bl memcopy
        mov r0, r5              @ Newlines added: the counts kept
        mov r1, r6
        bl nl_bytes
        mov r1, r0
        ldr r0, [r11, #U_GS]
        bl nl_changed
        ldr r0, [r11, #U_GS]
        add r0, r0, r6
        str r0, [r11, #U_GS]
        movs r0, #1
        pop {r4-r6, pc}
ir_full:
        movs r0, #0
        pop {r4-r6, pc}

@ del_raw: r0 = pos, r1 = count: delete [pos, pos + count)
del_raw:
        push {r4, lr}
        mov r4, r1
        bl move_gap
        ldr r0, [r11, #U_GE]
        add r0, r0, r4
        ldr r1, [r11, #U_CAP]
        cmp r0, r1
        it hi
        movhi r0, r1
        push {r0}
        ldr r1, [r11, #U_GE]    @ Newlines taken out: the counts kept
        sub r1, r0, r1
        ldr r0, [r11, #U_BUF]
        ldr r2, [r11, #U_GE]
        add r0, r0, r2
        bl nl_bytes
        rsb r1, r0, #0
        ldr r0, [r11, #U_GS]
        bl nl_changed
        pop {r0}
        str r0, [r11, #U_GE]
        pop {r4, pc}

@ nl_bytes: r0 = bytes, r1 = count -> r0 = newlines among them
nl_bytes:
        movs r2, #0
nlb_loop:
        subs r1, #1
        bmi nlb_done
        ldrb r3, [r0], #1
        cmp r3, #10
        it eq
        addeq r2, #1
        b nlb_loop
nlb_done:
        mov r0, r2
        bx lr

@ nl_changed: r0 = where the text changed, r1 = newlines added (or taken
@ out, negative): the line counts follow (the cache of the cursor's
@ line holds only if the change is at or after it)
nl_changed:
        ldr r2, [r11, #U_NLINES]
        cmp r2, #0
        beq nlc_cache
        add r2, r2, r1
        str r2, [r11, #U_NLINES]
nlc_cache:
        ldr r2, [r11, #U_LCPOS]
        cmp r2, #0
        beq nlc_done
        subs r2, #1
        cmp r0, r2
        bhs nlc_done
        movs r2, #0
        str r2, [r11, #U_LCPOS]
nlc_done:
        bx lr

@ nl_reset: a new text: the line counts start again (r12 only)
nl_reset:
        movs r12, #0
        str r12, [r11, #U_NLINES]
        str r12, [r11, #U_LCPOS]
        bx lr

@ insert: r0 = pos, r1 = bytes, r2 = count -> r0 = 1 done, 0 no room
@ (cursor after the inserted text)
insert:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        bl ins_raw
        cmp r0, #0
        beq in_full
        movs r0, #1             @ Log it: insert
        mov r1, r4
        mov r2, r6
        mov r3, r5
        bl undo_log
        mov r0, r4
        mov r1, r6
        bl edited
        movs r0, #1
        pop {r4-r6, pc}
in_full:
        bl msg_full
        movs r0, #0
        pop {r4-r6, pc}

@ delete: r0 = pos, r1 = count (cursor left at pos)
delete:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        bl text_len             @ Not past the end
        add r1, r4, r5
        cmp r1, r0
        it hi
        subhi r5, r0, r4
        cmp r5, #0
        ble de_done
        mov r0, r4              @ The bytes go to the undo log first:
        bl move_gap             @ they are just after the gap
        ldr r3, [r11, #U_BUF]
        ldr r0, [r11, #U_GE]
        add r3, r3, r0
        movs r0, #2
        mov r1, r4
        mov r2, r5
        bl undo_log
        mov r0, r4
        mov r1, r5
        bl del_raw
        mov r0, r4
        rsb r1, r5, #0
        bl edited
de_done:
        pop {r4-r6, pc}

@ edited: r0 = pos, r1 = bytes inserted (< 0: deleted) there
@ Moves the positions kept after pos (history, top line), marks the
@ text changed and not built.
edited:
        push {r4-r6, lr}
        mov r4, r0
        mov r5, r1
        movs r0, #0             @ No selection after a change
        str r0, [r11, #U_MARK]
        movs r0, #1
        str r0, [r11, #U_DIRTY]
        str r0, [r11, #U_BDIRTY]
        bl now_ms
        str r0, [r11, #U_TKEY]
        mvn r0, #0
        str r0, [r11, #U_GOAL]
        addw r0, r11, #U_HIST   @ History positions
        movs r6, #0
ed_hist:
        ldr r1, [r11, #U_HN]
        cmp r6, r1
        bge ed_top
        ldr r1, [r0, r6, lsl #2]
        bl ed_adjust
        str r1, [r0, r6, lsl #2]
        adds r6, #1
        b ed_hist
ed_top:
        ldr r1, [r11, #U_TOP]
        bl ed_adjust
        mov r0, r1
        bl line_start
        str r0, [r11, #U_TOP]
        pop {r4-r6, pc}
@ r1 = a position: moved by the edit at r4 of r5 bytes
ed_adjust:
        cmp r1, r4
        it ls
        bxls lr
        cmp r5, #0
        blt ea_del
        add r1, r1, r5
        bx lr
ea_del:
        sub r2, r4, r5          @ end of the deleted part
        cmp r1, r2
        ite hs
        addhs r1, r1, r5        @ after it: moves back
        movlo r1, r4            @ inside it: to where it was
        bx lr

@ ----------------------------------------------------------------------------
@  Undo log
@ ----------------------------------------------------------------------------
@  Records at S_UNDO, oldest first: kind (1 byte: 1 insert, 2 delete),
@  position (4 bytes), n (2 bytes), the n bytes, n again (2 bytes) so
@  that the log can be read backwards. U_UPOS is the end of the records
@  done: undo goes back from there, redo forwards. A new change drops
@  the records after U_UPOS. The log takes the memory left when the
@  text is opened, so it usually goes back to the start of the session;
@  when it is full the oldest records go.
@  Typing extends the last record while U_UMERGE is set (cleared by any
@  command that is not typing), up to 64 bytes.

        .equ UMERGEMAX, 64

@ undo_log: r0 = kind, r1 = pos, r2 = count, r3 = bytes
undo_log:
        push {r4-r8, r10, r11, lr}
        mov r4, r0
        mov r5, r1
        mov r6, r2
        mov r7, r3
        ldr r0, [r11, #U_UGRP]  @ In a group: its first record new, the
        cmp r0, #1              @ others marked joined (kind + 0x80)
        bne ul_g2
        movs r0, #2
        str r0, [r11, #U_UGRP]
        movs r0, #0
        str r0, [r11, #U_UMERGE]
        b ul_nogrp
ul_g2:
        cmp r0, #2
        it eq
        orreq r4, r4, #0x80
ul_nogrp:
        ldr r8, [r11, #U_SCR]
        movw r12, #S_UNDO     @ r8 = the log
        add r8, r8, r12
        ldr r0, [r11, #U_UPOS]  @ Forget what was undone
        str r0, [r11, #U_ULEN]
        ldr r1, [r11, #U_UNDOSZ] @ Too big for the log (or for n): forget
        subs r1, #9             @ it all
        cmp r6, r1
        bhi ug_reset
        cmp r6, #0x10000
        bhs ug_reset
        ldr r1, [r11, #U_UMERGE]
        cmp r1, #0
        beq ug_new
        cmp r0, #0
        beq ug_new
        cmp r6, #1              @ Merge only single bytes
        bne ug_new
        sub r0, r0, #2
        ldrh r1, [r8, r0]       @ (unaligned: n of the last record)
        subs r0, r0, r1         @ r0 = its bytes
        sub r10, r0, #7         @ r10 = its start
        ldrb r2, [r8, r10]      @ Same kind?
        cmp r2, r4
        bne ug_new
        cmp r1, #UMERGEMAX
        bhs ug_new
        add r12, r8, r10
        ldr r3, [r12, #1]       @ its position
        cmp r4, #1
        bne ug_mdel
        add r2, r3, r1          @ Insert right after it: append
        cmp r2, r5
        bne ug_new
        ldrb r12, [r7]          @ A newline ends the record
        cmp r12, #10
        beq ug_new
        b ug_append
ug_mdel:
        cmp r3, r5              @ Delete at the same place: append
        beq ug_append
        add r2, r5, #1          @ Delete just before: prepend
        cmp r2, r3
        bne ug_new
        bl ul_room1
        cmp r0, #0
        beq ug_new
        ldr r0, [r11, #U_ULEN]  @ Move the bytes and n up by one
        sub r2, r0, r10         @ (r10 = record start)
        sub r2, r2, #7          @ bytes + 2
        add r0, r8, r10
        adds r0, #7             @ first byte
        add r1, r0, #1
        push {r0}
        mov r3, r2
        mov r12, r0
        mov r0, r1
        mov r1, r12
        bl copy_down            @ (dst = src + 1)
        pop {r0}
        ldrb r1, [r7]
        strb r1, [r0]
        add r12, r8, r10
        str r5, [r12, #1]       @ new position
        b ug_grow
ug_append:
        bl ul_room1
        cmp r0, #0
        beq ug_new
        ldr r0, [r11, #U_ULEN]  @ The byte where n was, n after it
        subs r0, #2
        ldrb r1, [r7]
        strb r1, [r8, r0]
ug_grow:
        add r12, r8, r10        @ n + 1 in the header and at the end
        ldrh r1, [r12, #5]
        adds r1, #1
        strh r1, [r12, #5]
        ldr r0, [r11, #U_ULEN]  @ (the new n goes 1 byte further)
        subs r0, #1
        strh r1, [r8, r0]
        adds r0, #2
        str r0, [r11, #U_ULEN]
        str r0, [r11, #U_UPOS]
        b ug_done
ug_new:
        add r0, r6, #9          @ Room for a new record
        bl ul_room
        ldr r0, [r11, #U_ULEN]
        add r10, r8, r0
        strb r4, [r10]
        str r5, [r10, #1]
        strh r6, [r10, #5]
        add r0, r10, #7
        mov r1, r7
        mov r2, r6
        bl memcopy
        add r0, r10, #7
        add r0, r0, r6
        strh r6, [r0]
        ldr r0, [r11, #U_ULEN]
        add r0, r0, r6
        adds r0, #9
        str r0, [r11, #U_ULEN]
        str r0, [r11, #U_UPOS]
ug_done:
        movs r0, #1
        str r0, [r11, #U_UMERGE]
        pop {r4-r8, r10, r11, pc}
ug_reset:
        movs r0, #0
        str r0, [r11, #U_ULEN]
        str r0, [r11, #U_UPOS]
        str r0, [r11, #U_UMERGE]
        pop {r4-r8, r10, r11, pc}

@ ul_room1: -> r0 = 1 if one more byte fits in the log
ul_room1:
        ldr r0, [r11, #U_ULEN]
        ldr r1, [r11, #U_UNDOSZ]
        cmp r0, r1
        ite lo
        movlo r0, #1
        movhs r0, #0
        bx lr

@ ul_room: r0 = bytes needed: drop the oldest records until they fit
ul_room:
        push {r4-r6, lr}
        mov r4, r0
        ldr r5, [r11, #U_SCR]
        movw r12, #S_UNDO
        add r5, r5, r12
urm_loop:
        ldr r0, [r11, #U_ULEN]
        add r1, r0, r4
        ldr r2, [r11, #U_UNDOSZ]
        cmp r1, r2
        bls urm_done
        ldrh r6, [r5, #5]       @ The first record: 9 + n bytes
        adds r6, #9
        cmp r6, r0
        bhi urm_all
        mov r1, r5              @ Move the rest down
        add r1, r1, r6
        sub r2, r0, r6
        mov r0, r5
        bl memcopy
        ldr r0, [r11, #U_ULEN]
        subs r0, r0, r6
        str r0, [r11, #U_ULEN]
        ldr r0, [r11, #U_UPOS]
        subs r0, r0, r6
        it lt
        movlt r0, #0
        str r0, [r11, #U_UPOS]
        b urm_loop
urm_all:
        movs r0, #0
        str r0, [r11, #U_ULEN]
        str r0, [r11, #U_UPOS]
urm_done:
        pop {r4-r6, pc}

@ undo_give: r0 = bytes the gap needs -> r0 = 0 if the undo log gave
@ them (rounded up to 4; its oldest records dropped, the text before the
@ gap moved down), 1 if it would keep less than UNDOMIN
undo_give:
        push {r4-r6, lr}
        adds r0, #3
        bic r4, r0, #3          @ r4 = how much
        ldr r0, [r11, #U_UNDOSZ]
        sub r0, r0, r4
        movw r1, #UNDOMIN
        cmp r0, r1
        blt ugv_no
        mov r0, r4
        bl ul_room              @ (the log's end clear of it)
        ldr r0, [r11, #U_UNDOSZ]
        sub r0, r0, r4
        str r0, [r11, #U_UNDOSZ]
        ldr r5, [r11, #U_BUFOFF] @ The text before the gap moves down
        ldr r1, [r11, #U_SCR]
        add r1, r1, r5
        sub r0, r1, r4
        ldr r2, [r11, #U_GS]
        bl memcopy              @ (r0 = to, r1 = from, r2 = count)
        sub r5, r5, r4
        str r5, [r11, #U_BUFOFF]
        ldr r0, [r11, #U_SCR]
        add r0, r0, r5
        str r0, [r11, #U_BUF]
        ldr r0, [r11, #U_GE]    @ (what follows the gap stays: its
        add r0, r0, r4          @ offsets in the buffer grow)
        str r0, [r11, #U_GE]
        ldr r0, [r11, #U_CAP]
        add r0, r0, r4
        str r0, [r11, #U_CAP]
        movs r0, #0
        pop {r4-r6, pc}
ugv_no:
        movs r0, #1
        pop {r4-r6, pc}

@ cmd_undo: take back the last change
cmd_undo:
        push {r4-r8, lr}
        ldr r0, [r11, #U_UPOS]
        cmp r0, #0
        beq cu_none
cu_again:
        ldr r4, [r11, #U_SCR]
        movw r12, #S_UNDO
        add r4, r4, r12
        sub r1, r0, #2
        ldrh r1, [r4, r1]       @ n of the last record done
        sub r0, r0, #9
        subs r0, r0, r1         @ its start
        str r0, [r11, #U_UPOS]
        add r4, r4, r0
        ldrb r5, [r4]           @ kind
        and r8, r5, #0x80       @ (joined to the one before)
        and r5, r5, #0x7F
        ldr r6, [r4, #1]        @ position
        ldrh r7, [r4, #5]       @ n
        cmp r5, #1
        bne cu_reins
        mov r0, r6              @ It was an insert: delete it
        mov r1, r7
        bl del_raw
        mov r0, r6
        rsb r1, r7, #0
        b cu_end
cu_reins:
        mov r0, r6              @ It was a delete: insert it back
        add r1, r4, #7
        mov r2, r7
        bl ins_raw
        mov r0, r6
        bl move_gap             @ (cursor where the text was)
        mov r0, r6
        mov r1, r7
cu_end:
        bl edited
        movs r0, #0
        str r0, [r11, #U_UMERGE]
        cmp r8, #0              @ Joined: the one before too
        beq cu_out
        ldr r0, [r11, #U_UPOS]
        cmp r0, #0
        bne cu_again
cu_out:
        pop {r4-r8, pc}
cu_none:
        bl msg_noundo
        pop {r4-r8, pc}

@ cmd_redo: make the last change taken back again
cmd_redo:
        push {r4-r8, lr}
        ldr r0, [r11, #U_UPOS]
        ldr r1, [r11, #U_ULEN]
        cmp r0, r1
        bhs cr_none
cr_again:
        ldr r4, [r11, #U_SCR]
        movw r12, #S_UNDO
        add r4, r4, r12
        add r4, r4, r0
        ldrb r5, [r4]
        and r5, r5, #0x7F
        ldr r6, [r4, #1]
        ldrh r7, [r4, #5]
        add r0, r0, r7
        adds r0, #9
        str r0, [r11, #U_UPOS]
        cmp r5, #1
        bne cr_del
        mov r0, r6
        add r1, r4, #7
        mov r2, r7
        bl ins_raw
        mov r0, r6
        mov r1, r7
        b cr_end
cr_del:
        mov r0, r6
        mov r1, r7
        bl del_raw
        mov r0, r6
        rsb r1, r7, #0
cr_end:
        bl edited
        movs r0, #0
        str r0, [r11, #U_UMERGE]
        ldr r0, [r11, #U_UPOS]  @ The next one joined to it: it too
        ldr r1, [r11, #U_ULEN]
        cmp r0, r1
        bhs cr_out
        ldr r4, [r11, #U_SCR]
        movw r12, #S_UNDO
        add r4, r4, r12
        ldrb r1, [r4, r0]
        tst r1, #0x80
        bne cr_again
cr_out:
        pop {r4-r8, pc}
cr_none:
        bl msg_noredo
        pop {r4-r8, pc}
        .ltorg
