#+build js
package main

// Invader from Ceres' page: ranks of Cereals, the milk gun, and a finger to steer by. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x080812
TEXT :: 0xe8e6f0
DIM :: 0x8c8cac
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x2c2c50
INK :: 0x101018
GOOD :: 0x80e090
BAD :: 0xff7860
MILK :: 0xf4f8ff

LEVELS := [3]string{"SOGGY", "CRISP", "FROSTED"}
NAMES := [game.Kind]string{.Chet_Os = "CHET-OS", .Corn_Flake = "CORN FLAKES", .Puffed_Rice = "PUFFED RICE", .Wheat_Square = "WHEAT BITS", .Oat = "ROLLED OATS"}
// The commercial's Os come in these colors.
OS := [4]u32{0xe8b04a, 0xe0573e, 0x5aa65a, 0x4f86c6}

Bit :: struct {
	at, v: [2]f32,
	left:  f32,
	col:   u32,
}
Float :: struct {
	at:   [2]f32,
	left: f32,
	n:    int,
}

App :: struct {
	playing: bool,
	level:   int,
	g:       game.Game,
	left, right, fire: bool,
	finger:  bool,
	goal:    f32,
	bits:    [120]Bit,
	float:   [8]Float,
	t:       f32,
	rest:    f32,
	beat:    f32,
	banner:  f32,
	word:    string,
	best:    [3]int,
	record:  bool,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_LEVEL :: 10

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

main :: proc() {
	for &b, i in app.best {b = stored(fmt.tprintf("best%d", i))}
	app.level = clamp(stored("level"), 0, 2)
}

play :: proc() {
	game.start(&app.g, app.level, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record, app.finger = true, false, false
	app.bits, app.float = {}, {}
	app.banner, app.word = 2, "HERE THEY COME"
	gfx.store_set("level", fmt.tprintf("%d", app.level))
	for f, i in ([4]f32{262, 330, 392, 523}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 90)}
}

burst :: proc(at: [2]f32, col: u32, n: int, fast: f32) {
	k := 0
	for &b in app.bits {
		if b.left > 0 {continue}
		a := f32(gfx.random()) * 6.283
		b = {at, [2]f32{math.cos(a), math.sin(a)} * fast * (0.3 + f32(gfx.random())), 0.4 + f32(gfx.random()) * 0.5, col}
		k += 1
		if k == n {return}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.banner = max(app.banner - d, 0)
	g := &app.g
	if app.playing && !g.over {
		move := f32(int(app.right)) - f32(int(app.left))
		if app.finger && move == 0 {move = clamp((app.goal - g.x) / 6, -1, 1)}
		e: game.Events
		old, shot := g.flier, g.shot
		score := g.score
		for left := d; left > 0; left -= 1.0 / 60 {e += game.step(g, move, app.fire || app.finger, min(left, 1.0 / 60))}
		if .Fired in e {gfx.tone(900, 40, .Triangle, 0.06); gfx.tone(600, 50, .Triangle, 0.05, 35)}
		if .Killed in e || .Killed_Flier in e {
			big := .Killed_Flier in e
			at := shot.at
			burst(at, MILK, 8, 90)
			burst(at, big ? GOLD : 0xd8a050, big ? 16 : 8, big ? 130 : 80)
			gfx.noise(big ? 160 : 80, 0.1)
			gfx.tone(big ? 880 : 440, 70, .Square, 0.05)
			for &f in app.float {if f.left <= 0 {f = {at, 0.9, g.score - score}; break}}
		}
		if .Swooped in e {for i in 0 ..< 4 {gfx.tone(700 - f32(i) * 90, 60, .Sine, 0.05, f32(i) * 60)}}
		if .Spat in e {gfx.tone(260, 50, .Saw, 0.03)}
		if .Back in e {
			app.banner, app.word = 1.6, "IT GOT PAST, AND BROUGHT FRIENDS"
			gfx.tone(330, 90, .Square, 0.05); gfx.tone(392, 120, .Square, 0.05, 90)
		}
		if .Hit in e {
			burst({g.x, game.FLOOR}, WHITE, 40, 150)
			gfx.noise(600, 0.18)
			gfx.tone(110, 400, .Saw, 0.06)
			for o, i in old {if o.on && !g.flier[i].on {burst(o.at, GOLD, 10, 100)}}
		}
		if .Wave in e {app.banner, app.word = 2, fmt.bprintf(word_buf[:], "WAVE %d", g.wave); for i in 0 ..< 4 {gfx.tone(392 + f32(i) * 98, 80, .Square, 0.05, f32(i) * 80)}}
		// the ranks' march, quicker as they thin out
		app.beat -= d
		if app.beat <= 0 && game.count(g) > 0 {
			app.beat = 0.25 + f32(game.count(g)) * 0.018
			gfx.tone(int(app.t * 2) % 2 == 0 ? 82 : 98, 45, .Square, 0.03)
		}
		if .Over in e {
			app.rest = 1
			if g.score > app.best[g.level] {app.best[g.level] = g.score; app.record = true; gfx.store_set(fmt.tprintf("best%d", g.level), fmt.tprintf("%d", g.score))}
			for i in 0 ..< 7 {gfx.tone(400 - f32(i) * 40, 130, .Triangle, 0.1, 400 + f32(i) * 130)}
		}
	}
	for &b in app.bits {if b.left > 0 {b.left -= d; b.at += b.v * d; b.v.y += 120 * d}}
	for &f in app.float {if f.left > 0 {f.left -= d; f.at.y -= 24 * d}}
	draw()
	free_all(context.temp_allocator)
	return true
}
word_buf: [40]u8

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	on := down != 0
	c := int(code)
	switch c {
	case gfx.KEY_LEFT, 'A': app.left = on
	case gfx.KEY_RIGHT, 'D': app.right = on
	case gfx.KEY_SPACE, gfx.KEY_UP: app.fire = on
	}
	if down != 1 {return}
	switch c {
	case '1' ..= '3': if !app.playing {app.level = c - '1'}
	case gfx.KEY_ENTER: if !app.playing || app.g.over && app.rest <= 0 {play()}
	case gfx.KEY_ESCAPE: app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 2 {app.finger = false; return}
	if kind == 1 {if app.finger {app.goal = x}; return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY: if !app.playing || app.rest <= 0 {play()}
	case ID_MENU: app.playing = false
	case ID_LEVEL ..< ID_LEVEL + 3: app.level = id - ID_LEVEL
	case: if app.playing && !app.g.over {app.finger = true; app.goal = x}
	}
}

// ---- drawing ----

CHET := [11]string {
	"...ooooo...",
	".ooooooooo.",
	".ooo...ooo.",
	"ooo.....ooo",
	"owe.....ewo",
	"oo.......oo",
	"ooo.....ooo",
	"ooo.mmm.ooo",
	".oooooooo..",
	".ooooooooo.",
	"...ooooo...",
}
FLAKE := [11]string {
	"....ooo....",
	"..ooossoo..",
	".oossooooo.",
	"ooooooosooo",
	"oweoooooewo",
	"ooooosooooo",
	".ooooosooo.",
	".oommmmmoo.",
	"..oooooso..",
	"...oosoo...",
	".....o.....",
}
RICE := [11]string {
	"....ooo....",
	"...ooooo...",
	"...osooo...",
	"..ooooooo..",
	"..oeooeoo..",
	"..oooooso..",
	"..oosoooo..",
	"..oommmoo..",
	"...ooooo...",
	"...ooooo...",
	"....ooo....",
}
SQUARE := [11]string {
	".s.s.s.s.s.",
	"ooooooooooo",
	".osososooo.",
	"ooooooooooo",
	".oweoooewo.",
	"ooooooooooo",
	".osososooo.",
	"ooommmmmooo",
	".ooooooooo.",
	"ooooooooooo",
	".s.s.s.s.s.",
}
OAT := [11]string {
	"...........",
	"...oooooo..",
	".ooooooooo.",
	"oosooosoooo",
	"ooeoooooeoo",
	"sssssssssss",
	"ooooooooooo",
	".oommmmooo.",
	".ooooooooo.",
	"...ooooo...",
	"...........",
}

cereal :: proc(p: [2]f32, k: game.Kind, col: int, z: f32 = 2, tilt: f32 = 0) {
	p := p
	if tilt == 0 {p = {math.floor(p.x) + (z == 3 ? 0.5 : 0), math.floor(p.y) + (z == 3 ? 0.5 : 0)}} // whole pixels leave no seams
	art := CHET
	body, mark: u32 = OS[col % 4], 0x101010
	switch k {
	case .Chet_Os:
	case .Corn_Flake: art, body, mark = FLAKE, 0xf0a830, 0xc87818
	case .Puffed_Rice: art, body, mark = RICE, 0xf4ead0, 0xd0c098
	case .Wheat_Square: art, body, mark = SQUARE, 0xc08840, 0x885820
	case .Oat: art, body, mark = OAT, 0xd8c098, 0xa08858
	}
	for row, j in art {
		for i in 0 ..< len(row) {
			c: u32
			switch row[i] {
			case 'o': c = body
			case 's': c = mark
			case 'e': c = 0x101010
			case 'w': c = WHITE
			case 'm': c = 0x401010
			case: continue
			}
			x, y := (f32(i) - 5.5) * z, (f32(j) - 5.5) * z
			if tilt != 0 {s, q := math.sin(tilt), math.cos(tilt); x, y = x * q - y * s, x * s + y * q}
			gfx.rectf(p.x + x, p.y + y, z + (tilt != 0 ? 0.5 : 0), z + (tilt != 0 ? 0.5 : 0), c)
		}
	}
	// two legs, kicking
	if tilt == 0 {
		u: f32 = int(app.t * 4 + f32(col)) % 2 == 0 ? 0 : z
		gfx.rectf(p.x - 3 * z, p.y + 5.5 * z, z, z + u, body); gfx.rectf(p.x + 2 * z, p.y + 5.5 * z, z, 2 * z - u, body)
	}
}

// The gun is a milk carton with a spout.
carton :: proc(x, y: f32, z: f32 = 1) {
	gfx.rectf(x - 11 * z, y - 2 * z, 22 * z, 18 * z, 0xf4f8ff)
	gfx.rectf(x - 11 * z, y + 5 * z, 22 * z, 6 * z, 0x3080d0)
	gfx.rectf(x - 8 * z, y - 6 * z, 16 * z, 4 * z, 0xd8e0f0)
	gfx.rectf(x - 2.5 * z, y - 12 * z, 5 * z, 7 * z, 0xf04838)
}

stars :: proc() {
	for i in 0 ..< 70 {
		v := f32(4 + i % 3 * 5)
		y := math.mod(f32(i * 67 % 420) + app.t * v, 420)
		gfx.rectf(f32(i * 131 % W), y, 1 + f32(i % 3) * 0.5, 1 + f32(i % 3) * 0.5, i % 4 == 0 ? 0xa0a0d0 : 0x50507c)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	stars()
	if !app.playing {draw_title(); return}
	g := &app.g
	for r in 0 ..< game.ROWS {for c in 0 ..< game.COLS {if g.alive[r][c] {cereal(game.place(g, r, c), game.kind(r), c)}}}
	for f in g.flier {if f.on {cereal(f.at, game.kind(f.row), f.col, 2, f.t < 0.5 ? f.t * 6.28 : math.sin(app.t * 7 + f32(f.col)) * 0.45)}}
	if g.shot.on {gfx.rectf(g.shot.at.x - 2, g.shot.at.y - 6, 4, 12, MILK); gfx.rectf(g.shot.at.x - 1, g.shot.at.y + 6, 2, 5, 0xa0b8e0)}
	for s in g.spit {if s.on {gfx.rectf(s.at.x - 3, s.at.y - 3, 6, 6, 0xffb040); gfx.rectf(s.at.x - 1, s.at.y - 7, 2, 4, 0xc06020)}}
	if !g.over && !(g.safe > 0 && int(app.t * 12) % 2 == 0) {carton(g.x, game.FLOOR)}
	for b in app.bits {if b.left > 0 {gfx.rectf(b.at.x, b.at.y, 3, 3, b.col)}}
	for f in app.float {if f.left > 0 {gfx.text_c(int(f.at.x), int(f.at.y), fmt.tprintf("%d", f.n), GOLD)}}
	gfx.rect(0, 0, W, 18, BG)
	gfx.text(6, 5, fmt.tprintf("SCORE %d", g.score), WHITE)
	gfx.text_c(W / 2, 5, fmt.tprintf("WAVE %d", g.wave), DIM)
	s := fmt.tprintf("BEST %d", max(app.best[g.level], g.score))
	gfx.text(506 - gfx.text_width(s), 5, s, GOLD)
	gfx.rect(0, 422, W, 1, 0x38385c)
	for i in 0 ..< game.HITS - g.hits {carton(18 + f32(i) * 26, 440, 0.7)}
	if g.hits == game.HITS && !g.over {gfx.text(8, 436, "THE LAST CARTON!", BAD)}
	if g.over {
		gfx.rect(56, 150, 400, 150, 0x181830); gfx.frame(56, 150, 400, 150, GOLD)
		gfx.text_c(W / 2, 164, "BREAKFAST WINS", BAD, 3)
		gfx.text_c(W / 2, 202, fmt.tprintf("%d POINTS. WAVE %d.", g.score, g.wave), WHITE)
		gfx.text_c(W / 2, 218, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d.", app.best[g.level]), GOLD)
		gfx.rect(W / 2 - 100, 240, 200, 40, app.rest > 0 ? 0x383848 : GOLD)
		gfx.text_c(W / 2, 256, "AGAIN (ENTER)", INK)
		gfx.zone(W / 2 - 100, 240, 200, 40, ID_PLAY)
	} else if app.banner > 0 {
		gfx.text_c(W / 2, 300, app.word, GOLD, len(app.word) > 20 ? 1 : 2)
	}
	gfx.text(6, 462, "ARROWS AND SPACE, OR HOLD A FINGER WHERE THE GUN SHOULD GO.", DIM)
	gfx.button(W - 44, 432, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 14, "INVADER FROM", TEXT, 3)
	gfx.text_c(W / 2, 44, "CERES", GOLD, 6)
	for k, i in game.Kind {
		x := f32(52 + i * 102)
		cereal({x, 120 + math.sin(app.t * 2 + f32(i)) * 4}, k, k == .Chet_Os ? int(app.t) : i, 3)
		gfx.text_c(int(x), 148, NAMES[k], i == 0 ? GOLD : DIM)
	}
	lines := [?]string {
		"CERES IS NAMED FOR THE GODDESS OF GRAIN, AND THE CEREALS WHO",
		"LIVE THERE MEAN TO DO AWAY WITH ALL ANIMAL LIFE. THEY HAVE",
		"SEEN WHAT WE EAT IN THE MORNING. YOU HAVE MILK.",
		"",
		"THE RANKS ARE WORTH 10 EACH. ONE THAT SWOOPS IS WORTH 100.",
		"CHET-OS, MADE FROM REAL OS, ARE WORTH DOUBLE.",
		"",
		"A CEREAL THAT GETS PAST YOU GOES BACK UP AND BRINGS FRIENDS.",
		"FIVE HITS YOU CAN TAKE. THE SIXTH IS THE LAST.",
	}
	for l, i in lines {gfx.text(8, 174 + i * 15, l, TEXT)}
	for n, i in LEVELS {
		x := 8 + i * 168
		gfx.rect(x, 318, 160, 30, i == app.level ? GOLD : BTN)
		gfx.text_c(x + 80, 329, fmt.tprintf("%d %s", i + 1, n), i == app.level ? INK : TEXT)
		gfx.zone(x, 318, 160, 30, ID_LEVEL + i)
	}
	gfx.rect(W / 2 - 110, 360, 220, 40, GOLD)
	gfx.text_c(W / 2, 376, "POUR THE MILK (ENTER)", INK)
	gfx.zone(W / 2 - 110, 360, 220, 40, ID_PLAY)
	if app.best[app.level] > 0 {gfx.text_c(W / 2, 410, fmt.tprintf("YOUR BEST: %d.", app.best[app.level]), GOLD)}
	gfx.text_c(W / 2, 426, "ARROWS AND SPACE, OR HOLD AND DRAG A FINGER.", DIM)
	gfx.text_c(W / 2, 448, "AFTER \"GALAXIA\" BY MICHAEL PRESCOTT (SOFTSIDE, MAY 1981).", DIM)
	gfx.text_c(W / 2, 462, "CHET-OS: FROM THE ADVENTURES OF CHET WAKELY.", DIM)
}
