#+build js
package main

// Duck Hunter's page: ducks, gun and falling bird from the listing's own graphics strings, one big
// trigger. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SKY_H :: 384

BG :: 0x060a08
SKY :: 0x0c1820
PANEL :: 0x0e1612
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

GROUNDS := [game.Ground]string{.Pond = "THE POND", .Marsh = "THE MARSH", .Open_Sky = "OPEN SKY"}
ABOUT := [game.Ground]string {
	.Pond     = "AS PRINTED: ONE SPEED, AND THE SHOT GETS THERE AT ONCE.",
	.Marsh    = "SOME DUCKS ARE SLOW AND SOME ARE VERY QUICK.",
	.Open_Sky = "ALL SPEEDS, AND THE SHOT TAKES TIME: AIM AHEAD OF THE DUCK.",
}

State :: enum {
	Title,
	Ready, // the second player's turn is coming
	Flying,
	Falling,
	Over,
}

App :: struct {
	state:   State,
	h:       game.Hunt,
	ground:  game.Ground,
	two:     bool,
	turn:    int,
	score:   [2]int,
	bullet:  bool,
	by:      f32, // the shot's height
	judged:  bool, // this shot has been counted
	flash:   f32,
	fall_y, fall_x: f32,
	reeds:   [64]u8,
	best:    [game.Ground]int,
	record:  bool,
	t:       f32,
}

app: App

ID_GROUND :: 1
ID_WHO :: 9
ID_PLAY :: 10
ID_MENU :: 11
ID_FIRE :: 12

main :: proc() {
	buf: [16]u8
	for g in game.Ground {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(g)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[g] = n}
		}
	}
	grow()
}

// Lines 320 to 350.
grow :: proc() {
	kinds := [3]u8{144, 148, 149}
	for &r in app.reeds {r = kinds[int(gfx.random() * 2.999)]}
}

turn :: proc(k: int) {
	app.turn = k
	game.start(&app.h, app.ground, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.bullet = false
	app.state = .Flying
	grow()
	gfx.tone(440, 90, .Square, 0.04)
}

play :: proc() {
	app.score = {}
	app.record = false
	turn(0)
}

fire :: proc() {
	if app.state != .Flying || app.bullet {return}
	if !game.fire(&app.h) {return}
	app.bullet = true
	app.judged = false
	app.by = 42
	app.flash = 0.08
	gfx.noise(140, 0.2)
	if app.h.ground != .Open_Sky && game.struck(&app.h) {hit()}
}

hit :: proc() {
	app.h.hits += 1
	app.score[app.turn] += 1
	app.judged = true
}

next_duck :: proc() {
	app.bullet = false
	if !game.out_of_shots(&app.h) {
		game.new_duck(&app.h)
		app.state = .Flying
		return
	}
	if app.two && app.turn == 0 {
		app.state = .Ready
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 160, .Square, 0.04, 130)
		return
	}
	app.state = .Over
	if !app.two && app.score[0] > app.best[app.ground] {
		app.record = true
		app.best[app.ground] = app.score[0]
		gfx.store_set(fmt.tprintf("best%d", int(app.ground)), fmt.tprintf("%d", app.score[0]))
	}
	gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.flash -= d
	h := &app.h
	#partial switch app.state {
	case .Flying:
		// as in the listing, a duck that is hit hangs there until the shot arrives
		frozen := app.bullet && app.judged
		gone := false
		if !frozen {gone = game.fly(h, d)}
		if app.bullet {
			speed: f32 = h.ground == .Open_Sky ? game.SHOT_SPEED : 160
			was := app.by
			app.by -= speed * d
			y := game.duck_y(h)
			if h.ground == .Open_Sky && !app.judged && was > y && app.by <= y && game.struck(h) {hit()}
			if app.judged && app.by <= y {
				app.state = .Falling
				app.bullet = false
				app.fall_x = f32(game.duck_x(h)) / 2
				app.fall_y = f32(h.row)
				gfx.tone(700, 60, .Square, 0.05); gfx.tone(500, 60, .Square, 0.05, 80); gfx.tone(350, 90, .Square, 0.05, 160)
				break
			}
			if app.by < 0 {
				app.bullet = false
				if game.out_of_shots(h) {next_duck(); break}
			}
		}
		if gone && !app.bullet {next_duck()}
	case .Falling:
		app.fall_y += d * 12
		if app.fall_y > 14.8 {next_duck()}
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
	case c == 'F' || c == gfx.KEY_SPACE:
		fire()
	case app.state == .Title && c >= '1' && c <= '3':
		app.ground = game.Ground(c - '1')
	case app.state == .Title && c == 'P':
		app.two = !app.two
	case c == gfx.KEY_ENTER:
		if app.state == .Title || app.state == .Over {play()} else if app.state == .Ready {turn(1)}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_GROUND && id < ID_GROUND + 3:
		app.ground = game.Ground(id - ID_GROUND)
	case id == ID_WHO:
		app.two = !app.two
	case id == ID_PLAY:
		if app.state == .Ready {turn(1)} else {play()}
	case id == ID_MENU:
		app.state = .Title
	case id == ID_FIRE:
		fire()
	}
}

// ---- drawing ----

// A run of TRS-80 graphics characters at a character position, clipped to the screen's sides.
chars :: proc(col, y: int, codes: []u8, rgb: u32) {
	for code, i in codes {
		x := col + i
		if x < 0 || x > 63 {continue}
		bits := code - 128
		for k in 0 ..< 6 {
			if bits & (1 << uint(k)) != 0 {gfx.rect(x * 8 + (k % 2) * 4, y + (k / 2) * 8, 4, 8, rgb)}
		}
	}
}

draw_duck :: proc(col, y: int, flap: bool) {
	if flap {chars(col, y, {132, 172, 158, 141, 132, 132}, GOLD)} else {chars(col, y, {136, 136, 140, 140, 140, 136}, GOLD)}
}

// Lines 380 to 420.
draw_gun :: proc(gun: int) {
	a, b := 14 * 24, 15 * 24
	switch gun {
	case 1:
		chars(0, a, {128, 160, 134}, TEXT); chars(0, b, {184, 151}, TEXT)
	case 2:
		chars(13, a, {160, 136, 130}, TEXT); chars(11, b, {176, 156, 131}, TEXT)
	case 3:
		chars(32, a, {149}, TEXT); chars(32, b, {191}, TEXT)
	case 4:
		chars(48, a, {129, 132, 144}, TEXT); chars(50, b, {130, 173, 176}, TEXT)
	case 5:
		chars(61, a, {137, 144}, TEXT); chars(62, b, {171, 151}, TEXT)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	h := &app.h
	gfx.rect(0, 0, W, SKY_H, SKY)
	chars(0, 15 * 24, app.reeds[:], 0x4a7a44)
	#partial switch app.state {
	case .Flying:
		draw_gun(h.gun)
		draw_duck(game.duck_x(h) / 2, (h.row - 1) * 24, game.flap(h))
		if app.bullet {
			x := game.aim(h.gun, app.by)
			gfx.rect(int(x * 4), int(app.by * 8), 5, 9, 0xffffff)
		}
		if app.flash > 0 {gfx.rect(int(game.aim(h.gun, 40) * 4) - 6, 40 * 8 - 6, 16, 16, GOLD)}
	case .Falling:
		draw_gun(h.gun)
		x, y := int(app.fall_x), int(app.fall_y * 24)
		switch int(app.t * 8) % 3 {
		case 0:
			chars(x, y, {138, 186, 152}, GOLD); chars(x, y + 24, {128, 171, 129}, GOLD)
		case 1:
			chars(x, y, {160, 168, 160}, GOLD); chars(x, y + 24, {128, 175, 135}, GOLD)
		case:
			chars(x, y, {128, 160, 128}, GOLD); chars(x, y + 24, {130, 190, 128}, GOLD)
		}
	}
	gfx.rect(0, SKY_H, W, H - SKY_H, PANEL)
	if app.state == .Over || app.state == .Ready {
		draw_end()
		return
	}
	who := app.two ? fmt.tprintf("PLAYER %d", app.turn + 1) : "HITS"
	gfx.text(12, 394, who, app.turn == 0 ? GOLD : BLUE)
	gfx.text(12, 408, fmt.tprintf("%d", app.score[app.turn]), app.turn == 0 ? GOLD : BLUE, 4)
	gfx.text(12, 450, app.two && app.turn == 1 ? fmt.tprintf("TO BEAT: %d", app.score[0]) : GROUNDS[h.ground], DIM)
	ready := !app.bullet && app.state == .Flying
	gfx.rect(130, 394, 250, 76, ready ? GOLD : BTN)
	gfx.frame(130, 394, 250, 76, DIM)
	gfx.text_c(255, 410, "FIRE", ready ? INK : DIM, 4)
	gfx.text_c(255, 452, "F OR SPACE, OR TAP THE SKY", ready ? INK : DIM)
	gfx.zone(130, 394, 250, 76, ID_FIRE)
	gfx.zone(0, 0, W, SKY_H, ID_FIRE)
	gfx.text(392, 394, "SHOTS LEFT", DIM)
	for i in 0 ..< game.SHOTS {
		x, y := 392 + (i % 13) * 8, 408 + (i / 13) * 14
		gfx.rect(x, y, 5, 10, i < game.SHOTS - h.shots ? RED : BTN)
	}
	gfx.button(W - 64, 446, "MENU", ID_MENU, TEXT, BTN)
}

draw_end :: proc() {
	if app.state == .Ready {
		gfx.text_c(W / 2, 120, fmt.tprintf("PLAYER 1 HIT %d", app.score[0]), GOLD, 2)
		gfx.text_c(W / 2, 170, "PLAYER 2'S TURN FOR 25 SHOTS", BLUE, 2)
		gfx.button(W / 2 - 112, 410, "READY (ENTER)", ID_PLAY, INK, GOLD, 2)
		return
	}
	gfx.text_c(W / 2, 70, "GAME OVER", GOLD, 4)
	if app.two {
		a, b := app.score[0], app.score[1]
		gfx.text_c(W / 2, 140, fmt.tprintf("PLAYER 1: %d    PLAYER 2: %d", a, b), TEXT, 2)
		gfx.text_c(W / 2, 180, a == b ? "A DRAW" : a > b ? "PLAYER 1 WINS" : "PLAYER 2 WINS", a == b ? TEXT : a > b ? GOLD : BLUE, 3)
	} else {
		n := app.score[0]
		gfx.text_c(W / 2, 140, fmt.tprintf("%d DUCKS WITH 25 SHOTS", n), TEXT, 2)
		gfx.text_c(W / 2, 176, n >= 23 ? "DEADEYE!" : n >= 18 ? "A FINE BAG" : n >= 10 ? "SUPPER, AT LEAST" : "THE DUCKS THANK YOU", GREEN, 2)
		gfx.text_c(W / 2, 214, app.record ? "YOUR BEST BAG HERE!" : fmt.tprintf("YOUR BEST HERE: %d", app.best[app.ground]), app.record ? GREEN : DIM)
	}
	gfx.button(W / 2 - 112, 410, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 64, 440, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "DUCK HUNTER", GOLD, 4)
	draw_duck(int(58 - i32(app.t * 8) % 70), 60, int(app.t * 8) % 2 == 1)
	lines := [?]string {
		"BAG YOUR LIMIT WITHOUT THE WET FEET. YOUR GUN IS SET DOWN IN",
		"ONE OF FIVE PLACES, EACH WITH ITS OWN SLANT, AND A DUCK FLIES",
		"OVER AT ONE OF TEN HEIGHTS. FIRE AT THE RIGHT MOMENT!",
		"",
		"YOU HAVE 25 SHOTS. A DUCK YOU LET GO BY COSTS NOTHING.",
	}
	for l, i in lines {gfx.text(12, 96 + i * 14, l, TEXT)}
	x := 12
	for g in game.Ground {
		lit := app.ground == g
		w := gfx.button(x, 186, fmt.tprintf("%d %s", int(g) + 1, GROUNDS[g]), ID_GROUND + int(g), lit ? INK : TEXT, lit ? GOLD : BTN)
		if app.best[g] > 0 {gfx.text(x + 2, 208, fmt.tprintf("BEST %d", app.best[g]), GREEN)}
		x += w + 14
	}
	gfx.text(12, 228, ABOUT[app.ground], DIM)
	gfx.button(12, 258, app.two ? "P: TWO PLAYERS" : "P: ONE PLAYER", ID_WHO, TEXT, BTN)
	gfx.button(W / 2 - 104, 306, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"DUCK HUNTER\" BY DAN LUBARSKY", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, JANUARY 1980).", DIM)
}
