#+build js
package main

// Number Battle's page: step across the board and take numbers. Rules in ../game.


import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
TEXT :: 0xe8e4dc
WHITE :: 0xffffff
GOLD :: 0xf6c040

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

keep :: proc(key: string, n: int) {gfx.store_set(key, fmt.tprintf("%d", n))}

seed :: proc() -> u64 {return u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)}

big :: proc(x, y, w, h: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, on ? bg : OFF)
	gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? fg : DIM)
	if on {gfx.zone(x, y, w, h, id)}
}

choices :: proc(x0, y: int, names: []string, on, id: int) {
	x := x0
	for n, i in names {x += gfx.button(x, y, fmt.tprintf("%d %s", i + 1, n), id + i, i == on ? INK : TEXT, i == on ? GOLD : BTN) + 10}
}

credit :: proc(a, b: string) {
	gfx.text_c(W / 2, 436, a, DIM)
	gfx.text_c(W / 2, 450, b, DIM)
}

BG :: 0x14101c
DIM :: 0x9488a8
BTN :: 0x3c2c58
OFF :: 0x201830
INK :: 0x14101c
CELL :: 0x241c34
SPENT :: 0x18141f
YOU :: 0x48c8f0
FOE :: 0xf07848
TIMES := [4]u32{0, 0xe8e4dc, 0xf8d048, 0xff70c0}

S :: 40
BX :: 8
BY :: 36

LEVELS := [6]string{"1", "2", "3", "4", "5", "A FRIEND"}

App :: struct {
	playing: bool,
	level:   int, // 5 a friend
	colors:  int,
	random:  bool,
	g:       game.Game,
	t, wait: f32,
	pop:     f32,
	won:     [5]int,
	lost:    [5]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_BOARD :: 3
ID_LEVEL :: 10
ID_COLORS :: 20
ID_STEP :: 30

main :: proc() {
	app.level, app.colors = 1, 2
	for i in 0 ..< 5 {app.won[i], app.lost[i] = stored(fmt.tprintf("won%d", i)), stored(fmt.tprintf("lost%d", i))}
}

play :: proc() {
	game.start(&app.g, app.colors, !app.random, seed())
	app.playing, app.wait, app.pop = true, 0.9, 0
	for i in 0 ..< 8 {gfx.tone(220 + f32(i) * 70, 50, .Square, 0.04, f32(i) * 45)}
}

friend :: proc() -> bool {return app.level == 5}
yours :: proc() -> bool {return !app.g.over && (friend() || app.g.turn == 0)}

go :: proc(d: int) {
	g := &app.g
	s := g.turn
	before := g.score[s]
	if !game.move(g, d) {gfx.tone(140, 90, .Square, 0.04); return}
	n := g.score[s] - before
	app.pop, app.wait = 0.5, 0.6
	if n > 0 {for i in 0 ..< 2 + n / 9 {gfx.tone((s == 0 ? 440 : 330) + f32(n) * 20 + f32(i) * 90, 60, .Square, 0.05, f32(i) * 55)}} else {gfx.tone(200, 50, .Triangle, 0.06)}
	if g.over {
		app.wait = 1
		if !friend() && g.winner >= 0 {
			l := app.level
			if g.winner == 0 {app.won[l] += 1; keep(fmt.tprintf("won%d", l), app.won[l])} else {app.lost[l] += 1; keep(fmt.tprintf("lost%d", l), app.lost[l])}
		}
		up := friend() || g.winner == 0
		for i in 0 ..< 7 {gfx.tone(up ? 440 + f32(i) * 80 : 400 - f32(i) * 40, 100, .Triangle, 0.09, 200 + f32(i) * 100)}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.pop = max(app.pop - d, 0)
	app.wait = max(app.wait - d, 0)
	if app.playing && !app.g.over && !yours() && app.wait <= 0 {go(game.think(&app.g, app.level + 1))}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down != 1 {return}
	c := int(code)
	if !app.playing {
		switch c {
		case '1' ..= '6':
			app.level = c - '1'
		case 'C':
			app.colors = app.colors % 3 + 1
		case 'B':
			app.random = !app.random
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		}
		return
	}
	d := -1
	switch c {
	case gfx.KEY_UP, 'W':
		d = 0
	case gfx.KEY_RIGHT, 'D':
		d = 1
	case gfx.KEY_DOWN, 'S':
		d = 2
	case gfx.KEY_LEFT, 'A':
		d = 3
	case gfx.KEY_ENTER:
		if app.g.over && app.wait <= 0 {play()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
	if d >= 0 && yours() {go(d)}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.wait <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_BOARD, ID_BOARD + 1:
		app.random = id == ID_BOARD + 1
	case ID_LEVEL ..< ID_LEVEL + 6:
		app.level = id - ID_LEVEL
	case ID_COLORS ..< ID_COLORS + 3:
		app.colors = id - ID_COLORS + 1
	case ID_STEP ..< ID_STEP + 4:
		if yours() {go(id - ID_STEP)}
	}
}

// ---- drawing ----

name :: proc(s: int) -> string {return friend() ? s == 0 ? "PLAYER 1" : "PLAYER 2" : s == 0 ? "YOU" : "THE COMPUTER"}

token :: proc(x, y, s: int, col: u32, l: string) {
	gfx.rect(x + 2, y + 2, s - 4, s - 4, col)
	gfx.text_c(x + s / 2 + 1, y + s / 2 - 8, l, INK, 2)
}

number :: proc(x, y, digit, times: int) {
	gfx.text_c(x + S / 2, y + 9, fmt.tprintf("%d", digit), TIMES[times], 2)
	if times > 1 {gfx.text_c(x + S / 2, y + 28, fmt.tprintf("x%d", times), TIMES[times])}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	gfx.text(BX, 14, fmt.tprintf("FIRST TO %d", g.goal), GOLD)
	for c in 0 ..< 81 {
		x, y := BX + c % 9 * S, BY + c / 9 * S
		gfx.rect(x + 1, y + 1, S - 2, S - 2, g.taken[c] ? SPENT : CELL)
		if !g.taken[c] {number(x, y, g.digit[c], g.times[c])}
	}
	if yours() {
		for d in 0 ..< 4 {
			if t, ok := game.can(g, g.turn, d); ok {
				x, y := BX + t % 9 * S, BY + t / 9 * S
				col: u32 = g.turn == 0 ? YOU : FOE
				if int(app.t * 3) % 3 > 0 {gfx.frame(x + 1, y + 1, S - 2, S - 2, col); gfx.frame(x + 2, y + 2, S - 4, S - 4, col)}
				gfx.zone(x, y, S, S, ID_STEP + d)
			}
		}
	}
	for c, s in g.at {
		k := app.pop > 0 && s != g.turn ? int(app.pop * 12) % 2 : 0
		token(BX + c % 9 * S - k, BY + c / 9 * S - k, S + 2 * k, s == 0 ? YOU : FOE, friend() ? s == 0 ? "1" : "2" : s == 0 ? "Y" : "C")
	}
	// the scores, as columns that grow toward the target
	for s in 0 ..< 2 {
		x := 384 + s * 62
		col: u32 = s == 0 ? YOU : FOE
		gfx.frame(x, BY + 16, 54, 300, col)
		h := min(g.score[s], g.goal) * 296 / g.goal
		gfx.rect(x + 2, BY + 16 + 298 - h, 50, h, col)
		gfx.text_c(x + 27, BY + 322, fmt.tprintf("%d", g.score[s]), WHITE, 2)
		gfx.text_c(x + 27, BY, friend() ? s == 0 ? "ONE" : "TWO" : s == 0 ? "YOU" : "IT", col)
	}
	if g.over {
		gfx.text_c(W / 2, 406, g.winner < 0 ? "A TIE" : g.winner == 0 && !friend() ? "YOU WIN!" : fmt.tprintf("%s WINS", name(g.winner)), g.winner == 0 ? YOU : FOE, 2)
		gfx.button(W / 2 - 108, 432, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		word := friend() ? fmt.tprintf("%s: STEP TO A NEXT-DOOR SQUARE.", name(g.turn)) : g.turn == 0 ? "TAP A FRAMED SQUARE, OR USE THE ARROWS." : "THE COMPUTER IS THINKING."
		gfx.text(BX, 408, word, g.turn == 0 ? YOU : FOE)
		if app.colors > 1 {
			gfx.text(BX, 428, app.colors == 3 ? "YELLOW COUNTS TWICE," : "YELLOW COUNTS TWICE.", TIMES[2])
			if app.colors == 3 {gfx.text(BX + 168, 428, "PINK THREE TIMES.", TIMES[3])}
		}
		gfx.text(BX, 442, "TAKEN SQUARES ARE EMPTY, BUT YOU MAY CROSS THEM.", DIM)
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "NUMBER BATTLE", GOLD, 4)
	x := W / 2 - 4 * S
	D := [8]int{7, 3, 0, 9, 5, 0, 8, 2}
	M := [8]int{1, 2, 0, 3, 1, 0, 1, 2}
	for i in 0 ..< 8 {
		if D[i] == 0 {token(x + i * S, 68, S, i == 2 ? YOU : FOE, i == 2 ? "Y" : "C"); continue}
		gfx.rect(x + i * S + 1, 69, S - 2, S - 2, CELL)
		number(x + i * S, 68, D[i], M[i])
	}
	lines := [?]string {
		"STEP UP, DOWN, LEFT OR RIGHT, AND TAKE THE NUMBER YOU LAND",
		"ON. THEN IT IS THE OTHER SIDE'S TURN. THE FIRST TO REACH THE",
		"TARGET WINS.",
		"",
		"THE COMPUTER LOOKS AS MANY STEPS AHEAD AS ITS LEVEL. IT GIVES",
		"NO THOUGHT TO WHAT YOU ARE UP TO.",
	}
	for l, i in lines {gfx.text(12, 126 + i * 14, l, TEXT)}
	gfx.text(12, 228, "AGAINST", DIM)
	xx := 84
	for n, i in LEVELS {xx += gfx.button(xx, 224, i < 5 ? n : "6 A FRIEND", ID_LEVEL + i, i == app.level ? INK : TEXT, i == app.level ? GOLD : BTN, i < 5 ? 2 : 1) + 8}
	gfx.text(12, 262, "COLORS", DIM)
	xx = 84
	for i in 1 ..= 3 {xx += gfx.button(xx, 258, fmt.tprintf("%d", i), ID_COLORS + i - 1, i == app.colors ? INK : TEXT, i == app.colors ? GOLD : BTN, 2) + 8}
	NOTES := [4]string{"", "TO 100.", "TO 150. YELLOW COUNTS TWICE.", "TO 200. PINK COUNTS THREE TIMES."}
	gfx.text(xx + 6, 264, NOTES[app.colors], DIM)
	gfx.text(12, 298, "BOARD", DIM)
	w := gfx.button(84, 294, "EVEN", ID_BOARD, app.random ? TEXT : INK, app.random ? BTN : GOLD)
	gfx.button(84 + w + 8, 294, "RANDOM", ID_BOARD + 1, app.random ? INK : TEXT, app.random ? GOLD : BTN)
	gfx.text(230, 298, app.random ? "ANY NUMBER ANYWHERE." : "THE SAME FROM BOTH SIDES.", DIM)
	gfx.button(W / 2 - 100, 336, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 374, "KEYS: 1 TO 6, C FOR COLORS, B FOR THE BOARD.", DIM)
	if app.level < 5 && app.won[app.level] + app.lost[app.level] > 0 {
		gfx.text_c(W / 2, 396, fmt.tprintf("LEVEL %d: YOU WON %d, IT WON %d.", app.level + 1, app.won[app.level], app.lost[app.level]), GOLD)
	}
	credit("AFTER \"NUMBER BATTLE\" BY DAVID BOHLKE", "(SOFTSIDE, MARCH 1981).")
}
