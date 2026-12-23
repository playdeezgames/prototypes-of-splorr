#+build js
package main

// Deadstick's page: the listing's instruments, horizon, roll bug and map, drawn smoothly between the
// steps of the flight. An arrow held down is felt once each step, as it was. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x05080c
GLASS :: 0x0a1218
PANEL :: 0x10161e
TEXT :: 0xd8f0e0
DIM :: 0x6c8890
GOLD :: 0xf4c542
RED :: 0xf0583a
GREEN :: 0x7ae08a
BLUE :: 0x6ab8f0
BTN :: 0x1c2834
INK :: 0x05080c

STEP_SECONDS :: 1.25

SKILLS := [game.Skill]string{.Chimp = "CHIMP", .Rookie = "ROOKIE", .Astropilot = "ASTROPILOT", .Ace = "ACE"}
ABOUT := [game.Skill]string {
	.Chimp      = "THE AUTOPILOT FLIES. SIT BACK, WATCH, AND ENJOY YOUR BANANA.",
	.Rookie     = "YOU FLY. FIDO AND GUIDO TELL YOU WHAT THEY WOULD DO.",
	.Astropilot = "AS ROOKIE, WITH TURBULENCE, FAULTS AND A POOR RADIO.",
	.Ace        = "NO AUTOPILOT, NO ADVICE, AND EVERYTHING GOES WRONG.",
}
STARTS := [game.Start]string{.Reentry = "REENTRY", .Approach = "TRAFFIC PATTERN", .Landing = "FINAL APPROACH"}
FROM := [game.Start]string {
	.Reentry  = "MACH 10, 30 MILES UP, 400 MILES OUT. ABOUT 3 MINUTES.",
	.Approach = "MACH 3, 50 MILES OUT. A MINUTE AND A HALF.",
	.Landing  = "THE LAST 8 MILES. LESS THAN A MINUTE.",
}

State :: enum {
	Title,
	Manual,
	Fly,
	Down,
}

App :: struct {
	state:  State,
	f, was: game.Flight,
	skill:  game.Skill,
	start:  game.Start,
	clock:  f32,
	fast:   bool,
	held:   [4]bool, // up, down, left, right
	fresh:  [4]bool, // pressed since the last step, and already felt
	best:   [4][3]int,
	record: bool,
	t:      f32,
}

app: App

ID_SKILL :: 1
ID_START :: 5
ID_PLAY :: 10
ID_MENU :: 11
ID_MANUAL :: 12
ID_FAST :: 13
ID_AUTO :: 14
ID_LEVEL :: 15
ID_ARROW :: 20 // up, down, left, right

main :: proc() {
	app.skill = .Rookie
	app.start = .Landing
	buf: [16]u8
	for s in 0 ..< 4 {
		for k in 0 ..< 3 {
			app.best[s][k] = -999
			if v, ok := gfx.store_get(fmt.tprintf("best%d%d", s, k), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok {app.best[s][k] = n}
			}
		}
	}
}

play :: proc() {
	game.start(&app.f, app.skill, app.start, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.was = app.f
	app.state = .Fly
	app.clock = 0
	app.held, app.fresh = {}, {}
	app.record = false
	gfx.noise(900, 0.05)
}

feel :: proc(k: int) {
	switch k {
	case 0:
		game.nose(&app.f, true)
	case 1:
		game.nose(&app.f, false)
	case 2:
		game.bank(&app.f, -15)
	case 3:
		game.bank(&app.f, 15)
	}
}

press :: proc(k: int) {
	if app.state != .Fly {return}
	app.held[k] = true
	if app.f.skill == .Chimp {return}
	take_over()
	app.fresh[k] = true
	feel(k)
	gfx.tone(k < 2 ? 520 : 440, 25, .Triangle, 0.05)
}

// Touching the stick takes it back from the autopilot.
take_over :: proc() {if app.f.auto {game.switch_auto(&app.f)}}

on_step :: proc() {
	f := &app.f
	if !f.auto {
		for k in 0 ..< 4 {if app.held[k] && !app.fresh[k] {feel(k)}}
	}
	app.fresh = {}
	app.was = f^
	before := [2]int{f.fido, f.guido}
	fault := f.fault
	if game.turn(f) != .None {
		app.state = .Down
		finish()
		return
	}
	if game.heard(f) && (f.fido != 0 && f.fido != before[0] || f.guido != 0 && f.guido != before[1]) {gfx.tone(880, 50, .Triangle, 0.05); gfx.tone(1100, 50, .Triangle, 0.05, 70)}
	if f.fault != .None && fault == .None {gfx.noise(250, 0.1)}
	if warning(f) != "" {gfx.tone(220, 90, .Saw, 0.05); gfx.tone(220, 90, .Saw, 0.05, 160)}
}

finish :: proc() {
	f := &app.f
	safe := f.ending == .Down && game.wrecks(f) == {}
	if safe {
		for n, i in ([5]f32{392, 523, 659, 784, 1047}) {gfx.tone(n, 160, .Square, 0.04, 300 + f32(i) * 130)}
		gfx.noise(400, 0.1)
	} else {gfx.noise(900, 0.25); gfx.tone(70, 700, .Saw, 0.08)}
	s, k := int(f.skill), int(f.start)
	n := game.score(f)
	app.record = safe && f.skill != .Chimp && n > app.best[s][k]
	if app.record {
		app.best[s][k] = n
		gfx.store_set(fmt.tprintf("best%d%d", s, k), fmt.tprintf("%d", n))
	}
}

// Lines 322 to 325.
warning :: proc(f: ^game.Flight) -> string {
	switch {
	case f.vi > 350:
		return "SPEED TOO HIGH: PITCH UP!"
	case game.mach(f) < 1 && (f.vi < 150 || f.a > 15 && f.h > 2000):
		return "STALL WARNING: PITCH DOWN!"
	case abs(f.r) > 60:
		return "BANK TOO STEEP"
	case f.h < 50 && f.hd < -10:
		return "SINK RATE HIGH"
	}
	return ""
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.state == .Fly {
		app.clock += d * (app.fast ? 2.5 : 1) / STEP_SECONDS
		if app.clock >= 1 {
			app.clock -= 1
			on_step()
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
	arrow := c == gfx.KEY_UP ? 0 : c == gfx.KEY_DOWN ? 1 : c == gfx.KEY_LEFT ? 2 : c == gfx.KEY_RIGHT ? 3 : -1
	if arrow >= 0 {
		if down == 0 {app.held[arrow] = false}
		if down == 1 {press(arrow)}
		return
	}
	if down != 1 {return}
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	#partial switch app.state {
	case .Title:
		switch c {
		case '0' ..= '3':
			app.skill = game.Skill(c - '0')
		case 'S':
			app.start = game.Start((int(app.start) + 1) % 3)
		case 'H':
			app.state = .Manual
		case gfx.KEY_ENTER:
			play()
		}
	case .Manual:
		if c == gfx.KEY_ENTER {app.state = .Title}
	case .Fly:
		f := &app.f
		switch c {
		case 'A':
			game.switch_auto(f)
		case 'T':
			app.fast = !app.fast
		case gfx.KEY_SPACE, 'W':
			level()
		case '1':
			if !f.auto {game.auto_pitch(f)}
		case '2':
			if !f.auto {game.auto_roll(f)}
		case ',':
			if f.skill != .Chimp {take_over(); f.r = -45}
		case '.':
			if f.skill != .Chimp {take_over(); f.r = 45}
		}
	case .Down:
		if c == gfx.KEY_ENTER {play()}
	}
}

level :: proc() {
	if app.f.skill == .Chimp || app.state != .Fly {return}
	take_over()
	app.f.r = 0
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.held = {}}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_ARROW && id < ID_ARROW + 4:
		press(id - ID_ARROW)
	case id >= ID_SKILL && id < ID_SKILL + 4:
		app.skill = game.Skill(id - ID_SKILL)
	case id >= ID_START && id < ID_START + 3:
		app.start = game.Start(id - ID_START)
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.state = .Title
	case id == ID_MANUAL:
		app.state = .Manual
	case id == ID_FAST:
		app.fast = !app.fast
	case id == ID_AUTO:
		if app.state == .Fly {game.switch_auto(&app.f)}
	case id == ID_LEVEL:
		level()
	}
}

// ---- drawing ----

mix :: proc(a, b: f32) -> f32 {return a + (b - a) * clamp(app.clock, 0, 1)}

// Something between the last step and this one, for the needles. The stick itself is felt at once.
shown :: proc() -> (s: game.Flight) {
	s = app.f
	if app.state != .Fly {return}
	w := &app.was
	s.v, s.h, s.hd = mix(w.v, s.v), mix(w.h, s.h), mix(w.hd, s.hd)
	s.g, s.vi, s.dr = mix(w.g, s.g), mix(w.vi, s.vi), mix(w.dr, s.dr)
	turn := app.f.br - w.br
	if turn > math.PI {turn -= 2 * math.PI}
	if turn < -math.PI {turn += 2 * math.PI}
	s.br = w.br + turn * clamp(app.clock, 0, 1)
	return
}

dial :: proc(x, y: int, name, value: string, col: u32 = TEXT, want := "") {
	gfx.text(x, y, name, DIM)
	gfx.text(x, y + 12, value, col, 2)
	if len(want) > 0 {gfx.text(x, y + 32, want, 0x4a7a90)}
}

AX :: 136
AW :: 240
AY :: 22
AH :: 124
MY :: 154
MH :: 164

draw_horizon :: proc(f: ^game.Flight) {
	cx, cy := f32(AX + AW / 2), f32(AY + AH / 2)
	slope := math.tan(f.r / game.KD)
	mid := cy + game.pitch(f) * 1.8
	for x := AX; x < AX + AW; x += 4 {
		// banked right, the world leans left
		y := int(clamp(mid - (f32(x) + 2 - cx) * slope, AY, AY + AH)) / 2 * 2
		gfx.rect(x, AY, 4, y - AY, 0x16344e)
		gfx.rect(x, y, 4, AY + AH - y, 0x4a3420)
		if y > AY && y < AY + AH - 2 {gfx.rect(x, y, 4, 2, TEXT)}
	}
	// the wings, which do not move
	gfx.rect(int(cx) - 36, int(cy), 24, 4, GOLD)
	gfx.rect(int(cx) + 12, int(cy), 24, 4, GOLD)
	gfx.rect(int(cx) - 2, int(cy) - 6, 4, 10, GOLD)
	// the roll bug points at the sky: marks at level and thirty degrees either way
	for k in ([3]int{-1, 0, 1}) {gfx.rect(int(cx) + k * 45 - 1, AY, 3, 8, DIM)}
	if app.f.skill == .Rookie && !f.auto && f.h > 2000 {gfx.rect(int(cx - f.rc * 1.5) - 4, AY + 9, 8, 3, 0x4a90b0)}
	gfx.rect(int(cx - f.r * 1.5) - 4, AY + 2, 8, 6, GREEN)
	gfx.frame(AX, AY, AW, AH, DIM)
}

draw_map :: proc(f: ^game.Flight) {
	gfx.rect(AX, MY, AW, MH, GLASS)
	cx, y0 := AX + AW / 2, MY + MH - 14
	scale: f32 = 7 // pixels a mile, less when it is further than twenty
	if f.dr > 20 {scale = 140 / f.dr}
	dot :: proc(cx, y0: int, right, up: f32, col: u32, s: int) {
		x := clamp(cx + int(right), AX + 4, AX + AW - 5)
		y := clamp(y0 - int(up), MY + 4, MY + MH - 5)
		gfx.rect(x - s / 2, y - s / 2, s, s, col)
	}
	// where this bank will have you in half a minute and a minute
	for k in 1 ..= 2 {
		secs := f32(k) * 30
		run := secs * f.v * game.KNOTS_TO_NM
		off := 0.5 * f.pull * secs * secs * game.KNOTS_TO_NM
		dot(cx, y0, off * scale, run * scale, DIM, 4)
	}
	ax, ay := game.aside(f), game.ahead(f)
	if f.dr < 20 { // the runway, five miles long, as seen on this heading
		for k in 0 ..= 5 {dot(cx, y0, ax * scale, (ay + f32(k)) * scale, 0x56707c, 6)}
	}
	dot(cx, y0, ax * scale, ay * scale, int(app.t * 3) % 2 == 0 ? GOLD : 0xffffff, 8)
	gfx.rect(cx - 1, y0 - 8, 3, 18, GREEN)
	gfx.rect(cx - 5, y0 + 2, 11, 3, GREEN)
	gfx.frame(AX, MY, AW, MH, DIM)
	gfx.text(AX + 6, MY + MH - 12, f.dr > 20 ? fmt.tprintf("%d NM", int(160 / scale)) : "", DIM)
}

signed :: proc(n: int) -> string {return n > 0 ? fmt.tprintf("+%d", n) : fmt.tprintf("%d", n)}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.state {
	case .Title:
		draw_title()
	case .Manual:
		draw_manual()
	case .Fly:
		draw_fly()
	case .Down:
		draw_down()
	}
}

draw_fly :: proc() {
	s := shown()
	f := &s
	m := game.mach(f)
	phase := f.h < 2000 ? "FLARE" : m >= 3 ? "REENTRY" : m >= 1 || abs(game.bearing(f)) > 30 ? "TRAFFIC PATTERN" : "FINAL APPROACH"
	gfx.text(8, 6, phase, GOLD)
	gfx.text(W - 8 - 8 * len(SKILLS[f.skill]), 6, SKILLS[f.skill], DIM)
	gfx.text_c(W / 2, 6, fmt.tprintf("%d:%02d", int(f.time) / 60, int(f.time) % 60), DIM)
	help := f.skill == .Rookie && !f.auto
	low := f.h < 2000
	dial(10, 26, "IAS KNOTS", fmt.tprintf("%d", int(f.vi)), f.vi > 350 || m < 1 && f.vi < 150 ? RED : TEXT, low ? "LAND UNDER 220" : "")
	dial(10, 78, "MACH", fmt.tprintf("%.1f", m))
	dial(10, 122, "ALFA", fmt.tprintf("%.1f", f.a), TEXT, help && !low ? fmt.tprintf("WANT %.0f", f.ac) : "")
	dial(10, 178, "BANK", signed(int(f.r)), abs(f.r) > 60 ? RED : TEXT, help && !low ? fmt.tprintf("WANT %s", signed(int(f.rc))) : "")
	dial(10, 234, "BNG", signed(int(math.round(game.bearing(f)))), TEXT, help && !low ? fmt.tprintf("WANT %s", signed(int(f.bc))) : "")
	alt := f.h >= 10000 ? fmt.tprintf("%.1fK", f.h / 1000) : fmt.tprintf("%d", max(int(f.h), 0))
	dial(386, 26, "ALT FEET", alt, TEXT, m < 3 && !low ? fmt.tprintf("SLOPE %.0fK", 2 * game.dme(f)) : "")
	want := help && low ? fmt.tprintf("WANT %d", -int(f.h / 10)) : ""
	dial(386, 78, "RATE FT/SEC", signed(int(f.hd)), low && f.hd < -0.15 * f.h - 10 ? RED : TEXT, want)
	dial(386, 130, "DME MILES", fmt.tprintf(game.dme(f) > 100 ? "%.0f" : "%.1f", game.dme(f)))
	if game.over_runway(f) {gfx.text(386, 180, "OVER RUNWAY", GREEN)} else if game.ahead(f) < 0 {gfx.text(386, 180, "IT IS BEHIND", RED)}
	draw_horizon(f)
	draw_map(f)

	a := &app.f
	y := 324
	if warn := warning(a); warn != "" {
		if int(app.t * 4) % 2 == 0 {gfx.text_c(W / 2, MY + 8, warn, RED)}
	}
	if a.auto {gfx.text(10, y, "AUTOPILOT ON", GREEN)} else if game.heard(a) {
		if a.fido != 0 {gfx.text(10, y, fmt.tprintf("FIDO SAYS: PITCH %s", a.fido > 0 ? "UP" : "DOWN"), GOLD)}
		words := a.guido == 2 ? "ROLL LEVEL" : a.guido < 0 ? "ROLL LEFT" : "ROLL RIGHT"
		if a.guido != 0 {gfx.text(262, y, fmt.tprintf("GUIDO SAYS: %s", words), GOLD)}
	} else {gfx.text(10, y, a.skill == .Ace ? "RADIO DEAD" : "!#$%&* *&%# $&?!", DIM)}
	names := [game.Fault]string{.None = "", .Pitch = "PITCH CONTROL MALFUNCTION", .Roll = "ROLL CONTROL MALFUNCTION", .Turbulence = "TURBULENCE", .Silence = "RADIO MALFUNCTION"}
	gfx.text(10, y + 14, names[a.fault], RED)

	gfx.rect(0, 356, W, H - 356, PANEL)
	live := a.skill != .Chimp
	pad :: proc(x, y, w, h, k: int, label: string, live: bool) {
		on := app.held[k]
		gfx.rect(x, y, w, h, on ? GREEN : BTN)
		gfx.frame(x, y, w, h, live ? TEXT : DIM)
		gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? INK : live ? TEXT : DIM)
		gfx.zone(x, y, w, h, ID_ARROW + k)
	}
	pad(10, 364, 84, 106, 2, "< ROLL", live)
	pad(188, 364, 84, 106, 3, "ROLL >", live)
	pad(290, 364, 100, 50, 0, "NOSE UP", live)
	pad(290, 420, 100, 50, 1, "NOSE DOWN", live)
	gfx.rect(100, 364, 82, 106, BTN)
	gfx.frame(100, 364, 82, 106, live ? TEXT : DIM)
	gfx.text_c(141, 404, "LEVEL", live ? TEXT : DIM)
	gfx.text_c(141, 420, "(SPACE)", DIM)
	gfx.zone(100, 364, 82, 106, ID_LEVEL)
	if a.skill == .Rookie || a.skill == .Astropilot {gfx.button(400, 366, a.auto ? "A: AUTO ON" : "A: AUTO OFF", ID_AUTO, a.auto ? INK : TEXT, a.auto ? GREEN : BTN)}
	gfx.button(400, 396, app.fast ? "T: FAST" : "T: NORMAL", ID_FAST, app.fast ? INK : TEXT, app.fast ? GOLD : BTN)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_down :: proc() {
	f := &app.f
	w := game.wrecks(f)
	n := game.score(f)
	safe := f.ending == .Down && w == {}
	gfx.text_c(W / 2, 24, f.ending == .Bail_Out ? "B A I L   O U T !" : safe ? "A SAFE LANDING!" : "OH DEAR.", safe ? GREEN : RED, 3)
	y := 66
	if f.ending == .Bail_Out {
		gfx.text_c(W / 2, y, "OVER 400 KNOTS SHE COMES APART.", TEXT)
	} else {
		SAID := [game.Wreck]string{.Crashed = "YOU CRASHED INTO THE GROUND", .Gear = "YOU BROKE THE LANDING GEAR", .Tires = "YOU BURST THE TIRES", .Wing = "YOU BROKE A WING OFF", .Missed = "YOU MISSED THE RUNWAY"}
		for k in game.Wreck {if k in w {gfx.text(40, y, SAID[k], RED); y += 14}}
		y = 148
		row :: proc(y: int, name, value, limit: string, bad: bool) {
			gfx.text(40, y, name, DIM)
			gfx.text(200, y, value, bad ? RED : TEXT)
			gfx.text(320, y, limit, DIM)
		}
		row(y, "SINK RATE", fmt.tprintf("%d FT/SEC", int(-f.hd)), "UNDER 10", .Gear in w || .Crashed in w)
		row(y + 16, "AIRSPEED", fmt.tprintf("%d KNOTS", int(f.vi)), "UNDER 220", .Tires in w)
		row(y + 32, "BANK", fmt.tprintf("%d DEGREES", int(abs(f.r))), "UNDER 10", .Wing in w)
		row(y + 48, "DOWN THE RUNWAY", fmt.tprintf("%.1f MILES", -game.ahead(f)), "0 TO 5", game.ahead(f) > 0 || game.ahead(f) < -5)
		row(y + 64, "OFF THE MIDDLE", fmt.tprintf("%d FEET", int(6076 * abs(game.aside(f)))), "UNDER 6076", abs(game.aside(f)) >= 1)
	}
	if f.skill == .Chimp {
		gfx.text_c(W / 2, 270, safe ? "AUTOMATIC LANDING. NOT BAD FOR A CHIMP!" : "BLAME THE BANANA.", GOLD)
	} else {
		gfx.text(40, 250, fmt.tprintf("FIDO CALLED %d TIMES, GUIDO %d. AUTOPILOT USED %d.", f.fidos, f.guidos, f.autos), DIM)
		gfx.text(40, 272, fmt.tprintf("SCORE %d", n), GOLD, 2)
		k := app.best[int(f.skill)][int(f.start)]
		if app.record {gfx.text(200, 276, "YOUR BEST FROM HERE!", GREEN)} else if k > -999 {gfx.text(200, 276, fmt.tprintf("YOUR BEST: %d", k), DIM)}
		// lines 940 to 950
		says := n >= 90 ? "A TICKER TAPE PARADE IN YOUR HONOR" : n >= 75 ? "YOU BE PROMOTED TO *** ACE ***" : n >= 50 ? "YOU BE HIRED AS AN ASTROPILOT" : n >= 0 ? "YOU GET MORE TRAINING" : "SENDING A CHIMP NEXT TIME"
		gfx.text(40, 306, "HEADQUARTERS RECOMMENDS", DIM)
		gfx.text(40, 322, says, TEXT)
	}
	gfx.button(W / 2 - 112, 380, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_manual :: proc() {
	gfx.text(12, 10, "FLIGHT MANUAL", GOLD, 2)
	lines := [?]string {
		"YOU HAVE NO ENGINE. NOSE UP GIVES LIFT BUT COSTS SPEED;",
		"NOSE DOWN GETS IT BACK. BANK TO TURN: BNG 0 IS STRAIGHT AHEAD.",
		"",
		"REENTRY, ABOVE MACH 3. ALFA STARTS AT 30 AND COMES DOWN 3 FOR",
		"EACH MACH: 27 AT 7, 24 AT 6, 15 AT 3. TOO CLOSE TOO SOON? TURN",
		"AWAY, BNG -30, TO USE UP THE SPEED.",
		"",
		"TRAFFIC PATTERN. BE AT TWICE THE DME: 20 MILES OUT, 40,000",
		"FEET. MUCH TOO HIGH? CIRCLE, WITH BNG -90. ALFA 9 TO 15, THEN",
		"BELOW MACH 1 FROM 4 TO 9.",
		"",
		"FINAL APPROACH. STRAIGHT IN, STILL AT TWICE THE DME, AT ABOUT",
		"300 KNOTS.",
		"",
		"FLARE, BELOW 2000 FEET. WINGS LEVEL. NOSE UP AND DOWN NOW SET",
		"HOW FAST YOU SINK: A TENTH OF YOUR HEIGHT IS RIGHT. HOLD THE",
		"NOSE UP UNTIL THE SPEED IS UNDER 220, THEN LET HER DOWN AT",
		"LESS THAN 10 FEET A SECOND.",
		"",
		"ARROWS   PITCH AND ROLL (HOLD FOR MORE)",
		"SPACE    WINGS LEVEL       , AND .  BANK 45 LEFT OR RIGHT",
		"A        AUTOPILOT         T        TIME, FASTER OR NOT",
		"1 AND 2  DO AS FIDO OR GUIDO WOULD, ONCE",
		"",
		"EACH CALL FROM THE GROUND AND EACH USE OF THE AUTOPILOT COSTS",
		"A POINT. A WRECK COSTS 50.",
	}
	for l, i in lines {gfx.text(8, 40 + i * 15, l, i < 19 ? TEXT : DIM)}
	gfx.button(W / 2 - 56, 446, "BACK (ENTER)", ID_MENU, INK, GOLD)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "DEADSTICK", GOLD, 4)
	lines := [?]string {
		"THE SPACE SHUTTLE IS THE WORLD'S FASTEST GLIDER. BRING HER",
		"DOWN FROM THE EDGE OF SPACE TO A RUNWAY FIVE MILES LONG. THERE",
		"IS NO ENGINE, SO THERE IS NO SECOND TRY.",
	}
	for l, i in lines {gfx.text(8, 66 + i * 14, l, TEXT)}
	gfx.text(12, 124, "WHO FLIES?", DIM)
	x := 12
	for k in game.Skill {
		lit := app.skill == k
		x += gfx.button(x, 140, fmt.tprintf("%d %s", int(k), SKILLS[k]), ID_SKILL + int(k), lit ? INK : TEXT, lit ? GOLD : BTN) + 12
	}
	gfx.text(12, 162, ABOUT[app.skill], DIM)
	gfx.text(12, 196, "S: FROM WHERE?", DIM)
	x = 12
	for k in game.Start {
		lit := app.start == k
		w := gfx.button(x, 212, STARTS[k], ID_START + int(k), lit ? INK : TEXT, lit ? GOLD : BTN)
		if b := app.best[int(app.skill)][int(k)]; b > -999 {gfx.text(x + 2, 234, fmt.tprintf("BEST %d", b), GREEN)}
		x += w + 12
	}
	gfx.text(12, 250, FROM[app.start], DIM)
	gfx.button(40, 290, "H: MANUAL", ID_MANUAL, INK, BLUE, 2)
	gfx.button(W / 2 - 8, 290, "FLY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 350, "NEW TO THIS? WATCH THE CHIMP LAND ONCE, THEN TRY THE FINAL", DIM)
	gfx.text_c(W / 2, 364, "APPROACH AS A ROOKIE.", DIM)
	gfx.text_c(W / 2, 430, "AFTER \"DEADSTICK\" BY AL RAGSDALE", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, FEBRUARY 1980).", DIM)
}
