#+build js
package main

// Bombardment's page: four stations and a ship in orbit, and the missiles coming up. Tap where the blast should be,
// or steer the crosshair. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x060a18
TEXT :: 0xe4ecf4
DIM :: 0x8098b0
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x20345c
INK :: 0x081018
GOOD :: 0x80e8b0
BAD :: 0xff7058
// The colors change with the round, as they did in the listing.
TRAIL := [5]u32{0xff6848, 0xf8a030, 0xe868d8, 0x70d8f0, 0xc8e060}
LAND := [5]u32{0x28583c, 0x584828, 0x483060, 0x204860, 0x50502c}

Bit :: struct {
	at, v: [2]f32,
	left:  f32,
	col:   u32,
}

App :: struct {
	playing: bool,
	g:       game.Game,
	cross:   [2]f32,
	key:     [4]bool, // left, right, up, down
	t:       f32,
	rest:    f32,
	best:    int,
	far:     int,
	record:  bool,
	bits:    [90]Bit,
	word:    string,
	word_t:  f32,
	shake:   f32,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

main :: proc() {app.best, app.far = stored("best"), stored("round")}

play :: proc() {
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record = true, false
	app.cross, app.bits, app.key = {W / 2, 240}, {}, {}
	app.word, app.word_t = "", 0
	for i in 0 ..< 3 {gfx.tone(330, 120, .Square, 0.05, f32(i) * 200)}
}

burst :: proc(at: [2]f32, col: u32, n: int, fast: f32) {
	k := 0
	for &b in app.bits {
		if b.left > 0 {continue}
		a := f32(gfx.random()) * 6.283
		b = {at, [2]f32{math.cos(a), math.sin(a)} * fast * (0.3 + f32(gfx.random())), 0.4 + f32(gfx.random()) * 0.7, col}
		k += 1
		if k == n {return}
	}
}

shoot :: proc(at: [2]f32) {
	e := game.fire(&app.g, at)
	if .Fired in e {gfx.tone(420, 50, .Saw, 0.05); gfx.tone(620, 60, .Saw, 0.04, 40)}
	if .Empty in e {gfx.tone(130, 70, .Square, 0.05)}
}

tell :: proc(s: string) {app.word, app.word_t = s, 1.6}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.word_t = max(app.word_t - d, 0)
	app.shake = max(app.shake - d, 0)
	g := &app.g
	if app.playing && g.phase != .Over {
		app.cross.x = clamp(app.cross.x + (f32(int(app.key[1])) - f32(int(app.key[0]))) * 330 * d, 6, W - 6)
		app.cross.y = clamp(app.cross.y + (f32(int(app.key[3])) - f32(int(app.key[2]))) * 330 * d, game.DECK + 24, game.BOTTOM - 6)
		old, base := g.missile, g.base
		e: game.Events
		for left := d; left > 0; left -= 1.0 / 60 {e += game.step(g, min(left, 1.0 / 60))}
		if .Burst in e {gfx.noise(280, 0.1)}
		if .Killed in e {
			for o, i in old {if o.on && !g.missile[i].on && o.at.y > game.DECK + 12 {burst(o.at, TRAIL[(g.round - 1) % 5], 9, 90)}}
			gfx.tone(660, 60, .Square, 0.05); gfx.tone(990, 70, .Square, 0.05, 50)
		}
		if .Split in e {tell("ONE HAS SPLIT!"); for i in 0 ..< 3 {gfx.tone(1200 - f32(i) * 200, 50, .Sine, 0.06, f32(i) * 50)}}
		if .Base_Lost in e {
			for b, i in base {if b && !g.base[i] {burst({game.TARGET[i], game.DECK}, GOLD, 30, 130)}}
			tell(game.standing(g) == 0 ? "THE LAST BASE IS GONE" : "A BASE IS LOST")
			app.shake = 0.4
			gfx.noise(800, 0.2); gfx.tone(70, 600, .Saw, 0.07)
		}
		if .Ship_Hit in e {
			burst({game.TARGET[game.SHIP], game.DECK}, GOOD, 24, 120)
			tell("YOUR SHIP IS HIT! NO MORE SHOTS THIS ROUND.")
			app.shake = 0.4
			gfx.noise(500, 0.16); gfx.tone(220, 300, .Square, 0.05)
		}
		if .Round_Over in e {for i in 0 ..< min(g.shots, 12) {gfx.tone(500 + f32(i) * 30, 40, .Triangle, 0.07, f32(i) * 70)}}
		if .Rebuilt in e {for i in 0 ..< 4 {gfx.tone(523 + f32(i) * 130, 90, .Triangle, 0.09, 900 + f32(i) * 90)}}
		if .Over in e {
			app.rest = 1
			if g.score > app.best {app.best, app.record = g.score, true; gfx.store_set("best", fmt.tprintf("%d", g.score))}
			if g.round > app.far {app.far = g.round; gfx.store_set("round", fmt.tprintf("%d", g.round))}
			for i in 0 ..< 6 {gfx.tone(360 - f32(i) * 40, 150, .Triangle, 0.1, 500 + f32(i) * 150)}
		}
	}
	for &b in app.bits {if b.left > 0 {b.left -= d; b.at += b.v * d}}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	on := down != 0
	c := int(code)
	switch c {
	case gfx.KEY_LEFT, 'A': app.key[0] = on
	case gfx.KEY_RIGHT, 'D': app.key[1] = on
	case gfx.KEY_UP, 'W': app.key[2] = on
	case gfx.KEY_DOWN, 'S': app.key[3] = on
	}
	if down != 1 {return}
	switch c {
	case gfx.KEY_SPACE: if app.playing {shoot(app.cross)}
	case gfx.KEY_ENTER: if !app.playing || app.g.phase == .Over && app.rest <= 0 {play()} else {shoot(app.cross)}
	case gfx.KEY_ESCAPE: app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	field := app.playing && app.g.phase != .Over && y > game.DECK + 14 && y < game.BOTTOM
	if kind == 1 && field {app.cross = {x, max(y, game.DECK + 24)}}
	if kind != 0 {return}
	switch gfx.hit(x, y) {
	case ID_PLAY: if !app.playing || app.rest <= 0 {play()}
	case ID_MENU: app.playing = false
	case: if field {app.cross = {x, max(y, game.DECK + 24)}; shoot(app.cross)}
	}
}

// ---- drawing ----

line :: proc(a, b: [2]f32, col: u32, size: f32, gap: f32 = 2) {
	d := b - a
	n := math.sqrt(d.x * d.x + d.y * d.y)
	for t: f32 = 0; t < n; t += gap {p := a + d * (t / n); gfx.rectf(p.x - size / 2, p.y - size / 2, size, size, col)}
}

disc :: proc(at: [2]f32, radius: f32, col: u32) {
	c, r := [2]f32{math.floor(at.x), math.floor(at.y)}, math.floor(radius)
	for y := -r; y < r; y += 2 {w := math.sqrt(max(r * r - y * y, 0)); gfx.rectf(c.x - w, c.y + y, w * 2, 2, col)}
}

station :: proc(x: f32, y: f32, up: bool) {
	if !up {
		for i in 0 ..< 7 {gfx.rectf(x - 16 + f32(i * 37 % 32), y - 8 + f32(i * 11 % 14), 4, 3, 0x384860)}
		return
	}
	gfx.rectf(x - 22, y - 7, 12, 11, 0x3868c0); gfx.rectf(x + 10, y - 7, 12, 11, 0x3868c0)
	gfx.rectf(x - 10, y - 3, 20, 3, 0xa0b0c0)
	gfx.rectf(x - 7, y - 12, 14, 18, 0xd8e0e8); gfx.rectf(x - 4, y + 6, 8, 4, 0xa0b0c0)
	for i in 0 ..< 3 {gfx.rectf(x - 4 + f32(i) * 3, y - 8, 2, 2, int(app.t * 2 + x + f32(i)) % 3 == 0 ? GOLD : 0x405878)}
}

ship :: proc(x, y: f32, live: bool) {
	col: u32 = live ? GOOD : 0x587068
	gfx.rectf(x - 14, y - 10, 28, 6, col); gfx.rectf(x - 9, y - 4, 18, 5, col); gfx.rectf(x - 4, y + 1, 8, 5, col); gfx.rectf(x - 1.5, y + 6, 3, 5, WHITE)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	for i in 0 ..< 60 {gfx.rectf(f32(i * 149 % W), f32(20 + i * 83 % 380), 1.5, 1.5, i % 4 == 0 ? 0x90a8d0 : 0x405070)}
	if !app.playing {draw_title(); return}
	g := &app.g
	hue := (g.round - 1) % 5
	// the planet they come from
	for i in 0 ..< 32 {
		x := f32(i) * 16
		h := 12 + 10 * math.sin(f32(i) / 31 * math.PI)
		gfx.rectf(x, game.BOTTOM + 14 - h, 16, h + 8, LAND[hue])
	}
	j := app.shake > 0 ? math.sin(app.t * 70) * app.shake * 8 : 0
	for b, i in g.base {station(game.TARGET[i] + j, game.DECK - 8, b)}
	ship(game.TARGET[game.SHIP] + j, game.DECK - 8, g.shots > 0)
	for m in g.missile {
		if !m.on || m.due > 0 {continue}
		line(m.from, m.at, TRAIL[hue], 1.5, 4)
		gfx.rectf(m.at.x - 2, m.at.y - 2, 4, 4, int(app.t * 10) % 2 == 0 ? WHITE : TRAIL[hue])
	}
	for &b in g.blast {
		if !b.on {continue}
		if b.wait > 0 {
			a := [2]f32{game.TARGET[game.SHIP], game.DECK}
			p := a + (b.at - a) * (1 - b.wait / max(b.fly, 0.01))
			line(a, p, 0x406858, 1, 6)
			gfx.rectf(p.x - 2, p.y - 2, 4, 4, GOOD)
			gfx.rectf(b.at.x - 4, b.at.y, 9, 1, DIM); gfx.rectf(b.at.x, b.at.y - 4, 1, 9, DIM)
			continue
		}
		r := game.girth(&b)
		disc(b.at, r, int(app.t * 16) % 2 == 0 ? 0xffe0a0 : 0xffa850)
		disc(b.at, r * 0.55, WHITE)
	}
	for b in app.bits {if b.left > 0 {gfx.rectf(b.at.x, b.at.y, 3, 3, b.col)}}
	if g.phase == .Fight {
		c := app.cross
		col: u32 = g.shots > 0 ? WHITE : BAD
		gfx.rectf(c.x - 9, c.y - 0.75, 6, 1.5, col); gfx.rectf(c.x + 3, c.y - 0.75, 6, 1.5, col)
		gfx.rectf(c.x - 0.75, c.y - 9, 1.5, 6, col); gfx.rectf(c.x - 0.75, c.y + 3, 1.5, 6, col)
	}
	gfx.rect(0, 0, W, 16, BG)
	gfx.text(6, 4, fmt.tprintf("SCORE %d", g.score), WHITE)
	gfx.text_c(W / 2, 4, fmt.tprintf("ROUND %d  X%d", g.round, game.value(g)), GOLD)
	s := fmt.tprintf("BEST %d", max(app.best, g.score))
	gfx.text(506 - gfx.text_width(s), 4, s, DIM)
	gfx.rect(0, 442, W, 38, INK)
	gfx.text(6, 448, "SHOTS", DIM)
	for i in 0 ..< game.SHOTS {gfx.rect(54 + i * 10, 446, 6, 11, i < g.shots ? GOOD : 0x203040)}
	gfx.text(6, 464, "TAP, CLICK, OR ARROWS AND SPACE. AIM AHEAD OF THEM.", DIM)
	gfx.button(W - 44, 446, "MENU", ID_MENU, TEXT, BTN)
	switch g.phase {
	case .Fight:
		if app.word_t > 0 {gfx.text_c(W / 2, 90, app.word, GOLD)}
	case .Count:
		gfx.rect(96, 150, 320, 120, 0x101c34); gfx.frame(96, 150, 320, 120, GOLD)
		gfx.text_c(W / 2, 162, fmt.tprintf("ROUND %d IS OVER", g.round), GOLD, 2)
		gfx.text(116, 192, fmt.tprintf("%d MISSILES STOPPED", g.killed), TEXT)
		gfx.text(116, 208, fmt.tprintf("%d SHOTS LEFT: %d", g.shots, g.pay_shots), TEXT)
		gfx.text(116, 224, fmt.tprintf("%d BASES STANDING: %d", game.standing(g) - g.rebuilt, g.pay_bases), TEXT)
		gfx.text(116, 246, g.rebuilt > 0 ? "A BASE HAS BEEN REBUILT!" : fmt.tprintf("NEXT REBUILDING AT %d.", (g.built + 1) * game.REBUILD), g.rebuilt > 0 ? GOOD : DIM)
	case .Over:
		gfx.rect(76, 150, 360, 150, 0x101c34); gfx.frame(76, 150, 360, 150, BAD)
		gfx.text_c(W / 2, 164, "THE BASES ARE GONE", BAD, 2)
		gfx.text_c(W / 2, 196, fmt.tprintf("%d POINTS IN %d ROUNDS.", g.score, g.round), WHITE)
		gfx.text_c(W / 2, 214, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d.", app.best), GOLD)
		gfx.rect(W / 2 - 100, 240, 200, 40, app.rest > 0 ? 0x384050 : GOLD)
		gfx.text_c(W / 2, 256, "AGAIN (ENTER)", INK)
		gfx.zone(W / 2 - 100, 240, 200, 40, ID_PLAY)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "BOMBARDMENT", GOLD, 5)
	for x in game.TARGET[:4] {station(x, 92, true)}
	ship(game.TARGET[game.SHIP], 92, true)
	u := math.mod(app.t, 3)
	a, b := [2]f32{120, 196}, [2]f32{330, 120}
	p := a + (b - a) * min(u / 2, 1)
	line(a, p, TRAIL[0], 1.5, 4)
	if u > 1.7 {r := 22 * math.sin((u - 1.7) / 1.3 * math.PI); disc(b, r, 0xffa850); disc(b, r * 0.55, WHITE)} else {gfx.rectf(p.x - 2, p.y - 2, 4, 4, WHITE)}
	lines := [?]string {
		"FOUR BASES AND YOUR SHIP HANG IN ORBIT, AND MISSILES CLIMB",
		"AT THEM FROM BELOW. SET OFF A BLAST IN A MISSILE'S WAY.",
		"",
		"FIFTEEN SHOTS A ROUND. SOME MISSILES SPLIT IN TWO OR THREE.",
		"A HIT ON YOUR SHIP COSTS THE SHOTS YOU HAVE LEFT.",
		"",
		"25 POINTS A MISSILE, 5 A SHOT LEFT, 100 A BASE STANDING,",
		"AND THE LATER THE ROUND, THE MORE IT ALL COUNTS.",
		"EVERY 5,000 POINTS REBUILD A BASE.",
	}
	for l, i in lines {gfx.text(8, 210 + i * 16, l, TEXT)}
	gfx.rect(W / 2 - 110, 366, 220, 40, GOLD)
	gfx.text_c(W / 2, 382, "DEFEND (ENTER)", INK)
	gfx.zone(W / 2 - 110, 366, 220, 40, ID_PLAY)
	if app.best > 0 {gfx.text_c(W / 2, 414, fmt.tprintf("YOUR BEST: %d POINTS. FARTHEST ROUND: %d.", app.best, app.far), GOLD)}
	gfx.text_c(W / 2, 430, "TAP WHERE THE BLAST SHOULD BE, OR USE ARROWS AND SPACE.", DIM)
	gfx.text_c(W / 2, 448, "AFTER \"BOMBARDMENT\" BY ALAN HARTMAN", DIM)
	gfx.text_c(W / 2, 462, "(SOFTSIDE, MAY 1981).", DIM)
}
