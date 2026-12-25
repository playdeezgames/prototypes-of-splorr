#+build js
package main

// Escape's page: the maze being made from above, then the same maze from inside. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
VIEW :: 336 // the view fills the canvas down to here
MID :: VIEW / 2
WIDE :: 0.8 // half the view, as a tangent
TALL :: 236 // pixels of a wall one cell away
COLS :: W / 2

BG :: 0x141018
TEXT :: 0xf0ecff
DIM :: 0x9088a8
GOLD :: 0xffd048
RED :: 0xff7868
GREEN :: 0x78e090
BTN :: 0x302840
INK :: 0x141018

Screen :: enum {Title, Making, Walk, Map, Out}
Aid :: enum {Look, Compass, Prints}
AIDS := [Aid]string{.Look = "SEE THE MAZE FIRST (V)", .Compass = "COMPASS (C)", .Prints = "FOOTPRINTS (P)"}

App :: struct {
	screen: Screen,
	g:      game.Game,
	level:  int,
	aids:   bit_set[Aid],
	best:   [game.LEVELS + 1]int,
	record: bool,
	made:   f32, // cuts shown
	wait:   f32, // left to look at it
	fx, fy: f32, // where a step began
	fa:     f32, // and a turn, in quarters
	ta:     f32,
	k:      f32, // through the step, 1 when still
	bump:   f32,
	t:      f32,
}

app: App

ID_LEVEL :: 1
ID_AID :: 12
ID_PLAY :: 16
ID_MENU :: 17
ID_GO :: 18
ID_LEFT :: 19
ID_RIGHT :: 20
ID_BACK :: 21
ID_MAP :: 22
ID_NEXT :: 23
ID_VIEW :: 24

best_key :: proc(l: int) -> string {return fmt.tprintf("best%d", l)}

main :: proc() {
	app.level, app.aids = 3, {.Look, .Compass, .Prints}
	buf: [16]u8
	for l in 1 ..= game.LEVELS {
		if v, ok := gfx.store_get(best_key(l), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[l] = n}
		}
	}
}

play :: proc() {
	game.start(&app.g, app.level, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.made, app.wait, app.record, app.k, app.bump = 0, 10, false, 1, 0
	app.fx, app.fy, app.fa, app.ta = f32(app.g.x), f32(app.g.y), 0, 0
	app.screen = .Look in app.aids ? .Making : .Walk
	gfx.tone(330, 90, .Triangle, 0.08)
}

enter :: proc() {
	app.screen = .Walk
	gfx.tone(220, 120, .Triangle, 0.09)
}

finish :: proc() {
	app.screen = .Out
	n := game.score(&app.g)
	if n > app.best[app.g.level] {
		app.best[app.g.level], app.record = n, true
		gfx.store_set(best_key(app.g.level), fmt.tprintf("%d", n))
	}
	for f, i in ([5]f32{523, 659, 784, 1047, 1319}) {gfx.tone(f, 110, .Triangle, 0.09, f32(i) * 100)}
}

walk :: proc() {
	if app.k < 1 {return}
	x, y := app.g.x, app.g.y
	if !game.forward(&app.g) {
		if app.bump <= 0 {gfx.tone(110, 80, .Square, 0.06); app.bump = 0.25}
		return
	}
	if app.g.out {
		finish()
		return
	}
	app.fx, app.fy, app.k = f32(x), f32(y), 0
	gfx.noise(30, 0.05)
	gfx.noise(30, 0.04, 110)
}

turn :: proc(by: int) {
	if app.k < 1 {return}
	app.fa = f32(int(app.g.dir))
	app.ta = app.fa + f32(by)
	app.fx, app.fy = f32(app.g.x), f32(app.g.y)
	app.k = 0
	game.turn(&app.g, by)
}

open_map :: proc() {
	if app.k < 1 {return}
	game.look(&app.g)
	app.screen = .Map
	gfx.tone(660, 60, .Triangle, 0.08)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	app.bump = max(app.bump - d, 0)
	#partial switch app.screen {
	case .Making:
		n := f32(app.g.ncuts)
		if app.made < n {
			was := int(app.made)
			app.made = min(app.made + d * max(n / 3.5, 20), n)
			if int(app.made) / 4 != was / 4 {gfx.tone(300 + f32(int(app.made) * 7 % 200), 12, .Square, 0.015)}
		} else {
			app.wait -= d
			if app.wait <= 0 {enter()}
		}
	case .Walk:
		if app.k < 1 {
			app.k = min(app.k + d * 4.5, 1)
			if app.k >= 1 {
				app.fx, app.fy = f32(app.g.x), f32(app.g.y)
				app.fa = f32(int(app.g.dir))
				app.ta = app.fa
			}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

act :: proc(id: int) {
	switch id {
	case ID_LEVEL ..< ID_LEVEL + game.LEVELS: app.level = id - ID_LEVEL + 1
	case ID_AID ..< ID_AID + 3: app.aids ~= {Aid(id - ID_AID)}
	case ID_PLAY: play()
	case ID_MENU: app.screen = .Title
	case ID_GO: walk()
	case ID_LEFT: turn(-1)
	case ID_RIGHT: turn(1)
	case ID_BACK: turn(2)
	case ID_MAP: open_map()
	case ID_NEXT:
		#partial switch app.screen {
		case .Making: enter()
		case .Map: app.screen = .Walk
		case .Out: play()
		}
	}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if app.screen == .Walk {
		switch c {
		case gfx.KEY_UP, 'F', 'W': walk(); return
		case gfx.KEY_LEFT, 'L': turn(-1); return
		case gfx.KEY_RIGHT, 'R': turn(1); return
		}
	}
	if down == 2 {return}
	if c == gfx.KEY_ESCAPE {
		app.screen = .Title
		return
	}
	go := c == gfx.KEY_ENTER || c == gfx.KEY_SPACE
	switch app.screen {
	case .Title:
		switch c {
		case '1' ..= '9': app.level = c - '0'
		case '0': app.level = 10
		case gfx.KEY_LEFT: app.level = max(app.level - 1, 1)
		case gfx.KEY_RIGHT: app.level = min(app.level + 1, game.LEVELS)
		case 'V': act(ID_AID)
		case 'C': act(ID_AID + 1)
		case 'P': act(ID_AID + 2)
		case gfx.KEY_ENTER: play()
		}
	case .Walk:
		if c == gfx.KEY_DOWN || c == 'A' {turn(2)}
		if c == 'H' || c == 'M' {open_map()}
	case .Making, .Out: if go {act(ID_NEXT)}
	case .Map: if go || c == 'H' || c == 'M' {act(ID_NEXT)}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if id == ID_VIEW {id = x < W / 4 ? ID_LEFT : x > W * 3 / 4 ? ID_RIGHT : ID_GO}
	act(id)
}

// ---- drawing ----

shade :: proc(c: u32, k: f32) -> u32 {
	r, g, b := f32(c >> 16 & 255) * k, f32(c >> 8 & 255) * k, f32(c & 255) * k
	return u32(r) << 16 | u32(g) << 8 | u32(b)
}

inside :: proc() {
	g := &app.g
	e := app.k * app.k * (3 - 2 * app.k)
	a := (app.fa + (app.ta - app.fa) * e) * math.PI / 2
	f := [2]f32{math.cos(a), math.sin(a)}
	r := [2]f32{-f.y, f.x}
	eye := [2]f32{app.fx + (f32(g.x) - app.fx) * e + 0.5, app.fy + (f32(g.y) - app.fy) * e + 0.5} - f * (0.3 - app.bump * 0.3)
	for i in 0 ..< 12 { // darker toward the horizon
		k := 1 - f32(i) / 13
		gfx.rect(0, i * MID / 12, W, MID / 12 + 1, shade(0x2c2848, k))
		gfx.rect(0, VIEW - (i + 1) * MID / 12, W, MID / 12 + 1, shade(0x584838, k))
	}
	depth: [COLS]f32
	for i in 0 ..< COLS {
		c := (f32(i) + 0.5) / COLS * 2 - 1
		ray := f + r * c * WIDE
		s := game.cast_ray(g, eye.x, eye.y, ray.x, ray.y)
		depth[i] = s.dist
		h := min(TALL / max(s.dist, 0.05), 4000)
		top, bottom := max(MID - h / 2, 0), min(MID + h / 2, VIEW)
		x := f32(i * 2)
		if s.exit {
			gfx.rectf(x, top, 2, bottom - top, 0xa0d8ff)
			gfx.rectf(x, min(MID + h * 0.08, bottom), 2, max(bottom - MID - h * 0.08, 0), 0x70c060)
			if s.along < 0.08 || s.along > 0.92 {gfx.rectf(x, top, 2, bottom - top, 0xc8a860)}
			gfx.rectf(x, top, 2, max(MID - h * 0.42 - top, 0), 0xc8a860)
			continue
		}
		k := clamp(1.12 / (1 + s.dist * 0.28), 0.1, 1)
		col: u32 = s.side ? 0x9068b0 : 0xb088d0
		if s.along < 0.035 || s.along > 0.965 {k *= 0.55} // the posts
		gfx.rectf(x, top, 2, bottom - top, shade(col, k))
		skirt := MID + h * 0.42
		for m in ([3]f32{-0.25, 0, 0.25}) { // seams between the stones
			sy := MID + h * m
			if s.dist < 7 && sy > 0 && sy < VIEW {gfx.rectf(x, sy, 2, max(h * 0.012, 1), shade(col, k * 0.75))}
		}
		if skirt < bottom {gfx.rectf(x, skirt, 2, bottom - skirt, shade(col, k * 0.6))}
	}
	if .Prints in app.aids {
		for y in 0 ..< g.h {for x in 0 ..< g.w {
			if !g.been[y][x] || (x == g.x && y == g.y) {continue}
			v := [2]f32{f32(x) + 0.5, f32(y) + 0.5} - eye
			z := v.x * f.x + v.y * f.y
			if z < 0.45 {continue}
			sx := W / 2 + (v.x * r.x + v.y * r.y) / z * (W / 2 / WIDE)
			if sx < 4 || sx > W - 4 || depth[int(sx) / 2] < z {continue}
			sy := MID + TALL / 2 / z
			w := 16 / z
			gfx.rectf(sx - w * 1.4, sy - w * 0.3, w, w * 0.5, shade(0xe8c890, clamp(1.3 / (1 + z * 0.3), 0.2, 1)))
			gfx.rectf(sx + w * 0.4, sy - w * 0.7, w, w * 0.5, shade(0xe8c890, clamp(1.3 / (1 + z * 0.3), 0.2, 1)))
		}}
	}
}

NAMES := [game.Dir]string{.East = "EAST", .South = "SOUTH", .West = "WEST", .North = "NORTH"}

// The maze from above, with the first n cuts made.
plan :: proc(x0, y0, w0, h0, n: int, you: bool) {
	g := &app.g
	c := min(w0 / g.w, h0 / g.h)
	x1, y1 := x0 + (w0 - c * g.w) / 2, y0 + (h0 - c * g.h) / 2
	WALL :: 0xb088d0
	gfx.rect(x1, y1, c * g.w + 2, c * g.h + 2, WALL)
	for y in 0 ..< g.h {for x in 0 ..< g.w {
		gfx.rect(x1 + x * c + 2, y1 + y * c + 2, c - 2, c - 2, you && .Prints in app.aids && g.been[y][x] ? 0x483858 : 0x241c30)
	}}
	for q in g.cuts[:n] {
		x, y := x1 + int(q.x) * c, y1 + int(q.y) * c
		// the wall that was between the two cells
		switch q.d {
		case .East: gfx.rect(x + c, y + 2, 2, c - 2, 0x241c30)
		case .West: gfx.rect(x, y + 2, 2, c - 2, 0x241c30)
		case .South: gfx.rect(x + 2, y + c, c - 2, 2, 0x241c30)
		case .North: gfx.rect(x + 2, y, c - 2, 2, 0x241c30)
		}
	}
	if n < g.ncuts {return}
	gfx.rect(x1 + g.w * c, y1 + g.exit * c + 2, 2, c - 2, 0x241c30)
	ex, ey := x1 + (g.w - 1) * c + c / 2, y1 + g.exit * c + c / 2 + 1
	gfx.rect(ex - 3, ey - 3, 8, 8, GREEN)
	px, py := g.out ? x1 + g.w * c + 6 : x1 + g.x * c + c / 2 + 1, y1 + g.y * c + c / 2 + 1
	if int(app.t * 4) % 4 != 0 {
		gfx.rect(px - 4, py - 4, 8, 8, GOLD)
		if you {gfx.rect(px - 2 + game.DX[g.dir] * 6, py - 2 + game.DY[g.dir] * 6, 4, 4, TEXT)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	switch app.screen {
	case .Title: draw_title()
	case .Making:
		plan(8, 24, W - 18, 340, int(app.made), false)
		if int(app.made) < g.ncuts {
			gfx.text_c(W / 2, 384, "THE MAZE IS BEING MADE. WATCH IT WELL.", TEXT)
		} else {
			gfx.text_c(W / 2, 384, fmt.tprintf("YOU ARE GOLD, THE EXIT IS GREEN. %d", int(math.ceil(app.wait))), TEXT)
		}
		gfx.button(W / 2 - 104, 412, "GO IN (ENTER)", ID_NEXT, INK, GOLD, 2)
	case .Map:
		plan(8, 24, W - 18, 340, g.ncuts, true)
		gfx.text_c(W / 2, 384, fmt.tprintf("YOU ARE FACING %s. THIS LOOK COST %d POINTS.", NAMES[g.dir], game.LOOK), TEXT)
		gfx.button(W / 2 - 112, 412, "GO ON (ENTER)", ID_NEXT, INK, GOLD, 2)
	case .Walk: draw_walk()
	case .Out:
		plan(8, 70, W - 18, 250, g.ncuts, true)
		gfx.text_c(W / 2, 20, "YOU ARE OUT!", GOLD, 3)
		gfx.text_c(W / 2, 336, fmt.tprintf("YOUR SCORE IS %d", game.score(g)), TEXT, 2)
		gfx.text_c(W / 2, 362, fmt.tprintf("%d STEPS, AND THE SHORTEST WAY HAS %d.%s", g.steps, g.shortest, g.looks == 0 ? "" : fmt.tprintf(" %d LOOK%s AT THE MAP.", g.looks, g.looks == 1 ? "" : "S")), TEXT)
		if app.record {gfx.text_c(W / 2, 382, fmt.tprintf("THE BEST ON LEVEL %d HERE!", g.level), GREEN)}
		gfx.button(W / 2 - 176, 412, "ANOTHER MAZE (ENTER)", ID_NEXT, INK, GOLD, 2)
	}
	if app.screen != .Title {gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)}
}

draw_walk :: proc() {
	g := &app.g
	inside()
	gfx.zone(0, 0, W, VIEW, ID_VIEW)
	gfx.rect(0, VIEW, W, H - VIEW, BG)
	gfx.rect(0, VIEW, W, 2, 0xb088d0)
	gfx.text(12, VIEW + 12, fmt.tprintf("LEVEL %d", g.level), GOLD)
	gfx.text_c(W / 2, VIEW + 12, fmt.tprintf("%d STEP%s", g.steps, g.steps == 1 ? "" : "S"), TEXT)
	if .Compass in app.aids {
		s := fmt.tprintf("FACING %s", NAMES[g.dir])
		gfx.text(W - 12 - gfx.text_width(s), VIEW + 12, s, GREEN)
	}
	y := VIEW + 34
	pad :: proc(x, y, w: int, s: string, id: int) {
		gfx.rect(x, y, w, 46, BTN)
		gfx.frame(x, y, w, 46, TEXT)
		gfx.text_c(x + w / 2, y + 19, s, TEXT)
		gfx.zone(x, y, w, 46, id)
	}
	pad(12, y, 84, "LEFT", ID_LEFT)
	pad(104, y, 120, "FORWARD", ID_GO)
	pad(232, y, 84, "RIGHT", ID_RIGHT)
	pad(324, y, 84, "ABOUT", ID_BACK)
	pad(416, y, 84, "MAP -10", ID_MAP)
	gfx.text(12, y + 62, "ARROWS WALK AND TURN, DOWN TURNS ABOUT. H IS THE MAP.", DIM)
	gfx.text(12, y + 78, "OR TOUCH THE VIEW: SIDES TURN, MIDDLE WALKS.", DIM)
}

draw_title :: proc() {
	// a passage in lines, as the listing drew it
	for i in 0 ..< 9 {
		k := math.pow(0.72, f32(i) - math.mod(app.t * 0.7, 1))
		w, h := int(300 * k), int(80 * k)
		if w > W {continue}
		gfx.frame(W / 2 - w / 2, 62 - h / 2, w, h, shade(0xb088d0, clamp(1.1 * k, 0.12, 1)))
	}
	gfx.text_c(W / 2 + 2, 48, "ESCAPE", INK, 4)
	gfx.text_c(W / 2, 46, "ESCAPE", GOLD, 4)
	L := [5]string {
		"YOU SEE THE MAZE BEING MADE, AND WHERE THE EXIT IS.",
		"THEN YOU ARE INSIDE IT, FACING EAST.",
		"THE EXIT IS SOMEWHERE ON THE EAST SIDE.",
		"EVERY STEP TOO MANY COSTS A POINT OUT OF A HUNDRED,",
		"AND EVERY LOOK AT THE MAP COSTS TEN.",
	}
	for l, i in L {gfx.text_c(W / 2, 128 + i * 14, l, TEXT)}
	gfx.text(28, 218, "LEVEL", DIM)
	x := 82
	for l in 1 ..= game.LEVELS {
		on := app.level == l
		x += gfx.button(x, 214, fmt.tprintf("%d", l), ID_LEVEL + l - 1, on ? INK : TEXT, on ? GOLD : BTN) + 22
	}
	gfx.text(82, 236, fmt.tprintf("%d BY %d", 5 + 2 * app.level, 3 + app.level), TEXT)
	if b := app.best[app.level]; b > 0 {gfx.text(200, 236, fmt.tprintf("BEST SCORE %d", b), GREEN)}
	for s, i in AIDS {
		on := i in app.aids
		gfx.button(82, 264 + int(i) * 24, on ? "ON" : "OFF", ID_AID + int(i), on ? INK : TEXT, on ? GOLD : BTN)
		gfx.text(130, 268 + int(i) * 24, s, on ? TEXT : DIM)
		gfx.zone(82, 262 + int(i) * 24, 300, 20, ID_AID + int(i))
	}
	gfx.button(W / 2 - 104, 352, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"ESCAPE\" BY JOEL MICK AND \"INTERNA-MAZE\"", DIM)
	gfx.text_c(W / 2, 446, "BY DENNIS WARD (SOFTSIDE, OCTOBER 1980).", DIM)
}
