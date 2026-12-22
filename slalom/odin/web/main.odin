#+build js
package main

// Slalom's page: the listing's skier and poles, with the hill sliding smoothly between its rows.
// , and . (or the arrows, or the two pads) turn. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
CW :: 8
CH :: 24
HILL_H :: 16 * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

State :: enum {
	Title,
	Ready,
	Skiing,
	Down, // crashed
	Finish,
}

App :: struct {
	state:  State,
	course: game.Course,
	r:      game.Run,
	clock:  f32,
	missed: int,
	passed: int,
	flash:  f32, // since a gate was made or missed
	t:      f32,
	best:   [game.Course]int,
	record: bool,
}

app: App

ID_COURSE :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_LEFT :: 12
ID_RIGHT :: 13

NAMES := [game.Course]string{.Slalom = "SLALOM", .Giant = "GIANT SLALOM", .Downhill = "DOWNHILL"}

main :: proc() {
	buf: [16]u8
	for c in game.Course {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(c)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[c] = n}
		}
	}
	app.course = .Downhill // "beginners might find downhill as the easiest to complete"
}

seconds :: proc(t: int) -> string {
	h := t / 2 // hundredths: 200 a second
	return fmt.tprintf("%d:%02d.%02d", h / 6000, h / 100 % 60, h % 100)
}

ready :: proc() {
	game.start(&app.r, app.course, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.state = .Ready
	app.clock = 0
	app.missed = 0
	app.passed = 0
	app.flash = 9
	gfx.tone(440, 90, .Square, 0.04)
}

go :: proc() {
	app.state = .Skiing
	gfx.tone(880, 160, .Square, 0.05)
}

turn :: proc(d: int) {
	if app.state == .Ready {go()}
	if app.state != .Skiing {return}
	game.turn(&app.r, d)
	gfx.noise(50, 0.05)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.flash += d
	if app.state == .Skiing {
		r := &app.r
		app.clock += d
		for app.state == .Skiing && app.clock >= game.row_seconds(r) {
			app.clock -= game.row_seconds(r)
			game.advance(r)
			if r.passed > app.passed {
				app.passed = r.passed
				app.flash = 0
				gfx.tone(1046, 50, .Square, 0.03)
			}
			if r.missed > app.missed {
				app.missed = r.missed
				app.flash = 0
				gfx.tone(160, 180, .Square, 0.04)
			}
			#partial switch r.phase {
			case .Crashed:
				app.state = .Down
				gfx.noise(500, 0.2)
				gfx.tone(220, 120, .Square, 0.04, 100); gfx.tone(147, 320, .Square, 0.04, 240)
			case .Finished:
				app.state = .Finish
				t := game.total(r)
				app.record = app.best[app.course] == 0 || t < app.best[app.course]
				if app.record {
					app.best[app.course] = t
					gfx.store_set(fmt.tprintf("best%d", int(app.course)), fmt.tprintf("%d", t))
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
	if down != 1 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	switch app.state {
	case .Title:
		switch c {
		case '1', '2', '3':
			app.course = game.Course(c - '1')
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			ready()
		}
	case .Ready, .Skiing:
		switch c {
		case ',', '<', gfx.KEY_LEFT:
			turn(-1)
		case '.', '>', gfx.KEY_RIGHT:
			turn(1)
		case:
			if app.state == .Ready {go()}
		}
	case .Down, .Finish:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {ready()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_COURSE && id < ID_COURSE + len(game.Course):
		app.course = game.Course(id - ID_COURSE)
	case id == ID_PLAY:
		ready()
	case id == ID_MENU:
		app.state = .Title
	case id == ID_LEFT:
		turn(-1)
	case id == ID_RIGHT:
		turn(1)
	case:
		if app.state == .Ready {go()}
	}
}

// ---- drawing ----

draw_hill :: proc() {
	r := &app.r
	f := app.state == .Skiing ? min(1, app.clock / game.row_seconds(r)) : 1
	k := f32(r.pk) + f32(r.k - r.pk) * f
	a := f32(r.pa) + f32(r.a - r.pa) * f
	// the poles, with the next gate marked
	for i in 0 ..< game.GATES_N[r.course] {
		g := game.COURSES[r.course][i]
		ya := (f32(g.a.row) - k) * CH + CH / 2
		yb := (f32(g.b.row) - k) * CH + CH / 2
		if yb < -CH || ya > HILL_H {continue}
		xa := f32(g.a.col * CW + CW / 2)
		xb := f32(g.b.col * CW + CW / 2)
		next := i == r.gate
		line: u32 = next ? 0x6a5a20 : 0x1a2a22
		n := int(max(abs(xb - xa), abs(yb - ya)) / 8)
		for j in 1 ..< n {
			q := f32(j) / f32(n)
			y := ya + (yb - ya) * q
			if y > 0 && y < HILL_H {gfx.rectf(xa + (xb - xa) * q - 1, y - 1, 2, 2, line)}
		}
		pole :: proc(x, y: f32, arrow: bool, col: u32) {
			if y < -4 || y > HILL_H - 12 {return}
			if arrow {
				gfx.rectf(x - 2, y - 10, 4, 20, col)
				for j in 0 ..< 3 {
					o := f32(j * 3)
					gfx.rectf(x - 4 - o, y - 8 + o, 4, 4, col)
					gfx.rectf(x + o, y - 8 + o, 4, 4, col)
				}
			} else {
				for j in 0 ..< 7 {gfx.rectf(x - 10 + f32(j * 3), y - 10 + f32(j * 3), 4, 3, col)}
			}
		}
		pole(xa, ya, false, RED)
		pole(xb, yb, true, BLUE)
	}
	end := (f32(game.ROWS) + 1 - k) * CH
	if end < HILL_H {
		for x in 0 ..< W / 16 {gfx.rectf(f32(x * 16), end, 8, 8, TEXT); gfx.rectf(f32(x * 16 + 8), end + 8, 8, 8, TEXT)}
	}
	buf: [32]game.Point
	h := app.state == .Skiing ? r.aim : r.heading
	for p in game.points(h, &buf) {
		gfx.rectf((a + f32(p[0])) * 4, f32(p[1]) * 8, 4, 8, TEXT)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	r := &app.r
	switch app.state {
	case .Ready, .Skiing:
		draw_hill()
	case .Down:
		draw_crash()
	case .Finish:
		draw_finish()
	case .Title:
	}
	gfx.rect(0, HILL_H, W, H - HILL_H, 0x0e1612)
	y := HILL_H + 10
	if app.state == .Down || app.state == .Finish {
		gfx.button(W / 2 - 112, y + 24, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
		gfx.button(W - 80, y + 32, "MENU", ID_MENU, TEXT, BTN)
		return
	}
	pad :: proc(x: int, s: string, id: int) {
		gfx.rect(x, HILL_H + 8, 120, 80, BTN)
		gfx.frame(x, HILL_H + 8, 120, 80, DIM)
		gfx.text_c(x + 60, HILL_H + 32, s, TEXT, 4)
	}
	// half the page turns each way, so thumbs need not look
	gfx.zone(0, 0, W / 2, H, ID_LEFT)
	gfx.zone(W / 2, 0, W / 2, H, ID_RIGHT)
	pad(8, "<", ID_LEFT)
	pad(W - 128, ">", ID_RIGHT)
	clock := r.t + int(app.state == .Skiing ? app.clock * 200 : 0) + r.missed * game.MISS_T
	gfx.text_c(W / 2, y, seconds(clock), GOLD, 2)
	gfx.text_c(W / 2, y + 24, fmt.tprintf("%d MPH", game.speed(r)), TEXT, 2)
	gfx.text_c(W / 2, y + 48, fmt.tprintf("GATE %d OF %d", min(r.gate + 1, game.GATES_N[r.course]), game.GATES_N[r.course]), DIM)
	if r.missed > 0 {gfx.text_c(W / 2, y + 62, fmt.tprintf("MISSED %d: +%d SECONDS", r.missed, r.missed * game.MISS_SECONDS), app.flash < 1 ? RED : DIM)}
	if app.state == .Ready {
		gfx.rect(56, 230, 400, 44, INK)
		gfx.text_c(W / 2, 236, "PRESS ANY KEY TO GO", GOLD, 2)
		gfx.text_c(W / 2, 260, "SKI BELOW THE RED \\ AND ABOVE THE BLUE ARROW", TEXT)
	}
}

draw_crash :: proc() {
	r := &app.r
	pct := min(100, r.k * 2 / 3)
	thing := r.hit == .Tree ? "TREE" : "SLALOM POLE"
	px :: proc(x, y: int, col: u32) {gfx.rect(x * 4, y * 8, 4, 8, col)}
	if r.injury == .Deceased {
		// line 6820's stone
		rows := [?]string{"  bbbbb  ", "RRRRRRRRR", "RR RRR RR", "RRRR RRRR", " RRRRRRR ", "  RRRRR  "}
		for s, j in rows {
			for i in 0 ..< len(s) {
				if s[i] == ' ' {continue}
				gfx.rect(56 + i * 10, 88 + j * 16 + (s[i] == 'b' ? 8 : 0), 10, s[i] == 'b' ? 8 : 16, DIM)
			}
		}
		gfx.text_c(W / 2, 32, "WE EXTEND OUR DEEPEST CONDOLENCES", TEXT)
		gfx.text(180, 100, "THE DECEASED WAS KILLED", TEXT)
		gfx.text(180, 116, fmt.tprintf("IN A COLLISION WITH A %s", thing), TEXT)
		gfx.text(180, 132, fmt.tprintf("WHILE SKIING AT %d MPH.", r.mph), TEXT)
	} else {
		// lines 6330 to 6420: the skier in a heap
		a := 57
		for i in 0 ..= 6 {px(a + 7 - i, 6 + i, RED); px(a + i, 8 + i, RED)}
		px(a + 5, 9, TEXT); px(a + 6, 10, TEXT); px(a + 11, 9, TEXT); px(a + 11, 10, TEXT)
		for i in 4 ..= 14 {px(a + i, 11, TEXT)}
		for i in 8 ..= 12 {px(a + i, 12, TEXT)}
		gfx.text_c(W / 2, 170, fmt.tprintf("YOU HIT A %s AT %d MPH", thing, r.mph), RED, 1)
		gfx.text_c(W / 2, 190, fmt.tprintf("INJURIES: %s", game.INJURY_TEXT[r.injury]), TEXT)
	}
	gfx.text_c(W / 2, 230, fmt.tprintf("%d%% OF THE COURSE COMPLETED, IN", pct), DIM)
	gfx.text_c(W / 2, 248, seconds(game.total(r)), GOLD, 2)
	gfx.text_c(W / 2, 290, fmt.tprintf("%s   GATES MADE %d   MISSED %d", NAMES[r.course], r.passed, r.missed), DIM)
}

draw_finish :: proc() {
	r := &app.r
	gfx.text_c(W / 2, 48, "CONGRATULATIONS!", GOLD, 2)
	gfx.text_c(W / 2, 80, "YOU MADE IT THROUGH OUR COURSE IN A TIME OF", TEXT)
	gfx.text_c(W / 2, 104, seconds(game.total(r)), TEXT, 4)
	if r.missed > 0 {
		gfx.text_c(W / 2, 148, fmt.tprintf("THAT IS %s ON THE HILL AND %d SECONDS FOR %d MISSED", seconds(r.t), r.missed * game.MISS_SECONDS, r.missed), DIM)
	} else {
		gfx.text_c(W / 2, 148, "EVERY GATE MADE", GREEN)
	}
	lines := [game.Rating][2]string {
		.Amateur      = {"REAL AMATEUR", ""},
		.C            = {"CLASS C RACER", "NOT BAD."},
		.B            = {"CLASS B RACER", "VERY GOOD!"},
		.A            = {"CLASS A RACER", "EXCELLENT!"},
		.AA           = {"CLASS AA RACER", "TOP RANKING!!!!"},
		.Professional = {"TOP PROFESSIONAL!", "THAT TIME IS ALMOST TOO GOOD TO BE TRUE."},
	}
	l := lines[game.rating(r)]
	gfx.text_c(W / 2, 190, "RATING", DIM)
	gfx.text_c(W / 2, 206, l[0], GOLD, 2)
	gfx.text_c(W / 2, 230, l[1], TEXT)
	gfx.text_c(W / 2, 270, app.record ? "A NEW BEST FOR THIS COURSE!" : fmt.tprintf("BEST ON THIS COURSE: %s", seconds(app.best[r.course])), app.record ? u32(GREEN) : DIM)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "SLALOM", GOLD, 4)
	lines := [?]string {
		"A GAME OF REFLEXES AND SKILL. SKI THROUGH EACH GATE,",
		"BELOW THE RED \\ POLE AND ABOVE THE BLUE ARROW.",
		"",
		"TURN WITH < AND >, THE ARROW KEYS, OR A TAP ON THE LEFT",
		"OR RIGHT OF THE SCREEN. POINT YOUR SKIS DOWNHILL AND YOU",
		"GAIN SPEED; TURN ACROSS THE HILL AND YOU SLOW DOWN.",
		"",
		"HITTING A POLE OR A TREE ENDS THE RUN: SLOW DOWN IF YOU",
		"MUST. A MISSED GATE ADDS TEN SECONDS.",
	}
	for l, i in lines {gfx.text(32, 72 + i * 14, l, TEXT)}
	gfx.text(32, 216, "COURSE", DIM)
	about := [game.Course]string {
		.Slalom   = "FOR SHARP AND PRECISE TURNS",
		.Giant    = "SPEED AND PRECISION",
		.Downhill = "SPEED. BEGINNERS MIGHT START HERE",
	}
	for c in game.Course {
		y := 232 + int(c) * 24
		lit := app.course == c
		gfx.button(32, y, fmt.tprintf("%d %s", int(c) + 1, NAMES[c]), ID_COURSE + int(c), lit ? INK : TEXT, lit ? GOLD : BTN)
		gfx.text(168, y + 3, about[c], DIM)
		if app.best[c] > 0 {gfx.text(W - 32 - 56, y + 3, seconds(app.best[c]), GREEN)}
	}
	gfx.button(W / 2 - 104, 326, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"SLALOM\" BY DENSLO HAMLIN", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, DECEMBER 1979).", DIM)
}
