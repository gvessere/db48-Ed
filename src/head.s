@ ============================================================================
@  Ed - a text editor for DB48x / DB50x with helpers for ARM assembly and
@  RPL, in native ARM code
@  by Gery Vessere & Claude
@ ============================================================================
@
@  WHAT IT IS
@  ----------
@  A full-screen editor for the source of native programs (and RPL), with
@  five font sizes, the text flowing in several columns when the lines
@  are short enough, a catalog of every instruction ASM knows (syntax and
@  a short description, also shown for the current line on the help
@  line), building with ASM as you type (the error shown on its line),
@  going to the label under the cursor and back, labels list, find,
@  undo/redo, line cut/copy/paste, and 0, 1 or 3 rows of menus.
@
@  It edits a text file in the DATA folder ("prog.txt") or a global
@  variable holding a text ("Prog"). See README.md for the keys.
@
@  HOW IT IS STARTED
@  -----------------
@  Two objects: EdCore (this program) and Ed, a small RPL loop:
@     « IF DEPTH 0 == THEN "" ELSE IF DUP TYPE "" TYPE == NOT THEN ""
@       END END WHILE EdCore DUP REPEAT IF 2 == THEN EVAL END "" END
@       DROP »
@  "prog.txt" Ed opens a file, "" Ed (or Ed alone) the last one.
@  EdCore always finds a text at level 1: the name, or "" for the file of
@  last time (kept in the variable EdData with the cursor and settings).
@  When it ends it leaves a flag for the loop: 0 quit, 1 start again
@  (after storing a variable, or to open another file), 2 run the object
@  below the flag, then start again.
@
@  MEMORY
@  ------
@  DB48x runs native code from a copy at the end of its objects. New
@  objects (pushed texts, results of Evaluate) go after it and cannot
@  move it, but storing a variable moves everything, so STO of a variable
@  is only done in the last tail call (exit). Storing a FILE does not
@  move objects, so files are saved any time.
@  The text is kept in a "scratch" text object pushed on the RPL stack:
@  its bytes are our memory (header, undo log, clipboard, list area,
@  then the gap buffer). A garbage collection (ASM does one) can move it
@  down when garbage lies before it, so after every call that may
@  allocate, relocate finds it again by the signature in its header.
@
@  Registers everywhere: r11 the work area on the stack (WORK bytes),
@  r9 the DB48x API table (rpl Name calls go through it), r0-r3, r12, lr
@  scratch, r4-r8, r10 saved by the routines that use them.
@ ============================================================================

        .syntax unified
        .thumb

@ DMCP entry points: offsets in the system library's function table
        .equ DMCP_DM42N, 0x08000301 @ DMCP on the DM42n and DM32
        .equ DMCP_DM42, 0x08000201 @ on the original DM42
        .equ LCD_WRITE_LINE, 32
        .equ LINE_ADDR, 40
        .equ FORCED_REFRESH, 52
        .equ KEY_EMPTY, 380
        .equ KEY_POP, 392
        .equ SYS_DELAY, 516
        .equ CURRENT_MS, 524
        .equ LCD_POWER_ON, 24
        .equ LCD_POWER_OFF, 28
        .equ RTC_WAKEUP_DELAY, 228
        .equ SYS_TIMER_DISABLE, 500
        .equ SYS_CRITICAL_START, 528
        .equ SYS_CRITICAL_END, 532
        .equ SYS_SLEEP, 536
        .equ LCD_REFRESH_WAIT, 648
        .equ SDB_DM42N, 0x20000000 @ DMCP system data (calc_state first)
        .equ SDB_DM42, 0x10002000
        .equ ST_RUNNING, 0x2
        .equ ST_SUSPENDED, 0x4
        .equ ST_OFF, 0x10
        .equ ST_PGM_END, 0x200
        .equ ST_CLK_WKUP_ENABLE, 0x400
        .equ ST_CLK_WKUP_FLAG, 0x1000
        .equ ST_POWER_CHANGE, 0x8000

@ Key codes from key_pop (0 is a release)
        .equ K_ENTER, 13        @ (as the DB48X overlay labels the keys)
        .equ K_BSP, 17          @ <-
        .equ K_LEFT, 18         @ the left triangle (DM42: up arrow)
        .equ K_RIGHT, 23        @ the right triangle (DM42: down arrow)
        .equ K_SHIFT, 28
        .equ K_EXIT, 33
        .equ K_ADD, 37          @ +
        .equ K_MREL, 50         @ (wait_key: a menu key came up)
        .equ K_F1, 38
        .equ K_F6, 43

@ ----------------------------------------------------------------------------
@  The work area, on the stack, at r11
@ ----------------------------------------------------------------------------
        .equ U_BASE, 0          @ Address of the code (labels are offsets)
        .equ U_LCD, 4           @ Screen line 0
        .equ U_DMCP, 8          @ DMCP of this calculator
        .equ U_SDB, 12          @ DMCP system data of this calculator
        .equ U_SCR, 16          @ Scratch text: its first byte
        .equ U_SCRN, 20         @ and its size
        .equ U_BUF, 24          @ Gap buffer (in the scratch)
        .equ U_CAP, 28          @ and its size
        .equ U_GS, 32           @ Gap start = the cursor
        .equ U_GE, 36           @ Gap end: the text goes on from here
        .equ U_TOP, 40          @ First line shown (a line start)
        .equ U_GOAL, 44         @ Column wanted by up/down, -1 if none
        .equ U_MODE, 48         @ 0 NAV, 1 EDIT
        .equ U_NUM, 52          @ EDIT: 0 letters, 1 digits and symbols
        .equ U_CAPS, 56         @ 1 for capitals
        .equ U_SHIFT, 60        @ 0, 1 SHIFT, 2 SHIFT SHIFT
        .equ U_FONT, 64         @ Text font 0..NFONTS-1
        .equ U_MENUS, 68        @ Menu rows shown: 0, 1 or 3
        .equ U_HELPL, 72        @ 1 to show the help line
        .equ U_LNUM, 76         @ 1 to show line numbers
        .equ U_AUTOB, 80        @ 1 to build when the keys stop
        .equ AUTOB_MAXMS, 100   @ (turned off when a build takes longer)
        .equ U_COLW, 84         @ Column width choice (COLWS)
        .equ U_DIRTY, 88        @ Changed since saved
        .equ U_BDIRTY, 92       @ Changed since built
        .equ U_ERRLINE, 96      @ Line of the build error, 0 if none
        .equ U_BSTAT, 100       @ 0 not built, 1 ok, 2 error, 3 no memory
        .equ U_ISVAR, 104       @ 1 for a variable, 0 for a file
        .equ U_D0, 108          @ 1 if the name was given at level 1
        .equ U_HN, 112          @ History: positions kept
        .equ U_HPOS, 116        @ and where we are in it
        .equ U_ULEN, 120        @ Undo log: bytes used
        .equ U_UPOS, 124        @ and records done (redo after this)
        .equ U_UMERGE, 128      @ 1 if typing may extend the last record
        .equ U_CLEN, 132        @ Clipboard bytes
        .equ U_LASTCMD, 136     @ Last command (cut/copy line accumulate)
        .equ U_THISCMD, 140     @ Command being run
        .equ U_HELD, 144        @ Key held down (repeats), 0 if none
        .equ U_REPN, 148        @ 1 once the key repeats
        .equ U_TKEY, 152        @ Time of the last key (ms)
        .equ U_RPL, 156         @ 1 if the text is RPL (starts with «)
        .equ U_CLKWK, 160       @ Clock wakeup bit when we started
        .equ U_MSG, 164         @ 1 if U_MSGBUF holds a message to show
        .equ U_EXIT, 168        @ Exit wanted: 0 no, 1 quit, 2 relaunch,
                                @ 3 run, 4 quit without saving
        .equ D_FW, 172          @ Drawing font: width, rows, glyphs
        .equ D_GH, 176
        .equ D_GLY, 180
        .equ D_INK, 184         @ 0 black on white, 1 white on black
        .equ L_FW, 188          @ Text layout: font width,
        .equ L_FH, 192          @ line height,
        .equ L_Y0, 196          @ top of the text,
        .equ L_ROWS, 200        @ lines per column,
        .equ L_NCOL, 204        @ columns,
        .equ L_CCH, 208         @ characters per column,
        .equ L_CPX, 212         @ column width in pixels (with gutter),
        .equ L_GUT, 216         @ gutter characters (line numbers)
        .equ L_YB, 220          @ bottom of the text area
        .equ U_CURLN, 224       @ Line of the cursor (from 1)
        .equ U_CURCOL, 228      @ Column of the cursor (tabs expanded)
        .equ U_TOPLN, 232       @ Line number of U_TOP (from 1)
        .equ U_CX, 236          @ Where the cursor was drawn (x, y),
        .equ U_CY, 240          @ -1 if not
        .equ U_FINDN, 244       @ Length of the text to find
        .equ U_LN, 248          @ List: items,
        .equ U_LSEL, 252        @ selected item,
        .equ U_LTOP, 256        @ first item shown,
        .equ U_LKIND, 260       @ 0 catalog, 1 labels, 2 help
        .equ U_LCAT, 264        @ catalog category, 0 all
        .equ U_LFN, 268         @ filter length
        .equ U_LINS, 272        @ chars of the word before the cursor
        .equ U_ABORT, 276       @ Fatal: show the message and quit
        .equ U_PROMPTN, 280     @ Length of the prompt input
        .equ U_BTIME, 284       @ How long the last build took (ms)
        .equ U_LFLT, 288        @ List filter, 32 bytes
        .equ U_ERRMSG, 320      @ Build error message, 64 bytes
        .equ U_NAME, 384        @ File or variable name, 64 bytes
        .equ U_PREV, 448        @ The previous one, 64 bytes
        .equ U_FIND, 512        @ Text to find, 32 bytes
        .equ U_PROMPT, 544      @ Prompt input, 64 bytes
        .equ U_HIST, 608        @ History of positions: HISTN words
        .equ HISTN, 32
        .equ U_TMP, 736         @ Text being built, 320 bytes
        .equ TMPN, 320
        .equ U_EXCMD, U_PREV    @ The exit command (at most 530 bytes): over
                                @ U_PREV to U_MSGBUF, no longer needed
        .equ U_MSGBUF, 1056     @ Message on the help line, 64 bytes
        .equ U_TLEN, 1120       @ Length for PopText
        .equ U_INT, 1124        @ Integer for PopInteger
        .equ U_SHOWN, 1128      @ Lines drawn last time (for paging)
        .equ U_OPENED, 1132     @ 1 if another file is opened (U_PROMPT)
        .equ U_REPL, 1136       @ Replacement text, 32 bytes
        .equ U_HILEN, 1168      @ Bytes shown inverted after the cursor
                                @ (the text found), until the next key
        .equ U_UNDOSZ, 1172     @ Size of the undo log
        .equ U_BUFOFF, 1176     @ Where the gap buffer starts in the scratch
        .equ U_UIF, 1184        @ Font of the bars, menus and lists
        .equ U_UIH, 1188        @ and their row height (its line + 2)
        .equ U_KQN, 1192        @ Keys taken from DMCP before an Evaluate
        .equ U_KQ, 1196         @ (16 bytes), so that DB48x does not see them
        .equ KQMAX, 16
        .equ U_MENUF, 1212      @ Font of the menus
        .equ U_MENUH, 1216      @ and their row height
        .equ U_UISZ, 1220       @ Size of bars and menus: 0 large, 1 medium,
                                @ 2 small
        .equ U_HEAVY, 1224      @ 1: every glyph one pixel wider (heavier)
        .equ U_LOADF, 1228      @ 1 while a file is read by ReadFile
        .equ U_VPOOL, 1232      @ Bytes of variable names at S_POOL
        .equ U_LROWS, 1236      @ List: items shown at once
        .equ U_FINDW, 1240      @ 1: U_FIND matches whole names only
        .equ U_SNIPO, 1244      @ Snippets: EdSnippets.txt's size, and
        .equ U_SNIPN, 1248      @ how many are indexed at S_POOL
        .equ U_SMOOTH, 1252     @ Smooth scrolling: 0 off, 1-3 slow-fast
        .equ U_REPD, 1256       @ Key repeat: after REPD_MS[U_REPD],
        .equ U_REPR, 1260       @ then every REPR_MS[U_REPR]
        .equ U_BDLY, 1264       @ Build as you type after BDLY_MS[U_BDLY]
        .equ U_PAIR, 1268       @ 1: ( [ { " type their pair
        .equ U_INDENT, 1272     @ 1: a new line is indented as the last
        .equ U_DLAY, 1276       @ The layout it was shown with (layout_key)
        .equ U_DTOP, 1280       @ (free)
        .equ U_DTOPLN, 1284     @ 1: the screen shows the text view
        .equ U_SLSHOW, 1288     @ 1: say how fast the last slide went
        .equ U_SLFR, 1292       @ Frames of the slide
        .equ U_SLIDING, 1296    @ 1: sliding (slide_step to do)
        .equ U_VPIX, 1300       @ Pixel row of the text at the screen's top
        .equ U_TPIX, 1304       @ and where it goes
        .equ U_SLAST, 1308      @ Time of the last step
        .equ U_SLT0, 1312       @ and of the start
        .equ U_SACC, 1316       @ Fraction of a pixel to move (/1000)
        .equ U_KON, 1320        @ The cursor on the screen: 1 if drawn,
        .equ U_KDX, 1324        @ x, y, width,
        .equ U_KDY, 1328
        .equ U_KW, 1332
        .equ U_KDEL, 1336       @ and pixels down (sliding, see cursor_place)
        .equ U_KTX, 1340        @ The cursor of the last screen drawn: x
        .equ U_KTY, 1344        @ (-1: none), y, width
        .equ U_KTW, 1348
        .equ U_NOCUR, 1352      @ 1: draw_text leaves the cursor out
        .equ D_GB, 1356         @ Drawing font: bytes of a glyph row
        .equ U_DEC1, 1360       @ Packed texts unpacked: syntax, a help
        .equ U_DEC2, 1552       @ line; description (192 bytes each)
        .equ U_NOBUSY, 1744     @ 1: DB48x's busy icon hidden (1 FREEZE)
        .equ U_LISTF, 1748      @ Font of the lists (help, catalog...)
        .equ U_NLINES, 1752     @ Lines in the text (render)
        .equ U_SPEEDX, 1756     @ Held up/down: lines a repeat moves, and
                                @ the slide's speed times this
        .equ U_HT0, 1760        @ When the held key began repeating
        .equ U_MARK, 1764       @ Selection: its other end + 1 (0: none)
        .equ U_UGRP, 1768       @ Undo group: 0 none, 1 open, 2 joining
        .equ U_MSET, 1772       @ Menus: 0 main, 1 the Edit menu
        .equ U_CLINE, 1776      @ 1: the clipboard holds whole lines
        .equ U_HLO, 1780        @ Drawn inverted: from here (selection or
        .equ U_HHI, 1784        @ text found) to before there
        .equ U_AUTOOPEN, 1788   @ 1: show the Open list at once
        .equ U_LCPOS, 1792      @ Line count cache: a position + 1 (0:
        .equ U_LCLN, 1796       @ none) and the newlines before it
        .equ U_DATA, 1800       @ EdData.bin loaded: its address (0: none)
        .equ U_DOFF, 1804       @ and where in the scratch
        .equ U_DLEN, 1808       @ (bytes read)
        .equ U_LANG, 1816       @ Language: 0 text, 1 ARM (and RPL), 2 C,
        .equ U_LANGST, 1820     @ 3 Rust; from EdData: + 1 (0: find out)
        .equ U_MARQ, 1824       @ The selected list row scrolled: characters
        .equ U_MARQN, 1828      @ hidden on its left, at most this many,
        .equ U_MARQAT, 1832     @ next step at this ms (0: not scrolling)
        .equ U_MARQI, 1836      @ the item it is for, + 1
        .equ U_PVTOP, 1840      @ Snippets, catalog: preview lines scrolled
        .equ MARQ_PAUSE, 1200   @ ms still at either end
        .equ MARQ_STEP, 160     @ ms a character
        .equ U_OFAIL, 1852      @ 1: stopped as the text could not be opened
        .equ U_ISPGM, 1848      @ 1: the variable held a program (opened
                                @ as its source, stored back compiled)
        .equ U_XDATA, 1856      @ EdARM.bin's first part: its address (0:
        .equ U_XOFF, 1860       @ none), where in the scratch (after
        .equ U_XBLK, 1864       @ EdData.bin); details read: where (from
        .equ U_XENT, 1872       @ the buffer), for which entry + 1 (0: none)
        .equ U_XWHY, 1868       @ None: 1 no room, 2 no file, 3 bad
        .equ U_HDENT, 1876      @ U_DEC2: the description of this entry + 1
        .equ U_FOFF, 1880       @ Fonts past the first: their room in the
        .equ U_FRES, 1884       @ scratch (offset, size), the fonts read
        .equ U_FMASK, 1888      @ there (bit n: font n), those last asked
        .equ U_FASK, 1892       @ for, and where each one is (offset in the
        .equ U_FWBG, 1896       @ fw_render: the bitmap's background bit
        .equ U_NOGROW, 1900     @ A list up: the font room doesn't grow
        .equ D_STEP, 1904       @ draw_str: a step between characters
                                @ narrower than the font's (0: its own)
        .equ U_RDST, 1908       @ read_into: where (an offset in the scratch)
        .equ U_SNLEN, 1912      @ Snippets: the length of the one read
        .equ U_LMCOND, 1916     @ lookup_mnem: the condition cut off + 1
        .equ U_BARF, 1920       @ Status bar: 0 8x16, 1 10x20 (a setting)
        .equ U_TOPF, 1924       @ and its font and row height (ui_metrics):
        .equ U_TOPH, 1928       @ every top bar, the editor's and the lists'
        .equ U_INLIST, 1932     @ Lists up (list_run): their fonts read
        .equ U_WRAP, 1936       @ Wrap long lines (a setting)
        .equ U_TSEG, 1940       @ Wrapping: the row of U_TOP's line at the
        .equ U_TSEGAT, 1944     @ top, if U_TSEGAT is still U_TOP
        .equ U_FOFS, 1952       @ Each font's place in the scratch (0: not
                                @ in memory), NFONTS (at most 20) words
        .equ U_FDESC, 2032      @ Each font's width, line height, glyph
                                @ rows, bytes a row (halfwords; width 0:
                                @ not known yet, or none)
        .equ D_WID, 2192        @ Drawing font: its glyphs' widths (DB48x's
                                @ fonts; 0: none)
        .equ D_PROP, 2196       @ 1: draw_str spaces them as they are wide
        .equ U_PNUM, 2200       @ + pressed: CAPS << 1 | NUM before it
        .equ U_MPCMD, 2204      @ A menu key down: its command, run when
                                @ it comes up (held: its shortcut shown)
        .equ U_MSLOT, 2208      @ and its slot (menu row * 6 + key)
        .equ U_MSHOW, 2212      @ Held: its slot + 1, the shortcut shown
        .equ U_KNEXT, 2216      @ A key that came while one was held
        .equ D_XMAX, 2220       @ draw_str: x not to go past (0: none)
        .equ U_FADV, 2224       @ Each font's step (halfwords; 0: its
                                @ width): DB48x's, their digits' (a glyph
                                @ wider than it overlaps its neighbours)
        .equ D_GW, 2264         @ Drawing font: its glyphs' width (D_FW:
                                @ the step)
        .equ D_MASK, 2268       @ draw_glyph: the columns of a row drawn
        .equ U_FWBUF, 2272      @ fw_begin: the size of the data object
        .equ U_FWMAXH, 2276     @ fw_begin: DB48x's MaximumShowHeight
        .equ U_FWSLOW, 2280     @ MaximumShowHeight slowed a drawing
        .equ U_FRMSG, 2284      @ The message: no room for a font (gone
                                @ once they fit)
        .equ WORK, 2288         @ (a multiple of 8: sp stays aligned)
        .equ ACC_MAX, 64        @ Held up/down: 1 + (t / 0.6 s)^2 lines a
        .equ ACC_TMAX, 4800     @ repeat (2x after 0.6 s, 5x after 1.2 s,
        .equ ACC_MS2, 360000    @ 26x after 3 s), 64x from 4.8 s
        .equ SBW, 6             @ Right of the text: the position bar
        .equ TEXTW, 400 - SBW

@ The scratch, from U_SCR
        .equ S_SIG, 0           @ 16 bytes: signature (see relocate)
        .equ S_CLIP, 16         @ Clipboard
        .equ CLIPSZ, 3072
        .equ S_LIST, S_CLIP + CLIPSZ @ List items (positions, indexes)
        .equ LISTN, 2048        @ items of 8 bytes
        .equ S_POOL, S_LIST + LISTN * 4 @ Open list: the variable names
        .equ POOLN, LISTN * 4   @ (the list's second half: its items
                                @ use the first)
        .equ SN_TAB, 0          @ Snippets, in S_LIST (ui.s): its labels,
        .equ SN_N, 24           @ then the text renamed, made the text to
        .equ SN_TXT, 1024       @ insert in place
        .equ SN_MAX, LISTN * 8 - SN_TXT
        .equ SN_NEW, 12
        .equ S_UNDO, S_LIST + LISTN * 8 @ Undo log: U_UNDOSZ bytes, as
                                @ much as memory allows (the history
                                @ goes back to the start if it fits)
        .equ UNDOMIN, 4096      @ (at least)
                                @ then the gap buffer, at U_BUFOFF
        .equ SLACKMIN, 4096     @ Room to type at least this much
        .equ GAPMIN, 1024       @ Room to type kept when fonts take some
        .equ FWBUF, 12288       @ DB48x's drawings: read into a data
                                @ object this big at most (fw_begin)
        .equ FWFREE, 24576      @ RPL memory left free for DB48x to draw
                                @ fonts in (taken from the undo log, if
        .equ UNDOFW, 49152      @ it keeps this much: fonts may need it,
                                @ undo_give)
        .equ SLACKMAX, 65536    @ and at most this much more
        .equ SCRMAX, 0x80000    @ Scratch size at most (512K)
        .equ RESERVE, 6144      @ RPL memory always left free

@ Screen. The status bar, the help line, a row of menus and a list item
@ are U_UIH high: the bar font's line + 2 (18 with Terminus 16, the
@ default, as big as DB48x's own).
        .equ GAP, 7             @ Between columns
        .equ UIBIG, 0           @ Bar fonts: Terminus 16, menus 20 or 16

@ ----------------------------------------------------------------------------
@  Entry point: r0 = r9 = native API table, lr = DB48x
@ ----------------------------------------------------------------------------
start:
        push {r3-r11, lr}
        sub sp, sp, #WORK
        mov r11, sp
        mov r0, r11             @ Clear the work area
        movw r1, #WORK
        movs r2, #0
st_clear:
        subs r1, #4
        str r2, [r0, r1]
        bne st_clear
        adr r0, here            @ Labels are offsets from the start:
        ldr r1, =here           @ real address of here - its offset
        subs r0, r0, r1         @ = address of offset 0
        str r0, [r11, #U_BASE]
        b here
        .align 2
here:
        ldr r0, =0xE000ED00     @ Which calculator? CPUID: Cortex-M4
        ldr r0, [r0]            @ (part 0xC24) is the original DM42,
        ubfx r0, r0, #4, #12    @ the DM42n and DM32 are Cortex-M33
        movw r1, #0xC24
        cmp r0, r1
        ldr r0, =DMCP_DM42N
        ldr r1, =SDB_DM42N
        bne model_set
        ldr r0, =DMCP_DM42
        ldr r1, =SDB_DM42
model_set:
        str r0, [r11, #U_DMCP]
        str r1, [r11, #U_SDB]
        movs r0, #0
        ldr r3, [r11, #U_DMCP]
        addw r3, r3, #LINE_ADDR
        blx r3
        str r0, [r11, #U_LCD]
        mvn r0, #0
        str r0, [r11, #U_GOAL]
        movs r0, #NEDF - 1      @ Defaults (EdData may change them): Ed's
        str r0, [r11, #U_FONT]  @ biggest font, not heavier
        movs r0, #1
        str r0, [r11, #U_MENUS]
        str r0, [r11, #U_HELPL]
        str r0, [r11, #U_AUTOB]
        str r0, [r11, #U_PAIR]
        str r0, [r11, #U_INDENT]
        str r0, [r11, #U_NOBUSY]
        movs r0, #2
        str r0, [r11, #U_LISTF] @ Terminus 24
        movs r0, #1
        str r0, [r11, #U_REPD]  @ 380 ms
        str r0, [r11, #U_BDLY]  @ 0.9 s
        movs r0, #2
        str r0, [r11, #U_SMOOTH] @ Medium
        str r0, [r11, #U_REPR]  @ 45 ms
        ldr r1, [r11, #U_SDB]   @ No clock wakeups while we run
        ldr r0, [r1]
        and r2, r0, #ST_CLK_WKUP_ENABLE
        str r2, [r11, #U_CLKWK]
        bic r0, r0, #ST_CLK_WKUP_ENABLE
        str r0, [r1]
        bl read_args            @ The name at level 1 and EdData
        bl no_busy              @ (DB48x's busy icon hidden)
        bl ui_metrics
        ldr r0, [r9]            @ Native API 5 at least (ReadFile,
        cmp r0, #5              @ WriteFile, Assemble, SelectNewFile,
                                @ ReadFileAt, data objects)?
        bhs st_api
        ldr r0, =STR_OLDAPI
        bl abort_msg
        b main_abort
st_api:
        bl open_text            @ Load it into the scratch
        ldr r0, [r11, #U_ABORT]
        cmp r0, #0
        bne main_abort
        ldr r0, [r11, #U_EXIT]  @ (no name given, none typed)
        cmp r0, #0
        bne main_exit
        bl clip_load            @ The clipboard of last time (EdData)
        bl flush_keys

@ The main loop: draw, wait for a key (or build when they stop), act
main_loop:
        bl fonts_sync           @ (a font chosen since: read it)
        bl render
        ldr r0, [r11, #U_AUTOOPEN] @ The first start: the Open list
        cmp r0, #0
        beq main_wait
        movs r0, #0
        str r0, [r11, #U_AUTOOPEN]
        bl cmd_openlist
        b main_post
main_wait:
        bl wait_key             @ r0 = key, 0 if it is time to build
        cmp r0, #0
        bne main_key
        bl do_build
        ldr r0, [r11, #U_BTIME] @ Too slow to build at every pause: stop
        cmp r0, #AUTOB_MAXMS
        bls main_loop
        movs r0, #0
        str r0, [r11, #U_AUTOB]
        ldr r0, =STR_ABSLOW
        bl set_msg
        b main_loop
main_key:
        mov r4, r0
        movs r0, #0             @ A message lasts until the next key, and
        str r0, [r11, #U_MSG]   @ so does the text found
        str r0, [r11, #U_HILEN]
        mov r0, r4
        bl dispatch
main_post:
        ldr r0, [r11, #U_ABORT]
        cmp r0, #0
        bne main_abort
        ldr r0, [r11, #U_EXIT]
        cmp r0, #0
        beq main_loop
        bl prepare_exit         @ Push what is to be stored, if memory
        cmp r0, #0              @ allows: else stay
        beq main_loop
        b main_exit

@ Something went wrong that we cannot go on with (no memory, the scratch
@ lost): show the message, wait for a key, quit without storing anything
main_abort:
        bl render_abort
        bl wait_key_plain
        movs r0, #4
        str r0, [r11, #U_EXIT]
        ldr r0, [r11, #U_OFAIL] @ Not opened: the previous one next time
        cmp r0, #0
        it ne
        blne fail_state

@ Quitting. Everything we pushed is dropped and the exit command is
@ evaluated as a tail call (see exit_command in rplio.s): it stores what
@ must be stored and leaves the flag for the Ed loop.
main_exit:
        bl quiet_keys           @ Keys still coming (EXIT tapped several
                                @ times to leave) must not reach RPL
        bl clear_screen
        bl refresh
        ldr r1, [r11, #U_SDB]   @ Clock wakeups as they were
        ldr r0, [r1]
        ldr r2, [r11, #U_CLKWK]
        orr r0, r0, r2
        str r0, [r1]
        bl exit_command         @ r0, r1 = source to evaluate, length
@ Tail call: Evaluate returns to DB48x directly, where we were called from
@ (db48x_native_call, which sets its own sp and registers back). The work
@ area stays: the source is in it (U_EXCMD), and freed stack would be
@ overwritten by Evaluate's own frames while it parses it.
        ldr r12, [r9, #Evaluate]
        movw r2, #WORK + 36     @ Our return address (pushed last of
        ldr lr, [sp, r2]        @ r3-r11, lr)
        bx r12
        .ltorg
