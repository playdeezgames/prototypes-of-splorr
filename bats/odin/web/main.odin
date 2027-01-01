#+build js
package main

// Bats' page: the field, a pad to step with, and a clock for those who want one. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x0c0c16
TEXT :: 0xe8e6f0
DIM :: 0x8c8cac
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x2c2c50
INK :: 0x101018
GOOD :: 0x80e090
BAD :: 0xff7860
VOLT :: 0x60d8ff
CELL :: 24
FX :: 4
FY :: 36

CLOCKS := [3]string{"NO HURRY", "4 SECONDS", "2 SECONDS"}
LIMIT := [3]f32{0, 4, 2}
SLIDE :: 0.14

App :: struct {
	playing: bool,
	clock:   int,
	g:       game.Game,
	slide:   f32, // what is left of the last move's motion
	left:    f32, // of the clock
	rest:    f32,
	t:       f32,
	why:     string,
	best:    [3]int,
	record:  bool,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_JUMP :: 3
ID_NEXT :: 4
ID_CLOCK :: 10
ID_STEP :: 20
ID_FIELD :: 30

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

main :: proc() {
	for &b, i in app.best {b = stored(fmt.tprintf("best%d", i))}
	app.clock = clamp(stored("clock"), 0, 2)
}

play :: proc() {
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record = true, false
	app.left, app.slide = LIMIT[app.clock], 0
	gfx.store_set("clock", fmt.tprintf("%d", app.clock))
	for f, i in ([3]f32{196, 185, 175}) {gfx.tone(f, 160, .Triangle, 0.1, f32(i) * 150)}
}

move :: proc(dx, dy: int, jump := false) {
	g := &app.g
	if !app.playing || g.down || g.clear || g.over {return}
	e := game.turn(g, dx, dy, jump)
	app.slide = SLIDE
	app.left = LIMIT[app.clock]
	if .Jumped in e {for i in 0 ..< 5 {gfx.tone(300 + f32(i) * 160, 40, .Sine, 0.07, f32(i) * 30)}} else if dx != 0 || dy != 0 {gfx.tone(150, 25, .Triangle, 0.06)}
	if .Zapped_Bat in e {gfx.noise(140, 0.12, 110); gfx.tone(90, 140, .Saw, 0.06, 110)}
	if .Bumped_Bat in e {gfx.tone(1300, 50, .Square, 0.04, 110); gfx.tone(900, 60, .Square, 0.04, 150)}
	if .Fence in e {app.why = "YOU WALKED INTO A FENCE." if !jump else "YOU CAME DOWN ON A FENCE."; gfx.noise(500, 0.18); gfx.tone(60, 500, .Saw, 0.08)}
	if .Bitten in e {app.why = "BITTEN!"; for i in 0 ..< 4 {gfx.tone(900 - f32(i) * 200, 70, .Saw, 0.06, 120 + f32(i) * 70)}}
	if .Cleared in e {app.rest = 0.5; for f, i in ([4]f32{392, 494, 587, 784}) {gfx.tone(f, 110, .Square, 0.05, 200 + f32(i) * 100)}}
	if g.down {app.rest = 0.5}
	if .Over in e {
		app.rest = 1
		if g.score > app.best[app.clock] {app.best[app.clock] = g.score; app.record = true; gfx.store_set(fmt.tprintf("best%d", app.clock), fmt.tprintf("%d", g.score))}
	}
}

onward :: proc() {
	if app.rest > 0 {return}
	if !app.playing || app.g.over {play(); return}
	if app.g.down || app.g.clear {game.next(&app.g); app.left = LIMIT[app.clock] + 1; app.slide = 0}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.slide = max(app.slide - d, 0)
	app.rest = max(app.rest - d, 0)
	g := &app.g
	if app.playing && LIMIT[app.clock] > 0 && !g.down && !g.clear && !g.over {
		app.left -= d
		if app.left <= 0 {move(0, 0)}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down != 1 {return}
	c := int(code)
	switch c {
	case gfx.KEY_ENTER: onward(); return
	case gfx.KEY_ESCAPE: app.playing = false; return
	}
	if !app.playing {
		if c >= '1' && c <= '3' {app.clock = c - '1'}
		return
	}
	switch c {
	case gfx.KEY_LEFT, 'A', 'J', '4': move(-1, 0)
	case gfx.KEY_RIGHT, 'D', 'L', '6': move(1, 0)
	case gfx.KEY_UP, 'W', 'I', '8': move(0, -1)
	case gfx.KEY_DOWN, 'X', ',', '2': move(0, 1)
	case 'Q', 'U', '7': move(-1, -1)
	case 'E', 'O', '9': move(1, -1)
	case 'Z', 'M', '1': move(-1, 1)
	case 'C', '.', '3': move(1, 1)
	case gfx.KEY_SPACE, 'S', 'K', '5':
		if app.g.down || app.g.clear {onward()} else {move(0, 0)}
	case 'H', '0': move(0, 0, true)
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY, ID_NEXT: onward()
	case ID_MENU: app.playing = false
	case ID_JUMP: move(0, 0, true)
	case ID_CLOCK ..< ID_CLOCK + 3: app.clock = id - ID_CLOCK
	case ID_STEP ..< ID_STEP + 9: move((id - ID_STEP) % 3 - 1, (id - ID_STEP) / 3 - 1)
	case ID_FIELD:
		// toward the finger, in the nearest of the eight directions
		dx := x - f32(FX + app.g.x * CELL + CELL / 2)
		dy := y - f32(FY + app.g.y * CELL + CELL / 2)
		if abs(dx) < CELL / 2 && abs(dy) < CELL / 2 {move(0, 0); return}
		sx := abs(dx) > abs(dy) * 0.414 ? (dx > 0 ? 1 : -1) : 0
		sy := abs(dy) > abs(dx) * 0.414 ? (dy > 0 ? 1 : -1) : 0
		move(sx, sy)
	}
}

// ---- drawing ----

BAT_UP := [9]string {
	"o.........o",
	"oo.......oo",
	"ooo.e.e.ooo",
	"oooooooooo.",
	".oorooroo..",
	"..ooooooo..",
	"...owowo...",
	"....ooo....",
	"...........",
}
BAT_DOWN := [9]string {
	"...........",
	"....e.e....",
	"...ooooo...",
	"..oorooroo.",
	".ooooooooo.",
	"ooo.owo.ooo",
	"oo..ooo..oo",
	"o.........o",
	"...........",
}
YOU := [11]string {
	"...hhh...",
	"..hhhhh..",
	"..fefef..",
	"..fffff..",
	"...fff...",
	".bbbbbbb.",
	"fbbbbbbbf",
	"f.bbbbb.f",
	"..ppppp..",
	"..pp.pp..",
	"..kk.kk..",
}

ink :: proc(c: u8) -> u32 {
	switch c {
	case 'o': return 0x9060c0
	case 'e': return 0xb888e0
	case 'r': return 0xff4040
	case 'w': return WHITE
	case 'h': return 0x905828
	case 'f': return 0xf0c090
	case 'b': return 0x40a060
	case 'p': return 0x4060b0
	case 'k': return 0x302828
	}
	return 0
}

sprite :: proc(rows: []string, x, y, s: int, white := false) {
	for r, j in rows {
		for i in 0 ..< len(r) {
			if r[i] == '.' {continue}
			c := white ? u32(WHITE) : r[i] == 'e' && len(rows) == 11 ? u32(0x202020) : ink(r[i])
			gfx.rect(x + i * s, y + j * s, s, s, c)
		}
	}
}

bat :: proc(cx, cy, s: int, flap: bool, white := false) {
	if flap {sprite(BAT_UP[:], cx - 11 * s / 2, cy - 9 * s / 2, s, white)} else {sprite(BAT_DOWN[:], cx - 11 * s / 2, cy - 9 * s / 2, s, white)}
}

fence :: proc(x, y: int, k: int) {
	gfx.rect(x, y, CELL, CELL, 0x181c2c)
	gfx.rect(x + 3, y + 2, 3, 20, 0x8890a0)
	gfx.rect(x + 18, y + 2, 3, 20, 0x8890a0)
	for w in 0 ..< 3 {
		gfx.rect(x, y + 5 + w * 6, CELL, 1, 0x5878a8)
		// a spark that runs along the wire
		z := (int(app.t * 26) + k * 7 + w * 9) % 70
		if z < CELL - 4 {gfx.rect(x + z, y + 4 + w * 6, 4, 3, VOLT)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {title(); return}
	g := &app.g
	k := app.slide / SLIDE // 1 at the start of the move
	gfx.text(6, 6, fmt.tprintf("CAVE %d", g.cave), GOLD)
	gfx.text(6, 20, fmt.tprintf("BATS LEFT %d", game.left(g)), TEXT)
	gfx.text_c(W / 2, 6, fmt.tprintf("SCORE %d", g.score), WHITE)
	gfx.text_c(W / 2, 20, fmt.tprintf("BEST %d", app.best[app.clock]), DIM)
	for i in 0 ..< g.lives {sprite(YOU[:], W - 130 + i * 22, 4, 2)}
	gfx.button(W - 52, 8, "MENU", ID_MENU, TEXT, BTN)
	gfx.rect(FX, FY, game.FW * CELL, game.FH * CELL, 0x12121e)
	for y in 0 ..< game.FH {for x in 0 ..< game.FW {
		px, py := FX + x * CELL, FY + y * CELL
		if g.fence[y][x] {fence(px, py, x + y * 5)} else if (x + y) % 2 == 0 {gfx.rect(px, py, CELL, CELL, 0x161626)}
	}}
	slide :: proc(a, b: int, k: f32) -> int {return int(f32(a) * k * CELL + f32(b) * (1 - k) * CELL + 0.5) + CELL / 2}
	flap := int(app.t * 7) % 2 == 0
	for b, i in g.bat {
		if b.on || b.fell && k > 0 {bat(FX + slide(b.px, b.x, k), FY + slide(b.py, b.y, k), 2, flap == (i % 2 == 0), b.fell && k < 0.4)}
	}
	ux, uy := FX + slide(g.px, g.x, k), FY + slide(g.py, g.y, k)
	if g.down && int(app.t * 12) % 2 == 0 {sprite(YOU[:], ux - 9, uy - 11, 2, true)} else {sprite(YOU[:], ux - 9, uy - 11, 2)}
	if !g.down && !g.clear {gfx.zone(FX, FY, game.FW * CELL, game.FH * CELL, ID_FIELD)}
	// below the field: the pad, the jump, the clock
	for i in 0 ..< 9 {
		x, y := W - 170 + i % 3 * 56, 358 + i / 3 * 40
		gfx.rect(x, y, 52, 36, BTN)
		signs := [9]string{"Q", "W", "E", "A", "WAIT", "D", "Z", "X", "C"}
		arrow(x + 26, y + 14, i % 3 - 1, i / 3 - 1)
		if i == 4 {gfx.text_c(x + 26, y + 14, signs[i], TEXT)} else {gfx.text(x + 4, y + 26, signs[i], DIM)}
		gfx.zone(x - 2, y - 2, 56, 40, ID_STEP + i)
	}
	gfx.rect(8, 438, 210, 36, 0x503878)
	gfx.text_c(113, 445, "HYPERSPACE (H)", WHITE)
	gfx.text_c(113, 459, "ANYWHERE, EVEN A FENCE", 0xc8b0e8)
	gfx.zone(8, 438, 210, 36, ID_JUMP)
	gfx.text(8, 360, "LEAD THE BATS INTO THE", TEXT)
	gfx.text(8, 374, "FENCES AND EACH OTHER.", TEXT)
	gfx.text(8, 394, "TAP THE FIELD TO STEP", DIM)
	gfx.text(8, 406, "THAT WAY.", DIM)
	if l := LIMIT[app.clock]; l > 0 && !g.down && !g.clear {
		part := clamp(app.left / l, 0, 1)
		gfx.rect(8, 424, 210, 6, 0x28283c)
		gfx.rect(8, 424, int(210 * part), 6, part < 0.3 ? BAD : GOLD)
	}
	if g.down || g.clear {
		gfx.rect(96, 130, 320, 128, INK)
		gfx.frame(96, 130, 320, 128, GOLD)
		if g.clear {
			gfx.text_c(W / 2, 146, "THE CAVE IS CLEAR", GOOD, 2)
			gfx.text_c(W / 2, 174, fmt.tprintf("%d MOVES, %d JUMPS. BONUS %d.", g.moves, g.jumps, g.bonus), TEXT)
			gfx.text_c(W / 2, 190, fmt.tprintf("THE NEXT HAS %d BATS.", game.swarm(g.cave + 1)), DIM)
		} else if g.over {
			gfx.text_c(W / 2, 146, app.why, BAD)
			gfx.text_c(W / 2, 166, fmt.tprintf("CAVE %d, %d POINTS", g.cave, g.score), WHITE, 1)
			gfx.text_c(W / 2, 186, app.record ? "YOUR BEST YET!" : "THAT WAS YOUR LAST LIFE.", app.record ? GOLD : DIM)
		} else {
			gfx.text_c(W / 2, 150, app.why, BAD)
			gfx.text_c(W / 2, 176, fmt.tprintf("%d %s LEFT. THE CAVE IS NEW.", g.lives, g.lives == 1 ? "LIFE" : "LIVES"), TEXT)
		}
		gfx.rect(W / 2 - 90, 212, 180, 34, GOLD)
		gfx.text_c(W / 2, 225, g.over ? "AGAIN (ENTER)" : "ON (ENTER)", INK)
		gfx.zone(W / 2 - 90, 212, 180, 34, ID_NEXT)
	}
}

arrow :: proc(cx, cy, dx, dy: int) {
	if dx == 0 && dy == 0 {return}
	for i in 0 ..< 5 {gfx.rect(cx + dx * (i * 2 - 5) - 1, cy + dy * (i * 2 - 5) - 1, 3, 3, TEXT)}
	tx, ty := cx + dx * 5, cy + dy * 5
	if dx != 0 && dy != 0 {
		gfx.rect(tx - (dx > 0 ? 6 : 0), ty - 1, 7, 3, TEXT)
		gfx.rect(tx - 1, ty - (dy > 0 ? 6 : 0), 3, 7, TEXT)
	} else {
		for i in 0 ..< 4 {
			gfx.rect(tx - dx * i * 2 + (dx == 0 ? -i * 2 : 0) - 1, ty - dy * i * 2 + (dy == 0 ? -i * 2 : 0) - 1, 3, 3, TEXT)
			gfx.rect(tx - dx * i * 2 + (dx == 0 ? i * 2 : 0) - 1, ty - dy * i * 2 + (dy == 0 ? i * 2 : 0) - 1, 3, 3, TEXT)
		}
	}
}

title :: proc() {
	gfx.text_c(W / 2, 18, "BATS", GOLD, 5)
	for i in 0 ..< 7 {
		a := app.t * 0.9 + f32(i) * 0.9
		bat(W / 2 + int(math.cos(a) * 210), 102 + int(math.sin(a * 2) * 24), 3, int(app.t * 7 + f32(i)) % 2 == 0)
	}
	for i in 0 ..< game.FW {fence(FX + i * CELL, 150, i)}
	lines := [?]string {
		"YOU WAKE IN A FIELD OF ELECTRIC FENCES, WITH BATS.",
		"THE BATS CANNOT SEE FENCES. EACH TURN THEY FLY ONE",
		"STEP STRAIGHT AT YOU, AND ANY THAT MEETS A FENCE OR",
		"ANOTHER BAT IS GONE. OUTLAST THEM ALL.",
		"YOU CAN SEE FENCES, SO PLEASE DO NOT TOUCH ONE.",
		"",
		"TEN POINTS A BAT, AND MORE FOR A CAVE WITHOUT A",
		"JUMP, OR IN NO MORE MOVES THAN THERE WERE BATS.",
	}
	for l, i in lines {gfx.text(40, 190 + i * 15, l, TEXT)}
	gfx.text_c(W / 2, 318, "HOW LONG FOR A MOVE?", DIM)
	for n, i in CLOCKS {
		x := 8 + i * 168
		gfx.rect(x, 332, 160, 30, i == app.clock ? GOLD : BTN)
		gfx.text_c(x + 80, 343, fmt.tprintf("%d %s", i + 1, n), i == app.clock ? INK : TEXT)
		gfx.zone(x, 332, 160, 30, ID_CLOCK + i)
	}
	gfx.rect(W / 2 - 110, 374, 220, 40, GOLD)
	gfx.text_c(W / 2, 390, "WAKE UP (ENTER)", INK)
	gfx.zone(W / 2 - 110, 374, 220, 40, ID_PLAY)
	if app.best[app.clock] > 0 {gfx.text_c(W / 2, 422, fmt.tprintf("YOUR BEST: %d.", app.best[app.clock]), GOLD)}
	gfx.text_c(W / 2, 440, "QWE/ASD/ZXC, ARROWS, NUMBER PAD, OR TAP. H JUMPS.", DIM)
	gfx.text_c(W / 2, 460, "AFTER JOHN BAKER, D.V.M. (SOFTSIDE, JUNE 1981).", DIM)
}
