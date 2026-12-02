#+build js
package main

// Entrapment's page: the 128 by 48 board, keys for two at one keyboard, touch pads, the computer.
// Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 384
H :: 240
CW :: 3 // a TRS-80 graphics cell, 3 by 4 on this canvas
CH :: 4
PAD_Y :: game.H * CH // 192

BG :: 0x05070c
BORDER :: 0xd8dce8
LEFT :: 0xf4c542
LEFT_HEAD :: 0xfff2b0
RIGHT :: 0x5ad0e8
RIGHT_HEAD :: 0xc8f6ff
TEXT :: 0xe8ecf4
DIM :: 0x7a8296
RED :: 0xe8603a
BTN :: 0x1a2030
BTN_LIT :: 0x2c3650

Screen :: enum {
	Title,
	Playing,
}

Phase :: enum {
	Waiting, // line 49: nothing moves until a key
	Running,
	Over,
}

SPEEDS := [3]f32{11, 16, 24}
SPEED_NAMES := [3]string{"SLOW", "NORMAL", "FAST"}

App :: struct {
	screen:   Screen,
	phase:    Phase,
	g:        game.Game,
	kind:     game.Kind,
	sit_rule: bool,
	speed:    int,
	acc:      f32,
	t:        f32,
	over_t:   f32,
	record:   [game.Kind][3]int, // your wins, losses, draws against each computer
}

app: App

ID_KIND :: 1 // + kind
ID_SIT :: 10
ID_SPEED :: 11
ID_MENU :: 12
ID_PAD :: 20 // + player * 8 + dir

main :: proc() {
	app.speed = 1
	buf: [32]u8
	for k in game.Kind {
		for r in 0 ..< 3 {
			if v, ok := gfx.store_get(fmt.tprintf("rec%d_%d", int(k), r), buf[:]); ok {
				if n, nok := strconv.parse_int(v); nok && n >= 0 {app.record[k][r] = n}
			}
		}
	}
	if v, ok := gfx.store_get("speed", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok && n >= 0 && n < 3 {app.speed = n}
	}
	if v, ok := gfx.store_get("sit", buf[:]); ok {app.sit_rule = v == "1"}
}

start :: proc(k: game.Kind) {
	app.kind = k
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.init(&app.g, k, seed, app.sit_rule)
	app.screen = .Playing
	app.phase = .Waiting
	app.acc = 0
}

steer :: proc(who: int, d: game.Dir) {
	if app.screen != .Playing || app.phase == .Over {return}
	if game.is_computer(&app.g, who) {return}
	if app.phase == .Waiting {app.phase = .Running; app.acc = 0}
	game.steer(&app.g, who, d)
}

round_over :: proc() {
	g := &app.g
	app.phase = .Over
	app.over_t = 0
	if g.kind != .Two_Players {
		r := 2
		if g.outcome == .Left_Wins {r = 0} else if g.outcome == .Right_Wins {r = 1}
		app.record[g.kind][r] += 1
		gfx.store_set(fmt.tprintf("rec%d_%d", int(g.kind), r), fmt.tprintf("%d", app.record[g.kind][r]))
	}
	gfx.noise(260, 0.09)
	gfx.tone(180, 200, .Saw, 0.05)
	gfx.tone(120, 380, .Saw, 0.05, 180)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.screen == .Playing {
		switch app.phase {
		case .Waiting:
		case .Running:
			app.acc += d * SPEEDS[app.speed]
			for app.acc >= 1 && app.phase == .Running {
				app.acc -= 1
				game.tick(&app.g)
				if app.g.outcome != .Playing {round_over()}
			}
		case .Over:
			app.over_t += d
			if app.over_t > 1.8 {
				game.new_round(&app.g)
				app.phase = .Waiting
			}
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
	if app.screen == .Title {
		switch c {
		case '1', gfx.KEY_ENTER, gfx.KEY_SPACE:
			start(.Two_Players)
		case '2':
			start(.Rookie)
		case '3':
			start(.Ace)
		case 'H':
			toggle_sit()
		case 'F':
			cycle_speed()
		}
		return
	}
	if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
	two := app.g.kind == .Two_Players
	switch c {
	case 'W':
		steer(0, .Up)
	case 'Z':
		steer(0, .Down)
	case 'A':
		steer(0, .Left)
	case 'S':
		steer(0, .Right)
	case 'P':
		steer(1, .Up)
	case '.':
		steer(1, .Down)
	case 'L':
		steer(1, .Left)
	case ';':
		steer(1, .Right)
	case gfx.KEY_UP:
		steer(two ? 1 : 0, .Up)
	case gfx.KEY_DOWN:
		steer(two ? 1 : 0, .Down)
	case gfx.KEY_LEFT:
		steer(two ? 1 : 0, .Left)
	case gfx.KEY_RIGHT:
		steer(two ? 1 : 0, .Right)
	}
}

toggle_sit :: proc() {
	app.sit_rule = !app.sit_rule
	gfx.store_set("sit", app.sit_rule ? "1" : "0")
}

cycle_speed :: proc() {
	app.speed = (app.speed + 1) % 3
	gfx.store_set("speed", fmt.tprintf("%d", app.speed))
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if app.screen == .Title {
		switch {
		case id >= ID_KIND && id < ID_KIND + len(game.Kind):
			start(game.Kind(id - ID_KIND))
		case id == ID_SIT:
			toggle_sit()
		case id == ID_SPEED:
			cycle_speed()
		}
		return
	}
	switch {
	case id == ID_MENU:
		app.screen = .Title
	case id >= ID_PAD && id < ID_PAD + 16:
		n := id - ID_PAD
		steer(n / 8, game.Dir(n % 8))
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title:
		draw_title()
	case .Playing:
		draw_board()
		draw_pads()
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 18, "ENTRAPMENT", LEFT, 3)
	gfx.text_c(W / 2, 48, "BOX IN YOUR OPPONENT. HIT ANY LIT", TEXT)
	gfx.text_c(W / 2, 60, "SPACE AND YOU LOSE: THE WALL, HIS", TEXT)
	gfx.text_c(W / 2, 72, "LINE, EVEN YOUR OWN.", TEXT)
	gfx.text_c(W / 2, 90, "LEFT: W UP  Z DOWN  A LEFT  S RIGHT", LEFT)
	gfx.text_c(W / 2, 102, "RIGHT: P UP  . DOWN  L LEFT  ; RIGHT", RIGHT)
	labels := [game.Kind]string {
		.Two_Players = "1 TWO PLAYERS",
		.Rookie      = "2 VS ROOKIE",
		.Ace         = "3 VS ACE",
	}
	x := 24
	for k in game.Kind {
		bw := gfx.text_width(labels[k]) + 12
		gfx.button(x, 120, labels[k], ID_KIND + int(k), k == .Two_Players ? LEFT : TEXT, BTN)
		x += bw + 8
	}
	gfx.button(40, 146, fmt.tprintf("H SIT-STILL RULE: %s", app.sit_rule ? "ON" : "OFF"), ID_SIT, TEXT, BTN)
	gfx.button(236, 146, fmt.tprintf("F SPEED: %s", SPEED_NAMES[app.speed]), ID_SPEED, TEXT, BTN)
	if app.sit_rule {gfx.text_c(W / 2, 168, "A PLAYER STILL SITTING WHEN THE OTHER IS HALFWAY LOSES", DIM)}
	gfx.text_c(W / 2, 182, fmt.tprintf("YOU VS ROOKIE %d-%d   VS ACE %d-%d", app.record[.Rookie][0], app.record[.Rookie][1], app.record[.Ace][0], app.record[.Ace][1]), DIM)
	gfx.text_c(W / 2, 206, "AFTER \"ENTRAPMENT\" BY ROBERT C. HALL, III", DIM)
	gfx.text_c(W / 2, 218, "(SOFTSIDE, JUNE 1979). VS THE COMPUTER, THE ARROWS", DIM)
	gfx.text_c(W / 2, 228, "STEER TOO. ESC FOR THIS MENU.", DIM)
}

name :: proc(who: int) -> string {
	if app.g.kind == .Two_Players {return who == 0 ? "LEFT" : "RIGHT"}
	if who == 0 {return "YOU"}
	return app.g.kind == .Rookie ? "ROOKIE" : "ACE"
}

draw_board :: proc() {
	g := &app.g
	for y in game.TOP ..< game.H {
		for x in 0 ..< game.W {
			v := g.lit[y][x]
			if v == 0 {continue}
			col := u32(BORDER)
			if v == 2 {col = LEFT} else if v == 3 {col = RIGHT}
			gfx.rect(x * CW, y * CH, CW, CH, col)
		}
	}
	for i in 0 ..< 2 {
		p := g.p[i]
		col := i == 0 ? u32(LEFT_HEAD) : u32(RIGHT_HEAD)
		if app.phase == .Over && p.crashed && int(app.t * 8) % 2 == 0 {col = RED}
		gfx.rect(p.x * CW - 1, p.y * CH - 1, CW + 2, CH + 2, col)
	}
	// line 47's score line
	gfx.text(2, 4, fmt.tprintf("%s HAS %d", name(0), g.wins[0]), LEFT)
	gfx.text_c(W / 2, 4, "**ENTRAPMENT**", DIM)
	r := fmt.tprintf("%s HAS %d", name(1), g.wins[1])
	gfx.text(W - 2 - gfx.text_width(r), 4, r, RIGHT)
	msg := ""
	col := u32(TEXT)
	switch app.phase {
	case .Waiting:
		msg = g.kind == .Two_Players ? "PRESS A DIRECTION TO GO" : "PRESS A DIRECTION TO GO (ARROWS OR WASZ)"
	case .Running:
	case .Over:
		switch g.outcome {
		case .Left_Wins:
			msg = fmt.tprintf("%s WIN%s", name(0), g.kind == .Two_Players ? "S" : "")
			col = LEFT
		case .Right_Wins:
			msg = fmt.tprintf("%s WINS", name(1))
			col = RIGHT
		case .Draw:
			msg = "A DRAW"
		case .Playing:
		}
		if g.sat_out >= 0 {msg = fmt.tprintf("%s (%s SAT STILL)", msg, name(g.sat_out))}
	}
	if msg != "" {
		w := gfx.text_width(msg) + 12
		gfx.rect(W / 2 - w / 2, 92, w, 16, BG)
		gfx.frame(W / 2 - w / 2, 92, w, 16, DIM)
		gfx.text_c(W / 2, 96, msg, col)
	}
}

pad :: proc(who: int, cx: int, col: u32) {
	if game.is_computer(&app.g, who) {
		gfx.text_c(cx, PAD_Y + 20, name(who), col)
		return
	}
	S :: 14
	y0 := PAD_Y + 3
	dirs := [4]game.Dir{.Up, .Left, .Right, .Down}
	pos := [4][2]int{{0, 0}, {-1, 1}, {1, 1}, {0, 2}}
	for d, i in dirs {
		bx := cx - S / 2 + pos[i][0] * (S + 2)
		by := y0 + pos[i][1] * (S + 1)
		lit := app.g.p[who].dir == d
		gfx.rect(bx, by, S, S, lit ? BTN_LIT : BTN)
		gfx.frame(bx, by, S, S, col)
		glyph := [4]string{"^", "<", ">", "v"}
		gfx.text(bx + 3, by + 3, glyph[i], col)
		gfx.zone(bx - 1, by - 1, S + 2, S + 2, ID_PAD + who * 8 + int(d))
	}
}

draw_pads :: proc() {
	pad(0, 30, LEFT)
	pad(1, W - 30, RIGHT)
	gfx.button(W / 2 - 22, PAD_Y + 26, "MENU", ID_MENU, DIM, BTN)
	gfx.text_c(W / 2, PAD_Y + 8, fmt.tprintf("DRAWS %d", app.g.draws), DIM)
}
