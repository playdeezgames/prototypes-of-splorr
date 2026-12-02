#+build js
package main

// Atlantic Balloon Crossing's page: the flight view and instruments, the radio's chart, the
// race's standings. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 384

INK :: 0x05080e
TEXT :: 0xe6ecf2
DIM :: 0x8090a0
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
SEA :: 0x0c2238
LAND :: 0xd8d0b0
PANEL :: 0x101820
BTN :: 0x1e2a36
BALLOON_COL := [3]u32{0xf4c542, 0xe8703a, 0xb8c4d0}

GROUND_Y :: 262
TOP_Y :: 22
MAX_SHOWN :: 25000.0

Screen :: enum {
	Title,
	Help,
	Setup,
	Game,
}

App :: struct {
	screen:   Screen,
	g:        game.Game,
	// setup
	n:        int,
	computer: [3]bool,
	volume:   [3]int,
	// play
	acc:      f32,
	speed:    int,
	paused:   bool,
	radio_up: bool, // the chart the radio sent, until a key
	t:        f32,
	auto_t:   f32, // computer briefings and messages move on by themselves
	best:     int, // the nearest landing to Paris, miles
	new_best: bool,
	flash:    f32,
}

app: App

SPEEDS := [3]f32{1, 2, 4}
SUBSTEP_S :: 0.15

ID_PLAY :: 1
ID_HELP :: 2
ID_BACK :: 3
ID_N :: 10 // + n
ID_WHO :: 20 // + balloon
ID_VOL_DOWN :: 30 // + balloon
ID_VOL_UP :: 40 // + balloon
ID_GO :: 50
ID_BALLAST :: 60
ID_GAS :: 61
ID_RADIO :: 62
ID_PAUSE :: 63
ID_SPEED :: 64
ID_NEXT :: 65
ID_SKIP :: 66
ID_MENU :: 67

main :: proc() {
	app.n = 1
	app.computer = {false, true, true}
	app.volume = {150000, 150000, 150000}
	buf: [32]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = n}
	}
}

start :: proc() {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	vols: [3]int = app.volume
	comp: [3]bool = app.computer
	game.init(&app.g, app.n, comp[:], vols[:], seed)
	app.screen = .Game
	app.acc = 0
	app.paused = false
	app.radio_up = false
	app.auto_t = 0
	app.new_best = false
}

is_cpu :: proc() -> bool {
	g := &app.g
	return g.phase != .Over && game.cur(g).computer
}

proceed :: proc() {
	g := &app.g
	switch g.phase {
	case .Briefing:
		game.begin_flight(g)
		app.acc = 0
	case .Turn_Over, .Landed:
		game.next_turn(g)
		app.auto_t = 0
		if g.phase == .Over {game_over()}
	case .Flying, .Over:
	}
}

game_over :: proc() {
	g := &app.g
	order := game.standings(g)
	for i in 0 ..< g.n {
		bl := &g.bl[order[i]]
		if bl.computer || bl.ended != .Land {continue}
		d := int(game.to_paris(bl))
		if app.best == 0 || d < app.best {
			app.best = d
			app.new_best = true
			gfx.store_set("best", fmt.tprintf("%d", d))
		}
	}
	gfx.tone(392, 200, .Triangle, 0.06); gfx.tone(523, 200, .Triangle, 0.06, 200); gfx.tone(659, 400, .Triangle, 0.06, 400)
}

after_advance :: proc() {
	g := &app.g
	switch g.phase {
	case .Landed:
		bl := game.cur(g)
		if bl.touchdown >= .Broke_Leg {gfx.noise(400, 0.12)} else {gfx.tone(220, 160, .Triangle, 0.05)}
		app.auto_t = 0
	case .Turn_Over:
		gfx.tone(660, 100, .Triangle, 0.04)
		app.auto_t = 0
	case .Briefing, .Flying, .Over:
	}
	if .Leak in g.events || .Rip in g.events {gfx.noise(120, 0.05)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.flash > 0 {app.flash -= d}
	g := &app.g
	if app.screen == .Game {
		switch g.phase {
		case .Flying:
			if !app.paused && !app.radio_up {
				sp := SPEEDS[app.speed]
				if is_cpu() {sp = max(sp, 4)}
				app.acc += d * sp / SUBSTEP_S
				for app.acc >= 1 && g.phase == .Flying {
					app.acc -= 1
					if is_cpu() {game.computer_act(g)}
					game.advance(g)
					after_advance()
				}
			}
		case .Briefing, .Turn_Over, .Landed:
			if is_cpu() || g.phase == .Turn_Over {
				app.auto_t += d
				limit: f32 = g.phase == .Landed ? 4 : 2.5
				if is_cpu() && app.auto_t > limit {proceed()}
			}
		case .Over:
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

press_ballast :: proc() {
	if app.g.phase != .Flying || is_cpu() || app.paused {return}
	game.drop_ballast(&app.g)
	gfx.tone(300, 50, .Triangle, 0.05)
	app.flash = 0.2
}

press_gas :: proc() {
	if app.g.phase != .Flying || is_cpu() || app.paused {return}
	game.valve_gas(&app.g)
	gfx.noise(80, 0.04)
}

press_radio :: proc() {
	if app.g.phase != .Flying || is_cpu() || app.paused {return}
	if game.try_radio(&app.g) {
		app.radio_up = true
		gfx.tone(1200, 60, .Square, 0.03); gfx.tone(900, 60, .Square, 0.03, 80)
	} else {
		gfx.noise(200, 0.03)
	}
}

skip_turn :: proc() {
	g := &app.g
	if !is_cpu() {return}
	for _ in 0 ..< 10000 {
		if g.phase == .Briefing {game.begin_flight(g)}
		if g.phase != .Flying {break}
		game.computer_act(g)
		game.advance(g)
	}
	after_advance()
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	switch app.screen {
	case .Title:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {app.screen = .Setup}
		if c == 'I' || c == 'H' {app.screen = .Help}
	case .Help:
		app.screen = .Title
	case .Setup:
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		case '1' ..= '3':
			app.n = c - '0'
		case gfx.KEY_ESCAPE:
			app.screen = .Title
		}
	case .Game:
		g := &app.g
		if app.radio_up {
			if down == 1 {app.radio_up = false}
			return
		}
		switch g.phase {
		case .Flying:
			switch c {
			case 'B':
				press_ballast()
			case 'G':
				press_gas()
			case 'R':
				if down == 1 {press_radio()}
			case 'P', gfx.KEY_ESCAPE:
				if down == 1 {app.paused = !app.paused}
			case 'F':
				if down == 1 {app.speed = (app.speed + 1) % 3}
			case 'S':
				if down == 1 {skip_turn()}
			}
		case .Briefing, .Turn_Over, .Landed:
			if down == 1 && (c == gfx.KEY_ENTER || c == gfx.KEY_SPACE) {proceed()}
		case .Over:
			if down == 1 && (c == gfx.KEY_ENTER || c == gfx.KEY_SPACE) {app.screen = .Setup}
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if app.radio_up {app.radio_up = false; return}
	switch {
	case id == ID_PLAY:
		app.screen = .Setup
	case id == ID_HELP:
		app.screen = .Help
	case id == ID_BACK:
		app.screen = .Title
	case id >= ID_N + 1 && id <= ID_N + 3:
		app.n = id - ID_N
	case id >= ID_WHO && id < ID_WHO + 3:
		app.computer[id - ID_WHO] = !app.computer[id - ID_WHO]
	case id >= ID_VOL_DOWN && id < ID_VOL_DOWN + 3:
		i := id - ID_VOL_DOWN
		app.volume[i] = max(game.MIN_START_VOLUME, app.volume[i] - 5000)
	case id >= ID_VOL_UP && id < ID_VOL_UP + 3:
		i := id - ID_VOL_UP
		app.volume[i] = min(game.MAX_START_VOLUME, app.volume[i] + 5000)
	case id == ID_GO:
		start()
	case id == ID_BALLAST:
		press_ballast()
	case id == ID_GAS:
		press_gas()
	case id == ID_RADIO:
		press_radio()
	case id == ID_PAUSE:
		app.paused = !app.paused
	case id == ID_SPEED:
		app.speed = (app.speed + 1) % 3
	case id == ID_SKIP:
		skip_turn()
	case id == ID_NEXT:
		if app.g.phase == .Over {app.screen = .Setup} else {proceed()}
	case id == ID_MENU:
		app.screen = .Title
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(INK)
	switch app.screen {
	case .Title:
		draw_title()
	case .Help:
		draw_help()
	case .Setup:
		draw_setup()
	case .Game:
		draw_game()
	}
}

draw_title :: proc() {
	// line 8000's balloon on its white panel, 3 by 4 to a TRS-80 pixel
	px, py := 3, 4
	x0, y0 := 16, 54
	for row, r in game.TITLE {
		for c in 0 ..< len(row) {
			col: u32 = 0
			switch row[c] {
			case '#':
				col = TEXT
			case 'o':
				col = GOLD
			case:
				continue
			}
			gfx.rect(x0 + c * px, y0 + r * py, px, py, col)
		}
	}
	gfx.text(16, 16, "SOFTSIDE PRESENTS", DIM)
	gfx.text(16, 30, "B A L L O O N   R A C E", GOLD, 2)
	tx := 214
	lines := [?]string {
		"ATLANTIC BALLOON CROSSING",
		"",
		"THIS IS A SIMULATION OF THE",
		"FLIGHT OF THE DOUBLE EAGLE II",
		"ACROSS THE ATLANTIC, SOME",
		"3105 MILES TO A SAFE LANDING",
		"NEAR PARIS, FRANCE IN A TIME",
		"OF 137 HOURS - ABOUT 6 DAYS.",
		"",
		"THIS WAS AN OPEN BASKET, LOW",
		"ALTITUDE FLIGHT STARTING AT",
		"PRESQUE ISLE, MAINE, AUG 11, 1978.",
		"ALTITUDE MAX WAS 24,950 FT AND",
		"ABOUT 1/3 WAS ABOVE 15,000 FT",
		"USING OXYGEN MASKS TO BREATHE.",
	}
	for s, i in lines {gfx.text(tx, 64 + i * 12, s, i == 0 ? GOLD : TEXT)}
	gfx.button(tx, 260, "FLY (ENTER)", ID_PLAY, INK, GOLD)
	gfx.button(tx + 112, 260, "HOW TO FLY (I)", ID_HELP, TEXT, BTN)
	if app.best > 0 {gfx.text(tx, 290, fmt.tprintf("YOUR NEAREST LANDING: %d MILES FROM PARIS", app.best), DIM)}
	gfx.text_c(W / 2, 334, "AFTER \"ATLANTIC BALLOON CROSSING\" BY DEAN POWELL", DIM)
	gfx.text_c(W / 2, 346, "(SOFTSIDE, JUNE 1979): HIS WINDS, HIS PHYSICS, HIS CHART.", DIM)
	gfx.text_c(W / 2, 358, "UP TO THREE BALLOONS, ANY OF THEM FLOWN BY THE COMPUTER.", DIM)
}

draw_help :: proc() {
	lines := [?]string {
		"HOW TO FLY",
		"",
		"YOU LIFT OFF AT 6 PM WITH A PARTLY SLACK BALLOON.",
		"EACH TURN IS TWELVE HOURS, NIGHT THEN DAY. NIGHT COOLS",
		"THE HELIUM AND YOU SINK; DAY HEATS IT AND YOU RISE.",
		"",
		"B  DROPS 100 POUNDS OF BALLAST: YOU RISE. YOU CARRY",
		"   6,240 POUNDS; THE 2,400 OF GONDOLA, BALLOON AND CREW",
		"   CAN'T GO. G VALVES 1,000 CUBIC FEET OF GAS: YOU SINK.",
		"R  TRIES THE RADIO FOR YOUR POSITION AND THE WINDS AT",
		"   EACH HEIGHT. IT ANSWERS ONE TIME IN FIVE. EVERY TURN",
		"   STARTS WITH A REPORT.",
		"",
		"WHAT YOU DO SHOWS IN THE NEXT HALF HOUR'S RISE. THE WIND",
		"TURNS WITH HEIGHT: TOO HIGH CARRIES YOU NORTH, TOO LOW",
		"SOUTH. \"HEADING SHOULD BE\" IS THE GROOVE TO KEEP TO.",
		"FAR NORTH, BELOW FREEZING (273 KELVIN), ICE WEIGHS YOU",
		"DOWN. A FULL BALLOON MAY LEAK. OVER 28,500 FT THE VENT",
		"OPENS; OVER 30,000 A FULL ONE RIPS. LAND UNDER 100 FEET",
		"A MINUTE OR YOU MAY BE HURT. NEAREST PARIS WINS.",
		"F CHANGES SPEED, P PAUSES.",
	}
	for s, i in lines {gfx.text(16, 16 + i * 14, s, i == 0 ? GOLD : TEXT)}
	gfx.button(16, 340, "BACK", ID_BACK, TEXT, BTN)
}

draw_setup :: proc() {
	gfx.text_c(W / 2, 20, "HOW MANY PLAYING (1-3)?", GOLD, 2)
	for i in 1 ..= 3 {
		lit := app.n == i
		gfx.button(W / 2 - 70 + (i - 1) * 50, 50, fmt.tprintf(" %d ", i), ID_N + i, lit ? INK : TEXT, lit ? GOLD : BTN)
	}
	for i in 0 ..< app.n {
		y := 96 + i * 50
		gfx.text(24, y + 4, fmt.tprintf("#%d %s", i + 1, game.NAMES[i]), BALLOON_COL[i])
		gfx.button(170, y, app.computer[i] ? "COMPUTER" : "HUMAN", ID_WHO + i, TEXT, BTN)
		gfx.text(270, y + 4, "VOLUME", DIM)
		gfx.button(330, y, "-", ID_VOL_DOWN + i, TEXT, BTN)
		gfx.text(350, y + 4, fmt.tprintf("%d", app.volume[i]), TEXT)
		gfx.button(406, y, "+", ID_VOL_UP + i, TEXT, BTN)
		gfx.text(330, y + 20, "CUBIC FEET (140000-160000)", DIM)
	}
	gfx.text_c(W / 2, 260, "MORE VOLUME MEANS A FASTER RISE AND A HIGHER LEVEL.", DIM)
	gfx.text_c(W / 2, 272, "BEWARE OF MAX VOLUME AS YOU MAY CAUSE LEAKS.", DIM)
	gfx.button(W / 2 - 60, 300, "LIFT OFF (ENTER)", ID_GO, INK, GOLD)
	gfx.button(W / 2 + 80, 300, "BACK", ID_BACK, TEXT, BTN)
}

// ---- the chart (lines 9000 to 9995) ----

MAP_PX :: 4
MAP_PY :: 5

map_xy :: proc(x, y: f64, y0: int) -> (int, int) {
	return int(x * MAP_PX), y0 + int(y * MAP_PY)
}

draw_map :: proc(y0: int, show_all: bool) {
	g := &app.g
	gfx.rect(0, y0, W, game.MAP_H * MAP_PY, SEA)
	for row, r in game.MAP {
		x := 0
		for x < len(row) {
			if row[x] != '#' {x += 1; continue}
			e := x
			for e < len(row) && row[e] == '#' {e += 1}
			gfx.rect(x * MAP_PX, y0 + r * MAP_PY, (e - x) * MAP_PX, MAP_PY, LAND)
			x = e
		}
	}
	// line 9995: P at Presque Isle and Paris
	for p in ([2][2]f64{{game.START_X, game.START_Y}, {game.PARIS_X, game.PARIS_Y}}) {
		sx, sy := map_xy(p[0], p[1], y0)
		gfx.rect(sx - 4, sy - 4, 9, 9, INK)
		gfx.text(sx - 3, sy - 3, "P", RED)
	}
	for i in 0 ..< g.n {
		bl := &g.bl[i]
		if !show_all && i != g.u {continue}
		for k in 1 ..< bl.trail_n {
			sx, sy := map_xy(f64(bl.trail[k][0]), f64(bl.trail[k][1]), y0)
			gfx.rect(sx, sy, 2, 2, BALLOON_COL[i])
		}
		sx, sy := map_xy(bl.x, bl.y, y0)
		label := show_all ? fmt.tprintf("%d", i + 1) : "?"
		if !show_all && int(app.t * 3) % 2 == 1 {continue}
		gfx.rect(sx - 4, sy - 4, 9, 9, INK)
		gfx.text(sx - 3, sy - 3, label, BALLOON_COL[i])
	}
}

draw_report :: proc(y: int) {
	g := &app.g
	bl := game.cur(g)
	gfx.text(4, y, fmt.tprintf("%s BALLOON #%d CURRENT POSITION X=%.2f Y=%.2f", game.NAMES[g.u], g.u + 1, bl.x, bl.y), BALLOON_COL[g.u])
	cols := [5]f64{0, 5000, 10000, 15000, 20000}
	heads := [5]string{"GROUND", "5000", "10000", "15000", "20000+"}
	gfx.text(4, y + 16, "ALTITUDE=", DIM)
	gfx.text(4, y + 28, "AVG WIND=", DIM)
	gfx.text(4, y + 40, "DIRECTION=", DIM)
	for a, i in cols {
		cx := 130 + i * 76
		cw, d := game.wind(g, a)
		gfx.text(cx, y + 16, heads[i], DIM)
		gfx.text(cx, y + 28, fmt.tprintf("%d", int(cw)), TEXT)
		gfx.text(cx, y + 40, fmt.tprintf("%d", int(d)), TEXT)
	}
	gfx.text(4, y + 56, fmt.tprintf("HEADING SHOULD BE %d", int(game.heading_should_be(g))), GOLD)
	gfx.text(220, y + 56, fmt.tprintf("TOTAL MILES= %d", int(bl.td)), TEXT)
}

// ---- the flight (lines 7000 to 7950) ----

alt_y :: proc(al: f64) -> int {
	return GROUND_Y - int(clamp(al, 0, MAX_SHOWN) / MAX_SHOWN * f64(GROUND_Y - TOP_Y))
}

is_night :: proc() -> bool {
	return app.g.hr < 12
}

draw_sky :: proc() {
	g := &app.g
	hr := g.hr
	top, low: u32 = 0x0a1430, 0x1a2848
	switch {
	case hr < 1:
		top, low = 0x1a2050, 0x80506a // dusk at 6 pm
	case hr < 11:
		top, low = 0x050a1c, 0x0e1a34
	case hr < 12:
		top, low = 0x101c40, 0x5a4a66 // before dawn
	case hr < 13:
		top, low = 0x3a6aa0, 0xd8a070 // dawn
	case:
		top, low = 0x3a78c0, 0x9cc8ec
	}
	BANDS :: 14
	for i in 0 ..< BANDS {
		y0 := i * GROUND_Y / BANDS
		y1 := (i + 1) * GROUND_Y / BANDS
		gfx.rect(0, y0, W, y1 - y0, mix(top, low, f32(i) / (BANDS - 1)))
	}
	// the horizon in the distance (line 7050's dashes) and the sea under the balloon
	for x := 0; x < W; x += 12 {gfx.rect(x, 150, 8, 1, is_night() ? 0x34405a : 0xc8dcec)}
	gfx.rect(0, GROUND_Y, W, 268 - GROUND_Y, is_night() ? 0x0a1a30 : 0x1c4a78)
	for x := 4; x < W; x += 22 {gfx.rect(x + int(app.t * 8) % 22, GROUND_Y + 2, 8, 1, is_night() ? 0x1a3050 : 0x5a8ab8)}
	if is_night() {
		for i in 0 ..< 40 {
			sx := (i * 97 + 13) % W
			sy := TOP_Y + (i * 53) % 120
			if (i + int(app.t)) % 7 != 0 {gfx.rect(sx, sy, 1, 1, 0xc0c8e0)}
		}
	}
	// high screening clouds (lines 7002 and 7003)
	cloud := is_night() ? u32(0x2a3248) : u32(0xe0e8f0)
	if g.cl < 0.9 {
		for i in 0 ..< 10 {gfx.rect((i * 61 + int(app.t * 6)) % (W + 60) - 60, 54 + (i % 3) * 6, 40 + (i % 4) * 10, 3, cloud)}
	}
	if g.cl < 0.8 {
		for i in 0 ..< 12 {gfx.rect((i * 47 + int(app.t * 9)) % (W + 80) - 80, 64 + (i % 4) * 5, 60 + (i % 3) * 14, 4, cloud)}
	}
	// the storm front of the following low (line 30000)
	if g.storm {
		storm := u32(is_night() ? 0x1a1c24 : 0x4a5060)
		for i in 0 ..< 16 {gfx.rect(i * 34, 128 - (i % 3) * 4, 40, 22 + (i % 3) * 4, storm)}
		if int(app.t * 5) % 9 == 0 {gfx.rect(300, 140, 2, 10, 0xfff8c0)}
	}
}

mix :: proc(a, b: u32, t: f32) -> u32 {
	r := f32((a >> 16) & 255) * (1 - t) + f32((b >> 16) & 255) * t
	gg := f32((a >> 8) & 255) * (1 - t) + f32((b >> 8) & 255) * t
	bb := f32(a & 255) * (1 - t) + f32(b & 255) * t
	return u32(r) << 16 | u32(gg) << 8 | u32(bb)
}

draw_balloon :: proc(cx, by: int, col: u32) {
	// envelope, rigging and gondola; by is the gondola's bottom
	top := by - 34
	widths := [?]int{6, 12, 16, 18, 20, 20, 20, 18, 16, 14, 12, 9, 6}
	for w, i in widths {
		gfx.rect(cx - w / 2, top + i * 2, w, 2, col)
	}
	gfx.rect(cx - 1, top, 2, 26, mix(col, 0xffffff, 0.35))
	gfx.rect(cx - 4, by - 8, 1, 4, DIM)
	gfx.rect(cx + 3, by - 8, 1, 4, DIM)
	gfx.rect(cx - 5, by - 4, 10, 4, 0x8a6a3a)
}

draw_flight :: proc() {
	g := &app.g
	bl := game.cur(g)
	draw_sky()
	// altitude scale
	for a := 0; a <= 25000; a += 5000 {
		y := alt_y(f64(a))
		gfx.rect(0, y, 4, 1, DIM)
		gfx.text(6, y - 4, a == 0 ? "0" : fmt.tprintf("%dK", a / 1000), DIM)
	}
	// line 7008: the balloon drifts right through the hour
	bx := 52 + int(g.xc * 1.3 * 6)
	by := alt_y(bl.al)
	draw_balloon(bx, by, BALLOON_COL[g.u])
	if app.flash > 0 {gfx.rect(bx - 2, by + 2, 4, 6, 0xc0a060)}
	draw_instruments()
}

event_text :: proc() -> (string, u32) {
	g := &app.g
	switch {
	case .Rip in g.events:
		return "/R/I/P/ IN BALLOON", RED
	case .Too_High in g.events:
		return "TOO HIGH-VENT OPEN", RED
	case .Ballast_Gone in g.events:
		return "BALLAST GONE!!", RED
	case .Leak in g.events:
		return "* A LEAK *", RED
	case .No_Radio in g.events:
		return "NO RADIO CONTACT", GOLD
	}
	return "", TEXT
}

draw_instruments :: proc() {
	g := &app.g
	bl := game.cur(g)
	y := 270
	gfx.rect(0, y - 2, W, H - y + 2, PANEL)
	gfx.text(4, y, fmt.tprintf("B=BALLAST G=GAS R=RADIO  ALT=%d  WIND=%d MPH  RISE=%d", int(bl.al), int(g.cw), int(g.ar)), TEXT)
	gfx.text(4, y + 14, "TEMP  VOLUME   PRESSURE  DIRECTION  WEIGHT  DAY-HR:MIN", DIM)
	gfx.text(4, y + 26, fmt.tprintf("%-5d %-8d %-4.1f INCH %-4d DEG   %-7d %d-%d:%02d", int(g.ct), int(g.cv), g.p, int(g.d), int(bl.b + bl.ic), g.da, g.hr, g.m), TEXT)
	gfx.text(4, y + 40, fmt.tprintf("%s #%d", game.NAMES[g.u], g.u + 1), BALLOON_COL[g.u])
	gfx.text(150, y + 40, fmt.tprintf("BALLAST LEFT %d LB", int(bl.b - game.BASE_WEIGHT)), DIM)
	if bl.ic > 0 {gfx.text(330, y + 40, fmt.tprintf("ICE %d LB", int(bl.ic)), 0xa0d0ff)}
	if s, col := event_text(); s != "" {gfx.text(400, y + 40, s, col)}
	by := y + 56
	if is_cpu() {
		gfx.text(4, by + 4, "THE COMPUTER IS FLYING", DIM)
		gfx.button(200, by, "S SKIP THE TURN", ID_SKIP, TEXT, BTN)
	} else {
		gfx.button(4, by, "B BALLAST", ID_BALLAST, INK, GOLD)
		gfx.button(92, by, "G GAS", ID_GAS, TEXT, BTN)
		gfx.button(148, by, "R RADIO", ID_RADIO, TEXT, BTN)
		gfx.button(220, by, app.paused ? "P GO ON" : "P PAUSE", ID_PAUSE, TEXT, BTN)
		gfx.button(298, by, fmt.tprintf("F SPEED X%d", int(SPEEDS[app.speed])), ID_SPEED, TEXT, BTN)
	}
	gfx.button(W - 48, by, "MENU", ID_MENU, DIM, BTN)
	if app.paused {
		gfx.rect(W / 2 - 50, 120, 100, 20, INK)
		gfx.text_c(W / 2, 126, "PAUSED", GOLD)
	}
}

TOUCHDOWN_TEXT := [game.Touchdown]string {
	.None           = "",
	.Perfect        = "PERFECT LANDING",
	.Rough          = "LANDING A BIT ROUGH",
	.Shaken         = "OOOOOFFFFF!!! YOU'RE DOWN BUT A BIT SHAKEN!!",
	.Broke_Leg      = "* * * C R A S H !! * * *  YOU BROKE YOUR LEG!!",
	.Sprained_Ankle = "* * * C R A S H !! * * *  YOU SPRAINED YOUR ANKLE!!",
	.Dragged        = "* * * C R A S H !! * * *  THE WIND IS KNOCKED OUT OF YOU",
}

draw_game :: proc() {
	g := &app.g
	switch g.phase {
	case .Briefing:
		bl := game.cur(g)
		head := g.show_positions ? "6:00 AM: THE NUMBERS MARK EACH BALLOON'S POSITION" : fmt.tprintf("%s: WEATHER REPORT COMING ...", game.NAMES[g.u])
		gfx.text(4, 4, head, GOLD)
		draw_map(18, g.show_positions)
		draw_report(190)
		gfx.text(4, 262, fmt.tprintf("DAY %d, %s TURN. ALTITUDE %d FT, BALLAST LEFT %d LB.", g.da, g.hr < 12 ? "NIGHT" : "DAY", int(bl.al), int(bl.b - game.BASE_WEIGHT)), DIM)
		if is_cpu() {
			gfx.text(4, 290, "THE COMPUTER IS FLYING THIS BALLOON.", DIM)
		} else {
			gfx.button(4, 290, "FLY (ENTER)", ID_NEXT, INK, GOLD)
		}
		gfx.button(W - 48, 290, "MENU", ID_MENU, DIM, BTN)
	case .Flying:
		draw_flight()
		if app.radio_up {
			gfx.rect(0, 0, W, 268, INK)
			draw_map(4, false)
			draw_report(176)
			gfx.text(4, 248, "RADIO CONTACT. ANY KEY TO FLY ON.", GOLD)
		}
	case .Turn_Over:
		draw_flight()
		bl := game.cur(g)
		box(fmt.tprintf("12 HR TURN IS OVER - YOU'VE GONE %d MILES", int(bl.td)), "")
	case .Landed:
		bl := game.cur(g)
		gfx.text(4, 4, TOUCHDOWN_TEXT[bl.touchdown], bl.touchdown >= .Broke_Leg ? RED : GOLD)
		where_s := ""
		switch bl.ended {
		case .Land:
			where_s = "YOU'RE ON LAND!"
		case .Boat:
			where_s = "S P L A S H, YOU'RE IN THE DRINK!! A BOAT PICKED YOU UP"
		case .Lost:
			where_s = fmt.tprintf("S P L A S H, YOU'RE IN THE DRINK!! %s LOST AT SEA", game.NAMES[g.u])
		case .Aloft:
		}
		gfx.text(4, 16, where_s, TEXT)
		gfx.text(4, 28, "AND THIS IS WHERE YOU ENDED UP", DIM)
		draw_map(40, false)
		gfx.text(4, 214, fmt.tprintf("%s AT X=%.1f Y=%.1f, %d MILES FROM PARIS", game.NAMES[g.u], bl.x, bl.y, int(game.to_paris(bl))), BALLOON_COL[g.u])
		gfx.text(4, 228, fmt.tprintf("TIME %.1f HOURS, %d MILES FLOWN", bl.tt, int(bl.td)), TEXT)
		if !is_cpu() {gfx.button(4, 290, "GO ON (ENTER)", ID_NEXT, INK, GOLD)}
	case .Over:
		draw_final()
	}
}

box :: proc(a, b: string) {
	w := max(gfx.text_width(a), gfx.text_width(b)) + 20
	gfx.rect(W / 2 - w / 2, 100, w, 50, INK)
	gfx.frame(W / 2 - w / 2, 100, w, 50, GOLD)
	gfx.text_c(W / 2, 112, a, TEXT)
	if b != "" {gfx.text_c(W / 2, 128, b, DIM)}
	if !is_cpu() {gfx.button(W / 2 - 50, 160, "GO ON (ENTER)", ID_NEXT, INK, GOLD)}
}

draw_final :: proc() {
	g := &app.g
	gfx.text(4, 4, "FINAL POSITIONS", GOLD, 2)
	draw_map(24, true)
	order := game.standings(g)
	y := 194
	for k in 0 ..< g.n {
		i := order[k]
		bl := &g.bl[i]
		fate := ""
		switch bl.ended {
		case .Land:
			fate = "ON LAND"
		case .Boat:
			fate = "PICKED UP AT SEA"
		case .Lost:
			fate = "LOST AT SEA"
		case .Aloft:
		}
		gfx.text(4, y, fmt.tprintf("%d. BALLOON #%d %s%s", k + 1, i + 1, game.NAMES[i], bl.computer ? " (COMPUTER)" : ""), BALLOON_COL[i])
		gfx.text(24, y + 12, fmt.tprintf("TIME=%.1f H  TOTAL DISTANCE=%d MI  END X=%.1f Y=%.1f", bl.tt, int(bl.td), bl.x, bl.y), TEXT)
		gfx.text(24, y + 24, fmt.tprintf("DISTANCE TO PARIS=%d MI, %s", int(game.to_paris(bl)), fate), TEXT)
		y += 40
	}
	w := &g.bl[order[0]]
	if w.ended == .Land {
		gfx.text(4, y + 4, fmt.tprintf("THE %s WINS, LANDING %d MILES FROM PARIS.", game.NAMES[order[0]], int(game.to_paris(w))), GOLD)
	} else {
		gfx.text(4, y + 4, "NOBODY MADE LANDFALL.", RED)
	}
	if app.new_best {gfx.text(4, y + 18, "YOUR NEAREST LANDING YET!", GREEN)}
	gfx.button(4, 350, "AGAIN (ENTER)", ID_NEXT, INK, GOLD)
	gfx.button(130, 350, "MENU", ID_MENU, TEXT, BTN)
}
