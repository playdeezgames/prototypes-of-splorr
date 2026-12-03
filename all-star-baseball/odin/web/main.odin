#+build js
package main

// All Star Baseball's page: the field on a TRS-80 screen, the keys for pitcher, batter and
// fielder, touch buttons, the scoreboard and box score. Rules are in ../game.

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

BG :: 0x0c1a10
TEXT :: 0xeaf0e6
DIM :: 0x8aa090
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x1c3424
BTN_LIT :: 0x2e5a3c
INK :: 0x0c1a10
// tints: field, ball, runners, fielder
COLOURS := [4]u32{0xd8e8d8, 0xffffff, 0xf4c542, 0x8fd0ff}

Mode :: enum {
	Two_Players,
	You_Visit, // you are the visitors against the TRS-80
	You_Home,
}

Screen :: enum {
	Title,
	Game,
}

App :: struct {
	screen:  Screen,
	mode:    Mode,
	g:       game.Game,
	acc:     f32,
	t:       f32,
	wait:    f32, // computer pitches and messages
	left, right: bool,
	touch_l, touch_r: bool,
	record:  [3]int, // your wins, losses against the TRS-80
}

app: App

ID_MODE :: 1 // + mode
ID_PITCH :: 10 // + kind
ID_SWING :: 20 // + swing
ID_LEFT :: 30
ID_RIGHT :: 31
ID_NEXT :: 32
ID_MENU :: 33

main :: proc() {
	buf: [32]u8
	for r in 0 ..< 2 {
		if v, ok := gfx.store_get(fmt.tprintf("rec%d", r), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.record[r] = n}
		}
	}
}

start :: proc(m: Mode) {
	app.mode = m
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	switch m {
	case .Two_Players:
		game.init(&app.g, "VISITORS", "HOME", {false, false}, seed)
	case .You_Visit:
		game.init(&app.g, "YOU", "TRS-80", {false, true}, seed)
	case .You_Home:
		game.init(&app.g, "TRS-80", "YOU", {true, false}, seed)
	}
	app.screen = .Game
	app.wait = 0.8
	app.acc = 0
}

you :: proc() -> int {
	switch app.mode {
	case .You_Visit:
		return 0
	case .You_Home:
		return 1
	case .Two_Players:
	}
	return -1
}

finish :: proc() {
	g := &app.g
	y := you()
	if y < 0 {return}
	won := game.total(g, y) > game.total(g, 1 - y)
	r := won ? 0 : 1
	app.record[r] += 1
	gfx.store_set(fmt.tprintf("rec%d", r), fmt.tprintf("%d", app.record[r]))
}

proceed :: proc() {
	g := &app.g
	switch g.phase {
	case .Result, .Half_Over:
		game.next(g)
		app.wait = 0.8
		if g.phase == .Over {finish()}
	case .Over:
		app.screen = .Title
	case .Pitch_Wait, .Pitch, .Hit_Flight, .Fly, .Ground, .Bunt:
	}
}

rate :: proc(p: game.Phase) -> f32 {
	#partial switch p {
	case .Pitch:
		return 14
	case .Hit_Flight:
		return 22
	case .Fly, .Ground:
		return 12
	case .Bunt:
		return 10
	}
	return 0
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.screen == .Game {
		#partial switch g.phase {
		case .Pitch_Wait:
			if g.computer[game.fielding(g)] {
				app.wait -= d
				if app.wait <= 0 {do_pitch(game.cpu_pitch(g))}
			}
		case .Pitch, .Hit_Flight, .Fly, .Ground, .Bunt:
			app.acc += d * rate(g.phase)
			for app.acc >= 1 {
				app.acc -= 1
				before := g.phase
				dir := 0
				if app.left || app.touch_l {dir = -1} else if app.right || app.touch_r {dir = 1}
				game.tick(g, dir)
				if g.phase != before {
					app.acc = 0
					sounds(before)
					break
				}
			}
		case .Result:
			app.wait -= d
			if g.computer[0] && g.computer[1] && app.wait < -1.5 {proceed()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

sounds :: proc(from: game.Phase) {
	g := &app.g
	switch {
	case from == .Pitch && g.phase == .Hit_Flight:
		gfx.noise(60, 0.14)
		gfx.tone(1400, 40, .Square, 0.05)
	case from == .Pitch && g.phase == .Bunt:
		gfx.tone(500, 40, .Square, 0.04)
	case g.phase == .Result:
		if g.xx == 1 {
			gfx.tone(330, 140, .Square, 0.04); gfx.tone(247, 220, .Square, 0.04, 150)
		} else {
			gfx.tone(523, 90, .Square, 0.04); gfx.tone(659, 90, .Square, 0.04, 100); gfx.tone(784, 160, .Square, 0.04, 200)
			if g.ht == 4 {gfx.tone(1046, 400, .Square, 0.05, 320)}
		}
	}
	app.wait = 0
}

do_pitch :: proc(k: game.Pitch_Kind) {
	game.pitch(&app.g, k)
	app.acc = 0
	gfx.tone(200, 60, .Triangle, 0.05)
}

human_fields :: proc() -> bool {
	g := &app.g
	return !g.computer[game.fielding(g)]
}

human_bats :: proc() -> bool {
	g := &app.g
	return !g.computer[game.batting(g)]
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if c == gfx.KEY_LEFT {app.left = down != 0}
	if c == gfx.KEY_RIGHT {app.right = down != 0}
	if down != 1 {return}
	if app.screen == .Title {
		switch c {
		case '1', gfx.KEY_ENTER, gfx.KEY_SPACE:
			start(.Two_Players)
		case '2':
			start(.You_Visit)
		case '3':
			start(.You_Home)
		}
		return
	}
	g := &app.g
	if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
	#partial switch g.phase {
	case .Pitch_Wait:
		if human_fields() {
			if c == 'J' {do_pitch(.Fastball)}
			if c == 'K' {do_pitch(.Change_Up)}
			if c == 'L' {do_pitch(.Sinker)}
		}
	case .Pitch:
		if human_bats() {
			if c == 'A' {game.batter_key(g, .Bunt)}
			if c == 'S' {game.batter_key(g, .Steal)}
			if c == 'D' {game.batter_key(g, .Hit)}
		}
	case .Result, .Half_Over, .Over:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {proceed()}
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
	g := &app.g
	switch {
	case id >= ID_MODE && id < ID_MODE + len(Mode):
		start(Mode(id - ID_MODE))
	case id >= ID_PITCH + 1 && id <= ID_PITCH + 3:
		if g.phase == .Pitch_Wait && human_fields() {do_pitch(game.Pitch_Kind(id - ID_PITCH))}
	case id >= ID_SWING + 1 && id <= ID_SWING + 3:
		if human_bats() {game.batter_key(g, game.Swing(id - ID_SWING))}
	case id == ID_LEFT:
		app.touch_l = true
	case id == ID_RIGHT:
		app.touch_r = true
	case id == ID_NEXT:
		proceed()
	case id == ID_MENU:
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
	gfx.text_c(W / 2, 20, "A L L   S T A R   B A S E B A L L", GOLD, 1)
	gfx.text_c(W / 2, 44, "NINE INNINGS. THE FIELDING SIDE PITCHES:", TEXT)
	gfx.text_c(W / 2, 56, "J FASTBALL, K CHANGE-UP, L SINKER.", TEXT)
	gfx.text_c(W / 2, 74, "THE BATTER, AS THE BALL COMES: D HIT, A BUNT, S STEAL.", TEXT)
	gfx.text_c(W / 2, 92, "ON A HIT THE FIELDER RUNS FOR IT WITH THE ARROWS (HOLD).", TEXT)
	gfx.text_c(W / 2, 110, "A PITCH THAT GETS BY IS A STRIKEOUT. TIME THAT SWING.", DIM)
	labels := [Mode]string{.Two_Players = "1 TWO PLAYERS", .You_Visit = "2 YOU VISIT THE TRS-80", .You_Home = "3 THE TRS-80 VISITS YOU"}
	for m in Mode {
		gfx.button(W / 2 - 100, 140 + int(m) * 28, labels[m], ID_MODE + int(m), m == .Two_Players ? GOLD : TEXT, BTN)
	}
	gfx.text_c(W / 2, 236, fmt.tprintf("YOU VS THE TRS-80: %d WON, %d LOST", app.record[0], app.record[1]), DIM)
	gfx.text_c(W / 2, 320, "AFTER \"ALL STAR BASEBALL\" BY DAVID BOHLKE", DIM)
	gfx.text_c(W / 2, 332, "(SOFTSIDE, JULY 1979), WITH A COMPUTER MANAGER ADDED.", DIM)
}

cell :: proc(col, row: int) -> (int, int) {
	return col * CW, row * CH + 5
}

draw_game :: proc() {
	g := &app.g
	#partial switch g.phase {
	case .Half_Over, .Over:
		draw_scoreboard()
		draw_panel()
		return
	}
	trs80.draw(&g.scr, 0, 0, CW, CH, COLOURS[:], BG)
	bat := g.names[game.batting(g)]
	fld := g.names[game.fielding(g)]
	#partial switch g.phase {
	case .Fly, .Ground:
		x, y := cell(2, g.phase == .Fly ? 0 : 14)
		if human_fields() {
			gfx.text(x, y, "USE < AND > TO FIELD BALL : ( HOLD KEY DOWN )", DIM)
		} else {
			gfx.text(x, y, fmt.tprintf("%s IS FIELDING", fld), DIM)
		}
		x, y = cell(2, 5)
		gfx.text(x, y, g.msg[0], GOLD)
	case:
		// line 425 and 2100's words
		x, y := cell(0, 3)
		gfx.text(x, y, fmt.tprintf("OUTS %d", g.outs), TEXT)
		x, y = cell(0, 4)
		gfx.text(x, y, fmt.tprintf("RUNS %d", g.r), TEXT)
		x, y = cell(0, 7)
		gfx.text(x, y, "TEAM AT BAT", DIM)
		x, y = cell(3, 8)
		gfx.text(x, y, bat, GOLD)
		x, y = cell(48, 7)
		gfx.text(x, y, "FIELDING TEAM", DIM)
		x, y = cell(51, 8)
		gfx.text(x, y, fld, TEXT)
		x, y = cell(0, 0)
		gfx.text(x, y, fmt.tprintf("INNING %d %s", game.inning(g), game.batting(g) == 0 ? "TOP" : "BOTTOM"), DIM)
		x, y = cell(44, 0)
		gfx.text(x, y, fmt.tprintf("%s %d  %s %d", short(g.names[0]), game.total(g, 0), short(g.names[1]), game.total(g, 1)), TEXT)
		if g.phase == .Pitch_Wait {
			msg := human_fields() ? fmt.tprintf("%s: PITCH! J FAST, K CHANGE, L SINKER", fld) : fmt.tprintf("THE %s PITCHER LOOKS IN...", fld)
			gfx.text_c(W / 2, 12 * CH, msg, GOLD)
		} else if g.phase == .Pitch && human_bats() {
			gfx.text_c(W / 2, 12 * CH, fmt.tprintf("%s: D HIT, A BUNT, S STEAL", bat), GOLD)
		}
	}
	if g.phase == .Result {
		y := 11 * CH
		for m, i in g.msg {
			if m == "" {continue}
			w := gfx.text_width(m) + 16
			gfx.rect(W / 2 - w / 2, y - 3, w, 15, INK)
			gfx.text_c(W / 2, y, m, i == 2 && g.xx == 1 ? RED : GOLD)
			y += 16
		}
	}
	draw_panel()
}

short :: proc(s: string) -> string {
	return len(s) > 8 ? s[:8] : s
}

draw_panel :: proc() {
	g := &app.g
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x10201a)
	y := PANEL_Y + 14
	#partial switch g.phase {
	case .Pitch_Wait:
		if human_fields() {
			labels := [3]string{"J FASTBALL", "K CHANGE-UP", "L SINKER"}
			for i in 0 ..< 3 {gfx.button(8 + i * 130, y, labels[i], ID_PITCH + 1 + i, TEXT, BTN, 1)}
		}
	case .Pitch:
		if human_bats() {
			labels := [3]string{"D HIT", "A BUNT", "S STEAL"}
			ids := [3]int{ID_SWING + int(game.Swing.Hit), ID_SWING + int(game.Swing.Bunt), ID_SWING + int(game.Swing.Steal)}
			for i in 0 ..< 3 {gfx.button(8 + i * 130, y, labels[i], ids[i], i == 0 ? INK : TEXT, i == 0 ? GOLD : BTN, 1)}
		}
	case .Fly, .Ground:
		if human_fields() {
			gfx.button(8, y, "  <  ", ID_LEFT, TEXT, app.touch_l ? BTN_LIT : BTN, 2)
			gfx.button(W - 120, y, "  >  ", ID_RIGHT, TEXT, app.touch_r ? BTN_LIT : BTN, 2)
		}
	case .Result, .Half_Over:
		gfx.button(8, y, "GO ON (ENTER)", ID_NEXT, INK, GOLD)
	case .Over:
		gfx.button(8, y, "AGAIN (ENTER)", ID_NEXT, INK, GOLD)
	}
	gfx.button(W - 48, H - 26, "MENU", ID_MENU, DIM, BTN)
}

// Lines 8000 to 8470.
draw_scoreboard :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 8, "A L L   S T A R   B A S E B A L L", GOLD)
	last := g.half
	innings := max(9, (last + 1) / 2)
	first := max(1, innings - 8) // the last nine innings when it goes long
	gfx.text(8, 40, "INNING", DIM)
	for i in first ..= first + 8 {gfx.text(112 + (i - first) * 32, 40, fmt.tprintf("%d", i), DIM)}
	gfx.text(410, 40, "TOTAL", DIM)
	for team in 0 ..< 2 {
		y := 64 + team * 22
		gfx.text(8, y, short(g.names[team]), TEXT)
		for i in first ..= first + 8 {
			h := 2 * i - 1 + team
			if h <= last {gfx.text(112 + (i - first) * 32, y, fmt.tprintf("%d", g.runs[h]), TEXT)}
		}
		gfx.text(418, y, fmt.tprintf("%d", game.total(g, team)), GOLD)
	}
	// the box score
	gfx.text(8, 124, "BOX SCORE :", DIM)
	gfx.text(160, 124, "RUNS", DIM)
	gfx.text(230, 124, "HITS", DIM)
	gfx.text(300, 124, "ERRORS", DIM)
	gfx.text(390, 124, "HITTING %", DIM)
	for team in 0 ..< 2 {
		hits, ab, errs := 0, 0, 0
		for h := 1 + team; h <= last; h += 2 {
			hits += g.hits[h]
			ab += g.at_bats[h]
		}
		// errors against this team's fielding happen in the other team's halves
		for h := 2 - team; h <= last; h += 2 {errs += g.errors[h]}
		y := 146 + team * 20
		gfx.text(8, y, short(g.names[team]), TEXT)
		gfx.text(160, y, fmt.tprintf("%d", game.total(g, team)), TEXT)
		gfx.text(230, y, fmt.tprintf("%d", hits), TEXT)
		gfx.text(300, y, fmt.tprintf("%d", errs), TEXT)
		avg := ab > 0 ? f32(hits) / f32(ab) : 0
		gfx.text(390, y, fmt.tprintf(".%03d", int(avg * 1000 + 0.5)), TEXT)
	}
	if g.phase == .Over {
		v, h := game.total(g, 0), game.total(g, 1)
		w := v > h ? 0 : 1
		gfx.text_c(W / 2, 214, fmt.tprintf("%s WIN%s, %d TO %d", g.names[w], g.names[w] == "YOU" ? "" : "S", max(v, h), min(v, h)), GREEN, 1)
		if innings > 9 {gfx.text_c(W / 2, 232, fmt.tprintf("IN %d INNINGS", innings), DIM)}
	} else {
		gfx.text_c(W / 2, 214, fmt.tprintf("END OF THE %s OF INNING %d", g.half % 2 == 1 ? "TOP" : "BOTTOM", game.inning(g)), DIM)
	}
}
