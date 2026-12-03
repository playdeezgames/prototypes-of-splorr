#+build js
package main

// Collision's page: the TRS-80 screen the road scrolls up, steering keys and touch, the
// scoreboard. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 384
CW :: 8
CH :: 18
PANEL_Y :: trs80.ROWS * CH // 288

BG :: 0x0a0c10
TEXT :: 0xe6eaf0
DIM :: 0x7c8494
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x1c222c
COLOURS := [4]u32{0xd8dce4, 0xe8603a, 0xf4c542, 0xffa040} // road, oncoming car, your car, wreck

TICKS := [game.Speed]f32 {
	.Slow   = 8,
	.Normal = 12,
	.Fast   = 18,
}

Screen :: enum {
	Title,
	Game,
}

App :: struct {
	screen:  Screen,
	g:       game.Game,
	players: int,
	speed:   game.Speed,
	traffic: game.Traffic,
	curves:  game.Curves,
	acc:     f32,
	t:       f32,
	left, right: bool, // held
	touch_l, touch_r: bool,
	best:    [game.Speed][game.Traffic][game.Curves]int,
	new_best: bool,
}

app: App

ID_PLAYERS :: 1
ID_SPEED :: 2
ID_TRAFFIC :: 3
ID_CURVES :: 4
ID_GO :: 5
ID_LEFT :: 6
ID_RIGHT :: 7
ID_NEXT :: 8
ID_MENU :: 9

SPEED_NAMES := [game.Speed]string{.Slow = "SLOW", .Normal = "NORMAL", .Fast = "FAST"}
TRAFFIC_NAMES := [game.Traffic]string{.Light = "LIGHT", .Medium = "MEDIUM", .Heavy = "HEAVY"}
CURVE_NAMES := [game.Curves]string{.Long = "LONG CURVES", .Gentle = "GENTLE CURVES", .Many = "MANY CURVES"}

main :: proc() {
	app.players = 1
	app.speed = .Normal
	app.traffic = .Medium
	app.curves = .Gentle
	buf: [32]u8
	for s in game.Speed {
		for t in game.Traffic {
			for c in game.Curves {
				if v, ok := gfx.store_get(fmt.tprintf("best%d%d%d", int(s), int(t), int(c)), buf[:]); ok {
					if n, nok := strconv.parse_int(v); nok {app.best[s][t][c] = n}
				}
			}
		}
	}
}

start :: proc() {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.init(&app.g, app.players, app.speed, app.traffic, app.curves, seed)
	app.screen = .Game
	app.new_best = false
}

name :: proc(p: int) -> string {
	return fmt.tprintf("PLAYER %d", p + 1)
}

proceed :: proc() {
	g := &app.g
	if g.phase == .Over {
		app.screen = .Title
		return
	}
	game.next(g)
	app.acc = 0
	if g.phase == .Over {finish()}
}

finish :: proc() {
	g := &app.g
	for p in 0 ..< g.players {
		for r in 0 ..< game.RUNS {
			s := g.score[p][r]
			if s > app.best[g.speed][g.traffic][g.curves] {
				app.best[g.speed][g.traffic][g.curves] = s
				gfx.store_set(fmt.tprintf("best%d%d%d", int(g.speed), int(g.traffic), int(g.curves)), fmt.tprintf("%d", s))
				app.new_best = true
			}
		}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.screen == .Game && g.phase == .Driving {
		app.acc += d * TICKS[g.speed]
		for app.acc >= 1 && g.phase == .Driving {
			app.acc -= 1
			before := g.cp
			if game.tick(g, app.left || app.touch_l, app.right || app.touch_r) {
				gfx.noise(500, 0.14)
				gfx.tone(90, 400, .Saw, 0.06)
			} else {
				gfx.tone(70 + f32(g.ct % 4) * 4, 50, .Saw, 0.015)
				if g.cp > before {gfx.tone(880, 40, .Square, 0.03)}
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
	c := int(code)
	g := &app.g
	if c == gfx.KEY_LEFT {app.left = down != 0}
	if c == gfx.KEY_RIGHT {app.right = down != 0}
	if down == 0 {return}
	if app.screen == .Title {
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			if down == 1 {start()}
		case '1' ..= '5':
			app.players = c - '0'
		case 'S':
			app.speed = .Slow
		case 'N':
			app.speed = .Normal
		case 'F':
			app.speed = .Fast
		}
		return
	}
	if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
	switch g.phase {
	case .Driving:
		if c == 'B' {game.press(g, -1)}
		if c == 'N' {game.press(g, 1)}
	case .Ready, .Crashed, .Scoreboard, .Over:
		if down == 1 && (c == gfx.KEY_ENTER || c == gfx.KEY_SPACE) {proceed()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {
		app.touch_l = false
		app.touch_r = false
		return
	}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch id {
	case ID_PLAYERS:
		app.players = app.players % game.MAX_PLAYERS + 1
	case ID_SPEED:
		app.speed = game.Speed((int(app.speed) + 1) % len(game.Speed))
	case ID_TRAFFIC:
		app.traffic = game.Traffic((int(app.traffic) + 1) % len(game.Traffic))
	case ID_CURVES:
		app.curves = game.Curves((int(app.curves) + 1) % len(game.Curves))
	case ID_GO:
		start()
	case ID_LEFT:
		app.touch_l = true
	case ID_RIGHT:
		app.touch_r = true
	case ID_NEXT:
		proceed()
	case ID_MENU:
		app.screen = .Title
	}
}

// ---- drawing ----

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
	gfx.text_c(W / 2, 20, "* C O L L I S I O N *", GOLD, 2)
	gfx.text_c(W / 2, 56, "A DRIVING REACTION GAME. AVOID THE ONCOMING AUTOS", TEXT)
	gfx.text_c(W / 2, 68, "AND, ROUND THE CURVES, THE GUARDRAILS.", TEXT)
	gfx.text_c(W / 2, 80, "B STEERS LEFT, N STEERS RIGHT (OR HOLD THE ARROWS).", TEXT)
	gfx.text_c(W / 2, 92, "A RUN SCORES THE TIME YOU SURVIVE PLUS 5 A CAR PASSED.", DIM)
	y := 120
	gfx.text(80, y + 4, "PLAYERS", DIM)
	gfx.button(200, y, fmt.tprintf("%d (1-5)", app.players), ID_PLAYERS, TEXT, BTN)
	gfx.text(80, y + 30, "SPEED", DIM)
	gfx.button(200, y + 26, SPEED_NAMES[app.speed], ID_SPEED, TEXT, BTN)
	gfx.text(80, y + 56, "TRAFFIC", DIM)
	gfx.button(200, y + 52, TRAFFIC_NAMES[app.traffic], ID_TRAFFIC, TEXT, BTN)
	gfx.text(80, y + 82, "ROAD", DIM)
	gfx.button(200, y + 78, CURVE_NAMES[app.curves], ID_CURVES, TEXT, BTN)
	b := app.best[app.speed][app.traffic][app.curves]
	if b > 0 {gfx.text(200, y + 108, fmt.tprintf("BEST RUN ON THIS ROAD: %d", b), DIM)}
	gfx.button(W / 2 - 60, 260, "START (ENTER)", ID_GO, BG, GOLD)
	gfx.text_c(W / 2, 330, "AFTER \"COLLISION\" BY DAVID BOHLKE (SOFTSIDE, JULY 1979).", DIM)
	gfx.text_c(W / 2, 342, "FIVE RUNS EACH FOR UP TO FIVE PLAYERS.", DIM)
}

draw_game :: proc() {
	g := &app.g
	switch g.phase {
	case .Driving, .Crashed:
		trs80.draw(&g.scr, 0, 0, CW, CH, COLOURS[:], BG)
		gfx.rect(0, 0, 40, 12, BG)
		gfx.text(2, 2, fmt.tprintf("%d", game.score_now(g)), GOLD)
	case .Ready:
		gfx.text_c(W / 2, 110, fmt.tprintf("ROUND %d OF %d", g.run + 1, game.RUNS), DIM)
		gfx.text_c(W / 2, 130, name(g.player), GOLD, 2)
		gfx.text_c(W / 2, 160, "PRESS ENTER FOR YOUR TURN", TEXT)
		gfx.button(W / 2 - 40, 190, "GO (ENTER)", ID_NEXT, BG, GOLD)
	case .Scoreboard, .Over:
		draw_scoreboard()
	}
	y := PANEL_Y + 6
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x12161c)
	if g.phase == .Driving {
		gfx.text(8, y, fmt.tprintf("%s  ROUND %d", name(g.player), g.run + 1), TEXT)
		gfx.text(W - 8 - gfx.text_width("CARS PASSED 000"), y, fmt.tprintf("CARS PASSED %d", g.cp), DIM)
	}
	if g.phase == .Crashed {
		gfx.text(8, y, fmt.tprintf("%s CRASHED: %d (TIME %d + %d CARS x 5)", name(g.player), g.score[g.player][g.run], g.ct, g.cp), RED)
		gfx.button(8, y + 20, "GO ON (ENTER)", ID_NEXT, BG, GOLD)
	}
	// hold-to-steer pads
	gfx.button(8, H - 40, "<  B  ", ID_LEFT, TEXT, app.touch_l ? 0x34404e : BTN, 2)
	gfx.button(W - 110, H - 40, "  N  >", ID_RIGHT, TEXT, app.touch_r ? 0x34404e : BTN, 2)
	gfx.button(W / 2 - 22, H - 30, "MENU", ID_MENU, DIM, BTN)
}

draw_scoreboard :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 14, "* C O L L I S I O N *", GOLD)
	gfx.text(20, 40, "ROUND :", DIM)
	for r in 0 ..< game.RUNS {gfx.text(140 + r * 56, 40, fmt.tprintf("%d", r + 1), DIM)}
	gfx.text(430, 40, "TOTALS", DIM)
	best_p := 0
	for p in 0 ..< g.players {
		y := 66 + p * 30
		gfx.text(20, y, name(p), TEXT)
		upto := g.phase == .Over ? game.RUNS : g.run + 1
		for r in 0 ..< upto {gfx.text(140 + r * 56, y, fmt.tprintf("%d", g.score[p][r]), TEXT)}
		gfx.text(430, y, fmt.tprintf("%d", game.total(g, p)), GOLD)
		if game.total(g, p) > game.total(g, best_p) {best_p = p}
	}
	if g.phase == .Over {
		if g.players > 1 {gfx.text_c(W / 2, 230, fmt.tprintf("%s WINS WITH %d", name(best_p), game.total(g, best_p)), GREEN)}
		if app.new_best {gfx.text_c(W / 2, 246, "A NEW BEST RUN ON THIS ROAD!", GREEN)}
		gfx.button(W / 2 - 50, 262, "AGAIN (ENTER)", ID_NEXT, BG, GOLD)
	} else {
		gfx.button(W / 2 - 50, 262, "NEXT ROUND (ENTER)", ID_NEXT, BG, GOLD)
	}
}
