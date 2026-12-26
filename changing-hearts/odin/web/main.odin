#+build js
package main

// Changing Hearts' page: nine hearts to tap. Rules in ../game.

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

BG :: 0x181020
DIM :: 0x9080a0
BTN :: 0x382848
OFF :: 0x201828
INK :: 0x181020
DARK :: 0x8c1838
LIGHT :: 0xffb8c8
TILE :: 0x281c34

S :: 98
BX :: (W - 3 * S) / 2
BY :: 44

NOTE := [3]string{"ANOTHER PATTERN, 3 TO 5 PICKS FROM THE GOAL.", "ANOTHER PATTERN, 6 TO 8 PICKS FROM THE GOAL.", "THE PATTERN ABOVE. ELEVEN PICKS AT BEST."}
LEVEL := [3]string{"EASY", "LONGER", "THE MAGAZINE'S"}
HEART := [10]u16{0x198, 0x3fc, 0x7fe, 0x7fe, 0x7fe, 0x3fc, 0x1f8, 0x0f0, 0x060, 0x000} // 12 wide

App :: struct {
	playing: bool,
	level:   int,
	g:       game.Game,
	show:    game.Board, // what is drawn, a moment behind the rules
	lit:     game.Board, // the group about to turn
	turning: f32,
	hint:    int,
	no:      f32,
	t, rest: f32,
	solved:  [3]int,
	best:    int,
	record:  bool,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_UNDO :: 3
ID_AGAIN :: 4
ID_HINT :: 5
ID_LEVEL :: 10
ID_HEART :: 20

main :: proc() {
	app.level = 2
	for i in 0 ..< 3 {app.solved[i] = stored(fmt.tprintf("solved%d", i))}
	app.best = stored("best")
}

play :: proc() {
	game.start(&app.g, game.Level(app.level), seed())
	app.playing, app.show, app.turning, app.hint, app.record, app.no = true, app.g.board, 0, -1, false, 0
	for f, i in ([3]f32{392, 494, 587}) {gfx.tone(f, 130, .Triangle, 0.08, f32(i) * 110)}
}

pick :: proc(i: int) {
	g := &app.g
	if app.turning > 0 || game.won(g) || game.lost(g) {return}
	if !game.pick(g, i) {
		app.no = 1.5
		gfx.tone(140, 130, .Square, 0.05)
		return
	}
	app.lit, app.turning, app.hint, app.no = game.GROUP[i], 0.42, -1, 0
	for k in 0 ..< 3 {gfx.tone(440 + f32(i) * 40, 60, .Triangle, 0.08, f32(k) * 130); gfx.tone(520 + f32(i) * 40, 60, .Triangle, 0.06, 65 + f32(k) * 130)}
}

settle :: proc() {
	g := &app.g
	app.show, app.lit = g.board, 0
	if game.won(g) {
		app.rest = 0.6
		app.solved[app.level] += 1
		keep(fmt.tprintf("solved%d", app.level), app.solved[app.level])
		if app.level == 2 && !g.helped && (app.best == 0 || g.turns < app.best) {
			app.best, app.record = g.turns, true
			keep("best", g.turns)
		}
		for f, i in ([6]f32{523, 659, 784, 659, 784, 1047}) {gfx.tone(f, 140, .Triangle, 0.09, f32(i) * 120)}
	} else if game.lost(g) {
		for i in 0 ..< 6 {gfx.tone(300 - f32(i) * 30, 130, .Saw, 0.05, f32(i) * 110)}
	}
}

back :: proc(all: bool) {
	if app.turning > 0 {return}
	if all {if !game.won(&app.g) {game.again(&app.g)}} else if !game.undo(&app.g) {return}
	app.show, app.hint, app.no = app.g.board, -1, 0
	gfx.tone(330, 80, .Triangle, 0.07)
}

hint :: proc() {if app.turning <= 0 && !game.won(&app.g) && !game.lost(&app.g) {app.hint = game.hint(&app.g)}}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.no = max(app.no - d, 0)
	if app.turning > 0 {
		app.turning -= d
		if app.turning <= 0 {settle()}
	}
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
		case '1' ..= '3':
			app.level = c - '1'
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		}
		return
	}
	switch c {
	case '1' ..= '9':
		pick(c - '1')
	case 'U', gfx.KEY_BACKSPACE:
		back(false)
	case 'I':
		back(true)
	case 'H':
		hint()
	case gfx.KEY_ENTER:
		if game.won(&app.g) && app.turning <= 0 && app.rest <= 0 {play()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_UNDO:
		back(false)
	case ID_AGAIN:
		back(true)
	case ID_HINT:
		hint()
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = id - ID_LEVEL
	case ID_HEART ..< ID_HEART + 9:
		pick(id - ID_HEART)
	}
}

// ---- drawing ----

heart :: proc(x, y, p: int, col: u32) {
	for r, j in HEART {
		for i := 0; i < 12; {
			if r >> uint(11 - i) & 1 == 0 {i += 1; continue}
			n := i
			for n < 12 && r >> uint(11 - n) & 1 == 1 {n += 1}
			gfx.rect(x + i * p, y + j * p, (n - i) * p, p, col)
			i = n
		}
	}
}

small :: proc(x, y: int, b: game.Board, s := 30) {
	for i in 0 ..< 9 {
		gfx.rect(x + i % 3 * s, y + i / 3 * s, s - 2, s - 2, TILE)
		heart(x + i % 3 * s + (s - 2 - 24) / 2, y + i / 3 * s + (s - 2 - 18) / 2, 2, game.light(b, i) ? LIGHT : DARK)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	gfx.text(10, 12, "CHANGING HEARTS", GOLD)
	s := fmt.tprintf("TURNS: %d", g.turns)
	gfx.text(W - 10 - gfx.text_width(s), 12, s, WHITE)
	flash := app.turning > 0 && int(app.turning * 14) % 2 == 0
	for i in 0 ..< 9 {
		x, y := BX + i % 3 * S, BY + i / 3 * S
		in_ := app.lit & (1 << uint(i)) != 0
		gfx.rect(x, y, S - 4, S - 4, app.hint == i ? 0x685020 : in_ && app.turning > 0 ? 0x483458 : TILE)
		if !(in_ && flash) {heart(x + 11, y + 14, 6, game.light(app.show, i) ? LIGHT : DARK)}
		gfx.text(x + 5, y + 5, fmt.tprintf("%d", i + 1), DIM)
		gfx.zone(x, y, S, S, ID_HEART + i)
	}
	gfx.text_c(54, BY + 4, "GOAL", DIM)
	small(9, BY + 18, game.GOAL)
	if app.turning <= 0 && game.won(g) {
		gfx.text_c(W / 2, 348, "CONGRATULATIONS!", GOLD, 2)
		few := game.far[g.begun]
		gfx.text_c(W / 2, 372, fmt.tprintf("DONE IN %d TURNS%s", g.turns, g.turns == few ? ", THE FEWEST THERE ARE!" : fmt.tprintf(". IT CAN BE DONE IN %d.", few)), WHITE)
		if app.record {gfx.text_c(W / 2, 386, "YOUR BEST YET.", GOLD)}
		gfx.button(W / 2 - 108, 402, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		lost := app.turning <= 0 && game.lost(g)
		gfx.text_c(W / 2, 352, lost ? "ALL DARK: THERE IS NO WAY OUT. TAKE IT BACK, OR START OVER." : app.no > 0 ? "YOU MAY ONLY PICK LIGHT HEARTS." : app.hint >= 0 ? fmt.tprintf("PICK %d. FROM HERE IT TAKES %d.", app.hint + 1, game.far[g.board]) : "PICK A LIGHT HEART.", lost || app.no > 0 ? 0xff7088 : TEXT)
		big(8, 374, 160, 48, "U: TAKE BACK", ID_UNDO, len(g.past) > 0)
		big(176, 374, 160, 48, "I: START OVER", ID_AGAIN, g.board != g.begun)
		big(344, 374, 160, 48, "H: HINT", ID_HINT, !lost)
		gfx.text(10, 434, "TAKING BACK AND STARTING OVER COST A TURN EACH.", DIM)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "CHANGING HEARTS", GOLD, 4)
	x := W / 2 - 160
	small(x, 72, game.START)
	small(x + 230, 72, game.GOAL)
	gfx.text_c(W / 2, 100, "TO", TEXT, 2)
	gfx.rect(W / 2 - 34, 124, 60, 4, TEXT)
	for i in 0 ..< 8 {gfx.rect(W / 2 + 26 - i, 124 - i, 4, 4 + i * 2, TEXT)}
	lines := [?]string {
		"GET FROM DARK HEARTS AROUND A LIGHT ONE TO LIGHT HEARTS",
		"AROUND A DARK ONE. YOU MAY ONLY PICK LIGHT HEARTS.",
		"",
		"A CORNER TURNS THE SQUARE OF FOUR IT BELONGS TO. THE MIDDLE",
		"OF AN EDGE TURNS THAT EDGE. THE CENTER TURNS A CROSS OF FIVE.",
		"IF ALL NINE ARE DARK, THERE IS NO WAY OUT.",
	}
	for l, i in lines {gfx.text(16, 184 + i * 14, l, TEXT)}
	choices(70, 284, LEVEL[:], app.level, ID_LEVEL)
	gfx.text(70, 306, NOTE[app.level], DIM)
	gfx.button(W / 2 - 100, 332, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.level == 2 && app.best > 0 {
		gfx.text_c(W / 2, 380, fmt.tprintf("YOUR BEST WITHOUT HINTS: %d TURNS", app.best), GOLD)
	} else if app.solved[app.level] > 0 {gfx.text_c(W / 2, 380, fmt.tprintf("SOLVED: %d", app.solved[app.level]), GOLD)}
	credit("AFTER \"CHANGING HEARTS\" BY STAN OCKERS", "(SOFTSIDE, FEBRUARY 1981).")
}
