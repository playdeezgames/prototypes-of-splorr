#+build js
package main

// Volleyball's page: a beach, four players, and a strength meter for the serve. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
TEXT :: 0xf4f0e0
DIM :: 0xb0b4c8
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x28406c
INK :: 0x101018
NIGHT :: 0x0e1830
RED :: 0xe05048
BLUE :: 0x3c78e0
SX :: f32(W) / game.WIDE
SY :: f32(2)
FLOOR :: 372 // the screen's y for the court's 115

TARGETS := [3]int{7, 11, 21}
LEVELS := [3]string{"SUNDAY", "CLUB", "LEAGUE"}

App :: struct {
	playing: bool,
	versus:  bool,
	level:   int, // 1 to 3
	target:  int, // index
	g:       game.Game,
	held:    [8]bool,
	sweep:   f32,
	say:     string,
	words:   [64]u8,
	shown:   f32,
	flash:   f32, // arms up after a hit
	who:     int,
	t:       f32,
	won:     [4]int, // matches won against each level
	rest:    f32,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_SERVE :: 3
ID_ALONE :: 10
ID_LEVEL :: 20
ID_TARGET :: 30

stored :: proc(key: string, other: int) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return other
}

main :: proc() {
	app.level = clamp(stored("level", 1), 1, 3)
	app.target = clamp(stored("target", 0), 0, 2)
	app.versus = stored("versus", 0) == 1
	for &w, i in app.won {w = stored(fmt.tprintf("won%d", i), 0)}
}

play :: proc() {
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9), {0, app.versus ? 0 : app.level}, TARGETS[app.target])
	app.playing = true
	app.held = {}
	app.say, app.shown = app.g.serving == 0 ? "RED SERVES FIRST" : "BLUE SERVES FIRST", 2
	gfx.store_set("level", fmt.tprintf("%d", app.level))
	gfx.store_set("target", fmt.tprintf("%d", app.target))
	gfx.store_set("versus", app.versus ? "1" : "0")
	// the listing's scale, down and up
	for i in 0 ..< 8 {gfx.tone(660 - f32(i) * 55, 60, .Square, 0.04, f32(i) * 60)}
	for i in 0 ..< 8 {gfx.tone(275 + f32(i) * 55, 60, .Square, 0.04, 520 + f32(i) * 60)}
}

strength :: proc() -> f32 {
	p := math.mod(app.sweep, 2)
	return p < 1 ? p : 2 - p
}

serve :: proc(side: int) {
	g := &app.g
	if !app.playing || g.phase != .Serve || g.serving != side || g.brain[side] > 0 {return}
	heard(game.serve(g, strength()))
}

heard :: proc(e: game.Events) {
	g := &app.g
	if .Served in e {gfx.tone(180, 60, .Triangle, 0.14); gfx.noise(40, 0.08); app.who = g.serving == 0 ? 0 : 3; app.flash = 0.35}
	if .Clean in e || .Poor in e {
		// the listing's pitch by where the ball is
		gfx.tone(880 - g.bx * 2.2, 90, .Triangle, 0.14)
		if .Poor in e {gfx.noise(50, 0.07)}
		best := f32(1000)
		for i in 0 ..< 4 {if d := abs(g.x[i] - g.bx); d < best {best = d; app.who = i}}
		app.flash = 0.35
	}
	if .Net in e {gfx.noise(90, 0.08); gfx.tone(110, 80, .Saw, 0.04)}
	if .Point in e || .Side_Out in e {
		side := g.serving
		name := side == 0 ? "RED" : "BLUE"
		why := .Four in e ? "FOUR HITS!" : .Out in e ? "OUT!" : "DOWN!"
		app.say = .Point in e ? fmt.bprintf(app.words[:], "%s POINT TO %s", why, name) : fmt.bprintf(app.words[:], "%s %s TO SERVE", why, name)
		app.shown = 1.5
		gfx.noise(160, 0.1)
		if .Point in e {gfx.tone(660, 90, .Square, 0.05, 120); gfx.tone(880, 140, .Square, 0.05, 210)} else {gfx.tone(330, 120, .Square, 0.05, 120)}
	}
	if .Won in e {
		app.rest = 1
		if !app.versus && g.winner == 0 {app.won[app.level] += 1; gfx.store_set(fmt.tprintf("won%d", app.level), fmt.tprintf("%d", app.won[app.level]))}
		for f, i in ([6]f32{523, 659, 784, 1047, 784, 1047}) {gfx.tone(f, 130, .Square, 0.06, 400 + f32(i) * 130)}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.shown = max(app.shown - d, 0)
	app.flash = max(app.flash - d, 0)
	app.rest = max(app.rest - d, 0)
	if app.playing {
		g := &app.g
		app.sweep = g.phase == .Serve ? app.sweep + d * 0.9 : 0
		way :: proc(a, b: bool) -> f32 {return (b ? f32(1) : 0) - (a ? f32(1) : 0)}
		h := &app.held
		g.dir = {way(h[0], h[1]), way(h[2], h[3]), 0, 0}
		if app.versus {g.dir[2] = way(h[4], h[5]); g.dir[3] = way(h[6], h[7])} else {g.dir[1] = way(h[2] || h[6], h[3] || h[7])}
		left := d * game.RATE
		for left > 0 {s := min(left, 0.15); heard(game.tick(g, s)); left -= s}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

onward :: proc() {
	if !app.playing {play()} else if app.g.phase == .Over && app.rest <= 0 {play()}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	keys := [8]int{'A', 'D', 'F', 'G', 'J', 'L', gfx.KEY_LEFT, gfx.KEY_RIGHT}
	for k, i in keys {if c == k {app.held[i] = down != 0}}
	if down != 1 {return}
	switch c {
	case gfx.KEY_ESCAPE: app.playing = false
	case gfx.KEY_SPACE: serve(0)
	case gfx.KEY_ENTER:
		if app.playing && app.versus && app.g.phase == .Serve {serve(1)} else if app.playing && app.g.phase == .Serve {serve(0)} else {onward()}
	}
	if app.playing {return}
	switch c {
	case '1', '2', '3': app.level = c - '0'; app.versus = false
	case '4': app.versus = true
	case 'P': app.target = (app.target + 1) % 3
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 0 {
		switch id := gfx.hit(x, y); id {
		case ID_PLAY: onward(); return
		case ID_MENU: app.playing = false; return
		case ID_SERVE: serve(app.g.serving); return
		case ID_ALONE, ID_ALONE + 1: app.versus = id == ID_ALONE + 1; return
		case ID_LEVEL ..< ID_LEVEL + 3: app.level = id - ID_LEVEL + 1; return
		case ID_TARGET ..< ID_TARGET + 3: app.target = id - ID_TARGET; return
		}
	}
	// Each finger (or the mouse) moves the player of the zone it is over, so two fingers move two players.
	if !app.playing || kind == 2 || y < 44 || y > 404 {return}
	g := &app.g
	cx := x / SX
	best, near := -1, f32(1000)
	for i in 0 ..< 4 {
		if g.brain[i / 2] > 0 || (cx < game.NET) != (i < 2) {continue}
		if away := abs(cx - clamp(cx, game.LOW[i], game.HIGH[i])); away < near {best, near = i, away}
	}
	if best >= 0 {g.goal[best] = clamp(cx, game.LOW[best], game.HIGH[best])}
}

// ---- drawing ----

px :: proc(x: f32) -> int {return int(x * SX + 0.5)}
py :: proc(y: f32) -> int {return FLOOR + int((y - 115) * SY)}

// A player some 50 high; `up` raises the arms.
player :: proc(x, y: int, shirt: u32, front, up: bool, face: int, run: f32) {
	SKIN :: u32(0xb86c44)
	legs := int(math.sin(run) * 5)
	gfx.rect(x - 7 + legs, y - 17, 5, 17, SKIN)
	gfx.rect(x + 2 - legs, y - 17, 5, 17, SKIN)
	gfx.rect(x - 8 + legs, y - 3, 7, 3, 0x604838)
	gfx.rect(x + 1 - legs, y - 3, 7, 3, 0x604838)
	gfx.rect(x - 8, y - 23, 16, 9, 0x283048)
	gfx.rect(x - 8, y - 38, 16, 16, shirt)
	gfx.text(x - 4, y - 34, front ? "2" : "1", WHITE)
	gfx.rect(x - 5, y - 50, 11, 12, SKIN)
	gfx.rect(x - 6, y - 53, 13, 5, front ? 0x402818 : 0xc89040)
	gfx.rect(x - 6, y - 49, 13, 2, WHITE)
	gfx.rect(x + (face > 0 ? 3 : -3), y - 46, 2, 2, INK)
	if up {
		gfx.rect(x - 12, y - 54, 4, 19, SKIN)
		gfx.rect(x + 9, y - 54, 4, 19, SKIN)
		gfx.rect(x - 12, y - 58, 5, 5, SKIN)
		gfx.rect(x + 8, y - 58, 5, 5, SKIN)
	} else {
		gfx.rect(x - 12, y - 37, 4, 14, SKIN)
		gfx.rect(x + 9, y - 37, 4, 14, SKIN)
		gfx.rect(x + (face > 0 ? 9 : -17), y - 26, 9, 4, SKIN)
	}
}

ball :: proc(x, y: int, spin: f32) {
	rows := [9]int{2, 3, 4, 4, 4, 4, 4, 3, 2}
	for r, i in rows {gfx.rect(x - r * 2, y - 9 + i * 2, r * 4, 2, 0xfff4d8)}
	c, s := math.cos(spin), math.sin(spin)
	for k in -3 ..= 3 {
		a := f32(k) * 2
		gfx.rect(x + int(a * c) - 1, y + int(a * s) - 1, 2, 2, 0xe09030)
		gfx.rect(x + int(-a * s) - 1, y + int(a * c) - 1, 2, 2, 0x4878c0)
	}
}

beach :: proc() {
	sky := [8]u32{0x2858a0, 0x3468b0, 0x4078c0, 0x5088cc, 0x6498d4, 0x7ca8dc, 0x98bce4, 0xb8d0ec}
	for c, i in sky {gfx.rect(0, i * 34, W, 34, c)}
	for r in 0 ..< 9 {w := int(math.sqrt(f32(81 - r * r)) * 3); gfx.rect(430 - w, 92 - r * 3, w * 2, 3, 0xfff0a0); gfx.rect(430 - w, 92 + r * 3, w * 2, 3, 0xfff0a0)}
	for i in 0 ..< 3 {
		x := int(math.mod(app.t * (3 + f32(i)) + f32(i) * 210, 640)) - 90
		y := 70 + i * 32
		gfx.rect(x, y, 80, 10, 0xd8e6f4); gfx.rect(x + 16, y - 8, 40, 10, 0xe8f0f8); gfx.rect(x + 8, y + 8, 50, 5, 0xc4d8ec)
	}
	gfx.rect(0, 268, W, 56, 0x2070a0)
	for i in 0 ..< 26 {
		x := int(math.mod(f32(i * 83) + app.t * (4 + f32(i % 3) * 3), W + 30)) - 30
		gfx.rect(x, 273 + (i * 17) % 46, 12 + i % 3 * 8, 2, 0x58a4cc)
	}
	gfx.rect(0, 322, W, 4, 0xe0f0f0)
	gfx.rect(0, 326, W, 84, 0xe4c888)
	for i in 0 ..< 60 {gfx.rect((i * 97) % W, 330 + (i * 31) % 78, 3, 2, 0xd0b070)}
	gfx.rect(px(4), FLOOR + 10, px(276) - px(4), 3, WHITE)
	gfx.rect(px(4), FLOOR - 14, px(276) - px(4), 2, 0xf4ecd8)
}

net :: proc() {
	x := px(game.NET)
	top := py(game.NET_TOP) - 14
	gfx.rect(x - 2, top - 4, 5, FLOOR + 12 - top, 0x705030)
	for y := top; y < FLOOR - 16; y += 6 {gfx.rect(x - 6, y, 13, 1, WHITE)}
	gfx.rect(x - 6, top, 2, FLOOR - 16 - top, WHITE)
	gfx.rect(x + 5, top, 2, FLOOR - 16 - top, WHITE)
	gfx.rect(x - 7, top - 2, 15, 4, GOLD)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(NIGHT)
	beach()
	if !app.playing {title(); return}
	g := &app.g
	// the ball's shadow shows where it is over
	shade := clamp(int(18 - (115 - g.by) * 0.08), 6, 18)
	gfx.rect(px(g.bx) - shade / 2, FLOOR + 2, shade, 4, 0xa88850)
	net()
	for i in 0 ..< 4 {
		run: f32 = 0
		moving := g.dir[i] != 0 || g.goal[i] >= 0 && abs(g.goal[i] - g.x[i]) > 1
		if moving {run = app.t * 16}
		up := app.flash > 0 && app.who == i || g.phase == .Rally && abs(g.bx - g.x[i]) < 16 && g.by > 60
		player(px(g.x[i]), FLOOR + 4, i < 2 ? RED : BLUE, i == 1 || i == 2, up, i < 2 ? 1 : -1, run)
	}
	by := py(g.by) - 26
	if by < 48 {gfx.rect(px(g.bx) - 4, 46, 8, 3, GOLD); gfx.rect(px(g.bx) - 2, 43, 4, 3, GOLD)}
	ball(px(g.bx), g.phase == .Dead || g.phase == .Over ? max(by, 46) + int(clamp(g.by - 105, 0, 10) * 2) : by, g.bx * 0.12)
	// the board
	gfx.rect(0, 0, W, 40, NIGHT)
	gfx.text(8, 6, "RED", RED); gfx.text(8, 20, app.versus ? "PEOPLE" : "YOU", DIM)
	gfx.text(70, 8, fmt.tprintf("%d", g.score[0]), WHITE, 3)
	gfx.text(330, 8, fmt.tprintf("%d", g.score[1]), WHITE, 3)
	gfx.text(386, 6, "BLUE", 0x78a8ff); gfx.text(386, 20, app.versus ? "PEOPLE" : LEVELS[app.level - 1], DIM)
	gfx.rect(g.serving == 0 ? 54 : 314, 14, 10, 10, GOLD)
	gfx.text_c(216, 6, fmt.tprintf("TO %d, TWO CLEAR", g.target), DIM)
	if g.phase == .Rally {
		gfx.text_c(216, 20, "HITS", DIM)
		for i in 0 ..< 3 {gfx.rect(240 + i * 12, 20, 8, 8, i < g.hits ? (g.last == 0 ? u32(RED) : u32(BLUE)) : 0x303c58)}
	}
	gfx.button(W - 48, 12, "MENU", ID_MENU, TEXT, BTN)
	if app.shown > 0 {
		gfx.rect(W / 2 - 170, 130, 340, 30, NIGHT)
		gfx.text_c(W / 2, 141, app.say, GOLD)
	}
	// below
	gfx.rect(0, 410, W, 70, NIGHT)
	if g.phase == .Serve && g.brain[g.serving] == 0 {
		gfx.rect(106, 416, 300, 40, GOLD)
		gfx.text_c(W / 2, 422, app.versus ? (g.serving == 0 ? "RED SERVES (SPACE)" : "BLUE SERVES (ENTER)") : "SERVE (SPACE)", INK)
		gfx.rect(126, 438, 260, 10, 0x604810)
		u := strength()
		for i in 0 ..< 26 {if f32(i) / 26 < u {gfx.rect(127 + i * 10, 439, 8, 8, i < 20 ? WHITE : RED)}}
		gfx.zone(106, 416, 300, 40, ID_SERVE)
		gfx.text_c(W / 2, 464, "SHORT ON THE LEFT, LONG ON THE RIGHT", DIM)
	} else if app.versus {
		gfx.text(8, 420, "RED: A D MOVES 1, F G MOVES 2", 0xff9088)
		gfx.text(8, 438, "BLUE: LEFT AND RIGHT MOVE 1, J L MOVES 2", 0x98b8ff)
		gfx.text(8, 460, "OR DRAG A PLAYER. ONE FINGER EACH.", DIM)
	} else {
		gfx.text(8, 420, "1: A AND D.  2: LEFT AND RIGHT.  OR DRAG THEM.", TEXT)
		gfx.text(8, 440, "BALL AHEAD OF YOU: FAR. BALL OVER YOU: SHORT.", DIM)
		gfx.text(8, 458, "ARMS ONLY JUST THERE: WHO KNOWS.", DIM)
	}
	if g.phase == .Over {
		gfx.rect(86, 170, 340, 110, NIGHT)
		gfx.frame(86, 170, 340, 110, GOLD)
		gfx.text_c(W / 2, 184, g.winner == 0 ? "RED WINS" : "BLUE WINS", g.winner == 0 ? RED : 0x78a8ff, 3)
		gfx.text_c(W / 2, 216, fmt.tprintf("%d TO %d", g.score[g.winner], g.score[1 - g.winner]), TEXT)
		gfx.rect(W / 2 - 90, 236, 180, 32, GOLD)
		gfx.text_c(W / 2, 248, "AGAIN (ENTER)", INK)
		gfx.zone(W / 2 - 90, 236, 180, 32, ID_PLAY)
	}
}

choice :: proc(x, y, w: int, s: string, on: bool, id: int) {
	gfx.rect(x, y, w, 28, on ? GOLD : BTN)
	gfx.text_c(x + w / 2, y + 10, s, on ? INK : TEXT)
	gfx.zone(x, y, w, 28, id)
}

title :: proc() {
	net()
	hop := math.mod(app.t, 2)
	u := hop < 1 ? hop : 2 - hop
	ball(150 + int(212 * u), 330 - int(4 * (math.mod(hop, 1) * (1 - math.mod(hop, 1))) * 120), app.t * 4)
	player(146, FLOOR + 4, RED, false, hop < 0.2 || hop > 1.8, 1, 0)
	player(366, FLOOR + 4, BLUE, false, hop > 0.8 && hop < 1.2, -1, 0)
	gfx.rect(20, 10, 472, 196, NIGHT)
	gfx.text_c(W / 2, 18, "VOLLEYBALL", GOLD, 4)
	lines := [?]string {
		"TWO A SIDE, EACH IN A ZONE THEY CANNOT LEAVE.",
		"BE UNDER THE BALL AND IT HITS ITSELF: FAR WHEN",
		"IT IS A LITTLE AHEAD OF YOU, SHORT AND HIGH WHEN",
		"IT IS NOT, AND BADLY WHEN YOU BARELY GET THERE.",
		"",
		"THREE HITS A SIDE, AND ONE PLAYER MAY TAKE THEM",
		"ALL. ONLY THE SIDE THAT SERVES CAN SCORE.",
		"",
		"ALONE, YOU MOVE BOTH RED PLAYERS: A AND D FOR 1,",
		"LEFT AND RIGHT FOR 2, OR DRAG THEM. OR SHARE THEM.",
	}
	for l, i in lines {gfx.text(56, 58 + i * 14, l, TEXT)}
	gfx.rect(0, 380, W, 100, NIGHT)
	for n, i in LEVELS {choice(8 + i * 92, 386, 88, n, !app.versus && app.level == i + 1, ID_LEVEL + i)}
	choice(290, 386, 214, "FOUR PEOPLE", app.versus, ID_ALONE + 1)
	for n, i in TARGETS {choice(8 + i * 62, 420, 58, fmt.tprintf("TO %d", n), app.target == i, ID_TARGET + i)}
	gfx.rect(200, 420, 304, 28, WHITE)
	gfx.text_c(352, 430, "PLAY (ENTER)", INK)
	gfx.zone(200, 420, 304, 28, ID_PLAY)
	if n := app.won[app.level]; n > 0 && !app.versus {gfx.text_c(W / 2, 366, fmt.tprintf("MATCHES WON AT THIS LEVEL: %d", n), INK)}
	gfx.text_c(W / 2, 460, "AFTER JIM HILGER (SOFTSIDE, JULY 1981).", DIM)
}
