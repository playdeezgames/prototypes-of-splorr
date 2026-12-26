#+build js
package main

// Pressups' page: a board of raised blocks, the marker, and the holes it leaves. Rules and the computer in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
CELL :: 50
BX :: (W - 7 * CELL) / 2
BY :: 52

BG :: 0x101418
TEXT :: 0xe4e8ec
DIM :: 0x8894a0
FAINT :: 0x4c5864
GOLD :: 0xf6c040
WHITE :: 0xffffff
BTN :: 0x283440
INK :: 0x101418
COLOR := [2]u32{0xf0a030, 0x48a8e8}
SHADE := [2]u32{0x945c10, 0x20608c}
STONE :: 0x687480
STONE_SHADE :: 0x3c444c
HOLE :: 0x080a0c

Opponent :: enum u8 {Listing, Sharp, Master, Friend}
OPP := [Opponent]string{.Listing = "TRS-80", .Sharp = "SHARP", .Master = "MASTER", .Friend = "A FRIEND"}
ABOUT := [Opponent]string {
	.Listing = "KNOWS A FEW TRICKS AT THE CORNERS, AS IN THE MAGAZINE.",
	.Sharp   = "LOOKS THREE MOVES AHEAD.",
	.Master  = "LOOKS AS FAR AHEAD AS IT CAN.",
	.Friend  = "TWO PLAYERS, TAKING TURNS HERE.",
}

App :: struct {
	playing: bool,
	opp:     Opponent,
	second:  bool, // the other side begins
	g:       game.Game,
	wait:    f32,
	cur:     int,
	keys:    bool,
	from:    int,
	slide:   f32,
	bad:     f32,
	t:       f32,
	tally:   [Opponent][2]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_FIRST :: 3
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
	for o in Opponent {for i in 0 ..< 2 {app.tally[o][i] = num(fmt.tprintf("tally%d-%d", int(o), i), buf[:])}}
	app.opp = Opponent(clamp(num("opponent", buf[:]), 0, 3))
	app.second = num("second", buf[:]) == 1
}

human :: proc(side: int) -> bool {return side == 0 || app.opp == .Friend}

play :: proc() {
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9), app.second ? 1 : 0)
	app.playing, app.wait, app.cur, app.slide, app.bad = true, 0.8, 24, 0, 0
	gfx.store_set("opponent", fmt.tprintf("%d", int(app.opp)))
	gfx.store_set("second", app.second ? "1" : "0")
	gfx.tone(262, 80, .Triangle, 0.08)
	gfx.tone(392, 120, .Triangle, 0.08, 80)
}

put :: proc(sq: int) {
	g := &app.g
	from := g.at
	if !game.play(g, sq) {
		app.bad = 0.8
		gfx.tone(130, 140, .Square, 0.05)
		return
	}
	app.from, app.slide = from, from < 0 ? 0 : 1
	app.wait, app.bad = 0.75, 0
	switch o := game.owner(sq); o {
	case -1:
		gfx.tone(294, 60, .Triangle, 0.08)
	case:
		gfx.tone(o == 0 ? 523 : 392, 70, .Triangle, 0.09)
		gfx.tone(o == 0 ? 784 : 587, 110, .Triangle, 0.09, 70)
	}
	if !g.over {return}
	w := game.winner(g)
	if w >= 0 {
		app.tally[app.opp][w] += 1
		gfx.store_set(fmt.tprintf("tally%d-%d", int(app.opp), w), fmt.tprintf("%d", app.tally[app.opp][w]))
	}
	up := w == 0 || app.opp == .Friend
	for i in 0 ..< 5 {gfx.tone(w < 0 ? 392 : up ? 392 + f32(i) * 98 : 392 - f32(i) * 49, 130, .Square, 0.05, 300 + f32(i) * 120)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.slide = max(app.slide - d * 6, 0)
	app.bad = max(app.bad - d, 0)
	g := &app.g
	if app.playing && !g.over && !human(g.turn) {
		app.wait -= d
		if app.wait <= 0 {put(game.best_move(g, game.Level(app.opp)))}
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
		case 'F':
			app.second = !app.second
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		}
		return
	}
	x, y := app.cur % 7, app.cur / 7
	switch c {
	case gfx.KEY_LEFT:
		x = max(x - 1, 0)
	case gfx.KEY_RIGHT:
		x = min(x + 1, 6)
	case gfx.KEY_UP:
		y = max(y - 1, 0)
	case gfx.KEY_DOWN:
		y = min(y + 1, 6)
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		if down != 1 {return}
		app.keys = true
		if app.g.over {play()} else if human(app.g.turn) {put(app.cur)}
		return
	case gfx.KEY_ESCAPE:
		app.playing = false
		return
	case:
		return
	}
	app.keys = true
	app.cur = y * 7 + x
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
	case id == ID_FIRST:
		app.second = !app.second
	case id >= ID_OPP && id < ID_OPP + 4:
		app.opp = Opponent(id - ID_OPP)
	case id >= ID_SQUARE && id < ID_SQUARE + game.ALL:
		if app.playing && !app.g.over && human(app.g.turn) {
			app.keys = false
			app.cur = id - ID_SQUARE
			put(app.cur)
		}
	}
}

// ---- drawing ----

who :: proc(i: int) -> string {return app.opp == .Friend ? i == 0 ? "ORANGE" : "BLUE" : i == 0 ? "YOU" : OPP[app.opp]}

block :: proc(x, y, s: int, o: int, lit: bool) {
	face, side: u32 = o < 0 ? STONE : COLOR[o], o < 0 ? STONE_SHADE : SHADE[o]
	gfx.rect(x + 2, y + 6, s - 4, s - 8, side)
	gfx.rect(x + 2, y + 2, s - 4, s - 10, face)
	if lit {gfx.frame(x + 5, y + 5, s - 10, s - 16, WHITE)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	for i in 0 ..< 2 {
		on := !g.over && g.turn == i
		s := fmt.tprintf("%d", g.score[i])
		gfx.text(i == 0 ? BX : BX + 7 * CELL - gfx.text_width(who(i)), 8, who(i), on ? COLOR[i] : DIM)
		gfx.text(i == 0 ? BX : BX + 7 * CELL - gfx.text_width(s, 2), 22, s, COLOR[i], 2)
		if on {gfx.rect(i == 0 ? BX - 14 : BX + 7 * CELL + 6, 8, 8, 8, COLOR[i])}
	}
	gfx.text_c(W / 2, 26, "OF 10 EACH", FAINT)
	mine := !g.over && human(g.turn)
	can := mine ? game.moves(g) : 0
	gfx.rect(BX - 4, BY - 4, 7 * CELL + 8, 7 * CELL + 8, 0x1c242c)
	for sq in 0 ..< game.ALL {
		x, y := BX + sq % 7 * CELL, BY + sq / 7 * CELL
		b := u64(1) << uint(sq)
		if g.gone & b != 0 {gfx.rect(x + 3, y + 3, CELL - 6, CELL - 6, HOLE)} else {block(x, y, CELL, game.owner(sq), can & b != 0 && g.at >= 0)}
		if mine {gfx.zone(x, y, CELL, CELL, ID_SQUARE + sq)}
	}
	if g.at >= 0 {
		x, y := f32(g.at % 7), f32(g.at / 7)
		if app.slide > 0 {
			x += (f32(app.from % 7) - x) * app.slide
			y += (f32(app.from / 7) - y) * app.slide
		}
		px, py := BX + int(x * CELL) + CELL / 2, BY + int(y * CELL) + CELL / 2
		gfx.rect(px - 7, py - 13, 14, 26, WHITE)
		gfx.rect(px - 13, py - 7, 26, 14, WHITE)
		gfx.rect(px - 10, py - 10, 20, 20, WHITE)
		gfx.rect(px - 6, py - 6, 12, 12, g.over ? STONE : COLOR[g.turn])
	}
	if mine && app.keys {
		x, y := BX + app.cur % 7 * CELL, BY + app.cur / 7 * CELL
		for i in 0 ..< 3 {gfx.frame(x + i, y + i, CELL - 2 * i, CELL - 2 * i, app.bad > 0 ? 0xff4040 : GOLD)}
	}
	y := BY + 7 * CELL + 12
	if g.over {
		w := game.winner(g)
		s := w < 0 ? "A TIE" : app.opp == .Friend ? fmt.tprintf("%s WINS", who(w)) : w == 0 ? "YOU WIN" : "THE COMPUTER WINS"
		gfx.text(BX, y, s, w < 0 ? TEXT : COLOR[w], 2)
		if max(g.score[0], g.score[1]) < game.FULL {gfx.text(BX, y + 20, "NOWHERE LEFT TO GO.", DIM)}
		gfx.button(BX, y + 36, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		s := mine ? g.at < 0 ? "BEGIN ON ANY GRAY BLOCK." : app.opp == .Friend ? fmt.tprintf("%s TO MOVE.", who(g.turn)) : "YOUR MOVE." : "THE COMPUTER THINKS."
		gfx.text(BX, y, s, mine ? COLOR[g.turn] : DIM)
		gfx.text(BX, y + 18, app.bad > 0 ? g.at < 0 ? "NOT THERE: A GRAY ONE." : "ONE STEP FROM THE MARKER, ONTO A BLOCK." : "ONE STEP ANY WAY. NOBODY COMES BACK.", app.bad > 0 ? GOLD : DIM)
		gfx.text(BX, y + 36, "TAP, OR ARROWS AND ENTER.", FAINT)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "PRESSUPS", GOLD, 5)
	// a row of blocks, going down one by one
	k := int(app.t * 2) % 11
	for i in 0 ..< 8 {
		x := 56 + i * 50
		if i < k {gfx.rect(x + 3, 85, 44, 44, HOLE)} else {block(x, 82, 50, i % 3 - 1, false)}
	}
	lines := [?]string {
		"YOU BOTH MOVE THE SAME MARKER, ONE STEP IN ANY DIRECTION.",
		"EVERY BLOCK IT STANDS ON IS GONE FOR GOOD.",
		"",
		"ORANGE BLOCKS, TOP AND BOTTOM, SCORE FOR YOU; BLUE ONES, AT",
		"THE SIDES, FOR THE OTHER SIDE, WHOEVER STEPS THERE.",
		"TEN POINTS WIN. IF NOBODY CAN MOVE, WHO IS AHEAD WINS.",
	}
	for l, i in lines {gfx.text(16, 146 + i * 15, l, TEXT)}
	gfx.text(16, 256, "AGAINST", DIM)
	x := 92
	for o in Opponent {
		on := app.opp == o
		x += gfx.button(x, 252, fmt.tprintf("%d %s", int(o) + 1, OPP[o]), ID_OPP + int(o), on ? INK : TEXT, on ? GOLD : BTN) + 8
	}
	gfx.text(16, 276, ABOUT[app.opp], DIM)
	gfx.button(16, 298, fmt.tprintf("F: %s BEGIN%s", app.second ? who(1) : who(0), app.opp == .Friend || app.second ? "S" : ""), ID_FIRST, TEXT, BTN)
	gfx.button(W / 2 - 100, 336, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	n := app.tally[app.opp]
	if n[0] + n[1] > 0 {gfx.text_c(W / 2, 382, app.opp == .Friend ? fmt.tprintf("ORANGE HAS WON %d, BLUE %d", n[0], n[1]) : fmt.tprintf("WON %d, LOST %d", n[0], n[1]), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"PRESSUPS\" BY CARL AND ELLEN WEAVER", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JANUARY 1981).", DIM)
}
