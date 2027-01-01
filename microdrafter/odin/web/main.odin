#+build js
package main

// Microdrafter's page: the sheet, the tools laid over it, and everything by drag, key or button. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
DESK :: 0x20242c
TEXT :: 0xe8ecf0
DIM :: 0x8c94a4
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x38404e
INK :: 0x101014
SX :: 4
SY :: 28
SCALE :: 2
SHEETS :: 4

// The page's own picture saver has the same colours (../../web/index.html).
PALETTE := [game.COLORS]u32{0x000000, 0x40c840, 0xb060e8, 0xffffff, 0xf08028, 0x4088f0, 0xe84048, 0xf4dc50}
NAMES := [game.COLORS]string{"BLACK", "GREEN", "VIOLET", "WHITE", "ORANGE", "BLUE", "RED", "YELLOW"}

Mode :: enum {Compass, Straightedge, Freehand, Fill}
MODES := [Mode]string{.Compass = "COMPASS", .Straightedge = "STRAIGHTEDGE", .Freehand = "FREEHAND", .Fill = "FILL"}

Hold :: enum {None, Center, Pencil, End, Free}

App :: struct {
	help:   bool,
	mode:   Mode,
	color:  u8,
	draw:   bool,
	snap:   bool,
	sheet:  int,
	center: game.Spot,
	r, a:   f32,
	end:    [2]game.Spot,
	mobile: int,
	pen:    game.Spot,
	hold:   Hold,
	off:    game.Spot, // from the finger to what it holds
	keyed:  bool, // the last mark was by arrow key, so one undo takes the run back
	dirty:  bool,
	say:    string,
	shown:  f32,
	t:      f32,
}
app: App
board: game.Board
text: [game.MOST]u8

ID_MODE :: 1
ID_HELP :: 8
ID_DRAW :: 9
ID_DO :: 10
ID_SNAP :: 11
ID_UNDO :: 12
ID_ERASE :: 13
ID_COLOR :: 20
ID_SHEET :: 30
ID_PAPER :: 40
ID_CLOSE :: 41

stored :: proc(key: string, other: int) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return other
}

main :: proc() {
	app.help = true
	app.draw = true
	app.color = 3
	app.center, app.r, app.a = {126, 92}, 40, 30
	app.end = {{86, 60}, {166, 120}}
	app.mobile = 1
	app.pen = {126, 92}
	load(clamp(stored("sheet", 0), 0, SHEETS - 1))
}

note :: proc(s: string) {app.say = s; app.shown = 2}

save :: proc() {
	n := game.pack(&board.sheet, text[:])
	gfx.store_set(fmt.tprintf("page%d", app.sheet), string(text[:n]))
	app.dirty = false
}

load :: proc(k: int) {
	if app.dirty {save()}
	board.sheet = {}
	board.kept, board.top = 0, 0
	app.sheet, app.keyed = k, false
	if v, ok := gfx.store_get(fmt.tprintf("page%d", k), text[:]); ok {
		if !game.unpack(&board.sheet, v) {board.sheet = {}}
	}
	gfx.store_set("sheet", fmt.tprintf("%d", k))
}

// Before a mark: something to go back to. A run of arrow keys counts as one.
mark :: proc(by_key := false) {
	if !(by_key && app.keyed) {game.keep(&board)}
	app.keyed = by_key
	app.dirty = true
}

inside :: proc(p: game.Spot) -> game.Spot {return {clamp(p.x, 0, game.WIDE - 1), clamp(p.y, 0, game.HIGH - 1)}}

// The compass to a new setting, drawing on the way if it is to draw.
set_compass :: proc(r, a: f32, by_key: bool) {
	rr, aa := max(r, 0), math.mod(a + 720, 360)
	if app.snap {rr, aa = game.snapped(rr, aa)}
	if rr == app.r && aa == app.a {return}
	if app.draw {
		if by_key {mark(true)}
		game.sweep(&board, app.center, app.r, app.a, rr, aa, app.color)
		app.dirty = true
	}
	app.r, app.a = rr, aa
}

set_end :: proc(p: game.Spot) {
	q := inside(p)
	if app.snap {
		fixed := app.end[1 - app.mobile]
		l, a := game.measure(fixed, q)
		l, a = game.snapped(l, a)
		q = game.swung(fixed, l, a)
	}
	app.end[app.mobile] = q
}

set_pen :: proc(p: game.Spot, by_key: bool) {
	q := inside(p)
	if q == app.pen {return}
	if app.draw {
		if by_key {mark(true)}
		game.line(&board, app.pen, q, app.color)
		app.dirty = true
	}
	app.pen = q
}

// The mode's own mark: a whole circle, the line, or a pour where the pen is.
act :: proc() {
	switch app.mode {
	case .Compass:
		mark()
		game.circle(&board, app.center, app.r, app.color)
		gfx.tone(520, 60, .Triangle, 0.07); gfx.tone(780, 80, .Triangle, 0.07, 60)
	case .Straightedge:
		mark()
		game.line(&board, app.end[0], app.end[1], app.color)
		gfx.tone(520, 70, .Triangle, 0.07)
	case .Freehand:
		mark()
		game.dot(&board, game.near(app.pen.x), game.near(app.pen.y), app.color)
	case .Fill: pour(app.pen)
	}
	app.dirty = true
}

pour :: proc(p: game.Spot) {
	x, y := game.near(p.x), game.near(p.y)
	app.pen = {f32(x), f32(y)}
	if game.at(&board, x, y) == app.color {note("THAT IS ALREADY THIS COLOR."); return}
	mark()
	game.fill(&board, x, y, app.color)
	gfx.noise(160, 0.05)
}

swap :: proc() {
	// the listing's P: this end stays here, and the other comes to it
	app.mobile = 1 - app.mobile
	app.end[app.mobile] = app.end[1 - app.mobile]
}

set_mode :: proc(m: Mode) {app.mode = m; app.hold = .None; app.keyed = false; gfx.tone(330 + f32(m) * 60, 40, .Triangle, 0.06)}

toggle_draw :: proc() {
	if app.mode == .Straightedge {act()} else if app.mode != .Fill {app.draw = !app.draw; app.keyed = false}
}

toggle_snap :: proc() {
	app.snap = !app.snap
	if app.snap {
		r, a := game.snapped(app.r, app.a)
		app.r, app.a = r, a
		set_end(app.end[app.mobile])
	}
}

back :: proc() {
	app.keyed = false
	if game.undo(&board) {app.dirty = true; gfx.tone(300, 40, .Triangle, 0.06)} else {note("NOTHING LEFT TO UNDO.")}
}

erase :: proc() {mark(); board.sheet = {}; gfx.noise(200, 0.05); note("ERASED. UNDO BRINGS IT BACK.")}

nudge :: proc(dx, dy: f32) {
	s: f32 = app.snap ? game.SNAP_LENGTH : 1
	switch app.mode {
	case .Compass: set_compass(app.r + dy * s, app.a - dx * (app.snap ? game.SNAP_ANGLE : 2), true)
	case .Straightedge:
		p := app.end[app.mobile]
		q := inside({p.x + dx, p.y + dy})
		app.end[app.mobile] = q
	case .Freehand: set_pen({app.pen.x + dx, app.pen.y + dy}, true)
	case .Fill: app.pen = inside({app.pen.x + dx, app.pen.y + dy})
	}
}

shift :: proc(dx, dy: f32) {app.center = inside({app.center.x + dx * 4, app.center.y + dy * 4})}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	app.shown = max(app.shown - f32(dt), 0)
	if app.dirty && app.hold == .None {save()}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down == 0 {return}
	c := int(code)
	if app.help {
		if down == 1 && (c == gfx.KEY_ENTER || c == gfx.KEY_SPACE || c == gfx.KEY_ESCAPE || c == 'H') {app.help = false}
		return
	}
	switch c {
	case gfx.KEY_LEFT: nudge(-1, 0); return
	case gfx.KEY_RIGHT: nudge(1, 0); return
	case gfx.KEY_UP: nudge(0, 1); return
	case gfx.KEY_DOWN: nudge(0, -1); return
	case 'I': shift(0, 1); return
	case 'J': shift(-1, 0); return
	case 'K': shift(1, 0); return
	case 'M': shift(0, -1); return
	}
	if down != 1 {return}
	switch c {
	case gfx.KEY_ESCAPE, gfx.KEY_TAB: set_mode(Mode((int(app.mode) + 1) % len(Mode)))
	case 'D': toggle_draw()
	case 'O', gfx.KEY_ENTER, gfx.KEY_SPACE: act()
	case 'P': if app.mode == .Straightedge {swap()}
	case 'C': app.color = (app.color + 1) % game.COLORS
	case 'S': toggle_snap()
	case 'U', 'Z', gfx.KEY_BACKSPACE: back()
	case 'E': erase()
	case 'H': app.help = true
	case '1' ..= '8': app.color = u8(c - '1')
	}
}

spot :: proc(x, y: f32) -> game.Spot {
	return {(x - SX) / SCALE - 0.5, game.HIGH - 0.5 - (y - SY) / SCALE}
}

gap :: proc(p, q: game.Spot) -> f32 {l, _ := game.measure(p, q); return l}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	p := spot(x, y)
	if kind == 2 {app.hold = .None; return}
	if kind == 1 {
		q := game.Spot{p.x + app.off.x, p.y + app.off.y}
		switch app.hold {
		case .None:
		case .Center:
			app.center = inside(q)
			if app.snap {app.center = {math.floor(app.center.x / 5 + 0.5) * 5, math.floor(app.center.y / 5 + 0.5) * 5}}
		case .Pencil:
			r, a := game.measure(app.center, q)
			set_compass(r, r < 0.5 ? app.a : a, false)
		case .End: set_end(q)
		case .Free: set_pen(q, false)
		}
		return
	}
	id := gfx.hit(x, y)
	if app.help {app.help = false; return}
	switch id {
	case ID_MODE ..< ID_MODE + 4: set_mode(Mode(id - ID_MODE))
	case ID_HELP: app.help = true
	case ID_DRAW: if app.mode == .Straightedge {swap()} else {toggle_draw()}
	case ID_DO: act()
	case ID_SNAP: toggle_snap()
	case ID_UNDO: back()
	case ID_ERASE: erase()
	case ID_COLOR ..< ID_COLOR + game.COLORS: app.color = u8(id - ID_COLOR)
	case ID_SHEET ..< ID_SHEET + SHEETS: load(id - ID_SHEET)
	case ID_PAPER:
		app.off = {}
		switch app.mode {
		case .Compass:
			pencil := game.swung(app.center, app.r, app.a)
			c, q := gap(p, app.center), gap(p, pencil)
			if c < 10 && c < q {
				app.hold = .Center
				app.off = {app.center.x - p.x, app.center.y - p.y}
			} else if q < 14 {
				// take hold of the pencil where it is
				app.hold = .Pencil
				app.off = {pencil.x - p.x, pencil.y - p.y}
				if app.draw {mark()}
			} else {
				// or call it over, without a mark
				r, a := game.measure(app.center, p)
				if app.snap {r, a = game.snapped(r, a)}
				app.r, app.a = r, a
				app.hold = .Pencil
				if app.draw {mark()}
			}
		case .Straightedge:
			a, b := gap(p, app.end[0]), gap(p, app.end[1])
			if min(a, b) < 14 {
				app.mobile = a < b ? 0 : a > b ? 1 : app.mobile
				e := app.end[app.mobile]
				app.off = {e.x - p.x, e.y - p.y}
			} else {set_end(p)}
			app.hold = .End
		case .Freehand:
			app.pen = inside(p)
			if app.draw {mark(); game.dot(&board, game.near(app.pen.x), game.near(app.pen.y), app.color)}
			app.hold = .Free
		case .Fill: pour(p)
		}
	}
}

// ---- drawing ----

px :: proc(x: f32) -> int {return SX + int((x + 0.5) * SCALE)}
py :: proc(y: f32) -> int {return SY + int((game.HIGH - 0.5 - y) * SCALE)}

speck :: proc(x, y, r: int, c: u32) {
	// never outside the sheet
	a, b := max(x - r, SX), max(y - r, SY)
	c1, d := min(x + r + 1, SX + game.WIDE * SCALE), min(y + r + 1, SY + game.HIGH * SCALE)
	if c1 > a && d > b {gfx.rect(a, b, c1 - a, d - b, c)}
}

dotted :: proc(p, q: game.Spot, c: u32) {
	l, a := game.measure(p, q)
	for d := f32(4); d < l; d += 4 {s := game.swung(p, d, a); speck(px(s.x), py(s.y), 0, c)}
}

handle :: proc(p: game.Spot, c: u32, big: bool) {
	x, y := px(p.x), py(p.y)
	r := big ? 6 : 4
	speck(x, y, r, INK)
	speck(x, y, r - 1, c)
	speck(x, y, r - 3, INK)
}

key :: proc(x, y, w, h: int, s: string, on: bool, id: int) {
	gfx.rect(x, y, w, h, on ? GOLD : BTN)
	gfx.text_c(x + w / 2, y + h / 2 - 4, s, on ? INK : TEXT)
	gfx.zone(x, y, w, h, id)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(DESK)
	widths := [Mode]int{.Compass = 92, .Straightedge = 124, .Freehand = 96, .Fill = 76}
	x := 4
	for m in Mode {
		key(x, 2, widths[m], 22, MODES[m], app.mode == m, ID_MODE + int(m))
		x += widths[m] + 4
	}
	key(W - 100, 2, 96, 22, "HELP (H)", false, ID_HELP)
	gfx.rect(SX - 1, SY - 1, game.WIDE * SCALE + 2, game.HIGH * SCALE + 2, 0x606878)
	gfx.rect(SX, SY, game.WIDE * SCALE, game.HIGH * SCALE, PALETTE[0])
	for &row, j in board.sheet {
		i := 0
		for i < game.WIDE {
			c := row[i]
			n := 1
			for i + n < game.WIDE && row[i + n] == c {n += 1}
			if c != 0 {gfx.rect(SX + i * SCALE, SY + j * SCALE, n * SCALE, SCALE, PALETTE[c])}
			i += n
		}
	}
	gfx.zone(SX, SY, game.WIDE * SCALE, game.HIGH * SCALE, ID_PAPER)
	GUIDE :: 0x8890a0
	tint := app.color == 0 ? u32(0x9098a8) : PALETTE[app.color]
	say: string
	switch app.mode {
	case .Compass:
		p := game.swung(app.center, app.r, app.a)
		n := max(int(app.r * 0.8), 12)
		for i in 0 ..< n {s := game.swung(app.center, app.r, 360 * f32(i) / f32(n)); speck(px(s.x), py(s.y), 0, GUIDE)}
		dotted(app.center, p, GUIDE)
		cx, cy := px(app.center.x), py(app.center.y)
		for k in -7 ..= 7 {speck(cx + k, cy, 0, WHITE); speck(cx, cy + k, 0, WHITE)}
		handle(p, tint, app.draw)
		say = fmt.tprintf("CENTER %d,%d  RADIUS %.1f  ANGLE %.1f", game.near(app.center.x), game.near(app.center.y), app.r, app.a)
	case .Straightedge:
		a, b := app.end[1 - app.mobile], app.end[app.mobile]
		dotted(a, b, GUIDE)
		handle(a, 0xb0b8c8, false)
		handle(b, tint, true)
		l, d := game.measure(a, b)
		say = fmt.tprintf("TO %d,%d  LENGTH %.1f  ANGLE %.1f", game.near(b.x), game.near(b.y), l, d)
	case .Freehand, .Fill:
		cx, cy := px(app.pen.x), py(app.pen.y)
		for k in 3 ..= 7 {speck(cx + k, cy, 0, tint); speck(cx - k, cy, 0, tint); speck(cx, cy + k, 0, tint); speck(cx, cy - k, 0, tint)}
		say = app.mode == .Fill ? "TAP TO POUR THE COLOR IN" : fmt.tprintf("AT %d,%d", game.near(app.pen.x), game.near(app.pen.y))
	}
	gfx.text(6, 402, app.shown > 0 ? app.say : say, app.shown > 0 ? GOLD : TEXT)
	for c, i in PALETTE {
		gfx.rect(4 + i * 40, 414, 36, 28, int(app.color) == i ? GOLD : BTN)
		gfx.rect(7 + i * 40, 417, 30, 22, c)
		gfx.zone(4 + i * 40, 414, 40, 30, ID_COLOR + i)
	}
	gfx.text(332, 402, "SHEETS", DIM)
	for i in 0 ..< SHEETS {key(332 + i * 44, 414, 40, 28, fmt.tprintf("%d", i + 1), app.sheet == i, ID_SHEET + i)}
	switch app.mode {
	case .Compass, .Freehand: key(4, 448, 120, 28, app.draw ? "PEN DOWN (D)" : "PEN UP (D)", app.draw, ID_DRAW)
	case .Straightedge: key(4, 448, 120, 28, "OTHER END (P)", false, ID_DRAW)
	case .Fill: gfx.rect(4, 448, 120, 28, 0x282c34)
	}
	acts := [Mode]string{.Compass = "CIRCLE (O)", .Straightedge = "LINE (D)", .Freehand = "DOT (O)", .Fill = "POUR (O)"}
	key(128, 448, 112, 28, acts[app.mode], false, ID_DO)
	key(244, 448, 80, 28, "SNAP (S)", app.snap, ID_SNAP)
	key(328, 448, 84, 28, "UNDO (U)", false, ID_UNDO)
	key(416, 448, 92, 28, "ERASE (E)", false, ID_ERASE)
	if app.help {help()}
}

help :: proc() {
	gfx.rect(16, 36, 480, 432, INK)
	gfx.frame(16, 36, 480, 432, GOLD)
	gfx.text_c(W / 2, 46, "MICRODRAFTER", GOLD, 3)
	lines := [?]string {
		"COMPASS: DRAG THE CROSS TO MOVE THE CENTER, AND THE",
		"PENCIL TO SWING IT. PENCIL DOWN, IT DRAWS AN ARC, OR",
		"A SPIRAL IF YOU PULL OUT AS YOU GO. O DRAWS THE WHOLE",
		"CIRCLE. ARROWS SET ANGLE AND RADIUS, I J K M THE CENTER.",
		"",
		"STRAIGHTEDGE: DRAG EITHER END, THEN D DRAWS THE LINE.",
		"P LEAVES THIS END HERE AND BRINGS THE OTHER TO IT, FOR",
		"A LINE THAT GOES ON. IT MEASURES, TOO: READ THE LENGTH",
		"AND THE ANGLE WITHOUT DRAWING ANYTHING.",
		"",
		"FREEHAND: DRAG. FILL: TAP, AND THE COLOR POURS OUT TO",
		"THE NEAREST EDGE, SO CLOSE YOUR SHAPES.",
		"",
		"SNAP KEEPS TO 15 DEGREES AND 5 DOTS. C OR 1 TO 8 PICK A",
		"COLOR, AND BLACK IS THE ERASER. ESC CHANGES THE TOOL.",
		"",
		"FOUR SHEETS, KEPT IN THIS BROWSER. THE LINK BELOW THE",
		"DESK SAVES THIS ONE AS A PICTURE.",
	}
	for l, i in lines {gfx.text(28, 82 + i * 17, l, TEXT)}
	gfx.rect(W / 2 - 110, 400, 220, 32, GOLD)
	gfx.text_c(W / 2, 412, "TO THE DESK (ENTER)", INK)
	gfx.text_c(W / 2, 446, "AFTER JON VOSKUIL (SOFTSIDE, JULY 1981).", DIM)
}
