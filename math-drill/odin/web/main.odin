#+build js
package main

// Math Drill's page: the flash card, keypad and setup. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 384
H :: 240

BG :: 0x101418
PANEL :: 0x1a2128
CARD :: 0xf4f0e2
CARD_INK :: 0x1a1a1a
TEXT :: 0xe8eef2
DIM :: 0x8a98a6
GOLD :: 0xf4c542
GREEN :: 0x7cd68a
RED :: 0xe8603a
BLUE :: 0x6aa8e8
BTN :: 0x243040

Screen :: enum {
	Setup,
	Drill,
}

App :: struct {
	screen:  Screen,
	d:       game.Drill,
	op:      game.Op,
	players: int,
	limits:  [2]int,
	t:       f32,
	wait:    f32, // after a right answer, before the next card
	best:    [game.Op]int,
}

app: App

ID_OP :: 1 // + op
ID_PLAYERS :: 10
ID_LIM_DOWN :: 11 // + player*2
ID_LIM_UP :: 12
ID_START :: 16
ID_DIGIT :: 20 // + digit
ID_NEXT :: 31
ID_SETUP :: 32

main :: proc() {
	app.players = 1
	app.limits = {5, 5}
	app.op = .Multiply
	buf: [32]u8
	for o in game.Op {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(o)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok && n >= 0 {app.best[o] = n}
		}
	}
	if v, ok := gfx.store_get("limit", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.limits[0] = clamp(n, 1, 20)}
	}
}

start :: proc() {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.new_drill(&app.d, seed, app.op, app.players, app.limits)
	app.screen = .Drill
	app.wait = 0
	gfx.store_set("limit", fmt.tprintf("%d", app.limits[0]))
	card_sound()
}

card_sound :: proc() {gfx.tone(660, 50, .Sine, 0.04)}

pname :: proc(i: int) -> string {return i == 0 ? "PLAYER 1" : "PLAYER 2"}

after_judge :: proc() {
	d := &app.d
	#partial switch d.phase {
	case .Right:
		gfx.tone(784, 80, .Square, 0.035)
		gfx.tone(1047, 120, .Square, 0.035, 90)
		app.wait = 0.9
	case .Wrong, .Too_Long:
		gfx.tone(200, 220, .Saw, 0.04)
	}
}

advance :: proc() {
	d := &app.d
	game.next(d)
	if d.phase == .Over {
		gfx.tone(523, 120, .Square, 0.04)
		gfx.tone(659, 120, .Square, 0.04, 130)
		gfx.tone(784, 260, .Square, 0.04, 260)
		if d.players == 1 && !d.gave_up && d.p[0].points > app.best[d.op] {
			app.best[d.op] = d.p[0].points
			gfx.store_set(fmt.tprintf("best%d", int(d.op)), fmt.tprintf("%d", d.p[0].points))
		}
	} else {
		card_sound()
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.screen == .Drill {
		dr := &app.d
		before := dr.phase
		game.update(dr, d)
		if before == .Asking && dr.phase != .Asking {after_judge()}
		if dr.phase == .Asking && dr.clock < 1.5 && int(dr.clock * 4) != int((dr.clock + d) * 4) {gfx.tone(1200, 15, .Square, 0.02)}
		if dr.phase == .Right {
			app.wait -= d
			if app.wait <= 0 {advance()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

digit :: proc(ch: u8) {
	d := &app.d
	if d.phase != .Asking {return}
	game.type_digit(d, ch)
	gfx.tone(440, 25, .Triangle, 0.04)
	if d.phase != .Asking {after_judge()}
}

limit :: proc(p, by: int) {
	app.limits[p] = clamp(app.limits[p] + by, game.MIN_LIMIT, game.MAX_LIMIT)
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	switch app.screen {
	case .Setup:
		switch c {
		case '1' ..= '5':
			app.op = game.Op(c - '1')
		case 'P':
			app.players = 3 - app.players
		case gfx.KEY_LEFT, '-':
			limit(0, -1)
		case gfx.KEY_RIGHT, '=', '+':
			limit(0, 1)
		case gfx.KEY_DOWN, '[':
			limit(1, -1)
		case gfx.KEY_UP, ']':
			limit(1, 1)
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		}
	case .Drill:
		d := &app.d
		switch {
		case c >= '0' && c <= '9':
			digit(u8(c))
		case c == 'S' || c == gfx.KEY_ESCAPE:
			// the listing's S: change the problems or the time
			app.screen = .Setup
		case c == gfx.KEY_ENTER || c == gfx.KEY_SPACE:
			if d.phase == .Wrong || d.phase == .Too_Long || d.phase == .Right {advance()} else if d.phase == .Over {start()}
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch app.screen {
	case .Setup:
		switch {
		case id >= ID_OP && id < ID_OP + 5:
			app.op = game.Op(id - ID_OP)
		case id == ID_PLAYERS:
			app.players = 3 - app.players
		case id == ID_LIM_DOWN:
			limit(0, -1)
		case id == ID_LIM_UP:
			limit(0, 1)
		case id == ID_LIM_DOWN + 2:
			limit(1, -1)
		case id == ID_LIM_UP + 2:
			limit(1, 1)
		case id == ID_START:
			start()
		}
	case .Drill:
		d := &app.d
		switch {
		case id >= ID_DIGIT && id < ID_DIGIT + 10:
			digit(u8('0' + id - ID_DIGIT))
		case id == ID_NEXT:
			if d.phase == .Over {start()} else {advance()}
		case id == ID_SETUP:
			app.screen = .Setup
		}
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Setup:
		draw_setup()
	case .Drill:
		draw_drill()
	}
}

draw_setup :: proc() {
	gfx.text_c(W / 2, 10, "MATH DRILL", GOLD, 3)
	gfx.text_c(W / 2, 38, "FLASH CARDS UNTIL YOU GET 25 RIGHT. TYPE THE", TEXT)
	gfx.text_c(W / 2, 48, "ANSWER LEFT TO RIGHT, NO ENTER, EACH DIGIT", TEXT)
	gfx.text_c(W / 2, 58, "BEFORE THE TIME RUNS OUT. FAST IS MORE POINTS.", TEXT)
	bx := 4
	for o in game.Op {
		i := int(o)
		label := fmt.tprintf("%d %s", i + 1, game.OP_SHORT[o])
		gfx.button(bx, 78, label, ID_OP + i, o == app.op ? GOLD : TEXT, o == app.op ? 0x3a4a20 : BTN)
		bx += gfx.text_width(label) + 12
	}
	gfx.text_c(W / 2, 100, game.OP_NAMES[app.op], DIM)
	gfx.button(14, 122, app.players == 1 ? "P: ONE PLAYER" : "P: TWO PLAYERS", ID_PLAYERS, GOLD, BTN)
	for p in 0 ..< app.players {
		y := 146 + p * 20
		gfx.text(14, y + 4, fmt.tprintf("%s SECONDS A DIGIT", app.players == 1 ? "" : (p == 0 ? "P1" : "P2")), DIM)
		gfx.button(170, y, " - ", ID_LIM_DOWN + p * 2, TEXT, BTN)
		gfx.text_c(222, y + 4, fmt.tprintf("%d", app.limits[p]), GOLD)
		gfx.button(244, y, " + ", ID_LIM_UP + p * 2, TEXT, BTN)
	}
	if app.players == 2 {gfx.text(286, 154, "A HANDICAP", DIM)}
	gfx.button(W - 14 - 72, 122, "START", ID_START, GOLD, BTN)
	if app.players == 1 && app.best[app.op] > 0 {gfx.text(W - 14 - 88, 106 + 40, fmt.tprintf("BEST %d", app.best[app.op]), DIM)}
	gfx.text_c(W / 2, 200, "AFTER \"MATH DRILL\" BY D. L. BROWN", DIM)
	gfx.text_c(W / 2, 210, "(SOFTSIDE, MAY 1979)", DIM)
}

num :: proc(n: int) -> string {return fmt.tprintf("%d", n)}

// Right-aligned big digits ending at x.
big_r :: proc(x, y: int, s: string, col: u32) {
	gfx.text(x - gfx.text_width(s, 4), y, s, col, 4)
}

draw_card :: proc() {
	d := &app.d
	c := d.card
	cx, cy, cw, ch := 116, 26, 152, 140
	gfx.rect(cx, cy, cw, ch, CARD)
	gfx.frame(cx + 3, cy + 3, cw - 6, ch - 6, 0xb8b0a0)
	answer := ""
	show_answer := d.phase == .Wrong || d.phase == .Too_Long
	if show_answer {answer = num(c.answer)} else if d.n_typed > 0 {answer = string(d.typed[:d.n_typed])}
	ans_col := u32(CARD_INK)
	if d.phase == .Right {ans_col = 0x2a8a3a}
	if show_answer {ans_col = 0xb8402a}
	right := cx + cw - 18
	if c.op == .Divide {
		// divisor ) dividend, the answer above the bar
		big_r(right, cy + 18, answer, ans_col)
		gfx.rect(cx + 70, cy + 58, right - cx - 64, 3, CARD_INK)
		big_r(right, cy + 70, num(c.b), CARD_INK)
		gfx.text(cx + 62, cy + 66, ")", CARD_INK, 5)
		big_r(cx + 60, cy + 70, num(c.a), CARD_INK)
	} else {
		big_r(right, cy + 12, num(c.a), CARD_INK)
		sign := [1]u8{game.OP_SIGNS[c.op]}
		gfx.text(cx + 22, cy + 50, string(sign[:]), CARD_INK, 4)
		big_r(right, cy + 50, num(c.b), CARD_INK)
		gfx.rect(cx + 18, cy + 88, cw - 32, 3, CARD_INK)
		big_r(right, cy + 98, answer, ans_col)
	}
	// time left for this digit
	if d.phase == .Asking {
		f := d.clock / f32(d.p[d.turn].limit)
		gfx.rect(cx, cy + ch + 2, int(f32(cw) * f), 3, f < 0.3 ? RED : BLUE)
	}
}

draw_drill :: proc() {
	d := &app.d
	// the listing's side panel
	for i in 0 ..< d.players {
		x := i == 0 ? 6 : W - 104
		pl := d.p[i]
		on := d.turn == i && d.phase != .Over
		if d.players == 2 {gfx.text(x, 26, pname(i), on ? GOLD : DIM)}
		gfx.text(x, 40, "PROBLEMS", DIM)
		gfx.text(x + 8, 50, num(pl.tried), TEXT)
		gfx.text(x, 64, "CORRECT", DIM)
		gfx.text(x + 8, 74, fmt.tprintf("%d OF %d", pl.right, game.TARGET), TEXT)
		gfx.text(x, 88, "POINTS", DIM)
		gfx.text(x + 8, 98, num(pl.points), GOLD)
		if pl.streak > 1 {gfx.text(x, 112, fmt.tprintf("STREAK %d", pl.streak), GREEN)}
	}
	if d.players == 1 {
		gfx.text(W - 104, 40, game.OP_SHORT[d.op], DIM)
		gfx.text(W - 104, 54, fmt.tprintf("%dS A DIGIT", d.p[0].limit), DIM)
		if app.best[d.op] > 0 {gfx.text(W - 104, 68, fmt.tprintf("BEST %d", app.best[d.op]), DIM)}
	}
	gfx.text_c(W / 2, 8, d.players == 2 && d.phase != .Over ? fmt.tprintf("%s'S CARD", pname(d.turn)) : "MATH DRILL", d.players == 2 ? GOLD : DIM)
	if d.phase == .Over {
		draw_over()
	} else {
		draw_card()
	}
	msg := ""
	col := u32(TEXT)
	#partial switch d.phase {
	case .Asking:
		msg = "TYPE THE ANSWER"
		col = DIM
	case .Right:
		msg = fmt.tprintf("R I G H T !   +%d", d.gained)
		col = GREEN
	case .Wrong:
		msg = "SORRY, THAT'S NOT CORRECT. STUDY THE ANSWER."
		col = RED
	case .Too_Long:
		msg = "Y O U   T O O K   T O O   L O N G"
		col = RED
	}
	gfx.text_c(W / 2, 174, msg, col)
	// keypad
	y := 188
	for k in 0 ..< 10 {
		gfx.button(6 + k * 26, y, num((k + 1) % 10), ID_DIGIT + (k + 1) % 10, d.phase == .Asking ? TEXT : DIM, BTN)
	}
	if d.phase == .Wrong || d.phase == .Too_Long {
		gfx.button(W - 6 - 64, y, "ENTER", ID_NEXT, GOLD, BTN)
	}
	gfx.button(6, H - 22, "S: SETUP", ID_SETUP, DIM, BTN)
}

draw_over :: proc() {
	d := &app.d
	gfx.rect(96, 26, W - 192, 140, PANEL)
	gfx.frame(96, 26, W - 192, 140, DIM)
	if d.players == 1 {
		pl := d.p[0]
		if d.gave_up {
			gfx.text_c(W / 2, 40, "YOU SHOULD STUDY MORE", RED)
			gfx.text_c(W / 2, 56, fmt.tprintf("YOU ONLY GOT %d RIGHT", pl.right), TEXT)
			gfx.text_c(W / 2, 68, fmt.tprintf("OUT OF %d", pl.tried), TEXT)
		} else {
			gfx.text_c(W / 2, 40, "VERY GOOD!", GREEN)
			gfx.text_c(W / 2, 56, fmt.tprintf("YOU GOT 25 OUT OF %d RIGHT", pl.tried), TEXT)
		}
		gfx.text_c(W / 2, 84, fmt.tprintf("THAT'S %d PERCENT!", game.percent(pl)), GOLD)
		gfx.text_c(W / 2, 100, fmt.tprintf("%d POINTS, BEST STREAK %d", pl.points, pl.best_streak), TEXT)
		if !d.gave_up && pl.points >= app.best[d.op] {gfx.text_c(W / 2, 114, "A NEW BEST!", GOLD)}
	} else {
		a, b := d.p[0], d.p[1]
		w := d.winner < 0 ? "A DEAD HEAT!" : fmt.tprintf("%s WINS!", pname(d.winner))
		gfx.text_c(W / 2, 40, w, GOLD)
		gfx.text_c(W / 2, 58, fmt.tprintf("P1 %d RIGHT OF %d, %d PTS", a.right, a.tried, a.points), TEXT)
		gfx.text_c(W / 2, 70, fmt.tprintf("P2 %d RIGHT OF %d, %d PTS", b.right, b.tried, b.points), TEXT)
		gfx.text_c(W / 2, 86, fmt.tprintf("%d%% AND %d%%", game.percent(a), game.percent(b)), DIM)
	}
	gfx.button(W / 2 - 52, 136, "DRILL AGAIN", ID_NEXT, GOLD, BTN)
}
