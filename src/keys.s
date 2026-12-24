@ ============================================================================
@  Keys
@ ============================================================================
@  DMCP's key_pop gives a key code (1..43, see head.s) when a key goes
@  down and 0 when it comes up. The editor repeats some commands while
@  their key is held (arrows, delete, undo: CMD_REP), and builds the
@  text when no key comes for a while after a change (auto build).


@ ----------------------------------------------------------------------------
@  wait_key: -> r0 = key, or 0 when it is time to build
@ ----------------------------------------------------------------------------
wait_key:
        push {r4-r6, lr}
        ldr r0, [r11, #U_KNEXT] @ A key that came while a menu key was
        cmp r0, #0              @ held (its command ran first)
        beq wk_noknext
        movs r1, #0
        str r1, [r11, #U_KNEXT]
        pop {r4-r6, pc}
wk_noknext:
        ldr r4, [r11, #U_HELD]  @ A key held down: repeat it until it
        cmp r4, #0              @ comes up
        beq wk_normal
        bl now_ms
        mov r5, r0
        ldr r6, [r11, #U_REPN]  @ r6 = ms before it repeats: the first
        cmp r6, #0              @ time, then each next (Settings)
        ldr r1, =REPD_MS
        ldr r0, [r11, #U_REPD]
        beq wk_rtab
        ldr r1, =REPR_MS
        ldr r0, [r11, #U_REPR]
wk_rtab:
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        ldrh r6, [r1, r0, lsl #1]
wk_held:
        bl key_ready
        cmp r0, #0
        beq wk_htime
        bl key_pop
        cmp r0, #0
        beq wk_up               @ It came up
        cmp r0, #44
        bgt wk_held
        movs r1, #0             @ Another key
        str r1, [r11, #U_HELD]
        str r1, [r11, #U_REPN]
        bl wk_menu              @ (a menu key held: it comes up first)
        pop {r4-r6, pc}
wk_up:
        movs r0, #0
        str r0, [r11, #U_HELD]
        str r0, [r11, #U_REPN]
        bl wk_menu
        cmp r0, #0
        beq wk_normal
        pop {r4-r6, pc}

@ wk_menu: r0 = the next key (0: none) -> r0 = K_MREL if a menu key was
@ down (the key kept for the next wait_key), else r0
wk_menu:
        ldr r1, [r11, #U_MPCMD]
        ldr r2, [r11, #U_MSHOW]
        orrs r1, r1, r2
        it eq
        bxeq lr
        str r0, [r11, #U_KNEXT]
        movs r0, #K_MREL
        bx lr
wk_htime:
        ldr r0, [r11, #U_REPN]  @ Repeating while the text slides: the
        cmp r0, #0              @ next when the slide is nearly there
        beq wk_hclock           @ (the scrolling speed sets the pace)
        ldr r0, [r11, #U_SLIDING]
        cmp r0, #0
        beq wk_hclock
        ldr r0, [r11, #U_TPIX]
        ldr r1, [r11, #U_VPIX]
        subs r0, r0, r1
        it lt
        rsblt r0, r0, #0
        ldr r1, [r11, #L_FH]
        cmp r0, r1, lsr #1
        bls wk_repeat
        movs r0, #5
        bl idle_ms
        b wk_held
wk_hclock:
        bl now_ms
        subs r0, r0, r5
        cmp r0, r6
        bhs wk_repeat
        movs r0, #5             @ (or a step of the slide)
        bl idle_ms
        b wk_held
wk_repeat:
        bl now_ms               @ The speed of held up/down: 1 at first,
        ldr r1, [r11, #U_REPN]  @ then 1 + (t / ACC_MS)^2 (t: ms it has
        cmp r1, #0              @ repeated), at most ACC_MAX
        bne wkr_on
        str r0, [r11, #U_HT0]
        movs r1, #1
        str r1, [r11, #U_REPN]
        str r1, [r11, #U_SPEEDX]
        mov r0, r4
        pop {r4-r6, pc}
wkr_on:
        adds r1, #1
        str r1, [r11, #U_REPN]
        cmp r4, #K_LEFT         @ Only the arrows ◀ ▶ speed up (8 and 2
        beq wkr_fast            @ keep an even pace)
        cmp r4, #K_RIGHT
        beq wkr_fast
        movs r0, #1
        str r0, [r11, #U_SPEEDX]
        mov r0, r4
        pop {r4-r6, pc}
wkr_fast:
        ldr r1, [r11, #U_HT0]
        subs r0, r0, r1
        movw r1, #ACC_TMAX
        cmp r0, r1
        it hi
        movhi r0, r1
        mul r0, r0, r0
        ldr r1, =ACC_MS2
        udiv r0, r0, r1
        adds r0, #1
        cmp r0, #ACC_MAX
        it hi
        movhi r0, #ACC_MAX
        str r0, [r11, #U_SPEEDX]
        mov r0, r4
        pop {r4-r6, pc}

wk_normal:
        movs r0, #0
        str r0, [r11, #U_REPN]
        ldr r0, [r11, #U_MARQAT] @ A list row scrolling: 0 at its next step
        cmp r0, #0
        bne wk_mpoll
        ldr r0, [r11, #U_BDIRTY] @ Build pending? Then wait with a timeout
        cmp r0, #0
        beq wk_sleep
        ldr r0, [r11, #U_AUTOB]
        cmp r0, #0
        beq wk_sleep
        ldr r0, [r11, #U_LANG]  @ (assembly and RPL only)
        cmp r0, #1
        it ne
        cmpne r0, #4
        bne wk_sleep
wk_poll:
        bl key_ready
        cmp r0, #0
        bne wk_pop
        bl now_ms
        ldr r1, [r11, #U_TKEY]
        subs r0, r0, r1
        ldr r1, =BDLY_MS        @ (how long: Settings)
        ldr r2, [r11, #U_BASE]
        add r1, r1, r2
        ldr r2, [r11, #U_BDLY]
        ldrh r1, [r1, r2, lsl #1]
        cmp r0, r1
        bhs wk_build
        movs r0, #20
        bl idle_ms
        b wk_poll
wk_build:
        movs r0, #0
        pop {r4-r6, pc}
wk_mpoll:
        bl key_ready
        cmp r0, #0
        bne wk_pop
        bl now_ms
        ldr r1, [r11, #U_MARQAT]
        subs r0, r0, r1
        bpl wk_build
        movs r0, #20
        bl idle_ms
        b wk_mpoll
wk_sleep:
        ldr r0, [r11, #U_SLIDING] @ Sliding: steps until a key comes
        cmp r0, #0
        beq wk_power
        bl key_ready
        cmp r0, #0
        bne wk_pop
        bl slide_step
        b wk_sleep
wk_power:
        bl power_wait
wk_pop:
        bl key_pop
        cmp r0, #0
        ble wk_normal
        cmp r0, #44
        bgt wk_normal
        mov r4, r0
        bl now_ms
        str r0, [r11, #U_TKEY]
        mov r0, r4
        pop {r4-r6, pc}

@ idle_ms: r0 = milliseconds to wait, or less: a step of the slide
idle_ms:
        ldr r1, [r11, #U_SLIDING]
        cmp r1, #0
        beq delay_ms
        b slide_step

@ wait_key_plain: -> r0 = next key, no repeat, no build
wait_key_plain:
        push {r4, lr}
wkp_loop:
        bl power_wait
        bl key_pop
        cmp r0, #0
        ble wkp_loop
        cmp r0, #44
        bgt wkp_loop
        pop {r4, pc}

key_ready:                      @ -> r0 = 1 if a key event is waiting
        ldr r0, [r11, #U_KQN]   @ (kept ones first)
        cmp r0, #0
        it ne
        movne r0, #1
        it ne
        bxne lr
        push {r4, lr}
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_EMPTY
        blx r3
        eor r0, r0, #1
        pop {r4, pc}

key_pop:                        @ -> r0 = next key event (kept ones first)
        ldr r0, [r11, #U_KQN]
        cmp r0, #0
        beq kp_dmcp
        addw r1, r11, #U_KQ
        ldrb r2, [r1]           @ The first, the rest moves down
        subs r0, #1
        str r0, [r11, #U_KQN]
kp_shift:
        cmp r0, #0
        beq kp_done
        ldrb r3, [r1, #1]
        strb r3, [r1], #1
        subs r0, #1
        b kp_shift
kp_done:
        mov r0, r2
        bx lr
kp_dmcp:
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_POP
        bx r3

@ keep_keys: take the key events waiting in DMCP's queue into U_KQ.
@ Called before each Evaluate: while DB48x runs RPL it looks at the
@ keyboard (program::interrupted), throws keys away, and EXIT would halt
@ the program running (the Ed loop around us).
keep_keys:
        push {r4, lr}
kk_loop:
        ldr r4, [r11, #U_KQN]
        cmp r4, #KQMAX
        bge kk_done
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        bne kk_done
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_POP
        blx r3
        addw r1, r11, #U_KQ
        strb r0, [r1, r4]
        adds r4, #1
        str r4, [r11, #U_KQN]
        b kk_loop
kk_done:
        pop {r4, pc}

@ quiet_keys: before leaving, take every key until none comes for QUIET
@ ms (QUIETMAX at most). Leaving is often a burst of EXIT taps: a key
@ still waiting when we return is seen by DB48x while the Ed program
@ ends, and EXIT there halts it (its flag stays on the stack).
        .equ QUIET, 300
        .equ QUIETMAX, 1500
@ Only when quitting (U_EXIT 1 or 4): starting again or running a program,
@ the keys typed just after are wanted, so only what waits now goes.
quiet_keys:
        push {r4-r6, lr}
        movs r0, #0             @ The keys kept for us are dropped too
        str r0, [r11, #U_KQN]
        ldr r0, [r11, #U_EXIT]
        cmp r0, #1
        beq qk_quit
        cmp r0, #4
        beq qk_quit
qk_drop:
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        bne qk_done
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_POP
        blx r3
        b qk_drop
qk_quit:
        bl now_ms
        mov r4, r0              @ r4 = last key (or start)
        mov r5, r0              @ r5 = start
qk_loop:
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        bne qk_none
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_POP
        blx r3
        bl now_ms
        mov r4, r0
        b qk_loop
qk_none:
        bl now_ms
        subs r1, r0, r5
        movw r2, #QUIETMAX
        cmp r1, r2
        bhs qk_done
        subs r1, r0, r4
        movw r2, #QUIET
        cmp r1, r2
        bhs qk_done
        movs r0, #10
        bl delay_ms
        b qk_loop
qk_done:
        pop {r4-r6, pc}

delay_ms:                       @ r0 = milliseconds
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_DELAY
        bx r3

now_ms:                         @ -> r0 = milliseconds since power-up
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #CURRENT_MS
        bx r3

flush_keys:                     @ Forget the keys typed in a hurry
        push {r4, lr}
fk_loop:
        bl key_ready
        cmp r0, #0
        beq fk_done
        bl key_pop
        b fk_loop
fk_done:
        movs r0, #0
        str r0, [r11, #U_HELD]
        pop {r4, pc}

@ ----------------------------------------------------------------------------
@  power_wait: sleep until a key, and switch off when DMCP says the
@  auto-off time is up, as DB48x does (see Chess for the details: the
@  screen is inverted while off, EXIT/ON wakes up).
@ ----------------------------------------------------------------------------
power_wait:
        push {r4-r6, lr}
        ldr r0, [r11, #U_KQN]   @ Keys kept: no waiting
        cmp r0, #0
        bne pw_kept
        ldr r4, [r11, #U_SDB]
pw_loop:
        ldr r5, [r4]
        tst r5, #ST_PGM_END
        beq pw_keys
        tst r5, #ST_SUSPENDED
        bne pw_sleep
        b pw_state
pw_keys:
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #KEY_EMPTY
        blx r3
        cmp r0, #0
        beq pw_state
pw_sleep:
        ldr r0, [r4]
        bic r0, r0, #ST_RUNNING
        str r0, [r4]
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_SLEEP
        blx r3
pw_state:
        ldr r5, [r4]
        movw r0, #ST_PGM_END | ST_SUSPENDED
        tst r5, r0
        beq pw_other
        tst r5, #ST_SUSPENDED
        bne pw_loop
        bl invert_screen
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_REFRESH_WAIT
        blx r3
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_CRITICAL_START
        blx r3
        ldr r0, [r4]
        orr r0, r0, #ST_SUSPENDED
        str r0, [r4]
        movs r0, #0
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_POWER_OFF
        blx r3
        bl timers_off
        ldr r0, [r4]
        orr r0, r0, #ST_OFF
        str r0, [r4]
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_CRITICAL_END
        blx r3
        b pw_loop
pw_other:
        tst r5, #ST_CLK_WKUP_FLAG
        beq pw_power
        ldr r0, [r4]
        bic r0, r0, #ST_CLK_WKUP_FLAG
        str r0, [r4]
        b pw_loop
pw_power:
        tst r5, #ST_POWER_CHANGE
        beq pw_awake
        ldr r0, [r4]
        bic r0, r0, #ST_POWER_CHANGE
        str r0, [r4]
        bl timers_off
        b pw_loop
pw_awake:
        ldr r0, [r4]
        orr r0, r0, #ST_RUNNING
        str r0, [r4]
        tst r0, #ST_OFF
        beq pw_done
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LCD_POWER_ON
        blx r3
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #RTC_WAKEUP_DELAY
        blx r3
        ldr r0, [r4]
        bic r0, r0, #ST_OFF
        str r0, [r4]
        bl flush_keys
        bl invert_screen
pw_done:
        ldr r0, [r4]
        bic r0, r0, #ST_SUSPENDED
        str r0, [r4]
pw_kept:
        pop {r4-r6, pc}

timers_off:
        push {r4, lr}
        movs r0, #0
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_TIMER_DISABLE
        blx r3
        movs r0, #1
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #SYS_TIMER_DISABLE
        blx r3
        pop {r4, pc}

invert_screen:                  @ Invert every pixel and show it
        ldr r0, [r11, #U_LCD]
        movs r1, #240
is_line:
        movs r2, #0
is_byte:
        ldrb r3, [r0, r2]
        mvn r3, r3
        strb r3, [r0, r2]
        adds r2, #1
        cmp r2, #50
        blt is_byte
        adds r0, #52
        subs r1, #1
        bne is_line
        b refresh
        .ltorg

@ ----------------------------------------------------------------------------
@  key_command: r0 = key -> r0 = command or character for it (0 none)
@  Uses and clears the shift state (SHIFT itself only changes it).
@ ----------------------------------------------------------------------------
key_command:
        push {r4-r6, lr}
        mov r4, r0
        ldr r5, [r11, #U_SHIFT]
        cmp r4, #K_SHIFT
        bne kc_key
        adds r5, #1             @ SHIFT: none -> SHIFT -> SHIFT SHIFT
        cmp r5, #3
        it eq
        moveq r5, #0
        str r5, [r11, #U_SHIFT]
        movs r0, #0
        pop {r4-r6, pc}
kc_key:
        movs r0, #0
        str r0, [r11, #U_SHIFT]
        ldr r12, [r11, #U_BASE]
        cmp r4, #K_F1           @ F keys: the menus
        blt kc_map
        cmp r4, #K_F6
        bgt kc_none
        ldr r1, [r11, #U_MSET]  @ (rows 3-5: the Edit menu)
        add r1, r1, r1, lsl #1
        add r1, r1, r5
        movs r0, #6
        mul r0, r0, r1
        add r0, r0, r4
        subs r0, #K_F1
        ldr r1, =MENU_CMD
        add r1, r1, r12
        ldrb r0, [r1, r0]
        pop {r4-r6, pc}
kc_map:
        ldr r0, [r11, #U_MODE]
        cmp r0, #0
        bne kc_edit
        ldr r1, =KM_V0          @ NAV: one map per shift
        cmp r5, #1
        it eq
        ldreq r1, =KM_V1
        cmp r5, #2
        it eq
        ldreq r1, =KM_V2
        b kc_get
kc_edit:
        cmp r5, #2
        bne kc_e01
        ldr r1, =KM_E2
        b kc_get
kc_e01:
        cmp r5, #1
        bne kc_e0
        ldr r1, =KM_E1          @ SHIFT: these first,
        add r1, r1, r12
        ldrb r0, [r1, r4]
        cmp r0, #0
        bne kc_ret
        ldr r0, [r11, #U_NUM]   @ else the other layer
        cmp r0, #0
        ite eq
        ldreq r1, =KM_N0
        ldrne r1, =KM_L0
        b kc_get
kc_e0:
        ldr r0, [r11, #U_NUM]
        cmp r0, #0
        ite eq
        ldreq r1, =KM_L0
        ldrne r1, =KM_N0
kc_get:
        add r1, r1, r12
        ldrb r0, [r1, r4]
        cmp r0, #'a'            @ Capitals
        blt kc_ret
        cmp r0, #'z'
        bgt kc_ret
        ldr r1, [r11, #U_CAPS]
        cmp r1, #0
        it ne
        subne r0, #32
kc_ret:
        pop {r4-r6, pc}
kc_none:
        movs r0, #0
        pop {r4-r6, pc}

@ ----------------------------------------------------------------------------
@  dispatch: r0 = key: run its command, or type its character
@ ----------------------------------------------------------------------------
dispatch:
        push {r4-r6, lr}
        mov r5, r0
        cmp r5, #K_EXIT         @ EXIT with a selection: no selection
        bne dp_notexit
        ldr r0, [r11, #U_MARK]
        cmp r0, #0
        beq dp_notexit
        ldr r0, [r11, #U_SHIFT]
        cmp r0, #0
        bne dp_notexit
        str r0, [r11, #U_MARK]
        pop {r4-r6, pc}
dp_notexit:
        cmp r5, #K_MREL         @ A menu key up: its command, unless it
        bne dp_nmrel            @ was held (its shortcut shown)
        movs r1, #0
        ldr r0, [r11, #U_MSHOW]
        str r1, [r11, #U_MSHOW]
        ldr r4, [r11, #U_MPCMD]
        str r1, [r11, #U_MPCMD]
        cmp r0, #0
        bne dp_out
        cmp r4, #0
        beq dp_out
        b dp_this
dp_nmrel:
        cmp r5, #K_F1           @ A menu key: down, nothing yet; held, its
        blt dp_nmenu            @ shortcut; up, its command
        cmp r5, #K_F6
        bgt dp_nmenu
        ldr r0, [r11, #U_REPN]
        cmp r0, #0
        beq dp_mdown
        ldr r0, [r11, #U_MPCMD] @ Held: the shortcut shown (once)
        cmp r0, #0
        beq dp_out
        movs r0, #0
        str r0, [r11, #U_MPCMD]
        ldr r0, [r11, #U_MSLOT]
        adds r0, #1
        str r0, [r11, #U_MSHOW]
        b dp_out
dp_mdown:
        ldr r0, [r11, #U_MSET]  @ Its slot: menu row (with SHIFT) * 6 +
        add r0, r0, r0, lsl #1  @ key
        ldr r1, [r11, #U_SHIFT]
        add r0, r0, r1
        movs r1, #6
        mul r0, r0, r1
        add r0, r0, r5
        subs r0, #K_F1
        str r0, [r11, #U_MSLOT]
        mov r0, r5
        bl key_command
        cmp r0, #0
        beq dp_out
        str r0, [r11, #U_MPCMD]
        str r5, [r11, #U_HELD]  @ (to know when it comes up)
        b dp_out
dp_nmenu:
        ldr r0, [r11, #U_REPN]  @ A key held in EDIT: SHIFT toggles CAPS,
        cmp r0, #0              @ a letter becomes its other case
        beq dp_key
        ldr r0, [r11, #U_MODE]
        cmp r0, #0
        beq dp_key
        cmp r5, #K_SHIFT
        beq dp_capslock
        cmp r5, #K_ADD          @ + held: letters, CAPS toggled from what
        beq dp_pluscaps         @ it was before the press
        ldr r6, [r11, #U_LASTCMD]
        orr r0, r6, #32
        cmp r0, #'a'
        blt dp_key
        cmp r0, #'z'
        bgt dp_key
        bl cmd_bksp             @ The letter just typed, in the other case
        eor r6, r6, #32
        mov r0, r6
        bl type_char
        str r6, [r11, #U_LASTCMD]
        b dp_once
dp_pluscaps:
        ldr r0, [r11, #U_PNUM]
        ubfx r0, r0, #1, #1
        eor r0, r0, #1
        str r0, [r11, #U_CAPS]
        movs r0, #0
        str r0, [r11, #U_NUM]
        b dp_once
dp_capslock:
        bl cmd_caps
        movs r0, #0             @ (the press was not a SHIFT)
        str r0, [r11, #U_SHIFT]
dp_once:
        movs r0, #0             @ Once: no more repeats until it comes up
        str r0, [r11, #U_HELD]
        pop {r4-r6, pc}
dp_key:
        ldr r0, [r11, #U_REPN]  @ A repeat: the command chosen when the
        cmp r0, #0              @ key went down (its SHIFT is used up)
        beq dp_map
        ldr r4, [r11, #U_LASTCMD]
        b dp_this
dp_map:
        mov r0, r5
        bl key_command
        mov r4, r0
dp_this:
        str r4, [r11, #U_THISCMD]
        cmp r4, #0
        beq dp_none
        cmp r4, #C_FIRST
        bhs dp_cmd
        bl sel_get              @ A character (over the selection: in its
        beq dp_type             @ place, one undo)
        bl grp_begin
        bl cmd_delsel
        mov r0, r4
        bl type_char
        bl grp_end
        b dp_rep
dp_type:
        mov r0, r4
        bl type_char
        b dp_rep
dp_cmd:
        mov r0, r4              @ Not for this language: say so
        bl cmd_ok
        cmp r0, #0
        bne dp_lok
        ldr r0, =STR_NOTLANG
        bl set_msg
        b dp_last
dp_lok:
        movs r6, #1             @ r6 = times: held line or page up /
        ldr r0, [r11, #U_REPN]  @ down, U_SPEEDX (more than 1 for ◀ ▶)
        cmp r0, #0
        beq dp_run
        cmp r4, #C_UP
        blo dp_run
        cmp r4, #C_PGDN
        it ls
        ldrls r6, [r11, #U_SPEEDX]
dp_run:
        sub r1, r4, #C_FIRST
        ldr r12, [r11, #U_BASE]
        ldr r2, =CMD_TAB
        add r2, r2, r12
        ldr r2, [r2, r1, lsl #2]
        add r2, r2, r12
        orr r2, r2, #1
        blx r2
        subs r6, #1
        bgt dp_run
dp_rep:
        ldr r0, [r11, #U_REPN]  @ Repeating already: the key stays held
        cmp r0, #0
        bne dp_last
        movs r0, #0             @ Else hold the key if its command repeats
        cmp r5, #K_MREL         @ (not a menu key's: it came up)
        beq dp_held
        cmp r4, #C_NUMMODE      @ (+ in EDIT: held, capitals)
        bne dp_repc
        ldr r1, [r11, #U_MODE]
        cmp r1, #0
        bne dp_rkey
dp_repc:
        cmp r4, #C_FIRST        @ (characters repeat too)
        blo dp_rkey
        sub r1, r4, #C_FIRST
        ldr r12, [r11, #U_BASE]
        ldr r2, =CMD_REP
        add r2, r2, r12
        ldrb r1, [r2, r1]
        cmp r1, #0
        beq dp_held
dp_rkey:
        mov r0, r5
dp_held:
        str r0, [r11, #U_HELD]
dp_last:
        str r4, [r11, #U_LASTCMD]
        pop {r4-r6, pc}

@ cmd_ok: r0 = command or character -> r0 = 1 if it works in U_LANG
cmd_ok:
        cmp r0, #C_FIRST
        blo cko_yes
        sub r0, r0, #C_FIRST
        ldr r12, [r11, #U_BASE]
        ldr r1, =CMD_LANG
        add r1, r1, r12
        ldrb r1, [r1, r0]
        ldr r2, [r11, #U_LANG]
        lsr r1, r1, r2
        and r0, r1, #1
        bx lr
cko_yes:
        movs r0, #1
        bx lr
dp_none:
        cmp r5, #K_SHIFT        @ SHIFT keeps the last command; in EDIT,
        bne dp_nlast            @ held, it toggles CAPS (see above)
        ldr r0, [r11, #U_MODE]
        cmp r0, #0
        it ne
        strne r5, [r11, #U_HELD]
        b dp_out
dp_nlast:
        str r4, [r11, #U_LASTCMD]
dp_out:
        pop {r4-r6, pc}
        .ltorg
