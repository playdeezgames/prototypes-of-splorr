#+build js
package main

// Reflection's page: the box with its 32 ports round it. Tap a port to send a ray, a square to mark
// it; or walk the cursor with the arrows and press ENTER. The lessons are the listing's cases, in
// new words, traced by the same rules as the game. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
X0 :: 6
Y0 :: 6
C :: 36 // a square

BG :: 0x060a08
PANEL :: 0x0e1612
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
BTN :: 0x182420
INK :: 0x060a08

PAIR_COL := [6]u32{BLUE, GREEN, 0xe89ac8, 0xc8a0f0, 0x70d8c8, 0xf0b070}

State :: enum {
	Title,
	Hiding,
	Play,
	Over,
	Lesson,
}

App :: struct {
	state:  State,
	box:    game.Box,
	n:      int,
	friend: bool,
	cx, cy: int, // the cursor, 0 to 9
	keys:   bool, // the cursor shows once the keys are used
	path:   game.Path, // a ray being shown (lessons, and once it is over)
	shown:  f32,
	lesson: int,
	note:   string,
	best:   [game.MAX_BALLS + 1]int,
	record: bool,
	t:      f32,
}

app: App

ID_BALLS :: 1 // + 3 to 5
ID_PLAY :: 10
ID_MENU :: 11
ID_DONE :: 12
ID_LESSON :: 13
ID_WHO :: 14
ID_BOX :: 100 // the squares and doors, as one zone: a hundred would be more than gfx keeps

Lesson :: struct {
	balls: []game.Point,
	port:  int,
	a, b:  string,
}
LESSONS := [?]Lesson {
	{{}, 4, "WITH NOTHING IN THE WAY, A RAY GOES STRAIGHT THROUGH. BOTH", "ITS ENDS GET THE SAME LETTER."},
	{{{5, 4}}, 4, "A BALL DEAD AHEAD SWALLOWS THE RAY. THAT IS A HIT, SHOWN BY", "AN H WHERE IT WENT IN."},
	{{{6, 5}}, 4, "A BALL ONE ROW TO THE SIDE BENDS THE RAY AWAY, A SQUARE", "BEFORE THE RAY REACHES IT."},
	{{{5, 4}, {5, 5}}, 4, "BUT IF THERE IS ALSO A BALL DEAD AHEAD, IT IS A HIT.", ""},
	{{{6, 3}, {6, 5}}, 4, "A BALL ON EACH SIDE SENDS THE RAY BACK THE WAY IT CAME: A", "REFLECTION, SHOWN BY AN R."},
	{{{1, 5}}, 4, "A BALL ON THE EDGE BESIDE THE DOOR ALSO REFLECTS IT: THE RAY", "CANNOT GET IN."},
	{{{6, 5}, {4, 2}}, 4, "A RAY CAN BEND MORE THAN ONCE. IT WOULD RUN THE SAME WAY", "FROM EITHER END."},
	{{{6, 5}, {4, 2}, {7, 2}, {7, 4}}, 4, "SO A TURNED RAY CAN STILL BE HIT, OR SENT ALL THE WAY BACK", "ROUND. NOW FIND SOME FOR YOURSELF!"},
}

main :: proc() {
	app.n = 4
	app.cx, app.cy = 0, 4
	buf: [16]u8
	for i in game.MIN_BALLS ..= game.MAX_BALLS {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[i] = n}
		}
	}
}

chord :: proc(up: bool) {
	f := up ? [3]f32{523, 659, 784} : [3]f32{330, 262, 196}
	for v, i in f {gfx.tone(v, 140, .Square, 0.04, f32(i) * 130)}
}

play :: proc() {
	game.start(&app.box, app.n, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.path = {}
	app.record = false
	app.note = "SEND IN A RAY: TAP A NUMBER"
	app.cx, app.cy = 0, 4
	if app.friend {
		app.box.balls = {}
		app.state = .Hiding
	} else {
		app.state = .Play
	}
	gfx.tone(440, 80, .Square, 0.04)
}

show :: proc(port: int) {
	_, app.path = game.trace(&app.box.balls, port)
	app.shown = 0
}

lesson :: proc(k: int) {
	if k >= len(LESSONS) {app.state = .Title; return}
	app.state = .Lesson
	app.lesson = max(0, k)
	l := LESSONS[app.lesson]
	app.box = {n = len(l.balls)}
	for p in l.balls {app.box.balls[p.x][p.y] = true}
	game.send(&app.box, l.port)
	show(l.port)
	gfx.tone(520, 40, .Square, 0.03)
}

touch :: proc(x, y: int) {
	b := &app.box
	inside := x >= 1 && x <= 8 && y >= 1 && y <= 8
	port := game.port_of(x, y)
	#partial switch app.state {
	case .Hiding:
		if !inside {return}
		if b.balls[x][y] || game.count(&b.balls) < b.n {
			b.balls[x][y] = !b.balls[x][y]
			gfx.tone(b.balls[x][y] ? 600 : 400, 40, .Square, 0.03)
		}
	case .Play:
		if inside {
			if game.mark(b, x, y) {
				gfx.tone(b.marks[x][y] ? 600 : 400, 40, .Square, 0.03)
				app.note = game.count(&b.marks) == b.n ? "ALL MARKED. DONE, OR MORE RAYS?" : ""
			} else {
				app.note = "NO MARKS LEFT: TAKE ONE BACK"
				gfx.tone(160, 90, .Square, 0.04)
			}
			return
		}
		if port == 0 {return}
		if game.used(b, port) {app.note = "THAT DOOR IS USED ALREADY"; gfx.tone(160, 90, .Square, 0.04); return}
		r := game.send(b, port)
		switch r.outcome {
		case .Hit:
			app.note = "A HIT!  1 POINT"
			gfx.tone(500, 60, .Square, 0.04); gfx.tone(150, 160, .Square, 0.05, 70)
		case .Reflected:
			app.note = "REFLECTED!  1 POINT"
			gfx.tone(500, 60, .Square, 0.04); gfx.tone(500, 100, .Square, 0.04, 110)
		case .Out:
			app.note = "IT CAME OUT.  2 POINTS"
			gfx.tone(500, 60, .Square, 0.04); gfx.tone(750, 140, .Square, 0.04, 70)
		case .None:
		}
	case .Over:
		if port != 0 {show(port)}
	}
}

done :: proc() {
	b := &app.box
	#partial switch app.state {
	case .Hiding:
		if game.count(&b.balls) == b.n {
			app.state = .Play
			app.note = "HAND IT OVER! TAP A NUMBER"
		}
	case .Play:
		if !game.finish(b) {
			app.note = "MARK EVERY BALL FIRST"
			gfx.tone(160, 90, .Square, 0.04)
			return
		}
		app.state = .Over
		app.path = {}
		if !app.friend && (app.best[b.n] == 0 || b.score < app.best[b.n]) {
			app.record = true
			app.best[b.n] = b.score
			gfx.store_set(fmt.tprintf("best%d", b.n), fmt.tprintf("%d", b.score))
		}
		chord(b.missed == 0)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.shown += d * 12
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	enter := c == gfx.KEY_ENTER || c == gfx.KEY_SPACE
	if enter && down != 1 {return}
	switch app.state {
	case .Title:
		switch {
		case c >= '3' && c <= '5':
			app.n = c - '0'
		case c == 'H':
			app.friend = !app.friend
		case c == 'L':
			lesson(0)
		case enter:
			play()
		}
	case .Lesson:
		if enter || c == gfx.KEY_RIGHT {lesson(app.lesson + 1)} else if c == gfx.KEY_LEFT {lesson(app.lesson - 1)}
	case .Hiding, .Play, .Over:
		x, y := app.cx, app.cy
		switch c {
		case gfx.KEY_LEFT:
			x -= 1
		case gfx.KEY_RIGHT:
			x += 1
		case gfx.KEY_UP:
			y -= 1
		case gfx.KEY_DOWN:
			y += 1
		case 'D':
			done()
			return
		case 'N':
			if app.state == .Over {play()}
			return
		case:
			if enter {
				if app.state == .Over && !app.keys {play()} else {touch(app.cx, app.cy)}
			}
			return
		}
		app.keys = true
		x = clamp(x, 0, 9)
		y = clamp(y, 0, 9)
		if (x == 0 || x == 9) && (y == 0 || y == 9) { // round the corner
			if x != app.cx {y = y == 0 ? 1 : 8} else {x = x == 0 ? 1 : 8}
		}
		app.cx, app.cy = x, y
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_BOX:
		cx, cy := (int(x) - X0) / C, (int(y) - Y0) / C
		if (cx == 0 || cx == 9) && (cy == 0 || cy == 9) {return} // the corners are nothing
		app.keys = false
		app.cx, app.cy = cx, cy
		touch(app.cx, app.cy)
	case id >= ID_BALLS + 3 && id <= ID_BALLS + 5:
		app.n = id - ID_BALLS
	case id == ID_WHO:
		app.friend = !app.friend
	case id == ID_PLAY:
		play()
	case id == ID_LESSON:
		lesson(app.state == .Lesson ? app.lesson + 1 : 0)
	case id == ID_DONE:
		done()
	case id == ID_MENU:
		app.state = .Title
	}
}

// ---- drawing ----

ball :: proc(x, y: int, col: u32) {
	px, py := X0 + x * C + 8, Y0 + y * C + 8
	gfx.rect(px + 4, py, 12, 20, col)
	gfx.rect(px, py + 4, 20, 12, col)
	gfx.rect(px + 2, py + 2, 16, 16, col)
}

draw_box :: proc(open: bool) {
	b := &app.box
	for y in 0 ..= 9 {
		for x in 0 ..= 9 {
			px, py := X0 + x * C, Y0 + y * C
			inside := x >= 1 && x <= 8 && y >= 1 && y <= 8
			port := game.port_of(x, y)
			if inside {
				gfx.rect(px + 1, py + 1, C - 2, C - 2, open ? 0x14201a : 0x1c2c26)
				if !open {gfx.rect(px + C / 2 - 1, py + C / 2 - 1, 3, 3, 0x3c5248)}
			} else if port != 0 {
				r := b.rays[port]
				s := fmt.tprintf("%d", port)
				col: u32 = DIM
				size := 1
				switch r.outcome {
				case .Hit:
					s, col, size = "H", RED, 2
				case .Reflected:
					s, col, size = "R", GOLD, 2
				case .Out:
					l := [1]u8{u8('A' + (b.pair[port] - 1) % 26)}
					s = fmt.tprintf("%s", string(l[:]))
					col, size = PAIR_COL[(b.pair[port] - 1) % 6], 2
				case .None:
					gfx.frame(px + 4, py + 4, C - 8, C - 8, 0x24322a)
				}
				gfx.text_c(px + C / 2, py + C / 2 - 4 * size, s, col, size)
			} else {continue}
			if inside && b.marks[x][y] {
				right := b.balls[x][y]
				if open && app.state == .Over {
					gfx.frame(px + 3, py + 3, C - 6, C - 6, right ? GREEN : RED)
				} else {ball(x, y, GOLD)}
			}
			if inside && open && b.balls[x][y] {ball(x, y, b.marks[x][y] || app.state != .Over ? GREEN : BLUE)}
			if app.keys && x == app.cx && y == app.cy && app.state != .Lesson {gfx.frame(px, py, C, C, TEXT); gfx.frame(px + 1, py + 1, C - 2, C - 2, TEXT)}
		}
	}	gfx.zone(X0, Y0, 10 * C, 10 * C, ID_BOX)

	// the ray, as far as it has got
	for i in 1 ..< app.path.n {
		if f32(i) > app.shown {break}
		p, q := app.path.p[i - 1], app.path.p[i]
		mid :: proc(v, o: int) -> int {return o + v * C + C / 2}
		x0, x1 := min(mid(p.x, X0), mid(q.x, X0)), max(mid(p.x, X0), mid(q.x, X0))
		y0, y1 := min(mid(p.y, Y0), mid(q.y, Y0)), max(mid(p.y, Y0), mid(q.y, Y0))
		gfx.rect(x0 - 1, y0 - 1, x1 - x0 + 3, y1 - y0 + 3, 0xfff4b0)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	b := &app.box
	draw_box(app.state != .Play)
	gfx.rect(0, 372, W, H - 372, PANEL)
	SX :: 376
	if app.state == .Lesson {
		l := LESSONS[app.lesson]
		gfx.text(SX, 20, "LESSON", GOLD, 2)
		gfx.text(SX, 44, fmt.tprintf("%d OF %d", app.lesson + 1, len(LESSONS)), DIM)
		gfx.text(16, 386, l.a, TEXT)
		gfx.text(16, 402, l.b, TEXT)
		last := app.lesson == len(LESSONS) - 1
		gfx.button(16, 434, last ? "TO THE MENU (ENTER)" : "NEXT (ENTER)", ID_LESSON, INK, GOLD, 2)
		gfx.button(W - 64, 440, "MENU", ID_MENU, TEXT, BTN)
		return
	}
	gfx.text(SX, 20, "SCORE", DIM)
	gfx.text(SX, 34, fmt.tprintf("%d", b.score), GOLD, 4)
	gfx.text(SX, 84, "BALLS", DIM)
	marks := game.count(app.state == .Hiding ? &b.balls : &b.marks)
	for i in 0 ..< b.n {
		x := SX + i * 24
		if i < marks {gfx.rect(x, 98, 18, 18, GOLD)} else {gfx.frame(x, 98, 18, 18, DIM)}
	}
	if app.state != .Hiding {
		gfx.text(SX, 140, "H  HIT", RED); gfx.text(SX, 156, "R  REFLECTED", GOLD); gfx.text(SX, 172, "A  A PAIR", BLUE)
		gfx.text(SX, 196, "HIT OR REFLECTED", DIM); gfx.text(SX, 210, "COSTS 1, A PAIR", DIM); gfx.text(SX, 224, "2, A BALL MISSED", DIM); gfx.text(SX, 238, "5. LOW IS GOOD.", DIM)
	}
	#partial switch app.state {
	case .Hiding:
		gfx.text(16, 386, fmt.tprintf("HIDE %d BALLS FOR YOUR FRIEND, WHO SHOULD LOOK AWAY.", b.n), TEXT)
		if marks == b.n {gfx.button(16, 434, "HIDE THEM (D)", ID_DONE, INK, GOLD, 2)}
	case .Play:
		gfx.text(16, 386, app.note, TEXT)
		gfx.text(16, 404, marks == b.n ? "" : "TAP A SQUARE TO MARK A BALL THERE, AGAIN TO CLEAR IT.", DIM)
		if marks == b.n {gfx.button(16, 434, "DONE (D)", ID_DONE, INK, GOLD, 2)} else {gfx.text(16, 442, "MARK THEM ALL TO FINISH.", DIM)}
	case .Over:
		msg := b.missed == 0 ? "YOU FOUND THEM ALL!" : fmt.tprintf("%d MISSED: %d MORE POINTS", b.missed, b.missed * 5)
		gfx.text(16, 382, msg, b.missed == 0 ? GREEN : RED, 2)
		s := b.missed > 0 && game.fits(b) ? "BAD LUCK: YOUR GUESS FITTED EVERY RAY YOU SENT." : app.record ? "YOUR LOWEST SCORE YET! TAP A DOOR TO SEE ITS RAY." : "TAP A DOOR TO SEE ITS RAY."
		gfx.text(16, 408, s, app.record ? GREEN : DIM)
		gfx.button(16, 434, "AGAIN (N)", ID_PLAY, INK, GOLD, 2)
		if app.best[b.n] > 0 {gfx.text(200, 442, fmt.tprintf("LOWEST WITH %d: %d", b.n, app.best[b.n]), DIM)}
	}
	gfx.button(W - 64, 440, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "REFLECTION", GOLD, 4)
	lines := [?]string {
		"BALLS ARE HIDDEN IN A BLACK BOX. FIND THEM BY SENDING RAYS OF",
		"LIGHT IN AT THE SIDES AND SEEING WHERE THEY COME OUT.",
		"",
		"EACH RAY COSTS A POINT OR TWO, AND EACH BALL YOU MISS FIVE.",
		"THE LOWEST SCORE IS THE BEST.",
		"",
		"TAP A NUMBER TO SEND A RAY, A SQUARE TO MARK A BALL. OR USE",
		"THE ARROWS AND ENTER.",
	}
	for l, i in lines {gfx.text(12, 80 + i * 14, l, TEXT)}
	gfx.text(12, 212, "BALLS", DIM)
	for n in 3 ..= 5 {
		x := 12 + (n - 3) * 60
		lit := n == app.n
		gfx.button(x, 228, fmt.tprintf("%d", n), ID_BALLS + n, lit ? INK : TEXT, lit ? GOLD : BTN, 3)
		if app.best[n] > 0 {gfx.text(x, 264, fmt.tprintf("%d", app.best[n]), GREEN)}
	}
	gfx.text(200, 264, app.best[3] + app.best[4] + app.best[5] > 0 ? "YOUR LOWEST SCORES" : "", DIM)
	gfx.text(230, 212, "H: WHO HIDES THEM", DIM)
	gfx.button(230, 230, app.friend ? "A FRIEND" : "THE COMPUTER", ID_WHO, TEXT, BTN, 2)
	gfx.button(30, 300, "LESSONS (L)", ID_LESSON, INK, BLUE, 2)
	gfx.button(256, 300, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 414, "AFTER \"REFLECTION\" BY TED LINDSTROM (SOFTSIDE, JANUARY 1980),", DIM)
	gfx.text_c(W / 2, 428, "WITH THE RULES OF ERIC SOLOMON'S BOARD GAME BLACK BOX.", DIM)
}
