#+build js
package main

// Spacelander's page: the hills, a view that closes in near a pad, and three engines. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SKY :: 0x080818
TEXT :: 0xe8ecf4
DIM :: 0x8890b0
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x283058
INK :: 0x101018
GOOD :: 0x70e090
BAD :: 0xff6858
TOP :: 40
LOW :: 422 // the end of the view
WIDEST :: f32(W) / game.WIDE
CLOSE :: f32(8.4)

App :: struct {
	playing: bool,
	own:     bool, // the magazine's planet
	g:       game.Game,
	keys:    [3]bool,
	hands:   [3]bool,
	zoom:    f32, // 0 far, 1 close
	pad:     int, // the one the view closes in on
	t:       f32,
	hum:     f32,
	say:     string,
	words:   [64]u8,
	tint:    u32,
	best:    [2]int,
	record:  bool,
	rest:    f32,
	bx, by:  f32, // where it broke
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_PUSH :: 10
ID_OWN :: 20

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

main :: proc() {
	app.best = {stored("best0"), stored("best1")}
	app.own = stored("dealt") == 0
	game.start(&app.g, 1, true)
}

play :: proc() {
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9), app.own)
	app.playing, app.record = true, false
	app.keys, app.hands, app.zoom = {}, {}, 0
	app.say = ""
	gfx.store_set("dealt", app.own ? "0" : "1")
	for f, i in ([5]f32{262, 330, 392, 523, 392}) {gfx.tone(f, 110, .Triangle, 0.1, f32(i) * 110)}
}

heard :: proc(e: game.Events) {
	g := &app.g
	if .Landed in e {
		p := g.pads[g.last]
		app.tint = GOOD
		app.say = .Set in e ? fmt.bprintf(app.words[:], "%d, AND %d FOR ALL FOUR PADS!", p.pays, game.SET) : .Fuel in e ? fmt.bprintf(app.words[:], "FUEL: THE TANK HOLDS %d", int(g.fuel)) : fmt.bprintf(app.words[:], "LANDED: %d POINTS", p.pays)
		for f, i in ([6]f32{392, 523, 659, 784, 659, 784}) {gfx.tone(f, 100, .Square, 0.05, f32(i) * 100)}
		if .Set in e {for i in 0 ..< 8 {gfx.tone(800 + f32(i) * 90, 70, .Triangle, 0.08, 640 + f32(i) * 70)}}
	}
	if .Crashed in e {
		app.bx, app.by = g.x, g.y
		app.tint = BAD
		app.say = g.fuel > 0 ? fmt.bprintf(app.words[:], "CRASHED. %d FUEL LOST.", game.CRASH) : "CRASHED, AND THE TANK IS EMPTY."
		gfx.noise(900, 0.2)
		for i in 0 ..< 6 {gfx.tone(160 - f32(i) * 20, 110, .Saw, 0.07, f32(i) * 90)}
	}
	if .Low in e {gfx.tone(880, 120, .Square, 0.05); gfx.tone(660, 160, .Square, 0.05, 140)}
	if .Dry in e {for i in 0 ..< 4 {gfx.tone(440 - f32(i) * 90, 120, .Saw, 0.05, f32(i) * 120)}}
	if .Over in e {
		app.rest = 0.6
		k := app.own ? 0 : 1
		if g.score > app.best[k] {app.best[k] = g.score; app.record = true; gfx.store_set(fmt.tprintf("best%d", k), fmt.tprintf("%d", g.score))}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	g := &app.g
	if app.playing {
		for i in 0 ..< 3 {g.push[i] = app.keys[i] || app.hands[i]}
		left := d * game.RATE
		for left > 0 {
			s := min(left, 0.25)
			e := game.tick(g, s)
			heard(e)
			left -= s
		}
		// engines
		app.hum -= d
		if app.hum <= 0 && g.phase == .Fly && g.fuel > 0 && g.push != {} {
			app.hum = 0.06
			if g.push[1] {gfx.noise(80, 0.07); gfx.tone(70, 70, .Saw, 0.04)} else {gfx.noise(50, 0.03)}
		}
		near := -1
		for p, i in g.pads {
			dx := away(g.x, (p.a + p.b) / 2)
			if abs(dx) < (app.pad == i && app.zoom > 0.1 ? f32(18) : 13) && g.y > p.y - 30 && g.phase != .Ready {near = i}
		}
		if near >= 0 && (app.zoom < 0.05 || near == app.pad) {app.pad = near; app.zoom = min(app.zoom + d * 1.4, 1)} else {app.zoom = max(app.zoom - d * 1.8, 0)}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

away :: proc(x, from: f32) -> f32 {
	d := x - from
	if d > game.WIDE / 2 {d -= game.WIDE}
	if d < -game.WIDE / 2 {d += game.WIDE}
	return d
}

onward :: proc() {
	if !app.playing || app.g.phase == .Over && app.rest <= 0 {play()}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	switch c {
	case gfx.KEY_LEFT, 'A': app.keys[0] = down != 0
	case gfx.KEY_UP, 'W', gfx.KEY_SPACE: app.keys[1] = down != 0
	case gfx.KEY_RIGHT, 'D': app.keys[2] = down != 0
	}
	if down != 1 {return}
	switch c {
	case gfx.KEY_ENTER: onward()
	case gfx.KEY_ESCAPE: app.playing = false
	case '1': if !app.playing {app.own = true}
	case '2': if !app.playing {app.own = false}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	id := gfx.hit(x, y)
	if kind == 2 {
		if id >= ID_PUSH && id < ID_PUSH + 3 {app.hands[id - ID_PUSH] = false} else {app.hands = {}}
		return
	}
	if kind != 0 {return}
	switch id {
	case ID_PLAY: onward()
	case ID_MENU: app.playing = false
	case ID_OWN, ID_OWN + 1: app.own = id == ID_OWN
	case ID_PUSH ..< ID_PUSH + 3: app.hands[id - ID_PUSH] = true
	}
}

// ---- drawing ----

View :: struct {s, x, y: f32} // pixels a unit, and what is in the middle

view :: proc() -> View {
	k := app.zoom * app.zoom * (3 - 2 * app.zoom)
	p := app.g.pads[app.pad]
	mid := (p.a + p.b) / 2
	s := WIDEST * math.pow(CLOSE / WIDEST, k)
	// the far view ends at the bottom of the world
	half := f32(LOW - TOP) / 2
	far := 82 - half / WIDEST
	near := p.y + 5 - half / CLOSE
	return {s, 80 + (mid - 80) * k, far + (near - far) * k}
}

sx :: proc(v: View, x: f32) -> f32 {return W / 2 + away(x, v.x) * v.s}
sy :: proc(v: View, y: f32) -> f32 {return f32(TOP + LOW) / 2 + (y - v.y) * v.s}

box :: proc(x, y, w, h: f32, c: u32) {
	// kept inside the view
	a, b := max(y, TOP), min(y + h, LOW)
	if b > a {gfx.rectf(x, a, w, b - a, c)}
}

planet :: proc(g: ^game.Game, v: View) {
	box(0, TOP, W, LOW - TOP, SKY)
	for i in 0 ..< 70 {
		x, y := f32((i * 211) % W), f32(TOP + (i * 137) % 300)
		box(x, y, 1 + f32(i % 7 / 6), 1 + f32(i % 7 / 6), (int(app.t * 2) + i) % 9 == 0 ? 0x505878 : 0xa0a8c8)
	}
	for r in 0 ..< 10 {w := math.sqrt(f32(100 - r * r)) * 2.4; box(92 - w, 100 - f32(r) * 2.4, w * 2, 2.5, 0x3868b0); box(92 - w, 100 + f32(r) * 2.4, w * 2, 2.5, 0x3868b0)}
	box(80, 88, 16, 6, 0x58a060); box(88, 94, 18, 10, 0x58a060); box(76, 110, 12, 6, 0x58a060); box(98, 84, 10, 3, 0xd0e0f0)
	for px := 0; px < W; px += 2 {
		x := v.x + (f32(px) + 1 - W / 2) / v.s
		y := game.ground(g, x)
		// a farther range behind
		back := 46 + 8 * math.sin(x * 0.157) + 5 * math.sin(x * 0.353 + 1)
		b := sy(v, back)
		box(f32(px), b, 2, LOW - b, 0x1c2040)
		top := sy(v, y)
		box(f32(px), top, 2, LOW - top, 0x6c4c40)
		box(f32(px), top, 2, 2 + v.s * 0.3, 0xc09070)
		k := int(math.floor(x * 1.5))
		if (k * 7919) % 5 == 0 {box(f32(px), top + v.s * (3 + f32((k * 31) % 11)), 2, v.s * 0.7, 0x583c34)}
	}
	for p, i in g.pads {
		x, y := sx(v, p.a), sy(v, p.y)
		w := (p.b - p.a) * v.s
		c := p.pays == 0 ? u32(0x50c8ff) : g.lit[i] ? u32(GOLD) : u32(GOOD)
		box(x, y, w, 2 + v.s * 0.4, c)
		big := v.s > 6 ? 2 : 1
		label := p.pays == 0 ? (big == 2 ? "FUEL" : "F") : big == 2 ? fmt.tprintf("%d", p.pays) : fmt.tprintf("%d", p.pays / 100)
		ty := int(y + v.s * 1.1)
		if ty < LOW - 8 * big {gfx.text_c(int(x + w / 2), ty, label, c, big)}
	}
}

ship :: proc(g: ^game.Game, v: View) {
	x, y, u := sx(v, g.x), sy(v, g.y), v.s
	if y < TOP + 2 {return}
	if g.phase == .Wreck {
		k := (26 - g.wait) / 26
		for i in 0 ..< 26 {
			a := f32(i) * 2.4
			r := k * (4 + f32(i * 7 % 9)) * u
			size := max(u * 0.7 * (1 - k), 1)
			box(x + math.cos(a) * r, y - u * 2 - math.sin(a) * r + k * k * u * 6, size, size, i % 3 == 0 ? BAD : i % 3 == 1 ? GOLD : 0xc8ccd8)
		}
		return
	}
	// fire below, and to the side it pushes away from
	if g.phase == .Fly && g.fuel > 0 {
		f := 1 + 0.5 * math.sin(app.t * 50)
		if g.push[1] {box(x - u * 0.8, y - u * 1.1, u * 1.6, u * 1.6 * f, GOLD); box(x - u * 0.4, y - u * 1.1, u * 0.8, u * 2.4 * f, BAD)}
		if g.push[0] {box(x + u * 1.6, y - u * 2.7, u * 1.4 * f, u * 0.6, GOLD)}
		if g.push[2] {box(x - u * 1.6 - u * 1.4 * f, y - u * 2.7, u * 1.4 * f, u * 0.6, GOLD)}
	}
	box(x - u * 0.7, y - u * 4.6, u * 1.4, u * 0.9, 0x80d0f0) // the dome
	box(x - u * 1.2, y - u * 3.8, u * 2.4, u * 0.6, 0xe0e4f0)
	box(x - u * 1.7, y - u * 3.2, u * 3.4, u * 1.1, 0xb8c0d4)
	box(x - u * 1.2, y - u * 2.1, u * 2.4, u * 0.7, 0x8088a8)
	for k in ([2]f32{-1, 1}) {
		box(x + k * u * 1.2 - u * 0.15, y - u * 1.5, u * 0.3, u * 1.2, 0xe0e4f0)
		box(x + k * u * 1.35 - u * 0.4, y - u * 0.35, u * 0.8, u * 0.35, 0xe0e4f0)
	}
	if g.phase == .Down {
		p := clamp((30 - g.wait) / 12, 0, 1)
		box(x + u * 2.6, y - u * 4 * p, u * 0.25, u * 4 * p, WHITE)
		if p == 1 {box(x + u * 2.8, y - u * 4, u * 2, u * 1.3, int(app.t * 6) % 2 == 0 ? GOLD : BAD)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(INK)
	g := &app.g
	v := view()
	planet(g, v)
	if !app.playing {title(); return}
	ship(g, v)
	// the board
	gfx.text(8, 6, "SCORE", DIM); gfx.text(8, 18, fmt.tprintf("%d", g.score), WHITE, 2)
	gfx.text(120, 6, fmt.tprintf("FUEL %d", int(g.fuel)), g.fuel < 300 ? (int(app.t * 4) % 2 == 0 ? BAD : TEXT) : TEXT)
	gfx.rect(120, 20, 150, 10, 0x282c40)
	gfx.rect(120, 20, int(g.fuel / 10), 10, g.fuel < 300 ? BAD : 0x50c8ff)
	sp := game.down(g)
	gfx.text(288, 6, "FALLING", DIM)
	if g.phase == .Fly {
		// the bar's middle mark is the fastest a landing may be
		gfx.rect(288, 20, 80, 10, 0x282c40)
		gfx.rect(288, 20, int(clamp(sp / (2 * game.SOFT), 0, 1) * 80), 10, sp >= game.SOFT ? BAD : GOOD)
		gfx.rect(327, 17, 2, 16, WHITE)
	}
	gfx.text(384, 6, "PADS", DIM)
	for p, i in ([4]int{100, 200, 300, 900}) {
		on := false
		for q, k in g.pads {on ||= q.pays == p && g.lit[k]}
		gfx.text(384 + i * 16, 20, fmt.tprintf("%d", p / 100), on ? GOLD : 0x505878)
	}
	gfx.button(W - 48, 12, "MENU", ID_MENU, TEXT, BTN)
	if g.phase == .Down || g.phase == .Wreck {
		gfx.rect(W / 2 - 150, 56, 300, 28, INK)
		gfx.text_c(W / 2, 66, app.say, app.tint)
	}
	if g.phase == .Ready && g.fuel <= 0 {gfx.text_c(W / 2, 66, "NO FUEL", BAD)}
	names := [3]string{"LEFT", "UP", "RIGHT"}
	for n, i in names {
		x := 8 + i * 168
		on := g.push[i] && g.fuel > 0
		gfx.rect(x, 430, 160, 44, on ? GOLD : BTN)
		gfx.text_c(x + 80, 448, n, on ? INK : TEXT)
		gfx.zone(x, 424, 160, 56, ID_PUSH + i)
	}
	if g.phase == .Over {
		gfx.rect(66, 120, 380, 150, INK)
		gfx.frame(66, 120, 380, 150, GOLD)
		gfx.text_c(W / 2, 134, fmt.tprintf("%d POINTS", g.score), WHITE, 2)
		n := 0
		for l in g.landed {n += l}
		gfx.text_c(W / 2, 162, fmt.tprintf("%d %s, %d OF THEM FOR FUEL. %d %s.", n, n == 1 ? "LANDING" : "LANDINGS", g.refuels, g.crashes, g.crashes == 1 ? "CRASH" : "CRASHES"), TEXT)
		gfx.text_c(W / 2, 182, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST HERE IS %d.", app.best[app.own ? 0 : 1]), app.record ? GOLD : DIM)
		gfx.rect(W / 2 - 90, 212, 180, 36, GOLD)
		gfx.text_c(W / 2, 226, "AGAIN (ENTER)", INK)
		gfx.zone(W / 2 - 90, 212, 180, 36, ID_PLAY)
	}
}

title :: proc() {
	gfx.rect(20, 46, 472, 190, INK)
	gfx.text_c(W / 2, 10, "SPACELANDER", GOLD, 3)
	lines := [?]string {
		"FIVE PADS, ONE TANK OF FUEL. PUSH UP, LEFT OR RIGHT",
		"AND SET BOTH LEGS ON A PAD, GENTLY: THE FALLING BAR",
		"MUST BE GREEN.",
		"",
		"THE PADS PAY 100, 200, 300 AND 900, AND ALL FOUR",
		"TOGETHER, IN ANY ORDER, 2,500 MORE. THE BLUE PAD",
		"FILLS THE TANK, A LITTLE LESS EACH TIME.",
		"",
		"UP BURNS TWICE WHAT A SIDE DOES. A CRASH COSTS 300.",
		"THE PLANET IS ROUND: LEAVE ON ONE SIDE, ARRIVE ON",
		"THE OTHER. IT IS OVER WHEN THE TANK IS EMPTY.",
	}
	for l, i in lines {gfx.text(48, 56 + i * 16, l, TEXT)}
	names := [2]string{"1 THE PLANET OF 1981", "2 ONE NEVER SEEN BEFORE"}
	gfx.rect(0, 380, W, 100, INK)
	for n, i in names {
		on := app.own == (i == 0)
		gfx.rect(8 + i * 252, 386, 244, 28, on ? GOLD : BTN)
		gfx.text_c(8 + i * 252 + 122, 396, n, on ? INK : TEXT)
		gfx.zone(8 + i * 252, 386, 244, 28, ID_OWN + i)
	}
	gfx.rect(8, 420, 496, 32, WHITE)
	best := app.best[app.own ? 0 : 1]
	gfx.text_c(W / 2, 432, best > 0 ? fmt.tprintf("LIFT OFF (ENTER). YOUR BEST: %d.", best) : "LIFT OFF (ENTER)", INK)
	gfx.zone(8, 420, 496, 32, ID_PLAY)
	gfx.text_c(W / 2, 462, "ARROWS OR WAD. AFTER JACK AND BOB WIENER (SOFTSIDE, JULY 1981).", DIM)
}
