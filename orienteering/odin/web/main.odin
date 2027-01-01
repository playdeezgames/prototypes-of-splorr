#+build js
package main

// Orienteering's page: the map with your own mark on it, a compass, and a few words on what is around you. The map
// never shows where you are, only where you think you are. Rules and map making in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x1c2420
PANEL :: 0x26302c
TEXT :: 0xe8ecdc
DIM :: 0x98a898
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x34483c
OFF :: 0x242c28
INK :: 0x181c18
GOOD :: 0x80e090
BAD :: 0xff8868
PURPLE :: 0xc01890
RED :: 0xe02020
BLUE :: 0x2070c8
BROWN :: 0xc08850

GROUND := [game.Ground]u32{.Woods = 0xf6f2e4, .Meadow = 0xf8dc88, .Pine = 0xb4dca0, .Marsh = 0xc4e0ec, .Thick = 0x58a868, .Boulders = 0xdcd8cc, .Pond = 0x58a8e0}
GROUND_SAYS := [game.Ground]string{.Woods = "IN OPEN WOODS", .Meadow = "IN A MEADOW", .Pine = "AMONG PINES", .Marsh = "IN A MARSH", .Thick = "IN THICK BRUSH", .Boulders = "AMONG BOULDERS", .Pond = "SWIMMING"}
WAY_SAYS := [game.Way]string{.Road = "A GRAVEL ROAD", .Path = "A PATH", .Stream = "A STREAM", .Fence = "A FENCE"}
SPOT_SAYS := [game.Kind]string{.Building = "A CABIN", .Ruin = "A RUIN", .Boulder = "A LONE BOULDER", .Spring = "A SPRING", .Hilltop = "A HILLTOP", .Pond = "A POND", .Crossing = "A CROSSING"}
MODES := [game.Mode]string{.Course = "COURSE", .Score = "SCORE", .Lost = "LOST"}
MODE_SAYS := [game.Mode]string {
	.Course = "FIVE MARKERS, IN ORDER, AS FAST AS YOU CAN.",
	.Score  = "TEN MARKERS, HALF AN HOUR. FAR ONES ARE WORTH MORE.",
	.Lost   = "YOU DO NOT KNOW WHERE YOU ARE. FIND ONE MARKER.",
}
SPEEDS := [5]string{"VERY SLOW", "SLOW", "NORMAL", "FAST", "VERY FAST"}
EIGHT := [8]string{"N", "NE", "E", "SE", "S", "SW", "W", "NW"}

Run :: struct {x, y, n: u8}

App :: struct {
	playing: bool,
	mode:    game.Mode,
	number:  int,
	g:       game.Game,
	contour: [9000]Run,
	contours: int,
	running: bool,
	wait:    f32,
	placing: bool,
	pin:     game.V,
	pinned:  bool,
	said:    string,
	said_buf: [80]u8,
	tone:    u32,
	best:    int,
	record:  bool,
	dirty:   bool,
	idle:    f32,
	done:    int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_RUN :: 3
ID_HERE :: 4
ID_PRAY :: 5
ID_LESS :: 6
ID_MORE :: 7
ID_MAP :: 8
ID_DIAL :: 9
ID_SPEED :: 10
ID_MODE :: 20
ID_NUMBER :: 30

MX :: 4
MY :: 18
DX :: 460
DY :: 74
DR :: 42

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}
keep :: proc(key: string, n: int) {gfx.store_set(key, fmt.tprintf("%d", n))}

big :: proc(x, y, w, h: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, on ? bg : OFF)
	gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? fg : 0x586458)
	if on {gfx.zone(x, y, w, h, id)}
}

main :: proc() {
	app.number = clamp(stored("number"), 0, 999)
	app.mode = game.Mode(clamp(stored("mode"), 0, 2))
	app.done = stored("done")
	if app.number == 0 {app.number = 1 + int(gfx.random() * 998)}
	survey()
}

key_of :: proc() -> string {return fmt.tprintf("best-%d-%d", int(app.mode), app.number)}

// The map for the number shown, and its contour lines.
survey :: proc() {
	g := &app.g
	game.start(g, app.mode, app.number, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.best = stored(key_of())
	app.contours = 0
	level :: proc(g: ^game.Game, i, j: int) -> int {return int(math.floor(game.altitude(g, {f32(i) * 10 + 5, f32(j) * 10 + 5}) / 9))}
	for j in 0 ..< 199 {
		open := false
		for i in 0 ..< 199 {
			z := level(g, i, j)
			if z != level(g, i + 1, j) || z != level(g, i, j + 1) {
				if open && app.contour[app.contours - 1].n < 250 {app.contour[app.contours - 1].n += 1} else if app.contours < len(app.contour) {
					app.contour[app.contours] = {u8(i), u8(j), 1}
					app.contours += 1
					open = true
				}
			} else {open = false}
		}
	}
	app.dirty = true
}

say :: proc(s: string, tone: u32 = TEXT) {
	app.said = fmt.bprintf(app.said_buf[:], "%s", s)
	app.tone = tone
	app.dirty = true
}

play :: proc() {
	keep("number", app.number)
	keep("mode", int(app.mode))
	survey()
	app.playing, app.running, app.pinned, app.placing, app.record = true, false, false, app.mode == .Lost, false
	app.wait = 0
	switch app.mode {
	case .Course: say("YOU ARE AT THE TRIANGLE. TAP MARKER 1 ON THE MAP, THEN RUN.")
	case .Score: say("YOU ARE AT THE TRIANGLE. TAP A MARKER, THEN RUN.")
	case .Lost: say("WHERE ARE YOU? RUN ABOUT, LOOK, AND TAP THE MAP TO MARK IT.")
	}
	for f, i in ([3]f32{523, 523, 784}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 130)}
}

set_bearing :: proc(b: int) {
	app.g.bearing = (b % 360 + 360) % 360
	app.g.plan = 0
	app.pinned, app.dirty = false, true
	if app.running {game.set_off(&app.g)}
}

toggle :: proc() {
	g := &app.g
	if g.over {return}
	app.running = !app.running
	app.dirty = true
	if !app.running {return}
	app.placing = false
	if app.pinned && g.known {g.bearing, g.plan = game.measure(g, app.pin)}
	app.pinned = false
	game.set_off(g)
	say(g.follow >= 0 ? fmt.tprintf("YOU RUN ALONG %s.", WAY_SAYS[g.lines[g.follow].way]) : "YOU RUN ON THE COMPASS.")
	app.wait = 0
}

set_speed :: proc(n: int) {app.g.speed = clamp(n, 1, 5); app.dirty = true}

pray :: proc() {
	if app.g.over {return}
	app.running, app.placing, app.pinned = false, false, false
	game.pray(&app.g)
	say("A VOICE FROM NOWHERE TELLS YOU WHERE YOU ARE. +3 MINUTES.", GOLD)
	for i in 0 ..< 5 {gfx.tone(880 + f32(i % 2) * 220, 220, .Sine, 0.05, f32(i) * 160)}
	if app.g.over {finish()}
}

tap_map :: proc(x, y: f32) {
	g := &app.g
	if g.over {return}
	p := game.V{(x - MX) / 0.2, (y - MY) / 0.2}
	if app.placing || !g.known {
		g.mark, g.known, g.plan = p, true, 0
		app.placing, app.pinned = false, false
		say("MARKED. THAT IS WHERE YOU THINK YOU ARE.")
		gfx.tone(500, 40, .Square, 0.04)
		return
	}
	// the middle of a marker's circle is easy to miss with a thumb
	for c in g.control[:g.control_n] {if c.listed && game.dist(c.at, p) < 55 {p = c.at}}
	app.pin, app.pinned = p, true
	g.bearing, g.plan = game.measure(g, p)
	if app.running {game.set_off(g)}
	say(fmt.tprintf("BEARING %d, %d METERS.", g.bearing, int(g.plan)))
	gfx.tone(700, 30, .Square, 0.04)
}

finish :: proc() {
	g := &app.g
	app.running, app.dirty = false, true
	app.done += 1
	keep("done", app.done)
	if g.mode == .Score {
		app.record = g.score > app.best
		if app.record {app.best = g.score; keep(key_of(), g.score)}
	} else {
		app.record = app.best == 0 || int(g.time) < app.best
		if app.record {app.best = int(g.time); keep(key_of(), app.best)}
	}
	for i in 0 ..< 6 {gfx.tone(440 + f32(i) * 88, 100, .Triangle, 0.09, 200 + f32(i) * 100)}
}

go :: proc() {
	g := &app.g
	e := game.stride(g)
	app.dirty = true
	gfx.noise(18, 0.03)
	if e == .None {return}
	app.running = false
	switch e {
	case .None:
	case .Fix:
		k := g.spots[g.last_spot].kind
		say(fmt.tprintf("%s! NOW YOU KNOW EXACTLY WHERE YOU ARE.", SPOT_SAYS[k]), GOOD)
		gfx.tone(660, 70, .Triangle, 0.09); gfx.tone(880, 90, .Triangle, 0.09, 80)
	case .Control:
		c := g.control[g.last_control]
		say(g.mode == .Score ? fmt.tprintf("MARKER %s: %d POINTS!", string(c.code[:]), c.value) : fmt.tprintf("MARKER %s! YOU PUNCH YOUR CARD.", string(c.code[:])), GOLD)
		for i in 0 ..< 3 {gfx.tone(660 + f32(i) * 220, 80, .Square, 0.05, f32(i) * 90)}
	case .Wrong:
		c := g.control[g.last_control]
		say(fmt.tprintf(c.listed ? "MARKER %s: YOURS, BUT NOT YET." : "MARKER %s IS NOT ON YOUR MAP. WRONG ONE!", string(c.code[:])), BAD)
		gfx.tone(220, 180, .Saw, 0.05)
	case .Crossed:
		say(fmt.tprintf("YOU COME TO %s.", WAY_SAYS[g.crossed]), GOLD)
		gfx.tone(520, 50, .Triangle, 0.08)
	case .Edge:
		say("THAT IS THE EDGE OF THE MAP.", BAD)
	case .Line_End:
		say(fmt.tprintf("%s ENDS HERE.", WAY_SAYS[g.lines[g.follow].way]))
	case .Planned:
		say("THAT IS AS FAR AS YOU MEASURED.")
		gfx.tone(440, 50, .Triangle, 0.06)
	case .Done:
		say("TIME IS UP.", GOLD)
	}
	if g.over {finish()}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.idle += d
	if app.playing && app.running {
		app.wait -= d
		if app.wait <= 0 {app.wait = 0.12; go()}
	}
	// the map is a lot to draw: only when something has changed, or now and then for a resized window
	if app.dirty || app.idle > 0.5 {
		app.dirty, app.idle = false, 0
		draw()
	}
	free_all(context.temp_allocator)
	return true
}

number :: proc(d: int) {
	app.number = (app.number - 1 + d + 999) % 999 + 1
	survey()
}
choose :: proc(m: game.Mode) {app.mode = m; survey()}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down == 0 {return}
	c := int(code)
	app.dirty = true
	if !app.playing {
		switch c {
		case '1' ..= '3': choose(game.Mode(c - '1'))
		case gfx.KEY_LEFT: number(-1)
		case gfx.KEY_RIGHT: number(1)
		case 'R': number(1 + int(gfx.random() * 990))
		case gfx.KEY_ENTER, gfx.KEY_SPACE: if down == 1 {play()}
		}
		return
	}
	switch c {
	case gfx.KEY_LEFT: set_bearing(app.g.bearing - (down == 2 ? 3 : 1))
	case gfx.KEY_RIGHT: set_bearing(app.g.bearing + (down == 2 ? 3 : 1))
	case gfx.KEY_UP: set_speed(app.g.speed + 1)
	case gfx.KEY_DOWN: set_speed(app.g.speed - 1)
	case '1' ..= '5': set_speed(c - '0')
	}
	if down != 1 {return}
	switch c {
	case gfx.KEY_ENTER, gfx.KEY_SPACE: if app.g.over {app.playing = false; survey()} else {toggle()}
	case 'M': place()
	case 'N': aim_next()
	case 'P': pray()
	case gfx.KEY_ESCAPE: app.playing, app.running = false, false; survey()
	}
}

place :: proc() {
	if app.g.over {return}
	app.placing = !app.placing
	app.running = false
	say(app.placing ? "TAP THE MAP WHERE YOU THINK YOU ARE." : "AS YOU WERE.")
}

// N: measure the leg to the marker you need, or the nearest one.
aim_next :: proc() {
	g := &app.g
	if !g.known || g.over {return}
	k := -1
	for c, i in g.control[:g.control_n] {
		if !c.listed || c.got || g.mode == .Course && i != g.next {continue}
		if k < 0 || game.dist(c.at, g.mark) < game.dist(g.control[k].at, g.mark) {k = i}
	}
	if k >= 0 {app.placing = false; tap_map(MX + g.control[k].at.x * 0.2, MY + g.control[k].at.y * 0.2)}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	app.dirty = true
	switch id := gfx.hit(x, y); id {
	case ID_PLAY: if app.playing {app.playing = false; survey()} else {play()}
	case ID_MENU: app.playing, app.running = false, false; survey()
	case ID_RUN: toggle()
	case ID_HERE: place()
	case ID_PRAY: pray()
	case ID_LESS: set_bearing(app.g.bearing - 1)
	case ID_MORE: set_bearing(app.g.bearing + 1)
	case ID_MAP: tap_map(x, y)
	case ID_DIAL: set_bearing(int(game.bearing_of({x - DX, y - DY}) + 0.5))
	case ID_SPEED ..< ID_SPEED + 5: set_speed(id - ID_SPEED + 1)
	case ID_MODE ..< ID_MODE + 3: choose(game.Mode(id - ID_MODE))
	case ID_NUMBER: number(-1)
	case ID_NUMBER + 1: number(1)
	case ID_NUMBER + 2: number(1 + int(gfx.random() * 990))
	}
}

// ---- drawing ----

dots :: proc(a, b: [2]f32, col: u32, size: f32, on, off: f32, start: f32 = 0) -> f32 {
	d := b - a
	n := math.sqrt(d.x * d.x + d.y * d.y)
	s := start
	for t: f32 = 0; t < n; t += 1.5 {
		if math.mod(s, on + off) < on {p := a + d * (t / max(n, 0.01)); gfx.rectf(p.x - size / 2, p.y - size / 2, size, size, col)}
		s += 1.5
	}
	return s
}

ring :: proc(c: [2]f32, r: f32, col: u32, size: f32 = 1.5) {
	n := int(r * 4)
	for i in 0 ..< n {a := f32(i) / f32(n) * math.TAU; gfx.rectf(c.x + math.cos(a) * r - size / 2, c.y + math.sin(a) * r - size / 2, size, size, col)}
}

// The map with its corner at (x, y), k pixels to a meter.
draw_map :: proc(x, y: int, k: f32, whole: bool) {
	g := &app.g
	o := [2]f32{f32(x), f32(y)}
	cell := k * game.CELL
	side := int(k * game.SIDE)
	gfx.rect(x - 1, y - 1, side + 2, side + 2, INK)
	gfx.rect(x, y, side, side, GROUND[.Woods])
	for row, j in g.ground {
		for i := 0; i < game.N; {
			n := 1
			for i + n < game.N && row[i + n] == row[i] {n += 1}
			if row[i] != .Woods {
				gfx.rectf(o.x + f32(i) * cell, o.y + f32(j) * cell, f32(n) * cell, cell, GROUND[row[i]])
				if row[i] == .Marsh && j % 2 == 0 {gfx.rectf(o.x + f32(i) * cell, o.y + f32(j) * cell, f32(n) * cell, 1, 0x4890c0)}
				if row[i] == .Boulders {for q in 0 ..< n {if (i + q + j * 3) % 2 == 0 {gfx.rectf(o.x + f32(i + q) * cell + 1, o.y + f32(j) * cell + 1, cell * 0.4, cell * 0.4, 0x605c54)}}}
			}
			i += n
		}
	}
	d := k * 10
	for c in app.contour[:app.contours] {gfx.rectf(o.x + f32(c.x) * d, o.y + f32(c.y) * d, f32(c.n) * d, max(d * 0.6, 1), BROWN)}
	for &l in g.lines[:g.line_n] {
		s: f32
		for i in 0 ..< l.n - 1 {
			a, b := o + l.pts[i] * k, o + l.pts[i + 1] * k
			switch l.way {
			case .Road: s = dots(a, b, 0x101010, whole ? 3 : 2, 9, 3, s)
			case .Path: s = dots(a, b, 0x303030, whole ? 1.5 : 1, 5, 4, s)
			case .Stream: s = dots(a, b, 0x1878d0, whole ? 2 : 1, 9, 0, s)
			case .Fence:
				s = dots(a, b, 0x404040, 1, 9, 0, s)
				s = dots(a, b, 0x404040, 4, 1.5, 10, 0)
			}
		}
	}
	for s in g.spots[:g.spot_n] {
		p := o + s.at * k
		#partial switch s.kind {
		case .Building: gfx.rectf(p.x - 3, p.y - 3, 6, 6, 0x101010)
		case .Ruin: gfx.frame(int(p.x) - 3, int(p.y) - 3, 7, 7, 0x101010)
		case .Boulder: gfx.rectf(p.x - 2, p.y - 1, 4, 3, 0x101010); gfx.rectf(p.x - 1, p.y - 2, 2, 1, 0x101010)
		case .Spring: ring(p, 3, 0x1878d0)
		case .Hilltop: gfx.rectf(p.x - 1.5, p.y - 1.5, 3, 3, 0x804010)
		}
	}
	if !whole {return}
	// the course: a triangle and circles, in the purple of a real one
	if g.mode != .Lost {
		p := o + g.start * k
		dots(p + {0, -8}, p + {7, 5}, PURPLE, 2, 9, 0); dots(p + {7, 5}, p + {-7, 5}, PURPLE, 2, 9, 0); dots(p + {-7, 5}, p + {0, -8}, PURPLE, 2, 9, 0)
	}
	at := g.start
	for c, i in g.control[:g.control_n] {
		if !c.listed {continue}
		p := o + c.at * k
		col: u32 = c.got ? 0x208838 : PURPLE
		ring(p, 8, col, 2)
		if g.mode == .Course {
			a, e := o + at * k, c.at - at
			e = e / max(game.size(e), 1) * 10
			dots(a + e, p - e, col, 1, 9, 0)
			at = c.at
		}
		s := g.mode == .Course ? fmt.tprintf("%d", i + 1) : g.mode == .Score ? fmt.tprintf("%d", c.value) : string(app.g.control[i].code[:])
		w := gfx.text_width(s)
		tx, ty := clamp(int(p.x) + 10, x, x + side - w), clamp(int(p.y) - 14, y, y + side - 9)
		gfx.rect(tx - 1, ty - 1, w + 1, 9, 0xfffdf0)
		gfx.text(tx, ty, s, col)
	}
	if g.over {
		for i in 0 ..< g.trail_n - 1 {
			if game.dist(g.trail[i], g.trail[i + 1]) < 80 {dots(o + g.trail[i] * k, o + g.trail[i + 1] * k, RED, 2, 9, 0)}
		}
		return
	}
	if !g.known {return}
	p := o + g.mark * k
	if app.pinned {
		q := o + app.pin * k
		dots(p, q, BLUE, 1.5, 4, 3)
		dots(q + {-4, 0}, q + {5, 0}, BLUE, 1.5, 9, 0); dots(q + {0, -4}, q + {0, 5}, BLUE, 1.5, 9, 0)
	} else {
		v := game.toward(f32(g.bearing))
		dots(p + v * 7, p + v * 26, RED, 1.5, 9, 0)
	}
	for z, i in ([2]u32{WHITE, RED}) {
		s: f32 = i == 0 ? 4 : 2
		dots(p + {-5, -5}, p + {5, 5}, z, s, 9, 0); dots(p + {5, -5}, p + {-5, 5}, z, s, 9, 0)
	}
}

clock :: proc(t: f32) -> string {return fmt.tprintf("%d:%02d", int(t) / 60, int(t) % 60)}

around :: proc() -> string {
	g := &app.g
	d, k, _, way := game.nearest(g, g.at)
	where_: string
	if d < game.ON {
		b := int(game.bearing_of(way) / 45 + 0.5) % 8
		where_ = fmt.tprintf("ON %s THAT RUNS %s AND %s.", WAY_SAYS[g.lines[k].way], EIGHT[b], EIGHT[(b + 4) % 8])
	} else {where_ = fmt.tprintf("%s.", GROUND_SAYS[game.ground_at(g, g.at)])}
	up := game.slope(g, g.at)
	grade := game.size(up)
	e := EIGHT[int(game.bearing_of(up) / 45 + 0.5) % 8]
	return grade < 0.06 ? fmt.tprintf("YOU ARE %s LEVEL.", where_) : fmt.tprintf("YOU ARE %s %s IS %s.", where_, e, grade > 0.3 ? "STEEPLY UP" : "UPHILL")
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	draw_map(MX, MY, 0.2, true)
	gfx.zone(MX, MY, 400, 400, ID_MAP)
	gfx.text(4, 5, fmt.tprintf("MAP %d  %s", g.number, MODES[g.mode]), DIM)
	s := ""
	switch g.mode {
	case .Course: if g.next < g.listed {c := g.control[g.next].code; s = fmt.tprintf("FIND MARKER %d, %c%c", g.next + 1, c[0], c[1])}
	case .Score: s = fmt.tprintf("%d POINTS", g.score)
	case .Lost: c := g.control[0].code; s = fmt.tprintf("FIND MARKER %c%c", c[0], c[1])
	}
	if !g.over {gfx.text(404 - gfx.text_width(s), 5, s, GOLD)}
	gfx.text(4, 426, app.said, app.tone)
	if g.over {
		r := g.mode == .Score ? fmt.tprintf("%d POINTS.", g.score) : fmt.tprintf("TIME %s, GOOD TIME %s.", clock(g.time), clock(g.par))
		gfx.text(4, 442, fmt.tprintf("%s RED LINE: WHERE YOU WENT.", r), TEXT)
		gfx.text(4, 458, app.record ? "YOUR BEST ON THIS MAP!" : g.mode == .Score ? fmt.tprintf("YOUR BEST HERE: %d.", app.best) : fmt.tprintf("YOUR BEST HERE: %s.", clock(f32(app.best))), GOLD)
	} else {
		gfx.text(4, 442, around(), TEXT)
		gfx.text(4, 458, "MAP: TAP A PLACE TO MEASURE. N: NEXT MARKER.", DIM)
	}
	// the panel
	gfx.rect(408, 0, 104, 420, PANEL)
	ring({DX, DY}, DR, TEXT, 2)
	for i in 0 ..< 24 {a := f32(i) * 15; v := game.toward(a); dots([2]f32{DX, DY} + v * (i % 6 == 0 ? 33 : 37), [2]f32{DX, DY} + v * 41, DIM, 1.5, 9, 0)}
	gfx.text_c(DX, DY - 31, "N", TEXT)
	v := game.toward(f32(g.bearing))
	dots({DX, DY}, [2]f32{DX, DY} + v * 36, RED, 4, 9, 0)
	dots({DX, DY}, [2]f32{DX, DY} - v * 20, WHITE, 3, 9, 0)
	gfx.zone(DX - DR - 4, DY - DR - 4, DR * 2 + 8, DR * 2 + 8, ID_DIAL)
	gfx.text_c(DX, 8, fmt.tprintf("BEARING %d", g.bearing), WHITE)
	big(412, 124, 46, 22, "- 1", ID_LESS, !g.over)
	big(462, 124, 46, 22, "+ 1", ID_MORE, !g.over)
	gfx.text_c(DX, 154, SPEEDS[g.speed - 1], WHITE)
	for i in 0 ..< 5 {big(411 + i * 20, 166, 18, 26, fmt.tprintf("%d", i + 1), ID_SPEED + i, !g.over, i + 1 == g.speed ? INK : TEXT, i + 1 == g.speed ? GOLD : BTN)}
	gfx.text_c(DX, 198, fmt.tprintf("STRAY TO %d", int(game.stray(g) + 0.5)), g.follow >= 0 && app.running ? GOOD : DIM)
	gfx.text(412, 218, g.mode == .Score ? "LEFT" : "TIME", DIM)
	gfx.text(508 - gfx.text_width(clock(0)) - 8, 218, clock(g.mode == .Score ? max(game.LIMIT - g.time, 0) : g.time), WHITE)
	if g.mode != .Score {gfx.text(412, 232, "GOOD", DIM); gfx.text(460, 232, clock(g.par), DIM)}
	gfx.text(412, 246, fmt.tprintf("TIRED %.1f", g.tired), DIM)
	if g.plan > 0 {gfx.text(412, 260, fmt.tprintf("GO %d M", int(g.plan)), GOLD)}
	if g.over {
		big(412, 276, 96, 50, "MENU", ID_PLAY, true, INK, GOLD)
	} else {
		big(412, 276, 96, 50, app.running ? "STOP" : "RUN", ID_RUN, true, INK, app.running ? BAD : GOOD)
		gfx.text_c(DX, 314, "ENTER", INK)
		big(412, 332, 96, 26, app.placing ? "TAP MAP" : "I AM HERE M", ID_HERE, true, app.placing ? INK : TEXT, app.placing ? GOLD : BTN)
		big(412, 362, 96, 26, "PRAY P", ID_PRAY)
		big(412, 392, 96, 22, "MENU", ID_MENU)
	}
}

draw_title :: proc() {
	gfx.text(8, 12, "ORIENTEERING", GOLD, 4)
	draw_map(300, 62, 0.1, false)
	gfx.text_c(400, 268, fmt.tprintf("MAP %d", app.number), WHITE, 2)
	big(300, 290, 44, 26, "<", ID_NUMBER)
	big(348, 290, 104, 26, "ANY (R)", ID_NUMBER + 2)
	big(456, 290, 44, 26, ">", ID_NUMBER + 1)
	lines := [?]string {
		"FIND THE MARKERS IN THE WOODS",
		"WITH A MAP AND A COMPASS.",
		"",
		"THE MAP NEVER SHOWS WHERE YOU",
		"ARE. THE RED CROSS IS ONLY",
		"WHERE YOU THINK YOU ARE. YOU",
		"STRAY, AND MORE THE FASTER YOU",
		"RUN AND THE MORE TIRED YOU ARE.",
		"",
		"ROADS, PATHS AND STREAMS LEAD",
		"YOU TRUE. A CABIN, A BOULDER OR",
		"A HILLTOP TELLS YOU EXACTLY",
		"WHERE YOU ARE. SO RUN FAST TO",
		"THOSE, AND SLOWLY FROM THEM.",
		"",
		"WHITE: WOODS. YELLOW: MEADOW.",
		"GREEN: THICK. BROWN: HEIGHT.",
	}
	for l, i in lines {gfx.text(8, 62 + i * 15, l, TEXT)}
	for m, i in MODES {big(8 + int(i) * 168, 328, 160, 30, fmt.tprintf("%d %s", int(i) + 1, m), ID_MODE + int(i), true, i == app.mode ? INK : TEXT, i == app.mode ? GOLD : BTN)}
	gfx.text_c(W / 2, 366, MODE_SAYS[app.mode], TEXT)
	if app.best > 0 {gfx.text_c(W / 2, 380, app.mode == .Score ? fmt.tprintf("YOUR BEST ON THIS MAP: %d.", app.best) : fmt.tprintf("YOUR BEST ON THIS MAP: %s.", clock(f32(app.best))), GOLD)}
	big(W / 2 - 110, 394, 220, 40, "RUN (ENTER)", ID_PLAY, true, INK, GOLD)
	gfx.text_c(W / 2, 448, "AFTER \"ORIENTEERING AT JACQUE'S COULEE\" BY", DIM)
	gfx.text_c(W / 2, 462, "MICHAEL A. O'KEEFE (SOFTSIDE, MAY 1981).", DIM)
}
