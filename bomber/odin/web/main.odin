#+build js
package main

// Bomber's page: the 64 by 16 screen, the plane and bomb over the canyon, and one big button.
// Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
CW :: 8
CH :: 24
SKY_H :: 384

BG :: 0x060a08
PANEL :: 0x0e1612
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08
ROCK := [4]u32{0x7a5a40, 0x6a6458, 0x84504a, 0x5c6a4c}

NAMES := [4]string{"THE BIG SLOPE", "TWO PITS", "THE OVERHANG", "THE CHIMNEYS"}

State :: enum {
	Title,
	Fly,
	Settle,
	Banner,
	Over,
}

App :: struct {
	state:  State,
	g:      game.Game,
	canyon: int,
	clock:  f32,
	px:     f32, // the plane and bomb a turn ago, for drawing between
	pbx, pby: f32,
	flash:  [game.DEPTH][game.STACKS + 1]f32,
	burst:  f32,
	bang:   [2]f32,
	note:   string,
	note_t: f32,
	best:   [4]int,
	record: bool,
	t:      f32,
}

app: App

ID_CANYON :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_DROP :: 12

main :: proc() {
	buf: [16]u8
	for i in 0 ..< 4 {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", i + 1), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[i] = n}
		}
	}
	game.start(&app.g, 0, 1)
}

play :: proc() {
	game.start(&app.g, app.canyon, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.flash = {}
	app.state = .Fly
	app.clock = 0
	app.note = ""
	app.record = false
	hold()
	gfx.tone(440, 90, .Square, 0.04)
}

hold :: proc() {
	app.px = app.g.x
	app.pbx, app.pby = app.g.bx, app.g.by
}

drop :: proc() {
	if app.state != .Fly {return}
	if game.drop(&app.g) {
		app.pbx, app.pby = app.g.bx, app.g.by
		gfx.tone(900, 500, .Triangle, 0.05)
	}
}

say :: proc(s: string) {
	app.note = s
	app.note_t = 1.4
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.note_t -= d
	app.burst -= d
	for &row in app.flash {for &f in row {f = max(0, f - d)}}
	g := &app.g
	#partial switch app.state {
	case .Fly:
		app.clock += d * game.STEPS_A_SECOND
		for app.clock >= 1 && app.state == .Fly {
			app.clock -= 1
			hold()
			before := g.debris
			switch game.advance(g) {
			case .None:
			case .Block:
				for r in 0 ..< game.DEPTH {for k in 1 ..= game.STACKS {if before[r][k] && !g.debris[r][k] {app.flash[r][k] = 0.3}}}
				gfx.noise(90, 0.16)
				gfx.tone(200 + f32(g.run) * 40, 50, .Square, 0.04)
			case .Landed:
				app.bang = {g.bx, g.by}
				app.burst = 0.3
				gfx.noise(260, 0.2)
				say(g.run >= 6 ? "WHAT A RUN!!" : "")
				app.state = .Settle
				app.clock = 0
			case .Miss:
				say(g.bombs ? "A MISS!" : "NO BOMB: THAT IS A MISS!")
				if g.bombs {
					app.bang = {clamp(g.bx, 0, 127), min(g.by, 47)}
					app.burst = 0.3
				}
				gfx.tone(200, 160, .Square, 0.05); gfx.tone(140, 260, .Square, 0.05, 160)
				app.state = .Settle
				app.clock = 0
			}
		}
	case .Settle:
		app.clock += d
		if app.clock >= 0.05 {
			if game.settle(g) {
				app.clock = 0
				gfx.tone(90, 30, .Square, 0.03)
			} else if app.clock >= (g.run > 0 ? 0.25 : 0.7) {
				app.clock = 0
				if g.over {finish(); break}
				app.state = .Fly
				if game.after(g) {
					app.state = .Banner
					gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
				}
				hold()
			}
		}
	case .Banner:
		app.clock += d
		if app.clock > 2.5 {app.state = .Fly; app.clock = 0}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

finish :: proc() {
	app.state = .Over
	app.record = app.g.hits > app.best[app.canyon]
	if app.record {
		app.best[app.canyon] = app.g.hits
		gfx.store_set(fmt.tprintf("best%d", app.canyon + 1), fmt.tprintf("%d", app.g.hits))
	}
	gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
}

pick :: proc(c: int) {
	app.canyon = c
	game.start(&app.g, c, 1)
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	switch {
	case c == gfx.KEY_ESCAPE:
		app.state = .Title
		pick(app.canyon)
	case app.state == .Title && c >= '1' && c <= '4':
		pick(c - '1')
	case c == gfx.KEY_ENTER && (app.state == .Title || app.state == .Over):
		play()
	case c == gfx.KEY_SPACE:
		if app.state == .Title {play()} else {drop()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_CANYON && id < ID_CANYON + 4:
		pick(id - ID_CANYON)
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.state = .Title
		pick(app.canyon)
	case id == ID_DROP:
		drop()
	}
}

// ---- drawing ----

draw_canyon :: proc(y0: int) {
	g := &app.g
	col := ROCK[g.canyon]
	for r in game.TOP ..< game.ROWS {
		for c := 0; c < game.COLS; c += 1 {
			if !g.rock[r][c] {continue}
			n := 1
			for c + n < game.COLS && g.rock[r][c + n] {n += 1}
			w := c + n >= game.COLS - 1 ? W - c * CW : n * CW // the rock stops a column short of the edge
			gfx.rect(c * CW, y0 + r * CH, w, CH, col)
			c += n
		}
	}
	for r in 0 ..< game.DEPTH {
		for k in 1 ..= game.STACKS {
			x, y := (1 + 3 * k) * CW, y0 + (game.TOP + r) * CH
			if g.debris[r][k] {
				gfx.rect(x, y + 8, CW * 2 - 1, CH - 9, (r + k) % 2 == 0 ? 0xb8a878 : 0xa09068)
			} else if app.flash[r][k] > 0 {gfx.rect(x - 4, y + 4, CW * 2 + 8, CH - 6, app.flash[r][k] > 0.15 ? 0xffffff : GOLD)}
		}
	}
}

// The plane of lines 60 and 70, four characters long.
draw_plane :: proc(x, y: int, left: bool) {
	A := [2][4]u8{{141, 140, 174, 140}, {140, 157, 140, 142}}
	for code, i in A[left ? 1 : 0] {
		bits := code - 128
		for k in 0 ..< 6 {
			if bits & (1 << uint(k)) != 0 {gfx.rect(x + i * CW + (k % 2) * 4, y + (k / 2) * 8, 4, 8, BLUE)}
		}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	if app.state == .Title {
		draw_title()
		return
	}
	draw_canyon(0)
	f := app.state == .Fly ? min(1, app.clock) : 1
	if !(app.state == .Over || app.state == .Settle && app.burst < 0.1 || app.state == .Banner) {
		draw_plane(int((app.px + (g.x - app.px) * f) * CW), g.h * CH, g.left)
	}
	if g.falling {
		bx, by := app.pbx + (g.bx - app.pbx) * f, app.pby + (g.by - app.pby) * f
		gfx.rect(int(bx * 4) - 2, int(by * 8) - 2, 8, 12, 0xffffff)
	}
	if app.burst > 0 {
		s := int((0.35 - app.burst) * 160)
		gfx.rect(int(app.bang[0] * 4) - s / 2, int(app.bang[1] * 8) - s / 2, s, s, app.burst > 0.15 ? 0xffffff : RED)
	}
	gfx.text(8, 4, fmt.tprintf("HITS %d", g.hits), GOLD, 2)
	gfx.text(200, 4, "MISSES", TEXT, 2)
	for i in 0 ..< game.MISSES {
		if i < g.misses {gfx.text(304 + i * 20, 4, "X", RED, 2)} else {gfx.frame(305 + i * 20, 4, 14, 14, DIM)}
	}
	left := fmt.tprintf("%d LEFT", game.left_over(g))
	gfx.text(W - 8 - len(left) * 8, 8, left, DIM)

	gfx.rect(0, SKY_H, W, H - SKY_H, PANEL)
	if app.state == .Over {
		gfx.text(16, 394, fmt.tprintf("THREE MISSES. YOU HAD %d HITS.", g.hits), TEXT)
		s := app.record ? "YOUR MOST FROM THIS CANYON!" : fmt.tprintf("YOUR MOST FROM THIS CANYON: %d", app.best[app.canyon])
		gfx.text(16, 410, s, app.record ? GREEN : DIM)
		gfx.text(300, 394, fmt.tprintf("BEST RUN: %d", g.best_run), DIM)
		if g.cleared > 0 {gfx.text(300, 410, fmt.tprintf("CANYONS CLEARED: %d", g.cleared), GREEN)}
		gfx.button(16, 434, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
		gfx.button(W - 64, 440, "MENU", ID_MENU, TEXT, BTN)
		return
	}
	ready := app.state == .Fly && !g.bombs && !g.ended
	gfx.rect(120, 394, 272, 76, ready ? GOLD : BTN)
	gfx.frame(120, 394, 272, 76, DIM)
	gfx.text_c(W / 2, 410, "DROP", ready ? INK : DIM, 4)
	gfx.text_c(W / 2, 452, "SPACE, OR TAP THE CANYON", ready ? INK : DIM)
	gfx.zone(120, 394, 272, 76, ID_DROP)
	gfx.zone(0, 24, W, SKY_H - 24, ID_DROP)
	gfx.text(12, 400, fmt.tprintf("CANYON %d", g.canyon + 1), TEXT)
	gfx.text(12, 416, g.run > 0 ? fmt.tprintf("RUN: %d", g.run) : "", GREEN)
	gfx.button(W - 64, 440, "MENU", ID_MENU, TEXT, BTN)
	if app.note_t > 0 && len(app.note) > 0 {gfx.text_c(W / 2, 34, app.note, g.run > 0 ? GREEN : RED, 2)}
	if app.state == .Banner {
		gfx.rect(56, 130, 400, 90, INK)
		gfx.frame(56, 130, 400, 90, GOLD)
		gfx.text_c(W / 2, 146, "CANYON CLEARED!", GREEN, 2)
		gfx.text_c(W / 2, 176, "A MISS IS FORGIVEN, AND THE PLANES GET FASTER.", TEXT)
		gfx.text_c(W / 2, 194, fmt.tprintf("NEXT: %s", NAMES[g.canyon]), GOLD)
	}
}

draw_title :: proc() {
	draw_canyon(0)
	gfx.rect(0, 0, W, 222, BG)
	gfx.text_c(W / 2, 16, "BOMBER", GOLD, 4)
	lines := [?]string {
		"CLEAR THE CANYON OF ITS DEBRIS BY DROPPING BOMBS FROM A PLANE.",
		"ONE BOMB A RUN: IT BORES DOWN UNTIL IT RUNS OUT OF PUSH, AND",
		"WHATEVER WAS ON TOP FALLS IN.",
		"",
		"HITTING NOTHING IS A MISS, AND SO IS A RUN WITHOUT A BOMB.",
		"THREE MISSES AND IT IS OVER.",
	}
	for l, i in lines {gfx.text(8, 62 + i * 14, l, TEXT)}
	x := 8
	for i in 0 ..< 4 {
		lit := app.canyon == i
		w := gfx.button(x, 158, fmt.tprintf("CANYON %d", i + 1), ID_CANYON + i, lit ? INK : TEXT, lit ? GOLD : BTN)
		if app.best[i] > 0 {gfx.text(x + 2, 178, fmt.tprintf("BEST %d", app.best[i]), GREEN)}
		x += w + 14
	}
	gfx.text(8, 200, NAMES[app.canyon], GOLD)
	gfx.rect(0, SKY_H, W, H - SKY_H, PANEL)
	gfx.button(W / 2 - 104, 396, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 440, "AFTER \"BOMBER\" BY CHRIS FREUND", DIM)
	gfx.text_c(W / 2, 454, "(SOFTSIDE, JANUARY 1980).", DIM)
}
