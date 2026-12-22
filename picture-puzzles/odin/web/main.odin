#+build js
package main

// Picture Puzzles' page: the listing's screen (clocks and moves at the left, the picture between
// its letters), pieces switched by letter or by tapping two. Rules and pictures in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 480
CW :: 8
CH :: 24
PANEL_Y :: 12 * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
GREEN :: 0x8ad06a
BTN :: 0x182420
INK :: 0x060a08

COLOURS := [4]u32{TEXT, GOLD, GREEN, DIM}
T_GOLD :: 1
T_GREEN :: 2
T_DIM :: 3

State :: enum {
	Title,
	Playing,
	Peeking, // the clocks run on, as in the listing's own loop while you think
	Done,
}

Best :: struct {
	moves, seconds: int, // 0: none yet
}

App :: struct {
	state:      State,
	g:          game.Game,
	pick:       int, // the first piece's place, or -1
	total:      f32,
	this:       f32,
	flash:      f32,
	swapped:    [2]int,
	best:       [game.Puzzle]Best,
	new_record: bool,
	scr:        trs80.Screen,
	t:          f32,
}

app: App

NAMES := [game.Puzzle]string {
	.Letter     = "LETTER FROM CAMP",
	.Diamond    = "DIAMOND",
	.Jigsaw_Man = "JIGSAW MAN",
	.Milk_Truck = "MILK TRUCK",
	.Abstract   = "ABSTRACT",
	.Sailboat   = "SAILBOAT",
	.Castle     = "CASTLE",
	.Tangle     = "TANGLE",
}
LEVELS := [game.Puzzle]string {
	.Letter     = "(BEGINNERS ONLY)",
	.Diamond    = "(RATHER EASY)",
	.Jigsaw_Man = "(MEDIUM)",
	.Milk_Truck = "(DIFFICULT)",
	.Abstract   = "(NEARLY IMPOSSIBLE)",
	.Sailboat   = "(NEW: EASY)",
	.Castle     = "(NEW: MEDIUM)",
	.Tangle     = "(NEW EVERY TIME)",
}

ID_PUZZLE :: 1 // + puzzle
ID_PEEK :: 20
ID_MENU :: 21
ID_AGAIN :: 22
ID_BACK :: 23
ID_PIECE :: 40 // + place

main :: proc() {
	game.seed(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	buf: [16]u8
	get :: proc(key: string, buf: []u8) -> int {
		if v, ok := gfx.store_get(key, buf); ok {
			if n, nok := strconv.parse_int(v); nok {return n}
		}
		return 0
	}
	for p in game.Puzzle {
		app.best[p].moves = get(fmt.tprintf("moves%d", int(p)), buf[:])
		app.best[p].seconds = get(fmt.tprintf("seconds%d", int(p)), buf[:])
	}
}

begin :: proc(p: game.Puzzle) {
	game.start(&app.g, p)
	app.state = .Playing
	app.pick = -1
	app.total = 0
	app.this = 0
	app.flash = 9
	app.new_record = false
	gfx.tone(440, 90, .Square, 0.04)
}

pick :: proc(place: int) {
	if app.state != .Playing {return}
	if app.pick < 0 {
		app.pick = place
		gfx.tone(523, 40, .Square, 0.035)
		return
	}
	if app.pick == place { // reading: the same letter twice lets go of the piece
		app.pick = -1
		gfx.tone(262, 40, .Square, 0.035)
		return
	}
	game.switch_pieces(&app.g, app.pick, place)
	app.swapped = {app.pick, place}
	app.pick = -1
	app.flash = 0
	app.this = 0
	gfx.tone(392, 45, .Square, 0.04); gfx.tone(587, 60, .Square, 0.04, 50)
	if game.solved(&app.g) {done()}
}

done :: proc() {
	app.state = .Done
	b := &app.best[app.g.puzzle]
	s := max(1, int(app.total))
	if b.moves == 0 || app.g.moves < b.moves {
		b.moves = app.g.moves
		app.new_record = true
		gfx.store_set(fmt.tprintf("moves%d", int(app.g.puzzle)), fmt.tprintf("%d", b.moves))
	}
	if b.seconds == 0 || s < b.seconds {
		b.seconds = s
		app.new_record = true
		gfx.store_set(fmt.tprintf("seconds%d", int(app.g.puzzle)), fmt.tprintf("%d", s))
	}
	for f, i in ([]f32{523, 659, 784, 1047}) {gfx.tone(f, 130, .Square, 0.04, 120 + f32(i) * 130)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.25))
	app.t += d
	app.flash += d
	if app.state == .Playing || app.state == .Peeking {
		app.total += d
		app.this += d
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	switch app.state {
	case .Title:
		if c >= '1' && c <= '8' {begin(game.Puzzle(c - '1'))}
	case .Playing:
		switch c {
		case 'A' ..= 'P':
			pick(c - 'A')
		case 'U':
			app.state = .Peeking
		case 'X':
			app.state = .Title
		}
	case .Peeking:
		if c == gfx.KEY_SPACE || c == 'U' || c == gfx.KEY_ENTER {app.state = .Playing}
	case .Done:
		if c == 'Y' || c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {app.state = .Title}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_PIECE:
		pick(id - ID_PIECE)
	case id == ID_PEEK:
		app.state = .Peeking
	case id == ID_BACK:
		app.state = .Playing
	case id == ID_MENU:
		app.state = .Title
	case id == ID_AGAIN:
		begin(app.g.puzzle)
	case id >= ID_PUZZLE && id < ID_PUZZLE + len(game.Puzzle):
		begin(game.Puzzle(id - ID_PUZZLE))
	}
}

// ---- drawing ----

clock :: proc(s: int) -> string {
	return fmt.tprintf("%d:%02d", s / 60, s % 60)
}

// Where a place's piece is printed (line 100).
place_pos :: proc(i: int) -> int {
	return i < 8 ? 27 + 64 * (i + 1) : 39 + 64 * (i - 7)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	s := &app.scr
	g := &app.g
	trs80.cls(s)
	trs80.print_at(s, 64, "TOTAL TIME USED")
	trs80.print_at(s, 128 + 5, clock(int(app.total)))
	trs80.print_at(s, 256, "TIME THIS MOVE")
	trs80.print_at(s, 320 + 5, clock(int(app.this)))
	trs80.print_at(s, 448, "TOTAL NUMBER OF")
	trs80.print_at(s, 512, fmt.tprintf("MOVES: %d", g.moves))
	peek := app.state == .Peeking
	for i in 0 ..< game.PIECES {
		pos := place_pos(i)
		row := g.art[peek ? i : g.at[i]]
		tint := u8(0)
		lettered := u8(T_DIM)
		if app.state == .Playing {
			if i == app.pick {
				tint = T_GOLD
				lettered = T_GOLD
			}
			if app.flash < 0.4 && (i == app.swapped[0] || i == app.swapped[1]) {tint = T_GREEN}
		}
		if app.state == .Done {tint = int(app.flash * 5) % 2 == 0 || app.flash > 2 ? T_GREEN : 0}
		trs80.print_at(s, pos, string(row[:]), false, tint)
		trs80.print_at(s, i < 8 ? 22 + 64 * (i + 1) : 54 + 64 * (i - 7), string([]u8{u8('A' + i)}), false, lettered)
		if app.state == .Playing {
			// the letter's gap taps too
			x := i < 8 ? 20 * CW : 39 * CW
			gfx.zone(x, (i % 8 + 1) * CH, (i < 8 ? 19 : 19) * CW, CH, ID_PIECE + i)
		}
	}
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
	if app.state == .Playing && app.pick >= 0 {
		gfx.frame((place_pos(app.pick) % 64) * CW - 2, (app.pick % 8 + 1) * CH - 1, 12 * CW + 4, CH + 2, GOLD)
	}
	gfx.text_c(39 * CW, 9 * CH + 8, NAMES[g.puzzle], DIM)

	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
	y := PANEL_Y + 14
	b := app.best[g.puzzle]
	switch app.state {
	case .Playing:
		if app.pick < 0 {
			gfx.text(16, y, "SWITCH PIECE ?", TEXT, 2)
		} else {
			gfx.text(16, y, fmt.tprintf("SWITCH PIECE %c FOR PIECE ?", rune('A' + app.pick)), TEXT, 2)
		}
		gfx.text(16, y + 28, "TYPE TWO LETTERS, OR TAP TWO PIECES.", DIM)
		gfx.button(16, y + 60, "U: SEE THE UNSCRAMBLED PUZZLE", ID_PEEK, TEXT, BTN)
		gfx.button(16, y + 88, "X: CHOOSE ANOTHER PUZZLE", ID_MENU, TEXT, BTN)
	case .Peeking:
		gfx.text(16, y, "THE UNSCRAMBLED PUZZLE", TEXT, 2)
		gfx.button(16, y + 60, "RETURN TO PUZZLE (SPACEBAR)", ID_BACK, INK, GOLD)
	case .Done:
		gfx.text(16, y, fmt.tprintf("YOU FINISHED IN %d MOVES", g.moves), GOLD, 2)
		gfx.text(16, y + 28, fmt.tprintf("YOUR TIME WAS %s. IT COULD BE DONE IN %d.%s", clock(max(1, int(app.total))), g.par, app.new_record ? " A NEW BEST!" : ""), TEXT)
		gfx.button(16, y + 60, "ANOTHER PUZZLE (Y)", ID_MENU, INK, GOLD)
		gfx.button(200, y + 60, "THIS ONE AGAIN", ID_AGAIN, TEXT, BTN)
	case .Title:
	}
	if b.moves > 0 {gfx.text(16, H - 24, fmt.tprintf("BEST: %d MOVES, %s", b.moves, clock(b.seconds)), DIM)}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "PICTURE PUZZLES", GOLD, 3)
	lines := [?]string {
		"THE PIECES OF THE PUZZLE YOU SELECT WILL BE SCRAMBLED.",
		"SWITCH ONE PIECE FOR ANOTHER UNTIL ALL PIECES ARE IN",
		"THEIR CORRECT POSITIONS. YOU DO NOT HAVE A TIME LIMIT:",
		"THE CLOCK IS JUST FOR YOUR REFERENCE.",
	}
	for l, i in lines {gfx.text(36, 62 + i * 14, l, TEXT)}
	gfx.text(36, 134, "#  TITLE OF PUZZLE     SKILL LEVEL", DIM)
	gfx.text(388, 134, "YOUR BEST", DIM)
	for p in game.Puzzle {
		y := 150 + int(p) * 28
		gfx.rect(28, y, W - 56, 24, BTN)
		gfx.zone(28, y - 2, W - 56, 28, ID_PUZZLE + int(p))
		gfx.text(36, y + 8, fmt.tprintf("%d  %s", int(p) + 1, NAMES[p]), TEXT)
		gfx.text(36 + 23 * 8, y + 8, LEVELS[p], DIM)
		b := app.best[p]
		if b.moves > 0 {gfx.text(388, y + 8, fmt.tprintf("%d IN %s", b.moves, clock(b.seconds)), GOLD)}
	}
	gfx.text_c(W / 2, 390, "WHICH PUZZLE WOULD YOU LIKE TO TRY ? (1 TO 8, OR TAP)", TEXT)
	gfx.text_c(W / 2, 434, "AFTER \"PICTURE PUZZLES\" BY ARNOLD GROSS", DIM)
	gfx.text_c(W / 2, 448, "(SOFTSIDE, NOVEMBER 1979).", DIM)
}
