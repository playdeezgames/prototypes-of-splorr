#+build js
package main

// Reaction's page: the listing's 32-character screen (CHR$(23)), its prompts and GO!!, taps for
// touch (anywhere for the timed reaction, the left or right half for the competition). Rules
// are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 384
CW :: 16 // a wide character
CH :: 20
PANEL_Y :: trs80.ROWS * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x182420
INK :: 0x060a08

COLOURS := [4]u32{TEXT, GOLD, RED, GREEN}

State :: enum {
	Title,
	Ready, // PRESS ENTER TO START
	Waiting,
	Go,
	Result,
}

App :: struct {
	state:    State,
	mode:     game.Mode,
	rng:      game.Rng,
	scr:      trs80.Screen,
	go_at:    f64, // when GO!! shows (ms)
	shown_at: f64,
	hist:     game.History,
	wins:     [2]int,
	t:        f32,
}

app: App

ID_TIMED :: 1
ID_RACE :: 2
ID_START :: 3
ID_MENU :: 4
ID_LEFT :: 5
ID_RIGHT :: 6
ID_ANY :: 7

main :: proc() {
	game.seed(&app.rng, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.scr.wide = true
	buf: [64]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok && n > 0 {app.hist.best = n}
	}
	for i in 0 ..< len(app.hist.last) {
		if v, ok := gfx.store_get(fmt.tprintf("last%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok && n > 0 {
				app.hist.last[i] = n
				app.hist.count = i + 1
			}
		}
	}
	title()
}

save :: proc() {
	gfx.store_set("best", fmt.tprintf("%d", app.hist.best))
	for i in 0 ..< app.hist.count {
		gfx.store_set(fmt.tprintf("last%d", i), fmt.tprintf("%d", app.hist.last[i]))
	}
}

p :: proc(pos: int, s: string, tint: u8 = 0) {
	trs80.print_at(&app.scr, pos, s, false, tint)
}

// Line 5's question.
title :: proc() {
	app.state = .Title
	trs80.cls(&app.scr)
	p(64 * 1, "REACTION TIME.")
	p(64 * 3, "ENTER A 1 FOR TIMED REACTION OR")
	p(64 * 4, "A 2 FOR COMPETITION?")
	if app.hist.best > 0 {
		buf: [8]u8
		p(64 * 8, fmt.tprintf("BEST    %s SECONDS", game.format(app.hist.best, buf[:])), 1)
		p(64 * 9, fmt.tprintf("LAST %d  %s SECONDS AVERAGE", app.hist.count, game.format(game.average(&app.hist), buf[:])), 0)
	}
	p(64 * 13, "AFTER \"REACTION TIME\" BY", 0)
	p(64 * 14, "CHRIS FREUND (SOFTSIDE,", 0)
	p(64 * 15, "OCTOBER 1979)", 0)
}

choose :: proc(m: game.Mode) {
	app.mode = m
	if m == .Race {app.wins = {}}
	ready()
}

// Lines 6 and 7.
ready :: proc() {
	app.state = .Ready
	trs80.cls(&app.scr)
	if app.mode == .Race {
		p(64 * 1, "ONE PLAYER TAKE THE 'Z' KEY AND")
		p(64 * 2, "THE OTHER THE '/' KEY")
		p(64 * 4, fmt.tprintf("LEFT (Z) %d    RIGHT (/) %d", app.wins[0], app.wins[1]), 1)
	} else {
		p(64 * 1, "WHEN GO!! APPEARS, PRESS ANY KEY")
	}
	p(64 * 7, "PRESS ENTER TO START")
}

// Line 10: the screen clears and the hidden wait begins.
begin :: proc() {
	trs80.cls(&app.scr)
	app.state = .Waiting
	app.go_at = gfx.now_ms() + game.wait_ms(&app.rng)
}

too_early :: proc(side: int) {
	app.state = .Result
	trs80.cls(&app.scr)
	who := ""
	if app.mode == .Race && side >= 0 {who = side == 0 ? "LEFT PLAYER, " : "RIGHT PLAYER, "}
	p(64 * 2, fmt.tprintf("%sYOU PRESSED TOO EARLY", who), 2)
	p(64 * 7, "PRESS ENTER")
	gfx.tone(160, 200, .Square, 0.05)
}

show_go :: proc() {
	app.state = .Go
	app.shown_at = gfx.now_ms()
	p(64 * 0, "GO!!", 1)
	gfx.tone(880, 90, .Square, 0.05)
}

stop_timed :: proc() {
	ms := gfx.now_ms() - app.shown_at
	turns := game.turns_for(ms)
	hs := game.hundredths(turns)
	buf: [8]u8
	p(64 * 2, fmt.tprintf("REACTION TIME: %s SECONDS", game.format(hs, buf[:])))
	if !game.timed_out(ms) {
		was := app.hist.best
		game.record(&app.hist, hs)
		save()
		if was == 0 || hs < was {
			p(64 * 4, "A NEW BEST!", 3)
			gfx.tone(523, 90, .Square, 0.04); gfx.tone(784, 180, .Square, 0.04, 100)
		} else {
			p(64 * 4, fmt.tprintf("BEST %s  AVERAGE %s", game.format(app.hist.best, buf[:]), game.format(game.average(&app.hist), buf[4:])), 0)
		}
	}
	p(64 * 7, "PRESS ENTER")
	app.state = .Result
}

race_won :: proc(side: int) {
	app.wins[side] += 1
	p(64 * 2, side == 0 ? "THE LEFT PLAYER WON" : "THE RIGHT PLAYER WON", 3)
	p(64 * 4, fmt.tprintf("LEFT (Z) %d    RIGHT (/) %d", app.wins[0], app.wins[1]), 1)
	p(64 * 7, "PRESS ENTER")
	gfx.tone(side == 0 ? 523 : 659, 160, .Square, 0.05)
	app.state = .Result
}

// A key or a tap: side is 0 or 1 for the competition's keys or halves, -1 for anything else.
press :: proc(side: int) {
	switch app.state {
	case .Title, .Ready, .Result:
	case .Waiting:
		too_early(side)
	case .Go:
		if app.mode == .Timed {
			stop_timed()
		} else if side >= 0 {
			race_won(side)
		}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	if app.state == .Waiting && gfx.now_ms() >= app.go_at {show_go()}
	if app.state == .Go && app.mode == .Timed && game.timed_out(gfx.now_ms() - app.shown_at) {stop_timed()}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {title(); return}
	switch app.state {
	case .Title:
		if c == '1' {choose(.Timed)}
		if c == '2' {choose(.Race)}
	case .Ready, .Result:
		if c == gfx.KEY_ENTER {
			if app.state == .Result {ready()}
			begin()
		}
	case .Waiting, .Go:
		press(app.mode == .Race ? game.race_side(c) : -1)
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch id {
	case ID_TIMED:
		choose(.Timed)
	case ID_RACE:
		choose(.Race)
	case ID_START:
		if app.state == .Result {ready()}
		begin()
	case ID_MENU:
		title()
	case ID_LEFT:
		press(0)
	case ID_RIGHT:
		press(1)
	case ID_ANY:
		press(-1)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	trs80.draw(&app.scr, 0, 0, CW, CH, COLOURS[:], BG, 2)
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
	y := PANEL_Y + 12
	switch app.state {
	case .Title:
		gfx.button(64, y, "1 TIMED REACTION", ID_TIMED, INK, GOLD, 2)
		gfx.button(64, y + 28, "2 COMPETITION", ID_RACE, TEXT, BTN, 2)
	case .Ready, .Result:
		gfx.button(W / 2 - 92, y + 8, "START (ENTER)", ID_START, INK, GOLD, 2)
		gfx.button(W - 72, y + 8, "MENU", ID_MENU, TEXT, BTN)
	case .Waiting, .Go:
		if app.mode == .Race {
			gfx.zone(0, 0, W / 2, H, ID_LEFT)
			gfx.zone(W / 2, 0, W / 2, H, ID_RIGHT)
			gfx.rect(0, PANEL_Y, W / 2 - 2, H - PANEL_Y, BTN)
			gfx.rect(W / 2 + 2, PANEL_Y, W / 2 - 2, H - PANEL_Y, BTN)
			gfx.text_c(W / 4, y + 12, "Z  (TAP HERE)", DIM, 2)
			gfx.text_c(3 * W / 4, y + 12, "/  (TAP HERE)", DIM, 2)
		} else {
			gfx.zone(0, 0, W, H, ID_ANY)
			gfx.text_c(W / 2, y + 12, "ANY KEY, OR TAP", DIM, 2)
		}
	}
}
