#+build js
package main

// Parachute's page: the 64 by 16 screen with the listing's plane, jumper and canopy, the winds down
// the right-hand side, and one big button that jumps and then pulls. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SKY_H :: 384
CH :: 24

BG :: 0x060a10
SKY :: 0x0c1826
PANEL :: 0x0e141c
TEXT :: 0xdce8f4
DIM :: 0x7888a0
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182430
INK :: 0x060a10

NAMES := [game.Class]string{.Club = "CLUB", .Gusty = "GUSTY", .Canopy = "CANOPY"}
ABOUT := [game.Class]string {
	.Club   = "AS PRINTED: ONE WIND ALL THE WAY DOWN, OR NONE.",
	.Gusty  = "TWO LAYERS OF WIND, UP TO TWICE AS STRONG.",
	.Canopy = "SHIFTING WINDS, AND A CANOPY YOU CAN STEER.",
}

State :: enum {
	Title,
	Jump,
	Down, // the last jump is over; showing what it was worth
	Over,
}

App :: struct {
	state:  State,
	g:      game.Game,
	class:  game.Class,
	clock:  f32,
	held:   [2]bool, // left, right
	px, pc, pr: f32, // the plane and jumper a step ago
	pause:  f32,
	late:   bool,
	best:   [game.Class]int,
	record: bool,
	log:    [game.JUMPS]int,
	t:      f32,
}

app: App

ID_CLASS :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_ACT :: 12
ID_LEFT :: 13
ID_RIGHT :: 14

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
	app.state = .Jump
	app.record = false
	app.clock = 0
	app.held = {}
	hold()
	gfx.tone(440, 90, .Square, 0.04)
}

hold :: proc() {
	app.px, app.pc, app.pr = f32(app.g.x), f32(app.g.col), f32(app.g.row)
}

leap :: proc() {
	if app.state != .Jump {return}
	if game.jump(&app.g) {
		app.pc, app.pr = f32(app.g.col), 0
		gfx.noise(300, 0.05)
	}
}

pull :: proc() {
	if app.state != .Jump {return}
	if game.pull(&app.g) {gfx.noise(180, 0.16); gfx.tone(180, 120, .Triangle, 0.08)}
}

on_with_it :: proc() {
	if app.state != .Down {return}
	if app.g.over {
		app.state = .Over
		app.record = app.g.points > app.best[app.class]
		if app.record {
			app.best[app.class] = app.g.points
			gfx.store_set(fmt.tprintf("best%d", int(app.class)), fmt.tprintf("%d", app.g.points))
			for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 140, .Square, 0.04, f32(i) * 130)}
		}
		return
	}
	game.new_jump(&app.g)
	hold()
	app.clock = 0
	app.state = .Jump
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	#partial switch app.state {
	case .Jump:
		g.steer = (app.held[1] ? 1 : 0) - (app.held[0] ? 1 : 0)
		app.clock += d * game.STEPS_A_SECOND
		for app.clock >= 1 && app.state == .Jump {
			app.clock -= 1
			app.px = f32(g.x)
			was := [2]int{g.col, g.row}
			e := game.advance(g)
			if was != {g.col, g.row} {app.pc, app.pr = f32(was[0]), f32(was[1])}
			#partial switch e {
			case .Round_Again:
				app.px = 0
			case .Landed, .Too_Late:
				app.state = .Down
				app.late = e == .Too_Late
				app.pause = 0
				app.log[g.jump - 1] = g.last
				switch {
				case app.late:
					gfx.noise(400, 0.2)
				case g.last == 25:
					for f, i in ([3]f32{659, 784, 1047}) {gfx.tone(f, 110, .Square, 0.05, f32(i) * 100)}
				case g.last == 10:
					gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 160, .Square, 0.04, 120)
				case:
					gfx.tone(262, 160, .Square, 0.04)
				}
			}
		}
	case .Down:
		app.pause += d
		if app.pause > 2.2 {on_with_it()}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if c == gfx.KEY_LEFT || c == gfx.KEY_RIGHT {
		if app.state != .Title {app.held[c == gfx.KEY_RIGHT ? 1 : 0] = down != 0}
	}
	if down != 1 {return}
	switch {
	case c == gfx.KEY_ESCAPE:
		app.state = .Title
	case c == 'J':
		leap()
	case c == 'P':
		pull()
	case c == gfx.KEY_SPACE:
		act()
	case app.state == .Title && c >= '1' && c <= '3':
		app.class = game.Class(c - '1')
	case c == gfx.KEY_ENTER:
		if app.state == .Title || app.state == .Over {play()} else {on_with_it()}
	}
}

act :: proc() {
	if app.state == .Down {
		if app.pause > 0.4 {on_with_it()}
	} else if app.g.stage == .Aboard {leap()} else {pull()}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	id := gfx.hit(x, y)
	if kind != 0 {
		if kind == 2 {app.held = {}}
		return
	}
	switch {
	case id >= ID_CLASS && id < ID_CLASS + 3:
		app.class = game.Class(id - ID_CLASS)
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.state = .Title
	case id == ID_ACT:
		act()
	case id == ID_LEFT, id == ID_RIGHT:
		app.held[id - ID_LEFT] = true
	}
}

// ---- drawing ----

// TRS-80 graphics characters at a pixel position.
chars :: proc(x0, y: int, codes: []u8, rgb: u32) {
	for code, i in codes {
		if code < 128 {continue}
		bits := code - 128
		for k in 0 ..< 6 {
			if bits & (1 << uint(k)) != 0 {gfx.rect(x0 + i * 8 + (k % 2) * 4, y + (k / 2) * 8, 4, 8, rgb)}
		}
	}
}

draw_plane :: proc(x, y: int) {
	chars(x, y, {189, 176, 176, 184, 188, 188, 176}, BLUE)
	chars(x, y + CH, {32, 32, 32, 130, 129}, BLUE)
}

draw_falling :: proc(x, y: int) {
	chars(x + 8, y + CH, {137, 184, 152, 129}, GOLD)
	chars(x + 8, y + CH * 2, {152, 131, 137, 144}, GOLD)
}

draw_canopy :: proc(x, y: int, col: u32) {
	chars(x + 8, y + CH, {184, 188, 188, 144}, col)
	chars(x + 8, y + CH * 2, {139, 147, 131, 135}, col)
	chars(x + 8, y + CH * 3, {32, 166, 182, 132}, GOLD)
}

arrows :: proc(w: int) -> string {
	switch w {
	case -2:
		return "<<"
	case -1:
		return "<"
	case 1:
		return ">"
	case 2:
		return ">>"
	}
	return "."
}

draw_field :: proc() {
	g := &app.g
	gfx.rect(0, 0, W, SKY_H, SKY)
	gfx.rect(0, SKY_H - 8, W, 8, 0x2c4a2c)
	// lines 5026 to 5060: the target, its flag and the sock that shows the wind
	tx := g.target * 8
	gfx.rect(tx, SKY_H - 8, 64, 8, TEXT)
	fx := game.flag(g) * 8
	gfx.rect(fx, SKY_H - 32, 4, 24, TEXT)
	w := g.wind[game.LAND_ROW - 1]
	if w == 0 {gfx.rect(fx, SKY_H - 32, 4, 14, RED)} else {
		for i in 0 ..< 2 + abs(w) * 2 {
			y := SKY_H - 32 + int(app.t * 6 + f32(i)) % 2 * 2
			gfx.rect(w > 0 ? fx + 4 + i * 4 : fx - 4 - i * 4, y, 4, 8, RED)
		}
	}
	if g.class != .Club {
		for r := 0; r < game.LAND_ROW; r += 1 {
			if r > 0 && g.wind[r] == g.wind[r - 1] && !(g.class == .Gusty && r == 7) && !(g.class == .Canopy && r % 3 == 0) {continue}
			// a row's wind is felt by the canopy a row or two below where it is counted from
			gfx.rect(W - 40, (r + 2) * CH - 2, 40, 1, 0x2c4058)
			gfx.text(W - 32, (r + 2) * CH + 8, arrows(g.wind[r]), BLUE, 2)
		}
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
	draw_field()
	f := clamp(app.clock, 0, 1)
	draw_plane(int((app.px + (f32(g.x) - app.px) * f) * 8), 0)
	if g.stage != .Aboard {
		span: f32 = g.stage == .Falling ? 2 : 4
		k := app.state == .Jump ? clamp((f32(g.wait) + f) / span, 0, 1) : 1
		x := int((app.pc + (f32(g.col) - app.pc) * k) * 8)
		y := int((app.pr + (f32(g.row) - app.pr) * k) * CH)
		switch {
		case app.state != .Jump && app.late:
			chars(x + 8, 14 * CH - 8, {138, 184, 154}, GOLD)
			chars(x, 15 * CH - 8, {179, 190, 182, 145}, RED)
		case g.stage == .Falling:
			draw_falling(x, y)
		case app.state != .Jump:
			chars(x + 8, 15 * CH - 8, {32, 166, 182, 132}, GOLD)
			chars(x + 40, 15 * CH - 4, {176, 188, 188, 188, 176}, g.last == 25 ? GREEN : TEXT)
		case:
			draw_canopy(x, y, TEXT)
		}
	}
	gfx.rect(0, SKY_H, W, H - SKY_H, PANEL)
	gfx.text(12, 394, fmt.tprintf("JUMP %d/%d", g.jump, game.JUMPS), TEXT)
	gfx.text(12, 412, fmt.tprintf("%d", g.points), GOLD, 3)
	gfx.text(12, 444, "POINTS", DIM)
	gfx.text(12, 462, NAMES[g.class], DIM)
	if app.state == .Over {
		draw_over()
		return
	}
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
	if app.state == .Down {
		s := app.late ? "YOU WAITED TOO LONG TO PULL THE RIPCORD!" : g.last == 25 ? "ON THE FLAG!  25 POINTS" : g.last == 10 ? "ON THE TARGET  10 POINTS" : "SAFE AND SOUND, A LONG WALK AWAY  1 POINT"
		gfx.text_c(W / 2, 200, s, app.late ? RED : g.last == 25 ? GREEN : TEXT)
	}
	ready := game.can_jump(g) || game.can_pull(g)
	missed := g.stage == .Falling && g.row > game.PULL_BY
	label := g.stage == .Aboard ? "JUMP" : missed ? "OH NO" : "PULL"
	x0, w := 130, 250
	if g.class == .Canopy {
		x0, w = 178, 156
		for i in 0 ..< 2 {
			x := i == 0 ? 112 : 340
			on := app.held[i]
			live := g.stage == .Open
			gfx.rect(x, 394, 60, 76, on ? GREEN : BTN)
			gfx.frame(x, 394, 60, 76, live ? TEXT : DIM)
			gfx.text_c(x + 30, 424, i == 0 ? "<" : ">", on ? INK : live ? TEXT : DIM, 2)
			gfx.zone(x, 394, 60, 76, ID_LEFT + i)
		}
	}
	if g.stage == .Open {
		if g.class == .Canopy {gfx.text_c(W / 2, 428, "STEER!", GREEN, 2)} else {gfx.text_c(W / 2, 428, "THE WIND HAS YOU", DIM)}
		return
	}
	gfx.rect(x0, 394, w, 76, ready ? GOLD : BTN)
	gfx.frame(x0, 394, w, 76, DIM)
	gfx.text_c(x0 + w / 2, 410, label, ready ? INK : missed ? RED : DIM, w > 200 ? 4 : 3)
	gfx.text_c(x0 + w / 2, 452, g.class == .Canopy ? "SPACE" : g.stage == .Aboard ? "J OR SPACE, OR TAP THE SKY" : "P OR SPACE, OR TAP THE SKY", ready ? INK : DIM)
	gfx.zone(x0, 394, w, 76, ID_ACT)
	gfx.zone(0, 0, W, SKY_H, ID_ACT)
}

draw_over :: proc() {
	g := &app.g
	gfx.rect(56, 90, 400, 170, INK)
	gfx.frame(56, 90, 400, 170, GOLD)
	gfx.text_c(W / 2, 106, app.late ? "DID YOU THINK YOU WERE A BIRD?" : "THE MEET IS OVER", app.late ? RED : GOLD, app.late ? 1 : 2)
	gfx.text_c(W / 2, 140, fmt.tprintf("%d POINTS", g.points), TEXT, 3)
	x := W / 2 - g.jump * 15
	for i in 0 ..< g.jump {gfx.text(x + i * 30, 184, fmt.tprintf("%d", app.log[i]), app.log[i] == 25 ? GREEN : app.log[i] == 10 ? GOLD : DIM)}
	gfx.text_c(W / 2, 214, app.record ? "YOUR BEST MEET YET!" : fmt.tprintf("YOUR BEST MEET: %d", app.best[app.class]), app.record ? GREEN : DIM)
	gfx.text_c(W / 2, 236, "25 IS A FLAG. 250 IS PERFECT.", DIM)
	gfx.button(150, 410, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "PARACHUTE", GOLD, 4)
	draw_canopy(int(app.t * 14) % 560 - 48, 48 + int(app.t * 14) % 20, 0x28405c)
	lines := [?]string {
		"THE SPORT OF TARGET JUMPING. JUMP FROM THE PLANE, FALL, AND",
		"PULL THE RIPCORD SO THAT THE WIND SETS YOU DOWN ON THE FLAG.",
		"",
		"25 POINTS FOR THE FLAG, 10 FOR THE TARGET, 1 FOR LANDING.",
		"TEN JUMPS MAKE A MEET. PULL TOO LATE AND IT IS OVER.",
	}
	for l, i in lines {gfx.text(12, 150 + i * 14, l, TEXT)}
	x := 12
	for c in game.Class {
		lit := app.class == c
		w := gfx.button(x, 240, fmt.tprintf("%d %s", int(c) + 1, NAMES[c]), ID_CLASS + int(c), lit ? INK : TEXT, lit ? GOLD : BTN)
		if app.best[c] > 0 {gfx.text(x + 2, 262, fmt.tprintf("BEST %d", app.best[c]), GREEN)}
		x += w + 16
	}
	gfx.text(12, 284, ABOUT[app.class], DIM)
	gfx.text(12, 304, app.class == .Canopy ? "J JUMPS, P PULLS, OR SPACE FOR BOTH. ARROWS STEER." : "J JUMPS, P PULLS, OR SPACE FOR BOTH.", DIM)
	gfx.button(W / 2 - 104, 340, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"PARACHUTE\" BY NORMAN MCALLISTER", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, FEBRUARY 1980).", DIM)
}
