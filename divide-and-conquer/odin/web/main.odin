#+build js
package main

// Divide and Conquer's page: dust bunnies coming up from behind the Moon, and one sweeper. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x06080f
TEXT :: 0xe8e6f0
DIM :: 0x8c8cac
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x2c2c50
INK :: 0x101018
GOOD :: 0x80e090
BAD :: 0xff7860
FLOOR :: game.TOP + game.LOOP

LEVELS := [3]string{"LIGHT DUST", "DUSTY", "FILTHY"}
NAMES := [4]string{"LARGE", "MIDDLING", "SMALL", "TINY"}
FUR := [4]u32{0xa098a8, 0xb48cb0, 0x88a8c0, 0xd8c088}

Bit :: struct {
	at, v: [2]f32,
	left:  f32,
	col:   u32,
}

App :: struct {
	playing: bool,
	level:   int,
	quick:   bool,
	g:       game.Game,
	left, right, fire: bool,
	finger:  bool,
	goal:    f32,
	bits:    [160]Bit,
	t:       f32,
	rest:    f32,
	banner:  f32,
	word:    string,
	sour:    bool,
	best:    [6]int,
	record:  bool,
}
app: App
word_buf: [60]u8

ID_PLAY :: 1
ID_MENU :: 2
ID_LEVEL :: 10
ID_GUN :: 20

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

main :: proc() {
	for &b, i in app.best {b = stored(fmt.tprintf("best%d", i))}
	app.level = clamp(stored("level"), 0, 2)
	app.quick = stored("slow") == 0
}

table :: proc() -> int {return app.level * 2 + int(app.quick)}

play :: proc() {
	game.start(&app.g, app.level, app.quick, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record, app.finger = true, false, false
	app.bits = {}
	say("HERE COMES THE DUST", false)
	gfx.store_set("level", fmt.tprintf("%d", app.level))
	gfx.store_set("slow", app.quick ? "0" : "1")
	for f, i in ([4]f32{262, 330, 392, 523}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 90)}
}

say :: proc(s: string, sour: bool) {app.banner, app.word, app.sour = 2.2, s, sour}

burst :: proc(at: [2]f32, col: u32, n: int, fast: f32) {
	k := 0
	for &b in app.bits {
		if b.left > 0 {continue}
		a := f32(gfx.random()) * 6.283
		b = {at, [2]f32{math.cos(a), math.sin(a)} * fast * (0.3 + f32(gfx.random())), 0.3 + f32(gfx.random()) * 0.5, col}
		k += 1
		if k == n {return}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.banner = max(app.banner - d, 0)
	g := &app.g
	if app.playing && !g.over {
		move := f32(int(app.right)) - f32(int(app.left))
		if app.finger && move == 0 {move = clamp((app.goal - g.x) / 6, -1, 1)}
		e: game.Events
		old := g.shot
		for left := d; left > 0; left -= 1.0 / 60 {e += game.step(g, move, app.fire || app.finger, min(left, 1.0 / 60))}
		if .Fired in e {gfx.tone(1000, 35, .Triangle, 0.05); gfx.tone(700, 40, .Triangle, 0.04, 30)}
		if .Split in e || .Gone in e {
			for s, i in old {if s.on && !g.shot[i].on && s.at.y < FLOOR - 12 {burst(s.at, FUR[g.last], .Gone in e ? 6 : 12, 80)}}
			if .Gone in e {gfx.tone(1400, 40, .Square, 0.04); gfx.noise(50, 0.05)} else {gfx.tone(160 + f32(g.last) * 130, 80, .Square, 0.05); gfx.noise(90, 0.09)}
		}
		if .Hit in e {
			burst({g.x, game.SHIP_Y}, WHITE, 40, 150)
			gfx.noise(600, 0.18)
			gfx.tone(110, 400, .Saw, 0.06)
			say(g.ships > 0 ? "SHIP LOST. HERE IS ANOTHER." : "THAT WAS THE LAST SHIP.", true)
		}
		if .Warning in e {
			say(fmt.bprintf(word_buf[:], "%s ONES LAND ON THE NEXT PASS!", NAMES[g.stage]), true)
			for i in 0 ..< 3 {gfx.tone(1200, 90, .Square, 0.05, f32(i) * 150)}
		}
		if .Landed in e {
			say(fmt.bprintf(word_buf[:], "%d LANDED. %d POINTS LOST.", g.landed, g.fined), true)
			for i in 0 ..< 6 {gfx.tone(500 - f32(i) * 60, 90, .Saw, 0.06, f32(i) * 80)}
		}
		if .Wave in e {say(fmt.bprintf(word_buf[:], "WAVE %d: %d LARGE ONES", g.wave, g.big), false); for i in 0 ..< 4 {gfx.tone(392 + f32(i) * 98, 80, .Square, 0.05, f32(i) * 80)}}
		if .Extra in e {say("10,000 MORE: A NEW SHIP", false); for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 100, .Square, 0.05, f32(i) * 90)}}
		if .Over in e {
			app.rest = 1
			if g.score > app.best[table()] {app.best[table()] = g.score; app.record = true; gfx.store_set(fmt.tprintf("best%d", table()), fmt.tprintf("%d", g.score))}
			if g.won {for f, i in ([6]f32{392, 523, 659, 784, 659, 1046}) {gfx.tone(f, 180, .Square, 0.06, f32(i) * 160)}} else {for i in 0 ..< 7 {gfx.tone(400 - f32(i) * 40, 130, .Triangle, 0.1, 400 + f32(i) * 130)}}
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
	case gfx.KEY_LEFT, 'A', ',': app.left = on
	case gfx.KEY_RIGHT, 'D', '.': app.right = on
	case gfx.KEY_SPACE, gfx.KEY_DOWN: app.fire = on
	}
	if down != 1 {return}
	switch c {
	case '1' ..= '3': if !app.playing {app.level = c - '1'}
	case 'G': if !app.playing {app.quick = !app.quick}
	case gfx.KEY_ENTER: if !app.playing || app.g.over && app.rest <= 0 {play()}
	case gfx.KEY_ESCAPE: app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 2 {app.finger = false; return}
	if kind == 1 {if app.finger {app.goal = x}; return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY: if !app.playing || app.rest <= 0 {play()}
	case ID_MENU: app.playing = false
	case ID_LEVEL ..< ID_LEVEL + 3: app.level = id - ID_LEVEL
	case ID_GUN, ID_GUN + 1: app.quick = id == ID_GUN
	case: if app.playing && !app.g.over {app.finger = true; app.goal = x}
	}
}

// ---- drawing ----

hash :: proc(a, b: int) -> int {
	n := u32(a) * 374761393 + u32(b) * 668265263
	n = (n ~ (n >> 13)) * 1274126177
	return int((n ~ (n >> 16)) & 0xffff)
}

shade :: proc(c: u32, by: f32) -> u32 {
	r, g, b := f32(c >> 16 & 255) * by, f32(c >> 8 & 255) * by, f32(c & 255) * by
	return u32(min(r, 255)) << 16 | u32(min(g, 255)) << 8 | u32(min(b, 255))
}

// A ball of fluff with ears and a face; the hairs stir a few times a second.
bunny :: proc(cx, cy, r: int, kind, seed: int) {
	px := r > 14 ? 2 : 1
	fur := FUR[kind]
	stir := int(app.t * 5) + seed
	ear := r * 3 / 5
	for s in ([2]int{-1, 1}) {
		gfx.rect(cx + s * r * 2 / 5 - r / 6, cy - r - ear / 2, max(r / 3, 2), ear + r / 3, fur)
		if r > 10 {gfx.rect(cx + s * r * 2 / 5 - r / 12, cy - r - ear / 3, max(r / 7, 1), ear, 0xe8a0a8)}
	}
	for y := -r; y <= r; y += px {
		half := int(math.sqrt(f32(r * r - y * y)))
		a, b := half - 2 + hash(y + 99, stir) % (r / 5 + 3), half - 2 + hash(y + 400, stir) % (r / 5 + 3)
		gfx.rect(cx - a, cy + y, a + b, px, shade(fur, 1.12 - 0.35 * f32(y + r) / f32(2 * r)))
	}
	if r > 10 {for i in 0 ..< r / 3 {gfx.rect(cx - r / 2 + hash(i, seed) % r, cy - r / 2 + hash(i + 50, seed) % r, px * 2, px, shade(fur, 0.72))}}
	e := max(r / 6, 1)
	for s in ([2]int{-1, 1}) {
		gfx.rect(cx + s * r * 2 / 5 - e, cy - r / 4, 2 * e, 2 * e, INK)
		if r > 10 {gfx.rect(cx + s * r * 2 / 5 - e, cy - r / 4, e, e, WHITE)}
	}
	gfx.rect(cx - e, cy + r / 5, 2 * e, e, 0xe87888)
	if r > 10 {gfx.rect(cx - r / 4, cy + r / 2, r / 2, px, INK); gfx.rect(cx - e, cy + r / 2, e - 1, e * 3 / 2, WHITE); gfx.rect(cx, cy + r / 2, e, e * 3 / 2, WHITE)}
}

ship :: proc(cx, cy: int) {
	gfx.rect(cx - 4, cy - 8, 8, 12, 0xd8e0f0)
	gfx.rect(cx - 2, cy - 5, 4, 4, 0x50a0e0)
	gfx.rect(cx - 10, cy - 2, 20, 5, 0xe05050)
	gfx.rect(cx - 10, cy - 9, 3, 7, 0xa83838)
	gfx.rect(cx + 7, cy - 9, 3, 7, 0xa83838)
	gfx.rect(cx - 12, cy + 3, 24, 3, 0x9098a8)
	for i in 0 ..< 8 {gfx.rect(cx - 12 + i * 3, cy + 6, 2, 3 + (int(app.t * 16) + i) % 2, GOLD)}
}

stars :: proc(up: f32) {
	for i in 0 ..< 60 {
		y := (f32(hash(i, 2) % 480) - up * f32(1 + i % 3) * 0.3)
		y -= math.floor(y / 480) * 480
		gfx.rect(hash(i, 1) % W, int(y), 1 + i % 2, 1 + i % 2, i % 3 == 0 ? 0x7080a0 : 0x404860)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {title(); return}
	g := &app.g
	stars(g.passes * game.LOOP)
	for s in g.shot {if s.on {gfx.rect(int(s.at.x) - 1, int(s.at.y) - 8, 3, 9, GOLD); gfx.rect(int(s.at.x) - 3, int(s.at.y), 7, 3, WHITE)}}
	for b, i in g.bunny {
		if !b.on || b.at.y > FLOOR + 40 {continue}
		bunny(int(b.at.x), int(b.at.y), int(game.R[b.kind]), b.kind, i * 31)
	}
	for b in app.bits {if b.left > 0 {gfx.rect(int(b.at.x), int(b.at.y), 2, 2, b.col)}}
	if !(g.over && !g.won) && (g.safe <= 0 || int(app.t * 10) % 2 == 0) {ship(int(g.x), game.SHIP_Y)}
	// the top and the bottom hide what comes and goes
	gfx.rect(0, 0, W, 28, 0x141a2c)
	gfx.rect(0, 27, W, 1, 0x3a4668)
	for i in 0 ..< min(g.ships, 9) {gfx.rect(8 + i * 14, 10, 10, 8, 0xe05050); gfx.rect(11 + i * 14, 7, 4, 10, 0xd8e0f0)}
	gfx.text_c(W / 2, 10, fmt.tprintf("%d", g.score), g.score < 2000 && g.wave > 1 ? BAD : WHITE)
	gfx.text(W - 176, 10, fmt.tprintf("BEST %d", app.best[table()]), DIM)
	gfx.button(W - 44, 7, "MENU", ID_MENU, TEXT, BTN)
	gfx.rect(0, FLOOR, W, H - FLOOR, 0x141a2c)
	gfx.rect(0, FLOOR, W, 1, 0x3a4668)
	if g.stage < 4 && g.rest <= 0 {
		// each size and its time
		for k in 0 ..< 4 {
			x := 6 + k * 126
			n := game.count(g, k)
			late := k == g.stage && g.warned == g.stage && n > 0
			gfx.text(x, FLOOR + 5, fmt.tprintf("%s %d", NAMES[k], n), n == 0 ? 0x586080 : late && int(app.t * 6) % 2 == 0 ? BAD : FUR[k])
			part := clamp(g.passes / game.allowed(g) - f32(k), 0, 1)
			gfx.rect(x, FLOOR + 18, 118, 6, 0x28304c)
			gfx.rect(x, FLOOR + 18, int(118 * part), 6, part > 0.75 && n > 0 ? BAD : 0x6878a8)
		}
	}
	if app.banner > 0 && !g.over {
		gfx.rect(W / 2 - gfx.text_width(app.word) / 2 - 10, 250, gfx.text_width(app.word) + 20, 22, INK)
		gfx.text_c(W / 2, 257, app.word, app.sour ? BAD : GOLD)
	}
	if g.over {
		gfx.rect(66, 150, 380, 180, INK)
		gfx.frame(66, 150, 380, 180, GOLD)
		gfx.text_c(W / 2, 166, g.won ? "THE SKY IS CLEAN" : "THE DUST SETTLES", g.won ? GOOD : BAD, 2)
		gfx.text_c(W / 2, 196, g.won ? "EARTH DID NOT NOTICE, WHICH IS HOW CLEANING GOES." : g.score < 0 ? "ON EARTH, MOSTLY. YOU ARE BELOW NOTHING." : "EARTH WILL HAVE TO SNEEZE.", TEXT)
		gfx.text_c(W / 2, 220, fmt.tprintf("%d POINTS, WAVE %d", g.score, g.wave), WHITE)
		gfx.text_c(W / 2, 238, fmt.tprintf("%d HITS OF %d SHOTS", g.hits, g.fired), DIM)
		if app.record {gfx.text_c(W / 2, 256, "YOUR BEST YET!", GOLD)}
		gfx.rect(W / 2 - 90, 280, 180, 36, GOLD)
		gfx.text_c(W / 2, 294, "AGAIN (ENTER)", INK)
		gfx.zone(W / 2 - 90, 280, 180, 36, ID_PLAY)
	}
}

title :: proc() {
	stars(app.t * 20)
	gfx.text_c(W / 2, 16, "DIVIDE AND CONQUER", GOLD, 3)
	worth := [4]int{10, 25, 50, 100}
	xs := [4]int{90, 212, 322, 424}
	for k in 0 ..< 4 {
		bunny(xs[k], 92, int(game.R[k]), k, k * 77)
		gfx.text_c(xs[k], 130, fmt.tprintf("%d", worth[k]), WHITE)
		if k < 3 {gfx.text_c((xs[k] + xs[k + 1]) / 2, 88, "> 2 X", DIM)}
	}
	lines := [?]string {
		"NOBODY HAS SWEPT BEHIND THE MOON. NOW THE DUST",
		"BUNNIES ARE COMING UP, AND YOURS IS THE ONLY SWEEPER.",
		"",
		"HIT ONE AND IT COMES APART INTO TWO SMALLER ONES,",
		"DOWN TO THE TINY ONES, WHICH GO FOR GOOD. THE SMALLER",
		"THE ONE YOU HIT, THE FASTER THEY ALL RISE.",
		"THOSE THAT GET PAST COME ROUND AGAIN, UNTIL THEIR TIME",
		"IS UP AND THEY LAND: LARGE 1000 POINTS OFF, MIDDLING",
		"500, SMALL 250, TINY 100. BELOW NOTHING, YOU LOSE.",
		"A SHIP MORE EVERY 10,000. 100,000 WINS.",
	}
	for l, i in lines {gfx.text(40, 152 + i * 15, l, TEXT)}
	for n, i in LEVELS {
		x := 8 + i * 168
		gfx.rect(x, 310, 160, 28, i == app.level ? GOLD : BTN)
		gfx.text_c(x + 80, 320, fmt.tprintf("%d %s", i + 1, n), i == app.level ? INK : TEXT)
		gfx.zone(x, 310, 160, 28, ID_LEVEL + i)
	}
	guns := [2]string{"FOUR SHOTS AT ONCE", "ONE SHOT AT A TIME"}
	for n, i in guns {
		x, lit := 8 + i * 252, (i == 0) == app.quick
		gfx.rect(x, 344, 244, 28, lit ? GOLD : BTN)
		gfx.text_c(x + 122, 354, n, lit ? INK : TEXT)
		gfx.zone(x, 344, 244, 28, ID_GUN + i)
	}
	gfx.rect(W / 2 - 110, 382, 220, 38, GOLD)
	gfx.text_c(W / 2, 397, "SWEEP (ENTER)", INK)
	gfx.zone(W / 2 - 110, 382, 220, 38, ID_PLAY)
	if app.best[table()] > 0 {gfx.text_c(W / 2, 426, fmt.tprintf("YOUR BEST: %d.", app.best[table()]), GOLD)}
	gfx.text_c(W / 2, 442, "ARROWS AND SPACE, OR HOLD AND DRAG A FINGER.", DIM)
	gfx.text_c(W / 2, 460, "AFTER PHILLIP C. SOINE (SOFTSIDE, JUNE 1981).", DIM)
}
