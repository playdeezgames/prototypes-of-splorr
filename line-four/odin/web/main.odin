#+build js
package main

// Line-Four's page: the listing's board of nine columns with its crosses and noughts, men that fall
// from the top, and the running score. Rules and computer players in ../game.

import "base:runtime"
import "core:fmt"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BX :: 49
BY :: 64
CW :: 46
CH :: 46

BG :: 0x07080e
BOARD :: 0x24304e
HOLE :: 0x0a0d18
PANEL :: 0x10131e
TEXT :: 0xe4e8f4
DIM :: 0x8088a4
GOLD :: 0xf4c542
BLUE :: 0x6ab4f0
GREEN :: 0x8ad06a
BTN :: 0x1c2238
INK :: 0x07080e

LEVELS := [game.Level]string{.Learner = "LEARNER", .Club = "CLUB PLAYER", .Master = "MASTER"}
COLOUR := [2]u32{GOLD, BLUE}

State :: enum {
	Title,
	Play,
}

App :: struct {
	state:  State,
	g:      game.Game,
	level:  game.Level,
	friend: bool,
	cursor: int,
	fall:   f32, // rows the last man still has to fall
	speed:  f32,
	wait:   f32,
	full:   f32, // showing that a column is full
	t:      f32,
}

app: App

ID_LEVEL :: 1
ID_FRIEND :: 5
ID_PLAY :: 10
ID_MENU :: 11
ID_CLEAR :: 12
ID_COL :: 20

main :: proc() {app.level = .Club; app.cursor = 4}

play :: proc() {
	game.start_match(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.state = .Play
	app.fall, app.wait = 0, 0
	gfx.tone(440, 90, .Square, 0.04)
}

yours :: proc() -> bool {return !app.g.over && app.fall == 0 && (app.friend || app.g.turn == 0)}

name :: proc(side: int) -> string {
	if app.friend {return side == 0 ? "X" : "O"}
	return side == 0 ? "YOU" : LEVELS[app.level]
}

drop :: proc(c: int) {
	if !game.drop(&app.g, c) {
		app.full = 1.5
		gfx.tone(130, 160, .Square, 0.05)
		return
	}
	app.full = 0
	app.fall = f32(game.ROWS - app.g.last % 7)
	app.speed = 4
	app.wait = 0.35
}

again :: proc() {
	if !app.g.over || app.fall > 0 {return}
	game.next_game(&app.g)
	app.wait = 0.6
}

choose :: proc(c: int) {
	if app.state != .Play || !yours() {return}
	app.cursor = c
	drop(c)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.full = max(app.full - d, 0)
	g := &app.g
	if app.state == .Play {
		if app.fall > 0 {
			app.speed += 60 * d
			app.fall = max(app.fall - app.speed * d, 0)
			if app.fall == 0 {
				gfx.tone(160, 60, .Triangle, 0.12)
				gfx.noise(40, 0.06)
				if g.over {
					happy := g.won == 0 || app.friend && g.won == 1
					switch {
					case g.won < 0:
						gfx.tone(330, 300, .Triangle, 0.08, 150)
					case happy:
						for f, i in ([4]f32{523, 659, 784, 1047}) {gfx.tone(f, 130, .Square, 0.04, 150 + f32(i) * 120)}
					case:
						for f, i in ([3]f32{330, 294, 220}) {gfx.tone(f, 200, .Square, 0.04, 150 + f32(i) * 190)}
					}
				}
			}
		} else if !g.over && !app.friend && g.turn == 1 {
			app.wait -= d
			if app.wait <= 0 {drop(game.think(g, app.level))}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if down == 0 {return}
	if app.state == .Play && !app.g.over {
		if c == gfx.KEY_LEFT {app.cursor = (app.cursor + game.COLS - 1) % game.COLS}
		if c == gfx.KEY_RIGHT {app.cursor = (app.cursor + 1) % game.COLS}
	}
	if down != 1 {return}
	switch {
	case c == gfx.KEY_ESCAPE:
		app.state = .Title
	case app.state == .Title:
		switch c {
		case '1' ..= '3':
			app.level = game.Level(c - '1')
			app.friend = false
		case 'P':
			app.friend = !app.friend
		case gfx.KEY_ENTER:
			play()
		}
	case app.g.over:
		if c == gfx.KEY_ENTER {again()}
		if c == 'C' {clear_score()}
	case c >= '1' && c <= '9':
		choose(c - '1')
	case c == gfx.KEY_ENTER, c == gfx.KEY_DOWN, c == gfx.KEY_SPACE:
		choose(app.cursor)
	}
}

// The listing's CLEAR key.
clear_score :: proc() {
	if app.g.over && app.fall == 0 {play()}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	id := gfx.hit(x, y)
	if kind == 1 && id >= ID_COL && id < ID_COL + game.COLS {app.cursor = id - ID_COL}
	if kind != 0 {return}
	switch {
	case id >= ID_LEVEL && id < ID_LEVEL + 3:
		app.level = game.Level(id - ID_LEVEL)
		app.friend = false
	case id == ID_FRIEND:
		app.friend = !app.friend
	case id == ID_PLAY:
		if app.state == .Title {play()} else {again()}
	case id == ID_MENU:
		app.state = .Title
	case id == ID_CLEAR:
		clear_score()
	case id >= ID_COL && id < ID_COL + game.COLS:
		choose(id - ID_COL)
	}
}

// ---- drawing ----

// A round of rows, w across.
disc :: proc(cx, cy, r: int, col: u32) {
	for dy := -r; dy < r; dy += 2 {
		k := 0
		for (k + 1) * (k + 1) + (dy + 1) * (dy + 1) <= r * r {k += 1}
		gfx.rect(cx - k, cy + dy, 2 * k, 2, col)
	}
}

// Line 60's cross and line 70's nought, on a round man.
draw_man :: proc(cx, cy, side: int, bright := true) {
	col := COLOUR[side]
	disc(cx, cy, 18, bright ? col : side == 0 ? 0x5c4c20 : 0x2c4a64)
	if side == 0 {
		for k in -4 ..= 4 {
			gfx.rect(cx + k * 2 - 2, cy + k * 2 - 2, 4, 4, INK)
			gfx.rect(cx - k * 2 - 2, cy + k * 2 - 2, 4, 4, INK)
		}
	} else {
		disc(cx, cy, 11, INK)
		disc(cx, cy, 7, bright ? col : 0x2c4a64)
	}
}

centre :: proc(c, r: int) -> (x, y: int) {return BX + c * CW + CW / 2, BY + (game.ROWS - 1 - r) * CH + CH / 2}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	g := &app.g
	turn := yours()
	for c in 0 ..< game.COLS {
		x, _ := centre(c, 0)
		lit := turn && c == app.cursor
		gfx.text_c(x, 44, fmt.tprintf("%d", c + 1), lit ? COLOUR[g.turn] : DIM)
		if lit {draw_man(x, 20, g.turn)}
		gfx.zone(BX + c * CW, 0, CW, BY + game.ROWS * CH, ID_COL + c)
	}
	gfx.rect(BX - 6, BY - 4, game.COLS * CW + 12, game.ROWS * CH + 10, BOARD)
	for c in 0 ..< game.COLS {
		for r in 0 ..< game.ROWS {
			x, y := centre(c, r)
			disc(x, y, 20, HOLE)
		}
	}
	done := g.over && app.fall == 0 && g.won >= 0
	for c in 0 ..< game.COLS {
		for r in 0 ..< game.ROWS {
			b := game.bit(c, r)
			side := g.men[0] & b != 0 ? 0 : g.men[1] & b != 0 ? 1 : -1
			if side < 0 {continue}
			x, y := centre(c, r)
			if c * 7 + r == g.last {y -= int(app.fall * CH)}
			if y < 4 {continue}
			in_line := g.line & b != 0
			draw_man(x, y, side, !done || in_line && int(app.t * 4) % 3 != 0)
			if c * 7 + r == g.last && !done && app.fall == 0 {gfx.frame(x - 21, y - 21, 42, 42, TEXT)}
		}
	}
	gfx.rect(0, 354, W, H - 354, PANEL)
	for side in 0 ..< 2 {
		x := side == 0 ? 12 : W - 12 - max(len(name(1)) * 8, 48)
		gfx.text(x, 366, name(side), COLOUR[side])
		gfx.text(x, 382, fmt.tprintf("%d", g.score[side]), TEXT, 3)
	}
	if done || g.over && app.fall == 0 {
		s := g.won < 0 ? "A TIE" : app.friend ? fmt.tprintf("%s WINS!", name(g.won)) : g.won == 0 ? "YOU WIN!" : fmt.tprintf("%s WINS", name(1))
		gfx.text_c(W / 2, 366, s, g.won < 0 ? TEXT : COLOUR[g.won], 2)
		gfx.button(W / 2 - 100, 396, "NEXT (ENTER)", ID_PLAY, INK, GOLD, 2)
		gfx.button(12, 454, "C: CLEAR THE SCORE", ID_CLEAR, TEXT, BTN)
	} else {
		s := app.full > 0 ? "THAT COLUMN IS FULL" : turn ? app.friend ? fmt.tprintf("%s, WHAT IS YOUR MOVE?", name(g.turn)) : "WHAT IS YOUR MOVE?" : app.fall > 0 ? "" : "THINKING..."
		gfx.text_c(W / 2, 400, s, app.full > 0 ? 0xf0683a : COLOUR[g.turn])
		if turn {gfx.text_c(W / 2, 430, "TAP A COLUMN, OR 1 TO 9, OR ARROWS AND ENTER", DIM)}
	}
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "LINE-FOUR", GOLD, 4)
	for i in 0 ..< 4 {draw_man(W / 2 - 72 + i * 48, 92, i % 2)}
	lines := [?]string {
		"DROP YOUR MEN INTO NINE COLUMNS. THE FIRST TO GET FOUR IN A",
		"ROW WINS: UP, ACROSS OR ASLANT. WATCH FOR TWO WAYS TO WIN AT",
		"ONCE, YOURS AND THEIRS. WHO GOES FIRST CHANGES EVERY GAME.",
	}
	for l, i in lines {gfx.text(12, 136 + i * 16, l, TEXT)}
	gfx.text(12, 208, "AGAINST THE COMPUTER", DIM)
	x := 12
	for l in game.Level {
		lit := !app.friend && app.level == l
		x += gfx.button(x, 224, fmt.tprintf("%d %s", int(l) + 1, LEVELS[l]), ID_LEVEL + int(l), lit ? INK : TEXT, lit ? GOLD : BTN) + 14
	}
	gfx.text(12, 258, "OR AS PRINTED", DIM)
	gfx.button(12, 274, "P: TWO PLAYERS", ID_FRIEND, app.friend ? INK : TEXT, app.friend ? GOLD : BTN)
	gfx.button(W / 2 - 104, 330, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"LINE-FOUR\" BY ROBERT SPEAKS", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, MARCH 1980).", DIM)
}
