Ed — a text editor for DB48x / DB50x

by Gery Vessere & Claude

A full-screen text editor for SwissMicros calculators running the DB48x
firmware, written in native ARM code. It edits files in the calculator's
DATA folder and RPL variables, and knows a few languages: for each it adds
what helps write that language, from building as you type to a built-in
reference.

For any text

-   Seventeen fonts: Ed's four, Terminus bold 8×16, 10×20, 12×24 and 14×28,
    each in two weights (bold, and heavier: every stroke one pixel wider),
    and all thirteen of DB48x's (its help, reduced, stack and editor fonts,
    and the calculator's own: Mono 17 to 28, Skr mono 18 and 24, Free42),
    drawn by DB48x itself when chosen. SIN in NAV mode steps through them
    all, from the smallest to the biggest (Ed's and DB48x's mixed, by
    height). When lines are short enough the text flows in columns, like a
    newspaper: the next column carries on where the previous one ends.
-   0, 1 or 3 rows of menus, and a help line you can hide too. Menus are as
    big as DB48x's own (large, the default) or medium; the status bar at the
    top 8×16 or 10×20, the same everywhere (the text, the lists, Settings);
    the lists (help, catalog, labels, snippets, files) have their own font,
    12×24 by default.
-   Find, find and replace (each match shown and asked: yes, skip, all,
    stop), go to line, Next for the word at the cursor.
-   Selections and an Edit menu: select a line, word or all, cut, copy,
    paste, delete, upper or lower case, indent, outdent. The clipboard is
    kept between files and between runs.
-   Undo / redo back to the start of the session: the undo log takes the
    memory left after the text (up to the start of the session if it fits;
    the oldest changes go first when it is full).
-   Cut / copy / paste whole lines (repeating the key adds the next line),
    duplicate line, auto-indent, paired brackets and quotes, soft tabs.
-   Scrolling that speeds up as a key is held, a position bar, smooth
    scrolling, and an Open list of files and variables.

For each language (see Languages)

-   ARM assembly, for native programs with DB48x's built-in assembler (ASM):
    -   Build as you type: a second after you stop typing, ASM assembles the
        text. The status bar says ok or error L42, the error line is
        underlined and its message shown on the help line. Building checks
        only; it does not store anything. If one of these builds takes more
        than 100 ms, Ed turns building as you type off (SHIFT × turns it
        back on) so a big file does not stall the keyboard.
    -   Reference built in: the help line shows the syntax and a short
        description of the instruction on the cursor's line (addseq, ldr.w,
        itte, rpl PushText… are all recognised), and what its condition
        means: movlt shows mov's with "if signed <" first. The catalog lists
        all the instructions, directives and rpl API entries ASM knows,
        filtered as you type; ENTER completes the name before the cursor.
    -   Go to the label under the cursor (or its .equ), and Back / Forward
        through the places you jumped from, like a web browser. A labels
        list (filter as you type, ENTER goes there, or in EDIT mode
        completes the label name before the cursor).
    -   Snippets: ready-made pieces of code (a whole program, DMCP and RPL
        calls, the screen, keys, time...), with a preview.
    -   Run: builds, saves, leaves the editor, runs the program, and comes
        back to the same place in the same file.
-   RPL: build as you type and Run with CompileToObject. A variable holding
    a program opens as its source and is stored back compiled (RPL
    programs).
-   C and Rust: Comment with //; their own helpers are to come.
-   Text: none of the above, just the editor.

[Ed's screens]

From left to right and top to bottom: the Chess source in the default font
(14×28) with the help line for the instruction at the cursor; a build error,
with three rows of menus; the catalog narrowed to ldr; the labels of the
Chess source; the settings; the snippets; the smallest font (8×16) with
three lines selected and the Edit menu's three rows; the help screen; a
program variable opened as its RPL source (10×20), built; the same program
with an error typed in, not built.

Requirements

Ed is native code, so it needs the DB48x build that runs native code, the
one with the built-in assembler: DB48X v0.10.0s3 or later
(built-in-assembler branch of gvessere/db48x, releases). It runs on the
DM42n and DM32 and on the original DM42 (it finds out which at start). It
uses native API 4 (ReadFileAt, to read only what it shows from its files);
on older builds it stops at once and says so.

Install

Download the files from the latest release:

  File             What it is
  ---------------- ---------------------------------------------------------------------------------
  Ed.48s           Ed: one RPL program, a small loop with the editor's machine code inside it
  EdCore_src.txt   The source of the machine code without comments, for ASM on the calculator
  Ed_loop.txt      The loop alone, calling a variable EdCore (for code compiled on the calculator)
  EdData.bin       Ed's fonts: copy it to the DATA folder
  EdARM.bin        The assembly catalog, with its details: copy it to the DATA folder
  EdSnippets.txt   The snippets: copy it to the DATA folder

Copy Ed.48s to the STATE folder and load it with Merge state: it adds the
variable Ed. It can also go in the library folder (the Library menu runs the
first object of a file, and Ed is the only one). Loading it takes about 96
KB of free memory for a moment (the 64 KB hex text and the 32 KB program),
so with less, the Library menu reports "Out of memory" before Ed starts.

EdData.bin

EdData.bin goes in the calculator's DATA folder, the same folder as
EdSnippets.txt and the files you edit. Copy it there in USB disk mode
(SETUP, then System, then Enable USB Disk; the folder shows as DATA at the
top of the calculator's disk). Do not put it in STATE or library, and keep
its name exactly EdData.bin.

It holds only Ed's four fonts (8×16, 10×20, 12×24, 14×28, with their bold
forms), 30 KB in all: Ed itself has no font. The help screen and the pairs
that pack Ed's texts are in Ed. Ed reads from it only what it uses, each
part checked against a CRC-32 checksum built into the same Ed:

-   each time it opens a text, its header (if the read comes back wrong, Ed
    reads it once more);
-   the fonts of the screen that is up, as it comes up: the editor's (its
    text's, the 8×16 of the status and help lines and, with large menus, the
    10×20), or a list's (its rows' and its title bar's). A font another
    screen used is read again when you come back (3 to 10 KB, a short wait);
    one already in place is not. The room for them is the most Ed's fonts
    take on one screen, 21 KB (the 8×16, 10×20 and 14×28), not the 30 KB of
    all four. A font chosen with the SIN key or in Settings is read when you
    choose it.

DB48x's fonts are drawn by DB48x when a screen uses one: Ed gives it its
characters, one per line, up to 60 at a time, to draw with →Grob (at the
font's size), reads the bitmap back as text (→Str) into a data object made
for that (12 KB, less if memory is short) and dropped after, and keeps each
character centred on a step as wide as the font's digits (a wider letter, M
or W, spreads into its neighbours' margins), so that the text keeps its
columns. In the bars and the menus, letters are spaced as wide as they are,
as DB48x spaces them. A font takes 6 to 16 RPL calls to draw, each time a
screen needs it. Each draws no more lines than MaximumShowHeight shows (1280
pixels by default), so that Ed doesn't change it: DB48x takes about 0.25 s
to change a setting while Ed runs. Set lower than its default, it means more
calls; below 8 lines of a font, Ed raises it for each call and sets it back
(much slower). Either way the help line says "MaximumShowHeight is low:
DB48x's fonts draw slowly". So that DB48x has room for them, Ed leaves 24 KB
of RPL memory free while it runs, if its undo log still gets 48 KB (with
less memory, DB48x draws in smaller pieces). The biggest (the editor font,
28×54) need more room than Ed set aside: Ed takes it from the room to type
in (keeping at least 1 KB), then from the undo log (its oldest changes go,
keeping 4 KB), and says so if there isn't enough (a font in memory stands
for it). The calculator's own fonts (Mono, Skr mono, Free42) have only
ASCII: DB48x draws the other characters from its fonts, as it does on its
screens.

If the file is missing or wrong, Ed keeps working:

-   with DB48x's fonts only, standing for Ed's: Mono 22 for the text (for
    the 14×28), DB48x's help font for the bars and menus; SIN goes through
    DB48x's fonts (your choice is kept for when the file is back);
-   the help screen and the catalog as usual;
-   a message on the help line: No EdData.bin in DATA or
    EdData.bin is damaged or from another Ed.

Your text is never at risk from this file: it is only read, and only into
Ed's own memory. Ed.48s, EdData.bin and EdARM.bin go together: copy them
from the same release. A file from another release is refused (EdData.bin as
"from another Ed"; EdARM.bin quietly).

Keeping these out of Ed saves their size twice: once in the variable or
library file, once more in the copy DB48x makes to run it. While Ed runs,
what it reads of them stays at the end of its scratch: about 25 KB (4.2 KB
of catalog and 21 KB of fonts); when Ed isn't running, nothing.

EdARM.bin

EdARM.bin holds the assembly language's catalog, in the same DATA folder. It
comes in two parts:

-   First, what Ed keeps in memory while it runs: each entry's name and
    syntax, what the list's rows and the help line show, and what the filter
    and the language guess look up: 4.2 KB.
-   Then, for each entry, its one-line description and what it does in a few
    short paragraphs (flags, ranges, encodings, pitfalls, examples), 45 KB
    in all. These stay on the disk. When the catalog shows an entry, Ed
    reads just its block (at most a few hundred bytes, with ReadFileAt) into
    the free room it already has to type in, checks it, and keeps it while
    the entry stays selected; F5 and F6 scroll through it. The help line
    reads the description of the instruction under the cursor the same way,
    once, and again only for another instruction.

When an entry's block can't be read, a line after its syntax says why:
(No details: EdARM.bin is damaged or from another Ed.),
(No details: no EdARM.bin in DATA.) or, rarely,
(No details: no room to read them.). If the first part itself is missing or
damaged, there is no catalog, and the help line says so (for assembly
texts): No EdARM.bin in DATA: no catalog or
EdARM.bin is damaged or from another Ed.

Other languages will get their own file of this kind (their catalog and
whatever else is specific to them).

Or compile on the calculator: "EdCore_src.txt" RCL ASM 'EdCore' STO and type
the loop from Ed_loop.txt into Ed.

Always start Ed through Ed, not by running the machine code alone: the code
must run inside a program. Run at the outer level, DB48x keeps the last
arguments of the commands Ed evaluates; the old ones become garbage below
the running code, and the garbage collection of ASM (about a second after
opening, when Ed first builds) moves the code while it runs: a hard fault.
For the same reason the loop runs ClearError before the code: the collector
counts the last error's objects as live.

DB48x's garbage collector ignores the unused part of its return stack: older
firmware counted those stale entries as live, so an object from an earlier
run could survive the collection made before the code is copied, then die
below it as soon as Ed starts.

Using it

    "notes.txt" Ed     edit the file notes.txt in the DATA folder
    "prog.s.txt" Ed    an assembly file (the .s says so)
    "Prog" Ed          edit the global variable Prog (a text or a program)
    Ed                 the last file, where you left it

A name with a dot is a file in the calculator's DATA folder and must end in
.txt (DB48x stores other extensions as source, with quotes); without a dot
it is a variable. A file or variable that does not exist yet opens empty
with the message New file (...) on the help line (the reason DB48x gave,
e.g. No such file or directory: if you expected the file to be there, check
its folder and name), and is created when you save. Files written on a PC
with CR LF line ends are read with LF only. File names must match the case
of the name on the card: prog.txt and Prog.TXT are two different names.

Open (SHIFT F2, or VAR)

Open shows Ed's Open list:

-   Files in DATA... (selected when the list opens, so ENTER takes it) shows
    DB48x's own file screen on the DATA folder (.txt files): pick a file
    with the arrows and ENTER, or choose its new-file entry and type a name
    to start a new file (.txt is added if you leave it out). EXIT there
    comes back to the list.
-   Back to: name returns to the previous file or variable.
-   Then the global variables of the current directory. Type letters to
    narrow the list, ENTER to open the one selected. If nothing matches,
    ENTER opens (or creates) the name you typed: prog.txt for a file, Prog
    for a variable.

EXIT there cancels.

Started with no name and no EdState (the first time), Ed opens on an empty
variable named Untitled and shows this Open list at once: pick a variable,
type a new name to create one, or take Files in DATA... for the file screen.
EXIT there leaves you in Untitled, with Open (VAR, SHIFT F2) at hand as
usual.

The file screen is DB48x's own (SelectNewFile).

Files are saved in place at any time. A variable cannot be stored while
native code runs (storing moves RPL objects, and the running code with
them), so saving a variable leaves the editor, stores it, and comes back at
once: you see the screen blink. Files are the better choice for big sources,
and they are on the flash disk if anything goes wrong.

Memory: a file is read, saved and assembled in place, in Ed's buffer
(ReadFile, WriteFile, Assemble), so it needs about its size plus Ed (33 KB
for the running code, 23 KB of fonts and catalog, room to type and undo) and
what ASM needs to build it. The tests open, build and save a 145 KB file on
a simulated calculator with 335 KB of RPL memory. A variable is read without
a copy too, but storing it on the way out needs a second copy of the text.

EdState keeps the file name, cursor, font, menus and options between runs.
The variable EdClip keeps the clipboard: whatever you copied or cut is still
there after opening another file, quitting, or Run, and the next time you
start Ed (if memory is short when leaving, it is simply not kept). It is an
ordinary text variable: edit it or purge it as you like.

Languages

Each text gets a language when it opens:

-   RPL for a variable that holds a program (see RPL programs);
-   the one it had, if it is the text you were editing last time (EdState
    keeps it);
-   else from a second extension in a file name, since files in DATA end in
    .txt: prog.s.txt or prog.asm.txt for ARM assembly, main.c.txt or
    defs.h.txt for C, lib.rs.txt for Rust, tool.rpl.txt for RPL (any case);
-   else from the text: a program (« first) is RPL; lines starting with an
    instruction or directive from the catalog (two among the first 40 lines,
    or one in a text of one or two lines) are ARM assembly;
-   else text.

Settings' first row, Language, changes it for the text being edited.

                                                                                Text   ARM assembly     RPL                     C, Rust
  ----------------------------------------------------------------------------- ------ ---------------- ----------------------- ---------
  Editing, Find, Replace, Edit menu, undo, fonts                                yes    yes              yes                     yes
  Build, Run, build as you type, the error and build result in the status bar          yes (Assemble)   yes (CompileToObject)   
  Catalog, the instruction syntax on the help line, Labels, Go def                     yes                                      
  Snippets                                                                             yes                                      
  Comment                                                                              @                @                       // 

The menu keys of commands a language doesn't have show no label, and
pressing them says Not for this language (Settings: Language). C and Rust
have no helpers of their own yet: they edit as text, with Comment using //.
The plan is to give them their own catalog, help and snippets in EdData.bin.

RPL programs

A variable that holds a program, not a text, opens as its source: DB48x's
→Text of it, the indentation as two spaces a level. Fractions are written
1/4, not as the stack shows them (¹/₄, which doesn't compile back): Ed sets
BigFractions for that, then your display modes back. It is listed in the
Open list with the variables that hold a text.

When you save it (quitting, opening another, or Run), Ed builds it first. If
it compiles, the exit command stores it back as a program
(CompileToObject 'Name' STO), so the variable keeps working as a command. If
not, nothing is stored: Ed stays, says
Not stored: the program has an error (Build), and the status bar and help
line show the error as for any build. Fix it, undo, or quit with ← at Save
the changes? to leave the variable as it was.

A stored program does not keep its layout or its @ comments: DB48x keeps the
program, not its text, and lays it out again each time. A program you want
to keep with its comments goes in a text (a variable or a .txt file starting
with «), which Build, Run and auto build treat the same way.

Two modes

Keys are named as the DB48X keyboard overlay labels them. Where the DM42's
own labels differ: ⚙ is Σ+, yˣ is LOG, MTH is LN, '() is XEQ, VAR is RCL,
STK is R↓, X⇆Y is x≷y, ×10ⁿ is EEX, ◀ and ▶ are ▲ and ▼, = is R/S. SHIFT is
the yellow shift key; SHIFT SHIFT is pressing it twice (blue on the
overlay). On the calculator's screen, which has no ˣ, ⇆ or ⁿ, they show as
y^x, X<>Y and ×10^n.

NAV (the start) moves around and runs commands with single keys. EDIT types.
ENTER or = goes from NAV to EDIT, EXIT goes back. The status bar shows NAV,
or in EDIT abc, ABC (CAPS) or 123.

NAV mode

  Key                                                                               Key     
  ---------- ---------------------------------------------------------------------- ------- ------------------------------------------------------------------
  8 2 4 6    up, down, left, right                                                  ◀ ▶     page up, down, faster and faster when held
  7 / 9      line start (first non-blank, again: column 0) / end                    1 / 3   word left / right
  5          go to the label under the cursor (an instruction: its catalog entry)   0 / .   back / forward
  ⚙          catalog                                                                1/x     labels
  √x         find                                                                   yˣ      next (the name at the cursor)
  SHIFT ⚙    snippets                                                                       
  MTH        go to line                                                             '()     build
  STO        save                                                                   VAR     open another file
  STK        build and run                                                          SIN     next font in size (Ed's and DB48x's; each of Ed's, then heavier)
  TAN        menus 1 → 3 → 0                                                        −       column width 32 / 40 / 48 / 64 / full / 16 / 8
  X⇆Y        copy line                                                              +/−     cut line
  ×10ⁿ       paste lines                                                            ←       delete back
  ÷ / ×      undo / redo                                                            +       go to the build error
  ENTER, =   EDIT mode                                                              EXIT    quit (asks to save if changed)

With SHIFT: ◀ ▶ (or 7 / 3) file start / end, 8 / 2 page up / down, ← delete
forward, √x find and replace, ⚙ snippets, ÷ line numbers, × build as you
type on/off, − help line on/off, X⇆Y duplicate line, ×10ⁿ comment /
uncomment, TAN help screen. SHIFT SHIFT ⚙: settings. SHIFT SHIFT SIN: menu
size, two sizes (kept in EdState):

-   large (the default): menus 10×20 like DB48x's own;
-   medium: menus 8×16.

The status bar at the top has its own size in Settings (8×16, the default,
or 10×20), for the text and every list; the help line is 8×16.

SHIFT SHIFT COS: heavier text: every character one pixel bolder, at all
sizes (text, bars and menus), or back (kept in EdState).

EDIT mode

Letters are where DB48x's alpha mode puts them:

    ⚙ 1/x √x yˣ MTH '()    a b c d e f
    STO VAR STK SIN COS TAN  g h i j k l
    X⇆Y +/- ×10ⁿ             m n o
    7 8 9 ÷                 p q r s
    4 5 6 ×                 t u v w
    1 2 3                   x y z
    0 → :    . → ,    = → space    − → _

+ switches between small letters and the 123 layer (digits and the symbols
of assembly); from capitals it goes to 123 too. Hold + (in EDIT) for
capitals, as holding SHIFT does:

    ⚙ [   1/x ]   √x {   yˣ }   MTH (   '() )
    STO =  VAR :   STK !   SIN "   COS @   TAN ;
    X⇆Y <  +/- >   ×10ⁿ #    ÷ /   × *   − -
    0-9 digits    . ,    = space

SHIFT and SHIFT SHIFT type the characters printed on the DB48x keyboard
overlay for alpha mode, in either layer. Where the overlay shows a symbol Ed
cannot type (Σ, √, π…), the key has a closing bracket or an Ed function
instead. Other SHIFT keys type from the other layer (r SHIFT 4 types r4
without leaving letters).

    SHIFT        ⚙ tab   1/x ^    √x \     yˣ `    MTH )     '() (
                 VAR %    STK CAPS   SIN <    COS =    TAN >
                 X⇆Y comment       7 8 9 ÷ 4 5 6 × 1 2 3 − 0 → digits, / * -
                 . → .    = → «  + → +   ◀ ▶ line up / down   ← delete forward
    SHIFT SHIFT  ⚙ file start  1/x file end  √x page up  yˣ undo  MTH redo
                 '() '   STO word right  VAR word left  STK page down
                 SIN line start  TAN line end
                 ENTER "   X⇆Y ~   ← newline   7 ?   8 ]   9 [   ÷ /
                 4 #   5 »   6 |   × *   1 &   2 @   3 $   0 ;   . }   = {   + !
                 ◀ ▶ page up / down

Capitals. Hold SHIFT for about half a second (the key repeat delay in the
settings) to switch CAPS lock on or off: the status bar shows ABC. A quick
tap is still SHIFT. Hold a letter instead of tapping it to type its capital
(with CAPS on, its small letter), for a single capital such as mYvar;
letters do not repeat. SHIFT STK also switches CAPS.

As in DB48x, typing (, [, { or " types the pair with the cursor in between,
and typing the closing character just before the same one steps over it, so
typing [r1] in full also gives [r1]. A plain . is SHIFT . in both layers, as
on the overlay; , is the unshifted . key.

In EDIT, ◀ and ▶ move left and right (as in DB48x's command line); keys that
move or delete repeat when held.

Menus (F1–F6)

                F1      F2         F3         F4     F5                     F6
  ------------- ------- ---------- ---------- ------ ---------------------- --------------
  —             Build   Catalog    Go def     Back   Fwd                    Next
  SHIFT         Save    Open       Labels     Undo   Edit (the Edit menu)   Line (go to)
  SHIFT SHIFT   Run     Settings   Snippets   Redo                          Help

Back and Fwd sit side by side; Find, Replace and Comment are in the Edit
menu (and still on √x, SHIFT √x and SHIFT +/− in NAV).

The Edit menu and selections

Edit (SHIFT F5) swaps the menus for the Edit menu; its F6, ↑, brings the
main menus back.

                F1       F2      F3       F4        F5        F6
  ------------- -------- ------- -------- --------- --------- ----------
  —             Select   Copy    Cut      Paste     Find      ↑ (back)
  SHIFT         Line     Word    All      Delete    Replace   Dup
  SHIFT SHIFT   Upper    Lower   Indent   Outdent   Comment   Undo

Edit's key has its top right corner cut, the mark of a key that opens a
menu.

Select starts a selection at the cursor (Select again: none). Move the
cursor with any key that moves it: the text between is shown inverted, and
the status bar shows SEL. Line selects the cursor's line (again: the next
one too), Word the name at the cursor, All the whole text. EXIT drops the
selection.

With a selection:

-   Copy and Cut take it (also X⇆Y and +/− in NAV, as for lines); without
    one they take the line, as before, and copying again adds the next line.
-   Paste puts the clipboard in place of the selection. Without one, a
    selection pasted goes at the cursor, lines at the start of the cursor's
    line.
-   Delete, ← and the delete key remove it; typing replaces it.
-   Upper and Lower change its letters (no selection: the name at the
    cursor). Indent and Outdent move its lines 8 spaces right or up to 8
    spaces (or a tab) left (no selection: the cursor's line); the text stays
    selected, so they can be repeated.

Each of these is one change for Undo, even when it deletes and inserts (the
undo log groups them). The clipboard holds 3 KB; a selection changed by
Upper, Lower, Indent or Outdent can be up to 16 KB.

TAN in NAV mode still changes the rows of menus (1, 3, 0), SIN the font, −
the column width; all three are in the settings too. ENTER and EXIT switch
between EDIT and NAV, as before.

A long label falls back to the bar font so it fits (with DB48x's fonts, its
letters closer together too). Hold a menu key: its slot shows the key that
does the same thing, if there is one (SHIFT F2, Open: VAR; S for SHIFT, SS
for SHIFT SHIFT); nothing runs. A menu key's command runs when the key comes
up. With 3 rows the row the F keys use now is black. With 1 row it changes
with SHIFT. With 0 rows the F keys still work.

The busy icon

While RPL runs (a build, a load, a garbage collection), DB48x draws its busy
icon, a moving ▶ (● while collecting), at the top right, over Ed's status
bar. With Hide busy icon on (the default), Ed runs 1 FREEZE when it starts:
DB48x leaves a frozen header alone, icon included. When Ed quits, and before
a program it runs, 0 FREEZE lifts the freeze and has DB48x redraw its whole
screen: header, stack and menus as they were (0 FREEZE doing that is a DB48X
extension). Turned on in the settings, it takes effect at once; turned off,
at the next start.

DB48x's screen after Ed

DB48x redraws only what it knows changed, and Ed drew over all of it. When
Ed quits, 0 FREEZE makes DB48x redraw everything: header, stack, and its
menu on the page it was on, with its own number of menu rows.

Keys pressed while RPL runs

DB48x checks the keyboard while any RPL runs (the moving ▶ busy icon at the
top right). It takes keys from the queue, and EXIT stops the running
program. When that happened during Ed's builds, loads or exit, keys were
lost, an EXIT halted Ed's own loop (the icon kept running), and the exit
could leave objects and an error on the stack. Ed now moves waiting keys
into its own queue before each RPL call and clears the queue before it
leaves. Open (SHIFT F2) now loads the new text in place, without restarting
Ed, unless the current text is a changed variable that has to be stored
first. The clipboard is kept across an open, and between runs in EdClip.

EXIT while Ed builds

With the firmware change in tools/db48x-patches/ (0003), EXIT pressed while
ASM runs cancels the build (it runs again when the keys stop) and then acts
as a normal key. Without it, the rest of the interrupted RPL could run later
and leave objects on the stack.

Leaving with EXIT

When you quit, Ed takes every key until none has come for 0.3 s (1.5 s at
most) before it hands back to RPL. EXIT tapped several times to leave is
absorbed there: a key that reaches DB48x while the RPL around Ed is ending
can halt it, leaving its flag on the stack. Saving a variable, opening
another file or running a program does not wait (the keys typed next are for
Ed or the program).

Catalog and lists

Type to filter (letters as in EDIT, + for digits), ← erases, ◀ ▶ move (held,
they repeat as in the text), SHIFT ◀ ▶ by a page, SHIFT SHIFT ◀ ▶ to the
first and last, ENTER, EXIT. In the help screen, which has no filter, 8 and
2 move too and 9 and 3 page. In the catalog, an instruction's form finds its
entry when no name starts so: movlt, adds.w or vcmp.f32 list mov, add or
vcmp. F1–F4 show all, instructions, syntax (directives, and notes on
conditions, registers, immediates…), the rpl API. The selected entry shows
at the bottom: its syntax, a one-line description, then what it does in more
detail (flags, ranges, encodings, examples), read from EdARM.bin as you
select it. F5 and F6 scroll that text, as in the snippets list; held, they
repeat.

Settings

SHIFT SHIFT ⚙ in NAV mode, or SHIFT SHIFT F2, lists the settings with their
values. ◀ ▶ choose one, ENTER, 6 or + give it the next value, 4 or − the one
before; EXIT goes back to the text. EdState keeps them.

  Setting             Values (the default in bold)
  ------------------- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Language            text, ARM assembly, C, Rust, RPL: found for each text, see Languages (kept in EdState for the text being edited)
  Text font           Ed's four sizes: 8 x 16, 10 x 20, 12 x 24, 14 x 28, and DB48x's 13 fonts (SIN steps through them all, smallest to biggest, Ed's with their heavier forms; this list is in the same order). In Ed's two big ones, lines sit one pixel closer when that fits one more line: five lines of 14 x 28 with three menu rows
  List font           the help screen, catalog, labels, settings, snippets and Open list: 8 x 16, 10 x 20, 12 x 24, 14 x 28, or one of DB48x's
  Status bar          the bar at the top, in the text and every list: 8 x 16, 10 x 20
  Menu size           large, medium (as SHIFT SHIFT SIN)
  Heavier text        off, on (as SHIFT SHIFT COS)
  Menu rows           1, 3, none (as TAN)
  Column width        32, 40, 48, 64 characters, whole screen, 16, 8 (as −)
  Line numbers        off, on (as SHIFT ÷)
  Help line           off, on (as SHIFT −)
  Smooth scrolling    off, slow, medium, fast: 8, 16, 32 lines a second, see below
  Wrap long lines     off, on: a line longer than the column goes on over the rows below it (no line number there, a dotted mark at each cut); up and down move a row, at the same column; the view scrolls by rows, so a line taller than the screen can be read too. Smooth scrolling is not used while wrapping
  Key repeat after    250, 380, 500, 700 ms: how long a key is held before it repeats
  Key repeat every    25, 35, 45, 70, 100 ms: then how often (while the text slides, it goes at the scrolling speed instead)
  Build as you type   off, on (as SHIFT ×)
  Build after         0.5, 0.9, 1.5, 3 s without a key before building
  Pair ( [ { "        off, on: typing one types its pair
  Indent new lines    off, on: a new line starts with the indentation of the one before
  Hide busy icon      off, on: DB48x does not draw its busy icon (top right) over the status bar while Ed builds or loads; see below
  Show slide speed    off, on: after each slide, the help line says how many frames it took in how many ms (not kept in EdState)

Position bar

Right of the text, a thin vertical line with a dot shows where the view is
in the whole text: the dot at the top at the start, at the bottom at the
end. It follows the text as it slides. When the whole text fits on the
screen there is no bar. The bar takes 6 pixels, so a line holds one
character less in the 10×20, 12×24 and 8×16 fonts.

Faster and faster

Holding ◀ or ▶ in NAV (page up / down; SHIFT ◀ ▶ in EDIT, line up / down,
and SHIFT SHIFT ◀ ▶, pages) starts at the usual speed, then goes faster the
longer it is held: each repeat moves 1 + (t / 0.6 s)² lines or pages, t
being how long it has repeated, so twice as fast after 0.6 s, 5 times after
1.2 s, 26 times after 3 s, and 64 times (the most) from 4.8 s. With smooth
scrolling the text slides that much faster too. Let go and it stops where it
is; the next press starts slow again. 8 and 2 in NAV move a line at a time
at an even pace.

Smooth scrolling

When the view moves by up to a column (a line past the edge, page up or
down), the text slides there instead of jumping. A farther jump (go to a
line, find) jumps. The text keeps moving while Ed waits for keys, and a key
that moves the view again only changes where it goes: holding an arrow
scrolls at an even pace, and going back up turns it around without a stop.
The text moves at an even speed: slow 8 lines a second, medium 16, fast 32;
a held arrow repeats as fast as the text gets there, so the speed is the
scrolling speed. Far behind (a page down), it catches up faster. The cursor
is drawn apart while the text slides: it moves with its line.

The new screen is drawn once, off the screen. Then each frame shifts the
text area by a few rows of pixels, copies in the rows of the new text that
come into view, and sends only the text area's lines to the LCD (only the
lines of the bars that changed are sent with them). A frame is about 32,000
instructions, so sending the lines to the LCD is what sets the frame rate:
each frame moves as far as the time spent says, so the speed is the same
whatever the rate, but at a low rate a fast speed moves several pixels a
frame and looks less smooth than a slow one. With several columns all the
columns shift at once, which is how the text flows from one to the next.
Show slide speed gives the frames and time of each slide.

Next (yˣ)

Next (yˣ in NAV mode, or F6) does what you most likely mean from where the
cursor is:

-   On the text just found (by Find, √x or F5, or by an earlier Next), it
    goes to the next place that text is.
-   Anywhere else, it goes to the next place the name under the cursor is
    used (r4, loop, U_DMCP...), as a whole name: r4 does not stop at r40 or
    r4x. That name becomes the text to find, so the next Next goes on with
    it.

After the end it goes on from the top. Find with a text typed looks for it
anywhere, as before; moving off it onto another name and pressing Next
switches to that name.

Snippets

SHIFT ⚙ in NAV mode (or SHIFT SHIFT F3) lists ready-made pieces of code, to
type less on the calculator's keyboard. Type to filter by name, ENTER
inserts the one selected at the start of the cursor's line, with the cursor
where you are meant to type (one undo takes it out).

Each snippet starts with a few comment lines saying what it does, what it
takes and gives, and what it needs; the selected one's first four lines show
under the list. F5 and F6 scroll that preview up and down (held, they
repeat), to read the whole snippet before inserting it. A row too wide for
the screen scrolls sideways once selected, after a pause, so its whole
description can be read. A label of the snippet that the text already has
gets the next number, and so do its uses in the snippet: a second loop
brings lp_next2 and lp_done2, a third lp_next3; jt_0 becomes the next free
jt_ number. So the same snippet can go in several times.

A snippet can be up to 15 KB (a bigger one is refused with a message, never
cut). Opening the list, Ed reads the snippets file (46 KB) a piece at a time
(8 KB at most) and keeps only an index: where each snippet is, its name and
description. Showing or inserting one reads its text alone. Both go in the
free room Ed has to type in, or in the unused end of the undo log when that
is bigger, so even a big text with 4 KB to spare lists them all. A snippet
too big for that room says so when inserted.

  Name                                                                                       
  ------------------------------------------------------------------------------------------ --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  prog                                                                                       A whole program: DMCP and work area constants, start (work area, CPUID: which calculator, DMCP and its data, the screen), quit
  keys                                                                                       .equ for every key code, named as the overlay labels them (K_ENTER, K_LEFT...)
  fn, fn.big, fn.leaf                                                                        Routines: saving r4-r6, saving r4-r8, r10, r11 with 8 bytes of locals, calling nothing
  loop, loop.down, if, ite, clamp, jump.table                                                Control flow
  addr, table, text                                                                          Labels are offsets: an address, a table entry, a text (directives such as .equ and .ltorg are in the catalog)
  dmcp                                                                                       Calling DMCP for this calculator (prog finds it: CPUID tells the original DM42 from the DM42n and DM32)
  dmcp.all                                                                                   Every DMCP function, 195 .equ with their offsets, arguments and results, the names of the SDK in capitals (SYS_DELAY, LCD_LINE_ADDR...): the same names as prog's, which it replaces
  rpl.depth, rpl.pushint, rpl.popint, rpl.pushtext, rpl.poptext, rpl.pushreal, rpl.popreal   The RPL stack
  rpl.eval, rpl.load, rpl.store, rpl.error, rpl.exit                                         Running RPL, a variable read with a default, stored when quitting (a tail call: storing moves the code), an error message, EXIT pressed
  rpl.readfile, rpl.writefile                                                                Reading a file of DATA into a buffer, writing a buffer to one
  scr.pixel, scr.rect, scr.clear, scr.show, scr.line                                         The screen
  key.wait, key.poll, key.flush, key.held, key.case                                          Keys
  time.ms, time.frame, beep, power.wait                                                      Time (now_ms), a steady loop, sound, and sleeping with auto power-off as DB48x does
  str.len, str.eq, str.copy, str.num, str.int, mem.copy, mem.fill                            Texts (writing and reading decimal numbers) and memory
  math.mod, math.abs, math.fixed, rand, fp.int                                               Numbers

They come from what the games (db48-games, db48-chess) and Ed itself repeat,
and follow their conventions, set up by prog: r11 is the work area and r9
DB48x's API table (keep both), U_BASE the address of offset 0 (labels are
offsets from the start: add it for an address), U_DMCP and U_SDB DMCP and
its system data on the calculator the program runs on, U_LCD screen line 0.
Each step is commented.

The rpl calls themselves (rpl Depth, rpl ReadFile...) need no snippet: the
catalog lists all of them (its rpl kind, F4), with what each takes and
gives, and the help line shows a call's syntax as you type it.

They are in EdSnippets.txt, in the DATA folder, which Ed reads only while
the list is up, and then one snippet at a time, so they cost no memory
otherwise. It is plain text: change them, or add your own. Each one starts
with a line @@ name description and runs to the next such line; <> marks
where the cursor goes.

How it works

EdCore is about 32 KB of Thumb-2 code and data, assembled by GNU as on a PC
or by ASM on the calculator (the build checks both give a working program).
The text is in a gap buffer inside a text object pushed on the RPL stack
(the "scratch"), next to the undo log, clipboard and list area: native code
cannot allocate memory, but the bytes of an object it pushed are its own.
ASM collects garbage, which can move the scratch down; a signature in its
header lets the editor find it again after each call that may allocate.
Files are read and written straight into and from the buffer with the native
API's ReadFile and WriteFile, and building calls Assemble on the buffer (the
gap moved to the end first): no copy of the text. The error comes back as
Line N: message. They take the buffer as a stack level and offset, not an
address: DB48x resolves it after its own allocations, since those can move
it.

The sizes: the scratch gets the text, room to type (a quarter of what is
free, 4–64 KB), and the undo log the rest, keeping aside what building needs
(about half the text plus 16 KB), 6 KB, and 24 KB for DB48x to draw its
fonts in (from the undo log, if it keeps 48 KB); 512 KB at most. When the
room to type runs out, save and open the file again.

The size: about 31 KB of code and strings, the help screen (2.3 KB), the
pairs (0.5 KB) and 3 KB of tables (key maps, menus and their shortcuts,
settings). The fonts (up to 8 pixels wide a glyph row is a byte, up to 16
two, up to 32 four) are in EdData.bin or drawn by DB48x, the catalog in
EdARM.bin; Ed reads from them only what it shows (native API 4's ReadFileAt
reads part of a file), into the end of the scratch or its free room. The
catalog's syntax and the help screen are packed (byte pairs: an unused byte
stands for a frequent pair, recursively; 8 KB become 4.7 KB), and so are the
catalog's descriptions and details with the same pairs; they are unpacked as
they are shown.

EdData.bin's format, all numbers little-endian:

  Offset   Size      What
  -------- --------- -----------------------------------------------------------------------------------------------------------
  0        4         EdD1
  4        4         CRC-32 (as zlib's) of the first part after these 8 bytes (the section table)
  8        2         Number of sections, then 2 zero bytes
  12       12 each   Per section: its name (4 bytes: FNT1, FNT2, FNT3), offset and length from the file's start (4 bytes each)
  …                  The sections, each starting on a multiple of 4, each read when used

EdARM.bin is made the same way (EdA1): its first part holds CATT (per entry:
the offset of its name and syntax, its kind and where its block is) and CATS
(names, syntax); then come the blocks, one per entry: a CRC-32, then the
description and the paragraphs of the details.

Ed's code knows the offsets of its build (D_*, X_* in src/consts.s), the CRC
of each first part (D_CRC, X_CRC) and of each part read later (D_FNT1C…);
tools/gendata.py writes the files and those constants.

Ed is the RPL loop around it: EdCore leaves 0 to quit, 1 to start again, or
2 with a program to run first.

Limits

-   Unless Wrap long lines is on (Settings), lines are not wrapped: a long
    line is cut at the column edge (a dotted mark shows it), and the
    cursor's line scrolls sideways.
-   Besides ASCII, the characters RPL shows have glyphs:
    « » × ÷ √ ∛ → ↓ ↔ ≤ ≥ ≠ ≈ π Π Σ Γ Δ Φ Ω α β δ θ λ μ ν ρ σ ∞ ° ± · … ∈ ∩ ∪ − ∂ ∫ ∠ ∡ ⊿ ′ ″ ‹ › ℏ Å À é ℂ ℚ ℝ ℮ ⅈ ⅉ Ⓒ Ⓓ ⓧ,
    the planets' signs of the constants (♀ ♂ ♁ ☾ ☿ ♃ ♄ ♆ ⛢), the superscript
    and subscript digits and ⁻, DB48x's exponent mark ⁳, and the overlay's
    key symbols; ∑ ∏ ⋅ ⨯ ∆ Ω and thin spaces use those of Σ Π · × Δ Ω and
    space. Those Terminus lacks are drawn from its glyphs by
    tools/glyphsynth.py. Others show as a box (they are kept as they are).
-   Run stores and leaves: the program runs outside the editor, which comes
    back when it ends.

Source

  File                              
  --------------------------------- -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  src/head.s                        Memory map, start, main loop, quit
  src/buffer.s                      Gap buffer, lines, undo log
  src/draw.s                        Pixels, rectangles, glyphs, strings
  src/view.s                        Layout, columns, cursor, status, help line, menus
  src/keys.s                        Waiting for keys (repeat, auto build, power), key maps
  src/cmds.s                        Moving, typing, lines, options, history, go to definition, find/replace
  src/rplio.s                       Arguments, EdState, scratch, load, save, build, run, exit
  src/ui.s                          Prompts, catalog lookup, lists
  src/strings.s                     Messages and the RPL evaluated
  tools/gendata.py                  Generates src/consts.s, src/data.s (key maps, menus and their shortcuts, settings, the help, the pairs) and build/EdData.bin (the other fonts), build/EdARM.bin (the catalog and its details)
  tools/catalog.py                  The cheat sheet: syntax and description of each entry
  tools/catdetail.py                The catalog's details, in build/EdARM.bin after its first part
  tools/snippets.py                 The snippets, written to dist/EdSnippets.txt
  tools/fonts/                      Terminus 16/20/24/28 (bitmap-fonts collection; the editor uses the bold faces; Tamzen and Ctrld, no longer used, are kept for comparison)
  build.py                          Builds dist/, the release files; --test runs the tests too
  tools/build.py                    Builds Ed: the two files gamebuild.py makes, then Ed.48s, Ed_loop.txt, EdData.bin, EdARM.bin and EdSnippets.txt
  tools/gamebuild.py                The build shared with db48-games: assembles with GNU as, checks the stripped source, the version from git
  tools/db48asm.cc                  DB48x's assembler on the PC, for the tests (build.py compiles it)
  tests/emu.py, tests/t_*.py        Quick tests: Unicorn, a small mock RPL, DB48x's real assembler behind ASM (t_snippets.py: every snippet assembles, and a program made of them runs)
  tests/simrun.py, tests/t_sim.py   Tests on the real DB48x runtime: the simulator running native code with Unicorn
  tools/db48x-patches/              Three DB48x commits, now in its built-in-assembler branch (kept for reference): the simulator runs native code with Unicorn; the simulator's key_tail() fix; EXIT during a native Evaluate fails it cleanly
  tools/db48x-native-pin.patch      Superseded, kept for reference: a garbage collection that never moves running native code. DB48x's garbage collector fix made it unnecessary

Building on a PC

The release files are not kept in the repository: they are built from the
sources. You need Python 3 and the ARM binutils (binutils-arm-none-eabi on
Debian/Ubuntu, arm-none-eabi-binutils on Homebrew); the tests also need a
C++ compiler and pip install unicorn pillow.

    python3 build.py            # dist/: Ed.48s, EdCore_src.txt, Ed_loop.txt, EdData.bin, EdARM.bin, EdSnippets.txt
    python3 build.py --test     # and run the tests

The build assembles Ed with GNU as, which gives the same bytes as the
calculator's ASM for this code, and checks that the stripped source gives
exactly the same program as the full one. --test runs the tests twice, with
the emulator acting as a DM42n and as an original DM42.

The tests run DB48x's real assembler behind ASM: db48asm on the PATH, or
DB48ASM=path/to/db48asm. Without either, build.py compiles it into
build/db48asm from a checkout of gvessere/db48x (branch built-in-assembler),
DB48X=path/to/db48x, by default ../db48x. Two tests run only when what they
need is there:

    CHESS_SRC=path/to/Chess_src.txt python3 build.py --test   # t_features.py: a big source
    DB50X_SIM=path/to/db50x python3 build.py --test           # t_sim.py: see below

Each test also runs alone, as python3 tests/t_edit.py after a build.
t_sim.py without DB50X_SIM uses ../db48x/db50x.

Releases

Pushing a tag that starts with v (for example
git tag v1.0 && git push origin v1.0) makes the build workflow build and
test Ed and publish a release with the files from dist/. Every push and pull
request is built and tested the same way.

Every build knows its version, from git: the latest v tag and the commit,
like v1.1 a299f1b on the tagged commit itself, v1.1+3 c0ffee1 three commits
after it, with a * at the end when built with uncommitted changes. The build
prints it, and Ed shows it at the top of its help screen (SHIFT TAN in NAV
mode). In the sources, $VERSION$ becomes that text and $VERSION_LEN$ its
length (see tools/gamebuild.py).

Testing on the real runtime

The stock simulator compiles native code out, so the quick tests mock RPL.
With the commits in tools/db48x-patches/ on the built-in-assembler branch,
the simulator runs Code objects with Unicorn when it is installed, with RPL
memory mapped in place: the real API, RPL, ASM, files and variables (with
Unicorn installed, two tests of the native suite that expect native code not
to run in the simulator fail). DMCP is emulated: keys come from a script
(ED_KEYS: key codes, wait:MS, shot:NAME to dump the screen to
$ED_SHOTS/NAME.pbm; rkey:N, eval:N and post:N type into DB48x's own queue as
if while RPL runs: now, as the next Evaluate starts, after the native code
returns), and ED_TRACE=1 prints every API call. It also reports if the
running code moves in memory while it runs, which would crash on the
calculator. On Linux with libunicorn-dev and Qt 6:

    git am path/to/db48-ed/tools/db48x-patches/*.patch
    make color-dm32-sim
    QT_QPA_PLATFORM=offscreen ED_KEYS=keys ./db50x -H -F Ed.48s -E '"prog.txt" Ed'

Next

-   Completion from n-grams or a small model (the catalog and label
    completion already insert the rest of a name).
-   A debugger: breakpoints, registers and memory, stepping, and changing
    the code while it runs.
