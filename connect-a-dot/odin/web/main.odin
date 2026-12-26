#+build js
package main

// Connect-a-Dot's page. Press on the board and the nearest line shows; slide to change it, let go to draw it.
// Rules and the computer player in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SPAN :: 360
BX :: (W - SPAN) / 2
BY :: 50

BG :: 0x14101c
TEXT :: 0xe8e4ec
DIM :: 0x9890a4
FAINT :: 0x544c64
GOLD :: 0xf6c040
WHITE :: 0xffffff
BTN :: 0x30283c
INK :: 0x14101c
COLOR := [2]u32{0xf08038, 0x50a8f0}
FILL := [2]u32{0x8c4418, 0x20588c}

Opponent :: enum u8 {Easy, Middling, Hard, Friend}
OPP := [Opponent]string{.Easy = "EASY", .Middling = "MIDDLING", .Hard = "HARD", .Friend = "A FRIEND"}
SIZE_NAME := [3]string{"5 BY 5", "7 BY 7", "10 BY 10"}

App :: struct {
	playing: bool,
	opp:     Opponent,
	size:    int,
	g:       game.Game,
	wait:    f32,
	cur:     game.Line,
	keys:    bool,
	aim:     game.Line, // under the finger or the mouse
	press:   bool,
	last:    game.Line,
	by:      int, // who drew it
	glow:    f32,
	t:       f32,
	tally:   [Opponent][3][2]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_OPP :: 10
ID_SIZE :: 20

key_of :: proc(o: Opponent, size, i: int) -> string {return fmt.tprintf("tally%d-%d-%d", int(o), size, i)}

main :: proc() {
	buf: [16]u8
	num :: proc(key: string, buf: []u8, other: int) -> int {
		if v, ok := gfx.store_get(key, buf); ok {
			if n, nok := strconv.parse_int(v); nok {return n}
		}
		return other
	}
	for o in Opponent {for s in 0 ..< 3 {for i in 0 ..< 2 {app.tally[o][s][i] = num(key_of(o, s, i), buf[:], 0)}}}
	app.opp = Opponent(clamp(num("opponent", buf[:], 0), 0, 3))
	app.size = clamp(num("size", buf[:], 1), 0, 2)
}

human :: proc(side: int) -> bool {return side == 0 || app.opp == .Friend}
cell :: proc() -> int {return SPAN / app.g.n}

play :: proc() {
	game.start(&app.g, game.SIZES[app.size], u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9), gfx.random() < 0.5 ? 0 : 1)
	app.playing, app.press = true, false
	app.cur, app.aim, app.last = {1, 0}, game.NONE, game.NONE
	app.wait = 0.8
	gfx.store_set("opponent", fmt.tprintf("%d", int(app.opp)))
	gfx.store_set("size", fmt.tprintf("%d", app.size))
	gfx.tone(330, 80, .Triangle, 0.08)
	gfx.tone(494, 120, .Triangle, 0.08, 80)
}

put :: proc(l: game.Line) {
	g := &app.g
	side := g.turn
	n, ok := game.draw(g, l)
	if !ok {
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	app.last, app.by, app.glow = l, side, 1
	app.wait = n > 0 ? 0.17 : 0.55
	if n == 0 {
		gfx.tone(side == 0 ? 440 : 370, 50, .Triangle, 0.08)
	} else {
		for i in 0 ..< n * 2 {gfx.tone((side == 0 ? 587 : 494) * (1 + 0.25 * f32(i)), 70, .Triangle, 0.09, f32(i) * 60)}
	}
	if g.left == 0 {
		won := g.score[0] > g.score[1] ? 0 : 1
		if g.score[0] != g.score[1] {
			app.tally[app.opp][app.size][won] += 1
			gfx.store_set(key_of(app.opp, app.size, won), fmt.tprintf("%d", app.tally[app.opp][app.size][won]))
		}
		up := won == 0 || app.opp == .Friend
		for i in 0 ..< 5 {gfx.tone(up ? 392 + f32(i) * 98 : 392 - f32(i) * 49, 130, .Square, 0.05, 250 + f32(i) * 120)}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.glow = max(app.glow - d * 1.5, 0)
	g := &app.g
	if app.playing && g.left > 0 && !human(g.turn) {
		app.wait -= d
		if app.wait <= 0 {put(game.best_line(g, game.Level(app.opp)))}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down == 0 {return}
	c := int(code)
	if !app.playing {
		if down != 1 {return}
		switch c {
		case '1' ..= '4':
			app.opp = Opponent(c - '1')
		case 'S':
			app.size = (app.size + 1) % 3
		case gfx.KEY_ENTER:
			play()
		}
		return
	}
	g := &app.g
	l := app.cur
	switch c {
	case gfx.KEY_LEFT:
		l.x -= 2
	case gfx.KEY_RIGHT:
		l.x += 2
	case gfx.KEY_UP:
		l.y -= 2
	case gfx.KEY_DOWN:
		l.y += 2
	case gfx.KEY_SPACE, gfx.KEY_TAB:
		// the same dot's other line
		l = l.x % 2 == 1 ? {l.x - 1, l.y + 1} : {l.x + 1, l.y - 1}
		if !game.is_line(g, l) {l = l.x % 2 == 1 ? {l.x - 2, l.y} : {l.x, l.y - 2}}
	case gfx.KEY_ENTER:
		if down != 1 {return}
		if g.left == 0 {
			if app.glow == 0 {play()}
		} else if human(g.turn) {
			app.keys = true
			put(app.cur)
		}
		return
	case gfx.KEY_ESCAPE:
		app.playing = false
		return
	case:
		return
	}
	app.keys = true
	if game.is_line(g, l) {app.cur = l}
}

// The nearest line that is not drawn yet, if the point is on the board or close to it.
nearest :: proc(x, y: f32) -> game.Line {
	g := &app.g
	c := f32(cell())
	px, py := (x - BX) / c * 2, (y - BY) / c * 2
	m := f32(2 * g.n)
	if px < -0.9 || py < -0.9 || px > m + 0.9 || py > m + 0.9 {return game.NONE}
	best, at := f32(1.3), game.NONE
	for ly in int(py) - 1 ..= int(py) + 2 {
		for lx in int(px) - 1 ..= int(px) + 2 {
			l := game.Line{lx, ly}
			if !game.can_draw(g, l) {continue}
			d := abs(px - f32(lx)) + abs(py - f32(ly))
			if d < best {best, at = d, l}
		}
	}
	return at
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	g := &app.g
	yours := app.playing && g.left > 0 && human(g.turn)
	if app.playing {
		app.aim = nearest(x, y)
		if kind == 1 {return}
		if kind == 2 {
			if app.press && yours && app.aim != game.NONE {
				app.keys = false
				app.cur = app.aim
				put(app.aim)
			}
			app.press, app.aim = false, game.NONE
			return
		}
	}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	app.press = id <= 0 && yours
	switch id {
	case ID_PLAY:
		play()
	case ID_MENU:
		app.playing = false
	case ID_OPP ..< ID_OPP + 4:
		app.opp = Opponent(id - ID_OPP)
	case ID_SIZE ..< ID_SIZE + 3:
		app.size = id - ID_SIZE
	}
}

// ---- drawing ----

line :: proc(l: game.Line, col: u32, thick := 4) {
	c := cell()
	if l.y % 2 == 0 {
		gfx.rect(BX + (l.x - 1) * c / 2 + 4, BY + l.y * c / 2 - thick / 2, c - 8, thick, col)
	} else {
		gfx.rect(BX + l.x * c / 2 - thick / 2, BY + (l.y - 1) * c / 2 + 4, thick, c - 8, col)
	}
}

who :: proc(i: int) -> string {return app.opp == .Friend ? i == 0 ? "ORANGE" : "BLUE" : i == 0 ? "YOU" : "COMPUTER"}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	c := cell()
	for i in 0 ..< 2 {
		on := g.left > 0 && g.turn == i
		s := fmt.tprintf("%d", g.score[i])
		x := i == 0 ? BX : BX + SPAN - gfx.text_width(who(i))
		gfx.text(x, 8, who(i), on ? COLOR[i] : DIM)
		gfx.text(i == 0 ? BX : BX + SPAN - gfx.text_width(s, 2), 22, s, COLOR[i], 2)
		if on {gfx.rect(i == 0 ? BX - 14 : BX + SPAN + 6, 8, 8, 8, COLOR[i])}
	}
	gfx.text_c(W / 2, 26, fmt.tprintf("%d TO WIN", game.total(g.n) / 2 + 1), DIM)
	for y in 0 ..< g.n {
		for x in 0 ..< g.n {
			o := g.owner[y][x]
			px, py := BX + x * c, BY + y * c
			if o > 0 {gfx.rect(px + 3, py + 3, c - 6, c - 6, FILL[o - 1])}
			gfx.text_c(px + c / 2, py + c / 2 - (c > 60 ? 8 : 4), fmt.tprintf("%d", game.worth(x, y)), o > 0 ? COLOR[o - 1] : FAINT, c > 60 ? 2 : 1)
		}
	}
	yours := g.left > 0 && human(g.turn)
	for y in 0 ..= 2 * g.n {
		for x := 1 - y % 2; x <= 2 * g.n; x += 2 {
			l := game.Line{x, y}
			if g.drawn[y][x] {line(l, l == app.last && app.glow > 0 ? COLOR[app.by] : l == app.last ? WHITE : 0xb8b0c4)}
		}
	}
	if yours {
		if app.aim != game.NONE {line(app.aim, COLOR[g.turn], app.press ? 8 : 4)} else if app.keys && int(app.t * 3) % 3 != 0 {line(app.cur, g.drawn[app.cur.y][app.cur.x] ? 0xff4040 : COLOR[g.turn], 8)}
	}
	for y in 0 ..= g.n {for x in 0 ..= g.n {gfx.rect(BX + x * c - 3, BY + y * c - 3, 6, 6, WHITE)}}
	if g.left == 0 {
		a, b := g.score[0], g.score[1]
		w := a > b ? 0 : 1
		s := a == b ? "A DRAW" : app.opp == .Friend ? fmt.tprintf("%s WINS", who(w)) : w == 0 ? "YOU WIN" : "THE COMPUTER WINS"
		gfx.text(BX, 424, s, a == b ? TEXT : COLOR[w], 2)
		gfx.button(BX, 450, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		s := yours ? app.opp == .Friend ? fmt.tprintf("%s: DRAW A LINE.", who(g.turn)) : "YOUR LINE." : "THE COMPUTER THINKS."
		gfx.text(BX, 424, s, yours ? COLOR[g.turn] : DIM)
		gfx.text(BX, 440, "CLOSE A BOX AND YOU DRAW AGAIN.", DIM)
		gfx.text(BX, 456, app.keys ? "ARROWS MOVE, SPACE TURNS, ENTER DRAWS." : "PRESS, SLIDE TO THE LINE, LET GO.", DIM)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	// a little board, closing itself
	k := int(app.t * 3) % 26
	for y in 0 ..< 2 {
		for x in 0 ..< 6 {
			n := y * 6 + x
			px, py := 160 + x * 32, 82 + y * 32
			if k > n * 2 {gfx.rect(px + 2, py + 2, 28, 28, FILL[(n / 3) % 2])}
			if k > n * 2 {gfx.rect(px + 30, py + 4, 3, 24, 0xb8b0c4)}
		}
	}
	for y in 0 ..< 3 {
		gfx.rect(162, 81 + y * 32, 188, 2, 0xb8b0c4)
		for x in 0 ..< 7 {gfx.rect(158 + x * 32, 79 + y * 32, 6, 6, WHITE)}
	}
	gfx.text_c(W / 2, 24, "CONNECT-A-DOT", GOLD, 4)
	lines := [?]string {
		"TAKE TURNS TO DRAW A LINE BETWEEN TWO DOTS. CLOSE A BOX AND",
		"IT IS YOURS, AND YOU DRAW AGAIN.",
		"",
		"THE BOXES ARE NOT ALIKE: THEY ARE WORTH MORE AND MORE TOWARD",
		"THE BOTTOM RIGHT. THE MOST POINTS WIN, NOT THE MOST BOXES.",
	}
	for l, i in lines {gfx.text(16, 166 + i * 15, l, TEXT)}
	gfx.text(16, 258, "AGAINST", DIM)
	x := 100
	for o in Opponent {
		on := app.opp == o
		x += gfx.button(x, 254, fmt.tprintf("%d %s", int(o) + 1, OPP[o]), ID_OPP + int(o), on ? INK : TEXT, on ? GOLD : BTN) + 8
	}
	gfx.text(16, 290, "DOTS (S)", DIM)
	x = 100
	for s, i in SIZE_NAME {
		on := app.size == i
		x += gfx.button(x, 286, s, ID_SIZE + i, on ? INK : TEXT, on ? GOLD : BTN) + 8
	}
	gfx.button(W / 2 - 100, 330, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	n := app.tally[app.opp][app.size]
	if n[0] + n[1] > 0 {gfx.text_c(W / 2, 376, app.opp == .Friend ? fmt.tprintf("ORANGE HAS WON %d, BLUE %d", n[0], n[1]) : fmt.tprintf("WON %d, LOST %d", n[0], n[1]), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"CONNECT-A-DOT\" BY DUANE BARTS", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, DECEMBER 1980).", DIM)
}
