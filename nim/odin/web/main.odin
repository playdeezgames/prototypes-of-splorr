#+build js
package main

// Nim's page: big numbers over piles of coins, the listing's arrow-key turn, taps. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 384
H :: 240

BG :: 0x0a0a10
PANEL :: 0xeceae0
INK :: 0x0a0a10
GOLD :: 0xf4c542
GOLD_DARK :: 0xa8801e
TEXT :: 0xeceae0
DIM :: 0x8a8a96
GREEN :: 0x8ad06a
RED :: 0xe8703a
BTN :: 0x22222e

Screen :: enum {
	Title,
	Playing,
}

App :: struct {
	screen:  Screen,
	g:       game.Game,
	// setup
	kind:    game.Kind,
	piles:   int,
	misere:  bool,
	first:   int,
	// the turn in hand (lines 55 to 84): the pile chosen, what it held, whether it was touched
	sel:     int,
	orig:    int,
	touched: bool,
	// the machine's move, shown a coin at a time (line 720)
	cpu_pile, cpu_left: int,
	wait:    f32,
	t:       f32,
	msg:     string,
	record:  [game.Kind][2][2]int, // [kind][misere] wins, losses
}

app: App

ID_KIND :: 1 // + kind
ID_PILES :: 10
ID_RULE :: 11
ID_FIRST :: 12
ID_PLAY :: 13
ID_PILE :: 20 // + pile
ID_TAKE :: 30
ID_BACK :: 31
ID_DONE :: 32
ID_MENU :: 33
ID_AGAIN :: 34

main :: proc() {
	app.kind = .Babbage
	app.piles = 3
	buf: [32]u8
	for k in game.Kind {
		for m in 0 ..< 2 {
			for r in 0 ..< 2 {
				if v, ok := gfx.store_get(fmt.tprintf("rec%d_%d_%d", int(k), m, r), buf[:]); ok {
					if n, nok := strconv.parse_int(v); nok && n >= 0 {app.record[k][m][r] = n}
				}
			}
		}
	}
}

// The message outlives the frame, so it is kept off the temp allocator.
set_msg :: proc(s: string) {
	delete(app.msg)
	app.msg = strings.clone(s)
}

who :: proc(side: int) -> string {
	if app.g.kind == .Two_Players {return side == 0 ? "LEFT" : "RIGHT"}
	return side == 0 ? "YOU" : (app.g.kind == .Babbage ? "BABBAGE" : "PILFER")
}

start :: proc() {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	first := app.kind == .Two_Players ? -1 : app.first
	game.init(&app.g, app.kind, app.piles, app.misere, first, seed)
	app.screen = .Playing
	begin_turn()
}

begin_turn :: proc() {
	g := &app.g
	app.touched = false
	app.sel = 0
	for app.sel < g.n - 1 && g.piles[app.sel] == 0 {app.sel += 1}
	app.orig = g.piles[app.sel]
	app.cpu_pile = -1
	if game.is_computer_turn(g) {
		app.wait = 0.9
		set_msg(fmt.tprintf("%s'S TURN:", who(1)))
	} else if g.kind == .Two_Players {
		set_msg(fmt.tprintf("YOUR TURN %s", who(g.turn)))
	} else {
		set_msg("YOUR TURN")
	}
}

// Lines 61 and 66: moving to another pile puts back what was taken from this one.
choose :: proc(i: int) {
	g := &app.g
	if i < 0 || i >= g.n || i == app.sel {return}
	if app.touched {g.piles[app.sel] = app.orig; app.touched = false}
	app.sel = i
	app.orig = g.piles[i]
	gfx.tone(660, 30, .Triangle, 0.04)
}

take_one :: proc() {
	g := &app.g
	if g.piles[app.sel] == 0 {return}
	g.piles[app.sel] -= 1
	app.touched = g.piles[app.sel] != app.orig
	gfx.tone(1200, 30, .Triangle, 0.05)
}

put_back :: proc() {
	g := &app.g
	if !app.touched {return}
	g.piles[app.sel] += 1
	app.touched = g.piles[app.sel] != app.orig
	gfx.tone(700, 30, .Triangle, 0.04)
}

done :: proc() {
	g := &app.g
	if !app.touched {
		set_msg("TAKE AT LEAST ONE COIN FIRST")
		gfx.tone(140, 120, .Square, 0.04)
		return
	}
	n := app.orig - g.piles[app.sel]
	g.piles[app.sel] = app.orig
	game.take(g, app.sel, n)
	after_move()
}

after_move :: proc() {
	g := &app.g
	if g.over {
		finish()
		return
	}
	begin_turn()
}

finish :: proc() {
	g := &app.g
	app.cpu_pile = -1
	if g.kind == .Two_Players {
		set_msg(fmt.tprintf("%s WINS!", who(g.winner)))
	} else if g.winner == 0 {
		set_msg(fmt.tprintf("YOU BEAT %s!", who(1)))
	} else {
		set_msg(fmt.tprintf("%s WINS", who(1)))
	}
	if g.kind != .Two_Players {
		m := g.misere ? 1 : 0
		r := g.winner == 0 ? 0 : 1
		app.record[g.kind][m][r] += 1
		gfx.store_set(fmt.tprintf("rec%d_%d_%d", int(g.kind), m, r), fmt.tprintf("%d", app.record[g.kind][m][r]))
	}
	good := g.kind == .Two_Players || g.winner == 0
	if good {
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
	} else {
		gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.screen == .Playing && game.is_computer_turn(g) {
		app.wait -= d
		if app.wait <= 0 {
			if app.cpu_pile < 0 {
				p, c := game.computer_move(g)
				app.cpu_pile = p
				app.cpu_left = c
				app.sel = p
				app.orig = g.piles[p]
				app.wait = 0.5
			} else if app.cpu_left > 0 {
				g.piles[app.cpu_pile] -= 1
				app.cpu_left -= 1
				gfx.tone(1200, 30, .Triangle, 0.05)
				app.wait = 0.16
			} else {
				took := app.orig - g.piles[app.cpu_pile]
				g.piles[app.cpu_pile] = app.orig
				pile := app.cpu_pile
				game.take(g, pile, took)
				after_move()
				if !g.over {set_msg(fmt.tprintf("%s TOOK %d FROM PILE %d. YOUR TURN", who(1), took, pile + 1))}
			}
		}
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
	if down == 0 {return}
	c := int(code)
	if app.screen == .Title {
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
		if c == '1' {app.kind = .Pilfer}
		if c == '2' {app.kind = .Babbage}
		if c == '3' {app.kind = .Two_Players}
		return
	}
	if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
	if app.g.over {
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
		return
	}
	if !human_turn() {return}
	switch c {
	case gfx.KEY_LEFT:
		choose(app.sel - 1)
	case gfx.KEY_RIGHT:
		choose(app.sel + 1)
	case gfx.KEY_DOWN, '-':
		take_one()
	case gfx.KEY_UP, '+', '=':
		put_back()
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		done()
	case '1' ..= '5':
		choose(c - '1')
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if app.screen == .Title {
		switch {
		case id >= ID_KIND && id < ID_KIND + len(game.Kind):
			app.kind = game.Kind(id - ID_KIND)
		case id == ID_PILES:
			app.piles = app.piles == game.MAX_PILES ? 3 : app.piles + 1
		case id == ID_RULE:
			app.misere = !app.misere
		case id == ID_FIRST:
			app.first = 1 - app.first
		case id == ID_PLAY:
			start()
		}
		return
	}
	switch {
	case id == ID_MENU:
		app.screen = .Title
	case id == ID_AGAIN:
		start()
	case !human_turn():
	case id >= ID_PILE && id < ID_PILE + game.MAX_PILES:
		i := id - ID_PILE
		if i == app.sel {take_one()} else {choose(i)}
	case id == ID_TAKE:
		take_one()
	case id == ID_BACK:
		put_back()
	case id == ID_DONE:
		done()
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
		draw_game()
	}
}

checker :: proc(y0, h: int) {
	for y := y0; y < y0 + h; y += 4 {
		for x := (y / 4) % 2 * 4; x < W; x += 8 {gfx.rect(x, y, 4, 4, 0x24242e)}
	}
}

draw_title :: proc() {
	checker(0, 44)
	gfx.text_c(W / 2, 14, "- N I M -", PANEL, 2)
	gfx.text_c(W / 2, 54, "TAKE COINS FROM ONE PILE A TURN, AS MANY", TEXT)
	gfx.text_c(W / 2, 66, "AS YOU LIKE. THE LAST COIN WINS.", TEXT)
	kinds := [game.Kind]string {
		.Pilfer      = "1 PILFER",
		.Babbage     = "2 BABBAGE",
		.Two_Players = "3 A FRIEND",
	}
	order := [3]game.Kind{.Pilfer, .Babbage, .Two_Players}
	gfx.text(20, 88, "AGAINST", DIM)
	x := 86
	for k in order {
		lit := app.kind == k
		gfx.button(x, 84, kinds[k], ID_KIND + int(k), lit ? INK : TEXT, lit ? GOLD : BTN)
		x += gfx.text_width(kinds[k]) + 18
	}
	gfx.text(20, 112, "PILES", DIM)
	gfx.button(86, 108, fmt.tprintf("%d", app.piles), ID_PILES, TEXT, BTN)
	gfx.text(20, 136, "RULE", DIM)
	gfx.button(86, 132, app.misere ? "LAST COIN LOSES (MISERE)" : "LAST COIN WINS", ID_RULE, TEXT, BTN)
	if app.kind != .Two_Players {
		gfx.text(20, 160, "FIRST", DIM)
		gfx.button(86, 156, app.first == 0 ? "YOU" : "THE MACHINE", ID_FIRST, TEXT, BTN)
		m := app.misere ? 1 : 0
		r := app.record[app.kind][m]
		gfx.text(200, 160, fmt.tprintf("YOU %d - %d", r[0], r[1]), DIM)
	} else {
		gfx.text(20, 160, "FIRST: TAKEN AT RANDOM", DIM)
	}
	gfx.button(W / 2 - 40, 180, "PLAY (ENTER)", ID_PLAY, INK, GOLD)
	gfx.text_c(W / 2, 206, "AFTER \"NIM\" BY JAMES GARON (SOFTSIDE, JUNE 1979).", DIM)
	gfx.text_c(W / 2, 218, "BABBAGE PLAYS HIS LISTING'S BINARY STRATEGY;", DIM)
	gfx.text_c(W / 2, 228, "PILFER, HIS APPRENTICE, ONLY SEES IT HALF THE TIME.", DIM)
}

// A 3 by 5 block digit, as the listing builds its numbers from graphics characters.
FONT := [10][5]string {
	{"###", "#.#", "#.#", "#.#", "###"},
	{".#.", "##.", ".#.", ".#.", "###"},
	{"###", "..#", "###", "#..", "###"},
	{"###", "..#", ".##", "..#", "###"},
	{"#.#", "#.#", "###", "..#", "..#"},
	{"###", "#..", "###", "..#", "###"},
	{"###", "#..", "###", "#.#", "###"},
	{"###", "..#", ".#.", ".#.", ".#."},
	{"###", "#.#", "###", "#.#", "###"},
	{"###", "#.#", "###", "..#", "###"},
}

big_number :: proc(cx, y, n: int, col: u32) {
	s := fmt.tprintf("%d", n)
	cell := 5
	w := len(s) * 4 * cell - cell
	x := cx - w / 2
	for i in 0 ..< len(s) {
		dgt := int(s[i] - '0')
		for r in 0 ..< 5 {
			for c in 0 ..< 3 {
				if FONT[dgt][r][c] == '#' {gfx.rect(x + c * cell, y + r * cell, cell, cell, col)}
			}
		}
		x += 4 * cell
	}
}

draw_game :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 6, g.misere ? "- N I M -  LAST COIN LOSES" : "- N I M -", DIM)
	col := u32(TEXT)
	if g.over {col = g.kind == .Two_Players || g.winner == 0 ? GREEN : RED}
	gfx.text_c(W / 2, 20, app.msg, col)
	slot := W / g.n
	bw := min(slot - 10, 64)
	for i in 0 ..< g.n {
		cx := slot * i + slot / 2
		bx := cx - bw / 2
		active := !g.over && i == app.sel
		// the pile being diminished is white on black (line 1003)
		if active {
			gfx.rect(bx, 38, bw, 40, INK)
			gfx.frame(bx, 38, bw, 40, PANEL)
			big_number(cx, 46, g.piles[i], PANEL)
		} else {
			gfx.rect(bx, 38, bw, 40, PANEL)
			big_number(cx, 46, g.piles[i], INK)
		}
		gfx.zone(bx, 38, bw, 140, ID_PILE + i)
		// the coins, in columns of five
		taken := active ? app.orig - g.piles[i] : 0
		for k in 0 ..< g.piles[i] + taken {
			ccol := k / 5
			crow := k % 5
			px := cx - 22 + ccol * 16
			py := 166 - crow * 16
			if k >= g.piles[i] {
				// taken this turn, shown as outlines until the turn is done
				gfx.frame(px, py, 12, 12, GOLD_DARK)
			} else {
				gfx.rect(px, py, 12, 12, GOLD)
				gfx.rect(px + 2, py + 2, 8, 8, 0xd8a830)
				gfx.rect(px + 3, py + 3, 3, 3, 0xffe890)
			}
		}
		gfx.text_c(cx, 184, fmt.tprintf("%d", i + 1), DIM)
	}
	y := 202
	if g.over {
		gfx.button(W / 2 - 70, y, "AGAIN (ENTER)", ID_AGAIN, INK, GOLD)
		gfx.button(W / 2 + 40, y, "MENU", ID_MENU, TEXT, BTN)
	} else if human_turn() {
		gfx.text(8, y + 4, "< > PILE", DIM)
		gfx.button(96, y, "v TAKE 1", ID_TAKE, TEXT, BTN)
		gfx.button(174, y, "^ PUT BACK", ID_BACK, TEXT, BTN)
		gfx.button(268, y, "DONE (SPACE)", ID_DONE, INK, GOLD)
		gfx.text_c(W / 2, 226, "TAP A PILE TO CHOOSE IT, TAP AGAIN TO TAKE", DIM)
	} else {
		gfx.button(W / 2 - 20, y, "MENU", ID_MENU, TEXT, BTN)
	}
}
