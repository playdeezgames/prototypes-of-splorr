#+build js
package main

// Moonlanding's page: the moon and its landing spot, or the way to the Earth-Port. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
K :: f32(W) / game.MOON_W // of the moon's pixels
BX :: W / game.PORT_W // of the port's blocks
BY :: 7
VIEW :: 293 // the panel is below this

BG :: 0x080a14
TEXT :: 0xf0f4ff
DIM :: 0x8890b0
GOLD :: 0xffd048
RED :: 0xff7060
GREEN :: 0x78e890
BTN :: 0x242c48
INK :: 0x080a14
MOON :: 0xa8a8b8
ROCK :: 0x9c6848

Screen :: enum {Title, Fly}

App :: struct {
	screen:  Screen,
	g:       game.Game,
	mission: game.Mission,
	size:    int, // an index
	rank:    int, // from 1
	seed:    u64,
	best:    [2][7]int,
	record:  bool,
	paused:  bool,
	keys:    [4]bool, // left, right, up, down
	pad:     int, // the arrow under the finger, -1 for none
	hiss:    f32,
	note_t:  f32,
	over_t:  f32,
	t:       f32,
}

app: App

ID_MISSION :: 1
ID_SIZE :: 3
ID_RANK :: 8
ID_PLAY :: 14
ID_MENU :: 15
ID_THRUST :: 16 // seven of them
ID_PAD :: 24 // left, right, up, down
ID_AGAIN :: 28
ID_NEW :: 29
ID_PAUSE :: 30

best_key :: proc(m, i: int) -> string {return fmt.tprintf("best%d%d", m, i)}

main :: proc() {
	app.size, app.rank, app.pad = 1, 1, -1
	buf: [16]u8
	for m in 0 ..< 2 {for i in 0 ..< 7 {
		if v, ok := gfx.store_get(best_key(m, i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[m][i] = n}
		}
	}}
}

slot :: proc() -> ^int {return &app.best[int(app.mission)][app.mission == .Moon ? app.size : app.rank]}

play :: proc(same := false) {
	if !same {app.seed = u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)}
	if app.mission == .Moon {game.start_moon(&app.g, game.SIZES[app.size], app.seed)} else {game.start_port(&app.g, app.rank)}
	app.screen, app.paused, app.record, app.over_t, app.note_t = .Fly, false, false, 0, 0
	app.keys, app.pad = {}, -1
	gfx.tone(660, 80, .Triangle, 0.08)
}

ended :: proc() {
	g := &app.g
	if g.end == .Landed {
		n := game.score(g)
		if b := slot(); n > b^ {
			b^ = n
			app.record = true
			gfx.store_set(best_key(int(app.mission), app.mission == .Moon ? app.size : app.rank), fmt.tprintf("%d", n))
		}
		for f, i in ([4]f32{523, 659, 784, 1047}) {gfx.tone(f, 130, .Triangle, 0.09, f32(i) * 120)}
	} else if g.end == .No_Air {
		for f, i in ([3]f32{330, 247, 165}) {gfx.tone(f, 260, .Triangle, 0.09, f32(i) * 250)}
	} else {
		gfx.noise(700, 0.2)
		gfx.tone(70, 500, .Saw, 0.08)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	app.note_t = max(app.note_t - d, 0)
	g := &app.g
	if app.screen == .Fly && g.end != .None {app.over_t += d}
	if app.screen == .Fly && !app.paused && g.end == .None {
		held :: proc(i: int) -> f32 {return app.keys[i] || app.pad == i ? 1 : 0}
		g.side = held(1) - held(0)
		if g.mission == .Port {g.lift = held(3) - held(2)}
		low := g.air
		game.step(g, d)
		if g.switched {
			g.switched = false
			app.note_t = 3
			gfx.tone(880, 90, .Square, 0.05); gfx.tone(1175, 140, .Square, 0.05, 100)
		}
		if g.mission == .Port && g.air < 15 && int(low) != int(g.air) {gfx.tone(988, 50, .Square, 0.04)}
		app.hiss -= d
		push := g.mission == .Moon ? f32(g.thrust - 1) / 6 : (g.side != 0 || g.lift != 0) ? 0.35 : 0
		if g.mission == .Moon && g.side != 0 {push = max(push, 0.25)}
		if app.hiss <= 0 && push > 0 {
			gfx.noise(90, 0.02 + push * 0.05)
			app.hiss = 0.08
		}
		if g.end != .None {ended()}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

thrust :: proc(n: int) {game.set_thrust(&app.g, n)}

act :: proc(id: int) {
	switch id {
	case ID_MISSION, ID_MISSION + 1: app.mission = game.Mission(id - ID_MISSION)
	case ID_SIZE ..< ID_SIZE + 5: app.size = id - ID_SIZE
	case ID_RANK ..< ID_RANK + 6: app.rank = id - ID_RANK + 1
	case ID_PLAY, ID_NEW: play()
	case ID_AGAIN: play(true)
	case ID_MENU: app.screen = .Title
	case ID_THRUST ..< ID_THRUST + 7: thrust(id - ID_THRUST + 1)
	case ID_PAD ..< ID_PAD + 4: app.pad = id - ID_PAD
	case ID_PAUSE: app.paused = !app.paused
	}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	i := -1
	switch c {
	case gfx.KEY_LEFT, 'A': i = 0
	case gfx.KEY_RIGHT, 'D': i = 1
	case gfx.KEY_UP, 'W': i = 2
	case gfx.KEY_DOWN, 'S': i = 3
	}
	if app.screen == .Fly {
		if i >= 0 {app.keys[i] = down != 0}
		if app.g.mission == .Moon && down != 0 && !app.paused {
			if i == 2 {thrust(app.g.thrust + 1)}
			if i == 3 {thrust(app.g.thrust - 1)}
			if c >= '1' && c <= '7' {thrust(c - '0')}
		}
		if down != 1 {return}
		if c == gfx.KEY_ESCAPE {app.screen = .Title}
		if app.g.end == .None {
			if c == 'P' {act(ID_PAUSE)}
		} else if app.over_t > 0.6 {
			if c == gfx.KEY_ENTER {play()}
			if c == 'R' && app.mission == .Moon {play(true)}
		}
		return
	}
	if down != 1 {return}
	switch c {
	case 'M': app.mission = app.mission == .Moon ? .Port : .Moon
	case '1' ..= '6':
		if app.mission == .Port {app.rank = c - '0'} else if c < '6' {app.size = c - '1'}
	case gfx.KEY_ENTER: play()
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.pad = -1}
	id := gfx.hit(x, y)
	if kind == 1 { // a finger may slide from one arrow, or one step of thrust, to the next
		if app.pad >= 0 && id >= ID_PAD && id < ID_PAD + 4 {app.pad = id - ID_PAD}
		return
	}
	if kind == 0 {act(id)}
}

// ---- drawing ----

stars :: proc(h: int) {
	for i in 0 ..< 70 {
		x, y := (i * 193 + i * i * 31) % W, (i * 71 + i * i * 13) % h
		gfx.rect(x, y, 1 + i % 7 / 6, 1 + i % 7 / 6, i % 3 == 0 ? 0x9098c0 : 0x505878)
	}
}

blast :: proc(x, y: f32) {
	t := app.over_t
	for i in 0 ..< 40 {
		a := f32(i) * 2.399
		r := (0.3 + f32(i * 37 % 11) / 11) * 70 * (1 - math.exp(-t * 3))
		s := 5 * max(1 - t / 2.2, 0)
		if s < 0.5 {continue}
		gfx.rectf(x + math.cos(a) * r, y + math.sin(a) * r + t * t * 9, s, s, i % 3 == 0 ? GOLD : i % 3 == 1 ? RED : TEXT)
	}
}

// The Eagle, with its feet at the bottom.
eagle :: proc(x, y: f32, s: f32) {
	gfx.rectf(x - 3 * s, y - 6 * s, 6 * s, 4 * s, 0xd8dcf0)
	gfx.rectf(x - 2 * s, y - 7 * s, 4 * s, s, 0xd8dcf0)
	gfx.rectf(x - 1.5 * s, y - 5 * s, 2 * s, 2 * s, 0x3068a0)
	gfx.rectf(x - 4 * s, y - 2 * s, 8 * s, 3 * s, GOLD)
	gfx.rectf(x - 5 * s, y + s, 2 * s, 3 * s, 0xb0b4c8)
	gfx.rectf(x + 3 * s, y + s, 2 * s, 3 * s, 0xb0b4c8)
	gfx.rectf(x - 6 * s, y + 4 * s, 3 * s, 2 * s, 0xb0b4c8)
	gfx.rectf(x + 3 * s, y + 4 * s, 3 * s, 2 * s, 0xb0b4c8)
	gfx.rectf(x - 1 * s, y + s, 2 * s, 2 * s, 0x707890)
}

draw_moon :: proc() {
	g := &app.g
	stars(VIEW)
	gfx.rect(420, 22, 26, 26, 0x3868b0) // the Earth
	gfx.rect(416, 27, 34, 16, 0x3868b0)
	gfx.rect(424, 26, 12, 9, 0x50a060)
	gfx.rect(434, 36, 9, 7, 0x50a060)
	for x in 0 ..< W {
		i := int(f32(x) / K)
		y := math.round(g.ground[i] * K)
		gfx.rectf(f32(x), y, 1, VIEW - y, MOON)
		gfx.rectf(f32(x), y + 8, 1, max(VIEW - y - 8, 0), 0x787888)
		gfx.rectf(f32(x), y + 30, 1, max(VIEW - y - 30, 0), 0x585868)
	}
	half := f32(g.size) / 2
	a, w := (g.spot.x - half) * K, f32(g.size) * K
	gfx.rectf(a, g.spot.y * K - 1, w, 4, GOLD)
	lit := int(app.t * 3) % 2 == 0
	gfx.rectf(a, g.spot.y * K - 5, 3, 4, lit ? RED : TEXT)
	gfx.rectf(a + w - 3, g.spot.y * K - 5, 3, 4, lit ? RED : TEXT)
	x, y := g.p.x * K, g.p.y * K
	if g.end == .Fast || g.end == .Missed {
		blast(x, y)
		return
	}
	if g.end == .None && !app.paused {
		flick := 0.8 + 0.4 * f32(int(app.t * 30) % 3) / 2
		if g.thrust > 1 {
			l := f32(g.thrust - 1) * 4 * flick
			gfx.rectf(x - 3, y + 5, 6, l, 0xff9040)
			gfx.rectf(x - 1.5, y + 5, 3, l * 0.7, 0xfff0a0)
		}
		if g.side != 0 {
			l := (3 + f32(g.thrust) * 2) * flick
			gfx.rectf(g.side > 0 ? x - 8 - l : x + 8, y - 4, l, 3, 0xffc060)
		}
	}
	eagle(x, y, K)
}

draw_port :: proc() {
	g := &app.g
	stars(200)
	rows := g.near ? &game.NEAR : &game.FAR
	for y in 1 ..< game.PORT_H {
		row := rows[y]
		for x := 0; x < game.PORT_W; {
			if row[x] != '#' {x += 1; continue}
			n := x
			for n < game.PORT_W && row[n] == '#' {n += 1}
			gfx.rect(x * BX, y * BY, (n - x) * BX, BY, y % 6 < 3 ? ROCK : 0x90603f)
			x = n
		}
	}
	gfx.rect(0, 0, W, BY, 0x303850) // the frame of the view screen
	gfx.rect(0, 0, 2 * BX, VIEW, 0x303850)
	gfx.rect(W - 2 * BX, 0, 2 * BX, VIEW, 0x303850)
	gfx.rect(0, 38 * BY, W, VIEW - 38 * BY, 0x303850)
	lit := int(app.t * 3) % 2 == 0
	if g.near {
		gfx.rect(53 * BX, 32 * BY, 14 * BX, 4, GOLD)
		gfx.rect(53 * BX, 31 * BY + 2, 3, 5, lit ? RED : TEXT)
		gfx.rect(67 * BX - 3, 31 * BY + 2, 3, 5, lit ? RED : TEXT)
		gfx.text_c(60 * BX, 34 * BY, "LANDING BAY", INK)
	} else {
		gfx.rect(71 * BX, 26 * BY, 6 * BX, 4, lit ? GOLD : RED)
		gfx.text_c(74 * BX, 28 * BY, "PORT", INK)
		if lit {gfx.frame(70 * BX, 23 * BY, 8 * BX, 3 * BY, GOLD)}
	}
	x, y := g.p.x * BX, g.p.y * BY
	if g.end == .Fast || g.end == .Missed {
		blast(x, y)
		return
	}
	if g.end == .Landed { // the dome closes over the ship
		DOME := [12][2]int{{0, 1}, {10, 1}, {1, 2}, {9, 2}, {2, 3}, {8, 3}, {3, 4}, {7, 4}, {4, 5}, {6, 5}, {5, 5}, {5, 5}}
		for p, i in DOME {if f32(i) < app.over_t * 10 {gfx.rect((55 + p.x) * BX - 2, (32 - p.y) * BY, BX, BY, GREEN)}}
	}
	if g.near {
		// one block over two, set between them, standing on the floor of its row
		top := math.floor(y / BY) * BY
		if g.end == .None {top = y - 4}
		gfx.rectf(x + BX, top - BY + 2, BX, BY, TEXT)
		gfx.rectf(x, top + 1, 3 * BX, 3, 0xb0c0f0)
		gfx.rectf(x, top + 2, BX, BY - 2, TEXT)
		gfx.rectf(x + 2 * BX, top + 2, BX, BY - 2, TEXT)
		if g.end == .None {
			if g.lift < 0 {gfx.rectf(x + BX, top + 5, BX, 9, 0xff9040)}
			if g.lift > 0 {gfx.rectf(x + BX, top - BY - 5, BX, 7, 0xff9040)}
			if g.side > 0 {gfx.rectf(x - 8, top, 7, 3, 0xffc060)}
			if g.side < 0 {gfx.rectf(x + 3 * BX + 1, top, 7, 3, 0xffc060)}
		}
	} else {
		gfx.rectf(x - 2, y - 3, 6, 6, TEXT)
		if g.lift < 0 {gfx.rectf(x, y + 4, 2, 5, 0xff9040)}
		if g.lift > 0 {gfx.rectf(x, y - 9, 2, 5, 0xff9040)}
		if g.side > 0 {gfx.rectf(x - 8, y - 1, 5, 2, 0xffc060)}
		if g.side < 0 {gfx.rectf(x + 5, y - 1, 5, 2, 0xffc060)}
	}
	if app.note_t > 0 {gfx.text_c(W / 2 + 60, 22, "THE BAY IS IN VIEW. DOWN THE SHAFT!", GOLD)}
}

pad :: proc(x, y, w, h: int, s: string, i: int) {
	on := app.keys[i] || app.pad == i
	gfx.rect(x, y, w, h, on ? GOLD : BTN)
	gfx.frame(x, y, w, h, TEXT)
	gfx.text_c(x + w / 2, y + h / 2 - 4, s, on ? INK : TEXT)
	gfx.zone(x, y, w, h, ID_PAD + i)
}

meter :: proc(x, y: int, label: string, v, limit: f32, plus, minus: string, scale: f32) {
	n := int(math.floor(abs(v) * scale))
	gfx.text(x, y, label, DIM)
	gfx.text(x, y + 13, fmt.tprintf("%d", n), abs(v) < limit ? GREEN : RED, 2)
	gfx.text(x + 56, y + 17, n == 0 ? "" : v > 0 ? plus : minus, TEXT)
}

draw_panel :: proc() {
	g := &app.g
	gfx.rect(0, VIEW, W, H - VIEW, BG)
	gfx.rect(0, VIEW, W, 2, 0x505878)
	y := VIEW + 12
	if g.mission == .Moon {
		meter(12, y, "FALLING", g.v.y, game.SOFT, "DOWN", "UP", 10)
		meter(140, y, "ACROSS", g.v.x, game.SOFT, "RIGHT", "LEFT", 10)
		gfx.text(268, y, "ALTITUDE", DIM)
		gfx.text(268, y + 13, fmt.tprintf("%d", int(game.height(g))), TEXT, 2)
		gfx.text(362, y, "FUEL", DIM)
		gfx.rect(362, y + 14, 138, 12, BTN)
		gfx.rect(362, y + 14, int(138 * g.fuel / game.FUEL), 12, g.fuel < 4000 ? RED : GREEN)
		gfx.text(12, y + 44, "THRUST (UP AND DOWN, OR 1 TO 7). 3 HOLDS THE SHIP UP.", TEXT)
		for i in 0 ..< 7 {
			x := 12 + i * 40
			on := i < g.thrust
			gfx.rect(x, y + 58, 36, 38, on ? (i < 3 ? GOLD : 0xff9040) : u32(BTN))
			gfx.frame(x, y + 58, 36, 38, i == 2 ? GREEN : TEXT)
			gfx.text_c(x + 18, y + 73, fmt.tprintf("%d", i + 1), on ? INK : TEXT)
			gfx.zone(x, y + 58, 40, 38, ID_THRUST + i)
		}
		pad(310, y + 58, 90, 38, "LEFT", 0)
		pad(410, y + 58, 90, 38, "RIGHT", 1)
		gfx.text(12, y + 108, "LAND ON THE GOLD SPOT, BOTH SPEEDS UNDER 10. MORE THRUST", DIM)
		gfx.text(12, y + 122, "ALSO PUSHES HARDER SIDEWAYS.", DIM)
	} else {
		meter(12, y, "DOWN", g.v.y, game.SLOW.y, "DOWN", "UP", 100)
		meter(140, y, "ACROSS", g.v.x, game.SLOW.x, "RIGHT", "LEFT", 100)
		gfx.text(268, y, "OXYGEN", DIM)
		gfx.text(268, y + 13, fmt.tprintf("%d", int(g.air)), g.air < 20 ? RED : TEXT, 2)
		if g.air < 20 {gfx.text(320, y + 17, "LOW!", RED)}
		gfx.text(400, y, "RANK", DIM)
		gfx.text(400, y + 15, game.RANKS[g.rank - 1], GOLD)
		gfx.text(12, y + 40, "THERE IS NO GRAVITY. ARROWS PUSH THE SHIP THAT WAY.", TEXT)
		pad(12, y + 54, 118, 44, "LEFT", 0)
		pad(136, y + 54, 118, 44, "RIGHT", 1)
		pad(260, y + 54, 118, 44, "UP", 2)
		pad(384, y + 54, 118, 44, "DOWN", 3)
		gfx.text(12, y + 108, g.near ? "DOWN THE SHAFT TO THE BAY. UNDER 500 DOWN, 300 ACROSS." : "OVER THE MOUNTAINS AND INTO THE GOLD CLEFT.", DIM)
	}
	if g.end == .None {gfx.button(W - 144, 458, "PAUSE (P)", ID_PAUSE, TEXT, BTN)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.screen == .Title {
		draw_title()
		return
	}
	g := &app.g
	if g.mission == .Moon {draw_moon()} else {draw_port()}
	draw_panel()
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
	if app.paused {
		gfx.rect(W / 2 - 80, 120, 160, 30, INK)
		gfx.text_c(W / 2, 128, "PAUSED", GOLD, 2)
	}
	if g.end == .None || app.over_t < 0.9 {return}
	a, b := "", ""
	switch g.end {
	case .None:
	case .Landed:
		a = g.mission == .Moon ? "THE EAGLE HAS LANDED!" : "YOU HAVE LANDED!"
		b = fmt.tprintf(g.mission == .Moon ? "YOUR RATING AS A PILOT IS %d.%s" : "%d POINTS.%s", game.score(g), app.record ? " THE BEST HERE!" : "")
	case .Fast:
		a = "TOO FAST!"
		b = "THE RIGHT PLACE, AT THE WRONG SPEED."
	case .Missed:
		a = "YOU CRASHED!"
		b = g.mission == .Moon ? "THERE GO FIFTY MILLION DOLLARS." : "THE MOUNTAINS ARE HARDER THAN THE SHIP."
	case .No_Air:
		a = "NO OXYGEN LEFT!"
		b = "THE SHIP FLIES ON WITHOUT YOU."
	}
	gfx.rect(56, 66, 400, 92, INK)
	gfx.frame(56, 66, 400, 92, g.end == .Landed ? GREEN : RED)
	gfx.text_c(W / 2, 78, a, g.end == .Landed ? GREEN : RED, 2)
	gfx.text_c(W / 2, 104, b, TEXT)
	if g.mission == .Moon {
		gfx.button(76, 130, "NEW MOON (ENTER)", ID_NEW, INK, GOLD)
		gfx.button(236, 130, "THIS MOON AGAIN (R)", ID_AGAIN, TEXT, BTN)
	} else {
		gfx.button(W / 2 - 60, 130, "AGAIN (ENTER)", ID_NEW, INK, GOLD)
	}
}

draw_title :: proc() {
	stars(130)
	for x in 0 ..< 128 {
		y := 112 + int(math.sin(f32(x) * 0.11) * 8 + math.sin(f32(x) * 0.31) * 4)
		gfx.rect(x * 4, y, 4, 140 - y, app.mission == .Moon ? MOON : ROCK)
	}
	eagle(440, 60 + math.sin(app.t * 1.2) * 12, 2)
	gfx.rectf(437, 68 + math.sin(app.t * 1.2) * 12, 6, 8 + f32(int(app.t * 20) % 3) * 3, 0xff9040)
	gfx.text_c(W / 2 - 40, 30, "MOONLANDING", GOLD, 3)
	x := 40
	for s, i in ([2]string{"THE MOON", "EARTH-PORT II"}) {
		on := int(app.mission) == i
		x += gfx.button(x, 156, s, ID_MISSION + i, on ? INK : TEXT, on ? GOLD : BTN) + 12
	}
	gfx.text(x, 160, "MISSION (M)", DIM)
	MOONS := [4]string {
		"YOU COMMAND THE EAGLE. BRING IT DOWN ON THE LANDING SPOT",
		"WITH BOTH SPEEDS UNDER TEN. THRUST 3 HOLDS IT UP AGAINST",
		"GRAVITY, LESS LETS IT FALL AND MORE LIFTS IT.",
		"THE SMALLER THE SPOT, THE HIGHER YOUR RATING.",
	}
	PORTS := [4]string {
		"FIND THE PORT IN THE MOUNTAINS OF A PLANET WITH NO PULL.",
		"THE SHIP KEEPS THE SPEED IT HAS UNTIL YOU PUSH IT.",
		"FROM THE CLEFT, GO DOWN THE SHAFT TO THE LANDING BAY.",
		"A HIGHER RANK STARTS FASTER, WITH LESS OXYGEN.",
	}
	for l, i in (app.mission == .Moon ? MOONS : PORTS) {gfx.text(28, 188 + i * 15, l, TEXT)}
	if app.mission == .Moon {
		gfx.text(28, 268, "LANDING SPOT (1 TO 5)", DIM)
		x = 210
		for s, i in game.SIZES {
			on := app.size == i
			x += gfx.button(x, 264, fmt.tprintf("%d", s), ID_SIZE + i, on ? INK : TEXT, on ? GOLD : BTN) + 10
		}
	} else {
		gfx.text(28, 262, "YOUR RANK (1 TO 6)", DIM)
		x = 28
		for s, i in game.RANKS {
			on := app.rank == i + 1
			x += gfx.button(x, 278, s, ID_RANK + i, on ? INK : TEXT, on ? GOLD : BTN) + 6
		}
	}
	if b := slot()^; b > 0 {gfx.text_c(W / 2, 308, fmt.tprintf("BEST HERE: %d", b), GREEN)}
	gfx.button(W / 2 - 104, 336, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"MOONLANDING\" BY HERB SANDY AND \"EARTH-PORT II\"", DIM)
	gfx.text_c(W / 2, 446, "BY PHILLIP CASE (SOFTSIDE, OCTOBER 1980).", DIM)
}
