#+build js
package main

// Belcrest's page: space, two ships drawn in lines, and four buttons to hold. Two fingers work at once: the shim
// does not say which finger moved, so a button is let go by where the finger leaves. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
S :: 1.8
OX :: 4
OY :: 40
FW :: 504
FH :: 279

BG :: 0x080a14
SPACE :: 0x000004
TEXT :: 0xdce4f4
DIM :: 0x8088a8
GOLD :: 0xf6c040
WHITE :: 0xffffff
BTN :: 0x202848
INK :: 0x080a14
MINE :: 0x70e0a0
THEIRS :: 0xf07060

NAME := [game.Level]string{.Easy = "EASY", .Listing = "AS LISTED", .Hard = "HARD"}

Hold :: enum u8 {Left, Right, Thrust, Fire}
LABEL := [Hold]string{.Left = "LEFT", .Right = "RIGHT", .Thrust = "THRUST", .Fire = "FIRE"}
PLACE := [Hold][2]int{.Left = {8, 352}, .Right = {112, 352}, .Thrust = {300, 352}, .Fire = {404, 352}}
BW :: 100
BH :: 92

Bit :: struct {
	at, v: [2]f32,
	left:  f32,
	col:   u32,
}

App :: struct {
	playing: bool,
	level:   game.Level,
	g:       game.Game,
	key:     [Hold]bool,
	finger:  [Hold]bool,
	bits:    [48]Bit,
	hum:     f32,
	rest:    f32,
	t:       f32,
	tally:   [game.Level][2]int,
	best:    [game.Level]int, // the widest margin
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_LEVEL :: 10

main :: proc() {
	buf: [16]u8
	num :: proc(key: string, buf: []u8) -> int {
		if v, ok := gfx.store_get(key, buf); ok {
			if n, nok := strconv.parse_int(v); nok {return n}
		}
		return 0
	}
	for l in game.Level {
		for i in 0 ..< 2 {app.tally[l][i] = num(fmt.tprintf("tally%d-%d", int(l), i), buf[:])}
		app.best[l] = num(fmt.tprintf("best%d", int(l)), buf[:])
	}
	app.level = game.Level(clamp(num("level", buf[:]), 0, 2))
}

play :: proc() {
	game.start(&app.g, app.level, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing = true
	app.key, app.finger, app.bits = {}, {}, {}
	gfx.store_set("level", fmt.tprintf("%d", int(app.level)))
	for f, i in ([3]f32{330, 440, 330}) {gfx.tone(f, 110, .Square, 0.05, f32(i) * 120)}
}

burst :: proc(at: [2]f32, col: u32) {
	n := 0
	for &b in app.bits {
		if b.left > 0 {continue}
		a := f32(gfx.random()) * 6.283
		b = {at, game.heading(a) * (10 + f32(gfx.random()) * 40), 0.5 + f32(gfx.random()) * 0.6, col}
		n += 1
		if n == 20 {return}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	g := &app.g
	if app.playing {
		on: [Hold]bool
		for h in Hold {on[h] = app.key[h] || app.finger[h]}
		pirate, ship := g.pirate, g.at
		e: game.Events
		for left := d; left > 0; left -= 1.0 / 60 {e += game.step(g, {on[.Left], on[.Right], on[.Thrust], on[.Fire]}, min(left, 1.0 / 60))}
		if on[.Thrust] && !g.over && g.spin <= 0 {
			app.hum -= d
			if app.hum <= 0 {gfx.noise(90, 0.03); app.hum = 0.08}
		}
		if .Fired in e {gfx.tone(760, 70, .Square, 0.05); gfx.tone(520, 60, .Square, 0.04, 60)}
		if .Answered in e {gfx.tone(240, 100, .Saw, 0.05)}
		if .Hit in e {
			burst(pirate, THEIRS)
			gfx.noise(320, 0.14)
			gfx.tone(660, 90, .Triangle, 0.09)
			gfx.tone(990, 160, .Triangle, 0.09, 90)
		}
		if .Struck in e {
			burst(ship, MINE)
			gfx.noise(420, 0.16)
			gfx.tone(160, 300, .Saw, 0.06)
		}
		if .Over in e {finish()}
		for &b in app.bits {
			if b.left <= 0 {continue}
			b.left -= d
			b.at = game.wrap(b.at + b.v * d)
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

finish :: proc() {
	g := &app.g
	app.rest = 1
	m := g.score[0] - g.score[1]
	if m != 0 {
		i := m > 0 ? 0 : 1
		app.tally[g.level][i] += 1
		gfx.store_set(fmt.tprintf("tally%d-%d", int(g.level), i), fmt.tprintf("%d", app.tally[g.level][i]))
	}
	if m > app.best[g.level] {
		app.best[g.level] = m
		gfx.store_set(fmt.tprintf("best%d", int(g.level)), fmt.tprintf("%d", m))
	}
	for i in 0 ..< 5 {gfx.tone(m > 0 ? 392 + f32(i) * 98 : 392 - f32(i) * 49, 140, .Square, 0.05, 200 + f32(i) * 130)}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	on := down != 0
	switch int(code) {
	case gfx.KEY_LEFT, 'A', '1':
		app.key[.Left] = on
	case gfx.KEY_RIGHT, 'D', '2':
		app.key[.Right] = on
	case gfx.KEY_UP, 'W', '3':
		app.key[.Thrust] = on
	case gfx.KEY_SPACE:
		app.key[.Fire] = on
	}
	if down != 1 {return}
	switch c := int(code); c {
	case '1' ..= '3':
		if !app.playing {app.level = game.Level(c - '1')}
	case gfx.KEY_ENTER:
		if !app.playing || app.g.over && app.rest <= 0 {play()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

inside :: proc(h: Hold, x, y: f32) -> bool {
	p := PLACE[h]
	return x >= f32(p.x) - 2 && x < f32(p.x + BW) + 2 && y >= f32(p.y) - 14 && y < f32(p.y + BH) + 14
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if app.playing && !app.g.over {
		at: Hold
		found := false
		for h in Hold {if inside(h, x, y) {at, found = h, true}}
		switch kind {
		case 0:
			if found {app.finger[at] = true; return}
		case 1:
			// a thumb that slides from one of a pair to the other
			if found {
				other := Hold(int(at) ~ 1)
				if app.finger[other] && at <= .Right {app.finger[other], app.finger[at] = false, true}
			}
			return
		case 2:
			if found {app.finger[at] = false} else {app.finger = {}}
			return
		}
	}
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = game.Level(id - ID_LEVEL)
	}
}

// ---- drawing ----

line :: proc(a, b: [2]f32, col: u32, size: f32 = 2) {
	d := b - a
	n := int(max(abs(d.x), abs(d.y)) / 1.2) + 1
	for i in 0 ..= n {
		p := a + d * f32(i) / f32(n)
		if p.x < OX || p.y < OY || p.x > OX + FW - 2 || p.y > OY + FH - 2 {continue}
		gfx.rectf(p.x, p.y, size, size, col)
	}
}

to_page :: proc(p: [2]f32) -> [2]f32 {return {OX + p.x * S, OY + p.y * S}}

ship :: proc(at: [2]f32, angle: f32, col: u32, flame: bool, k: f32 = 1) {
	f := game.heading(angle)
	r := [2]f32{-f.y, f.x}
	p := to_page(at)
	nose, l, rr, tail := p + f * 14 * k, p - f * 9 * k - r * 8 * k, p - f * 9 * k + r * 8 * k, p - f * 4 * k
	line(nose, l, col)
	line(nose, rr, col)
	line(l, tail, col)
	line(rr, tail, col)
	if flame {line(p - f * 7 * k, p - f * (12 + 7 * f32(int(app.t * 30) % 2)) * k, GOLD)}
}

saucer :: proc(at: [2]f32, col: u32, k: f32 = 1) {
	p := to_page(at)
	line(p + {-16, 1} * k, p + {16, 1} * k, col)
	line(p + {-16, 1} * k, p + {-8, 7} * k, col)
	line(p + {-8, 7} * k, p + {8, 7} * k, col)
	line(p + {8, 7} * k, p + {16, 1} * k, col)
	line(p + {-16, 1} * k, p + {-7, -4} * k, col)
	line(p + {-7, -4} * k, p + {7, -4} * k, col)
	line(p + {7, -4} * k, p + {16, 1} * k, col)
	line(p + {-5, -4} * k, p + {-3, -9} * k, col)
	line(p + {-3, -9} * k, p + {3, -9} * k, col)
	line(p + {3, -9} * k, p + {5, -4} * k, col)
	x := f32(int(app.t * 8) % 5) * 6 - 12
	gfx.rectf(p.x + x * k, p.y + 2 * k, 2, 2, WHITE)
}

stars :: proc() {
	for i in 0 ..< 55 {
		x, y := (i * 5 + 5) % 280, (i * 67 + i * i * 13) % 155
		gfx.rectf(OX + f32(x) * S, OY + f32(y) * S, 1.5, 1.5, i % 4 == 0 ? 0xa0a8c8 : 0x50587c)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	gfx.text(8, 8, "BELCREST", DIM)
	gfx.text(8, 20, fmt.tprintf("%d", g.score[0]), MINE, 2)
	s := fmt.tprintf("%d", g.score[1])
	gfx.text(W - 8 - gfx.text_width("PIRATES"), 8, "PIRATES", DIM)
	gfx.text(W - 8 - gfx.text_width(s, 2), 20, s, THEIRS, 2)
	gfx.text_c(W / 2, 14, fmt.tprintf("%d", int(g.time + 0.99)), g.time < 10 && !g.over ? GOLD : WHITE, 2)
	gfx.rect(OX, OY, FW, FH, SPACE)
	stars()
	// both ships also show across the edge they are leaving by
	for dy in -1 ..= 1 {
		for dx in -1 ..= 1 {
			o := [2]f32{f32(dx) * game.W, f32(dy) * game.H}
			near :: proc(p: [2]f32) -> bool {return p.x > -12 && p.x < game.W + 12 && p.y > -12 && p.y < game.H + 12}
			if p := g.at + o; near(p) && !(g.spin > 0 && int(app.t * 12) % 2 == 0) {ship(p, g.angle, MINE, (app.key[.Thrust] || app.finger[.Thrust]) && !g.over && g.spin <= 0)}
			if p := g.pirate + o; near(p) && !(g.hurt > 0 && int(app.t * 12) % 2 == 0) {saucer(p, THEIRS)}
		}
	}
	if g.mine.left > 0 {p := to_page(g.mine.at); gfx.rectf(p.x - 2, p.y - 2, 4, 4, WHITE)}
	if g.theirs.left > 0 {p := to_page(g.theirs.at); gfx.rectf(p.x - 2.5, p.y - 2.5, 5, 5, GOLD)}
	for b in app.bits {if b.left > 0 {p := to_page(b.at); gfx.rectf(p.x, p.y, 2, 2, b.col)}}
	// whatever stuck out past the field
	gfx.rect(0, OY, OX, FH, BG)
	gfx.rect(OX + FW, OY, W - OX - FW, FH, BG)
	if g.over {
		a, b := g.score[0], g.score[1]
		gfx.text_c(W / 2, 340, a > b ? "THE SYSTEM IS SAFE" : a < b ? "THE PIRATES WIN" : "A DRAW", a > b ? MINE : a < b ? THEIRS : TEXT, 2)
		if a > b {gfx.text_c(W / 2, 366, a - b >= app.best[g.level] ? fmt.tprintf("AHEAD BY %d, YOUR WIDEST MARGIN.", a - b) : fmt.tprintf("AHEAD BY %d. YOUR WIDEST: %d.", a - b, app.best[g.level]), TEXT)}
		gfx.button(W / 2 - 108, 392, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		gfx.text_c(W / 2, 328, "ARROWS TURN AND THRUST, SPACE FIRES. OR HOLD THE BUTTONS.", DIM)
		for h in Hold {
			p := PLACE[h]
			on := app.key[h] || app.finger[h]
			gfx.rect(p.x, p.y, BW, BH, on ? GOLD : BTN)
			gfx.text_c(p.x + BW / 2, p.y + BH / 2 - 4, LABEL[h], on ? INK : TEXT)
		}
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "BELCREST", GOLD, 5)
	gfx.rect(OX, 70, FW, 100, SPACE)
	for i in 0 ..< 30 {gfx.rect((i * 89 + 20) % 500, 72 + (i * 37) % 96, 2, 2, 0x50587c)}
	x := f32(int(app.t * 1000) % 9000) / 1000
	ship({60 + x * 6, 45}, 0.2 * (x - 4), MINE, int(app.t) % 3 != 0, 1.5)
	saucer({220 - x * 5, 45}, THEIRS, 1.5)
	lines := [?]string {
		"PIRATES FROM THE NEXT SECTOR! YOU COMMAND THE DEFENSE SHIP",
		"BELCREST. TURN, THRUST, AND FIRE A TORPEDO AT A TIME.",
		"",
		"NOTHING SLOWS YOU DOWN BUT THRUST THE OTHER WAY, AND THE",
		"EDGES OF SPACE ARE JOINED. TORPEDOES DO NOT GO FAR: CLOSE",
		"IN. MOST HITS IN NINETY SECONDS WINS.",
	}
	for l, i in lines {gfx.text(16, 184 + i * 15, l, TEXT)}
	x0 := 120
	for l in game.Level {
		on := app.level == l
		x0 += gfx.button(x0, 288, fmt.tprintf("%d %s", int(l) + 1, NAME[l]), ID_LEVEL + int(l), on ? INK : TEXT, on ? GOLD : BTN) + 10
	}
	gfx.button(W / 2 - 100, 324, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	n := app.tally[app.level]
	if n[0] + n[1] > 0 {gfx.text_c(W / 2, 372, fmt.tprintf("WON %d, LOST %d", n[0], n[1]), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"COMPUTER SPACE\" BY WILLIAM EDMUNDS", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JANUARY 1981).", DIM)
}
