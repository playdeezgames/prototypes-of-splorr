#+build js
package main

// Mini Golf's page: the course from above, an aim to turn or tap, and nine strengths. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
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

BG :: 0x0c1810
DIM :: 0x80a088
BTN :: 0x24442c
OFF :: 0x14241a
INK :: 0x0c1810
GREEN :: 0x2c7c3c
GREEN_2 :: 0x287438
WALL :: 0xc89058
WALL_2 :: 0x8c5c30

S :: f32(4)
OY :: 34 - 14 * 4
COLOR := [game.PLAYERS]u32{0xffffff, 0xffd040, 0x70c8ff, 0xff8878}

App :: struct {
	playing: bool,
	players: int,
	g:       game.Game,
	floor:   [48][64]bool,
	angle:   f32,
	key:     [2]bool,
	finger:  int, // 0 none, 1 aiming, 2 and 3 turning by button
	held:    f32,
	msg:     string,
	col:     u32,
	note:    f32,
	t, rest: f32,
	best:    int, // alone, strokes; 0 none
	record:  bool,
	words:   [80]u8,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_NEXT :: 3
ID_TURN :: 4
ID_COURSE :: 8
ID_PLAYERS :: 10
ID_HIT :: 20

main :: proc() {
	app.players = 1
	app.best = stored("best")
	app.g.hole = game.hole(8)
	lay()
}

play :: proc() {
	game.start(&app.g, app.players, seed())
	app.playing, app.record = true, false
	lay()
	ready()
	for f, i in ([3]f32{294, 370, 440}) {gfx.tone(f, 120, .Triangle, 0.08, f32(i) * 110)}
}

ready :: proc() {
	app.angle, app.note, app.finger, app.key, app.held = -math.PI / 2, 0, 0, {}, 0
}

// The green is whatever can be reached from the tee.
lay :: proc() {
	app.floor = {}
	open :: proc(x, y: int) -> bool {
		p := [2]f32{f32(x) + 0.5, f32(y) + 0.5} * 2
		for w in app.g.hole.wall {
			d := w.b - w.a
			n := p - (w.a + d * clamp(game.dot(p - w.a, d) / game.dot(d, d), 0, 1))
			if game.dot(n, n) < 3.2 {return false}
		}
		return true
	}
	todo: [dynamic; 48 * 64][2]int
	append(&todo, [2]int{32, 41})
	app.floor[41][32] = true
	for len(todo) > 0 {
		q := pop(&todo)
		for v in ([4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) {
			n := q + v
			if n.x < 0 || n.y < 0 || n.x >= 64 || n.y >= 48 || app.floor[n.y][n.x] || !open(n.x, n.y) {continue}
			app.floor[n.y][n.x] = true
			append(&todo, n)
		}
	}
	f := app.floor
	for y in 1 ..< 47 {for x in 1 ..< 63 {if f[y][x] {for j in -1 ..= 1 {for i in -1 ..= 1 {app.floor[y + j][x + i] = true}}}}}
}

say :: proc(s: string, col: u32, time: f32 = 2) {
	n := copy(app.words[:], s)
	app.msg, app.col, app.note = string(app.words[:n]), col, time
}

hit :: proc(p: int) {
	if game.hit(&app.g, app.angle, p) {gfx.tone(220 + f32(p) * 25, 40, .Square, 0.07); gfx.noise(30, 0.06)}
}

next :: proc() {
	g := &app.g
	if g.phase != .Holed || app.rest > 0 {return}
	was := g.n
	game.next(g)
	if g.phase == .Done {
		if g.players == 1 {
			n, _ := game.total(g, 0)
			app.record = app.best == 0 || n < app.best
			if app.record {app.best = n; keep("best", n)}
		}
		app.rest = 0.8
		for f, i in ([5]f32{392, 494, 587, 494, 784}) {gfx.tone(f, 150, .Triangle, 0.09, f32(i) * 140)}
		return
	}
	if g.n != was {lay()}
	ready()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.note = max(app.note - d, 0)
	g := &app.g
	if app.playing {
		way := (app.key[0] || app.finger == 2 ? f32(-1) : 0) + (app.key[1] || app.finger == 3 ? f32(1) : 0)
		if way != 0 {
			app.held += d
			app.angle += way * d * (app.held < 0.35 ? 0.25 : 1.3)
		} else {app.held = 0}
		#partial switch e := game.step(g, d); e {
		case .Bounce:
			gfx.tone(500, 30, .Triangle, 0.08)
		case .Stop:
			// the aim looks at the cup's side of things again only if the player turns it
		case .In:
			app.rest = 0.5
			over := g.strokes - g.hole.par
			say(g.strokes == 1 ? "A HOLE IN ONE!" : fmt.tprintf("THAT TOOK YOU %d STROKES: %s", g.strokes, over == 0 ? "PAR." : over < 0 ? fmt.tprintf("%d UNDER PAR!", -over) : fmt.tprintf("%d OVER PAR.", over)), over <= 0 ? GOLD : TEXT, 99)
			gfx.tone(180, 70, .Triangle, 0.1)
			gfx.tone(140, 90, .Triangle, 0.1, 80)
			if over < 0 || g.strokes == 1 {for i in 0 ..< 5 {gfx.tone(523 + f32(i) * 131, 90, .Square, 0.05, 200 + f32(i) * 90)}}
		case .Up:
			app.rest = 0.5
			say("TEN STROKES. PICK IT UP AND GO ON.", TEXT, 99)
			gfx.tone(130, 300, .Saw, 0.05)
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

aim :: proc(x, y: f32) {
	d := [2]f32{x / S, (y - f32(OY)) / S} - app.g.ball
	if game.dot(d, d) > 4 {app.angle = math.atan2(d.y, d.x)}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	if c == gfx.KEY_LEFT || c == 'A' {app.key[0] = down != 0}
	if c == gfx.KEY_RIGHT || c == 'D' {app.key[1] = down != 0}
	if down != 1 {return}
	if !app.playing || app.g.phase == .Done {
		switch c {
		case '1' ..= '4':
			if !app.playing {app.players = c - '0'}
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			if !app.playing || app.rest <= 0 {play()}
		case gfx.KEY_ESCAPE:
			app.playing = false
		}
		return
	}
	switch c {
	case '1' ..= '9':
		hit(c - '0')
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		next()
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 2 {app.finger = 0; return}
	if kind == 1 {
		if app.finger == 1 && app.playing && app.g.phase == .Aim {aim(x, y)}
		return
	}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
		app.g.hole = game.hole(8)
		lay()
	case ID_NEXT:
		next()
	case ID_TURN, ID_TURN + 1:
		app.finger = 2 + id - ID_TURN
	case ID_COURSE:
		if app.g.phase == .Aim {app.finger = 1; aim(x, y)} else {next()}
	case ID_PLAYERS ..< ID_PLAYERS + 4:
		app.players = 1 + id - ID_PLAYERS
	case ID_HIT + 1 ..= ID_HIT + 9:
		hit(id - ID_HIT)
	}
}

// ---- drawing ----

course :: proc(oy: int, k: f32 = S, ox: f32 = 0) {
	h := &app.g.hole
	y0 := f32(oy)
	for y in 0 ..< 48 {
		for x := 0; x < 64; x += 1 {
			if app.floor[y][x] {gfx.rectf(ox + f32(x) * 2 * k, y0 + f32(y) * 2 * k, 2 * k, 2 * k, (x / 4 + y / 4) % 2 == 0 ? GREEN : GREEN_2)}
		}
	}
	for pass in 0 ..< 2 {
		size := pass == 0 ? 2.5 * k : 1.5 * k
		for w in h.wall {
			d := w.b - w.a
			n := int(max(abs(d.x), abs(d.y)) * 1.5) + 1
			for i in 0 ..= n {
				p := w.a + d * f32(i) / f32(n)
				gfx.rectf(ox + p.x * k - size / 2, y0 + p.y * k - size / 2, size, size, pass == 0 ? WALL_2 : WALL)
			}
		}
	}
	disc(ox + h.cup.x * k, y0 + h.cup.y * k, 2.5 * k, 0x081008)
}

disc :: proc(x, y, r: f32, col: u32) {
	for i := -r; i < r; i += 1 {
		w := math.sqrt(max(r * r - (i + 0.5) * (i + 0.5), 0))
		gfx.rectf(x - w, y + i, 2 * w, 1, col)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	if g.phase == .Done {draw_card(); return}
	gfx.text(8, 6, fmt.tprintf("HOLE %d, PAR %d", g.n + 1, g.hole.par), GOLD)
	n, over := game.total(g, g.turn)
	if g.players > 1 {gfx.text(8, 20, fmt.tprintf("PLAYER %d", g.turn + 1), COLOR[g.turn])}
	s := g.phase == .Aim ? fmt.tprintf("STROKE %d", g.strokes + 1) : fmt.tprintf("STROKES: %d", g.strokes)
	gfx.text_c(W / 2, 6, s, WHITE)
	s = n == 0 ? "" : fmt.tprintf("TOTAL %d (%s)", n, over == 0 ? "PAR" : fmt.tprintf("%s%d", over > 0 ? "+" : "", over))
	gfx.text(W - 8 - gfx.text_width(s), 6, s, TEXT)
	course(OY)
	if g.phase != .Done {gfx.zone(0, 34, W, 316, ID_COURSE)}
	b := [2]f32{g.ball.x * S, g.ball.y * S + f32(OY)}
	if g.phase == .Aim {
		d := [2]f32{math.cos(app.angle), math.sin(app.angle)}
		for i in 2 ..< 13 {
			p := b + d * (f32(i) * 9 + f32(int(app.t * 20) % 9))
			gfx.rectf(p.x - 1.5, p.y - 1.5, 3, 3, WHITE)
		}
	}
	if g.phase != .Holed || g.strokes == game.MOST && g.phase == .Holed && app.msg[:3] == "TEN" {disc(b.x, b.y, 6.4, COLOR[g.turn])}
	if app.note > 0 {gfx.text_c(W / 2, 353, app.msg, app.col)} else if g.phase == .Aim {
		gfx.text_c(W / 2, 353, g.n == 0 && g.strokes == 0 ? "TAP WHERE TO AIM, OR LEFT AND RIGHT. THEN HIT, FROM 1 TO 9." : "AIM, THEN HIT FROM 1 (A TAP) TO 9 (HARD).", DIM)
	}
	if g.phase == .Holed {
		gfx.button(W / 2 - 100, 384, "GO ON (ENTER)", ID_NEXT, INK, GOLD, 2)
	} else {
		for i in 1 ..= 9 {
			x := 5 + (i - 1) * 56
			on := g.phase == .Aim
			gfx.rect(x, 368, 53, 50, on ? BTN : OFF)
			gfx.rect(x, 418 - i * 5, 5, i * 5, on ? GOLD : FADED)
			gfx.text_c(x + 29, 385, fmt.tprintf("%d", i), on ? WHITE : DIM, 2)
			if on {gfx.zone(x, 366, 56, 54, ID_HIT + i)}
		}
		big(5, 426, 165, 46, "TURN LEFT", ID_TURN)
		big(176, 426, 165, 46, "TURN RIGHT", ID_TURN + 1)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

FADED :: 0x504828

draw_card :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 30, "FINAL SCORE", GOLD, 3)
	x :: proc(i: int) -> int {return 116 + i * 34}
	gfx.text(16, 84, "HOLE", DIM)
	gfx.text(16, 104, "PAR", DIM)
	for i in 0 ..< game.HOLES {
		gfx.text_c(x(i), 84, fmt.tprintf("%d", i + 1), DIM)
		gfx.text_c(x(i), 104, fmt.tprintf("%d", game.PAR[i]), DIM)
	}
	gfx.text_c(x(9) + 12, 104, "24", DIM)
	low := 999
	for p in 0 ..< g.players {n, _ := game.total(g, p); low = min(low, n)}
	for p in 0 ..< g.players {
		y := 136 + p * 30
		gfx.text(16, y, g.players == 1 ? "YOU" : fmt.tprintf("PLAYER %d", p + 1), COLOR[p])
		for i in 0 ..< game.HOLES {
			s := g.card[p][i]
			gfx.text_c(x(i), y, fmt.tprintf("%d", s), s < game.PAR[i] ? GOLD : s == game.PAR[i] ? WHITE : 0xc09080)
		}
		n, over := game.total(g, p)
		gfx.text_c(x(9) + 12, y - 4, fmt.tprintf("%d", n), n == low ? GOLD : WHITE, 2)
		gfx.text_c(x(10) + 16, y, over == 0 ? "PAR" : fmt.tprintf("%s%d", over > 0 ? "+" : "", over), DIM)
	}
	if g.players == 1 {
		gfx.text_c(W / 2, 200, app.record ? "YOUR BEST ROUND YET!" : fmt.tprintf("YOUR BEST ROUND: %d.", app.best), TEXT)
	}
	gfx.button(W / 2 - 108, 290, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "MINI GOLF", GOLD, 5)
	course(38, 1.6, W / 2 - 102)
	lines := [?]string {
		"NINE HOLES WITH BANKED WALLS. AIM THE PUTTER AND HIT THE BALL,",
		"FROM 1, A LIGHT TAP, TO 9, A HARD ONE. EVERY BOUNCE TAKES AS",
		"MUCH OUT OF THE BALL AS A TAP PUTS IN. IT DROPS AT ANY SPEED,",
		"AND PAR FOR THE COURSE IS 24.",
	}
	for l, i in lines {gfx.text(6, 204 + i * 15, l, TEXT)}
	gfx.text(100, 282, "PLAYERS", DIM)
	x := 176
	for i in 1 ..= 4 {x += gfx.button(x, 278, fmt.tprintf("%d", i), ID_PLAYERS + i - 1, i == app.players ? INK : TEXT, i == app.players ? GOLD : BTN, 2) + 12}
	gfx.button(W / 2 - 100, 322, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.best > 0 {gfx.text_c(W / 2, 372, fmt.tprintf("YOUR BEST ROUND ALONE: %d", app.best), GOLD)}
	credit("AFTER \"MINI GOLF\" BY MITCH VOTH", "(SOFTSIDE, FEBRUARY 1981).")
}
