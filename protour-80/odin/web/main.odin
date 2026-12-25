#+build js
package main

// ProTour 80's page: the hole from above with the bag and the swing under it, then the green from the side.
// Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
FIELD :: 276 // the hole fills the canvas down to here

BG :: 0x0c1810
TEXT :: 0xf0f8e8
DIM :: 0x88a088
GOLD :: 0xffd048
RED :: 0xff7860
BTN :: 0x204030
INK :: 0x0c1810
ROUGH :: 0x1c5028
FAIR :: 0x3c9040
GREEN :: 0x70d868
SAND :: 0xe8d890
SKY :: 0x78b8e8

HUE := [game.MAX_PLAYERS]u32{0xffffff, 0xffd048, 0xff8870, 0x90c8ff}
LABEL := [game.CLUBS]string{"1W", "2W", "3W", "4W", "1I", "2I", "3I", "4I", "5I", "6I", "7I", "8I", "9I", "SW"}
LIES := [game.Lie]string{.Tee = "ON THE TEE", .Fairway = "ON THE FAIRWAY", .Rough = "IN THE ROUGH", .Sand = "IN THE SAND", .Green = "ON THE GREEN"}

Run :: struct {x, y, w: i16, lie: game.Lie}

App :: struct {
	playing: bool,
	g:       game.Game,
	shown:   game.Game, // what is on the screen while a shot sinks in
	hold:    f32,
	players: int,
	mode:    game.Mode,
	best:    [game.Mode]int,
	have:    [game.Mode]bool,
	record:  bool,
	runs:    [1600]Run,
	nruns:   int,
	drawn:   int, // the hole the runs are of, from 1
	note:    string,
	note_t:  f32,
	note_c:  u32,
	t:       f32,
	drag:    bool,
}

app: App

ID_PLAYERS :: 1
ID_MODE :: 6
ID_PLAY :: 9
ID_MENU :: 10
ID_SWING :: 11
ID_AIM :: 12 // left, right
ID_PUTT :: 14
ID_LONG :: 15 // four of them
ID_ON :: 20
ID_CLUB :: 30

BY := [4]int{-5, -1, 1, 5}
MODES := [game.Mode]string{.Meter = "SWING IT YOURSELF", .Printed = "AS PRINTED"}
WAYS := [game.Mode][2]string {
	.Meter = {"PRESS TO START THE SWING, AGAIN FOR POWER, AND AGAIN", "AS THE MARK COMES BACK TO THE BALL."},
	.Printed = {"CHOOSE THE CLUB AND THE DIRECTION. CHANCE DOES THE REST,", "AND THE WEDGE GOES 30 TO 70 YARDS."},
}

best_key :: proc(m: game.Mode) -> string {return fmt.tprintf("best%d", int(m))}

main :: proc() {
	app.players = 1
	buf: [16]u8
	for m in game.Mode {
		if v, ok := gfx.store_get(best_key(m), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[m], app.have[m] = n, true}
		}
	}
}

play :: proc() {
	game.start(&app.g, app.players, app.mode, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record, app.hold, app.drawn, app.drag = true, false, 0, 0, false
	app.note_t = 0
	for f, i in ([3]f32{392, 494, 587}) {gfx.tone(f, 110, .Triangle, 0.08, f32(i) * 90)}
}

tell :: proc(s: string, col: u32 = GOLD, secs: f32 = 2) {app.note, app.note_t, app.note_c = s, secs, col}

name :: proc(w: int) -> string {return fmt.tprintf("PLAYER %d", w + 1)}

// What just happened, with the game as it was before it.
heard :: proc(was: ^game.Game) {
	g := &app.g
	e := g.events
	g.events = {}
	if .Hit in e {gfx.noise(35, 0.14); gfx.tone(900, 30, .Square, 0.05)}
	if .Putt in e {gfx.tone(500, 30, .Triangle, 0.1)}
	if .Out in e {gfx.tone(220, 260, .Saw, 0.06); tell("OUT OF BOUNDS! ONE MORE STROKE, AND BACK.", RED, 2.6)}
	if .Sand in e {gfx.noise(160, 0.1); tell("IN THE SAND", SAND)}
	if .Rough in e {gfx.noise(80, 0.05); tell("IN THE ROUGH", DIM)}
	if .Land in e && g.lie == .Fairway {gfx.tone(180, 50, .Triangle, 0.08)}
	if .Lip in e {gfx.tone(760, 40, .Triangle, 0.06)}
	if .On in e || .Ace in e || .Cup in e || .Pickup in e {
		s := was
		if .Cup in e {s.at = f32(s.h.cup)}
		if .On in e {s.ball = s.to; s.lie = .Green}
		if .Ace in e {s.ball = s.h.pin}
		app.shown, app.hold = s^, 1.7
		// only on the way out of a shot is there anything left to show
		app.shown.phase = .On in e || .Ace in e || (.Pickup in e && s.phase == .Flight) ? .Flight : .Rolling
		app.shown.t = 1
		if .On in e {
			gfx.tone(660, 90, .Triangle, 0.08); gfx.tone(880, 140, .Triangle, 0.08, 90)
			tell(keep(fmt.tprintf("ON THE GREEN, %d FEET FROM THE CUP", int(math.round(game.to_pin(&app.shown) * 3)))), GREEN, 1.7)
		} else if .Pickup in e {
			gfx.tone(200, 300, .Saw, 0.06)
			tell("TWELVE STROKES. PICK IT UP.", RED, 1.7)
		} else {
			for f, i in ([4]f32{523, 659, 784, 1047}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 80)}
			tell(game.called(s.strokes, s.h.par), GOLD, 1.7)
		}
	}
}

kept: [80]u8

// Words that must outlast the frame they are made in.
keep :: proc(s: string) -> string {
	n := copy(kept[:], s)
	return string(kept[:n])
}

finish :: proc() {
	g := &app.g
	for w in 0 ..< g.players {
		o := game.over(g, w)
		if !app.have[g.mode] || o < app.best[g.mode] {
			app.best[g.mode], app.have[g.mode], app.record = o, true, true
		}
	}
	if app.record {gfx.store_set(best_key(g.mode), fmt.tprintf("%d", app.best[g.mode]))}
	for f, i in ([5]f32{523, 659, 784, 659, 1047}) {gfx.tone(f, 130, .Triangle, 0.08, f32(i) * 120)}
}

swing :: proc() {
	if app.hold > 0 {return}
	was := app.g
	game.press(&app.g)
	if app.g.meter.stage != was.meter.stage && app.g.phase == .Shot {gfx.tone(app.g.meter.stage == .Power ? 330 : 440, 30, .Square, 0.04)}
	heard(&was)
}

putt :: proc() {
	if app.hold > 0 {return}
	was := app.g
	game.stroke_putt(&app.g)
	heard(&was)
}

go_on :: proc() {
	if app.hold > 0 {return}
	game.go_on(&app.g)
	if app.g.phase == .Over {finish()} else {gfx.tone(440, 60, .Triangle, 0.07)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	app.note_t = max(app.note_t - d, 0)
	if app.playing {
		if app.hold > 0 {
			app.hold -= d
		} else {
			was := app.g
			game.step(&app.g, d)
			if app.g.events != {} {heard(&was)}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

club_by :: proc(n: int) {
	c := app.g.club
	game.pick(&app.g, c + n)
	if app.g.club != c {gfx.tone(600, 15, .Square, 0.03)}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	g := &app.g
	if !app.playing {
		if down == 2 {return}
		switch c {
		case '1' ..= '4': app.players = c - '0'
		case 'S': app.mode = app.mode == .Meter ? .Printed : .Meter
		case gfx.KEY_ENTER: play()
		}
		return
	}
	if c == gfx.KEY_ESCAPE {
		app.playing = false
		return
	}
	go := (c == gfx.KEY_SPACE || c == gfx.KEY_ENTER) && down == 1
	if app.hold > 0 {
		if go {app.hold = 0}
		return
	}
	#partial switch g.phase {
	case .Shot:
		by := f32(math.PI / 180) * (down == 2 ? 1.5 : 0.5)
		switch c {
		case gfx.KEY_LEFT, 'A': game.turn_aim(g, -by)
		case gfx.KEY_RIGHT, 'D': game.turn_aim(g, by)
		case gfx.KEY_UP, 'W': club_by(-1)
		case gfx.KEY_DOWN, 'S': club_by(1)
		}
		if go {swing()}
	case .Putt:
		switch c {
		case gfx.KEY_LEFT, 'A': game.set_putt(g, g.putt - 1)
		case gfx.KEY_RIGHT, 'D': game.set_putt(g, g.putt + 1)
		case gfx.KEY_UP, 'W': game.set_putt(g, g.putt + 5)
		case gfx.KEY_DOWN, 'S': game.set_putt(g, g.putt - 5)
		}
		if go {putt()}
	case .Card:
		if go {go_on()}
	case .Over:
		if go {play()}
	}
}

scale :: proc(h: ^game.Hole) -> f32 {return W / h.size.x}

point :: proc(x, y: f32) {
	g := &app.g
	if y >= FIELD {return}
	if g.phase == .Shot {game.aim_at(g, {x, y} / scale(&g.h))}
	if g.phase == .Putt {
		ft := (x - 2) / 4
		game.set_putt(g, int(math.round((ft - g.at) * (f32(g.h.cup) < g.at ? -1 : 1))))
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	g := &app.g
	if kind == 2 {
		app.drag = false
		return
	}
	if kind == 1 {
		if app.drag && app.playing && app.hold <= 0 {point(x, y)}
		return
	}
	id := gfx.hit(x, y)
	if !app.playing {
		switch id {
		case ID_PLAYERS ..< ID_PLAYERS + 4: app.players = id - ID_PLAYERS + 1
		case ID_MODE, ID_MODE + 1: app.mode = game.Mode(id - ID_MODE)
		case ID_PLAY: play()
		}
		return
	}
	if id == ID_MENU {
		app.playing = false
		return
	}
	if app.hold > 0 {
		app.hold = 0
		return
	}
	if g.phase == .Shot && g.meter.stage != .Idle { // anywhere will do in the middle of a swing
		swing()
		return
	}
	switch id {
	case ID_SWING: swing()
	case ID_AIM: game.turn_aim(g, -math.PI / 360)
	case ID_AIM + 1: game.turn_aim(g, math.PI / 360)
	case ID_PUTT: putt()
	case ID_LONG ..< ID_LONG + 4: game.set_putt(g, g.putt + BY[id - ID_LONG])
	case ID_ON:
		if g.phase == .Over {play()} else {go_on()}
	case ID_CLUB ..< ID_CLUB + game.CLUBS: club_by(id - ID_CLUB - g.club)
	case -1:
		if y < FIELD {
			app.drag = true
			point(x, y)
		}
	}
}

// ---- drawing ----

disc :: proc(c: game.V, r: f32, col: u32) {
	for y := -r; y < r; y += 1 {
		h := math.sqrt(max(r * r - (y + 0.5) * (y + 0.5), 0))
		gfx.rectf(math.round(c.x - h), math.round(c.y + y), math.round(h * 2), 1, col)
	}
}

dots :: proc(a, b: game.V, gap, size: f32, col: u32) {
	n := int(linalg.distance(a, b) / gap)
	for i in 1 ..= n {
		p := linalg.lerp(a, b, f32(i) * gap / max(linalg.distance(a, b), 1))
		gfx.rectf(math.round(p.x - size / 2), math.round(p.y - size / 2), size, size, col)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := app.hold > 0 ? &app.shown : &app.g
	switch g.phase {
	case .Shot, .Flight: draw_hole(g)
	case .Putt, .Rolling: draw_green(g)
	case .Card, .Over: draw_card(g)
	}
	if app.note_t > 0 && g.phase != .Card && g.phase != .Over {
		w := gfx.text_width(app.note) + 16
		gfx.rect(W / 2 - w / 2, 6, w, 18, INK)
		gfx.text_c(W / 2, 11, app.note, app.note_c)
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

// The ground is worked out once a hole, as strips of one color.
survey :: proc(h: ^game.Hole) {
	app.nruns = 0
	k := scale(h)
	for y := 0; y < FIELD; y += 3 {
		at, lie := 0, game.Lie.Rough
		for x := 0; x <= W; x += 2 {
			l := x == W ? game.Lie.Tee : game.lie_at(h, game.V{f32(x) + 1, f32(y) + 1.5} / k)
			if l == lie {continue}
			if lie != .Rough && app.nruns < len(app.runs) {
				app.runs[app.nruns] = {i16(at), i16(y), i16(x - at), lie}
				app.nruns += 1
			}
			at, lie = x, l
		}
	}
}

draw_ground :: proc(g: ^game.Game) {
	gfx.rect(0, 0, W, FIELD, ROUGH)
	for i in 0 ..< 150 { // tufts
		x, y := (i * 197 + g.hole * 71) % W, (i * 89 + i * i * 7 + g.hole * 37) % (FIELD - 4)
		gfx.rect(x, y, 2, 4, 0x28683a)
	}
	for r in app.runs[:app.nruns] {
		col: u32 = r.lie == .Green ? GREEN : r.lie == .Sand ? SAND : FAIR
		if r.lie == .Fairway && (int(r.y) / 12) % 2 == 0 {col = 0x44983f}
		gfx.rect(int(r.x), int(r.y), int(r.w), 3, col)
	}
}

draw_hole :: proc(g: ^game.Game) {
	if app.drawn != g.hole + 1 {
		survey(&g.h)
		app.drawn = g.hole + 1
	}
	k := scale(&g.h)
	draw_ground(g)
	tee := g.h.path[0] * k
	gfx.rectf(tee.x - 6, tee.y - 9, 12, 18, 0x58b050)
	gfx.rectf(tee.x + 5, tee.y - 9, 3, 3, TEXT)
	gfx.rectf(tee.x + 5, tee.y + 6, 3, 3, TEXT)
	pin := g.h.pin * k
	w := game.who(g)
	ball := g.ball * k
	if g.phase == .Shot {
		reach := game.CARRY[g.club] * game.from_lie(g.club, g.lie)
		end := (g.ball + game.V{math.cos(g.aim), math.sin(g.aim)} * reach) * k
		dots(ball, end, 8, 2, 0xe8ffe0)
		gfx.frame(int(end.x) - 5, int(end.y) - 5, 10, 10, GOLD)
	}
	gfx.rectf(math.round(pin.x) - 1, math.round(pin.y) - 1, 3, 3, INK)
	gfx.rectf(math.round(pin.x), math.round(pin.y) - 26, 2, 26, TEXT)
	gfx.rectf(math.round(pin.x) + 2, math.round(pin.y) - 26, 12, 8, RED)
	gfx.text(int(pin.x) + 4, int(pin.y) - 26, fmt.tprintf("%d", g.hole + 1), INK)
	if g.phase == .Flight && app.hold <= 0 {
		up := math.sin(min(g.t, 1) * math.PI) * linalg.distance(g.from, g.to) * k * 0.16
		disc(ball, 2, 0x103018)
		ball.y -= up
		disc(ball, 3 + up / 30, HUE[w])
	} else {
		disc(ball + {1, 1}, 4, INK)
		disc(ball, 3.5, HUE[w])
	}

	// the panel, over the end of a line that is aimed off the ground
	gfx.rect(0, FIELD, W, H - FIELD, BG)
	gfx.rect(0, FIELD, W, 2, FAIR)
	y := FIELD + 10
	gfx.text(10, y, fmt.tprintf("HOLE %d", g.hole + 1), GOLD, 2)
	gfx.text(120, y + 4, fmt.tprintf("PAR %d, %d YARDS", g.h.par, g.h.yards), TEXT)
	gfx.text(300, y + 4, fmt.tprintf("%s, STROKE %d", name(w), g.strokes + (g.phase == .Shot ? 1 : 0)), HUE[w])
	y += 24
	gfx.text(10, y, LIES[g.lie], g.lie == .Sand ? SAND : g.lie == .Rough ? RED : TEXT)
	gfx.text(300, y, fmt.tprintf("%d YARDS TO THE CUP", int(math.round(game.to_pin(g)))), TEXT)
	if g.phase == .Flight {
		gfx.text_c(W / 2, y + 60, fmt.tprintf("%d YARDS", int(math.round(g.last * min(g.t, 1)))), TEXT, 2)
		return
	}
	y += 18
	for l, i in LABEL {
		on := g.club == i
		gfx.button(8 + i * 36, y, l, ID_CLUB + i, on ? INK : TEXT, on ? GOLD : BTN)
	}
	y += 24
	c := g.club
	kind := c < 4 ? "WOOD" : "IRON"
	what := c == game.WEDGE ? "SAND WEDGE" : fmt.tprintf("%d %s", c < 4 ? c + 1 : c - 3, kind)
	reach := int(math.round(game.CARRY[c] * game.from_lie(c, g.lie)))
	gfx.text(10, y, c == game.WEDGE && g.mode == .Printed ? fmt.tprintf("%s: 30 TO %d YARDS", what, reach) : fmt.tprintf("%s: ABOUT %d YARDS", what, reach), GOLD)
	gfx.text(300, y, fmt.tprintf("DIRECTION %.1f", game.direction(g.aim)), TEXT)
	gfx.button(434, y - 4, "<", ID_AIM, TEXT, BTN)
	gfx.button(466, y - 4, ">", ID_AIM + 1, TEXT, BTN)
	y += 20
	if g.mode == .Printed {
		gfx.button(W / 2 - 60, y + 4, "HIT IT", ID_SWING, INK, GOLD, 2)
	} else {
		draw_meter(g, y)
	}
	gfx.text(10, 462, "ARROWS: AIM AND CLUB. SPACE: SWING. OR POINT AND TOUCH.", DIM)
}

draw_meter :: proc(g: ^game.Game, y: int) {
	// 0 is the ball, at x 90; a full swing is 300 to its right
	x0, full :: 90, 300
	gfx.rect(x0 - 60, y + 14, full + 75, 16, BTN)
	gfx.rect(x0 - 5, y + 14, 11, 16, FAIR)
	gfx.rect(x0, y + 10, 1, 24, TEXT)
	for i in 1 ..= 4 {
		gfx.rect(x0 + full * i / 4, y + 10, 1, 24, DIM)
		gfx.text_c(x0 + full * i / 4, y, fmt.tprintf("%d", int(math.round(game.CARRY[g.club] * game.from_lie(g.club, g.lie) * f32(i) / 4))), DIM)
	}
	gfx.text_c(x0, y, "BALL", DIM)
	m := g.meter
	if m.stage == .Impact {gfx.rect(x0, y + 18, int(m.power * full), 8, GOLD)}
	if m.stage != .Idle {gfx.rect(x0 + int(m.pos * full) - 2, y + 8, 5, 28, 0xffffff)}
	label := m.stage == .Idle ? "SWING" : m.stage == .Power ? "POWER" : " HIT "
	gfx.button(410, y + 8, label, ID_SWING, INK, GOLD, 2)
	say := m.stage == .Idle ? "THREE PRESSES: START, POWER, AND MEET THE BALL." : m.stage == .Power ? "PRESS WHEN THE MARK SHOWS THE DISTANCE YOU WANT." : "PRESS AS THE MARK CROSSES THE BALL. LATE GOES LEFT."
	gfx.text(10, y + 42, say, TEXT)
}

draw_green :: proc(g: ^game.Game) {
	gfx.rect(0, 0, W, FIELD, SKY)
	gfx.rect(0, 140, W, FIELD - 140, 0xa8d4f0)
	for i in 0 ..< 32 { // trees behind
		t := 24 + (i * 37 + g.hole * 13) % 30
		gfx.rect(i * 16, 176 - t, 16, t + 100, 0x4a8a58)
	}
	ground :: proc(g: ^game.Game, ft: f32) -> f32 {return 196 - game.height(g, ft) * 6}
	for i in 0 ..< 256 {
		y := math.round(ground(g, f32(i) / 2))
		gfx.rectf(f32(i) * 2, y, 2, FIELD - y, i % 40 < 20 ? 0x4cb050 : 0x54ba58)
		gfx.rectf(f32(i) * 2, y, 2, 4, GREEN)
	}
	w := game.who(g)
	cx := 2 + g.h.cup * 4
	cy := int(ground(g, f32(g.h.cup)))
	gfx.rect(cx - 5, cy, 11, 12, INK)
	gfx.rect(cx, cy - 84, 2, 90, TEXT)
	gfx.rect(cx + 2, cy - 84, 30, 18, RED)
	gfx.text(cx + 10, cy - 82, fmt.tprintf("%d", g.hole + 1), INK, 2)
	bx, by := 2 + g.at * 4, ground(g, g.at)
	in_cup := app.hold > 0 && g.at == f32(g.h.cup)
	if g.phase == .Putt {
		// a level line from the ball shows the rise and fall, and a mark the length that is chosen
		for x := 0; x < W; x += 12 {gfx.rect(x, int(by), 5, 1, 0x207038)}
		dir: f32 = f32(g.h.cup) < g.at ? -1 : 1
		mx := bx + dir * f32(g.putt) * 4
		if mx >= 0 && mx <= W {
			my := ground(g, clamp((mx - 2) / 4, 0, game.GREEN_FT))
			gfx.rectf(mx - 1, my - 26, 2, 20, GOLD)
			gfx.rectf(mx - 5, my - 28, 10, 4, GOLD)
		} else {
			gfx.text(dir < 0 ? 6 : W - 14, 120, dir < 0 ? "<" : ">", GOLD)
		}
	}
	disc({math.round(bx), math.round(by) - (in_cup ? -6 : 4)}, 4.5, HUE[w])

	gfx.rect(0, FIELD, W, 2, FAIR)
	y := FIELD + 10
	gfx.text(10, y, fmt.tprintf("HOLE %d", g.hole + 1), GOLD, 2)
	gfx.text(120, y + 4, fmt.tprintf("PAR %d", g.h.par), TEXT)
	gfx.text(300, y + 4, fmt.tprintf("%s, STROKE %d", name(w), g.strokes + (g.phase == .Putt ? 1 : 0)), HUE[w])
	y += 30
	gfx.text(10, y, fmt.tprintf("%d FEET TO THE CUP", int(math.round(game.to_cup(g)))), TEXT)
	if g.phase != .Putt {return}
	y += 24
	gfx.text(10, y + 5, fmt.tprintf("PUTT %d FEET", g.putt), GOLD, 2)
	x := 236
	for b, i in BY {x += gfx.button(x, y + 2, fmt.tprintf("%s%d", b > 0 ? "+" : "", b), ID_LONG + i, TEXT, BTN) + 8}
	gfx.button(424, y, "PUTT", ID_PUTT, INK, GOLD, 2)
	y += 40
	gfx.text(10, y, "THAT IS HOW FAR IT WOULD ROLL ON LEVEL GROUND.", TEXT)
	gfx.text(10, y + 14, "GIVE IT MORE UPHILL AND LESS DOWNHILL.", TEXT)
	gfx.text(10, 462, "ARROWS: LENGTH. SPACE: PUTT. OR POINT AND TOUCH.", DIM)
}

sign :: proc(n: int) -> string {return n == 0 ? "EVEN" : fmt.tprintf("%s%d", n > 0 ? "+" : "", n)}

draw_card :: proc(g: ^game.Game) {
	gfx.text_c(W / 2, 24, g.phase == .Over ? "THE ROUND IS OVER" : fmt.tprintf("AFTER HOLE %d", g.hole + 1), GOLD, 2)
	x0, y0, dx, dy :: 104, 74, 32, 32
	gfx.rect(8, y0 - 10, W - 16, dy * (g.players + 2) + 2, 0xe8f0d8)
	for i in 0 ..= g.players + 2 {gfx.rect(8, y0 - 10 + i * dy, W - 16, 2, 0x50805a)}
	gfx.text(16, y0 + 3, "HOLE", INK)
	gfx.text(16, y0 + dy + 3, "PAR", INK)
	par := 0
	for i in 0 ..< game.HOLES {
		x := x0 + i * dx
		gfx.rect(x - 8, y0 - 10, 1, dy * (g.players + 2), 0x50805a)
		gfx.text_c(x + 8, y0 + 3, fmt.tprintf("%d", i + 1), INK)
		if g.pars[i] == 0 {continue}
		gfx.text_c(x + 8, y0 + dy + 3, fmt.tprintf("%d", g.pars[i]), INK)
		par += g.pars[i]
	}
	gfx.rect(x0 + 9 * dx - 8, y0 - 10, 2, dy * (g.players + 2), 0x50805a)
	tx := x0 + 9 * dx + 4
	gfx.text(tx, y0 + 3, "TOTAL", INK)
	gfx.text(tx, y0 + dy + 3, fmt.tprintf("%d", par), INK)
	low := 1000
	for w in 0 ..< g.players {low = min(low, game.total(g, w))}
	for w in 0 ..< g.players {
		y := y0 + dy * (w + 2) + 3
		gfx.text(16, y, name(w), INK)
		for i in 0 ..< game.HOLES {
			s := g.card[w][i]
			if s == 0 {continue}
			col: u32 = s < g.pars[i] ? 0xb02020 : INK
			gfx.text_c(x0 + i * dx + 8, y, fmt.tprintf("%d", s), col)
		}
		gfx.text(tx, y, fmt.tprintf("%d %s", game.total(g, w), game.over(g, w) == 0 ? "E" : sign(game.over(g, w))), g.players > 1 && game.total(g, w) == low ? 0xb02020 : INK)
	}
	y := y0 + dy * (g.players + 2) + 20
	if g.phase == .Card {
		gfx.text_c(W / 2, y, g.players > 1 ? "RED IS UNDER PAR. THE LOWEST SCORE TEES OFF FIRST." : "RED IS UNDER PAR.", DIM)
		gfx.button(W / 2 - 100, y + 30, g.hole + 1 < game.HOLES ? "GO ON (ENTER)" : "FINISH (ENTER)", ID_ON, INK, GOLD, 2)
		return
	}
	if g.players == 1 {
		o := game.over(g, 0)
		gfx.text_c(W / 2, y, fmt.tprintf("%d STROKES: %s", game.total(g, 0), o == 0 ? "EVEN PAR" : o < 0 ? fmt.tprintf("%d UNDER PAR", -o) : fmt.tprintf("%d OVER PAR", o)), TEXT)
	} else {
		n, who := 0, 0
		for w in 0 ..< g.players {if game.total(g, w) == low {n += 1; who = w}}
		gfx.text_c(W / 2, y, n == 1 ? fmt.tprintf("%s WINS WITH %d", name(who), low) : fmt.tprintf("A TIE AT %d", low), TEXT)
	}
	if app.record {gfx.text_c(W / 2, y + 16, "THE BEST ROUND ON THIS MACHINE!", GOLD)}
	gfx.button(W / 2 - 104, y + 40, "AGAIN (ENTER)", ID_ON, INK, GOLD, 2)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "PROTOUR 80", GOLD, 4)
	gfx.rect(0, 72, W, 60, SKY)
	for i in 0 ..< 128 {
		y := 112 + int(math.sin(f32(i) * 0.09) * 7)
		gfx.rect(i * 4, y, 4, 132 - y, FAIR)
		gfx.rect(i * 4, y, 4, 3, GREEN)
	}
	gfx.rect(400, 78, 2, 32, TEXT)
	gfx.rect(402, 78, 16, 10, RED)
	t := math.mod(app.t * 0.45, 1.4)
	if t < 1 {disc({60 + t * 340, 108 - math.sin(t * math.PI) * 30}, 4, TEXT)}
	gfx.text_c(W / 2, 148, "NINE HOLES OF GOLF, NEVER THE SAME TWICE.", TEXT)
	gfx.text(40, 178, "PLAYERS", DIM)
	for i in 1 ..= 4 {
		on := app.players == i
		gfx.button(120 + (i - 1) * 34, 174, fmt.tprintf("%d", i), ID_PLAYERS + i - 1, on ? INK : TEXT, on ? GOLD : BTN)
	}
	x := 40
	for m in game.Mode {
		on := app.mode == m
		x += gfx.button(x, 206, MODES[m], ID_MODE + int(m), on ? INK : TEXT, on ? GOLD : BTN) + 12
	}
	gfx.text(x, 210, "(S)", DIM)
	for l, i in WAYS[app.mode] {gfx.text(40, 234 + i * 14, l, TEXT)}
	gfx.text(40, 274, "OFF THE FAIRWAY OR IN THE SAND, THE NEXT SHOT IS WILD.", DIM)
	gfx.text(40, 288, "OFF THE SCREEN COSTS A STROKE AND THE DISTANCE.", DIM)
	gfx.text(40, 302, "ON THE GREEN, CHOOSE ONLY HOW FAR, AND MIND THE SLOPES.", DIM)
	if app.have[app.mode] {gfx.text_c(W / 2, 328, fmt.tprintf("BEST ROUND: %s", app.best[app.mode] == 0 ? "EVEN PAR" : sign(app.best[app.mode])), GREEN)}
	gfx.button(W / 2 - 96, 354, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"PROTOUR 80\" AND \"MASTERS GOLF\" BY DAVID BOHLKE", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, AUGUST 1980).", DIM)
}
