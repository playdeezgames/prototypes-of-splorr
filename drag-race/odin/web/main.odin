#+build js
package main

// Drag Race's page: the listing's speedometer and tachometer, eight pixels to its character, under
// a strip with two lanes. SPACE (or the pad) held is the accelerator, 1 to 4 the gears. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
X0 :: 12 // the gauges' left end

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

State :: enum {
	Title,
	Lights,
	Racing,
	Over,
}

App :: struct {
	state:   State,
	driver:  game.Driver,
	car:     [2]game.Car,
	pd:      [2]f32, // distance a step ago, for drawing between
	gas:     bool,
	shift:   int,
	clock:   f32,
	lights:  f32,
	grind:   f32,
	t:       f32,
	best:    f32,
	record:  bool,
	tally:   [game.Driver][2]int,
}

app: App

ID_DRIVER :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_GAS :: 12
ID_GEAR :: 20

NAMES := [game.Driver]string{.Alone = "NOBODY", .Rookie = "ROOKIE", .Regular = "REGULAR", .Pro = "PRO"}

main :: proc() {
	buf: [16]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = f32(n) / 10}
	}
	for d in game.Driver {
		for i in 0 ..< 2 {
			if v, ok := gfx.store_get(fmt.tprintf("tally%d-%d", int(d), i), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok {app.tally[d][i] = n}
			}
		}
	}
	app.driver = .Rookie
}

start :: proc() {
	s := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.reset(&app.car[0], s)
	game.reset(&app.car[1], s * 31 + 7)
	app.pd = {}
	app.state = .Lights
	app.lights = 2.4
	app.clock = 0
	app.shift = 0
	app.gas = false
	gfx.tone(440, 90, .Square, 0.05); gfx.tone(440, 90, .Square, 0.05, 800); gfx.tone(440, 90, .Square, 0.05, 1600)
}

gear :: proc(n: int) {
	if app.state != .Racing || app.car[0].blown || n <= app.car[0].gear {return}
	if app.gas { // "don't shift while accelerating"
		app.grind = 0.5
		gfx.noise(120, 0.12)
		return
	}
	app.shift = n
	gfx.tone(180, 40, .Square, 0.05)
}

finish :: proc() {
	app.state = .Over
	c := &app.car[0]
	v := c.s * 4
	app.record = !c.blown && v > app.best + 0.05
	if app.record {
		app.best = v
		gfx.store_set("best", fmt.tprintf("%d", int(v * 10 + 0.5)))
	}
	won := !c.blown
	if app.driver != .Alone {
		w := game.winner(c, &app.car[1])
		won = w == 0
		if w >= 0 {
			app.tally[app.driver][w] += 1
			gfx.store_set(fmt.tprintf("tally%d-%d", int(app.driver), w), fmt.tprintf("%d", app.tally[app.driver][w]))
		}
	}
	if won {
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
	} else {
		gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.grind -= d
	#partial switch app.state {
	case .Lights:
		app.lights -= d
		if app.lights <= 0 {
			app.state = .Racing
			gfx.tone(880, 240, .Square, 0.05)
		}
	case .Racing:
		app.clock += d
		for app.clock >= game.STEP_SECONDS && app.state == .Racing {
			app.clock -= game.STEP_SECONDS
			app.pd = {app.car[0].distance, app.car[1].distance}
			c := &app.car[0]
			was := c.blown
			game.advance(c, app.gas && app.shift == 0, app.shift)
			app.shift = 0
			if c.blown && !was {
				gfx.noise(900, 0.25)
			} else if !c.blown {
				gfx.tone(40 + c.t * 4, 150, .Saw, app.gas ? 0.05 : 0.025)
			}
			if app.driver != .Alone {
				gas, shift := game.drive(&app.car[1], app.driver)
				game.advance(&app.car[1], gas, shift)
			}
			if c.step >= game.STEPS || c.blown && app.driver == .Alone {finish()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if c == gfx.KEY_SPACE && (app.state == .Racing || app.state == .Lights) {
		app.gas = down != 0
		return
	}
	if down != 1 {return}
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	switch app.state {
	case .Title:
		switch c {
		case '1' ..= '4':
			app.driver = game.Driver(c - '1')
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		}
	case .Racing:
		if c >= '1' && c <= '4' {gear(c - '0')}
	case .Over:
		if c == gfx.KEY_ENTER {start()} // not SPACE: it may still be the accelerator
	case .Lights:
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.gas = false}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_GEAR:
		gear(id - ID_GEAR)
	case id >= ID_DRIVER && id < ID_DRIVER + len(game.Driver):
		app.driver = game.Driver(id - ID_DRIVER)
	case id == ID_PLAY:
		start()
	case id == ID_MENU:
		app.state = .Title
	case id == ID_GAS:
		app.gas = true
	}
}

// ---- drawing ----

STRIP :: 1300.0 // the distance across the strip

car_art :: proc(x, y: int, col: u32, blown: bool) {
	gfx.rect(x, y + 8, 40, 4, col)
	gfx.rect(x + 6, y + 2, 12, 6, col)
	gfx.rect(x + 4, y + 10, 8, 8, TEXT)
	gfx.rect(x + 34, y + 12, 5, 5, TEXT)
	gfx.rect(x - 2, y, 4, 8, col)
	if blown {
		for i in 0 ..< 5 {
			r := int(app.t * 20 + f32(i * 7)) % 18
			gfx.rect(x + 4 - r, y - 2 - (i * 5 + r) % 12, 4, 4, i % 2 == 0 ? u32(RED) : u32(GOLD))
		}
	}
}

draw_strip :: proc() {
	gfx.rect(0, 0, W, 116, 0x141c18)
	lanes := app.driver == .Alone ? 1 : 2
	for i in 0 ..< lanes {
		y := 18 + i * 50
		gfx.rect(0, y + 28, W, 2, 0x2c3a32)
		f := app.state == .Racing ? min(1, app.clock / game.STEP_SECONDS) : 1
		d := app.pd[i] + (app.car[i].distance - app.pd[i]) * f
		x := 6 + int(d * (W - 60) / STRIP)
		car_art(x, y + 6, i == 0 ? GOLD : BLUE, app.car[i].blown)
		gfx.text(6, y - 8, i == 0 ? "YOU" : NAMES[app.driver], i == 0 ? GOLD : BLUE)
	}
	gfx.rect(W - 12, 8, 2, 100, DIM)
	if app.state == .Lights {
		n := 3 - int(app.lights / 0.8)
		for i in 0 ..< 3 {gfx.rect(W / 2 - 40 + i * 28, 40, 20, 20, i < n ? RED : 0x2c3a32)}
	}
}

// One gauge as lines 50 to 80 lay it out: numbers every five characters, the bar between two rules.
gauge :: proc(y: int, name: string, unit: int, value: f32, col: u32) {
	gfx.rect(X0, y + 12, 61 * 8, 4, DIM)
	gfx.rect(X0, y + 44, 61 * 8, 4, DIM)
	for i in 1 ..= 12 {
		x := X0 + i * 40
		gfx.rect(x, y + 16, 1, 28, 0x24322a)
		gfx.text_c(x, y, fmt.tprintf("%d", i * unit), DIM)
	}
	gfx.rect(X0, y + 20, int(value * 8), 20, col)
	gfx.text_c(W / 2, y + 54, name, TEXT)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	c := &app.car[0]
	draw_strip()
	gauge(128, "SPEEDOMETER", 20, c.s, BLUE)
	gauge(204, "TACHOMETER X 1000", 1, c.t, c.blown ? RED : c.t > 47 ? GOLD : GREEN)
	gfx.rect(X0 + 51 * 8, 220, 4 * 8, 3, GOLD)
	gfx.rect(X0 + 55 * 8, 220, 6 * 8, 3, RED)
	gfx.text(X0 + 45 * 8, 258, "DANGER", GOLD)
	gfx.text(X0 + 52 * 8, 258, "BLOWOUT", RED)
	gfx.text(X0, 258, "SAFE", GREEN)

	y := 284
	gfx.text(X0, y + 8, "GEAR", DIM)
	gfx.rect(X0 + 44, y, 28, 24, BTN)
	gfx.text(X0 + 50, y + 4, fmt.tprintf("%d", c.gear), app.grind > 0 ? RED : GOLD, 2)
	gfx.text(X0 + 90, y + 4, fmt.tprintf("%d MPH", game.mph(c)), TEXT, 2)
	left := app.state == .Lights ? f32(1) : 1 - f32(c.step) / game.STEPS
	gfx.text(300, y + 8, "TIME", DIM)
	gfx.frame(340, y + 4, 160, 16, DIM)
	gfx.rect(342, y + 6, int(156 * left), 12, left < 0.2 ? RED : TEXT)

	gfx.rect(0, 316, W, H - 316, 0x0e1612)
	if app.state == .Over {
		draw_over()
		return
	}
	gas_on := app.gas
	gfx.rect(8, 328, 220, 140, gas_on ? GREEN : BTN)
	gfx.frame(8, 328, 220, 140, DIM)
	gfx.text_c(118, 380, "GAS", gas_on ? INK : TEXT, 4)
	gfx.text_c(118, 424, "HOLD (SPACE)", gas_on ? INK : DIM)
	gfx.zone(8, 328, 220, 140, ID_GAS)
	for i in 1 ..= 4 {
		x := 240 + (i - 1) * 67
		on := c.gear == i
		gfx.rect(x, 328, 60, 100, on ? GOLD : BTN)
		gfx.frame(x, 328, 60, 100, DIM)
		gfx.text_c(x + 30, 362, fmt.tprintf("%d", i), on ? INK : TEXT, 4)
		gfx.zone(x, 328, 60, 100, ID_GEAR + i)
	}
	msg := "LET GO OF THE GAS TO SHIFT UP"
	col: u32 = DIM
	if app.grind > 0 {msg = "MISSED IT! LET GO OF THE GAS"; col = RED}
	if c.blown {msg = "YOU HAD AN ENGINE BLOWOUT!"; col = RED}
	if app.state == .Lights {msg = "GET READY..."; col = GOLD}
	gfx.text_c(374, 444, msg, col)
}

draw_over :: proc() {
	c := &app.car[0]
	y := 326
	if app.driver != .Alone {
		w := game.winner(c, &app.car[1])
		msg := w == 0 ? "YOU WIN THE RACE!" : w == 1 ? fmt.tprintf("%s WINS THE RACE", NAMES[app.driver]) : "A DEAD HEAT!"
		gfx.text_c(W / 2, y, msg, w == 1 ? RED : GREEN, 2)
	} else {
		gfx.text_c(W / 2, y, c.blown ? "ENGINE BLOWOUT!" : "RUN OVER", c.blown ? RED : GREEN, 2)
	}
	if c.blown {
		gfx.text_c(W / 2, y + 24, fmt.tprintf("YOU HAD AN ENGINE BLOWOUT AT %d RPM", c.blow_rpm), RED)
	} else {
		v := game.verdict(c)
		said := v == .Pro ? "PRO!" : v == .Good ? "GOOD!" : v == .Fair ? "NOT BAD. OVER 130 IS GOOD." : "OVER 130 IS GOOD."
		gfx.text_c(W / 2, y + 24, fmt.tprintf("FINAL SPEED: %.1f MPH. %s", c.s * 4, said), TEXT)
	}
	note := app.record ? "A NEW BEST SPEED!" : app.best > 0 ? fmt.tprintf("BEST SPEED: %.1f MPH", app.best) : ""
	if app.driver != .Alone {
		gfx.text_c(W / 2, y + 40, fmt.tprintf("%s RAN %.1f MPH", NAMES[app.driver], app.car[1].s * 4), BLUE)
		gfx.text_c(W / 2, y + 72, fmt.tprintf("AGAINST %s: WON %d, LOST %d", NAMES[app.driver], app.tally[app.driver][0], app.tally[app.driver][1]), DIM)
	}
	gfx.text_c(W / 2, y + 56, note, app.record ? GREEN : DIM)
	gfx.button(W / 2 - 112, y + 100, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 80, y + 106, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "DRAG RACE", GOLD, 4)
	lines := [?]string {
		"HOLD SPACE FOR GAS, AND SHIFT GEARS WITH 1 TO 4. YOU ARE",
		"ALREADY IN FIRST GEAR.",
		"",
		"LET GO OF THE GAS TO SHIFT, THEN GET BACK ON IT. EACH",
		"GEAR CLIMBS MORE SLOWLY THAN THE LAST. LET THE TACHOMETER",
		"GO TOO HIGH, PAST 10, AND THE ENGINE WILL BLOW.",
		"",
		"ALWAYS WATCH YOUR TACH! OVER 130 MPH IS GOOD, AND OVER",
		"135 IS PRO.",
	}
	for l, i in lines {gfx.text(28, 72 + i * 14, l, TEXT)}
	gfx.text(28, 220, "IN THE OTHER LANE", DIM)
	x := 28
	for d in game.Driver {
		lit := app.driver == d
		x += gfx.button(x, 236, fmt.tprintf("%d %s", int(d) + 1, NAMES[d]), ID_DRIVER + int(d), lit ? INK : TEXT, lit ? GOLD : BTN) + 10
	}
	gfx.text(28, 262, app.driver == .Alone ? "JUST YOU AND THE SPEEDOMETER." : "FURTHEST DOWN THE STRIP WHEN TIME RUNS OUT WINS.", DIM)
	gfx.button(W / 2 - 104, 300, "RACE (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.best > 0 {gfx.text_c(W / 2, 346, fmt.tprintf("BEST SPEED: %.1f MPH", app.best), GREEN)}
	gfx.text_c(W / 2, 430, "AFTER \"DRAG RACE\" BY CHRIS FREUND", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, DECEMBER 1979).", DIM)
}
