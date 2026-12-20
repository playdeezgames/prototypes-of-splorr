#+build js
package main

// Tug of War's page: the listing's rope, centre mark and dotted lines on the TRS-80 screen, the
// keys to press at the top of each side, pads to tap for touch. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 480
CW :: 8
CH :: 24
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
	Countdown,
	Pulling,
	Won,
}

App :: struct {
	state:    State,
	opp:      game.Opponent,
	tug:      game.Tug,
	scr:      trs80.Screen,
	count:    f32,
	cpu_wait: f32,
	flash:    f32,
	t:        f32,
}

app: App

ID_OPP :: 1 // + opponent
ID_PLAY :: 10
ID_MENU :: 11
ID_PAD :: 20 // + side * 3 + key

main :: proc() {
	game.init(&app.tug, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.opp = .Hauler
}

name :: proc(side: int) -> string {
	if side == 1 && app.opp != .Friend {
		switch app.opp {
		case .Puller:
			return "PULLER"
		case .Hauler:
			return "HAULER"
		case .Champion:
			return "CHAMPION"
		case .Friend:
		}
	}
	return side == 0 ? "LEFT" : "RIGHT"
}

start :: proc() {
	if app.state == .Title {app.tug.wins = {}}
	game.new_tug(&app.tug)
	app.state = .Countdown
	app.count = 1.6
	gfx.tone(440, 90, .Square, 0.04)
}

cpu_delay :: proc() -> f32 {
	base := game.SPEED[app.opp] / 1000
	return base * (0.75 + 0.5 * f32(gfx.random()))
}

key :: proc(k: u8, by_computer := false) {
	if app.state != .Pulling {return}
	t := &app.tug
	if !by_computer && app.opp != .Friend && game.side_of(k) == 1 {return} // the right is the computer's
	moved := game.press(t, k)
	if moved >= 0 {
		gfx.tone(moved == 0 ? 330 : 392, 25, .Square, 0.035)
	}
	if t.winner >= 0 {
		app.state = .Won
		app.flash = 0
		good := app.opp == .Friend || t.winner == 0
		if good {
			gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
		} else {
			gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
		}
	}
	// both keys are new: the computer must read its key again
	if app.opp != .Friend {app.cpu_wait = max(app.cpu_wait, cpu_delay() * 0.6)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.flash += d
	switch app.state {
	case .Countdown:
		app.count -= d
		if app.count <= 0 {
			app.state = .Pulling
			app.cpu_wait = cpu_delay()
			gfx.tone(880, 140, .Square, 0.05)
		}
	case .Pulling:
		if app.opp != .Friend {
			app.cpu_wait -= d
			if app.cpu_wait <= 0 {
				app.cpu_wait = cpu_delay()
				key(game.computer_key(&app.tug, app.opp, 1), true)
			}
		}
	case .Title, .Won:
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
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	switch app.state {
	case .Title:
		switch c {
		case '1':
			app.opp = .Puller
		case '2':
			app.opp = .Hauler
		case '3':
			app.opp = .Champion
		case '4':
			app.opp = .Friend
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		}
	case .Won:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
	case .Pulling:
		if c >= 'A' && c <= 'Z' {key(u8(c))}
	case .Countdown:
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_OPP && id < ID_OPP + len(game.Opponent):
		app.opp = game.Opponent(id - ID_OPP)
	case id == ID_PLAY:
		start()
	case id == ID_MENU:
		app.state = .Title
	case id >= ID_PAD && id < ID_PAD + 6:
		i := id - ID_PAD
		keys := i < 3 ? game.LEFT_KEYS : game.RIGHT_KEYS
		key(keys[i % 3])
	}
}

// ---- drawing ----

p :: proc(pos: int, s: string, tint: u8 = 0) {
	trs80.print_at(&app.scr, pos, s, false, tint)
}

// Lines 40 to 65 and 200, drawn from the tug as it stands.
build_field :: proc() {
	s := &app.scr
	t := &app.tug
	trs80.cls(s)
	for x in 0 ..< 128 {trs80.set(s, x, 23)}
	for y := 0; y <= 47; y += 2 {
		trs80.set(s, game.LEFT_LINE, y, 1)
		trs80.set(s, game.RIGHT_LINE, y, 1)
	}
	trs80.reset(s, t.w, 23)
	if app.state == .Pulling {
		p(8, string([]u8{t.key[0]}), 1)
		p(55, string([]u8{t.key[1]}), 1)
	}
	p(906, name(0))
	p(939, name(1))
	p(64 * 15 + 10, fmt.tprintf("TUGS %d", t.wins[0]), 0)
	p(64 * 15 + 43, fmt.tprintf("TUGS %d", t.wins[1]), 0)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	build_field()
	trs80.draw(&app.scr, 0, 0, CW, CH, COLOURS[:], BG)
	t := &app.tug
	// the keys to press, big, under the place the listing prints them
	if app.state == .Pulling {
		gfx.text_c(8 * CW + 4, 36, string([]u8{t.key[0]}), GOLD, 4)
		gfx.text_c(55 * CW + 4, 36, string([]u8{t.key[1]}), GOLD, 4)
	}
	if app.state == .Countdown {
		gfx.text_c(W / 2, 40, "READY...", TEXT, 2)
	}
	if app.state == .Won {
		col := u32(app.opp == .Friend || t.winner == 0 ? GREEN : RED)
		msg := fmt.tprintf("%s, YOU'RE THE WINNER!!!", name(t.winner))
		if app.opp != .Friend && t.winner == 0 {msg = "YOU'RE THE WINNER!!!"}
		if app.opp != .Friend && t.winner == 1 {msg = fmt.tprintf("%s WINS THE TUG", name(1))}
		if int(app.flash * 4) % 2 == 0 || app.flash > 2 {gfx.text_c(W / 2, 220, msg, col, 2)}
		gfx.text_c(W / 2, 250, fmt.tprintf("%s HAS WON %d TUGS OF WAR AND %s HAS WON %d", name(0), t.wins[0], name(1), t.wins[1]), DIM)
	}
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
	y := PANEL_Y + 10
	if app.state == .Won {
		gfx.button(W / 2 - 104, y + 24, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
		gfx.button(W / 2 + 120, y + 24, "MENU", ID_MENU, TEXT, BTN)
		return
	}
	pads :: proc(side: int, x0, y: int) {
		keys := side == 0 ? game.LEFT_KEYS : game.RIGHT_KEYS
		for i in 0 ..< 3 {
			x := x0 + i * 76
			lit := app.state == .Pulling && keys[i] == app.tug.key[side]
			gfx.rect(x, y, 68, 72, lit ? GOLD : BTN)
			gfx.frame(x, y, 68, 72, DIM)
			gfx.text_c(x + 34, y + 20, string([]u8{keys[i]}), lit ? INK : TEXT, 4)
			gfx.zone(x, y, 68, 72, ID_PAD + side * 3 + i)
		}
	}
	pads(0, 8, y)
	if app.opp == .Friend {
		pads(1, W - 8 - 3 * 76 + 8, y)
	} else {
		gfx.text_c(3 * W / 4, y + 30, fmt.tprintf("%s PULLS", name(1)), DIM, 2)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "TUG OF WAR", GOLD, 3)
	lines := [?]string {
		"THE OBJECT IS TO PULL THE CENTER MARK ON THE ROPE",
		"OVER THE DOTTED LINE. THE KEY TO PRESS IS SHOWN AT",
		"THE TOP OF YOUR SIDE OF THE SCREEN.",
		"",
		"THE LEFT PLAYER HITS Q, W OR E AS SHOWN; THE RIGHT",
		"PLAYER HITS P, O OR I. THE FASTER PLAYER WINS.",
		"",
		"IF YOU PRESS THE WRONG KEY (THE BOARD SAYS 'Q' BUT",
		"YOU PRESS 'E') THE OTHER PLAYER IS AWARDED THE TUG.",
	}
	for l, i in lines {gfx.text(20, 64 + i * 13, l, TEXT)}
	gfx.text(20, 200, "THE RIGHT SIDE", DIM)
	names := [game.Opponent]string {
		.Puller   = "1 PULLER",
		.Hauler   = "2 HAULER",
		.Champion = "3 CHAMPION",
		.Friend   = "4 A FRIEND",
	}
	order := [4]game.Opponent{.Puller, .Hauler, .Champion, .Friend}
	x := 20
	for o in order {
		lit := app.opp == o
		x += gfx.button(x, 216, names[o], ID_OPP + int(o), lit ? INK : TEXT, lit ? GOLD : BTN, 1) + 10
	}
	gfx.text(20, 244, app.opp == .Friend ? "TWO AT ONE KEYBOARD (OR ONE SCREEN)." : "THE COMPUTER PULLS FOR THE RIGHT; YOU HAVE Q, W, E.", DIM)
	gfx.button(W / 2 - 84, 290, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 420, "AFTER \"TUG O' WAR\" BY J. R. DUCHEK", DIM)
	gfx.text_c(W / 2, 434, "(SOFTSIDE, OCTOBER 1979).", DIM)
}
