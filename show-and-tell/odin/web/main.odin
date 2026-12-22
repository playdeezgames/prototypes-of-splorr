#+build js
package main

// Show and Tell's page: the listing's nine numbered lines on the TRS-80 screen, shown, hidden and
// asked about. Keys 1 to 9 or a tap. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 480
CW :: 8
CH :: 24
PANEL_Y :: trs80.ROWS * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

COLOURS := [6]u32{TEXT, GOLD, RED, GREEN, DIM, BLUE}
T_GOLD :: 1
T_RED :: 2
T_GREEN :: 3
T_DIM :: 4
T_BLUE :: 5

App :: struct {
	title:  bool,
	set:    game.Set,
	opp:    game.Opponent,
	look:   int, // 0 short, 1 the listing's, 2 long
	g:      game.Game,
	wait:   f32,
	t:      f32,
	scr:    trs80.Screen,
	tally:  [game.Opponent][2]int,
}

app: App

LOOKS := [3]f32{2.5, 4, 7}
LOOK_NAMES := [3]string{"SHORT", "AS PRINTED", "LONG"}
OPP_NAMES := [game.Opponent]string{.Friend = "A FRIEND", .Scatterbrain = "SCATTERBRAIN", .Steady = "STEADY", .Elephant = "ELEPHANT"}

ID_SET :: 1
ID_OPP :: 10
ID_LOOK :: 20
ID_PLAY :: 30
ID_MENU :: 31
ID_SQUARE :: 40

main :: proc() {
	app.title = true
	app.look = 1
	app.opp = .Steady
	buf: [16]u8
	for o in game.Opponent {
		for i in 0 ..< 2 {
			if v, ok := gfx.store_get(fmt.tprintf("tally%d-%d", int(o), i), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok {app.tally[o][i] = n}
			}
		}
	}
}

name :: proc(p: int) -> string {
	if app.g.opp == .Friend {return p == 0 ? "PLAYER 1" : "PLAYER 2"}
	return p == 0 ? "YOU" : OPP_NAMES[app.g.opp]
}

computers_turn :: proc() -> bool {return app.g.opp != .Friend && app.g.player == 1}

show_board :: proc() {
	app.wait = LOOKS[app.look]
	gfx.tone(660, 120, .Square, 0.04)
}

start :: proc() {
	app.title = false
	game.start(&app.g, app.set, app.opp, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	show_board()
}

pick :: proc(square: int) {
	g := &app.g
	if !game.pick(g, square) {return}
	app.wait = 1.9
	if g.right {
		gfx.tone(784, 90, .Square, 0.04); gfx.tone(1046, 160, .Square, 0.04, 90)
	} else {
		gfx.tone(196, 220, .Square, 0.04)
	}
}

next :: proc() {
	g := &app.g
	#partial switch g.phase {
	case .Telling:
		game.carry_on(g)
		app.wait = 1.3
		if g.phase == .Over {
			w := game.winner(g)
			app.tally[g.opp][w] += 1
			gfx.store_set(fmt.tprintf("tally%d-%d", int(g.opp), w), fmt.tprintf("%d", app.tally[g.opp][w]))
			gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
		}
	case .Between:
		game.new_round(g)
		show_board()
	case .Over:
		start()
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if !app.title {
		app.wait -= d
		g := &app.g
		if app.wait <= 0 {
			#partial switch g.phase {
			case .Showing:
				game.hide(g)
				app.wait = 1.3
				gfx.tone(330, 80, .Square, 0.04)
			case .Asking:
				if computers_turn() {pick(game.computer_pick(g))}
			case .Telling:
				next()
			}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.title = true; return}
	if app.title {
		switch c {
		case '1' ..= '5':
			app.set = game.Set(c - '1')
		case 'O':
			app.opp = game.Opponent((int(app.opp) + 1) % len(game.Opponent))
		case 'L':
			app.look = (app.look + 1) % 3
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		}
		return
	}
	if app.g.phase == .Asking && !computers_turn() && c >= '1' && c <= '9' {pick(c - '1')}
	if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {next()}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_SQUARE:
		if app.g.phase == .Asking && !computers_turn() {pick(id - ID_SQUARE)}
	case id == ID_MENU:
		app.title = true
	case id == ID_PLAY:
		if app.title {start()} else {next()}
	case id >= ID_LOOK:
		app.look = id - ID_LOOK
	case id >= ID_OPP:
		app.opp = game.Opponent(id - ID_OPP)
	case id >= ID_SET:
		app.set = game.Set(id - ID_SET)
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.title {
		draw_title()
		return
	}
	s := &app.scr
	g := &app.g
	trs80.cls(s)
	line :: proc(row, col: int, str: string, tint: u8 = 0) {trs80.print_at(&app.scr, row * 64 + col, str, false, tint)}
	if g.phase == .Between || g.phase == .Over {
		over := g.phase == .Over
		line(4, 5, over ? "GAME OVER!  =======" : "END OF FIRST GAME")
		if over {line(6, 5, fmt.tprintf("%s!", g.opp != .Friend && game.winner(g) == 0 ? "YOU WIN" : fmt.tprintf("%s WINS", name(game.winner(g)))), T_GOLD)}
		if !over {line(6, 5, "NOTE: EACH ANSWER IS WORTH 2 POINTS IN ROUND TWO", T_GOLD)}
		if over {
			n := app.tally[g.opp]
			line(12, 5, fmt.tprintf("%s %s WON %d, %s HAS WON %d", name(0), g.opp == .Friend ? "HAS" : "HAVE", n[0], name(1), n[1]), T_DIM)
		}
	} else {
		for x in 0 ..< 128 {trs80.set(s, x, 2, T_DIM); trs80.set(s, x, 30, T_DIM)}
		for y in 2 ..= 30 {trs80.set(s, 0, y, T_DIM); trs80.set(s, 9, y, T_DIM); trs80.set(s, 127, y, T_DIM)}
		for i in 0 ..< game.SQUARES {
			line(i + 1, 2, fmt.tprintf("%d", i + 1), g.phase == .Asking ? T_GOLD : 0)
			gfx.zone(0, (i + 1) * CH, W, CH, ID_SQUARE + i)
			if g.phase == .Showing {line(i + 1, 7, game.answer(g, i))}
			if g.phase == .Telling && g.picked == i {line(i + 1, 7, game.answer(g, i), g.right ? T_GREEN : T_RED)}
		}
		switch g.phase {
		case .Showing:
			line(12, 4, "TRY TO MEMORIZE WHERE EACH ANSWER IS", T_GOLD)
		case .Asking, .Telling:
			line(12, 4, fmt.tprintf("%s, %s?", name(g.player), game.question(g)), g.player == 0 ? T_GOLD : T_BLUE)
			if g.phase == .Telling {
				line(13, 4, g.right ? fmt.tprintf("RIGHT! %d POINT%s, AND ANOTHER GO.", g.round, g.round == 1 ? "" : "S") : fmt.tprintf("%s? NO!", game.answer(g, g.picked)), g.right ? T_GREEN : T_RED)
			}
		case .Between, .Over:
		}
	}
	line(15, 4, fmt.tprintf("%s: %d", name(0), g.score[0]), T_GOLD)
	line(15, 34, fmt.tprintf("%s: %d", name(1), g.score[1]), T_BLUE)
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)

	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
	y := PANEL_Y + 14
	#partial switch g.phase {
	case .Showing:
		gfx.rect(32, y + 10, int(f32(W - 64) * max(0, app.wait) / LOOKS[app.look]), 8, GOLD)
	case .Asking:
		gfx.text(32, y + 4, computers_turn() ? fmt.tprintf("%s IS THINKING...", name(1)) : "PRESS THE ANSWER'S NUMBER, OR TAP ITS LINE.", DIM)
	case .Between:
		gfx.button(32, y, "ROUND TWO (ENTER)", ID_PLAY, INK, GOLD, 2)
	case .Over:
		gfx.button(32, y, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	}
	gfx.text(32, y + 48, fmt.tprintf("%s, ROUND %d", game.SET_NAMES[g.set], g.round), DIM)
	gfx.button(W - 80, y + 42, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "SHOW AND TELL", GOLD, 3)
	lines := [?]string {
		"NINE ANSWERS ARE SHOWN FOR A FEW SECONDS, THEN HIDDEN.",
		"REMEMBER WHERE THEY WERE! ANSWER EACH QUESTION WITH ITS",
		"NUMBER. RIGHT SCORES A POINT AND KEEPS YOUR TURN; WRONG",
		"SHOWS YOU WHAT WAS THERE, AND PASSES IT ON.",
	}
	for l, i in lines {gfx.text(32, 68 + i * 14, l, TEXT)}
	gfx.text(32, 142, "QUESTIONS", DIM)
	x := 32
	y := 158
	for q in game.Set {
		lit := app.set == q
		label := fmt.tprintf("%d %s", int(q) + 1, game.SET_NAMES[q])
		if x + len(label) * 8 + 8 > W - 24 {x = 32; y += 22}
		x += gfx.button(x, y, label, ID_SET + int(q), lit ? INK : TEXT, lit ? GOLD : BTN) + 8
	}
	gfx.text(32, 212, "O: OPPONENT", DIM)
	x = 32
	for o in game.Opponent {
		lit := app.opp == o
		x += gfx.button(x, 228, OPP_NAMES[o], ID_OPP + int(o), lit ? INK : TEXT, lit ? GOLD : BTN) + 8
	}
	n := app.tally[app.opp]
	if app.opp != .Friend && n[0] + n[1] > 0 {gfx.text(32, 248, fmt.tprintf("YOU HAVE WON %d AND LOST %d.", n[0], n[1]), DIM)}
	gfx.text(32, 270, "L: LOOK", DIM)
	x = 32
	for i in 0 ..< 3 {
		lit := app.look == i
		x += gfx.button(x, 286, LOOK_NAMES[i], ID_LOOK + i, lit ? INK : TEXT, lit ? GOLD : BTN) + 8
	}
	gfx.button(W / 2 - 104, 330, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 416, "AFTER \"CHRISTMAS SHOW AND TELL\" BY RANDY HAWKINS,", DIM)
	gfx.text_c(W / 2, 430, "MODIFIED BY FREIDA DAY (SOFTSIDE, DECEMBER 1979).", DIM)
	gfx.text_c(W / 2, 444, "THE QUESTIONS ARE NEW.", DIM)
}
