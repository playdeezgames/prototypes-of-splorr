#+build js
package main

// Letter Crunch's page: the grid, keys and taps. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 384
H :: 240

BG :: 0x0c1410
PANEL :: 0x15221b
GREEN :: 0x7ce08a
GREEN_DIM :: 0x3f7a4a
TEXT :: 0xe4f2e0
DIM :: 0x86a08c
GOLD :: 0xf4c542
RED :: 0xe8603a
BTN :: 0x1d3326

GX :: 64 // grid left
GY :: 30
CW :: 22
CH :: 18

Screen :: enum {
	Title,
	Playing,
}

App :: struct {
	screen:  Screen,
	g:       game.Game,
	t:       f32,
	think:   f32,
	hover:   int, // row under the pointer, 0 none
	flash:   f32,
	msg:     string,
	msg_col: u32,
	record:  [game.Kind][3]int, // player one's wins, losses, ties
}

app: App

ID_KIND :: 1
ID_ROW :: 10 // + row
ID_AGAIN :: 30
ID_MENU :: 31

main :: proc() {
	buf: [32]u8
	for k in game.Kind {
		for r in 0 ..< 3 {
			if v, ok := gfx.store_get(fmt.tprintf("rec%d_%d", int(k), r), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok && n >= 0 {app.record[k][r] = n}
			}
		}
	}
	game.new_game(&app.g, 5, .Two_Players)
}

name :: proc(p: int) -> string {
	g := &app.g
	if g.kind == .Two_Players {return p == 0 ? "PLAYER 1" : "PLAYER 2"}
	if p == 0 {return "YOU"}
	return g.kind == .Bug ? "THE BUG" : "TRS-80"
}

start :: proc(k: game.Kind) {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.new_game(&app.g, seed, k)
	app.screen = .Playing
	set_msg(fmt.tprintf("%s GO%s FIRST", name(app.g.player), app.g.player == 0 && k != .Two_Players ? "" : "ES"))
	app.msg_col = DIM
	app.think = 1.2
	app.hover = 0
}

do_crunch :: proc(r: int) {
	g := &app.g
	p := g.player
	if !game.crunch(g, r) {
		set_msg(fmt.tprintf("ROW %d IS EMPTY: PICK ANOTHER", r))
		app.msg_col = RED
		gfx.tone(140, 100, .Square, 0.05)
		return
	}
	app.flash = 0.9
	s := g.last_s
	ch := g.last_n == 1 ? "" : fmt.tprintf(" (%d CRUNCHED)", g.last_n)
	set_msg(fmt.tprintf("%s: ROW %d, %s%d POINTS%s", name(p), r, s >= 0 ? "+" : "", s, ch))
	app.msg_col = s > 0 ? GREEN : (s < 0 ? RED : DIM)
	// the crunch
	for i in 0 ..< g.last_n {gfx.noise(40, 0.08, f32(i) * 60)}
	if s >= 5 {gfx.tone(880, 80, .Square, 0.04, 80); gfx.tone(1175, 120, .Square, 0.04, 160)}
	if s < 0 {gfx.tone(180, 200, .Saw, 0.05, 80)}
	if g.over {
		finish()
		return
	}
	app.think = 1.1
}

finish :: proc() {
	g := &app.g
	d := g.score[0] - g.score[1]
	r := d > 0 ? 0 : (d < 0 ? 1 : 2)
	app.record[g.kind][r] += 1
	gfx.store_set(fmt.tprintf("rec%d_%d", int(g.kind), r), fmt.tprintf("%d", app.record[g.kind][r]))
	if d == 0 {
		set_msg("A TIE: THE BUGS SHARE THE FEAST")
	} else {
		w := d > 0 ? 0 : 1
		set_msg(fmt.tprintf("%s WIN%s, %d TO %d", name(w), w == 0 && g.kind != .Two_Players ? "" : "S", g.score[w], g.score[1 - w]))
	}
	app.msg_col = GOLD
	gfx.tone(523, 120, .Square, 0.04, 300)
	gfx.tone(659, 120, .Square, 0.04, 430)
	gfx.tone(784, 260, .Square, 0.04, 560)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.flash > 0 {app.flash -= d}
	if app.screen == .Playing && game.is_computer_turn(&app.g) {
		app.think -= d
		if app.think <= 0 {do_crunch(game.computer_move(&app.g))}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

human_turn :: proc() -> bool {
	return app.screen == .Playing && !app.g.over && !game.is_computer_turn(&app.g)
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	switch app.screen {
	case .Title:
		switch c {
		case '1':
			start(.Two_Players)
		case '2':
			start(.Brain)
		case '3':
			start(.Bug)
		}
	case .Playing:
		switch {
		case c >= '1' && c <= '9':
			if human_turn() {do_crunch(c - '0')}
		case c == gfx.KEY_ENTER || c == gfx.KEY_SPACE:
			if app.g.over {start(app.g.kind)}
		case c == gfx.KEY_ESCAPE:
			app.screen = .Title
		}
	}
}

row_at :: proc(y: f32) -> int {
	r := int((y - f32(GY)) / f32(CH)) + 1
	if y < f32(GY) || r < 1 || r > game.ROWS {return 0}
	return r
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if app.screen == .Playing {
		app.hover = x >= 0 && x < f32(GX + game.COLS * CW + 8) ? row_at(y) : 0
	}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch app.screen {
	case .Title:
		if id >= ID_KIND && id < ID_KIND + 3 {start(game.Kind(id - ID_KIND))}
	case .Playing:
		switch {
		case id >= ID_ROW && id < ID_ROW + 10:
			if human_turn() {do_crunch(id - ID_ROW)}
		case id == ID_AGAIN:
			if app.g.over {start(app.g.kind)}
		case id == ID_MENU:
			app.screen = .Title
		}
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title:
		draw_title()
	case .Playing:
		draw_playing()
	}
}

cell_pos :: proc(r, c: int) -> (x, y: int) {
	return GX + (c - 1) * CW, GY + (r - 1) * CH
}

draw_grid :: proc() {
	g := &app.g
	preview: game.Crunch
	have := false
	if human_turn() && app.hover > 0 {preview, have = game.plan(&g.grid, app.hover)}
	for r in 1 ..= game.ROWS {
		_, y := cell_pos(r, 1)
		hot := human_turn() && r == app.hover
		gfx.text(6, y + 5, fmt.tprintf("ROW %d", r), hot ? GOLD : DIM)
		gfx.text(GX - 12, y + 5, ">", hot ? GOLD : GREEN_DIM)
		if human_turn() {gfx.zone(0, y, GX + game.COLS * CW, CH, ID_ROW + r)}
		for c in 1 ..= game.COLS {
			x, yy := cell_pos(r, c)
			ch := g.grid[r][c]
			lit := false
			if have {
				for i in 0 ..< preview.n {if preview.cells[i] == {r, c} {lit = true}}
			}
			if app.flash > 0 {
				for i in 0 ..< g.last_n {
					if g.last[i] == {r, c} {gfx.rect(x, yy, CW - 2, CH - 2, int(app.flash * 10) % 2 == 0 ? GOLD : RED)}
				}
			}
			if lit {gfx.rect(x, yy, CW - 2, CH - 2, GREEN_DIM)}
			if ch == game.SPACE {continue}
			col := u32(GREEN)
			if ch == game.PLUS {col = GOLD}
			if ch == game.STAR {col = RED}
			buf := [1]u8{ch}
			gfx.text(x + 3, yy + 1, string(buf[:]), col, 2)
		}
	}
	if have {
		s := preview.score
		gfx.text(GX, GY + game.ROWS * CH + 2, fmt.tprintf("ROW %d WOULD CRUNCH %d FOR %s%d", app.hover, preview.n, s >= 0 ? "+" : "", s), DIM)
	}
}

// The listing's crunch indicators: where each letter's crunch reaches.
draw_indicators :: proc() {
	x0 := 300
	gfx.text(x0, GY - 2, "CRUNCHES", DIM)
	for k in 0 ..< 6 {
		bx := x0 + (k % 2) * 40
		by := GY + 12 + (k / 2) * 44
		ox, oy := bx + 10, by + 14
		// centre
		gfx.rect(ox, oy, 10, 10, GREEN)
		buf := [1]u8{u8('A' + k)}
		gfx.text(ox + 1, oy + 1, string(buf[:]), BG)
		for d in game.NEIGHBOURS[k] {
			gfx.rect(ox + d.c * 11, oy + d.r * 11, 10, 10, GREEN_DIM)
		}
	}
	gfx.text(x0, GY + 140, "+ IS +5", GOLD)
	gfx.text(x0, GY + 150, "* IS -5", RED)
}

draw_playing :: proc() {
	g := &app.g
	gfx.text(6, 4, fmt.tprintf("%s %d", name(0), g.score[0]), g.player == 0 && !g.over ? GOLD : TEXT)
	s := fmt.tprintf("%s %d", name(1), g.score[1])
	gfx.text(W - 6 - gfx.text_width(s), 4, s, g.player == 1 && !g.over ? GOLD : TEXT)
	gfx.text_c(W / 2, 4, fmt.tprintf("TURN %d OF %d", min(g.turn / 2 + 1, game.TURNS / 2), game.TURNS / 2), DIM)
	gfx.text_c(W / 2, 14, "L E T T E R   C R U N C H", GREEN_DIM)
	draw_grid()
	draw_indicators()
	// TRS-80's brain, thinking
	if game.is_computer_turn(g) {
		for i in 0 ..< 24 {
			bx := 300 + int(gfx.random() * 80)
			by := 206 + int(gfx.random() * 8)
			if i % 2 == 0 {gfx.rect(bx, by, 3, 4, GREEN_DIM)}
		}
		gfx.text(300, 194, g.kind == .Bug ? "BUG BRAIN" : "TRS-80'S BRAIN", DIM)
	}
	gfx.text(6, 206, app.msg, app.msg_col)
	y := H - 20
	gfx.button(4, y, "MENU", ID_MENU, DIM, BTN)
	if g.over {
		gfx.button(W - 4 - 104, y, "PLAY AGAIN", ID_AGAIN, GOLD, BTN)
	} else if human_turn() {
		gfx.text(56, y + 4, fmt.tprintf("%s: KEY OR TAP A ROW (1-9)", name(g.player)), TEXT)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 14, "LETTER CRUNCH", GREEN, 3)
	gfx.text_c(W / 2, 44, "THE BUGS IN YOUR TRS-80 EAT ITS MEMORY.", TEXT)
	gfx.text_c(W / 2, 58, "NAME A ROW TO CRUNCH ITS FIRST CHARACTER;", DIM)
	gfx.text_c(W / 2, 68, "A LETTER TAKES ITS NEIGHBOURS TOO. EACH IS", DIM)
	gfx.text_c(W / 2, 78, "A POINT, + IS FIVE MORE AND * FIVE LESS.", DIM)
	gfx.text_c(W / 2, 88, "DON'T LEAVE YOUR OPPONENT A FEAST.", DIM)
	gfx.button(60, 106, "1 TWO PLAYERS", ID_KIND + 0, TEXT, BTN)
	gfx.button(60, 128, "2 AGAINST TRS-80", ID_KIND + 1, TEXT, BTN)
	gfx.text(212, 132, "THE LISTING'S", DIM)
	gfx.button(60, 150, "3 AGAINST THE BUG", ID_KIND + 2, TEXT, BTN)
	gfx.text(212, 154, "THINKS AHEAD", DIM)
	r := app.record
	gfx.text_c(W / 2, 178, fmt.tprintf("YOU V TRS-80 %d-%d-%d   YOU V THE BUG %d-%d-%d", r[.Brain][0], r[.Brain][1], r[.Brain][2], r[.Bug][0], r[.Bug][1], r[.Bug][2]), DIM)
	gfx.text_c(W / 2, 206, "AFTER \"LETTER CRUNCH\" BY DAVID BOHLKE", DIM)
	gfx.text_c(W / 2, 216, "(SOFTSIDE, MAY 1979)", DIM)
}

// The message outlives the frame's temporary memory.
set_msg :: proc(s: string) {
	if len(app.msg) > 0 {delete(app.msg)}
	app.msg = strings.clone(s)
}
