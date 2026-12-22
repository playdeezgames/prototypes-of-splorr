#+build js
package main

// Moving Maze's page: the 64 by 16 screen with a pad of arrows under it. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 480
MAZE_H :: 384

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

LEVELS := [3]string{"BEGINNER", "ADVANCED", "SUPER-EXPERT"}

State :: enum {
	Title,
	Play,
	Oops,
	Over,
}

App :: struct {
	state:  State,
	m:      game.Maze,
	level:  int,
	screen: trs80.Screen,
	held:   [game.Dir]bool,
	last:   game.Dir, // the arrow pressed most recently wins
	pad:    game.Dir,
	clock:  f32,
	time:   f32,
	going:  bool, // the clock waits for the first move
	oops:   f32,
	best:   [3]f32,
	record: bool,
	t:      f32,
}

app: App

ID_LEVEL :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_DIR :: 20

main :: proc() {
	app.level = 1
	buf: [16]u8
	for i in 0 ..< 3 {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", i + 1), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[i] = f32(n) / 10}
		}
	}
	new_maze()
}

new_maze :: proc() {game.start(&app.m, app.level, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))}

play :: proc() {
	new_maze()
	app.state = .Play
	app.time = 0
	app.clock = 0
	app.going = false
	app.held = {}
	app.pad = .None
	gfx.tone(440, 90, .Square, 0.04)
}

want :: proc() -> game.Dir {
	if app.pad != .None {return app.pad}
	if app.held[app.last] {return app.last}
	for d in game.Dir {if app.held[d] {return d}}
	return .None
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	#partial switch app.state {
	case .Title:
		app.clock += d
		for app.clock >= 0.4 {app.clock -= 0.4; game.slide(&app.m)}
	case .Oops:
		app.time += d
		app.oops -= d
		if app.oops <= 0 {
			game.begin_band(&app.m)
			app.state = .Play
			app.clock = 0
		}
	case .Play:
		if want() != .None {app.going = true}
		if app.going {app.time += d}
		app.clock += d
		for app.clock >= game.STEP_SECONDS && app.state == .Play {
			app.clock -= game.STEP_SECONDS
			switch game.advance(&app.m, want()) {
			case .None:
			case .Bump:
				app.state = .Oops
				app.oops = 0.9
				app.pad = .None
				gfx.noise(200, 0.15); gfx.tone(150, 250, .Square, 0.05)
			case .Band:
				gfx.tone(660, 80, .Square, 0.04); gfx.tone(880, 120, .Square, 0.04, 90)
			case .Out:
				app.state = .Over
				app.record = app.best[app.level - 1] == 0 || app.time < app.best[app.level - 1]
				if app.record {
					app.best[app.level - 1] = app.time
					gfx.store_set(fmt.tprintf("best%d", app.level), fmt.tprintf("%d", int(app.time * 10 + 0.5)))
				}
				gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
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
	c := int(code)
	dir := game.Dir.None
	switch c {
	case gfx.KEY_UP, 'W':
		dir = .Up
	case gfx.KEY_DOWN, 'S':
		dir = .Down
	case gfx.KEY_LEFT, 'A':
		dir = .Left
	case gfx.KEY_RIGHT, 'D':
		dir = .Right
	}
	if dir != .None {
		app.held[dir] = down != 0
		if down == 1 {app.last = dir}
		return
	}
	if down != 1 {return}
	switch {
	case c == gfx.KEY_ESCAPE:
		app.state = .Title
	case c >= '1' && c <= '3' && app.state == .Title:
		app.level = c - '0'
		new_maze()
	case c == gfx.KEY_ENTER && (app.state == .Title || app.state == .Over):
		play()
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.pad = .None; return}
	id := gfx.hit(x, y)
	on_pad := id > ID_DIR && id <= ID_DIR + 4
	if kind == 1 { // sliding from one arrow to another
		if app.pad != .None && on_pad {app.pad = game.Dir(id - ID_DIR)}
		return
	}
	switch {
	case on_pad:
		app.pad = game.Dir(id - ID_DIR)
	case id >= ID_LEVEL && id < ID_LEVEL + 3:
		app.level = id - ID_LEVEL + 1
		new_maze()
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.state = .Title
	}
}

// ---- drawing ----

draw_maze :: proc(y0: int, bands := game.BANDS) {
	s := &app.screen
	trs80.cls(s)
	for b in 0 ..< bands {
		for r in 0 ..< 4 {
			row := game.screen_row(b, r)
			for c in 0 ..< game.COLS {
				s.c[row][c] = app.m.rows[b][r][c]
				s.tint[row][c] = u8(b)
			}
		}
	}
	trs80.draw(s, 0, y0, 8, 24, {BLUE, GREEN, GOLD}, BG)
}

pad :: proc(x, y, w, h: int, s: string, d: game.Dir) {
	on := app.pad == d || app.pad == .None && want() == d && app.state == .Play
	gfx.rect(x, y, w, h, on ? GREEN : BTN)
	gfx.frame(x, y, w, h, DIM)
	gfx.text_c(x + w / 2, y + h / 2 - 8, s, on ? INK : TEXT, 2)
	gfx.zone(x, y, w, h, ID_DIR + int(d))
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	draw_maze(0)
	m := &app.m
	blink := int(app.t * 8) % 4 != 0
	if app.state == .Oops || blink {
		col: u32 = app.state == .Oops ? RED : 0xffffff
		gfx.rect(m.x * 4, m.y * 8, 4, 8, col)
		if app.state == .Oops {gfx.frame(m.x * 4 - 10, m.y * 8 - 8, 24, 24, RED)}
	}
	gfx.rect(0, MAZE_H, W, H - MAZE_H, PANEL)
	gfx.text(12, 394, fmt.tprintf("%.1f", app.time), GOLD, 2)
	gfx.text(12, 416, "SECONDS", DIM)
	gfx.text(110, 394, fmt.tprintf("%d", m.oopses), m.oopses > 0 ? RED : TEXT, 2)
	gfx.text(110, 416, m.oopses == 1 ? "OOPS" : "OOPSES", DIM)
	gfx.text(12, 436, LEVELS[app.level - 1], TEXT)
	gfx.button(12, 454, "MENU", ID_MENU, TEXT, BTN)
	pad(230, 392, 86, 80, "<", .Left)
	pad(320, 392, 86, 38, "^", .Up)
	pad(320, 434, 86, 38, "V", .Down)
	pad(410, 392, 86, 80, ">", .Right)
	if app.state == .Oops {
		gfx.rect(136, 156, 240, 60, INK)
		gfx.frame(136, 156, 240, 60, RED)
		gfx.text_c(W / 2, 170, "OOPS!", RED, 4)
	}
	if app.state == .Play && !app.going {
		gfx.rect(66, 160, 380, 40, INK)
		gfx.frame(66, 160, 380, 40, GOLD)
		gfx.text_c(W / 2, 176, "THE CLOCK STARTS WHEN YOU MOVE. GO DOWN!", GOLD)
	}
	if app.state == .Over {
		gfx.rect(56, 96, 400, 190, INK)
		gfx.frame(56, 96, 400, 190, GOLD)
		gfx.text_c(W / 2, 112, "YOU ARE THROUGH!", GREEN, 2)
		gfx.text_c(W / 2, 146, fmt.tprintf("%d POINTS", game.points(m, app.time)), GOLD, 2)
		gfx.text_c(W / 2, 176, fmt.tprintf("%.1f SECONDS, AND %d %s", app.time, m.oopses, m.oopses == 1 ? "OOPS" : "OOPSES"), TEXT)
		gfx.text_c(W / 2, 196, app.record ? "YOUR QUICKEST ON THIS LEVEL!" : fmt.tprintf("YOUR QUICKEST: %.1f SECONDS", app.best[app.level - 1]), app.record ? GREEN : DIM)
		gfx.button(W / 2 - 112, 230, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	}
}

draw_title :: proc() {
	draw_maze(256, 1)
	gfx.rect(0, 0, W, 272, BG)
	gfx.rect(0, 380, W, H - 380, BG)
	gfx.text_c(W / 2, 20, "MOVING MAZE", GOLD, 4)
	lines := [?]string {
		"STEER THE BLINKING DOT FROM THE TOP OF THE SCREEN TO THE",
		"BOTTOM, THROUGH THREE SECTIONS OF A MAZE THAT WILL NOT KEEP",
		"STILL. HOLD AN ARROW TO MOVE.",
		"",
		"TOUCH A WALL, OR LET ONE TOUCH YOU, AND YOU START THAT",
		"SECTION AGAIN.",
	}
	for l, i in lines {gfx.text(20, 72 + i * 14, l, TEXT)}
	x := 20
	for l, i in LEVELS {
		lit := app.level == i + 1
		w := gfx.button(x, 176, fmt.tprintf("%d %s", i + 1, l), ID_LEVEL + i, lit ? INK : TEXT, lit ? GOLD : BTN)
		if app.best[i] > 0 {gfx.text(x + 2, 198, fmt.tprintf("%.1f S", app.best[i]), GREEN)}
		x += w + 14
	}
	gfx.button(W / 2 - 104, 224, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"MOVING MAZE\" BY PAUL KLINGER", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, JANUARY 1980).", DIM)
}
