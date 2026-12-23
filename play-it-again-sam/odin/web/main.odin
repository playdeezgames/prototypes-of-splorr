#+build js
package main

// Play It Again, Sam's page: four squares in the listing's diamond, Y at the top, G and H at the
// sides, B at the bottom, each with its note. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x08080e
PANEL :: 0x12121c
TEXT :: 0xe4e4f0
DIM :: 0x8080a0
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x20202e
INK :: 0x08080e

// Y, G, H, B
KEYS := [4]string{"Y", "G", "H", "B"}
COLS := [4]u32{0xf4c542, 0x5cc06a, 0x5a9cf0, 0xe8604a}
DULL := [4]u32{0x5a4a1c, 0x24482a, 0x223c5c, 0x56281f}
// Lines 200 to 250 count down for a note, so the larger the number the lower it is: 190, 255, 206, 228.
NOTES := [4]f32{523.3, 389.9, 482.7, 436.1}
PLACES := [4][2]int{{186, 40}, {36, 150}, {336, 150}, {186, 260}}
SW :: 140
SH :: 96

WAYS := [game.Way]string{.Sam = "SAM", .Backwards = "BACKWARDS", .Duel = "DUEL"}
ABOUT := [game.Way]string {
	.Sam       = "PLAY BACK THE TUNE. IT GROWS BY A NOTE EACH TIME.",
	.Backwards = "PLAY IT BACK FROM THE LAST NOTE TO THE FIRST.",
	.Duel      = "TWO PLAYERS: PLAY THE TUNE, THEN ADD A NOTE FOR THE OTHER.",
}

State :: enum {
	Title,
	Wait, // before the tune
	Tune,
	Yours,
	Wrong,
	Over,
}

App :: struct {
	state:  State,
	g:      game.Game,
	way:    game.Way,
	level:  int,
	clock:  f32,
	at:     int, // the note being played
	lit:    int, // -1 for none
	lit_t:  f32,
	best:   [2]int, // longest tune, Sam and Backwards
	record: bool,
	right:  int, // what it should have been
}

app: App

ID_WAY :: 1
ID_LEVEL :: 5
ID_PLAY :: 10
ID_MENU :: 11
ID_AGAIN :: 12
ID_SQUARE :: 20

main :: proc() {
	app.level = 1
	app.lit = -1
	buf: [16]u8
	for i in 0 ..< 2 {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[i] = n}
		}
	}
}

play :: proc() {
	game.start(&app.g, app.way, app.level, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.record = false
	app.lit = -1
	tune(app.way == .Duel)
}

// Off to hear the tune; a duel has nothing to hear.
tune :: proc(straight_in := false) {
	app.state = straight_in ? .Yours : .Wait
	app.clock = 0
	app.at = 0
}

light :: proc(k: int, secs: f32) {
	app.lit = k
	app.lit_t = secs
	gfx.tone(NOTES[k], secs * 900, .Square, 0.06)
}

// The tune goes a little quicker as it grows.
beat :: proc() -> f32 {return max(0.26, 0.55 - 0.012 * f32(app.g.n))}

press :: proc(k: int) {
	if app.state != .Yours {return}
	g := &app.g
	app.right = game.wanted(g)
	switch game.press(g, k) {
	case .Right, .Your_Note, .Added:
		light(k, 0.22)
	case .Round:
		light(k, 0.22)
		tune()
	case .Won:
		light(k, 0.22)
		app.state = .Over
		keep()
		for f, i in ([5]f32{523, 659, 784, 659, 1047}) {gfx.tone(f, 140, .Square, 0.05, 400 + f32(i) * 130)}
	case .Wrong:
		app.lit = -1
		app.state = .Wrong
		app.clock = 0
		keep()
		for i in 0 ..< 3 {gfx.tone(130, 120, .Saw, 0.08, f32(i) * 170); gfx.tone(104, 80, .Saw, 0.08, f32(i) * 170 + 90)}
	}
}

// The longest tune played back whole.
keep :: proc() {
	g := &app.g
	if g.way == .Duel {return}
	n := g.won ? g.n : g.n - 1
	i := int(g.way)
	app.record = n > app.best[i]
	if app.record {
		app.best[i] = n
		gfx.store_set(fmt.tprintf("best%d", i), fmt.tprintf("%d", n))
	}
}

hear :: proc() {
	if app.state != .Yours || app.g.way == .Duel || app.g.at > 0 {return}
	app.g.repeats += 1
	tune()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.lit_t -= d
	if app.lit_t <= 0 {app.lit = -1}
	app.clock += d
	#partial switch app.state {
	case .Wait:
		if app.clock > 0.8 {
			app.state = .Tune
			app.clock = 99
		}
	case .Tune:
		if app.clock >= beat() {
			if app.at == app.g.n {
				app.state = .Yours
			} else {
				light(app.g.tune[app.at], beat() * 0.75)
				app.at += 1
				app.clock = 0
			}
		}
	case .Wrong:
		if app.clock > 0.8 && app.right >= 0 && app.lit < 0 && app.clock < 1.2 {light(app.right, 0.7)}
		if app.clock > 2 {app.state = .Over}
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
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	if app.state == .Title {
		switch c {
		case '1' ..= '4':
			app.level = c - '0'
		case 'W':
			app.way = game.Way((int(app.way) + 1) % 3)
		case gfx.KEY_ENTER:
			play()
		}
		return
	}
	switch c {
	case 'Y', gfx.KEY_UP:
		press(0)
	case 'G', gfx.KEY_LEFT:
		press(1)
	case 'H', gfx.KEY_RIGHT:
		press(2)
	case 'B', gfx.KEY_DOWN:
		press(3)
	case 'R':
		hear()
	case gfx.KEY_ENTER:
		if app.state == .Over {play()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_SQUARE && id < ID_SQUARE + 4:
		press(id - ID_SQUARE)
	case id >= ID_WAY && id < ID_WAY + 3:
		app.way = game.Way(id - ID_WAY)
	case id >= ID_LEVEL && id < ID_LEVEL + 4:
		app.level = id - ID_LEVEL + 1
	case id == ID_PLAY:
		play()
	case id == ID_AGAIN:
		hear()
	case id == ID_MENU:
		app.state = .Title
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	g := &app.g
	mine := app.state == .Yours
	for p, i in PLACES {
		lit := app.lit == i
		gfx.rect(p[0], p[1], SW, SH, lit ? COLS[i] : DULL[i])
		gfx.frame(p[0], p[1], SW, SH, lit ? TEXT : mine ? COLS[i] : DIM)
		gfx.text_c(p[0] + SW / 2, p[1] + 32, KEYS[i], lit ? INK : COLS[i], 4)
		gfx.zone(p[0], p[1], SW, SH, ID_SQUARE + i)
	}
	cx, cy := W / 2, 176
	gfx.text(12, 12, WAYS[g.way], DIM)
	if g.way == .Duel {
		gfx.text_c(cx, cy, fmt.tprintf("PLAYER %d", g.player + 1), g.player == 0 ? GOLD : COLS[2], 2)
	} else {
		gfx.text_c(cx, cy, fmt.tprintf("%d", g.n), TEXT, 3)
		gfx.text_c(cx, cy + 30, fmt.tprintf("OF %d", g.goal), DIM)
	}
	gfx.rect(0, 376, W, H - 376, PANEL)
	#partial switch app.state {
	case .Wait, .Tune:
		gfx.text_c(cx, 396, "LISTEN...", GOLD, 2)
	case .Yours:
		s := "YOUR TURN"
		if g.way == .Backwards {s = "YOUR TURN, BACKWARDS"}
		if g.way == .Duel {s = g.at == g.n ? (g.n == 0 ? "PLAY THE FIRST NOTE" : "NOW ADD A NOTE") : "PLAY THE TUNE"}
		gfx.text_c(cx, 392, s, GREEN, 2)
	case .Wrong:
		gfx.text_c(cx, 396, "W R O N G", RED, 2)
	case .Over:
		draw_over()
		return
	}
	// a pip for each note played back
	shown := app.state == .Yours ? g.at : 0
	n := min(g.n, 64)
	w := n > 32 ? 7 : 12
	for i in 0 ..< n {gfx.rect(cx - n * w / 2 + i * w, 420, w - 3, 8, i < shown ? GREEN : BTN)}
	if app.state == .Yours && g.way != .Duel && g.at == 0 {gfx.button(16, 446, "R: HEAR IT AGAIN", ID_AGAIN, TEXT, BTN)}
	gfx.button(W - 56, 446, "MENU", ID_MENU, TEXT, BTN)
}

draw_over :: proc() {
	g := &app.g
	if g.way == .Duel {
		gfx.text(16, 388, g.won ? "SIXTY-FOUR NOTES: A DRAW!" : fmt.tprintf("PLAYER %d WINS", 2 - g.player), GREEN, 2)
		gfx.text(16, 412, fmt.tprintf("THE TUNE WAS %d NOTES LONG.", g.n), DIM)
	} else {
		done := g.won ? g.n : g.n - 1
		gfx.text(16, 388, g.won ? "* YOU WIN *" : fmt.tprintf("YOU PLAYED BACK %d", done), g.won ? GREEN : TEXT, 2)
		best := app.best[int(g.way)]
		gfx.text(16, 412, app.record ? "YOUR LONGEST YET!" : fmt.tprintf("YOUR LONGEST: %d", best), app.record ? GREEN : DIM)
		if g.repeats > 0 {gfx.text(230, 412, fmt.tprintf("HEARD AGAIN: %d", g.repeats), DIM)}
	}
	gfx.button(16, 436, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 446, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "PLAY IT AGAIN,", GOLD, 3)
	gfx.text_c(W / 2, 56, "SAM", GOLD, 5)
	for i in 0 ..< 4 {gfx.rect(W / 2 - 78 + i * 40, 108, 36, 14, COLS[i])}
	lines := [?]string {
		"THE COMPUTER PLAYS A NOTE, THEN TWO, THEN THREE. PLAY THEM",
		"BACK ON THE FOUR SQUARES. ONE WRONG NOTE AND IT IS OVER.",
		"",
		"KEYS Y, G, H AND B, OR THE ARROWS, OR TAP.",
	}
	for l, i in lines {gfx.text(12, 142 + i * 14, l, TEXT)}
	gfx.text(12, 214, "W: WAY TO PLAY", DIM)
	x := 12
	for w in game.Way {
		lit := app.way == w
		x += gfx.button(x, 230, WAYS[w], ID_WAY + int(w), lit ? INK : TEXT, lit ? GOLD : BTN) + 14
	}
	gfx.text(12, 252, ABOUT[app.way], DIM)
	if app.way != .Duel {
		gfx.text(12, 280, "HOW LONG A TUNE", DIM)
		x = 12
		for l in 1 ..= 4 {
			lit := app.level == l
			x += gfx.button(x, 296, fmt.tprintf("%d: %d NOTES", l, l * 8), ID_LEVEL + l - 1, lit ? INK : TEXT, lit ? GOLD : BTN) + 12
		}
		if b := app.best[int(app.way)]; b > 0 {gfx.text(12, 320, fmt.tprintf("YOUR LONGEST: %d", b), GREEN)}
	}
	gfx.button(W / 2 - 104, 350, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"PLAY IT AGAIN, SAM\" BY ALAN J. ZETT", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, FEBRUARY 1980).", DIM)
}
