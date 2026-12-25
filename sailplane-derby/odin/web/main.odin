#+build js
package main

// Sailplane Derby's page: the sky from the cockpit, the instruments, and a map. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
VIEW :: 210 // the sky is above this line, the panel below
FOCUS :: 440 // pixels for a tangent of 1

BG :: 0x181c24
TEXT :: 0xf0f4ff
DIM :: 0x8890a8
GOLD :: 0xffd048
RED :: 0xff7060
GREEN :: 0x70e890
BTN :: 0x2c3448
INK :: 0x10141c
MAP_X :: 312
MAP_Y :: 218
MAP_W :: 192

SKIES := [game.Sky]string{.Weak = "WEAK", .Moderate = "MODERATE", .Strong = "STRONG"}
WINDS := [game.Wind]string{.Light = "LIGHT", .Fresh = "FRESH", .Hard = "HARD"}
TASKS := [game.Length]string{.Short = "SHORT", .Middle = "MIDDLE", .Long = "LONG"}
HUE := [game.PILOTS]u32{0xffffff, 0xffd048, 0x80d0ff}
RATES := [3]f32{10, 20, 40}
ZOOMS := [3]f32{4, 16, game.WORLD}

Screen :: enum {Title, Brief, Fly, Result}
Spot :: struct {p: game.V, up: bool}
Score :: struct {done: bool, watch, mph, miles: f32}

App :: struct {
	screen: Screen,
	g:      game.Game,
	day:    game.Day,
	sky:    game.Sky,
	wind:   game.Wind,
	miles:  game.Length,
	pilots: int,
	pilot:  int,
	wait:   int,
	scores: [game.PILOTS]Score,
	best:   [game.Sky][game.Length]int, // tenths of a mile an hour
	record: bool,
	paused: bool,
	rate:   int,
	zoom:   int,
	quiet:  bool,
	hand:   f32, // the stick is held to one side
	beep:   f32,
	trail:  [90]Spot,
	ntrail: int,
	mark:   f32,
	note:   string,
	note_t: f32,
	note_c: u32,
	t:      f32,
}

app: App

ID_SKY :: 1
ID_WIND :: 4
ID_MILES :: 7
ID_PILOTS :: 10
ID_LUCK :: 13
ID_PLAY :: 14
ID_MENU :: 15
ID_WAIT :: 16
ID_GO :: 20
ID_LEFT :: 21
ID_RIGHT :: 22
ID_LEVEL :: 23
ID_SLOW :: 24
ID_FAST :: 25
ID_START :: 26
ID_AGAIN :: 27
ID_ZOOM :: 28
ID_RATE :: 29
ID_SOUND :: 30
ID_PAUSE :: 31
ID_NEXT :: 32
ID_SAME :: 33

best_key :: proc(s: game.Sky, l: game.Length) -> string {return fmt.tprintf("best%d%d", int(s), int(l))}

main :: proc() {
	app.sky, app.wind, app.miles, app.pilots = .Moderate, .Light, .Short, 1
	app.rate, app.zoom, app.wait = 1, 1, 1
	buf: [16]u8
	for s in game.Sky {for l in game.Length {
		if v, ok := gfx.store_get(best_key(s, l), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[s][l] = n}
		}
	}}
}

tell :: proc(s: string, col: u32 = GOLD) {app.note, app.note_t, app.note_c = s, 2.6, col}

brief :: proc(same: bool) {
	if !same {app.day = game.make_day(app.sky, app.wind, app.miles, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))}
	app.pilot, app.scores = 0, {}
	app.screen = .Brief
	gfx.tone(440, 80, .Triangle, 0.08)
}

take_off :: proc() {
	game.launch(&app.g, app.day, app.wait)
	app.screen, app.paused, app.record, app.hand, app.ntrail, app.mark = .Fly, false, false, 0, 0, 0
	heard()
}

chime :: proc(f: []f32, ms: f32 = 90) {for x, i in f {gfx.tone(x, ms, .Triangle, 0.09, f32(i) * ms)}}

heard :: proc() {
	g := &app.g
	e := g.events
	g.events = {}
	if .Launch in e {gfx.noise(500, 0.05); tell("OFF THE TOW. FIND THE THERMAL THAT IS CLOSE BY.")}
	if .Relaunch in e {gfx.noise(500, 0.05); tell("RELAUNCHED. THE WATCH STARTS AGAIN."); app.ntrail = 0}
	if .Not_Relaunch in e {gfx.tone(160, 160, .Saw, 0.06); tell(g.again ? "YOU HAVE HAD YOUR ONE RELAUNCH." : "NO RELAUNCH AFTER THE FIRST HOUR.", RED)}
	if .Start in e {chime({523, 784}); tell("A GOOD START. THE WATCH IS RUNNING.", GREEN)}
	if .Not_Start in e {
		gfx.tone(160, 160, .Saw, 0.06)
		tell(g.leg > 0 ? "NO NEW START AFTER THE FIRST TURN." : g.h > game.GATE ? "NOT A START: YOU ARE ABOVE 3281 FEET." : "NOT A START: GO BACK TO THE FIELD.", RED)
	}
	if .Turn in e {chime({523, 659, 784}); tell(g.leg == 1 ? "TURN ONE IS GOOD. ON TO TURN TWO." : "TURN TWO IS GOOD. NOW HOME.", GREEN)}
	if .High in e {gfx.tone(160, 160, .Saw, 0.06); tell("TOO HIGH TO FINISH. COME DOWN BELOW 3281 FEET.", RED)}
	if .In_Cloud in e {gfx.noise(400, 0.03); tell("IN THE CLOUD. WATCH THE COMPASS.", INK)}
	if .Out_Cloud in e {tell("OUT OF THE CLOUD.")}
	if .Finish in e {
		chime({523, 659, 784, 1047}, 130)
		n := int(math.round(game.average(g) * 10))
		if n > app.best[app.day.sky][app.day.miles] {
			app.best[app.day.sky][app.day.miles], app.record = n, true
			gfx.store_set(best_key(app.day.sky, app.day.miles), fmt.tprintf("%d", n))
		}
	}
	if .Landed in e {chime({392, 330, 262}, 180)}
}

next :: proc() {
	g := &app.g
	app.scores[app.pilot] = {g.end == .Finished, g.watch, game.average(g), game.made(g)}
	app.pilot += 1
	app.screen = app.pilot < app.pilots ? .Brief : .Result
	gfx.tone(440, 80, .Triangle, 0.08)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	app.note_t = max(app.note_t - d, 0)
	g := &app.g
	if app.screen == .Fly && !app.paused && g.end == .Flying {
		if app.hand != 0 {game.steer(g, app.hand * 75 * d)}
		hours := d * RATES[app.rate] / 3600
		game.step(g, hours)
		for &s in app.trail[:app.ntrail] {s.p.x += game.wind(&g.day) * hours}
		app.mark += hours * 3600
		if app.mark > 4 {
			app.mark = 0
			if app.ntrail == len(app.trail) {
				copy(app.trail[:], app.trail[1:])
				app.ntrail -= 1
			}
			app.trail[app.ntrail] = {g.p, g.vario > 0}
			app.ntrail += 1
		}
		if g.events != {} {heard()}
		app.beep -= d
		if app.beep <= 0 && g.vario > 0.3 && !app.quiet {
			gfx.tone(480 + g.vario * 60, 60, .Triangle, 0.05)
			app.beep = clamp(0.5 - g.vario * 0.035, 0.14, 0.5)
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

act :: proc(id: int) {
	g := &app.g
	switch id {
	case ID_SKY ..< ID_SKY + 3: app.sky = game.Sky(id - ID_SKY)
	case ID_WIND ..< ID_WIND + 3: app.wind = game.Wind(id - ID_WIND)
	case ID_MILES ..< ID_MILES + 3: app.miles = game.Length(id - ID_MILES)
	case ID_PILOTS ..< ID_PILOTS + 3: app.pilots = id - ID_PILOTS + 1
	case ID_LUCK:
		app.sky = game.Sky(int(gfx.random() * 3) % 3)
		app.wind = game.Wind(int(gfx.random() * 3) % 3)
	case ID_PLAY: brief(false)
	case ID_SAME: brief(true)
	case ID_MENU: app.screen = .Title
	case ID_WAIT ..< ID_WAIT + 3: app.wait = id - ID_WAIT
	case ID_GO: take_off()
	case ID_LEVEL: game.level_out(g)
	case ID_SLOW: game.faster(g, -10)
	case ID_FAST: game.faster(g, 10)
	case ID_START: game.restart(g); heard()
	case ID_AGAIN: game.relaunch(g); heard()
	case ID_ZOOM: app.zoom = (app.zoom + 1) % 3
	case ID_RATE: app.rate = (app.rate + 1) % 3
	case ID_SOUND: app.quiet = !app.quiet
	case ID_PAUSE: app.paused = !app.paused
	case ID_NEXT: next()
	}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if app.screen == .Fly {
		switch c {
		case gfx.KEY_LEFT, 'A':
			if down == 1 {app.hand = -1; game.steer(&app.g, -4)} else if down == 0 && app.hand < 0 {app.hand = 0}
			return
		case gfx.KEY_RIGHT, 'D':
			if down == 1 {app.hand = 1; game.steer(&app.g, 4)} else if down == 0 && app.hand > 0 {app.hand = 0}
			return
		}
	}
	if down != 1 {return}
	if c == gfx.KEY_ESCAPE {
		app.screen = .Title
		return
	}
	switch app.screen {
	case .Title:
		switch c {
		case '1' ..= '3': act(ID_PILOTS + c - '1')
		case 'T': act(ID_SKY + (int(app.sky) + 1) % 3)
		case 'W': act(ID_WIND + (int(app.wind) + 1) % 3)
		case 'L': act(ID_MILES + (int(app.miles) + 1) % 3)
		case 'S': act(ID_LUCK)
		case gfx.KEY_ENTER: act(ID_PLAY)
		}
	case .Brief:
		switch c {
		case '0' ..= '2': act(ID_WAIT + c - '0')
		case gfx.KEY_ENTER: act(ID_GO)
		}
	case .Fly:
		if app.g.end != .Flying {
			if c == gfx.KEY_ENTER {act(ID_NEXT)}
			if c == 'R' && app.g.end == .Landed {act(ID_AGAIN)}
			return
		}
		switch c {
		case gfx.KEY_SPACE: act(ID_LEVEL)
		case gfx.KEY_UP, 'W': act(ID_FAST)
		case gfx.KEY_DOWN: act(ID_SLOW)
		case 'S': act(ID_START)
		case 'R': act(ID_AGAIN)
		case 'M': act(ID_ZOOM)
		case 'C': act(ID_RATE)
		case 'V': act(ID_SOUND)
		case 'P': act(ID_PAUSE)
		}
	case .Result:
		if c == gfx.KEY_ENTER {act(ID_PLAY)}
		if c == 'S' {act(ID_SAME)}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.hand = 0}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if id == ID_LEFT || id == ID_RIGHT {
		app.hand = id == ID_LEFT ? -1 : 1
		game.steer(&app.g, app.hand * 4)
		return
	}
	act(id)
}

// ---- drawing ----

hhmm :: proc(h: f32) -> string {
	m := int(h * 60)
	return fmt.tprintf("%d:%02d", m / 60, m % 60)
}

mix :: proc(a, b: u32, t: f32) -> (c: u32) {
	k := clamp(t, 0, 1)
	for s in ([3]u32{0, 8, 16}) {
		x, y := f32(a >> s & 255), f32(b >> s & 255)
		c |= u32(x + (y - x) * k) << s
	}
	return
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title: draw_title()
	case .Brief: draw_brief()
	case .Fly:
		draw_view()
		draw_panel()
	case .Result: draw_result()
	}
	if app.screen != .Title {gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)}
}

HAZE :: 0xb8d4ec

// Where a thing is seen: x and y on the screen, and pixels for a mile there.
Seen :: struct {x, y, k, d: f32}

look :: proc(g: ^game.Game, p: game.V, up: f32) -> (s: Seen, ok: bool) {
	v := p - g.p
	f := game.ahead(g.head)
	z := linalg.dot(v, f)
	if z < 0.12 {return}
	side := v.x * f.y - v.y * f.x
	s.x = W / 2 + side / z * FOCUS
	if abs(s.x - W / 2) > 700 {return}
	s.y = horizon(g, s.x) - (up - g.h) / 5280 / z * FOCUS
	s.k = FOCUS / z
	s.d = z
	return s, true
}

// The nose drops with speed, and the ground leans with the turn.
horizon :: proc(g: ^game.Game, x: f32) -> f32 {
	return 108 - (g.speed - 50) * 0.5 - (x - W / 2) * g.turn / 90 * 0.28
}

// A block of the view, cut off where the panel begins.
block :: proc(x, y, w, h: f32, col: u32) {
	y1 := min(y + h, VIEW)
	x0, x1 := max(x, 0), min(x + w, W)
	if y1 > max(y, 0) && x1 > x0 {gfx.rectf(math.round(x0), math.round(max(y, 0)), math.round(x1 - x0), math.round(y1 - max(y, 0)), col)}
}

draw_view :: proc() {
	g := &app.g
	if g.in_cloud {
		gfx.rect(0, 0, W, VIEW, 0xdce4ec)
		for i in 0 ..< 14 {
			x := math.mod(f32(i) * 97 + app.t * (20 + f32(i) * 3), W + 160) - 160
			gfx.rect(int(x), 8 + i * 14, 160, 12, i % 2 == 0 ? 0xd2dce6 : 0xe6ecf2)
		}
	} else {
		for i in 0 ..< 64 { // sky and ground, a strip at a time
			x := f32(i * 8)
			y := horizon(g, x + 4)
			block(x, 0, 8, y - 70, 0x4890e0)
			block(x, y - 70, 8, 40, 0x70aae8)
			block(x, y - 30, 8, 30, HAZE)
			block(x, y, 8, 5, 0x98b8a8)
			block(x, y + 5, 8, 15, 0x78a070)
			block(x, y + 20, 8, VIEW - y, 0x5c8c4c)
		}
		draw_fields(g)
		draw_clouds(g)
		draw_target(g)
		draw_tape(g)
	}
	// the coaming, and the yaw string that every glider has
	gfx.rect(0, VIEW - 6, W, 6, INK)
	gfx.rect(150, VIEW - 14, 212, 8, INK)
	gfx.rectf(W / 2 - 1 - g.turn * 0.05, VIEW - 34, 2, 20, 0xd03030)
	if app.note_t > 0 {
		w := gfx.text_width(app.note) + 16
		if app.note_c != INK {gfx.rect(W / 2 - w / 2, 30, w, 18, INK)}
		gfx.text_c(W / 2, 35, app.note, app.note_c)
	}
	if app.paused {
		gfx.rect(W / 2 - 70, 84, 140, 30, INK)
		gfx.text_c(W / 2, 91, "PAUSED", GOLD, 2)
	}
	if g.end != .Flying {draw_end(g)}
}

draw_fields :: proc(g: ^game.Game) {
	STEP :: f32(0.5)
	cx, cy := math.floor(g.p.x / STEP), math.floor(g.p.y / STEP)
	hues := [4]u32{0x7ca050, 0xa8a050, 0x487c44, 0x6c9448}
	for i in -9 ..= 9 {for j in -9 ..= 9 {
		a, b := cx + f32(i), cy + f32(j)
		n := (int(a) * 7 + int(b) * 13 + int(a) * int(b)) & 15
		if n > 7 {continue}
		s, ok := look(g, {a * STEP, b * STEP}, 0)
		if !ok || s.d > 4.5 || s.y > VIEW {continue}
		block(s.x, s.y, 0.2 * s.k, max(0.2 * s.k * g.h / 5280 / s.d, 2), hues[n & 3])
	}}
}

draw_clouds :: proc(g: ^game.Game) {
	Puff :: struct {s: Seen, grown: f32, n: int, p: game.V}
	puffs: [80]Puff
	count := 0
	top := game.base(g)
	for &c, i in g.clouds {
		if count == len(puffs) {break}
		if linalg.distance(c.p, g.p) > game.SIGHT {continue}
		k := game.grown(&c, g.clock)
		if k < 0.05 {continue}
		s, ok := look(g, c.p, top)
		if !ok || abs(s.x - W / 2) > W / 2 + 0.8 * s.k {continue}
		// farthest first
		j := count
		for ; j > 0 && puffs[j - 1].s.d < s.d; j -= 1 {puffs[j] = puffs[j - 1]}
		puffs[j] = {s, k, i, c.p}
		count += 1
	}
	for q in puffs[:count] { // shadows on the ground
		if q.s.d > 9 {continue}
		s, ok := look(g, q.p, 0)
		if !ok || s.y > VIEW {continue}
		w := 0.6 * q.grown * s.k
		block(s.x - w, s.y, w * 2, max(0.5 * s.k * g.h / 5280 / s.d, 2), 0x3c6438)
	}
	for q in puffs[:count] {
		s := q.s
		far := s.d / game.SIGHT
		w := 0.75 * q.grown * s.k
		h := 0.17 * q.grown * s.k
		hi, lo := mix(0xffffff, HAZE, far * 0.8), mix(0xa8b0c4, HAZE, far * 0.8)
		lean := f32(q.n % 5 - 2) * 0.12 * w
		block(s.x - w, s.y - h * 0.5, w * 2, h * 0.5, lo)
		block(s.x - w * 0.9, s.y - h * 1.1, w * 1.8, h * 0.7, hi)
		block(s.x - w * 0.62 + lean, s.y - h * 1.8, w * 1.2, h * 0.8, hi)
		block(s.x - w * 0.3 + lean, s.y - h * 2.3, w * 0.6, h * 0.6, hi)
	}
}

leg_name :: proc(g: ^game.Game) -> string {return g.leg == 0 ? "TURN 1" : g.leg == 1 ? "TURN 2" : "HOME"}

draw_target :: proc(g: ^game.Game) {
	to := game.target(g)
	s, ok := look(g, to, 0)
	if !ok || s.x < 0 || s.x > W {return}
	y := min(s.y, VIEW - 8)
	block(s.x - 1, y - 40, 3, 40, GOLD)
	gfx.text_c(clamp(int(s.x), 40, W - 40), max(int(y) - 50, 52), leg_name(g), GOLD)
}

// The compass along the top of the view, with the way to go marked in gold.
draw_tape :: proc(g: ^game.Game) {
	gfx.rect(0, 0, W, 24, 0x284878)
	for a := 0; a < 360; a += 10 {
		d := game.off(f32(a) - g.head)
		if abs(d) > 31 {continue}
		x := int(W / 2 + math.tan(math.to_radians(d)) * FOCUS)
		gfx.rect(x, a % 30 == 0 ? 15 : 19, 1, a % 30 == 0 ? 9 : 5, TEXT)
		if a % 30 == 0 {gfx.text_c(x, 4, a == 0 ? "N" : a == 90 ? "E" : a == 180 ? "S" : a == 270 ? "W" : fmt.tprintf("%d", a), TEXT)}
	}
	gfx.rect(W / 2 - 1, 12, 2, 12, RED)
	d := game.off(game.bearing(g.p, game.target(g)) - g.head)
	if abs(d) < 30 {
		x := W / 2 + math.tan(math.to_radians(d)) * FOCUS
		gfx.rectf(x - 4, 16, 8, 8, GOLD)
	} else {
		gfx.text(d < 0 ? 4 : W - 20, 8, d < 0 ? "<<" : ">>", GOLD)
	}
}

draw_end :: proc(g: ^game.Game) {
	gfx.rect(56, 56, 400, 124, INK)
	gfx.frame(56, 56, 400, 124, GOLD)
	x := 100
	if g.end == .Finished {
		gfx.text_c(W / 2, 68, "A GOOD FINISH. WELL DONE!", GREEN)
		gfx.text_c(W / 2, 86, fmt.tprintf("%.0f MILES IN %s: %.1f MPH", g.day.task, hhmm(g.watch), game.average(g)), TEXT)
		if app.record {gfx.text_c(W / 2, 104, "YOUR FASTEST YET FOR THIS SKY AND LENGTH!", GOLD)}
	} else {
		gfx.text_c(W / 2, 68, "YOU HAVE LANDED SAFELY, IN A FIELD.", TEXT)
		gfx.text_c(W / 2, 86, fmt.tprintf("%.0f OF %.0f MILES IN %s", game.made(g), g.day.task, hhmm(g.watch)), TEXT)
		if !g.again && g.flown <= 1 {
			x += gfx.button(x, 126, "RELAUNCH (R)", ID_AGAIN, TEXT, BTN) + 24
		}
	}
	gfx.button(x, 120, "GO ON (ENTER)", ID_NEXT, INK, GOLD, 2)
}

draw_panel :: proc() {
	g := &app.g
	small :: proc(x, y: int, name, value, unit: string, col: u32 = TEXT) {
		gfx.text(x, y, name, DIM)
		gfx.text(x, y + 11, value, col, 2)
		gfx.text(x + gfx.text_width(value, 2) + 4, y + 18, unit, DIM)
	}
	y := VIEW + 8
	small(8, y, "SPEED", fmt.tprintf("%.0f", g.speed), "MPH")
	small(108, y, "HEIGHT", fmt.tprintf("%.0f", g.h), "FEET", g.h < 800 ? RED : TEXT)
	small(222, y, "COMPASS", fmt.tprintf("%03d", int(math.round(g.head)) % 360 == 0 ? 360 : int(math.round(g.head)) % 360), "")
	y += 34
	// the vario: a needle, and the number that is truer
	gfx.text(8, y, "CLIMB, HUNDREDS OF FEET A MINUTE", DIM)
	gfx.rect(8, y + 12, 210, 16, INK)
	for i in -10 ..= 10 {gfx.rect(113 + i * 10, y + 12, 1, i % 5 == 0 ? 8 : 4, DIM)}
	v := clamp(g.vario, -10, 10)
	gfx.rectf(math.round(113 + min(v, 0) * 10), f32(y) + 18, math.round(abs(v) * 10), 6, v > 0 ? GREEN : RED)
	gfx.rectf(math.round(112 + v * 10), f32(y) + 12, 3, 16, TEXT)
	gfx.text(226, y + 12, fmt.tprintf("%+.1f", g.vario), v > 0 ? GREEN : RED, 2)
	y += 34
	gfx.text(8, y, "TURN", DIM)
	gfx.rect(8, y + 12, 210, 12, INK)
	gfx.rect(113, y + 12, 1, 12, DIM)
	gfx.rectf(math.round(113 + min(g.turn, 0) * 1.1), f32(y) + 15, math.round(abs(g.turn) * 1.1), 6, GOLD)
	t := int(math.round(g.turn))
	gfx.text(226, y + 10, t == 0 ? "0" : fmt.tprintf("%d%s", abs(t), t < 0 ? "L" : "R"), TEXT, 2)
	y += 32
	small(8, y, "WATCH", hhmm(g.watch), "")
	small(84, y, "TIME", hhmm(g.clock > 13 ? g.clock - 12 : g.clock), "")
	to := game.target(g)
	need := game.needed(g, to, 50)
	gfx.text(172, y, fmt.tprintf("%s %.1f MI", leg_name(g), linalg.distance(g.p, to)), GOLD)
	gfx.text(172, y + 12, need > 99999 ? "OUT OF REACH" : fmt.tprintf("NEEDS %.0f FT", need), need < g.h ? GREEN : DIM)
	gfx.text(172, y + 24, fmt.tprintf("CLOUDS %.0f FT", game.base(g)), DIM)

	y += 40
	gfx.button(8, y, " < ", ID_LEFT, INK, GOLD, 2)
	gfx.button(78, y + 4, "STRAIGHT", ID_LEVEL, TEXT, BTN)
	gfx.button(156, y, " > ", ID_RIGHT, INK, GOLD, 2)
	gfx.button(228, y + 4, "-10", ID_SLOW, TEXT, BTN)
	gfx.button(266, y + 4, "+10", ID_FAST, TEXT, BTN)
	y += 32
	x := 8
	x += gfx.button(x, y, "START (S)", ID_START, TEXT, BTN) + 6
	x += gfx.button(x, y, "RELAUNCH (R)", ID_AGAIN, g.again || g.flown > 1 ? DIM : TEXT, BTN) + 6
	gfx.button(x, y, "PAUSE (P)", ID_PAUSE, TEXT, BTN)
	y += 20
	x = 8
	x += gfx.button(x, y, fmt.tprintf("CLOCK X%.0f (C)", RATES[app.rate]), ID_RATE, TEXT, BTN) + 6
	x += gfx.button(x, y, app.quiet ? "SOUND OFF (V)" : "SOUND ON (V)", ID_SOUND, TEXT, BTN) + 6
	gfx.text(8, 466, "ARROWS: TURN AND SPEED. SPACE: STRAIGHT.", DIM)
	draw_map(g)
	gfx.button(MAP_X, MAP_Y + MAP_W + 6, fmt.tprintf("MAP: %.0f MILES (M)", ZOOMS[app.zoom]), ID_ZOOM, TEXT, BTN)
	if app.pilots > 1 {gfx.text(MAP_X, MAP_Y + MAP_W + 30, fmt.tprintf("PILOT %d", app.pilot + 1), HUE[app.pilot])}
}

// A map that is drawn from `at`, this many miles across.
Chart :: struct {x, y, w: int, at: game.V, k: f32}

spot :: proc(c: Chart, p: game.V, size: f32, col: u32) {
	x, y := f32(c.x) + f32(c.w) / 2 + (p.x - c.at.x) * c.k, f32(c.y) + f32(c.w) / 2 - (p.y - c.at.y) * c.k
	x0, y0 := max(x - size / 2, f32(c.x)), max(y - size / 2, f32(c.y))
	x1, y1 := min(x + size / 2, f32(c.x + c.w)), min(y + size / 2, f32(c.y + c.w))
	if x1 > x0 && y1 > y0 {gfx.rectf(math.round(x0), math.round(y0), math.round(x1 - x0), math.round(y1 - y0), col)}
}

way :: proc(c: Chart, a, b: game.V, col: u32) {
	n := int(linalg.distance(a, b) * c.k / 5)
	if n > 400 {n = 400}
	for i in 0 ..= n {spot(c, linalg.lerp(a, b, f32(i) / f32(max(n, 1))), 2, col)}
}

course :: proc(c: Chart, d: ^game.Day, leg: int) {
	at := [4]game.V{game.HOME, d.turns[0], d.turns[1], game.HOME}
	for i in 0 ..< 3 {way(c, at[i], at[i + 1], i == leg ? GOLD : 0x586078)}
	for p, i in at[:3] {
		on := i == 0 ? leg == 2 : leg == i - 1
		spot(c, p, max(game.NEAR * 2 * c.k, 7), on ? GOLD : 0x788098)
		x, y := f32(c.x) + f32(c.w) / 2 + (p.x - c.at.x) * c.k, f32(c.y) + f32(c.w) / 2 - (p.y - c.at.y) * c.k
		if x > f32(c.x) + 4 && x < f32(c.x + c.w) - 14 && y > f32(c.y) + 6 && y < f32(c.y + c.w) - 14 {
			gfx.text(int(x) + 6, int(y) + 5, i == 0 ? "H" : i == 1 ? "1" : "2", TEXT)
		}
	}
}

draw_map :: proc(g: ^game.Game) {
	z := ZOOMS[app.zoom]
	c := Chart{MAP_X, MAP_Y, MAP_W, app.zoom == 2 ? game.V{game.WORLD / 2, game.WORLD / 2} : g.p, MAP_W / z}
	gfx.rect(c.x, c.y, c.w, c.w, 0x20342c)
	if g.in_cloud {
		gfx.rect(c.x, c.y, c.w, c.w, 0x98a4b4)
		gfx.text_c(c.x + c.w / 2, c.y + 80, "IN THE CLOUD", INK)
		gfx.text_c(c.x + c.w / 2, c.y + 96, "NOTHING TO SEE", INK)
	} else {
		course(c, &g.day, g.leg)
		for &q in g.clouds {
			k := game.grown(&q, g.clock)
			if k < 0.05 || linalg.distance(q.p, g.p) > game.SIGHT {continue}
			spot(c, q.p, max(k * 1.2 * c.k, 2), 0xb8c8d8)
			if app.zoom == 0 {spot(c, q.p, k * 1.2 * c.k - 4, 0x506478)}
		}
		if app.zoom < 2 {for s in app.trail[:app.ntrail] {spot(c, s.p, 2, s.up ? GREEN : RED)}}
		f := game.ahead(g.head)
		for i in 0 ..< 5 {spot(c, g.p + f * f32(i) * 2 / c.k, 3, HUE[app.pilot])}
		spot(c, g.p, 6, HUE[app.pilot])
	}
	gfx.frame(c.x - 1, c.y - 1, c.w + 2, c.w + 2, DIM)
	gfx.text(c.x + 4, c.y + 4, "WIND >", 0x90b0d0)
}

draw_title :: proc() {
	gfx.rect(0, 0, W, 132, 0x5a9ce4)
	for i in 0 ..< 4 {
		x := math.mod(f32(i) * 170 + app.t * 8, W + 140) - 140
		y := 18 + f32(i * 37 % 50)
		gfx.rectf(math.round(x), y + 20, 120, 8, 0xb0c0d8)
		gfx.rectf(math.round(x) + 6, y + 8, 104, 14, 0xffffff)
		gfx.rectf(math.round(x) + 28, y, 56, 10, 0xffffff)
	}
	gfx.rect(0, 126, W, 10, 0x5c8c4c)
	gfx.text_c(W / 2 + 2, 26, "SAILPLANE DERBY", INK, 4)
	gfx.text_c(W / 2, 24, "SAILPLANE DERBY", GOLD, 4)
	gx, gy := 256 + math.sin(app.t * 0.5) * 120, 92 + math.sin(app.t * 0.9) * 8
	gfx.rectf(math.round(gx) - 46, math.round(gy), 92, 3, TEXT)
	gfx.rectf(math.round(gx) - 4, math.round(gy) - 4, 8, 10, TEXT)
	gfx.rectf(math.round(gx) - 10, math.round(gy) - 10, 20, 2, TEXT)
	gfx.rectf(math.round(gx) - 1, math.round(gy) - 10, 2, 8, TEXT)

	gfx.text(24, 146, "NO ENGINE. CIRCLE IN THE RISING AIR UNDER THE CLOUDS, AND", TEXT)
	gfx.text(24, 160, "RACE ROUND TWO TURNS AND HOME. ONE CLOUD IN FIVE SINKS.", TEXT)
	row :: proc(y: int, name, key: string, labels: []string, on, id: int) {
		gfx.text(24, y + 4, name, DIM)
		x := 124
		for l, i in labels {x += gfx.button(x, y, l, id + i, i == on ? INK : TEXT, i == on ? GOLD : BTN) + 8}
		gfx.text(x + 4, y + 4, key, DIM)
	}
	row(184, "THERMALS", "(T)", {"WEAK", "MODERATE", "STRONG"}, int(app.sky), ID_SKY)
	row(208, "WIND", "(W)", {"LIGHT", "FRESH", "HARD"}, int(app.wind), ID_WIND)
	row(232, "TASK", "(L)", {"SHORT", "MIDDLE", "LONG"}, int(app.miles), ID_MILES)
	row(256, "PILOTS", "", {"1", "2", "3"}, app.pilots - 1, ID_PILOTS)
	gfx.button(360, 196, "SURPRISE ME (S)", ID_LUCK, TEXT, BTN)
	gfx.text(24, 286, "SLOW TO 50 IN RISING AIR AND SPEED UP IN SINKING AIR.", TEXT)
	gfx.text(24, 300, "CIRCLE TIGHTER WHERE THE CLIMB IS WORSE, WIDER WHERE BETTER.", TEXT)
	gfx.text(24, 314, "START AND FINISH BELOW 3281 FEET. RISING AIR BEEPS.", TEXT)
	b := app.best[app.sky][app.miles]
	if b > 0 {gfx.text_c(W / 2, 338, fmt.tprintf("YOUR FASTEST FOR THIS SKY AND LENGTH: %d.%d MPH", b / 10, b % 10), GREEN)}
	gfx.button(W / 2 - 96, 362, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"SAILPLANE DERBY\" BY DAVID J.T. NUNN", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, AUGUST 1980).", DIM)
}

draw_brief :: proc() {
	d := &app.day
	gfx.text_c(W / 2, 20, app.pilots > 1 ? fmt.tprintf("PILOT %d: THE BRIEFING", app.pilot + 1) : "THE BRIEFING", GOLD, 2)
	c := Chart{272, 60, 224, {game.WORLD / 2, game.WORLD / 2}, 224 / game.WORLD}
	gfx.rect(c.x, c.y, c.w, c.w, 0x20342c)
	course(c, d, -1)
	gfx.frame(c.x - 1, c.y - 1, c.w + 2, c.w + 2, DIM)
	gfx.text(c.x + 4, c.y + 4, "WIND >", 0x90b0d0)
	gfx.text_c(c.x + c.w / 2, c.y + c.w + 8, "64 MILES ACROSS", DIM)
	lines := [?]string {
		"THE WEATHER",
		fmt.tprintf("THERMALS: %s", SKIES[d.sky]),
		"ISOLATED CUMULUS",
		fmt.tprintf("WIND: %.0f MPH FROM THE WEST", game.wind(d)),
		fmt.tprintf("%.0f HOURS OF LIFT, FROM 11", game.HOURS[d.sky]),
		fmt.tprintf("CLOUDS AT %.0f FEET", game.BASE[d.sky]),
		"  AT THEIR HIGHEST",
		"VISIBILITY: 20 MILES",
		"",
		fmt.tprintf("THE TASK: %.0f MILES", d.task),
		fmt.tprintf("HOME    X=20 Y=20"),
		fmt.tprintf("TURN 1  X=%.0f Y=%.0f", d.turns[0].x, d.turns[0].y),
		fmt.tprintf("TURN 2  X=%.0f Y=%.0f", d.turns[1].x, d.turns[1].y),
		"PASS WITHIN A MILE OF EACH.",
	}
	for l, i in lines {gfx.text(16, 64 + i * 16, l, i == 0 || i == 9 ? GOLD : TEXT)}
	gfx.text(16, 316, "WHEN TO LAUNCH? LIFT IS BEST FROM ABOUT TWO TO THREE.", TEXT)
	x := 16
	for l, i in ([3]string{"0: AT 11:30", "1: AT 12:30", "2: AT 1:30"}) {
		on := app.wait == i
		x += gfx.button(x, 334, l, ID_WAIT + i, on ? INK : TEXT, on ? GOLD : BTN) + 10
	}
	gfx.button(W / 2 - 112, 376, "LAUNCH (ENTER)", ID_GO, INK, GOLD, 2)
}

draw_result :: proc() {
	gfx.text_c(W / 2, 30, "RESULTS", GOLD, 3)
	gfx.text_c(W / 2, 70, fmt.tprintf("%.0f MILES, %s THERMALS, %s WIND", app.day.task, SKIES[app.day.sky], WINDS[app.day.wind]), DIM)
	first := -1
	better :: proc(a, b: Score) -> bool {return a.done != b.done ? a.done : a.done ? a.watch < b.watch : a.miles > b.miles}
	for s, i in app.scores[:app.pilots] {if first < 0 || better(s, app.scores[first]) {first = i}}
	for s, i in app.scores[:app.pilots] {
		y := 110 + i * 44
		gfx.text(60, y, fmt.tprintf("PILOT %d", i + 1), HUE[i], 2)
		gfx.text(210, y, s.done ? fmt.tprintf("%s, %.1f MPH", hhmm(s.watch), s.mph) : fmt.tprintf("DOWN AFTER %.0f MI", s.miles), s.done ? GREEN : TEXT, 2)
		if app.pilots > 1 && i == first {gfx.text(210, y + 20, "WINS THE DAY", GOLD)}
	}
	gfx.button(W / 2 - 104, 280, "NEW DAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W / 2 - 80, 324, "THE SAME TASK (S)", ID_SAME, TEXT, BTN)
}
