#+build js
package main

// Tank's page: the 32-character field, held keys for two, touch pads, the computer. Rules are in
// ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 384
CW :: 16 // a 32-column character
CH :: 18
PANEL_Y :: trs80.ROWS * CH

BG :: 0x080a0e
TEXT :: 0xe8ecf2
DIM :: 0x7c8494
GOLD :: 0xf4c542
GREEN :: 0x8ad06a
BTN :: 0x1c222c
BTN_LIT :: 0x34404e
// tints: walls, Black's tank, White's tank, tracks and numbers, the clock line
COLOURS := [5]u32{0xd8dce4, 0x8fb4ff, 0xffffff, 0x9098a8, 0xf4c542}

TICKS :: 10.0 // passes a second: 1000 of them make the listing's 100 "seconds"

Screen :: enum {
	Title,
	Game,
}

App :: struct {
	screen: Screen,
	g:      game.Game,
	scr:    trs80.Screen,
	kind:   game.Kind,
	started: bool, // line 610: ENTER to begin
	acc:    f32,
	t:      f32,
	keys:   [2]game.Keys,
	touch:  [2]game.Keys,
	arrows: game.Keys,
	record: [game.Kind][3]int,
	flash:  f32,
}

app: App

ID_KIND :: 1 // + kind
ID_PAD :: 10 // + player * 3 + button
ID_MENU :: 20
ID_AGAIN :: 21
ID_BEGIN :: 22

main :: proc() {
	buf: [32]u8
	for k in game.Kind {
		for r in 0 ..< 3 {
			if v, ok := gfx.store_get(fmt.tprintf("rec%d_%d", int(k), r), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok {app.record[k][r] = n}
			}
		}
	}
}

start :: proc(k: game.Kind) {
	app.kind = k
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.init(&app.g, k, seed)
	app.screen = .Game
	app.started = false
	app.acc = 0
}

finish :: proc() {
	g := &app.g
	gfx.tone(330, 200, .Square, 0.04); gfx.tone(262, 300, .Square, 0.04, 220)
	if g.kind == .Two_Players {return}
	w := game.winner(g)
	r := w == game.BLACK ? 0 : (w == game.WHITE ? 1 : 2)
	app.record[g.kind][r] += 1
	gfx.store_set(fmt.tprintf("rec%d_%d", int(g.kind), r), fmt.tprintf("%d", app.record[g.kind][r]))
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.flash > 0 {app.flash -= d}
	g := &app.g
	if app.screen == .Game && app.started && !g.over {
		app.acc += d * TICKS
		for app.acc >= 1 && !g.over {
			app.acc -= 1
			k: [2]game.Keys
			for p in 0 ..< 2 {
				k[p] = {
					left  = app.keys[p].left || app.touch[p].left,
					fwd   = app.keys[p].fwd || app.touch[p].fwd,
					right = app.keys[p].right || app.touch[p].right,
				}
			}
			if g.kind != .Two_Players {
				k[0].left ||= app.arrows.left
				k[0].fwd ||= app.arrows.fwd
				k[0].right ||= app.arrows.right
			}
			before := [2]int{g.t[0].x + g.t[0].y * 40, g.t[1].x + g.t[1].y * 40}
			game.tick(g, k)
			for p in 0 ..< 2 {
				if g.t[p].x + g.t[p].y * 40 != before[p] {gfx.noise(30, 0.025)}
			}
			if g.last_score >= 0 {
				app.flash = 0.4
				gfx.tone(660, 60, .Square, 0.04); gfx.tone(990, 90, .Square, 0.04, 60)
			}
			if g.over {finish()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

set_key :: proc(c: int, down: bool) {
	switch c {
	case 'A':
		app.keys[0].left = down
	case 'S':
		app.keys[0].fwd = down
	case 'D':
		app.keys[0].right = down
	case 'J':
		app.keys[1].left = down
	case 'K':
		app.keys[1].fwd = down
	case 'L':
		app.keys[1].right = down
	case gfx.KEY_LEFT:
		app.arrows.left = down
	case gfx.KEY_UP:
		app.arrows.fwd = down
	case gfx.KEY_RIGHT:
		app.arrows.right = down
	}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	set_key(c, down != 0)
	if down != 1 {return}
	if app.screen == .Title {
		switch c {
		case '1', gfx.KEY_ENTER, gfx.KEY_SPACE:
			start(.Two_Players)
		case '2':
			start(.Recruit)
		case '3':
			start(.Sergeant)
		}
		return
	}
	if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
	if c == gfx.KEY_ENTER {
		if !app.started {app.started = true} else if app.g.over {start(app.kind)}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {
		app.touch = {}
		return
	}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_KIND && id < ID_KIND + len(game.Kind):
		start(game.Kind(id - ID_KIND))
	case id >= ID_PAD && id < ID_PAD + 6:
		n := id - ID_PAD
		p := n / 3
		switch n % 3 {
		case 0:
			app.touch[p].left = true
		case 1:
			app.touch[p].fwd = true
		case 2:
			app.touch[p].right = true
		}
	case id == ID_BEGIN:
		app.started = true
	case id == ID_AGAIN:
		start(app.kind)
	case id == ID_MENU:
		app.screen = .Title
	}
}

// ---- drawing ----

// Lines 510 to 520 and 630: the field, the tracks, the number and both tanks.
compose :: proc() {
	g := &app.g
	s := &app.scr
	trs80.cls(s)
	s.wide = true
	put :: proc(s: ^trs80.Screen, x, y: int, ch: u8, tint: u8) {
		s.c[y][x * 2] = ch
		s.tint[y][x * 2] = tint
	}
	for x in 1 ..= 31 {put(s, x, 1, 176, 0)}
	for y in 2 ..= 14 {put(s, 1, y, 149, 0); put(s, 31, y, 170, 0)}
	for x in 1 ..= 30 {put(s, x, 15, 140, 0)}
	put(s, 1, 15, 141, 0)
	put(s, 31, 15, 142, 0)
	put(s, 6, 4, 185, 0); put(s, 7, 4, 149, 0)
	put(s, 25, 12, 170, 0); put(s, 26, 12, 167, 0)
	for y in 0 ..< game.ROWS {
		for x in 0 ..< game.COLS {
			if g.trail[y][x] != 0 {put(s, x, y, g.trail[y][x], 3)}
		}
	}
	put(s, g.num_x, g.num_y, u8('0' + g.num_v), 3)
	for p in 0 ..< 2 {
		tk := g.t[p]
		spr := game.SPRITES[p][tk.dir]
		for r in 0 ..< 2 {
			for c in 0 ..< 3 {put(s, tk.x + c, tk.y + r, spr[r][c], u8(1 + p))}
		}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title:
		draw_title()
	case .Game:
		draw_game()
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 18, "TANK", GOLD, 4)
	gfx.text_c(W / 2, 54, "(SEARCH AND CAPTURE)", TEXT)
	gfx.text_c(W / 2, 78, "A NUMBER APPEARS ON THE FIELD. RUN OVER IT FIRST", TEXT)
	gfx.text_c(W / 2, 90, "TO SCORE ITS VALUE. MOST POINTS WHEN TIME RUNS OUT.", TEXT)
	gfx.text_c(W / 2, 110, "BLACK: A TURNS LEFT, S DRIVES, D TURNS RIGHT", COLOURS[1])
	gfx.text_c(W / 2, 122, "WHITE: J TURNS LEFT, K DRIVES, L TURNS RIGHT", COLOURS[2])
	gfx.text_c(W / 2, 134, "(AGAINST THE COMPUTER THE ARROWS DRIVE BLACK TOO)", DIM)
	gfx.text_c(W / 2, 154, "NUMBERS HIDE WELL AMONG THE TRACKS: A 3 OR AN 8 IN THE B'S.", DIM)
	labels := [game.Kind]string{.Two_Players = "1 TWO PLAYERS", .Recruit = "2 VS A RECRUIT", .Sergeant = "3 VS A SERGEANT"}
	x := 40
	for k in game.Kind {
		gfx.button(x, 180, labels[k], ID_KIND + int(k), k == .Two_Players ? GOLD : TEXT, BTN)
		x += gfx.text_width(labels[k]) + 20
	}
	gfx.text_c(W / 2, 214, fmt.tprintf("YOU VS RECRUIT %d-%d   VS SERGEANT %d-%d", app.record[.Recruit][0], app.record[.Recruit][1], app.record[.Sergeant][0], app.record[.Sergeant][1]), DIM)
	gfx.text_c(W / 2, 320, "AFTER \"TANK: SEARCH AND CAPTURE\" BY JAMES GARON", DIM)
	gfx.text_c(W / 2, 332, "(SOFTSIDE, JULY 1979), DEDICATED, AS HIS WAS, TO THE FIRST", DIM)
	gfx.text_c(W / 2, 344, "ARMORED DIVISION AND THE ARMADILLOS OF COWHOUSE CREEK.", DIM)
}

who :: proc(p: int) -> string {
	if p == game.BLACK {return app.kind == .Two_Players ? "BLACK" : "YOU (BLACK)"}
	switch app.kind {
	case .Two_Players:
		return "WHITE"
	case .Recruit:
		return "THE RECRUIT"
	case .Sergeant:
		return "THE SERGEANT"
	}
	return "WHITE"
}

draw_game :: proc() {
	g := &app.g
	compose()
	trs80.draw(&app.scr, 0, 0, CW, CH, COLOURS[:], BG, 2)
	// line 600's clock and score line
	gfx.text(4, 4, fmt.tprintf("TIME:%4.1f", f32(g.time) / 10), COLOURS[4], 1)
	gfx.text(150, 4, fmt.tprintf("BLACK:%3d", g.t[0].score), app.flash > 0 && g.last_score == 0 ? GOLD : COLOURS[1])
	gfx.text(300, 4, fmt.tprintf("WHITE:%3d", g.t[1].score), app.flash > 0 && g.last_score == 1 ? GOLD : COLOURS[2])
	if !app.started {
		box("PRESS ENTER TO BEGIN")
		gfx.button(W / 2 - 40, 170, "BEGIN", ID_BEGIN, BG, GOLD)
	} else if g.over {
		w := game.winner(g)
		msg := "GAME OVER: TIE SCORE"
		if w >= 0 {msg = fmt.tprintf("GAME OVER: %s WIN%s", who(w), (w == game.BLACK && app.kind != .Two_Players) ? "" : "S")}
		box(msg)
		gfx.button(W / 2 - 80, 170, "AGAIN (ENTER)", ID_AGAIN, BG, GOLD)
		gfx.button(W / 2 + 40, 170, "MENU", ID_MENU, TEXT, BTN)
	}
	pad(0, 8)
	if game.is_computer(g, 1) {
		gfx.text(W - 160, PANEL_Y + 40, who(1), COLOURS[2])
	} else {
		pad(1, W - 8 - 3 * 52)
	}
	gfx.button(W / 2 - 22, H - 26, "MENU", ID_MENU, DIM, BTN)
}

box :: proc(s: string) {
	w := gfx.text_width(s) + 24
	gfx.rect(W / 2 - w / 2, 134, w, 24, BG)
	gfx.frame(W / 2 - w / 2, 134, w, 24, GOLD)
	gfx.text_c(W / 2, 142, s, TEXT)
}

pad :: proc(p, x0: int) {
	labels := p == 0 ? [3]string{"A <", "S ^", "D >"} : [3]string{"J <", "K ^", "L >"}
	held := app.touch[p]
	lit := [3]bool{held.left, held.fwd, held.right}
	for i in 0 ..< 3 {
		x := x0 + i * 52
		y := PANEL_Y + 22
		gfx.rect(x, y, 48, 40, lit[i] ? BTN_LIT : BTN)
		gfx.frame(x, y, 48, 40, COLOURS[1 + p])
		gfx.text_c(x + 24, y + 16, labels[i], COLOURS[1 + p])
		gfx.zone(x, y, 48, 40, ID_PAD + p * 3 + i)
	}
}
