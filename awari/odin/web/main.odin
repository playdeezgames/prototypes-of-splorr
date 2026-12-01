#+build js
package main

// Awari's page: the board, keys and taps. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 384
H :: 240

EARTH :: 0x5a3e22
EARTH_LIT :: 0x7a5630
HOLE :: 0x2e1d0e
HOLE_LIT :: 0x46301a
BEAN :: 0xe9d9a6
BEAN_DARK :: 0xa8955e
TEXT :: 0xf4ead0
DIM :: 0xb8a07a
GOLD :: 0xf4c542
GREEN :: 0x9ad06a
RED :: 0xe8703a
INK :: 0x1e140a
BTN :: 0x3a2814

Screen :: enum {
	Title,
	Playing,
}

App :: struct {
	screen:   Screen,
	g:        game.Game,
	t:        f32,
	wait:     f32, // before the computer moves
	msg:      [2]string,
	tally:    [game.Kind][3]int, // wins, losses, ties for South
	flash:    f32,
}

app: App

ID_KIND :: 1 // + kind
ID_HOLE :: 10 // + pit
ID_NEXT :: 20
ID_MENU :: 21
ID_FORGET :: 22

KEY_MEM :: "memory"

main :: proc() {
	buf: [4096]u8
	for k in game.Kind {
		for r in 0 ..< 3 {
			if v, ok := gfx.store_get(fmt.tprintf("tally%d_%d", int(k), r), buf[:64]); ok {
				if n, nok := strconv.parse_int(v); nok && n >= 0 {app.tally[k][r] = n}
			}
		}
	}
	game.init(&app.g, .Two_Players)
	// the medicine man's memory, as kept in the browser
	if v, ok := gfx.store_get(KEY_MEM, buf[:]); ok && len(v) > 0 {
		clear(&app.g.memory)
		s := v
		for part in strings.split_iterator(&s, ",") {
			if n, nok := strconv.parse_i64(part); nok {append(&app.g.memory, n)}
		}
	}
}

save_memory :: proc() {
	sb := strings.builder_make(context.temp_allocator)
	for v, i in app.g.memory {
		if i > 0 {strings.write_byte(&sb, ',')}
		strings.write_i64(&sb, v)
	}
	gfx.store_set(KEY_MEM, strings.to_string(sb))
}

start :: proc(k: game.Kind) {
	game.init(&app.g, k)
	app.screen = .Playing
	set_msg(0, "YOUR MOVE (HOLE 1 TO 6)"); set_msg(1, "")
	if k == .Two_Players {set_msg(0, "SOUTH TO MOVE (HOLE 1 TO 6)")}
	app.wait = 0
}

next_round :: proc() {
	g := &app.g
	first := game.Side.South
	if g.kind == .Two_Players {first = g.last_mover == .South ? .North : .South}
	game.new_round(g, first)
	set_msg(0, prompt()); set_msg(1, "")
}

who :: proc(s: game.Side) -> string {
	if app.g.kind == .Two_Players {return s == .South ? "SOUTH" : "NORTH"}
	return s == .South ? "YOU" : "I"
}

prompt :: proc() -> string {
	g := &app.g
	if g.kind == .Two_Players {return fmt.tprintf("%s TO MOVE (HOLE 1 TO 6)", g.turn == .South ? "SOUTH" : "NORTH")}
	if g.turn == .South {return "YOUR MOVE (HOLE 1 TO 6)"}
	return "MY MOVE..."
}

move :: proc(pit: int) {
	g := &app.g
	mover := g.turn
	if !game.play(g, pit) {
		set_msg(1, "ILLEGAL MOVE")
		gfx.tone(120, 120, .Square, 0.05)
		return
	}
	// a click a bean
	beans := 0
	if g.last.last >= g.last_hole {beans = g.last.last - g.last_hole} else {beans = g.last.last + 14 - g.last_hole}
	for i in 0 ..< min(beans, 16) {gfx.tone(900 + f32(i % 3) * 120, 25, .Triangle, 0.05, f32(i) * 70)}
	app.flash = 0.8
	cpu := g.kind != .Two_Players && mover == .North
	news := ""
	if cpu {news = fmt.tprintf("MY MOVE IS %d", pit + 1)}
	if g.last.captured > 0 {
		take := g.kind == .Two_Players ? fmt.tprintf("%s TAKES %d BEANS", who(mover), g.last.captured) : fmt.tprintf("%s TAKE %d BEANS", who(mover), g.last.captured)
		news = news == "" ? take : fmt.tprintf("%s: %s", news, take)
		gfx.tone(523, 90, .Square, 0.04, 500)
		gfx.tone(659, 140, .Square, 0.04, 600)
	}
	if g.over {
		set_msg(1, news)
		round_end()
		return
	}
	if g.last.again {
		again := cpu ? "AND I GO AGAIN" : (g.kind == .Two_Players ? fmt.tprintf("%s GOES AGAIN", who(mover)) : "AGAIN!")
		news = news == "" ? again : fmt.tprintf("%s, %s", news, again)
	}
	set_msg(1, news)
	if game.is_computer_turn(g) {
		app.wait = 0.9
		set_msg(0, "MY MOVE...")
	} else {
		set_msg(0, prompt())
	}
}

round_end :: proc() {
	g := &app.g
	d := g.board[game.HOME_SOUTH] - g.board[game.HOME_NORTH]
	k := g.kind
	r := d > 0 ? 0 : (d < 0 ? 1 : 2)
	app.tally[k][r] += 1
	gfx.store_set(fmt.tprintf("tally%d_%d", int(k), r), fmt.tprintf("%d", app.tally[k][r]))
	if k == .Two_Players {
		if d == 0 {set_msg(0, "DRAW GAME")} else {set_msg(0, fmt.tprintf("%s WINS BY %d POINTS", d > 0 ? "SOUTH" : "NORTH", abs(d)))}
	} else {
		if d == 0 {set_msg(0, "DRAW GAME")} else if d < 0 {set_msg(0, fmt.tprintf("I WIN BY %d POINTS", -d))} else {set_msg(0, fmt.tprintf("YOU WIN BY %d POINTS", d))}
	}
	if g.removed > 0 {
		loser := game.other(g.last_mover)
		set_msg(1, fmt.tprintf("%d BEANS LEFT ON %s SIDE ARE TAKEN OFF", g.removed, loser == .South ? (k == .Two_Players ? "SOUTH'S" : "YOUR") : (k == .Two_Players ? "NORTH'S" : "MY")))
	}
	if g.learned {
		save_memory()
		set_msg(1, "I'LL REMEMBER THAT GAME.")
	}
	if d > 0 {
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 240, .Square, 0.04, 260)
	} else {
		gfx.tone(330, 160, .Square, 0.04); gfx.tone(262, 300, .Square, 0.04, 170)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.flash > 0 {app.flash -= d}
	if app.screen == .Playing && game.is_computer_turn(&app.g) {
		app.wait -= d
		if app.wait <= 0 {
			move(game.computer_move(&app.g))
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

human_turn :: proc() -> bool {
	g := &app.g
	return !g.over && !game.is_computer_turn(g)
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
			start(.Medicine_Man)
		case '2':
			start(.Elder)
		case '3':
			start(.Two_Players)
		}
	case .Playing:
		switch {
		case c >= '1' && c <= '6':
			if human_turn() {move(c - '1')}
		case c == gfx.KEY_ENTER || c == gfx.KEY_SPACE:
			if app.g.over {next_round()}
		case c == gfx.KEY_ESCAPE:
			app.screen = .Title
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch app.screen {
	case .Title:
		if id >= ID_KIND && id < ID_KIND + 3 {start(game.Kind(id - ID_KIND))}
		if id == ID_FORGET {
			clear(&app.g.memory)
			for v in game.START_MEMORY {append(&app.g.memory, v)}
			save_memory()
		}
	case .Playing:
		switch {
		case id >= ID_HOLE && id < ID_HOLE + 6:
			if human_turn() {move(id - ID_HOLE)}
		case id == ID_NEXT:
			if app.g.over {next_round()}
		case id == ID_MENU:
			app.screen = .Title
		}
	}
}

// ---- drawing ----

// Screen position of hole i: South's 0-5 along the bottom left to right, North's 7-12 along the
// top right to left, homes at the ends (North's on the left, South's on the right).
hole_rect :: proc(i: int) -> (x, y, w, h: int) {
	x0 := 62
	pw := 42
	switch {
	case i < 6:
		return x0 + i * pw, 132, 36, 36
	case i == game.HOME_SOUTH:
		return x0 + 6 * pw + 4, 66, 40, 102
	case i < 13:
		return x0 + (12 - i) * pw, 66, 36, 36
	}
	return x0 - 46, 66, 40, 102
}

draw_beans :: proc(x, y, w, h, n: int) {
	cols := max(1, (w - 6) / 6)
	for k in 0 ..< min(n, 40) {
		bx := x + 4 + (k % cols) * 6 + (k / cols) % 2 * 2
		by := y + h - 9 - (k / cols) * 5
		if by < y + 2 {break}
		gfx.rect(bx, by, 4, 3, BEAN)
		gfx.rect(bx, by + 2, 4, 1, BEAN_DARK)
	}
}

draw_board :: proc() {
	g := &app.g
	b := g.board
	gfx.rect(8, 56, W - 16, 122, EARTH)
	gfx.frame(8, 56, W - 16, 122, EARTH_LIT)
	for i in 0 ..< 14 {
		x, y, w, h := hole_rect(i)
		lit := app.flash > 0 && (i == g.last_hole || i == g.last.last)
		gfx.rect(x, y, w, h, lit ? HOLE_LIT : HOLE)
		gfx.frame(x, y, w, h, EARTH_LIT)
		draw_beans(x, y, w, h, b[i])
		s := fmt.tprintf("%d", b[i])
		home := i == game.HOME_SOUTH || i == game.HOME_NORTH
		gfx.text_c(x + w / 2, home ? y + 4 : y + 3, s, home ? GOLD : TEXT)
	}
	// hole numbers for whoever may move
	for p in 0 ..< 6 {
		x, y, w, _ := hole_rect(p)
		gfx.text_c(x + w / 2, y + 40, fmt.tprintf("%d", p + 1), g.turn == .South && human_turn() ? GOLD : DIM)
		if g.turn == .South && human_turn() && b[p] > 0 {gfx.zone(x, y, w, 48, ID_HOLE + p)}
	}
	for p in 0 ..< 6 {
		x, y, w, _ := hole_rect(7 + p)
		two := g.kind == .Two_Players
		gfx.text_c(x + w / 2, y - 10, fmt.tprintf("%d", p + 1), two && g.turn == .North && human_turn() ? GOLD : DIM)
		if two && g.turn == .North && human_turn() && b[7 + p] > 0 {gfx.zone(x, y - 12, w, 48, ID_HOLE + p)}
	}
	n_name := g.kind == .Two_Players ? "NORTH" : (g.kind == .Elder ? "THE ELDER" : "MEDICINE MAN")
	s_name := g.kind == .Two_Players ? "SOUTH" : "YOU"
	gfx.text(12, 46, n_name, g.turn == .North && !g.over ? GOLD : DIM)
	gfx.text(W - 12 - gfx.text_width(s_name), 182, s_name, g.turn == .South && !g.over ? GOLD : DIM)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(INK)
	switch app.screen {
	case .Title:
		draw_title()
	case .Playing:
		draw_playing()
	}
}

draw_playing :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 6, "A W A R I", GOLD, 2)
	tl := app.tally[g.kind]
	gfx.text_c(W / 2, 26, fmt.tprintf("WINS %d  LOSSES %d  TIES %d   BEANS %d TO %d", tl[0], tl[1], tl[2], g.total[.South], g.total[.North]), DIM)
	draw_board()
	gfx.text_c(W / 2, 196, app.msg[0], TEXT)
	gfx.text_c(W / 2, 208, app.msg[1], g.over ? GREEN : DIM)
	y := H - 20
	gfx.button(4, y, "MENU", ID_MENU, DIM, BTN)
	if g.over {gfx.button(W - 4 - 112, y, "ANOTHER ROUND", ID_NEXT, GOLD, BTN)}
	if g.kind == .Medicine_Man {
		s := fmt.tprintf("HE REMEMBERS %d LOST GAMES", len(g.memory))
		gfx.text(60, y + 4, s, DIM)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 14, "A W A R I", GOLD, 3)
	gfx.text_c(W / 2, 44, "THIRTY-SIX BEANS, TWELVE HOLES AND TWO HOMES.", TEXT)
	gfx.text_c(W / 2, 56, "SOW COUNTER-CLOCKWISE. A LAST BEAN HOME GOES", DIM)
	gfx.text_c(W / 2, 66, "AGAIN; ONE IN AN EMPTY HOLE TAKES THE BEANS", DIM)
	gfx.text_c(W / 2, 76, "OPPOSITE. WHEN A SIDE RUNS DRY, WHOEVER DID", DIM)
	gfx.text_c(W / 2, 86, "NOT MOVE LAST LOSES THE BEANS ON HIS SIDE.", DIM)
	gfx.button(50, 104, "1 THE MEDICINE MAN", ID_KIND + 0, TEXT, BTN)
	gfx.text(212, 108, "LEARNS FROM LOSSES", DIM)
	gfx.button(50, 126, "2 THE ELDER", ID_KIND + 1, TEXT, BTN)
	gfx.text(212, 130, "THINKS AHEAD", DIM)
	gfx.button(50, 148, "3 TWO PLAYERS", ID_KIND + 2, TEXT, BTN)
	gfx.text(212, 152, "ONE BOARD", DIM)
	n := len(app.g.memory)
	gfx.text_c(W / 2, 176, fmt.tprintf("THE MEDICINE MAN REMEMBERS %d LOST GAMES", n), DIM)
	if n > len(game.START_MEMORY) {gfx.button(W / 2 - 72, 188, "MAKE HIM FORGET", ID_FORGET, DIM, BTN)}
	gfx.text_c(W / 2, 212, "AFTER \"AWARI\" BY SCOTT ADAMS", DIM)
	gfx.text_c(W / 2, 222, "(SOFTSIDE, MAY 1979)", DIM)
}

// Messages outlive the frame's temporary memory.
set_msg :: proc(i: int, s: string) {
	if len(app.msg[i]) > 0 {delete(app.msg[i])}
	app.msg[i] = strings.clone(s)
}
