#+build js
package main

// Miner's page: the claim on its side, the bank and the elevator, and four buttons to hold. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
TEXT :: 0xe8e4dc
WHITE :: 0xffffff
GOLD :: 0xf6c040

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

keep :: proc(key: string, n: int) {gfx.store_set(key, fmt.tprintf("%d", n))}

seed :: proc() -> u64 {return u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)}

big :: proc(x, y, w, h: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, on ? bg : OFF)
	gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? fg : DIM)
	if on {gfx.zone(x, y, w, h, id)}
}

choices :: proc(x0, y: int, names: []string, on, id: int) {
	x := x0
	for n, i in names {x += gfx.button(x, y, fmt.tprintf("%d %s", i + 1, n), id + i, i == on ? INK : TEXT, i == on ? GOLD : BTN) + 10}
}

credit :: proc(a, b: string) {
	gfx.text_c(W / 2, 436, a, DIM)
	gfx.text_c(W / 2, 450, b, DIM)
}

BG :: 0x14100c
DIM :: 0x98887c
BTN :: 0x483420
OFF :: 0x201814
INK :: 0x14100c
SKY :: 0x6ca4c8
EARTH :: 0x6c4830
EARTH_2 :: 0x5c3c28
LOOSE :: 0xa08050
OPEN :: 0x1c1410
WATER :: 0x3878c0
STONE :: 0x888890

C :: 16
MX :: 8
MY :: 104
SHAFT :: MX + game.W * C

NOTE := [3]string{"44 SPOTS TO TRY.", "35 SPOTS TO TRY, AS IN THE MAGAZINE.", "29 SPOTS TO TRY."}
LEVEL := [3]string{"RICH", "AS LISTED", "POOR"}
DIRS := [4][2]int{{-1, 0}, {1, 0}, {0, -1}, {0, 1}}
LABEL := [4]string{"LEFT", "RIGHT", "UP", "DOWN"}

App :: struct {
	playing: bool,
	level:   int,
	g:       game.Game,
	key:     [4]bool,
	finger:  int, // -1 none
	last:    int, // the newest direction held
	wait:    f32,
	msg:     string,
	col:     u32,
	note:    f32,
	stuck:   bool,
	face:    int,
	t, rest: f32,
	won:     [3]int,
	lost:    [3]int,
	best:    [3]int, // fewest steps
	record:  bool,
	words:   [80]u8,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_QUIT :: 3
ID_LEVEL :: 10
ID_DIR :: 20

main :: proc() {
	app.level, app.finger = 1, -1
	for i in 0 ..< 3 {app.won[i], app.lost[i], app.best[i] = stored(fmt.tprintf("won%d", i)), stored(fmt.tprintf("lost%d", i)), stored(fmt.tprintf("best%d", i))}
}

play :: proc() {
	game.start(&app.g, game.Level(app.level), seed())
	app.playing, app.key, app.finger, app.stuck, app.record = true, {}, -1, false, false
	say("INTO THE ELEVATOR ON THE RIGHT, AND DOWN.", TEXT, 6)
	for f, i in ([3]f32{196, 247, 294}) {gfx.tone(f, 130, .Triangle, 0.08, f32(i) * 130)}
}

say :: proc(s: string, col: u32, time: f32 = 3.5) {
	n := copy(app.words[:], s)
	app.msg, app.col, app.note = string(app.words[:n]), col, time
}

go :: proc(i: int) {
	g := &app.g
	if g.over {return}
	if i < 2 {app.face = i}
	e := game.move(g, DIRS[i])
	switch e {
	case .None, .Quit:
	case .Walk:
		gfx.noise(20, 0.03)
	case .Dig:
		gfx.noise(60, 0.09)
	case .Lift:
		gfx.tone(130, 50, .Triangle, 0.06)
	case .Blocked:
		if app.note <= 0 && g.at.y == game.TOPSOIL {say("TOPSOIL. TOO LOOSE TO DIG: GO ON DOWN.", TEXT, 1.5)}
	case .Gold:
		say(fmt.tprintf("A GOLD NUGGET! %d OUNCE%s.", g.found, g.found == 1 ? "" : "S"), GOLD)
		for k in 0 ..< 4 {gfx.tone(660 + f32(k) * 165, 90, .Square, 0.05, f32(k) * 80)}
	case .Spring:
		say("AN UNDERGROUND SPRING! IT FLOODS WHATEVER IS LOWER.", 0x78b0f0, 5)
		for k in 0 ..< 6 {gfx.noise(130, 0.1, f32(k) * 110)}
	case .Cave_In:
		say("CAVE-IN! THE TUNNELS NEAR BY ARE FULL OF EARTH.", 0xf08060)
		for k in 0 ..< 3 {gfx.noise(260, 0.16, f32(k) * 140)}
	case .Lost_Gold:
		say("CAVE-IN! YOU LOST ALL THE GOLD YOU CARRIED!", 0xf08060, 5)
		for k in 0 ..< 3 {gfx.noise(260, 0.16, f32(k) * 140)}
		gfx.tone(147, 500, .Saw, 0.05, 400)
	case .Sandstone:
		say("SANDSTONE. EASY DIGGING, AND NOTHING IN IT.", TEXT)
		gfx.noise(120, 0.06)
	case .Rock:
		say("SOLID ROCK. THE PICKAXE WON'T DO.", STONE)
		gfx.tone(900, 50, .Square, 0.05)
		gfx.tone(880, 50, .Square, 0.05, 90)
	case .Banked:
		say(fmt.tprintf("THE BANK PAYS $%d.", g.paid), 0x80e080, 5)
		for k in 0 ..< 5 {gfx.tone(784, 40, .Square, 0.05, f32(k) * 70)}
	case .Won, .Broke:
		finish()
	}
	#partial switch e {
	case .Gold, .Spring, .Cave_In, .Lost_Gold, .Sandstone, .Rock:
		app.wait = 0.35
	}
	if !g.over {app.stuck = game.trapped(g)}
}

finish :: proc() {
	g := &app.g
	app.rest = 1
	i := app.level
	if g.won {
		app.won[i] += 1
		keep(fmt.tprintf("won%d", i), app.won[i])
		if app.best[i] == 0 || g.steps < app.best[i] {app.best[i], app.record = g.steps, true; keep(fmt.tprintf("best%d", i), g.steps)}
	} else {
		app.lost[i] += 1
		keep(fmt.tprintf("lost%d", i), app.lost[i])
	}
	for k in 0 ..< 6 {gfx.tone(g.won ? 330 + f32(k) * 82 : 330 - f32(k) * 35, 150, .Square, 0.05, f32(k) * 140)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.note = max(app.note - d, 0)
	if app.playing && !app.g.over {
		app.wait -= d
		i := app.finger
		if i < 0 && app.key[app.last] {i = app.last}
		if i < 0 {for on, k in app.key {if on {i = k}}}
		if i >= 0 && app.wait <= 0 {app.wait = 0.13; go(i)}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

press :: proc(i: int) {
	app.last = i
	if app.wait > 0.2 {return}
	app.wait = 0.2
	go(i)
}

quit :: proc() {
	if app.g.over {return}
	game.quit(&app.g)
	finish()
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	i := -1
	switch c {
	case gfx.KEY_LEFT, 'A':
		i = 0
	case gfx.KEY_RIGHT, 'D':
		i = 1
	case gfx.KEY_UP, 'W':
		i = 2
	case gfx.KEY_DOWN, 'S':
		i = 3
	}
	if i >= 0 {app.key[i] = down != 0}
	if down != 1 {return}
	if !app.playing || app.g.over {
		switch c {
		case '1' ..= '3':
			if !app.playing {app.level = c - '1'}
		case gfx.KEY_ENTER:
			if !app.playing || app.rest <= 0 {play()}
		case gfx.KEY_ESCAPE:
			app.playing = false
		}
		return
	}
	if i >= 0 {press(i)}
	if c == 'Q' {quit()}
	if c == gfx.KEY_ESCAPE {app.playing = false}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 2 {app.finger = -1; return}
	id := gfx.hit(x, y)
	if kind == 1 {
		if app.finger >= 0 && id >= ID_DIR && id < ID_DIR + 4 {app.finger = id - ID_DIR}
		return
	}
	switch id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_QUIT:
		quit()
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = id - ID_LEVEL
	case ID_DIR ..< ID_DIR + 4:
		app.finger = id - ID_DIR
		press(app.finger)
	}
}

// ---- drawing ----

miner :: proc(x, y: int, face: int) {
	gfx.rect(x + 4, y + 1, 8, 3, 0xe0b040)
	gfx.rect(x + 5, y + 4, 6, 4, 0xf0c8a0)
	gfx.rect(x + 4, y + 8, 8, 5, 0x4878c8)
	gfx.rect(x + 4, y + 13, 3, 3, 0x284880)
	gfx.rect(x + 9, y + 13, 3, 3, 0x284880)
	px := face == 1 ? x + 12 : x
	gfx.rect(px, y + 5, 4, 2, 0xc0c0c8)
	gfx.rect(px + 1, y + 7, 2, 6, 0xa07040)
}

cell :: proc(x, y: int, c: game.Cell, i: int) {
	switch c {
	case .Earth, .Prospect:
		gfx.rect(x, y, C, C, EARTH)
		gfx.rect(x + (i * 7) % 11, y + (i * 5) % 13, 3, 2, EARTH_2)
		gfx.rect(x + (i * 3 + 5) % 12, y + (i * 11 + 4) % 13, 2, 2, EARTH_2)
		if c == .Prospect {
			gfx.rect(x + 5, y + 5, 6, 6, 0x2c1c10)
			gfx.rect(x + 6, y + 6, 4, 4, 0xf0d890)
		}
	case .Open:
		gfx.rect(x, y, C, C, OPEN)
	case .Rock:
		gfx.rect(x, y, C, C, 0x686870)
		gfx.rect(x + 1, y + 1, 9, 7, STONE)
		gfx.rect(x + 7, y + 9, 7, 5, 0x787880)
	case .Water:
		gfx.rect(x, y, C, C, WATER)
		gfx.rect(x + (int(app.t * 6) + i * 5) % 12, y + 4, 4, 2, 0x70a8e8)
		gfx.rect(x + (int(app.t * 5) + i * 3 + 7) % 12, y + 10, 4, 2, 0x5890d8)
	}
}

claim :: proc(g: ^game.Game) {
	gfx.rect(0, 34, W, MY - 34 - C, SKY)
	gfx.rect(MX, MY - C, W - 2 * MX, C, LOOSE)
	for i in 0 ..< 40 {gfx.rect(MX + (i * 37) % 440, MY - C + (i * 5) % 14, 3, 2, 0x88683c)}
	for y in 0 ..< game.H {for x in 0 ..< game.W {cell(MX + x * C, MY + y * C, g.cell[y][x], y * 31 + x * 17)}}
	gfx.rect(0, MY - C, MX, C + game.H * C, EARTH_2)
	gfx.rect(0, MY + game.H * C, W, 6, 0x383038)
	// the shaft and its head frame
	top := MY - 2 * C
	gfx.rect(SHAFT, MY - C, 24, C + game.H * C, OPEN)
	gfx.rect(SHAFT + 24, MY - C, W - SHAFT - 24, C + game.H * C, EARTH_2)
	if g.drowned < game.H {
		y := MY + g.drowned * C
		gfx.rect(SHAFT, y, 24, MY + game.H * C - y, WATER)
		gfx.rect(SHAFT + int(app.t * 6) % 18, y + 2, 6, 2, 0x70a8e8)
	}
	gfx.rect(SHAFT - 2, top - 26, 3, 42, 0x604020)
	gfx.rect(SHAFT + 23, top - 26, 3, 42, 0x604020)
	gfx.rect(SHAFT - 4, top - 28, 32, 4, 0x604020)
	gfx.rect(SHAFT + 7, top - 24, 10, 6, 0x302830)
	cy := MY + g.car * C
	gfx.rect(SHAFT + 11, top - 18, 2, max(cy - top + 18, 0), 0xb0a890)
	gfx.rect(SHAFT + 1, cy, 22, 2, 0xc0c0c8)
	gfx.rect(SHAFT + 1, cy + C - 2, 22, 2, 0xc0c0c8)
	gfx.rect(SHAFT + 21, cy, 2, C, 0xc0c0c8)
	// the bank
	bx := MX + game.BANK * C
	gfx.rect(bx - 66, top - 18, 66, 34, 0xd8c8a8)
	gfx.rect(bx - 70, top - 24, 74, 7, 0xa83828)
	gfx.text(bx - 58, top - 12, "BANK", 0x583018)
	gfx.rect(bx - 14, top, 12, 16, 0x583018)
	x := game.in_car(g) ? SHAFT + 4 : MX + g.at.x * C
	miner(x, MY + g.at.y * C, app.face)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	claim(g)
	gfx.text(8, 6, fmt.tprintf("CASH $%d", g.money), g.money < 100 ? 0xf08060 : GOLD)
	gfx.text(8, 20, fmt.tprintf("OF $%d", game.GOAL), DIM)
	gfx.text(150, 6, fmt.tprintf("CARRYING %d OUNCE%s", g.gold, g.gold == 1 ? "" : "S"), g.gold > 0 ? GOLD : TEXT)
	if g.gold > 0 {gfx.text(150, 20, fmt.tprintf("WORTH $%d TODAY", g.gold * g.price), 0x80e080)}
	s := fmt.tprintf("GOLD $%d", g.price)
	gfx.text(W - 8 - gfx.text_width(s), 6, s, TEXT)
	s = fmt.tprintf("%d SPOTS LEFT", g.left)
	gfx.text(W - 8 - gfx.text_width(s), 20, s, DIM)
	if g.over {
		gfx.rect(0, 352, W, 128, BG)
		gfx.text_c(W / 2, 362, g.won ? "YOU SELL THE CLAIM AND RETIRE!" : g.money <= 0 ? "YOU ARE BANKRUPT" : "THE OLD MINE DIDN'T PAN OUT", g.won ? 0x80e080 : 0xf08060, 2)
		gfx.text_c(W / 2, 388, g.won ? fmt.tprintf("%d OUNCES, %d STEPS. %s", g.total, g.steps, app.record ? "YOUR FEWEST YET!" : fmt.tprintf("YOUR FEWEST: %d.", app.best[app.level])) : fmt.tprintf("%d OUNCES FOUND IN %d STEPS.", g.total, g.steps), TEXT)
		gfx.button(W / 2 - 108, 410, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		if app.stuck {
			gfx.text_c(W / 2, 357, "TRAPPED! THERE IS NO WAY BACK TO THE ELEVATOR.", int(app.t * 3) % 2 == 0 ? 0xf08060 : TEXT)
		} else if app.note > 0 {gfx.text_c(W / 2, 357, app.msg, app.col)} else if g.left == 0 && g.gold == 0 {gfx.text_c(W / 2, 357, "NOTHING LEFT TO DIG FOR.", TEXT)}
		for l, i in LABEL {
			on := app.finger == i || app.key[i]
			big(8 + i * 125, 372, 121, 70, l, ID_DIR + i, true, on ? INK : TEXT, on ? GOLD : BTN)
		}
		gfx.button(8, 456, "Q: GIVE UP THE CLAIM", ID_QUIT, TEXT, BTN)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.rect(0, 0, W, 92, SKY)
	gfx.text_c(W / 2, 18, "MINER", 0x402010, 6)
	for x in 0 ..< 32 {
		cell(x * C, 92, x == 6 || x == 21 ? .Prospect : x > 9 && x < 15 ? .Open : x == 27 ? .Rock : .Earth, x * 17)
		cell(x * C, 108, x == 14 || x == 3 ? .Prospect : x > 22 && x < 26 ? .Water : .Earth, x * 13 + 5)
	}
	miner(12 * C, 92, 1)
	lines := [?]string {
		"CALIFORNIA, 1859. THE MINING COMPANIES WILL BUY YOUR CLAIM IF",
		"YOU SHOW THERE IS GOLD IN IT: $7000 IN THE BANK. YOU HAVE $500,",
		"AND EVERY SQUARE YOU DIG COSTS $5.",
		"",
		"THE BRIGHT SPOTS COST NOTHING TO TRY. ONE IN FIVE IS GOLD. THE",
		"REST ARE SANDSTONE, ROCK, A CAVE-IN THAT MAY TAKE THE GOLD YOU",
		"CARRY, OR A SPRING. IT FLOODS THE TUNNELS BESIDE IT AND BELOW,",
		"THEN STAYS PUT, AND CAN CUT YOU OFF FROM THE ELEVATOR.",
	}
	for l, i in lines {gfx.text(6, 138 + i * 14, l, TEXT)}
	gfx.text(6, 272, "THE CLAIM", DIM)
	choices(96, 268, LEVEL[:], app.level, ID_LEVEL)
	gfx.text(96, 290, NOTE[app.level], DIM)
	gfx.button(W / 2 - 100, 316, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if n := app.won[app.level] + app.lost[app.level]; n > 0 {
		gfx.text_c(W / 2, 362, fmt.tprintf("SOLD %d OF %d%s", app.won[app.level], n, app.best[app.level] > 0 ? fmt.tprintf(". FEWEST STEPS: %d", app.best[app.level]) : ""), GOLD)
	}
	credit("AFTER \"MINER\" BY PHILLIP CASE", "(SOFTSIDE, FEBRUARY 1981).")
}
