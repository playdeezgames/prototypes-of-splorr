#+build js
package main

// Isolate's page: the listing's board, C and H drawn from its own CHR$ strings on the TRS-80
// screen; keys 1 to 9 or a tap to move, arrows and ENTER or a tap to destroy. Rules in ../game.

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
LEFT :: 4 // the board's first column

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

COLOURS := [6]u32{TEXT, GOLD, RED, GREEN, 0x9ab49e, BLUE}
T_GOLD :: 1
T_RED :: 2
T_GREEN :: 3
T_SQUARE :: 4
T_BLUE :: 5

State :: enum {
	Title,
	Move,
	Destroy,
	Thinking, // the computer, before it moves
	Biting, // the computer, between squares
	Over,
}

App :: struct {
	state:   State,
	opp:     game.Opponent,
	first:   bool, // the human goes first
	g:       game.Game,
	side:    int, // whose turn, with a friend
	cur:     game.Pos,
	scr:     trs80.Screen,
	wait:    f32,
	bites:   int,
	target:  game.Pos, // the sharp computer's square
	last:    game.Pos, // the square destroyed last
	flash:   f32,
	t:       f32,
	winner:  int,
	tally:   [game.Opponent][2]int, // won, lost
}

app: App

ID_OPP :: 1 // + opponent
ID_FIRST :: 10
ID_PLAY :: 11
ID_MENU :: 12
ID_SQUARE :: 100 // + row * 8 + column

main :: proc() {
	game.init(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.first = true
	buf: [16]u8
	for o in game.Opponent {
		for i in 0 ..< 2 {
			if v, ok := gfx.store_get(fmt.tprintf("tally%d-%d", int(o), i), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok {app.tally[o][i] = n}
			}
		}
	}
}

start :: proc() {
	game.new_board(&app.g)
	app.last = {-1, -1}
	app.cur = {3, 4} // X0 and Y0
	gfx.tone(440, 90, .Square, 0.04)
	if app.first {
		begin_human(game.HUMAN)
	} else if app.opp == .Friend {
		begin_human(game.COMPUTER)
	} else {
		begin_computer()
	}
}

begin_human :: proc(side: int) {
	app.side = side
	if !game.can_move(&app.g, side) {
		finish(1 - side)
		return
	}
	app.state = .Move
}

begin_computer :: proc() {
	app.side = game.COMPUTER
	if !game.can_move(&app.g, game.COMPUTER) {
		finish(game.HUMAN)
		return
	}
	app.state = .Thinking
	app.wait = 0.7
}

finish :: proc(winner: int) {
	app.state = .Over
	app.winner = winner
	app.flash = 0
	i := winner == game.HUMAN ? 0 : 1
	app.tally[app.opp][i] += 1
	gfx.store_set(fmt.tprintf("tally%d-%d", int(app.opp), i), fmt.tprintf("%d", app.tally[app.opp][i]))
	if winner == game.HUMAN || app.opp == .Friend {
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
	} else {
		gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
	}
}

crumble :: proc(p: game.Pos) {
	app.last = p
	app.flash = 0
	for i in 0 ..< 6 {gfx.tone(900 - f32(i) * 130, 35, .Square, 0.035, f32(i) * 32)}
}

choose :: proc(p: game.Pos) {
	#partial switch app.state {
	case .Move:
		if game.move(&app.g, app.side, p) {
			app.state = .Destroy
			gfx.tone(523, 60, .Square, 0.04)
		} else {
			gfx.tone(140, 80, .Square, 0.03)
		}
	case .Destroy:
		app.cur = p
		if game.destroy(&app.g, p) {
			crumble(p)
			if app.opp == .Friend {begin_human(1 - app.side)} else {begin_computer()}
		} else {
			gfx.tone(140, 80, .Square, 0.03)
		}
	}
}

computer_steps :: proc() {
	g := &app.g
	#partial switch app.state {
	case .Thinking:
		if app.opp == .Sharp {
			to, target := game.sharp_turn(g)
			game.move(g, game.COMPUTER, to)
			app.target = target
		} else {
			game.move(g, game.COMPUTER, game.listing_move(g))
		}
		gfx.tone(392, 60, .Square, 0.04)
		app.bites = game.bites(app.opp)
		app.state = .Biting
		app.wait = 0.55
	case .Biting:
		p := app.target
		ok := true
		if app.opp != .Sharp {p, ok = game.listing_target(g)}
		if ok {
			game.destroy(g, p)
			crumble(p)
		}
		app.bites -= 1
		app.wait = 0.45
		if app.bites <= 0 || !ok {begin_human(game.HUMAN)}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.flash += d
	if app.state == .Thinking || app.state == .Biting {
		app.wait -= d
		if app.wait <= 0 {computer_steps()}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	#partial switch app.state {
	case .Title:
		switch c {
		case '1' ..= '5':
			app.opp = game.Opponent(c - '1')
		case 'F':
			app.first = !app.first
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			if down == 1 {start()}
		}
	case .Move:
		if c >= '1' && c <= '9' && c != '5' && down == 1 {
			choose(app.g.at[app.side] + game.key_offset(c - '0'))
		}
	case .Destroy:
		switch c {
		case gfx.KEY_UP:
			app.cur[0] = max(0, app.cur[0] - 1)
		case gfx.KEY_DOWN:
			app.cur[0] = min(game.ROWS - 1, app.cur[0] + 1)
		case gfx.KEY_LEFT:
			app.cur[1] = max(0, app.cur[1] - 1)
		case gfx.KEY_RIGHT:
			app.cur[1] = min(game.COLS - 1, app.cur[1] + 1)
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			if down == 1 {choose(app.cur)}
		}
	case .Over:
		if down == 1 && (c == gfx.KEY_ENTER || c == gfx.KEY_SPACE) {start()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_SQUARE:
		choose({(id - ID_SQUARE) / game.COLS, (id - ID_SQUARE) % game.COLS})
	case id >= ID_OPP && id < ID_OPP + len(game.Opponent):
		app.opp = game.Opponent(id - ID_OPP)
	case id == ID_FIRST:
		app.first = !app.first
	case id == ID_PLAY:
		start()
	case id == ID_MENU:
		app.state = .Title
	}
}

// ---- drawing ----

// The listing's strings (lines 20 to 40): six characters, down a line and back, six more.
SQUARE := [2][6]u8{{191, 191, 191, 191, 191, 191}, {143, 143, 143, 143, 143, 143}}
C_PIECE := [2][6]u8{{191, 151, 163, 179, 191, 191}, {143, 143, 141, 140, 143, 143}}
H_PIECE := [2][6]u8{{191, 151, 139, 135, 171, 191}, {143, 141, 142, 141, 142, 143}}
CURSOR := [2][6]u8{{176, 176, 186, 181, 176, 176}, {32, 32, 138, 133, 32, 32}}

square_pos :: proc(p: game.Pos) -> int {
	return (p[0] * 2 + 1) * trs80.COLS + p[1] * 7 + LEFT
}

stamp :: proc(p: game.Pos, art: [2][6]u8, tint: u8) {
	a := art
	pos := square_pos(p)
	trs80.print_at(&app.scr, pos, string(a[0][:]), false, tint)
	trs80.print_at(&app.scr, pos + trs80.COLS, string(a[1][:]), false, tint)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	s := &app.scr
	g := &app.g
	trs80.cls(s)
	trs80.print_at(s, 21 + LEFT, "I S O L A T E")
	for r in 0 ..< game.ROWS {
		for c in 0 ..< game.COLS {
			p := game.Pos{r, c}
			gfx.zone((c * 7 + LEFT) * CW - 4, (r * 2 + 1) * CH, 7 * CW, 2 * CH, ID_SQUARE + r * game.COLS + c)
			switch g.t[r][c] {
			case .Free:
				stamp(p, SQUARE, T_SQUARE)
			case .Human:
				stamp(p, H_PIECE, T_GOLD)
			case .Computer:
				blink := app.state == .Thinking && int(app.t * 8) % 2 == 0
				stamp(p, blink ? SQUARE : C_PIECE, T_BLUE)
			case .Gone:
				if p == app.last && app.flash < 0.35 && int(app.flash * 20) % 2 == 0 {stamp(p, SQUARE, T_RED)}
			}
		}
	}
	msg := ""
	friend := app.opp == .Friend
	who := app.side == game.HUMAN ? "H" : "C"
	switch app.state {
	case .Move:
		// the listing prints each open way's number in its square
		for k in 1 ..= 9 {
			p := g.at[app.side] + game.key_offset(k)
			if k != 5 && game.is_free(g, p) {
				trs80.print_at(s, square_pos(p) + 2, string([]u8{' ', u8('0' + k), ' '}), false, T_GREEN)
			}
		}
		msg = friend ? fmt.tprintf("%s: TO WHICH SQUARE DO YOU WISH TO MOVE?", who) : "TO WHICH SQUARE DO YOU WISH TO MOVE?"
	case .Destroy:
		if int(app.t * 6) % 2 == 0 {stamp(app.cur, CURSOR, T_RED)}
		msg = friend ? fmt.tprintf("%s: NOW DESTROY ANY EMPTY SQUARE.", who) : "NOW DESTROY ANY EMPTY SQUARE."
	case .Thinking, .Biting:
		msg = "MY TURN..."
	case .Over:
		stamp(g.at[1 - app.winner], SQUARE, T_RED)
		stamp(g.at[1 - app.winner], app.winner == game.HUMAN ? C_PIECE : H_PIECE, int(app.t * 4) % 2 == 0 ? T_RED : T_SQUARE)
		msg = fmt.tprintf("%s IS THE WINNER!!!", app.winner == game.HUMAN ? "H" : "C")
	case .Title:
	}
	trs80.print_at(s, 14 * trs80.COLS + LEFT, msg, false, app.state == .Over ? T_GOLD : 0)
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)

	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
	y := PANEL_Y + 12
	#partial switch app.state {
	case .Move:
		gfx.text(32, y, "KEYS 1 TO 9 AS SHOWN, OR TAP A SQUARE.", DIM)
	case .Destroy:
		gfx.text(32, y, "ARROWS AND ENTER, OR TAP A SQUARE.", DIM)
	case .Over:
		gfx.button(32, y - 2, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	}
	n := app.tally[app.opp]
	gfx.text(32, y + 44, friend ? fmt.tprintf("H HAS WON %d, C HAS WON %d", n[0], n[1]) : fmt.tprintf("%s: YOU HAVE WON %d, LOST %d", opp_name(app.opp), n[0], n[1]), DIM)
	gfx.button(W - 80, y + 38, "MENU", ID_MENU, TEXT, BTN)
}

opp_name :: proc(o: game.Opponent) -> string {
	switch o {
	case .Easy:
		return "EASY"
	case .Medium:
		return "MEDIUM"
	case .Hard:
		return "HARD"
	case .Sharp:
		return "SHARP"
	case .Friend:
		return "A FRIEND"
	}
	return ""
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "ISOLATE", GOLD, 4)
	lines := [?]string {
		"THE OBJECT OF THE GAME IS TO ISOLATE YOUR OPPONENT, SO",
		"THAT THERE IS NOWHERE TO MOVE ON THEIR TURN.",
		"",
		"EACH TURN IS IN TWO PARTS. FIRST, MOVE YOUR PIECE (H) TO",
		"ANY ADJACENT SQUARE THAT HASN'T BEEN DESTROYED YET. THEN",
		"SELECT ANY EMPTY SQUARE ON THE BOARD, AND * DESTROY * IT!",
	}
	for l, i in lines {gfx.text(28, 76 + i * 14, l, TEXT)}
	gfx.text(28, 184, "OPPONENT", DIM)
	x := 28
	for o in game.Opponent {
		lit := app.opp == o
		x += gfx.button(x, 200, fmt.tprintf("%d %s", int(o) + 1, opp_name(o)), ID_OPP + int(o), lit ? INK : TEXT, lit ? GOLD : BTN) + 8
	}
	about := [game.Opponent]string {
		.Easy   = "THE TRS-80 DESTROYS ONE SQUARE BESIDE YOU EACH TURN.",
		.Medium = "THE TRS-80 DESTROYS TWO SQUARES A TURN. YOU: ONE.",
		.Hard   = "THE TRS-80 DESTROYS THREE SQUARES A TURN. YOU: ONE.",
		.Sharp  = "ONE SQUARE EACH, BUT THIS COMPUTER AIMS.",
		.Friend = "TWO PLAYERS, H AND C, TAKING TURNS HERE.",
	}
	gfx.text(28, 224, about[app.opp], DIM)
	gfx.text(28, 256, "FIRST MOVE", DIM)
	second := app.opp == .Friend ? "F: C GOES FIRST" : "F: COMPUTER GOES FIRST"
	gfx.button(28, 272, app.first ? "F: H GOES FIRST" : second, ID_FIRST, TEXT, BTN)
	gfx.button(W / 2 - 104, 326, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	n := app.tally[app.opp]
	if n[0] + n[1] > 0 {gfx.text_c(W / 2, 376, fmt.tprintf("WON %d, LOST %d", n[0], n[1]), DIM)}
	gfx.text_c(W / 2, 430, "AFTER \"ISOLATE\" BY JAMES GARON", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, NOVEMBER 1979).", DIM)
}
