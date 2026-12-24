#+build js
package main

// Micro-80 Pinball's page: the table at the left, the score at the right. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SIDE :: 318 // the panel starts here

BG :: 0x0a0c18
TEXT :: 0xe8ecff
DIM :: 0x8088b0
GOLD :: 0xffc840
RED :: 0xff6858
GREEN :: 0x70e090
BTN :: 0x242a48
INK :: 0x0a0c18

NAMES := [game.Table]string{.Classic = "NORMAL", .Random = "RANDOM TARGETS", .Wipeout = "WIPEOUT", .Safari = "AFRICAN SAFARI"}
FELT := [game.Table]u32{.Classic = 0x141c40, .Random = 0x301438, .Wipeout = 0x0c2c34, .Safari = 0x2c2810}
RAIL := [game.Table]u32{.Classic = 0x5878ff, .Random = 0xe060d0, .Wipeout = 0x40c8c0, .Safari = 0xd0a040}
WAYS := [game.Table][3]string {
	.Classic = {"TARGETS PAY TEN TIMES", "THEIR NUMBER.", ""},
	.Random = {"A TARGET THAT IS HIT", "MOVES. SO DO SOME WHEN", "YOU LOSE A BALL."},
	.Wipeout = {"WEAR AWAY FOUR ROWS.", "THEY CREEP DOWN, AND", "ANOTHER WALL FOLLOWS."},
	.Safari = {"HIT THE PHOTOGRAPHER 5", "TIMES FOR A PICTURE. DO", "NOT HIT THE ELEPHANT."},
}
RATED := [4]string{"STRICTLY MINOR LEAGUE", "COULD BE WORSE", "A STEADY HAND", "CHAMPIONSHIP QUALITY"}

App :: struct {
	playing: bool,
	paused:  bool,
	g:       game.Game,
	table:   game.Table,
	hard:    bool,
	best:    [game.Table][2]int,
	record:  bool,
	trail:   [10]game.V,
	flash:   f32,
	note:    string,
	note_t:  f32,
	t:       f32,
	quiet:   f32, // since the last rail sound
}

app: App

ID_TABLE :: 1
ID_HARD :: 6
ID_PLAY :: 8
ID_MENU :: 9
ID_PAUSE :: 10

best_key :: proc(t: game.Table, hard: int) -> string {return fmt.tprintf("best%d%d", int(t), hard)}

main :: proc() {
	buf: [16]u8
	for t in game.Table {for h in 0 ..< 2 {
		if v, ok := gfx.store_get(best_key(t, h), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[t][h] = n}
		}
	}}
}

play :: proc() {
	game.start(&app.g, app.table, app.hard, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.paused, app.record = true, false, false
	app.note_t, app.flash = 0, 0
	app.trail = app.g.p
	gfx.tone(330, 80, .Square, 0.04)
	gfx.tone(495, 80, .Square, 0.04, 80)
	gfx.tone(660, 140, .Square, 0.04, 160)
}

tell :: proc(s: string) {app.note, app.note_t = s, 1.8}

heard :: proc() {
	g := &app.g
	e := g.events
	g.events = {}
	if .Launch in e {gfx.noise(90, 0.06); gfx.tone(180, 160, .Saw, 0.04)}
	if .Flip in e {gfx.noise(25, 0.05); gfx.tone(140, 25, .Square, 0.03)}
	if .Bump in e {gfx.tone(660 + f32(gfx.random()) * 200, 60, .Square, 0.05); gfx.tone(990, 50, .Square, 0.03, 40)}
	if .Wall in e && app.quiet > 0.08 {gfx.tone(240, 18, .Triangle, 0.06); app.quiet = 0}
	if .Brick in e {gfx.tone(520 + f32(gfx.random()) * 300, 40, .Square, 0.045)}
	if .Row in e {for f, i in ([3]f32{600, 760, 960}) {gfx.tone(f, 60, .Square, 0.05, f32(i) * 50)}; tell("ROW WIPED OUT")}
	if .Creep in e {gfx.tone(110, 90, .Saw, 0.04)}
	if .Perfect in e {
		for f, i in ([5]f32{523, 659, 784, 1047, 1319}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 80)}
		tell("WIPEOUT! +1000")
		app.flash = 0.6
	}
	if .Raise in e {gfx.tone(700 + f32(g.raised) * 90, 80, .Square, 0.05)}
	if .Photo in e {
		app.flash = 0.8
		gfx.noise(60, 0.12)
		gfx.noise(90, 0.1, 110)
		for f, i in ([4]f32{784, 988, 1175, 1568}) {gfx.tone(f, 110, .Triangle, 0.09, 250 + f32(i) * 100)}
		tell("A FINE PICTURE!")
	}
	if .Step in e {gfx.tone(70, 160, .Saw, 0.08); gfx.tone(60, 160, .Saw, 0.08, 170)}
	if .Snake in e {gfx.noise(160, 0.04)}
	if .Lost in e {gfx.tone(300, 120, .Saw, 0.05); gfx.tone(200, 260, .Saw, 0.05, 120)}
	if g.end != .Going {
		h := g.hard ? 1 : 0
		if g.score > app.best[g.table][h] {
			app.best[g.table][h], app.record = g.score, true
			gfx.store_set(best_key(g.table, h), fmt.tprintf("%d", g.score))
		}
		for f, i in ([4]f32{440, 392, 330, 262}) {gfx.tone(f, 170, .Triangle, 0.08, 400 + f32(i) * 160)}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	app.quiet += d
	app.flash = max(app.flash - d, 0)
	app.note_t = max(app.note_t - d, 0)
	if app.playing && !app.paused && app.g.end == .Going {
		for i := len(app.trail) - 1; i > 0; i -= 1 {app.trail[i] = app.trail[i - 1]}
		app.trail[0] = app.g.p
		game.step(&app.g, d)
		if linalg.distance(app.g.p, app.trail[0]) > 80 {app.trail = app.g.p}
		if app.g.events != {} {heard()}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	g := &app.g
	if down == 2 {return}
	if !app.playing {
		if down == 0 {return}
		switch c {
		case '1' ..= '4':
			app.table = game.Table(c - '1')
		case 'H':
			app.hard = !app.hard
		case gfx.KEY_UP, gfx.KEY_DOWN:
			app.table = game.Table((int(app.table) + (c == gfx.KEY_UP ? 3 : 1)) % 4)
		case gfx.KEY_ENTER:
			play()
		}
		return
	}
	on := down == 1
	switch c {
	case 'Z', gfx.KEY_LEFT, 'A':
		game.flip(g, 0, on)
	case '/', gfx.KEY_RIGHT, 'M', 'D':
		game.flip(g, 1, on)
	case gfx.KEY_SPACE, gfx.KEY_DOWN:
		game.pull(g, on)
	case 'P':
		if on && g.end == .Going {app.paused = !app.paused}
	case gfx.KEY_ENTER:
		if on && g.end != .Going {play()} else if on {app.paused = false}
	case gfx.KEY_ESCAPE:
		if on {app.playing = false}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	g := &app.g
	if kind == 1 {return}
	if kind == 0 {
		id := gfx.hit(x, y)
		switch id {
		case ID_TABLE ..= ID_TABLE + 3:
			app.table = game.Table(id - ID_TABLE)
			return
		case ID_HARD, ID_HARD + 1:
			app.hard = id == ID_HARD + 1
			return
		case ID_PLAY:
			play()
			return
		case ID_MENU:
			app.playing = false
			return
		case ID_PAUSE:
			app.paused = !app.paused
			return
		}
	}
	if !app.playing {return}
	if app.paused && kind == 0 {
		app.paused = false
		return
	}
	if kind == 0 && g.waiting {
		game.pull(g, true)
		return
	}
	if kind == 2 {game.pull(g, false)}
	game.flip(g, x < game.MID ? 0 : 1, kind == 0)
}

// ---- drawing ----

line :: proc(a, b: game.V, w: f32, col: u32) {
	n := max(int(linalg.distance(a, b) / 2), 1)
	for i in 0 ..= n {
		p := linalg.lerp(a, b, f32(i) / f32(n))
		gfx.rectf(math.round(p.x - w / 2), math.round(p.y - w / 2), w, w, col)
	}
}

disc :: proc(c: game.V, r: f32, col: u32) {
	for y := -r; y < r; y += 2 {
		h := math.sqrt(max(r * r - (y + 1) * (y + 1), 0))
		gfx.rectf(math.round(c.x - h), math.round(c.y + y), math.round(h * 2), 2, col)
	}
}

hues := [10]u32{0, 0x88a0ff, 0x60c8ff, 0x50e0d0, 0x60e890, 0xb0e860, 0xf0e050, 0xffb840, 0xff8848, 0xff6070}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	draw_table()
	draw_panel()
}

draw_table :: proc() {
	g := &app.g
	rail := RAIL[g.table]
	gfx.rect(int(game.LEFT), int(game.TOP), int(game.LANE - game.LEFT), H - int(game.TOP), FELT[g.table])
	// the corners and the slopes are solid
	gfx.rect(int(game.LEFT) - 4, int(game.TOP) - 4, int(game.LANE - game.LEFT) + 8, 4, rail)
	gfx.rect(int(game.LEFT) - 4, int(game.TOP), 4, H, rail)
	gfx.rect(int(game.LANE), int(game.TOP), 4, H, rail)
	for w in game.WALLS {line(w[0], w[1], 4, rail)}
	for i in 0 ..< 36 {
		x := f32(i) * 2
		y := 375 + x * 40 / 72
		gfx.rectf(game.LEFT + x, y, 2, H - y, BG)
		gfx.rectf(game.RIGHT - 4 - x, y, 2, H - y, BG)
	}
	switch g.table {
	case .Classic, .Random:
		for b in g.bumps {
			col := hues[b.n]
			disc(b.p, b.r + (b.lit > 0 ? 3 : 0), b.lit > 0 ? 0xffffff : col)
			disc(b.p, b.r - 3, b.lit > 0 ? col : FELT[g.table])
			gfx.text(int(b.p.x) - 7, int(b.p.y) - 7, fmt.tprintf("%d", b.n), b.lit > 0 ? 0xffffff : col, 2)
		}
	case .Wipeout:
		for row in 0 ..< game.ROWS {for i in 0 ..< game.ACROSS {
			if !g.bricks[row][i] {continue}
			lo, hi := game.brick_at(g, row, i)
			gfx.rectf(math.round(lo.x), math.round(lo.y), math.round(hi.x - lo.x), hi.y - lo.y, hues[game.FIGURE[row]])
			gfx.text(int(lo.x) + 6, int(lo.y) + 3, fmt.tprintf("%d", game.FIGURE[row]), INK)
		}}
	case .Safari:
		draw_safari()
	}
	for s in 0 ..< 2 {
		a, b := game.hinge(s), game.tip(g, s)
		line(a, b, 8, g.held[s] ? 0xffffff : 0xd0d8ff)
		disc(a, 5, rail)
	}
	// the plunger
	top := 446 + g.pull * 22
	gfx.rectf(288, top, 12, 3, 0xffffff)
	gfx.rectf(292, top + 3, 4, 40, DIM)
	for p, i in app.trail {
		if i % 2 == 1 && !g.waiting {gfx.rectf(math.round(p.x) - 2, math.round(p.y) - 2, 4, 4, 0x5868a0)}
	}
	disc(g.p, game.R + 1, 0xffffff)
	gfx.rectf(math.round(g.p.x) - 3, math.round(g.p.y) - 3, 2, 2, 0x90a0d0)
	if app.flash > 0 && int(app.flash * 14) % 2 == 0 {gfx.frame(int(game.LEFT), int(game.TOP), int(game.LANE - game.LEFT), H - 16, 0xffffff)}
	if app.note_t > 0 {gfx.text_c(150, 340, app.note, GOLD)}
	if g.waiting && g.end == .Going && !g.pulling {gfx.text_c(150, 340, "HOLD SPACE OR TOUCH, LET GO", int(app.t * 2) % 2 == 0 ? 0xffffff : DIM)}
	if app.paused {gfx.rect(80, 180, 140, 30, INK); gfx.text_c(150, 188, "PAUSED", GOLD, 2)}
}

draw_safari :: proc() {
	g := &app.g
	gfx.rect(int(game.LEFT), 148, int(game.RIGHT - game.LEFT), 3, 0x584c18)
	for i in 0 ..< 12 {gfx.rect(26 + i * 22, 143 + i * 5 % 3, 2, 6, 0x7a8030)}
	// the photographer, and what is raised a little at every hit
	c := game.CAMERA
	x, y := int(c.x), int(c.y)
	disc(c, 17, 0x4a4418)
	gfx.rect(x - 5, y - 2, 10, 14, 0xb08850)
	gfx.rect(x - 4, y - 11, 8, 9, 0xe0b088)
	gfx.rect(x - 8, y - 12, 16, 3, 0xf0e0a0)
	gfx.rect(x - 5, y - 16, 10, 4, 0xf0e0a0)
	up := g.raised * 2
	gfx.rect(x - 13, y + 5 - up, 9, 7, 0x202020)
	gfx.rect(x - 16, y + 7 - up, 3, 3, app.flash > 0 ? 0xffffff : 0x90c0e0)
	for i in 0 ..< game.SHOTS {gfx.rect(x - 14 + i * 6, y + 22, 4, 4, i < g.raised ? GOLD : 0x584c18)}
	// the elephant
	e := game.elephant(g)
	ex, ey := int(e.x), int(e.y)
	bob := int(app.t * 3) % 2
	gfx.rect(ex - 22, ey - 14, 32, 24, 0x9a98a4)
	gfx.rect(ex - 18, ey - 18, 24, 4, 0x9a98a4)
	gfx.rect(ex + 6, ey - 16, 16, 18, 0xaaa8b4)
	gfx.rect(ex + 2, ey - 14, 9, 14, 0x82808c)
	gfx.rect(ex + 20, ey - 6, 4, 18 + bob * 2, 0xaaa8b4)
	gfx.rect(ex + 14, ey + 1, 8, 3, 0xfff8e0)
	gfx.rect(ex + 16, ey - 11, 2, 2, INK)
	for l in ([4]int{-20, -12, -2, 5}) {gfx.rect(ex + l, ey + 10, 6, 14, 0x82808c)}
	gfx.rect(ex - 25, ey - 8, 2, 10, 0x82808c)
	for s, i in g.snakes {
		for k in 0 ..< 9 {
			dy := math.sin(app.t * 9 + f32(k)) * 2
			gfx.rectf(math.round(s.x) + (f32(k) - 4) * 3, math.round(s.y + dy) - 2, 3, 4, i == 0 ? 0x70b848 : 0xc87838)
		}
	}
}

draw_panel :: proc() {
	g := &app.g
	x := SIDE + 4
	gfx.text(x, 14, NAMES[g.table], RAIL[g.table])
	if g.hard {gfx.text(x, 26, "THE HARDER WAY", RED)}
	gfx.text(x, 48, "SCORE", DIM)
	gfx.text(x, 60, fmt.tprintf("%d", g.score), 0xffffff, 3)
	h := g.hard ? 1 : 0
	gfx.text(x, 94, fmt.tprintf("BEST %d", max(app.best[g.table][h], g.score)), g.score > app.best[g.table][h] || app.record ? GOLD : DIM)
	gfx.text(x, 118, fmt.tprintf("BALL %d OF %d", min(g.ball, game.BALLS), game.BALLS), TEXT)
	for i in 0 ..< game.BALLS - g.ball {disc({f32(x) + 6 + f32(i) * 16, 138}, 5, 0xffffff)}
	#partial switch g.table {
	case .Safari:
		gfx.text(x, 160, fmt.tprintf("PICTURES %d", g.photos), GOLD)
		gfx.text(x, 176, fmt.tprintf("CAMERA %d OF %d", g.raised, game.SHOTS), TEXT)
		gfx.text(x, 192, fmt.tprintf("ELEPHANT %d STEP%s OFF", g.strides, g.strides == 1 ? "" : "S"), g.strides < 5 ? RED : TEXT)
	case .Wipeout:
		gfx.text(x, 160, fmt.tprintf("WALLS CLEARED %d", g.cleared), GOLD)
	}
	if g.end != .Going {
		gfx.text(x, 226, g.end == .Trampled ? "TRAMPLED" : "GAME OVER", RED, 2)
		if g.end == .Trampled {gfx.text(x, 248, "IT ONLY WANTED A LOOK.", DIM)}
		gfx.text(x, 268, RATED[game.rating(g)], GREEN)
		if app.record {gfx.text(x, 284, "YOUR BEST YET!", GOLD)}
		gfx.button(x, 308, "AGAIN", ID_PLAY, INK, GOLD, 2)
		gfx.text(x, 336, "(ENTER)", DIM)
	} else {
		for l, i in WAYS[g.table] {gfx.text(x, 226 + i * 13, l, DIM)}
		keys := [?]string{"Z, LEFT:  LEFT FLIPPER", "/, RIGHT: RIGHT FLIPPER", "SPACE:    PLUNGER", "P:        PAUSE", "", "OR TOUCH EITHER SIDE."}
		for l, i in keys {gfx.text(x, 290 + i * 14, l, DIM)}
		gfx.button(x, 458, app.paused ? "GO ON" : "PAUSE", ID_PAUSE, TEXT, BTN)
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "MICRO-80 PINBALL", GOLD, 3)
	for i in 0 ..< 8 {
		on := int(app.t * 4) % 8 == i
		disc({64 + f32(i) * 55, 82}, 15, on ? 0xffffff : hues[i + 2])
		disc({64 + f32(i) * 55, 82}, 12, BG)
		gfx.text(57 + i * 55, 75, fmt.tprintf("%d", i + 2), on ? 0xffffff : hues[i + 2], 2)
	}
	gfx.text_c(W / 2, 116, "FOUR TABLES, FIVE BALLS, AND NO QUARTERS.", TEXT)
	for t in game.Table {
		on := app.table == t
		y := 146 + int(t) * 26
		gfx.button(40, y, fmt.tprintf("%d %s", int(t) + 1, NAMES[t]), ID_TABLE + int(t), on ? INK : TEXT, on ? GOLD : BTN)
		if b := app.best[t][app.hard ? 1 : 0]; b > 0 {gfx.text(210, y + 4, fmt.tprintf("BEST %d", b), GREEN)}
	}
	for l, i in WAYS[app.table] {gfx.text(310, 150 + i * 14, l, RAIL[app.table])}
	x := 40
	x += gfx.button(x, 262, "THE EASIER WAY", ID_HARD, !app.hard ? INK : TEXT, !app.hard ? GOLD : BTN) + 12
	x += gfx.button(x, 262, "THE HARDER WAY", ID_HARD + 1, app.hard ? INK : TEXT, app.hard ? GOLD : BTN) + 12
	gfx.text(x, 266, "(H)", DIM)
	gfx.text(40, 290, "FLIPPERS: Z AND /, THE ARROWS, OR TOUCH EITHER SIDE.", TEXT)
	gfx.text(40, 304, "PLUNGER: HOLD SPACE OR TOUCH, THEN LET GO.", TEXT)
	gfx.button(W / 2 - 96, 340, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"MICRO-80 PINBALL MACHINE\" BY GARTH JENSEN", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JULY 1980).", DIM)
}
