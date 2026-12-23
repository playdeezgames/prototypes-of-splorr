#+build js
package main

// Solitaire's page: the peg board, played by tapping or with the listing's arrows. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
CELL :: 48
X0 :: (W - 7 * CELL) / 2
Y0 :: 38

BG :: 0x120c08
WOOD :: 0x7a4a26
WOOD_LIT :: 0x94602f
HOLE :: 0x2a170b
PEG :: 0xe8dcc0
PEG_SHADE :: 0xa89870
GOLD :: 0xf4c542
MARK :: 0xe0503a
GREEN :: 0x7ad07a
TEXT :: 0xf4ead8
DIM :: 0xa89880
BTN :: 0x382010
INK :: 0x120c08

GRADES := [4]string{"NO JUMPS ARE LEFT.", "ONE LEFT! NOW TRY FOR THE MIDDLE.", "ONE LEFT, IN THE MIDDLE!", "THE MARKED PEG, ALONE, IN THE MIDDLE!"}
BEST := [4]string{"", "ONE LEFT", "MIDDLE", "MARKED"}

App :: struct {
	playing: bool,
	g:       game.Game,
	pick:    int, // the start chosen on the title
	cursor:  int,
	held:    int, // the peg picked up, -1 none
	marking: bool,
	best:    [6]int, // 0 not played, 1 to 32 pegs left, then -1 middle, -2 marked
	solver:  ^game.Solver,
	hint:    game.Jump,
	hinted:  bool,
	msg:     string, // always a constant
	nope:    f32,
	t:       f32,
}

app: App

ID_HOLE :: 1
ID_START :: 40
ID_PLAY :: 50
ID_MENU :: 51
ID_UNDO :: 52
ID_HINT :: 53
ID_MARK :: 54
ID_AGAIN :: 55

main :: proc() {
	app.solver = new(game.Solver)
	app.held = -1
	buf: [16]u8
	for i in 0 ..< 6 {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[i] = n}
		}
	}
	app.pick = app.best[0] == 0 ? 0 : 5
}

start :: proc() {
	game.begin(&app.g, app.pick)
	app.playing = true
	app.cursor = game.MIDDLE
	app.held, app.marking, app.hinted, app.msg = -1, false, false, ""
	app.solver.busy = false
	gfx.tone(330, 80, .Triangle, 0.08)
}

// Better is smaller, but the middle and the marked peg are better still.
rank_of :: proc(n: int) -> int {return n == 0 ? 99 : n}

settle :: proc() {
	g := &app.g
	k := game.grade(g)
	n := k == 3 ? -2 : k == 2 ? -1 : game.left(g)
	if rank_of(n) < rank_of(app.best[g.start]) {
		app.best[g.start] = n
		gfx.store_set(fmt.tprintf("best%d", g.start), fmt.tprintf("%d", n))
	}
	if k > 0 {
		for i in 0 ..< 3 + k {gfx.tone(392 * (1 + f32(i) / 4), 110, .Square, 0.04, f32(i) * 110)}
	} else {
		gfx.tone(196, 300, .Triangle, 0.1, 100)
	}
}

refuse :: proc(s: string) {
	app.msg = s
	app.nope = 0.3
	gfx.tone(130, 120, .Square, 0.05)
}

jump :: proc(j: game.Jump) {
	if !game.play(&app.g, j) {
		refuse("IT CANNOT JUMP THERE")
		return
	}
	app.held, app.hinted, app.msg = -1, false, ""
	app.solver.busy = false
	app.cursor = j.to
	// the listing climbs a little higher with every jump
	gfx.tone(260 + 18 * f32(app.g.jumps), 70, .Square, 0.05)
	gfx.noise(30, 0.06, 40)
	if app.g.over {settle()}
}

jumps_of :: proc(i: int) -> (n: int, only: game.Jump) {
	for d in 0 ..< 4 {
		if j, ok := game.jump_from(i, d); ok && game.legal(app.g.board, j) {n += 1; only = j}
	}
	return
}

tap :: proc(i: int) {
	g := &app.g
	app.cursor = i
	if g.over {return}
	if app.marking {
		if game.set_mark(g, i) {
			app.marking = false
			app.msg = g.mark < 0 ? "" : game.can_reach_middle(i) ? "MARKED. FINISH WITH THAT ONE IN THE MIDDLE." : "MARKED, BUT PEGS MOVE BY TWOS: IT CAN NEVER GET THERE."
			gfx.tone(520, 80, .Triangle, 0.08)
		} else {refuse("MARK A PEG")}
		return
	}
	if app.held >= 0 {
		for d in 0 ..< 4 {
			if j, ok := game.jump_from(app.held, d); ok && j.to == i {
				jump(j)
				return
			}
		}
	}
	if app.held == i {
		app.held = -1
		return
	}
	if g.board & game.bit(i) == 0 {
		app.held = -1
		return
	}
	n, _ := jumps_of(i)
	if n == 0 {
		app.held = -1
		refuse("THAT PEG HAS NOWHERE TO JUMP")
		return
	}
	app.held, app.msg = i, ""
	gfx.tone(400, 30, .Triangle, 0.07)
}

undo :: proc() {
	if !game.undo(&app.g) {return}
	app.held, app.hinted, app.msg = -1, false, ""
	app.solver.busy = false
	gfx.tone(220, 60, .Triangle, 0.08)
}

ask :: proc() {
	if app.g.over || app.solver.busy {return}
	app.hinted = false
	app.held = -1
	app.msg = ""
	game.look(app.solver, app.g.board, max(app.g.mark, -1))
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.nope = max(app.nope - d, 0)
	s := app.solver
	if app.playing && s.busy {
		going := game.search(s, 40_000)
		if !going {
			if s.found {
				app.hint, app.hinted = s.first, true
				app.msg = "THIS ONE CAN STILL END IN THE MIDDLE"
				gfx.tone(700, 60, .Triangle, 0.07)
			} else {refuse(app.g.mark >= 0 ? "THE MARKED PEG CANNOT DO IT FROM HERE" : "THE MIDDLE CANNOT BE DONE FROM HERE")}
		} else if s.nodes > 12_000_000 {
			s.busy = false
			refuse("TOO MANY WAYS TO TELL. TRY AGAIN LATER ON.")
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if !app.playing {
		if down != 1 {return}
		switch c {
		case '1' ..= '6':
			app.pick = c - '1'
		case gfx.KEY_LEFT:
			app.pick = (app.pick + 5) % 6
		case gfx.KEY_RIGHT:
			app.pick = (app.pick + 1) % 6
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		}
		return
	}
	dir := c == gfx.KEY_UP ? 0 : c == gfx.KEY_DOWN ? 1 : c == gfx.KEY_LEFT ? 2 : c == gfx.KEY_RIGHT ? 3 : -1
	if dir >= 0 {
		if app.held >= 0 {
			if j, ok := game.jump_from(app.held, dir); ok && down == 1 {jump(j)} else if down == 1 {refuse("IT CANNOT JUMP THERE")}
			return
		}
		if i := game.index(game.pos(app.cursor) + game.DIRS[dir]); i >= 0 {app.cursor = i}
		return
	}
	if down != 1 {return}
	switch c {
	case gfx.KEY_ESCAPE:
		if app.held >= 0 || app.marking {app.held, app.marking = -1, false} else {app.playing = false}
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		if app.g.over {start()} else {tap(app.cursor)}
	case 'U', gfx.KEY_BACKSPACE:
		undo()
	case 'H':
		ask()
	case 'M':
		mark()
	case 'S':
		start()
	}
}

mark :: proc() {
	if app.g.jumps > 0 {return}
	app.marking = !app.marking
	app.held = -1
	app.msg = ""
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_HOLE && id < ID_HOLE + game.N:
		tap(id - ID_HOLE)
	case id >= ID_START && id < ID_START + 6:
		app.pick = id - ID_START
	case id == ID_PLAY, id == ID_AGAIN:
		start()
	case id == ID_MENU:
		app.playing = false
	case id == ID_UNDO:
		undo()
	case id == ID_HINT:
		ask()
	case id == ID_MARK:
		mark()
	}
}

// ---- drawing ----

disc :: proc(cx, cy, r: int, col: u32) {
	for dy := -r; dy < r; dy += 2 {
		k := 0
		for (k + 1) * (k + 1) + (dy + 1) * (dy + 1) <= r * r {k += 1}
		gfx.rect(cx - k, cy + dy, 2 * k, 2, col)
	}
}

peg :: proc(cx, cy: int, col: u32) {
	disc(cx + 2, cy + 3, 15, 0x1c0f07)
	disc(cx, cy, 15, PEG_SHADE)
	disc(cx - 1, cy - 2, 13, col)
	disc(cx - 5, cy - 6, 4, 0xffffff)
}

result :: proc(n: int) -> string {
	switch {
	case n == 0:
		return "-"
	case n < 0:
		return BEST[1 - n]
	case n == 1:
		return BEST[1]
	}
	return fmt.tprintf("%d LEFT", n)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	gfx.text(10, 12, game.STARTS[g.start].name, GOLD)
	s := fmt.tprintf("JUMPS %d OF %d", g.jumps, game.count(game.board_of(g.start)) - 1)
	gfx.text_c(W / 2, 12, s, TEXT)
	b := fmt.tprintf("BEST: %s", result(app.best[g.start]))
	gfx.text(W - 10 - gfx.text_width(b), 12, b, DIM)
	gfx.rect(X0 + 2 * CELL - 6, Y0 - 6, 3 * CELL + 12, 7 * CELL + 12, WOOD)
	gfx.rect(X0 - 6, Y0 + 2 * CELL - 6, 7 * CELL + 12, 3 * CELL + 12, WOOD)
	for i in 0 ..< game.N {
		p := game.pos(i)
		cx, cy := X0 + p[1] * CELL + CELL / 2, Y0 + p[0] * CELL + CELL / 2
		gfx.zone(cx - CELL / 2, cy - CELL / 2, CELL, CELL, ID_HOLE + i)
		if i == game.MIDDLE {disc(cx, cy, 20, WOOD_LIT)}
		disc(cx, cy, 11, HOLE)
		if g.board & game.bit(i) != 0 {
			up := app.held == i ? 5 + int(app.t * 6) % 2 : 0
			col: u32 = app.held == i ? GOLD : PEG
			if g.mark == i {col = MARK}
			peg(cx, cy - up, col)
		}
		if app.held >= 0 {
			for d in 0 ..< 4 {
				if j, ok := game.jump_from(app.held, d); ok && j.to == i && game.legal(g.board, j) {disc(cx, cy, 7, GREEN)}
			}
		}
		if app.hinted && (app.hint.from == i || app.hint.to == i) && int(app.t * 4) % 2 == 0 {gfx.frame(cx - 21, cy - 21, 42, 42, GREEN)}
		if app.cursor == i {gfx.frame(cx - 23, cy - 23, 46, 46, app.nope > 0 ? MARK : GOLD)}
	}
	y := 392
	if g.over {
		k := game.grade(g)
		gfx.text_c(W / 2, y, k == 0 ? fmt.tprintf("NO JUMPS ARE LEFT, BUT %d PEGS ARE.", game.left(g)) : GRADES[k], k == 0 ? TEXT : GREEN)
		gfx.button(W / 2 - 104, y + 18, "AGAIN (ENTER)", ID_AGAIN, INK, GOLD, 2)
	} else {
		msg := app.msg
		if app.marking {msg = "WHICH PEG WILL YOU MARK?"} else if app.solver.busy {msg = "LOOKING..."} else if msg == "" {msg = app.held >= 0 ? "JUMP WHICH WAY?" : g.jumps == 0 ? "PICK UP A PEG, THEN TAP A HOLE, OR ARROWS AND ENTER" : ""}
		gfx.text_c(W / 2, y, msg, app.hinted ? GREEN : TEXT)
	}
	x := 10
	x += gfx.button(x, 448, "U: UNDO", ID_UNDO, g.jumps > 0 ? TEXT : DIM, BTN) + 10
	x += gfx.button(x, 448, "H: HINT", ID_HINT, g.over ? DIM : TEXT, BTN) + 10
	if g.jumps == 0 {gfx.button(x, 448, "M: MARK A PEG", ID_MARK, app.marking ? INK : TEXT, app.marking ? GOLD : BTN)} else {gfx.button(x, 448, "S: START OVER", ID_AGAIN, TEXT, BTN)}
	gfx.button(W - 56, 448, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "SOLITAIRE", GOLD, 4)
	lines := [?]string {
		"JUMP A PEG OVER ITS NEIGHBOR INTO AN EMPTY HOLE, UP, DOWN OR",
		"ACROSS, AND THE ONE JUMPED OVER COMES OUT. LEAVE ONE PEG.",
		"BETTER: LEAVE IT IN THE MIDDLE. BEST: MARK A PEG FIRST, AND",
		"FINISH WITH THAT ONE.",
	}
	for l, i in lines {gfx.text(12, 68 + i * 15, l, TEXT)}
	for st, i in game.STARTS {
		x, y := 12 + i % 3 * 166, 138 + i / 3 * 118
		on := i == app.pick
		gfx.rect(x, y, 156, 108, on ? 0x4a2c14 : BTN)
		gfx.frame(x, y, 156, 108, on ? GOLD : 0x5a3a20)
		b := game.board_of(i)
		for k in 0 ..< game.N {
			p := game.pos(k)
			px, py := x + 8 + p[1] * 9, y + 8 + p[0] * 9
			if b & game.bit(k) != 0 {gfx.rect(px, py, 7, 7, PEG)} else {gfx.rect(px + 2, py + 2, 3, 3, 0x8a6a48)}
		}
		gfx.text(x + 8, y + 80, fmt.tprintf("%d %s", i + 1, st.name), on ? GOLD : TEXT)
		gfx.text(x + 8, y + 93, fmt.tprintf("BEST: %s", result(app.best[i])), DIM)
		gfx.text(x + 80, y + 30, fmt.tprintf("%d PEGS", game.count(b)), DIM)
		if i == 5 {gfx.text(x + 80, y + 44, "(1980)", DIM)}
		gfx.zone(x, y, 156, 108, ID_START + i)
	}
	gfx.button(W / 2 - 104, 386, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"SOLITAIRE\" BY JAMES GARON", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, APRIL 1980).", DIM)
}
