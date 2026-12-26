#+build js
package main

// Speedello's page: the board, the listing's two bars that show who has more, and the clock, which runs only on
// your own moves. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BX :: 100
BY :: 44
CELL :: 44

BG :: 0x0c1218
TEXT :: 0xdce8e4
DIM :: 0x84989c
FAINT :: 0x445458
GOLD :: 0xf6c040
WHITE :: 0xffffff
BTN :: 0x20343c
INK :: 0x0c1218
BOARD :: 0x2c4c74
GRID :: 0x182c48
COLOR := [2]u32{0x58d070, 0xf05840}
NAME := [2]string{"GREEN", "RED"}

Opponent :: enum u8 {Listing, Sharp, Master, Friend}
OPP := [Opponent]string{.Listing = "SPEEDY", .Sharp = "SHARP", .Master = "MASTER", .Friend = "A FRIEND"}
ABOUT := [Opponent]string {
	.Listing = "PLAYS AS THE LISTING DOES: BY THE SQUARE, NOT BY THE PIECES.",
	.Sharp   = "LOOKS A MOVE AHEAD.",
	.Master  = "LOOKS FIVE MOVES AHEAD, AND SEES THE END COMING.",
	.Friend  = "TWO PLAYERS, TAKING TURNS HERE. EACH HAS A CLOCK.",
}

App :: struct {
	playing: bool,
	opp:     Opponent,
	g:       game.Game,
	clock:   [2]f32, // seconds
	wait:    f32,
	cur:     int,
	keys:    bool, // the cursor is in use
	turned:  u64, // pieces turning over
	anim:    f32,
	msg:     string,
	bad:     f32,
	record:  bool,
	t:       f32,
	tally:   [Opponent][2]int,
	fast:    [Opponent]int, // tenths of a second, 0 none
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_OPP :: 10
ID_SQUARE :: 100

main :: proc() {
	buf: [16]u8
	num :: proc(key: string, buf: []u8) -> int {
		if v, ok := gfx.store_get(key, buf); ok {
			if n, nok := strconv.parse_int(v); nok {return n}
		}
		return 0
	}
	for o in Opponent {
		for i in 0 ..< 2 {app.tally[o][i] = num(fmt.tprintf("tally%d-%d", int(o), i), buf[:])}
		app.fast[o] = num(fmt.tprintf("fast%d", int(o)), buf[:])
	}
	app.opp = Opponent(clamp(num("opponent", buf[:]), 0, 3))
}

human :: proc(side: int) -> bool {return side == 0 || app.opp == .Friend}

play :: proc() {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.start(&app.g, seed, gfx.random() < 0.5 ? 0 : 1) // line 290: a coin says who begins
	app.playing, app.record = true, false
	app.clock = {}
	app.wait, app.anim, app.turned = 0.9, 0, 0
	app.cur, app.msg = 27, ""
	gfx.store_set("opponent", fmt.tprintf("%d", int(app.opp)))
	gfx.tone(392, 90, .Triangle, 0.08)
	gfx.tone(523, 140, .Triangle, 0.08, 90)
}

put :: proc(sq: int) {
	g := &app.g
	side := g.turn
	f, ok := game.play(g, sq)
	if !ok {
		app.bad = 0.8
		gfx.tone(130, 160, .Square, 0.05)
		return
	}
	app.turned, app.anim = f, 1
	app.msg = ""
	app.wait = 0.75
	for i in 0 ..< min(game.count(f), 10) {gfx.tone((side == 0 ? 440 : 330) + f32(i) * 40, 45, .Triangle, 0.07, f32(i) * 45)}
	if g.over {
		finish()
	} else if g.turn == side {
		app.msg = NAME[1 - side]
		gfx.tone(220, 200, .Square, 0.04, 450)
	}
}

finish :: proc() {
	g := &app.g
	a, b := game.count(g.side[0]), game.count(g.side[1])
	if a == b {return}
	i := a > b ? 0 : 1
	app.tally[app.opp][i] += 1
	gfx.store_set(fmt.tprintf("tally%d-%d", int(app.opp), i), fmt.tprintf("%d", app.tally[app.opp][i]))
	if app.opp == .Friend || i == 0 {
		for f, k in ([5]f32{523, 659, 784, 659, 1047}) {gfx.tone(f, 140, .Square, 0.05, 500 + f32(k) * 130)}
	} else {
		gfx.tone(294, 220, .Square, 0.05, 500)
		gfx.tone(196, 420, .Square, 0.05, 730)
	}
	if app.opp != .Friend && i == 0 {
		t := max(int(app.clock[0] * 10), 1)
		if app.fast[app.opp] == 0 || t < app.fast[app.opp] {
			app.fast[app.opp], app.record = t, true
			gfx.store_set(fmt.tprintf("fast%d", int(app.opp)), fmt.tprintf("%d", t))
		}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.anim = max(app.anim - d * 2.6, 0)
	app.bad = max(app.bad - d, 0)
	g := &app.g
	if app.playing && !g.over {
		if human(g.turn) {
			app.clock[g.turn] += f32(min(dt, 1))
		} else {
			app.wait -= d
			if app.wait <= 0 {put(game.best_move(g, game.Level(app.opp)))}
		}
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
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		}
		return
	}
	x, y := app.cur % 8, app.cur / 8
	switch c {
	case gfx.KEY_LEFT:
		x = max(x - 1, 0)
	case gfx.KEY_RIGHT:
		x = min(x + 1, 7)
	case gfx.KEY_UP:
		y = max(y - 1, 0)
	case gfx.KEY_DOWN:
		y = min(y + 1, 7)
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		if down != 1 {return}
		if app.g.over {
			if app.anim == 0 {play()}
		} else if human(app.g.turn) {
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
	app.cur = y * 8 + x
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.playing = false
	case id >= ID_OPP && id < ID_OPP + 4:
		app.opp = Opponent(id - ID_OPP)
	case id >= ID_SQUARE && id < ID_SQUARE + 64:
		if app.playing && !app.g.over && human(app.g.turn) {
			app.keys = false
			app.cur = id - ID_SQUARE
			put(app.cur)
		}
	}
}

// ---- drawing ----

// Half widths of a disc of radius 18, two pixels a row.
DISC := [18]f32{5.9, 9.9, 12.4, 14.1, 15.5, 16.4, 17.1, 17.6, 17.9, 17.9, 17.6, 17.1, 16.4, 15.5, 14.1, 12.4, 9.9, 5.9}

disc :: proc(cx, cy: int, col: u32, wide: f32 = 1, scale: f32 = 1) {
	for w, i in DISC {
		hw := w * wide * scale
		gfx.rectf(f32(cx) - hw, f32(cy) + (f32(i) * 2 - 18) * scale, hw * 2, 2 * scale + 0.3, col)
	}
}

clock :: proc(s: f32) -> string {
	n := int(s * 10)
	return fmt.tprintf("%d:%02d.%d", n / 600, n / 10 % 60, n % 10)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	n := [2]int{game.count(g.side[0]), game.count(g.side[1])}
	// the listing's bars
	for i in 0 ..< 2 {
		x := 18 + i * 34
		gfx.rect(x, BY, 24, 8 * CELL, 0x141e26)
		h := n[i] * 8 * CELL / 64
		gfx.rect(x, BY + 8 * CELL - h, 24, h, COLOR[i])
		gfx.text_c(x + 12, BY - 14, fmt.tprintf("%d", n[i]), COLOR[i])
	}
	gfx.rect(10, BY + 4 * CELL, 74, 1, DIM)
	mine := !g.over && human(g.turn)
	can := mine ? game.moves(g.side[g.turn], g.side[1 - g.turn]) : 0
	gfx.rect(BX - 3, BY - 3, 8 * CELL + 6, 8 * CELL + 6, GRID)
	for sq in 0 ..< 64 {
		x, y := BX + sq % 8 * CELL, BY + sq / 8 * CELL
		b := u64(1) << uint(sq)
		gfx.rect(x + 1, y + 1, CELL - 2, CELL - 2, sq == g.last ? 0x3c6494 : BOARD)
		if mine {gfx.zone(x, y, CELL, CELL, ID_SQUARE + sq)}
		cx, cy := x + CELL / 2, y + CELL / 2
		for i in 0 ..< 2 {
			if g.side[i] & b == 0 {continue}
			col := COLOR[i]
			wide: f32 = 1
			if app.turned & b != 0 && app.anim > 0 {
				wide = max(abs(app.anim * 2 - 1), 0.06)
				if app.anim > 0.5 {col = COLOR[1 - i]}
			}
			disc(cx, cy, col, wide)
		}
		if can & b != 0 {gfx.rect(cx - 3, cy - 3, 6, 6, 0x88a8d0)}
		if mine && app.keys && sq == app.cur {gfx.frame(x + 2, y + 2, CELL - 4, CELL - 4, app.bad > 0 ? 0xff4040 : WHITE); gfx.frame(x + 3, y + 3, CELL - 6, CELL - 6, app.bad > 0 ? 0xff4040 : WHITE)}
	}
	if app.opp == .Friend {
		for i in 0 ..< 2 {
			s := fmt.tprintf("%s %s", NAME[i], clock(app.clock[i]))
			gfx.text(i == 0 ? BX : W - 60 - gfx.text_width(s), 14, s, g.turn == i && !g.over ? COLOR[i] : DIM)
		}
	} else {
		gfx.text(BX, 10, clock(app.clock[0]), mine ? WHITE : DIM, 2)
		s := OPP[app.opp]
		if f := app.fast[app.opp]; f > 0 {s = fmt.tprintf("%s: BEST WIN %s", s, clock(f32(f) / 10 + 0.01))}
		gfx.text(BX + 8 * CELL - gfx.text_width(s), 14, s, DIM)
	}
	y := BY + 8 * CELL + 14
	if g.over {
		won := n[0] > n[1]
		s := n[0] == n[1] ? "A DRAW" : app.opp == .Friend ? fmt.tprintf("%s WINS", NAME[won ? 0 : 1]) : won ? "YOU WIN" : "THE COMPUTER WINS"
		gfx.text(BX, y, s, n[0] == n[1] ? TEXT : COLOR[won ? 0 : 1], 2)
		if app.opp != .Friend && won {gfx.text(BX, y + 24, app.record ? fmt.tprintf("IN %s, YOUR FASTEST WIN YET.", clock(app.clock[0])) : fmt.tprintf("IN %s.", clock(app.clock[0])), TEXT)}
		gfx.button(BX, y + 42, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		s := mine ? app.opp == .Friend ? fmt.tprintf("%s TO MOVE.", NAME[g.turn]) : "YOUR MOVE. THE CLOCK IS RUNNING." : "THE COMPUTER THINKS."
		gfx.text(BX, y, s, mine ? COLOR[g.turn] : DIM)
		s = app.bad > 0 ? "THAT WOULD TURN NOTHING. TAKE A SQUARE WITH A DOT." : app.msg != "" ? fmt.tprintf("%s COULD NOT MOVE, AND MISSES A TURN.", app.msg) : "SHUT THEIR PIECES IN BETWEEN YOURS TO TURN THEM."
		gfx.text(BX, y + 18, s, app.bad > 0 || app.msg != "" ? GOLD : DIM)
		gfx.text(BX, y + 36, "TAP, OR ARROWS AND ENTER.", FAINT)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	for i in 0 ..< 8 {
		k := int(app.t * 3) % 16
		on := i < k && k <= i + 8
		phase := app.t * 3 - f32(int(app.t * 3))
		turning := i == k - 1 || i == k - 9
		disc(74 + i * 52, 104, COLOR[on ? 1 : 0], turning ? max(abs(phase * 2 - 1), 0.06) : 1)
	}
	gfx.text_c(W / 2, 28, "SPEEDELLO", GOLD, 5)
	lines := [?]string {
		"PUT A PIECE DOWN SO THAT A LINE OF THE OTHER COLOR IS SHUT IN",
		"BETWEEN IT AND ANOTHER OF YOURS, AND THE WHOLE LINE TURNS",
		"OVER. WHO HAS MORE WHEN NOBODY CAN MOVE WINS.",
		"",
		"YOUR CLOCK RUNS WHILE YOU THINK. WIN, AND WIN FAST.",
	}
	for l, i in lines {gfx.text(10, 146 + i * 15, l, TEXT)}
	gfx.text(10, 238, "AGAINST", DIM)
	x := 10
	for o in Opponent {
		on := app.opp == o
		x += gfx.button(x, 256, fmt.tprintf("%d %s", int(o) + 1, OPP[o]), ID_OPP + int(o), on ? INK : TEXT, on ? GOLD : BTN) + 10
	}
	gfx.text(10, 282, ABOUT[app.opp], DIM)
	gfx.button(W / 2 - 100, 318, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	n := app.tally[app.opp]
	if n[0] + n[1] > 0 {
		s := app.opp == .Friend ? fmt.tprintf("GREEN HAS WON %d, RED %d", n[0], n[1]) : fmt.tprintf("WON %d, LOST %d", n[0], n[1])
		if f := app.fast[app.opp]; f > 0 {s = fmt.tprintf("%s. FASTEST WIN %s", s, clock(f32(f) / 10 + 0.01))}
		gfx.text_c(W / 2, 364, s, GOLD)
	}
	gfx.text_c(W / 2, 432, "AFTER \"SPEEDELLO\" BY DAVID BOHLKE", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, DECEMBER 1980).", DIM)
}
