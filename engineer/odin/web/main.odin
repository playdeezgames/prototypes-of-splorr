#+build js
package main

// Engineer's page: the canyon, beams and inspector on a TRS-80 screen, the listing's prompts on
// its bottom lines, arrow keys and 1 to 3 (or taps), players taking turns. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 448
CW :: 8
CH :: 24
PANEL_Y :: trs80.ROWS * CH

BG :: 0x07090c
TEXT :: 0xe4ece8
DIM :: 0x74808a
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
ROCK :: 0x8a7a64
STEEL :: 0xb8d0e0
BTN :: 0x1a2430
INK :: 0x07090c

// tints: 0 text, 1 rock, 2 beam, 3 inspector, 4 guide, 5 red text
COLOURS := [6]u32{TEXT, ROCK, STEEL, GOLD, GREEN, RED}

Screen :: enum {
	Title,
	Build,
	Scores,
}

App :: struct {
	screen:   Screen,
	g:        game.Game,
	scr:      trs80.Screen,
	players:  int,
	cur:      int,
	days:     [game.MAX_PLAYERS]int, // 0 = not built yet, -1 = gave up
	msg:      string,
	msg_tint: u8,
	walk:     f32,
	t:        f32,
	record:   int,
	beaten:   bool,
}

app: App

ID_LEFT :: 1
ID_DOWN :: 2
ID_RIGHT :: 3
ID_DIR :: 10 // + 1..3
ID_GIVE_UP :: 20
ID_MENU :: 21
ID_PLAYERS :: 22
ID_START :: 23
ID_NEXT :: 24

main :: proc() {
	app.players = 1
	buf: [16]u8
	if v, ok := gfx.store_get("record", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.record = n}
	}
}

set_msg :: proc(s: string, tint: u8 = 0) {
	delete(app.msg)
	app.msg = strings.clone(s)
	app.msg_tint = tint
}

begin :: proc() {
	app.days = {}
	app.cur = 0
	app.beaten = false
	build()
}

build :: proc() {
	game.init(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.screen = .Build
	guide_msg()
}

guide_msg :: proc() {
	set_msg("MOVE GUIDE:  <- =LEFT  -> =RIGHT  V =DOWN")
}

move :: proc(mv: game.Move) {
	if game.move_guide(&app.g, mv) {
		set_msg("PRESS DIRECTION TO SET BEAM ( 1-3 )", 0)
		gfx.tone(520, 40, .Triangle, 0.04)
	} else {
		gfx.tone(1400, 8, .Square, 0.02)
	}
}

set :: proc(d: game.Dir) {
	switch game.set_beam(&app.g, d) {
	case .Set:
		set_msg("INSPECTION . . .", 3)
		for i in 0 ..< 3 {gfx.noise(30, 0.08, f32(i) * 90)}
		app.walk = 0
	case .Above_Inspector:
		set_msg("STICK MUST START BELOW INSPECTOR", 5)
		gfx.tone(160, 200, .Square, 0.04)
	case .Unsupported:
		set_msg("THE RIGHT END OF THE BEAM MUST BE SUPPORTED !", 5)
		gfx.noise(200, 0.1)
		gfx.tone(110, 300, .Square, 0.04, 60)
	case .Not_Now:
	}
}

finish :: proc(days: int) {
	app.days[app.cur] = days
	if days > 0 && (app.record == 0 || days < app.record) {
		app.record = days
		app.beaten = true
		gfx.store_set("record", fmt.tprintf("%d", days))
	}
}

next_player :: proc() {
	if app.cur + 1 < app.players {
		app.cur += 1
		build()
	} else {
		app.screen = .Scores
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.screen == .Build && g.phase == .Inspecting {
		app.walk += d * 24
		for app.walk >= 1 {
			app.walk -= 1
			if !game.inspect_step(g) {
				if g.phase == .Done {
					finish(g.day)
					set_msg("YOU'VE FINISHED !", 4)
					for i in 0 ..< 5 {gfx.tone(392 + f32(i) * 98, 140, .Square, 0.05, f32(i) * 150)}
				} else {
					guide_msg()
				}
				break
			}
			if app.walk < 1 {gfx.tone(90, 6, .Square, 0.015)}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	g := &app.g
	switch app.screen {
	case .Title:
		switch c {
		case '1' ..= '4':
			app.players = c - '0'
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			begin()
		}
	case .Scores:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {app.screen = .Title}
	case .Build:
		if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
		#partial switch g.phase {
		case .Guide:
			switch c {
			case gfx.KEY_LEFT: move(.Left)
			case gfx.KEY_RIGHT: move(.Right)
			case gfx.KEY_DOWN: move(.Down)
			}
		case .Choose:
			if c >= '1' && c <= '3' {set(game.Dir(c - '0'))}
		case .Done, .Given_Up:
			if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {next_player()}
		}
		if c == 'G' && (g.phase == .Guide || g.phase == .Choose) {give_up()}
	}
}

give_up :: proc() {
	game.give_up(&app.g)
	finish(-1)
	set_msg("BOXED IN: YOU GIVE UP AND FORFEIT THE GAME", 5)
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	g := &app.g
	switch {
	case id == ID_PLAYERS:
		app.players = app.players % game.MAX_PLAYERS + 1
	case id == ID_START:
		begin()
	case id == ID_LEFT:
		move(.Left)
	case id == ID_RIGHT:
		move(.Right)
	case id == ID_DOWN:
		move(.Down)
	case id > ID_DIR && id <= ID_DIR + 3:
		set(game.Dir(id - ID_DIR))
	case id == ID_GIVE_UP:
		if g.phase == .Guide || g.phase == .Choose {give_up()}
	case id == ID_NEXT:
		if app.screen == .Scores {app.screen = .Title} else {next_player()}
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
	case .Build:
		draw_build()
	case .Scores:
		draw_scores()
	}
}

draw_build :: proc() {
	g := &app.g
	s := &app.scr
	trs80.cls(s)
	for k in game.Kind {
		if k == .Empty {continue}
		for y in 0 ..< game.GH {
			for x in 0 ..< game.GW {
				if g.px[y][x] == k {trs80.set(s, x, y, u8(k))}
			}
		}
	}
	if (g.phase == .Guide && int(app.t * 4) % 2 == 0) || g.phase == .Choose {
		trs80.set(s, g.m, g.n, 4)
		trs80.set(s, g.m + 1, g.n, 4)
	}
	trs80.print_at(s, 25, "E N G I N E E R")
	trs80.print_at(s, 832, fmt.tprintf("DAY %d", g.day))
	if app.players > 1 {trs80.print_at(s, 896, fmt.tprintf("PLAYER %d", app.cur + 1), false, 3)}
	trs80.print_at(s, 960, app.msg, false, app.msg_tint)
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e141a)
	by := PANEL_Y + 18
	#partial switch g.phase {
	case .Guide:
		gfx.button(8, by, "< LEFT", ID_LEFT, TEXT, BTN, 2)
		gfx.button(140, by, "V DOWN", ID_DOWN, TEXT, BTN, 2)
		gfx.button(272, by, "RIGHT >", ID_RIGHT, TEXT, BTN, 2)
		gfx.button(W - 150, PANEL_Y + 4, "G GIVE UP", ID_GIVE_UP, DIM, BTN)
	case .Choose:
		gfx.button(8, by, "1 POST", ID_DIR + 1, INK, GOLD, 2)
		gfx.button(140, by, "2 RISE", ID_DIR + 2, INK, GOLD, 2)
		gfx.button(272, by, "3 FLAT", ID_DIR + 3, INK, GOLD, 2)
		gfx.button(W - 150, PANEL_Y + 4, "G GIVE UP", ID_GIVE_UP, DIM, BTN)
	case .Inspecting:
		gfx.text(8, by + 8, "THE INSPECTOR WALKS THE WORK...", DIM)
	case .Done, .Given_Up:
		label := app.cur + 1 < app.players ? "NEXT PLAYER (ENTER)" : "SCORES (ENTER)"
		gfx.button(8, by, label, ID_NEXT, INK, GOLD)
		if g.phase == .Done {gfx.text(220, by + 4, fmt.tprintf("BUILT IN %d DAYS", g.day), GREEN)}
	}
	gfx.button(W - 52, PANEL_Y + 4, "MENU", ID_MENU, DIM, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 16, "E N G I N E E R", GOLD, 2)
	lines := [?]string {
		"TO BECOME AN ENGINEER, YOU MUST CONSTRUCT A TRESTLE BRIDGE",
		"CONNECTING THE TWO BLOCKS AT THE TOP OF THE SCREEN. THIS",
		"IS DONE BY PLACING BEAMS IN ACCORDANCE WITH THE INSPECTOR'S",
		"SPECIFICATIONS. JUST MOVE THE BLINKING GUIDE TO THE POSITION",
		"YOU WISH TO PLACE THE BEAM. THEN ENTER THE DIRECTION YOU WANT",
		"TO SET THE BEAM. YOUR STARTING POSITION MUST BE BELOW THE",
		"INSPECTOR'S FEET. SEVERAL PLAYERS MAY COMPETE TO SEE WHO CAN",
		"CONSTRUCT THE BRIDGE IN THE FEWEST DAYS.",
	}
	for l, i in lines {gfx.text_c(W / 2, 52 + i * 14, l, TEXT)}
	gfx.text_c(W / 2, 176, "THE RIGHT END OF A BEAM MUST BE SUPPORTED (A POST NEEDS NONE).", DIM)
	gfx.text_c(W / 2, 190, "ARROWS MOVE THE GUIDE; WHEN IT MEETS SOMETHING, 1 POST,", DIM)
	gfx.text_c(W / 2, 204, "2 UP AND RIGHT, 3 RIGHT. BOXED IN? G GIVES UP.", DIM)
	gfx.text(150, 240, "PLAYERS", DIM)
	gfx.button(230, 236, fmt.tprintf("%d (1-4)", app.players), ID_PLAYERS, TEXT, BTN)
	gfx.text_c(W / 2, 270, app.record > 0 ? fmt.tprintf("FEWEST DAYS ON RECORD: %d", app.record) : "NO BRIDGE BUILT YET", TEXT)
	gfx.button(W / 2 - 50, 300, "BUILD (ENTER)", ID_START, INK, GOLD)
	gfx.text_c(W / 2, 380, "AFTER DAVID BOHLKE'S ENGINEER (SOFTSIDE, SEPTEMBER 1979).", DIM)
	gfx.text_c(W / 2, 394, "HIS CANYON, BEAMS AND INSPECTOR, TESTED POINT BY POINT.", DIM)
}

draw_scores :: proc() {
	gfx.text_c(W / 2, 30, "E N G I N E E R", GOLD, 2)
	best := 0
	for i in 0 ..< app.players {
		d := app.days[i]
		if d > 0 && (best == 0 || d < best) {best = d}
	}
	for i in 0 ..< app.players {
		d := app.days[i]
		line := d > 0 ? fmt.tprintf("PLAYER %d: %d DAYS", i + 1, d) : fmt.tprintf("PLAYER %d: GAVE UP", i + 1)
		gfx.text_c(W / 2, 90 + i * 22, line, d > 0 && d == best ? GREEN : TEXT)
	}
	if app.beaten {gfx.text_c(W / 2, 200, fmt.tprintf("A NEW RECORD: %d DAYS", app.record), GREEN, 2)}
	gfx.button(W / 2 - 60, 300, "AGAIN (ENTER)", ID_NEXT, INK, GOLD)
}
