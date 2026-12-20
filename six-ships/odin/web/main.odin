#+build js
package main

// Six Ships' page: the listing's two 10 by 10 grids (yours and the TRS-80's) with its letters,
// M and *; coordinates typed as X,Y (and H or V when placing) as the listing takes them, or
// tapped. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 384
CELL :: 20
GY :: 52
GX0 :: 28 // your grid
GX1 :: 284 // the TRS-80's

BG :: 0x081018
SEA :: 0x0f2436
SEA_LINE :: 0x1c3a54
TEXT :: 0xdfe8ef
DIM :: 0x7d93a6
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
SHIP :: 0x8d9aa6
BTN :: 0x1a2a3a
INK :: 0x081018

Phase :: enum {
	Title,
	Place,
	Fire,
	Over,
}

App :: struct {
	phase:     Phase,
	g:         game.Game,
	horiz:     bool,
	hover_x, hover_y: int,
	// typed coordinates: X, then Y, then (placing) H or V
	typed:     [2]int,
	ntyped:    int,
	wait:      f32,
	msg:       string,
	msg2:      string,
	last:      [2][2]int, // the last shot of each side, for a highlight
	has_last:  [2]bool,
	record:    [2]int, // won, lost
	t:         f32,
}

app: App

ID_PLAY :: 1
ID_HV :: 2
ID_RANDOM :: 3
ID_CLEAR :: 4
ID_READY :: 5
ID_MENU :: 6
ID_AGAIN :: 7
ID_OWN :: 100 // + x*10 + y
ID_ENEMY :: 300 // + x*10 + y

main :: proc() {
	app.horiz = true
	app.hover_x = -1
	buf: [32]u8
	for i in 0 ..< 2 {
		if v, ok := gfx.store_get(fmt.tprintf("rec%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok && n >= 0 {app.record[i] = n}
		}
	}
}

set_msg :: proc(a: string, b := "") {
	// clone first: a or b may be the message being replaced
	na := strings.clone(a)
	nb := strings.clone(b)
	delete(app.msg)
	delete(app.msg2)
	app.msg = na
	app.msg2 = nb
}

start :: proc() {
	game.init(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.phase = .Place
	app.ntyped = 0
	app.has_last = {}
	prompt_place()
}

current_ship :: proc() -> game.Ship {
	for s in game.ORDER {
		if !game.placed(&app.g, 0, s) {return s}
	}
	return .None
}

prompt_place :: proc() {
	s := current_ship()
	if s == .None {
		set_msg("YOUR FLEET IS READY.", "ENTER TO FIRE, OR CLEAR TO PLACE AGAIN.")
		return
	}
	set_msg(fmt.tprintf("%s COORDINATES - X,Y (%d LONG)", game.NAME[s], game.SIZE[s]), "THE TOP OR LEFTMOST POINT, THEN H OR V. OR TAP.")
}

try_place :: proc(x, y: int, horiz: bool) {
	s := current_ship()
	if s == .None {return}
	if game.place(&app.g, 0, s, x, y, horiz) {
		gfx.tone(520, 50, .Triangle, 0.05)
		prompt_place()
	} else {
		gfx.tone(140, 120, .Square, 0.04)
		set_msg(fmt.tprintf("THE %s WON'T FIT THERE.", game.NAME[s]), "IT MUST STAY ON THE GRID AND NOT CROSS ANOTHER.")
	}
}

begin_fire :: proc() {
	if current_ship() != .None {return}
	app.phase = .Fire
	app.ntyped = 0
	set_msg("TYPE TWO DIGITS, OR TAP THE TRS-80'S GRID.", "")
}

result_text :: proc(r: game.Result, s: game.Ship, mine: bool) -> string {
	switch r {
	case .Miss:
		return "MISS"
	case .Hit:
		return "A HIT!"
	case .Sunk:
		return mine ? fmt.tprintf("YOU SANK THE %s!", game.NAME[s]) : fmt.tprintf("IT SANK YOUR %s!", game.NAME[s])
	case .Again:
		return "FIRED THERE BEFORE"
	}
	return ""
}

player_fire :: proc(x, y: int) {
	g := &app.g
	if app.phase != .Fire || g.turn != 0 {return}
	r, s := game.shoot(g, x, y)
	if r == .Again {
		set_msg(fmt.tprintf("YOU'VE FIRED AT %d,%d BEFORE.", x, y), app.msg2)
		gfx.tone(140, 120, .Square, 0.04)
		return
	}
	app.last[0] = {x, y}
	app.has_last[0] = true
	set_msg(fmt.tprintf("YOU: %d,%d  %s", x, y, result_text(r, s, true)), "TRS-80 IS GUESSING !")
	sound(r)
	if g.over {
		finish()
		return
	}
	app.wait = 0.9
}

computer_fire :: proc() {
	g := &app.g
	x, y := game.computer_target(g)
	r, s := game.shoot(g, x, y)
	app.last[1] = {x, y}
	app.has_last[1] = true
	first := app.msg
	set_msg(first, fmt.tprintf("TRS-80: %d,%d  %s", x, y, result_text(r, s, false)))
	sound(r)
	if g.over {finish()}
}

sound :: proc(r: game.Result) {
	switch r {
	case .Miss:
		gfx.noise(180, 0.05)
	case .Hit:
		gfx.noise(90, 0.12); gfx.tone(110, 200, .Saw, 0.05)
	case .Sunk:
		gfx.noise(400, 0.14); gfx.tone(90, 500, .Saw, 0.06)
	case .Again:
	}
}

finish :: proc() {
	g := &app.g
	app.phase = .Over
	won := g.winner == 0
	app.record[won ? 0 : 1] += 1
	gfx.store_set(fmt.tprintf("rec%d", won ? 0 : 1), fmt.tprintf("%d", app.record[won ? 0 : 1]))
	a := app.msg
	if won {
		set_msg(a, "YOU WON !  GAME IS OVER.")
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
	} else {
		set_msg(app.msg2, "TRS-80 WINS !  GAME IS OVER.")
		gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.phase == .Fire && app.g.turn == 1 {
		app.wait -= d
		if app.wait <= 0 {
			computer_fire()
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.phase = .Title; return}
	switch app.phase {
	case .Title:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
	case .Over:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
	case .Place:
		switch c {
		case '0' ..= '9':
			if app.ntyped < 2 {app.typed[app.ntyped] = c - '0'; app.ntyped += 1}
		case gfx.KEY_BACKSPACE:
			if app.ntyped > 0 {app.ntyped -= 1}
		case 'H', 'V':
			app.horiz = c == 'H'
			if app.ntyped == 2 {
				app.ntyped = 0
				try_place(app.typed[0], app.typed[1], app.horiz)
			}
		case 'R':
			game.random_fleet(&app.g, 0); prompt_place()
		case gfx.KEY_ENTER:
			begin_fire()
		}
	case .Fire:
		if app.g.turn != 0 {return}
		switch c {
		case '0' ..= '9':
			if app.ntyped < 2 {app.typed[app.ntyped] = c - '0'; app.ntyped += 1}
			if app.ntyped == 2 {
				app.ntyped = 0
				player_fire(app.typed[0], app.typed[1])
			}
		case gfx.KEY_BACKSPACE:
			if app.ntyped > 0 {app.ntyped -= 1}
		}
	}
}

cell_under :: proc(x, y: f32, gx: int) -> (cx, cy: int, ok: bool) {
	cx = int((x - f32(gx)) / CELL)
	cy = int((y - GY) / CELL)
	ok = x >= f32(gx) && y >= GY && cx < game.N && cy < game.N
	return
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 1 {
		if cx, cy, ok := cell_under(x, y, GX0); ok {app.hover_x, app.hover_y = cx, cy} else {app.hover_x = -1}
		return
	}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_PLAY || id == ID_AGAIN:
		start()
	case id == ID_MENU:
		app.phase = .Title
	case id == ID_HV:
		app.horiz = !app.horiz
	case id == ID_RANDOM:
		game.random_fleet(&app.g, 0); prompt_place()
	case id == ID_CLEAR:
		game.clear_fleet(&app.g, 0); prompt_place()
	case id == ID_READY:
		begin_fire()
	case id >= ID_OWN && id < ID_OWN + 100:
		if app.phase == .Place {
			i := id - ID_OWN
			app.hover_x, app.hover_y = i / 10, i % 10
			try_place(i / 10, i % 10, app.horiz)
		}
	case id >= ID_ENEMY && id < ID_ENEMY + 100:
		i := id - ID_ENEMY
		app.ntyped = 0
		player_fire(i / 10, i % 10)
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.phase == .Title {
		draw_title()
		return
	}
	g := &app.g
	gfx.text_c(GX0 + 100, 8, "YOURS", TEXT)
	gfx.text_c(GX1 + 100, 8, "TRS-80", TEXT)
	grid(GX0, 0)
	grid(GX1, 1)
	// the placing shadow
	if app.phase == .Place && app.hover_x >= 0 {
		s := current_ship()
		if s != .None {
			ok := game.fits(&g.board[0], s, app.hover_x, app.hover_y, app.horiz)
			for i in 0 ..< game.SIZE[s] {
				cx := app.horiz ? app.hover_x + i : app.hover_x
				cy := app.horiz ? app.hover_y : app.hover_y + i
				if cx >= game.N || cy >= game.N {continue}
				gfx.frame(GX0 + cx * CELL + 1, GY + cy * CELL + 1, CELL - 2, CELL - 2, ok ? GREEN : RED)
			}
		}
	}
	gfx.text(8, 272, app.msg, TEXT)
	col := u32(TEXT)
	if app.phase == .Over {col = g.winner == 0 ? GREEN : RED}
	gfx.text(8, 286, app.msg2, col)
	typed := ""
	if app.ntyped == 1 {typed = fmt.tprintf("%d,", app.typed[0])}
	if app.ntyped == 2 {typed = fmt.tprintf("%d,%d", app.typed[0], app.typed[1])}
	if app.phase == .Fire && g.turn == 0 {
		gfx.text(8, 300, fmt.tprintf("PLAYER GUESS X,Y VALUES: %s", typed), GOLD)
	} else if app.ntyped > 0 {
		gfx.text(8, 300, typed, GOLD)
	}
	// fleets afloat
	fleet_line :: proc(side, x, y: int) {
		b := &app.g.board[side]
		xx := x
		for s in game.ORDER {
			l := game.LETTER[s]
			str := strings.repeat(string([]u8{l}), game.SIZE[s], context.temp_allocator)
			gfx.text(xx, y, str, b.sunk[s] ? 0x3a4a58 : DIM)
			xx += (game.SIZE[s] + 1) * 8
		}
	}
	fleet_line(0, GX0 - 8, 32)
	fleet_line(1, GX1 - 8, 32)
	y := 322
	switch app.phase {
	case .Place:
		gfx.button(8, y, app.horiz ? "H: ACROSS" : "V: DOWN", ID_HV, TEXT, BTN, 2)
		gfx.button(180, y, "RANDOM", ID_RANDOM, TEXT, BTN, 2)
		gfx.button(300, y, "CLEAR", ID_CLEAR, TEXT, BTN, 2)
		if current_ship() == .None {gfx.button(404, y, "FIRE!", ID_READY, INK, GOLD, 2)}
	case .Fire:
		gfx.button(W - 60, y + 30, "MENU", ID_MENU, TEXT, BTN)
	case .Over:
		gfx.button(8, y, "AGAIN (ENTER)", ID_AGAIN, INK, GOLD, 2)
		gfx.button(250, y, "MENU", ID_MENU, TEXT, BTN, 2)
		gfx.text(8, y + 44, fmt.tprintf("YOU %d - TRS-80 %d", app.record[0], app.record[1]), DIM)
	case .Title:
	}
}

grid :: proc(x0, side: int) {
	g := &app.g
	b := &g.board[side]
	gfx.rect(x0, GY, CELL * game.N, CELL * game.N, SEA)
	for i in 0 ..= game.N {
		gfx.rect(x0 + i * CELL, GY, 1, CELL * game.N, SEA_LINE)
		gfx.rect(x0, GY + i * CELL, CELL * game.N, 1, SEA_LINE)
	}
	for i in 0 ..< game.N {
		gfx.text(x0 + i * CELL + 6, GY + game.N * CELL + 4, fmt.tprintf("%d", i), DIM)
		gfx.text(x0 - 12, GY + i * CELL + 6, fmt.tprintf("%d", i), DIM)
	}
	show_all := side == 0 || app.phase == .Over
	for x in 0 ..< game.N {
		for y in 0 ..< game.N {
			px := x0 + x * CELL
			py := GY + y * CELL
			s := b.ship[x][y]
			sunk := s != .None && b.sunk[s]
			if s != .None && (show_all || sunk) {
				gfx.rect(px + 2, py + 2, CELL - 3, CELL - 3, sunk ? 0x3a2a24 : 0x2c3e4e)
				gfx.text(px + 6, py + 6, string([]u8{game.LETTER[s]}), sunk ? RED : SHIP)
			}
			switch b.shot[x][y] {
			case .Miss:
				gfx.text(px + 6, py + 6, "M", DIM)
			case .Hit:
				if !sunk {gfx.text(px + 6, py + 6, "*", GOLD)}
			case .None:
			}
			if side == 1 && app.phase == .Fire && g.turn == 0 {gfx.zone(px, py, CELL, CELL, ID_ENEMY + x * 10 + y)}
			if side == 0 && app.phase == .Place {gfx.zone(px, py, CELL, CELL, ID_OWN + x * 10 + y)}
		}
	}
	other := 1 - side // the side whose last shot landed here
	if app.has_last[other] {
		l := app.last[other]
		if int(app.t * 3) % 2 == 0 {gfx.frame(x0 + l[0] * CELL, GY + l[1] * CELL, CELL + 1, CELL + 1, GOLD)}
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 18, "SIX SHIPS", GOLD, 3)
	lines := [?]string {
		"A GAME OF WAR AGAINST THE TRS-80. THE FIRST ONE TO SINK",
		"ALL SIX OF HIS OPPONENT'S SHIPS WINS.",
		"",
		"THE CRUISER (CCCCC), THE BATTLESHIP (BBBB), SUBMARINES",
		"#1 AND #2 (SSS), DESTROYERS #1 AND #2 (DD), EACH SIDE",
		"ON A 10 X 10 GRID.",
		"",
		"PLACE YOURS BY THE TOP OR LEFTMOST POINT AND H OR V,",
		"THEN TAKE TURNS FIRING AT AN X,Y COORDINATE. A MISS IS",
		"M, A HIT *; A SHIP SUNK SHOWS ITS LETTERS.",
	}
	for l, i in lines {gfx.text(16, 62 + i * 14, l, TEXT)}
	gfx.button(W / 2 - 84, 220, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.record[0] + app.record[1] > 0 {
		gfx.text_c(W / 2, 262, fmt.tprintf("YOU %d - TRS-80 %d", app.record[0], app.record[1]), DIM)
	}
	gfx.text_c(W / 2, 320, "A WORKING NAME. AFTER \"BATTLESHIP\" BY JOHN M. DELANEY", DIM)
	gfx.text_c(W / 2, 334, "(SOFTSIDE, OCTOBER 1979), A DELANEY ENTERPRISE CREATION.", DIM)
}
