#+build js
package main

// Sonic Torpedoes' page: the listing's 128 by 48 screen with its three ships, launcher and row of
// figures, a hum for each kind of ship, and one trigger. The page's own script can press the trigger
// at the sound of a voice (see ../../web/index.html). Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SKY_H :: 384
P :: 4 // one of the listing's pixels, across; they are twice as tall
PH :: 8

BG :: 0x04060c
SKY :: 0x080c18
PANEL :: 0x0e1220
TEXT :: 0xdce8f4
DIM :: 0x7888a0
GOLD :: 0xf4c542
RED :: 0xf0683a
GREEN :: 0x7ae08a
BTN :: 0x182030
INK :: 0x04060c

NAMES := [game.Class]string{.Patrol = "PATROL", .Raid = "RAID", .Sonar = "SONAR"}
ABOUT := [game.Class]string {
	.Patrol = "AS PRINTED: ALL SHIPS KEEP ONE HEIGHT AND ONE SPEED.",
	.Raid   = "THREE SPEEDS, THREE HEIGHTS, AND FROM BOTH SIDES.",
	.Sonar  = "YOU SEE THEM ONLY AT A PING, AND THEY VARY IN SPEED.",
}
SHIP := [3]u32{0x7ab8e8, 0xc08af0, 0xf08ab0}
HUM := [3]f32{110, 165, 220}

State :: enum {
	Title,
	Play,
	Over,
}

App :: struct {
	state:  State,
	g:      game.Game,
	was:    game.Game,
	class:  game.Class,
	clock:  f32,
	ending: game.Event,
	best:   [game.Class]int,
	record: bool,
	since:  f32, // since the end
	t:      f32,
}

app: App

ID_CLASS :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_FIRE :: 12

main :: proc() {
	buf: [16]u8
	for c in game.Class {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(c)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[c] = n}
		}
	}
}

play :: proc() {
	game.start(&app.g, app.class, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.was = app.g
	app.state = .Play
	app.clock, app.since = 0, 0
	app.record = false
	gfx.tone(440, 90, .Square, 0.04)
}

fire :: proc() {
	if app.state != .Play {return}
	if game.fire(&app.g) {
		app.was.q = app.g.q
		for i in 0 ..< 6 {gfx.tone(900 - f32(i) * 110, 40, .Square, 0.04, f32(i) * 32)}
	}
}

finish :: proc(e: game.Event) {
	app.state = .Over
	app.ending = e
	app.since = 0
	app.record = app.g.hits > app.best[app.class]
	if app.record {
		app.best[app.class] = app.g.hits
		gfx.store_set(fmt.tprintf("best%d", int(app.class)), fmt.tprintf("%d", app.g.hits))
		for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 140, .Square, 0.04, f32(i) * 130)}
	} else {gfx.tone(196, 300, .Triangle, 0.08)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.since += d
	g := &app.g
	if app.state == .Play {
		app.clock += d * game.STEPS_A_SECOND
		for app.clock >= 1 && app.state == .Play {
			app.clock -= 1
			app.was = g^
			#partial switch e := game.advance(g); e {
			case .Hit:
				gfx.noise(700, 0.2)
				gfx.tone(90, 500, .Saw, 0.06)
			case .No_Time, .No_Shots:
				finish(e)
			}
			if g.steps == 0 {app.was.x, app.was.y = g.x, g.y} // a new ship does not slide in from the old one
			if g.blast == 0 && app.state == .Play {
				near := 1 - abs(g.x + f32(game.WIDTH[g.kind]) / 2 - game.LAUNCHER_X) / 64
				if g.class == .Sonar {
					if g.steps % game.PING_EVERY == 0 {gfx.tone(HUM[g.kind] * 2 * (1 + near), 110, .Sine, 0.14)}
				} else if g.steps % 3 == 0 {gfx.tone(HUM[g.kind], 60, .Square, 0.012 + 0.018 * near)}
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
	switch {
	case c == gfx.KEY_ESCAPE:
		app.state = .Title
	case c == gfx.KEY_SPACE, c == 'F':
		fire()
	case app.state == .Title && c >= '1' && c <= '3':
		app.class = game.Class(c - '1')
	case c == gfx.KEY_ENTER:
		if app.state != .Play {play()} else {fire()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_CLASS && id < ID_CLASS + 3:
		app.class = game.Class(id - ID_CLASS)
	case id == ID_PLAY:
		if app.state == .Title || app.since > 0.5 {play()}
	case id == ID_MENU:
		app.state = .Title
	case id == ID_FIRE:
		fire()
	}
}

// ---- drawing ----

char :: proc(x, y: int, code: u8, col: u32) {
	if code < 129 {return}
	for k in 0 ..< 6 {
		if (code - 128) & (1 << uint(k)) != 0 {gfx.rect(x + (k % 2) * P, y + (k / 2) * PH, P, PH, col)}
	}
}

chars :: proc(x, y: int, codes: []u8, col: u32) {for c, i in codes {char(x + i * 2 * P, y, c, col)}}

ship :: proc(kind, x, y: int, col: u32) {
	for row in 0 ..< 2 {
		for i in 0 ..< 8 {char(x + i * 2 * P, y + row * 3 * PH, game.SHIPS[kind][row][i], col)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	g := &app.g
	gfx.rect(0, 0, W, SKY_H, SKY)
	for i in 0 ..< 40 { // stars
		x, y := (i * 197 + 31) % W, (i * i * 53 + i * 91) % 300
		gfx.rect(x, y, 2, 2, (i + int(app.t * 2)) % 9 == 0 ? 0x8898b8 : 0x2c3850)
	}
	k := app.state == .Play ? clamp(app.clock, 0, 1) : 1
	sx := int((app.was.x + (g.x - app.was.x) * k) * P)
	sy := g.y * PH
	switch {
	case g.blast > 0:
		if (g.blast / 2) % 2 == 0 {
			chars(sx + 8, sy, {128, 137, 176, 134}, GOLD)
			chars(sx + 8, sy + 24, {128, 152, 131, 164}, GOLD)
		} else {
			chars(sx + 8, sy, {176, 176, 191, 176, 176}, RED)
			chars(sx + 8, sy + 24, {131, 131, 191, 131, 131}, RED)
		}
	case game.pinged(g):
		ship(g.kind, sx, sy, SHIP[g.kind])
	}
	// lines 120 and 130: the ground and the launcher
	gfx.rect(0, 41 * PH, W, 4, DIM)
	lx := 29 * 8
	chars(lx + 8, 288, {160, 160}, TEXT)
	chars(lx, 312, {184, 191, 186, 189}, TEXT)
	if g.q > 0 {
		y := f32(app.was.q) + f32(g.q - app.was.q) * k
		gfx.rect(game.LAUNCHER_X * P, int(y * PH), P, PH, GOLD)
		gfx.rect(game.LAUNCHER_X * P, int(y * PH) + PH, P, PH, 0x7a6020)
	}
	// line 220
	put :: proc(x: int, name, value: string, col: u32) {
		gfx.text(x, 338, name, DIM)
		gfx.text(x, 352, value, col, 2)
	}
	put(12, "HITS", fmt.tprintf("%d", g.hits), GREEN)
	put(100, "TIME", fmt.tprintf("%d", g.time), g.time < 100 ? RED : TEXT)
	put(196, "SHOTS LEFT", fmt.tprintf("%d", g.shots), g.shots < 4 ? RED : TEXT)
	put(330, "RATING", game.rating(g.hits), GOLD)

	gfx.rect(0, SKY_H, W, H - SKY_H, PANEL)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
	gfx.text(12, 460, NAMES[g.class], DIM)
	if app.state == .Over {
		gfx.rect(72, 120, 368, 130, INK)
		gfx.frame(72, 120, 368, 130, GOLD)
		gfx.text_c(W / 2, 134, app.ending == .No_Time ? "YOU HAVE RUN OUT OF TIME" : "YOU HAVE RUN OUT OF SHOTS", TEXT)
		gfx.text_c(W / 2, 158, game.rating(g.hits), GOLD, 3)
		gfx.text_c(W / 2, 194, fmt.tprintf("%d HITS WITH %d TORPEDOES", g.hits, game.SHOTS - g.shots), TEXT)
		gfx.text_c(W / 2, 218, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d", app.best[app.class]), app.record ? GREEN : DIM)
		gfx.button(W / 2 - 108, 402, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
		return
	}
	ready := game.can_fire(g)
	gfx.rect(130, 394, 252, 76, ready ? GOLD : BTN)
	gfx.frame(130, 394, 252, 76, DIM)
	gfx.text_c(W / 2, 410, g.q > 0 ? "AWAY" : "FIRE", ready ? INK : DIM, 4)
	gfx.text_c(W / 2, 452, "SPACE, OR TAP THE SKY", ready ? INK : DIM)
	gfx.zone(130, 394, 252, 76, ID_FIRE)
	gfx.zone(0, 0, W, SKY_H, ID_FIRE)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "SONIC TORPEDOES", GOLD, 4)
	for k in 0 ..< 3 {ship(k, (int(app.t * 40) + k * 190) % 640 - 80, 68, SHIP[k])}
	lines := [?]string {
		"DEFEND THE EARTH FROM A LAUNCHER THAT CANNOT MOVE. TIME YOUR",
		"SHOT SO THAT THE SHIP AND THE TORPEDO GET THERE TOGETHER.",
		"TWENTY TORPEDOES, AND ONLY SO MUCH TIME.",
		"",
		"EACH KIND OF SHIP HAS ITS OWN NOTE. AND AS IN 1980, YOU CAN",
		"FIRE BY SAYING \"FIRE\": SEE BELOW THE GAME.",
	}
	for l, i in lines {gfx.text(12, 140 + i * 14, l, TEXT)}
	x := 12
	for c in game.Class {
		lit := app.class == c
		w := gfx.button(x, 244, fmt.tprintf("%d %s", int(c) + 1, NAMES[c]), ID_CLASS + int(c), lit ? INK : TEXT, lit ? GOLD : BTN)
		if app.best[c] > 0 {gfx.text(x + 2, 266, fmt.tprintf("BEST %d", app.best[c]), GREEN)}
		x += w + 16
	}
	gfx.text(12, 286, ABOUT[app.class], DIM)
	gfx.button(W / 2 - 104, 330, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"SONIC TORPEDOES\" BY PHILLIP CASE", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, MARCH 1980).", DIM)
}
