#+build js
package main

// Towers of Hanoi's page: the listing's needles and disks from its own CHR$ strings on the TRS-80
// screen. Name a disk and a needle, or tap one needle and then another. Rules in ../game.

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
PANEL_Y :: trs80.ROWS * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

COLOURS := [6]u32{TEXT, GOLD, RED, GREEN, DIM, BLUE}
T_GOLD :: 1
T_RED :: 2
T_GREEN :: 3
T_DIM :: 4
T_BLUE :: 5

State :: enum {
	Title,
	Playing,
	Showing, // the solver
	Done,
}

App :: struct {
	state:  State,
	disks:  int,
	p:      game.Puzzle,
	held:   int, // the disk named, or 0
	msg:    string,
	msg_t:  f32,
	wait:   f32,
	t:      f32,
	best:   [game.MAX + 1]int,
	record: bool,
	scr:    trs80.Screen,
}

app: App

ID_DISKS :: 1 // + n
ID_PLAY :: 10
ID_MENU :: 11
ID_UNDO :: 12
ID_SHOW :: 13
ID_NEEDLE :: 20
ID_DISK :: 30

main :: proc() {
	app.disks = 3
	buf: [16]u8
	for n in 1 ..= game.MAX {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", n), buf[:]); ok {
			if m, mok := strconv.parse_int(v); mok {app.best[n] = m}
		}
	}
}

start :: proc() {
	game.start(&app.p, app.disks)
	app.state = .Playing
	app.held = 0
	app.msg_t = 0
	gfx.tone(440, 90, .Square, 0.04)
}

refuse :: proc(r: game.Refusal) {
	switch r {
	case .Below:
		app.msg = "THAT DISK IS BELOW ANOTHER!"
	case .Larger:
		app.msg = "CAN'T PLACE A LARGER DISK ON A SMALLER ONE"
	case .Illegal:
		app.msg = ". . .  I L L E G A L   E N T R Y  . . ."
	case .None:
	}
	app.msg_t = 2
	gfx.tone(140, 120, .Square, 0.04)
}

lift :: proc(disk: int) {
	if r := game.can_lift(&app.p, disk); r != .None {refuse(r); return}
	app.held = disk
	app.msg_t = 0
	gfx.tone(330 + f32(8 - disk) * 40, 50, .Square, 0.04)
}

place :: proc(needle: int) {
	if app.held == 0 {return}
	if needle == app.p.at[app.held] {app.held = 0; return} // put back
	d := app.held
	if r := game.move(&app.p, d, needle); r != .None {refuse(r); if r == .Larger {app.held = 0}; return}
	app.held = 0
	app.msg_t = 0
	gfx.tone(240 + f32(8 - d) * 40, 70, .Square, 0.045)
	if game.solved(&app.p) {finish()}
}

finish :: proc() {
	app.state = .Done
	n := app.disks
	app.record = !app.p.helped && (app.best[n] == 0 || app.p.moves < app.best[n])
	if app.record {
		app.best[n] = app.p.moves
		gfx.store_set(fmt.tprintf("best%d", n), fmt.tprintf("%d", app.p.moves))
	}
	gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
}

needle_tap :: proc(n: int) {
	if app.state != .Playing {return}
	if app.held != 0 {place(n); return}
	if d := game.top(&app.p, n); d != 0 {lift(d)}
}

show_me :: proc() {
	if app.state == .Showing {app.state = .Playing; return}
	if app.state != .Playing {return}
	app.state = .Showing
	app.p.helped = true
	app.held = 0
	app.wait = 0.4
}

undo :: proc() {
	if app.state != .Playing {return}
	app.held = 0
	if game.undo(&app.p) {gfx.tone(200, 50, .Square, 0.04)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.msg_t -= d
	if app.state == .Showing {
		app.wait -= d
		if app.wait <= 0 {
			if app.held == 0 {
				m, ok := game.next_move(&app.p)
				if ok {app.held = m.disk}
				app.wait = 0.2
			} else {
				m, _ := game.next_move(&app.p)
				place(m.to)
				app.wait = app.disks > 5 ? 0.1 : 0.3
			}
		}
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
		switch c {
		case '1' ..= '7':
			app.disks = c - '0'
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		}
	case .Playing:
		switch c {
		case '1' ..= '9':
			if app.held == 0 {lift(c - '0')} else if c <= '3' {place(c - '1')} else {refuse(.Illegal)}
		case gfx.KEY_BACKSPACE:
			if app.held != 0 {app.held = 0} else {undo()}
		case 'U':
			undo()
		case 'S':
			show_me()
		}
	case .Showing:
		if c == 'S' {show_me()}
	case .Done:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
		if c == 'N' && app.disks < game.MAX {app.disks += 1; start()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_NEEDLE && id < ID_NEEDLE + 3:
		needle_tap(id - ID_NEEDLE)
	case id > ID_DISKS && id <= ID_DISKS + game.MAX:
		app.disks = id - ID_DISKS
	case id == ID_PLAY:
		start()
	case id == ID_DISK:
		app.disks = min(app.disks + 1, game.MAX)
		start()
	case id == ID_MENU:
		app.state = .Title
	case id == ID_UNDO:
		undo()
	case id == ID_SHOW:
		show_me()
	}
}

// ---- drawing ----

// Lines 1160 to 1220: C1 to C7.
disk_art :: proc(k: int) -> string {
	b := make([]u8, 8 + k + 2, context.temp_allocator)
	n := 0
	for _ in 0 ..< 8 - k {b[n] = 32; n += 1}
	for _ in 0 ..< k {b[n] = 188; n += 1}
	b[n] = 189; n += 1
	for _ in 0 ..< k - 1 {b[n] = 188; n += 1}
	b[n] = 148; n += 1
	b[n] = u8('0' + k)
	return string(b[:n + 1])
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	s := &app.scr
	p := &app.p
	trs80.cls(s)
	// lines 190 to 220
	for n in 0 ..< 3 {
		x := 12 + n * 20
		trs80.print_at(s, x, string([]u8{u8('1' + n)}), false, app.held != 0 ? T_GOLD : 0)
		for r in 1 ..= 8 {trs80.print_at(s, r * 64 + x, trs80.chrs(149), false, T_DIM)}
		gfx.zone((n * 20 + 2) * CW, 0, 20 * CW, 9 * CH, ID_NEEDLE + n)
	}
	for c in 0 ..< 64 {trs80.print_at(s, 512 + c, trs80.chrs(176), false, T_DIM)}
	for n in 0 ..< 3 {
		row := 8
		for d := p.disks; d >= 1; d -= 1 {
			if p.at[d] != n {continue}
			row -= 1
			tint: u8 = d == app.held ? T_GOLD : d % 2 == 0 ? T_BLUE : 0
			at := row
			if d == app.held {at = max(0, row - 1)} // lifted a line
			trs80.print_at(s, at * 64 + n * 20 + 4, disk_art(d), false, tint)
		}
	}
	line :: proc(row: int, str: string, tint: u8 = 0) {
		trs80.print_at(&app.scr, row * 64 + (64 - len(str)) / 2, str, false, tint)
	}
	if app.msg_t > 0 {
		line(10, app.msg, T_RED)
	} else {
		switch app.state {
		case .Playing:
			line(10, app.held == 0 ? "WHICH DISK WOULD YOU LIKE TO MOVE" : fmt.tprintf("PLACE DISK %d ON WHICH NEEDLE", app.held))
		case .Showing:
			line(10, "WATCH...", T_GOLD)
		case .Done:
			line(10, fmt.tprintf(p.helped ? "DONE, WITH HELP, IN %d MOVES." : "YOU DID IT IN %d MOVES.", p.moves), T_GREEN)
			if app.record {line(12, p.moves == game.fewest(app.disks) ? "THAT IS THE FEWEST THERE IS!" : "A NEW BEST!", T_GOLD)}
		case .Title:
		}
	}
	line(14, fmt.tprintf("MOVES %d     FEWEST POSSIBLE %d     YOUR BEST %s", p.moves, game.fewest(app.disks), app.best[app.disks] > 0 ? fmt.tprintf("%d", app.best[app.disks]) : "-"), T_DIM)
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)

	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
	y := PANEL_Y + 12
	if app.state == .Done {
		gfx.button(24, y + 4, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
		if app.disks < game.MAX {gfx.button(256, y + 4, fmt.tprintf("N: %d DISKS", app.disks + 1), ID_DISK, TEXT, BTN, 2)}
	} else {
		gfx.text(24, y, "DISK 1 TO 7, THEN NEEDLE 1 TO 3. OR TAP A NEEDLE, THEN", DIM)
		gfx.text(24, y + 14, "ANOTHER.", DIM)
		gfx.button(24, y + 44, "U: UNDO", ID_UNDO, TEXT, BTN)
		gfx.button(104, y + 44, app.state == .Showing ? "S: STOP" : "S: SHOW ME HOW", ID_SHOW, TEXT, BTN)
	}
	gfx.button(W - 80, y + 44, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "TOWERS OF HANOI", GOLD, 3)
	lines := [?]string {
		"MOVE THE DISKS FROM THE LEFT NEEDLE TO THE RIGHT ONE,",
		"USING THE MIDDLE NEEDLE AS NECESSARY, IN THE LEAST",
		"AMOUNT OF MOVES.",
		"",
		"  A. ONLY THE TOP DISK MAY BE MOVED FROM A STACK.",
		"  B. ONLY ONE DISK AT A TIME CAN BE MOVED.",
		"  C. A LARGER DISK CANNOT BE PLACED UPON A SMALLER ONE.",
	}
	for l, i in lines {gfx.text(32, 76 + i * 15, l, TEXT)}
	gfx.text(32, 204, "HOW MANY DISKS (1 TO 7)", DIM)
	for n in 1 ..= game.MAX {
		lit := app.disks == n
		x := 32 + (n - 1) * 62
		gfx.button(x, 222, fmt.tprintf("%d", n), ID_DISKS + n, lit ? INK : TEXT, lit ? GOLD : BTN, 2)
		b := app.best[n]
		gfx.text_c(x + 16, 252, b > 0 ? fmt.tprintf("%d", b) : "-", b == game.fewest(n) ? GREEN : DIM)
	}
	gfx.text(32, 270, fmt.tprintf("BEST SO FAR ABOVE. THE FEWEST FOR %d: %d.", app.disks, game.fewest(app.disks)), DIM)
	gfx.button(W / 2 - 104, 310, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 416, "AFTER \"TOWERS OF HANOI\" BY CHET KACZNESKI", DIM)
	gfx.text_c(W / 2, 430, "(SOFTSIDE, DECEMBER 1979). THE PUZZLE IS EDOUARD", DIM)
	gfx.text_c(W / 2, 444, "LUCAS'S, FROM 1883.", DIM)
}
