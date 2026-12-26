#+build js
package main

// Ring Road's page: the five rings above, three big buttons below for thumbs. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SQ :: 22
FX :: 3
FY :: 32
SHOW :: 1.6 // how long a crash or a cleared rack stays on the screen, in seconds

BG :: 0x0a0c12
ROAD :: 0x1a1e2a
WALL :: 0x4a78b8
TEXT :: 0xe8ecff
DIM :: 0x8890a8
GOLD :: 0xffc840
RED :: 0xff5040
GREEN :: 0x50e088
BTN :: 0x242c42
INK :: 0x0a0c12

SPEEDS := [3]string{"STEADY", "BRISK", "FLAT OUT"}
RATE := [3]f32{5.5, 7.5, 10} // places a second

App :: struct {
	playing: bool,
	paused:  bool,
	g:       game.Game,
	speed:   int,
	best:    [3]int,
	record:  bool,
	clock:   f32, // of a tick, 0 to 1
	shown:   f32, // since a crash or a cleared rack
	held:    [game.Dir]bool,
	key:     game.Dir, // the last one pressed
	fresh:   bool, // and not used yet
	tap:     int, // rings out or in, from the buttons, not used yet
	near:    bool, // in a gap on the last tick
	space:   bool,
	quick:   bool, // the FAST button
	pop:     [6]Pop,
	t:       f32,
}

Pop :: struct {
	x, y, t: f32,
}

app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_PAUSE :: 3
ID_IN :: 4
ID_OUT :: 5
ID_FAST :: 6
ID_SPEED :: 10

main :: proc() {
	buf: [16]u8
	app.speed = 1
	if v, ok := gfx.store_get("speed", buf[:]); ok && len(v) == 1 {app.speed = clamp(int(v[0]) - '0', 0, 2)}
	for &b, i in app.best {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {b = n}
		}
	}
}

play :: proc() {
	gfx.store_set("speed", fmt.tprintf("%d", app.speed))
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.paused, app.record = true, false, false
	app.clock, app.shown, app.tap = -3, 0, 0
	app.fresh, app.quick, app.space = false, false, false
	app.held = {}
	gfx.tone(262, 90, .Square, 0.04)
	gfx.tone(392, 140, .Square, 0.04, 100)
}

wanted :: proc() -> int {
	c := app.g.you
	if app.tap != 0 {return app.tap}
	if app.fresh {
		if z := game.outward(c, app.key); z != 0 {return z}
	}
	for on, d in app.held {
		if z := game.outward(c, d); on && z != 0 {return z}
	}
	return 0
}

one_tick :: proc() {
	g := &app.g
	gap := game.in_gap(g.you)
	if app.near && !gap && g.half % 2 == 0 {app.fresh, app.tap = false, 0} // what was asked for was for the last gap
	app.near = gap
	g.turn = wanted()
	g.fast = app.space || app.quick
	game.tick(g)
	if g.turned {
		app.fresh, app.tap = false, 0
		gfx.tone(520, 40, .Triangle, 0.06)
	}
	switch {
	case g.crashed:
		app.shown = 0
		gfx.noise(600, 0.14)
		gfx.tone(98, 500, .Saw, 0.06)
		if game.over(g) && g.score > app.best[app.speed] {
			app.best[app.speed], app.record = g.score, true
			gfx.store_set(fmt.tprintf("best%d", app.speed), fmt.tprintf("%d", g.score))
		}
	case g.cleared:
		app.shown = 0
		for f, i in ([5]f32{392, 494, 587, 784, 988}) {gfx.tone(f, 120, .Square, 0.05, f32(i) * 110)}
	case g.got == 5:
		gfx.tone(880, 60, .Square, 0.05)
		gfx.tone(1175, 80, .Square, 0.05, 60)
		for i := len(app.pop) - 1; i > 0; i -= 1 {app.pop[i] = app.pop[i - 1]}
		app.pop[0] = {f32(FX + g.you.x * SQ), f32(FY + g.you.y * SQ), 0.7}
	case g.got == 1:
		gfx.tone(g.score % 2 == 0 ? 440 : 494, 24, .Square, 0.03)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	for &p in app.pop {p.t -= d}
	if app.playing && !app.paused {
		if g.crashed || g.cleared {
			app.shown += d
			if app.shown > SHOW && !game.over(g) {
				game.go_on(g)
				app.clock = -3
				app.fresh, app.tap, app.near = false, 0, false
			}
		} else {
			// a rack faster every time, and a moment's stillness first
			app.clock += d * RATE[app.speed] * 2 * (1 + 0.08 * f32(g.rack - 1)) * (app.clock < 0 ? 0.25 : 1)
			for app.clock >= 1 && !g.crashed && !g.cleared {
				app.clock -= 1
				one_tick()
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
	defer free_all(context.temp_allocator)
	c := int(code)
	if down == 2 {return}
	if !app.playing {
		if down == 0 {return}
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		case 'S':
			app.speed = (app.speed + 1) % 3
		}
		return
	}
	way := -1
	switch c {
	case gfx.KEY_RIGHT, 'D':
		way = 0
	case gfx.KEY_DOWN, 'S':
		way = 1
	case gfx.KEY_LEFT, 'A':
		way = 2
	case gfx.KEY_UP, 'W':
		way = 3
	}
	if way >= 0 {
		app.held[game.Dir(way)] = down == 1
		if down == 1 {app.key, app.fresh = game.Dir(way), true}
		return
	}
	if c == gfx.KEY_SPACE {
		app.space = down == 1
		return
	}
	if down == 0 {return}
	switch c {
	case 'P':
		app.paused = !app.paused
	case gfx.KEY_ENTER:
		if app.paused {app.paused = false} else if game.over(&app.g) && app.shown > 0.6 {play()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch id {
	case ID_PLAY:
		play()
	case ID_MENU:
		app.playing = false
	case ID_PAUSE:
		app.paused = !app.paused
	case ID_IN, ID_OUT:
		z := id == ID_IN ? -1 : 1
		app.tap = app.tap == -z ? 0 : z
		gfx.tone(300, 20, .Triangle, 0.05)
	case ID_FAST:
		app.quick = !app.quick
	case ID_SPEED ..< ID_SPEED + 3:
		app.speed = id - ID_SPEED
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.playing {draw_play()} else {draw_title()}
}

car :: proc(x, y: f32, d: game.Dir, col: u32) {
	// a body along the road, wheels at its corners, a window at the front
	fx, fy := f32(game.DX[d]), f32(game.DY[d])
	box :: proc(x, y, fx, fy, along, across, l, w: f32, col: u32) {
		cx, cy := x + fx * along - fy * across, y + fy * along + fx * across
		a, b := fx != 0 ? l : w, fx != 0 ? w : l
		gfx.rectf(cx - a / 2, cy - b / 2, a, b, col)
	}
	for s in ([4][2]f32{{-5, -6}, {-5, 6}, {5, -6}, {5, 6}}) {box(x, y, fx, fy, s.x, s.y, 5, 3, 0xb0b8c8)}
	box(x, y, fx, fy, 0, 0, 18, 9, col)
	box(x, y, fx, fy, 2, 0, 4, 7, INK)
	box(x, y, fx, fy, 9, 0, 2, 7, 0xffffe0)
}

at :: proc(c: game.Car, f: f32) -> (x, y: f32) {
	x = f32(FX + SQ / 2) + (f32(c.fx) + f32(c.x - c.fx) * f) * SQ
	y = f32(FY + SQ / 2) + (f32(c.fy) + f32(c.y - c.fy) * f) * SQ
	return
}

field :: proc() {
	gfx.rect(FX - 3, FY - 3, game.W * SQ + 6, game.H * SQ + 6, WALL)
	gfx.rect(FX, FY, game.W * SQ, game.H * SQ, ROAD)
	w, h := game.W * SQ, game.H * SQ
	gx, gw := (game.CX - 1) * SQ, 3 * SQ
	gy, gh := (game.CY - 1) * SQ, 3 * SQ
	for i in 1 ..< 5 {
		o := i * SQ - 1
		for s in ([2]int{o, h - o - 2}) {
			gfx.rect(FX + o, FY + s, gx - o, 2, WALL)
			gfx.rect(FX + gx + gw, FY + s, gx - o, 2, WALL)
		}
		for s in ([2]int{o, w - o - 2}) {
			gfx.rect(FX + s, FY + o, 2, gy - o, WALL)
			gfx.rect(FX + s, FY + gy + gh, 2, gy - o, WALL)
		}
	}
	// the island in the middle
	gfx.rect(FX + 5 * SQ - 1, FY + 5 * SQ - 1, w - 10 * SQ + 2, h - 10 * SQ + 2, WALL)
	gfx.rect(FX + 5 * SQ + 2, FY + 5 * SQ + 2, w - 10 * SQ - 4, h - 10 * SQ - 4, BG)
}

draw_play :: proc() {
	g := &app.g
	field()
	for row, y in g.mines {for m, x in row {
		px, py := FX + x * SQ + SQ / 2, FY + y * SQ + SQ / 2
		switch m {
		case 1:
			gfx.rect(px - 2, py - 2, 4, 4, GOLD)
		case 2:
			gfx.rect(px - 5, py - 3, 10, 6, GREEN)
			gfx.rect(px - 3, py - 5, 6, 10, GREEN)
			if int(app.t * 4) % 2 == 0 {gfx.rect(px - 2, py - 2, 4, 4, 0xffffff)}
		}
	}}
	mid := FX + game.W * SQ / 2
	gfx.text_c(mid, FY + 5 * SQ + 9, fmt.tprintf("RACK %d", g.rack), DIM)
	gfx.text_c(mid, FY + 5 * SQ + 22, fmt.tprintf("%d", g.score), TEXT, 3)
	gfx.text_c(mid, FY + 5 * SQ + 51, fmt.tprintf("%d MINES LEFT", g.left), DIM)

	// between ticks: they take two for a place, and so do you unless you are fast
	f := clamp(app.clock, 0, 1)
	if g.crashed || g.cleared {f = 1}
	odd := g.half % 2 == 1
	theirs := g.half == 0 ? 1 : odd ? f / 2 : 0.5 + f / 2
	yours := g.half == 0 ? 1 : g.fast ? f : theirs
	if g.crashed {theirs, yours = 1, 1}
	for i in 0 ..< g.n_them {
		x, y := at(g.them[i], theirs)
		car(x, y, g.them[i].dir, RED)
	}
	x, y := at(g.you, yours)
	if g.fast && !g.crashed {
		for i in 1 ..= 3 {
			gfx.rectf(x - f32(game.DX[g.you.dir] * (8 + i * 5)) - 2, y - f32(game.DY[g.you.dir] * (8 + i * 5)) - 2, 4, 4, i % 2 == 0 ? GOLD : 0x906020)
		}
	}
	car(x, y, g.you.dir, 0x58b8ff)
	for p in app.pop {if p.t > 0 {gfx.text(int(p.x), int(p.y) - int((0.7 - p.t) * 20), "+5", GREEN)}}
	if g.crashed {
		for i in 0 ..< 22 {
			r := min(app.shown * 60, 46) * (0.4 + f32(i * 37 % 11) / 14)
			s := 7 - app.shown * 4
			if s <= 0 {break}
			gfx.rectf(x + r * SPARK[i % 8].x - s / 2, y + r * SPARK[i % 8].y - s / 2, s, s, i % 2 == 0 ? GOLD : RED)
		}
	}

	for i in 0 ..< g.cars {car(f32(20 + i * 26), 14, .Right, 0x58b8ff)}
	best := fmt.tprintf("BEST %d", max(app.best[app.speed], g.score))
	gfx.text(W - 8 - gfx.text_width(best), 10, best, DIM)
	gfx.text_c(W / 2, 10, SPEEDS[app.speed], DIM)

	switch {
	case app.paused:
		panel("PAUSED", GOLD, "P OR ENTER TO GO ON")
	case game.over(g) && app.shown > 0.6:
		panel("OUT OF CARS", RED, app.record ? fmt.tprintf("%d POINTS, YOUR BEST", g.score) : fmt.tprintf("%d POINTS. YOUR BEST: %d", g.score, app.best[app.speed]))
	case g.cleared:
		panel("RACK CLEARED", GREEN, g.rack == 2 ? "THE NEXT HAS TWO CARS IN IT" : "THE NEXT IS FASTER")
	}

	if game.over(g) && app.shown > 0.6 {
		gfx.button(W / 2 - 108, 366, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		big(8, "IN", ID_IN, app.tap == -1)
		big(178, "FAST", ID_FAST, app.quick || app.space)
		big(348, "OUT", ID_OUT, app.tap == 1)
	}
	gfx.text_c(W / 2, 440, "ARROWS CHANGE RINGS AT A GAP. HOLD SPACE FOR DOUBLE SPEED.", DIM)
	gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)
	gfx.button(8, 460, app.paused ? "GO ON (P)" : "PAUSE (P)", ID_PAUSE, TEXT, BTN)
}

SPARK := [8][2]f32{{1, 0}, {0.7, 0.7}, {0, 1}, {-0.7, 0.7}, {-1, 0}, {-0.7, -0.7}, {0, -1}, {0.7, -0.7}}

big :: proc(x: int, label: string, id: int, on: bool) {
	gfx.rect(x, 336, 156, 84, on ? GOLD : BTN)
	gfx.text_c(x + 78, 366, label, on ? INK : TEXT, 3)
	gfx.zone(x - 6, 328, 168, 100, id)
}

panel :: proc(head: string, col: u32, small: string) {
	y := FY + game.H * SQ / 2
	gfx.rect(W / 2 - 150, y - 34, 300, 68, INK)
	gfx.frame(W / 2 - 150, y - 34, 300, 68, col)
	gfx.text_c(W / 2, y - 20, head, col, 2)
	gfx.text_c(W / 2, y + 12, small, TEXT)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "RING ROAD", GOLD, 4)
	// a piece of the outer ring, with the two about to meet
	gfx.rect(40, 70, 432, 2, WALL)
	gfx.rect(40, 98, 432, 2, WALL)
	gfx.rect(40, 72, 432, 26, ROAD)
	m := int(app.t * 40) % 130
	for i in 0 ..< 17 {
		x := 58 + i * 25
		if x > 60 + m && x < 452 - m {gfx.rect(x, 83, 4, 4, GOLD)}
	}
	car(f32(56 + m), 85, .Right, 0x58b8ff)
	car(f32(456 - m), 85, .Left, RED)
	lines := [?]string {
		"FIVE RINGS OF ROAD, TWO HUNDRED MINES TO PICK UP, AND ANOTHER",
		"CAR COMING ROUND THE OTHER WAY THAT WANTS TO MEET YOU.",
		"",
		"YOU CHANGE RINGS AT THE GAP IN THE MIDDLE OF EACH SIDE: PRESS",
		"AN ARROW TOWARD THE RING YOU WANT BEFORE YOU GET THERE, OR",
		"HOLD IT TO CROSS TWO RINGS. THE OTHER CAR CROSSES ONLY ONE.",
		"",
		"HOLD SPACE FOR DOUBLE SPEED. A MINE IS A POINT, THE GREEN",
		"ONES IT DROPS ARE FIVE. FROM THE THIRD RACK THERE ARE TWO CARS",
		"AFTER YOU. YOU HAVE THREE CARS TO LOSE.",
	}
	for l, i in lines {gfx.text(10, 118 + i * 15, l, TEXT)}
	gfx.text(60, 294, "SPEED", DIM)
	x := 130
	for l, i in SPEEDS {x += gfx.button(x, 290, l, ID_SPEED + i, app.speed == i ? INK : TEXT, app.speed == i ? GOLD : BTN) + 8}
	gfx.text(x + 6, 294, "(S)", DIM)
	gfx.button(W / 2 - 100, 326, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if b := app.best[app.speed]; b > 0 {gfx.text_c(W / 2, 376, fmt.tprintf("BEST AT THIS SPEED: %d", b), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"COLLISION\" BY MARK PELCZARSKI", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, NOVEMBER 1980).", DIM)
}
