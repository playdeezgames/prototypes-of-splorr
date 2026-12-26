#+build js
package main

// Angle Cannon's page: the listing's 80 by 40 squares at six pixels each. One button: anywhere, or the space bar.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
S :: 6
OX :: 16
OY :: 48

BG :: 0x18100c
FIELD :: 0x4c2410
TEXT :: 0xf0e4dc
DIM :: 0xa88c7c
GOLD :: 0xf6c040
WHITE :: 0xffffff
BTN :: 0x44281c
INK :: 0x18100c
RED :: 0xf05038
BLUE :: 0x50a0f0
GREEN :: 0x58c868

NAME := [game.Level]string{.Learner = "LEARNER", .Listing = "AS LISTED", .Quick = "QUICK"}

App :: struct {
	playing: bool,
	level:   game.Level,
	g:       game.Game,
	held:    bool,
	repeat:  f32,
	boom:    f32,
	boom_y:  int,
	old:     [2]int,
	record:  bool,
	rest:    f32, // after the end, before a key begins again
	t:       f32,
	best:    [game.Level]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_LEVEL :: 10

main :: proc() {
	buf: [16]u8
	num :: proc(key: string, buf: []u8, other: int) -> int {
		if v, ok := gfx.store_get(key, buf); ok {
			if n, nok := strconv.parse_int(v); nok {return n}
		}
		return other
	}
	for l in game.Level {app.best[l] = num(fmt.tprintf("best%d", int(l)), buf[:], 0)}
	app.level = game.Level(clamp(num("level", buf[:], 0), 0, 2))
}

play :: proc() {
	game.start(&app.g, app.level, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.held, app.record, app.boom = true, false, false, 0
	gfx.store_set("level", fmt.tprintf("%d", int(app.level)))
	gfx.tone(196, 90, .Square, 0.05)
	gfx.tone(294, 140, .Square, 0.05, 90)
}

fire :: proc() {
	g := &app.g
	old := g.target
	if !game.fire(g) {return}
	gfx.tone(880, 60, .Saw, 0.05)
	gfx.tone(620, 60, .Saw, 0.05, 60)
	if g.struck >= 0 {
		app.boom, app.boom_y = 0.5, old[g.struck] + 1
		gfx.noise(260, 0.14, 110)
		gfx.tone(988, 120, .Triangle, 0.09, 130)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.boom = max(app.boom - d, 0)
	app.rest = max(app.rest - d, 0)
	g := &app.g
	if app.playing && !g.over {
		if app.held {
			app.repeat -= d // half a second to the second shot, then one after another
			if app.repeat <= 0 {fire(); app.repeat = 0.3}
		}
		switch game.step(g, d) {
		case .None:
		case .Landed:
			if g.struck < 0 {gfx.tone(140, 70, .Square, 0.05)}
		case .Turned:
			gfx.tone(98, 50, .Square, 0.05)
		case .Over:
			app.rest = 1
			if g.hits > app.best[g.level] {
				app.best[g.level], app.record = g.hits, true
				gfx.store_set(fmt.tprintf("best%d", int(g.level)), fmt.tprintf("%d", g.hits))
			}
			for i in 0 ..< 4 {gfx.tone(app.record ? 392 + f32(i) * 131 : 294 - f32(i) * 40, 150, .Square, 0.05, f32(i) * 140)}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

press :: proc() {
	if app.g.over {return}
	app.held, app.repeat = true, 0.5
	fire()
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	if down == 0 {
		if c == gfx.KEY_SPACE {app.held = false}
		return
	}
	if down != 1 {return}
	if !app.playing {
		switch c {
		case '1' ..= '3':
			app.level = game.Level(c - '1')
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		}
		return
	}
	switch c {
	case gfx.KEY_SPACE:
		press()
	case gfx.KEY_ENTER:
		if app.g.over && app.rest <= 0 {play()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 2 {app.held = false}
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = game.Level(id - ID_LEVEL)
	case:
		if app.playing {press()}
	}
}

// ---- drawing ----

// Up at 45 degrees, off the ceiling, down to the wall: the first part of the way, from 0 to 1.
path :: proc(x: f32, part: f32, col: u32, skip := 1, size := 4) {
	n := int((game.WALL - x) * part)
	for i := 3; i <= n; i += skip {
		up := game.FLOOR - game.CEILING
		px := x + f32(i)
		py := i <= up ? f32(game.FLOOR - i) : f32(game.CEILING + i - up)
		gfx.rectf(OX + px * S + 1, OY + py * S + 1, f32(size), f32(size), col)
	}
}

gun :: proc(x: f32) {
	px := OX + x * S
	for i in 0 ..< 9 {gfx.rectf(px - 6 + f32(i) * 3, OY + 38 * S - f32(i) * 3 - 4, 10, 10, i > 6 ? WHITE : GOLD)}
	gfx.rectf(px - 14, OY + 39 * S - 2, 34, 8, 0xb88020)
}

target :: proc(y: int, col: u32) {
	py := OY + y * S
	gfx.rect(OX + 79 * S, py, S, 3 * S, col)
	gfx.rect(OX + 78 * S, py + S, S, S, WHITE)
}

bar :: proc(y: int, name: string, n, most: int, col: u32, value: string) {
	gfx.text(OX, y, name, DIM)
	gfx.rect(OX + 72, y - 1, 320, 10, 0x2c1c14)
	gfx.rect(OX + 72, y - 1, min(320 * n / most, 320), 10, col)
	gfx.text(OX + 402, y, value, col)
}

field :: proc() {
	gfx.rect(OX - 4, OY - 4, 80 * S + 8, 40 * S + 8, 0x7c4424)
	gfx.rect(OX, OY, 80 * S, 40 * S, FIELD)
	gfx.rect(OX, OY, 80 * S, S - 1, 0xc08850)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	gfx.text(OX, 14, "ANGLE CANNON", GOLD, 2)
	s := app.best[g.level] > 0 ? fmt.tprintf("%s: BEST %d", NAME[g.level], app.best[g.level]) : NAME[g.level]
	gfx.text(W - 16 - gfx.text_width(s), 20, s, DIM)
	field()
	if g.level == .Learner && !g.over && g.flight <= 0 {path(g.x, f32(game.FLOOR - game.CEILING) / (game.WALL - g.x), 0x985838, 3, 2)}
	for y in g.target {target(y, RED)}
	if g.flight > 0 {path(g.shot_x, min((game.SHOT - g.flight) / game.SHOT * 1.6, 1), g.struck >= 0 ? 0xffe080 : WHITE)}
	gun(g.x)
	if app.boom > 0 {
		r := int((0.5 - app.boom) * 60)
		y := OY + app.boom_y * S + 3
		for k in 0 ..< 3 {gfx.frame(OX + 78 * S - r + k * 4, y - r + k * 4, max(2 * r - k * 8, 1), max(2 * r - k * 8, 1), k == 1 ? WHITE : GOLD)}
	}
	y := OY + 40 * S + 18
	bar(y, "TIME", game.PASSES - g.passes, game.PASSES, GREEN, fmt.tprintf("%d PASSES", game.PASSES - g.passes))
	bar(y + 18, "HITS", g.hits, max(app.best[g.level], 40), RED, fmt.tprintf("%d", g.hits))
	bar(y + 36, "MISSES", g.misses, game.MISSES, BLUE, fmt.tprintf("%d OF %d", g.misses, game.MISSES))
	if g.over {
		gfx.text(OX, y + 62, g.misses >= game.MISSES ? "OUT OF SHOTS" : "TIME IS UP", GOLD, 2)
		gfx.text(OX, y + 86, fmt.tprintf("%d HIT%s, AND %d%% OF YOUR SHOTS STRUCK.%s", g.hits, g.hits == 1 ? "" : "S", game.proficiency(g), app.record ? " YOUR BEST YET!" : ""), TEXT)
		gfx.button(OX, y + 104, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		gfx.text_c(W / 2, y + 74, "TAP ANYWHERE, OR SPACE, TO FIRE", TEXT)
		gfx.text_c(W / 2, y + 92, "THE NEARER THE LEFT, THE LOWER IT LANDS.", DIM)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "ANGLE CANNON", GOLD, 4)
	x := 8 + abs(f32(int(app.t * 1000) % 8000) / 1000 - 4) * 7
	gfx.rect(OX, 64, 80 * S, 3, 0xc08850)
	// a small one, at half the size
	for i := 0; i < 80 - int(x); i += 2 {
		px := x + f32(i)
		py := i <= 37 ? f32(38 - i) : f32(i - 36)
		if f32(i) / (80 - x) < f32(int(app.t * 1000) % 1000) / 1000 {gfx.rectf(136 + px * 3, 66 + py * 3, 2, 2, WHITE)}
	}
	gfx.rectf(132 + x * 3, 178, 12, 6, GOLD)
	gfx.rectf(138 + x * 3, 172, 8, 8, GOLD)
	gfx.rect(136 + 79 * 3, 100, 4, 10, RED)
	gfx.rect(136 + 79 * 3, 150, 4, 10, RED)
	lines := [?]string {
		"THE GUN SLIDES TO AND FRO AND ALWAYS POINTS UP AT THE SAME",
		"SLANT. BOUNCE YOUR SHOTS OFF THE CEILING INTO THE TARGETS",
		"ON THE FAR WALL. NINETEEN PASSES, AND 62 MISSES AT MOST.",
	}
	for l, i in lines {gfx.text(16, 206 + i * 15, l, TEXT)}
	x0 := 100
	for l in game.Level {
		on := app.level == l
		x0 += gfx.button(x0, 266, fmt.tprintf("%d %s", int(l) + 1, NAME[l]), ID_LEVEL + int(l), on ? INK : TEXT, on ? GOLD : BTN) + 10
	}
	gfx.text_c(W / 2, 292, app.level == .Learner ? "A SLOW GUN, AND YOU SEE WHERE IT POINTS." : app.level == .Listing ? "THE MAGAZINE'S GUN. NOTHING TO HELP YOU." : "NEARLY TWICE AS FAST.", DIM)
	gfx.button(W / 2 - 100, 318, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.best[app.level] > 0 {gfx.text_c(W / 2, 366, fmt.tprintf("YOUR BEST: %d HITS", app.best[app.level]), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"ANGLE CANNON\" BY DAVID BOHLKE", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JANUARY 1981).", DIM)
}
