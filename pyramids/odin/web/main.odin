#+build js
package main

// Pyramids' page: the listing's fifteen block-graphic pyramids on a TRS-80 screen, its REMOVE,
// FROM and TO prompts (typed numbers or taps), undo, hints and best results. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 448
CW :: 8
CH :: 24
PANEL_Y :: trs80.ROWS * CH

BG :: 0x080c10
TEXT :: 0xe8ecd8
DIM :: 0x7a8490
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x1c2630
INK :: 0x080c10
SAND :: 0xe8d8a0

COLOURS := [4]u32{SAND, GOLD, GREEN, DIM}

// Lines 770 to 1080: each pyramid's apex on the 128 by 48 graphics grid.
APEX := [game.N][2]int {
	{56, 4},
	{46, 13}, {67, 13},
	{36, 22}, {57, 22}, {78, 22},
	{26, 31}, {47, 31}, {68, 31}, {89, 31},
	{16, 40}, {37, 40}, {58, 40}, {79, 40}, {100, 40},
}

// Lines 1090 and 1100: where the numbers are printed.
LABEL := [game.N]int{159, 346, 356, 533, 543, 554, 720, 730, 741, 751, 907, 917, 928, 938, 949}

Screen :: enum {
	Title,
	Play,
}

App :: struct {
	screen: Screen,
	g:      game.Game,
	solver: ^game.Solver,
	scr:    trs80.Screen,
	typed:  [8]u8,
	ntyped: int,
	from:   int, // -1 until a FROM is given
	msg:    string,
	msg_col: u32,
	hint:   game.Jump,
	show_hint: bool,
	best:   [game.N]int, // fewest left from each start, 0 = not played
	t:      f32,
}

app: App

ID_PYR :: 1 // + position
ID_UNDO :: 30
ID_HINT :: 31
ID_RESTART :: 32
ID_MENU :: 33
ID_START :: 34

main :: proc() {
	app.solver = new(game.Solver)
	buf: [16]u8
	for p in 0 ..< game.N {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", p + 1), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[p] = n}
		}
	}
	app.from = -1
}

set_msg :: proc(s: string, col: u32 = TEXT) {
	delete(app.msg)
	app.msg = strings.clone(s)
	app.msg_col = col
}

start :: proc() {
	game.init(&app.g)
	app.screen = .Play
	app.from = -1
	app.ntyped = 0
	app.show_hint = false
	set_msg("REMOVE ANY ONE PYRAMID TO BEGIN", DIM)
}

thud :: proc() {gfx.noise(40, 0.06)}
buzz :: proc() {gfx.tone(140, 140, .Square, 0.04)}

// A number given, by typing or by a tap.
enter :: proc(n: int) {
	g := &app.g
	app.show_hint = false
	if n == 99 {start(); return}
	if n == 999 {app.screen = .Title; return}
	p := n - 1
	if g.over {return}
	if g.start < 0 {
		if p < 0 || p >= game.N {buzz(); set_msg("A NUMBER FROM 1 TO 15", RED); return}
		game.remove_first(g, p)
		thud()
		set_msg("NOW JUMP ONE OVER ANOTHER INTO AN EMPTY SPACE", DIM)
		return
	}
	if app.from < 0 {
		if p < 0 || p >= game.N || p not_in g.board {buzz(); set_msg("THERE IS NO PYRAMID THERE", RED); return}
		app.from = p
		set_msg(fmt.tprintf("FROM %d: NOW WHERE TO?", n), DIM)
		gfx.tone(660, 40, .Triangle, 0.04)
		return
	}
	from := app.from
	app.from = -1
	if p == from {set_msg("", DIM); return}
	switch game.move(g, from, p) {
	case .Done:
		thud()
		gfx.tone(330, 60, .Triangle, 0.04, 60)
		if g.over {finish()} else {set_msg(fmt.tprintf("%d LEFT", game.left(g)), DIM)}
	case .Not_There:
		buzz(); set_msg("THERE IS NO PYRAMID THERE", RED)
	case .Bad_Jump:
		buzz(); set_msg(fmt.tprintf("%d CAN'T JUMP TO %d", from + 1, n), RED)
	}
}

finish :: proc() {
	g := &app.g
	l := game.left(g)
	b := &app.best[g.start]
	if b^ == 0 || l < b^ {
		b^ = l
		gfx.store_set(fmt.tprintf("best%d", g.start + 1), fmt.tprintf("%d", l))
	}
	set_msg(fmt.tprintf("NO JUMPS LEFT. %s", game.rating(l)), l == 1 ? GREEN : GOLD)
	if l == 1 {
		for i in 0 ..< 4 {gfx.tone(523 * f32(1 + i) / 2 + 262, 120, .Square, 0.05, f32(i) * 130)}
	}
}

do_undo :: proc() {
	app.from = -1
	app.show_hint = false
	if game.undo(&app.g) {
		set_msg(app.g.start < 0 ? "REMOVE ANY ONE PYRAMID TO BEGIN" : fmt.tprintf("TAKEN BACK: %d LEFT", game.left(&app.g)), DIM)
	}
}

do_hint :: proc() {
	g := &app.g
	app.from = -1
	if g.start < 0 {set_msg("ANY START CAN END WITH ONE LEFT", DIM); return}
	if g.over {return}
	j, ok := game.hint(app.solver, g.board)
	if !ok {return}
	app.hint = j
	app.show_hint = true
	best := game.fewest(app.solver, g.board)
	set_msg(fmt.tprintf("TRY %d OVER %d INTO %d (BEST NOW: %d LEFT)", j.from + 1, j.over + 1, j.to + 1, best), GREEN)
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if app.screen == .Title {
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
		return
	}
	switch c {
	case '0' ..= '9':
		if app.ntyped < 3 {
			app.typed[app.ntyped] = u8(c)
			app.ntyped += 1
		}
	case gfx.KEY_BACKSPACE:
		if app.ntyped > 0 {app.ntyped -= 1}
	case gfx.KEY_ENTER:
		if app.ntyped > 0 {
			n, _ := strconv.parse_int(string(app.typed[:app.ntyped]))
			app.ntyped = 0
			enter(n)
		}
	case 'U', gfx.KEY_DELETE:
		do_undo()
	case 'H':
		do_hint()
	case gfx.KEY_ESCAPE:
		if app.from >= 0 {app.from = -1} else {app.screen = .Title}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_START:
		start()
	case id >= ID_PYR && id < ID_PYR + game.N:
		app.ntyped = 0
		enter(id - ID_PYR + 1)
	case id == ID_UNDO:
		do_undo()
	case id == ID_HINT:
		do_hint()
	case id == ID_RESTART:
		start()
	case id == ID_MENU:
		app.screen = .Title
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title:
		draw_title()
	case .Play:
		draw_play()
	}
}

pyramid :: proc(s: ^trs80.Screen, p: int, tint: u8) {
	ax, ay := APEX[p][0], APEX[p][1]
	trs80.set(s, ax, ay, tint)
	for r in 1 ..= 3 {
		for x in ax - r ..= ax + r {trs80.set(s, x, ay + r, tint)}
	}
}

// The prompt as the listing printed it at 164 and 173 (REMOVE, FROM, TO).
prompt :: proc() -> string {
	g := &app.g
	typed := string(app.typed[:app.ntyped])
	cursor := int(app.t * 2) % 2 == 0 ? "_" : " "
	if g.over {return ""}
	if g.start < 0 {return fmt.tprintf("REMOVE? %s%s", typed, cursor)}
	if app.from < 0 {return fmt.tprintf("FROM? %s%s", typed, cursor)}
	return fmt.tprintf("FROM? %d  TO? %s%s", app.from + 1, typed, cursor)
}

draw_play :: proc() {
	g := &app.g
	s := &app.scr
	trs80.cls(s)
	trs80.print_at(s, 25, "P Y R A M I D S")
	for p in 0 ..< game.N {
		if p in g.board {
			tint: u8 = 0
			if p == app.from {tint = 1}
			if app.show_hint && p == app.hint.from {tint = 2}
			pyramid(s, p, tint)
		} else if app.show_hint && p == app.hint.to {
			pyramid(s, p, 3)
		}
		trs80.print_at(s, LABEL[p], fmt.tprintf("%d", p + 1), false, p in g.board ? 0 : 3)
	}
	trs80.print_at(s, 164, prompt(), false, 1)
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
	// taps: a box round each pyramid and its number
	for p in 0 ..< game.N {
		ax, ay := APEX[p][0], APEX[p][1]
		gfx.zone((ax - 5) * 4, ay * 8 - 6, 44, 52, ID_PYR + p)
	}
	gfx.text(8, 30, fmt.tprintf("LEFT: %d", game.left(g)), TEXT)
	if g.start >= 0 {
		b := app.best[g.start]
		gfx.text(8, 44, b > 0 ? fmt.tprintf("BEST FROM %d: %d", g.start + 1, b) : fmt.tprintf("FIRST GAME FROM %d", g.start + 1), DIM)
	}
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e141a)
	gfx.text_c(W / 2, PANEL_Y + 8, app.msg, app.msg_col)
	by := PANEL_Y + 30
	gfx.button(8, by, "U UNDO", ID_UNDO, TEXT, BTN)
	gfx.button(96, by, "H HINT", ID_HINT, TEXT, BTN)
	gfx.button(184, by, "99 RESTART", ID_RESTART, TEXT, BTN)
	gfx.button(W - 56, by, "MENU", ID_MENU, DIM, BTN)
	if g.over {gfx.button(300, by, "AGAIN", ID_RESTART, INK, GOLD)}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "P Y R A M I D S", GOLD, 2)
	lines := [?]string {
		"IN THIS PYRAMID GAME, ALL 15 PYRAMIDS ARE ON AT",
		"THE BEGINNING OF THE GAME. TO START, REMOVE ANY",
		"ONE PYRAMID. THEN JUMP ONE PYRAMID OVER ANOTHER",
		"INTO AN EMPTY SPACE AND THE JUMPED PYRAMID WILL",
		"BE REMOVED. CONTINUE UNTIL YOU HAVE NO JUMPS LEFT.",
		"THE OBJECT IS TO LEAVE ONLY ONE PYRAMID ON THE BOARD.",
		"",
		"TYPE A NUMBER AND ENTER, OR TAP A PYRAMID.",
		"TYPE 99 TO RESTART, OR 999 TO QUIT. U UNDOES, H HINTS.",
	}
	for l, i in lines {gfx.text_c(W / 2, 60 + i * 14, l, i < 6 ? TEXT : DIM)}
	gfx.text_c(W / 2, 200, "BEST FROM EACH STARTING HOLE", GOLD)
	for p in 0 ..< game.N {
		r, c := game.row_col(p)
		x := W / 2 - r * 22 + c * 44
		y := 220 + r * 22
		b := app.best[p]
		gfx.text_c(x, y, b > 0 ? fmt.tprintf("%d", b) : "-", b == 1 ? GREEN : b > 0 ? TEXT : DIM)
	}
	gfx.button(W / 2 - 50, 340, "START (ENTER)", ID_START, INK, GOLD)
	gfx.text_c(W / 2, 380, "AFTER LEWIS E. GARRISON'S PYRAMIDS (SOFTSIDE, SEPTEMBER 1979).", DIM)
	gfx.text_c(W / 2, 394, "PYRAMIDS AND NUMBERS WHERE HIS LISTING PUT THEM.", DIM)
}
