#+build js
package main

// Five Alike's page: the dice in block graphics, the score card, keys and taps, computer players.
// Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 384

BG :: 0x0c1410
FELT :: 0x14281c
TEXT :: 0xeaf0e6
DIM :: 0x84968a
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x1e3428
BTN_LIT :: 0x2e5040
INK :: 0x0c1410

// Lines 6010 to 6120: each die, a top row and a bottom row of six graphics characters.
DICE := [6][2][6]u8 {
	{{191, 191, 159, 175, 191, 191}, {143, 143, 143, 143, 143, 143}},
	{{191, 191, 191, 191, 179, 191}, {143, 140, 143, 143, 143, 143}},
	{{191, 191, 159, 175, 179, 191}, {143, 140, 143, 143, 143, 143}},
	{{191, 179, 191, 191, 179, 191}, {143, 140, 143, 143, 140, 143}},
	{{191, 179, 159, 175, 179, 191}, {143, 140, 143, 143, 140, 143}},
	{{191, 179, 183, 187, 179, 191}, {143, 140, 141, 142, 140, 143}},
}

Screen :: enum {
	Setup,
	Game,
	Over,
}

App :: struct {
	screen:   Screen,
	g:        game.Game,
	n:        int,
	computer: [game.MAX_PLAYERS]bool,
	names:    [game.MAX_PLAYERS]string,
	mark:     [5]bool, // dice picked to re-roll
	scoring:  bool, // E pressed: keys now name boxes
	msg:      string,
	msg_col:  u32,
	wait:     f32, // before the computer's next decision
	t:        f32,
	record:   int,
	record_by: string,
	beaten:   bool,
}

app: App

ID_N :: 1
ID_WHO :: 10 // + player
ID_START :: 30
ID_DIE :: 40 // + die
ID_ROLL :: 50
ID_SCORE :: 51
ID_BOX :: 60 // + box
ID_AGAIN :: 80
ID_MENU :: 81

main :: proc() {
	app.n = 2
	app.computer[1] = true
	app.record = game.RECORD
	app.record_by = strings.clone(game.RECORD_BY)
	buf: [64]u8
	if v, ok := gfx.store_get("record", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.record = n}
	}
	if v, ok := gfx.store_get("record_by", buf[:]); ok && len(v) > 0 {app.record_by = strings.clone(v)}
}

set_msg :: proc(s: string, col: u32 = TEXT) {
	delete(app.msg)
	app.msg = strings.clone(s)
	app.msg_col = col
}

player_name :: proc(i: int) -> string {
	return app.computer[i] ? fmt.tprintf("COMPUTER %d", i + 1) : fmt.tprintf("PLAYER %d", i + 1)
}

start :: proc() {
	for i in 0 ..< app.n {
		delete(app.names[i])
		app.names[i] = strings.clone(player_name(i))
	}
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	comp := app.computer
	game.init(&app.g, app.names[:app.n], comp[:app.n], seed)
	app.screen = .Game
	app.beaten = false
	new_turn()
	rattle()
}

new_turn :: proc() {
	app.mark = {}
	app.scoring = false
	app.wait = 1.0
	set_msg("THIS IS YOUR FIRST ROLL", GOLD)
}

rattle :: proc() {
	for i in 0 ..< 5 {gfx.noise(25, 0.05, f32(i) * 45)}
}

cur :: proc() -> ^game.Player {
	return &app.g.p[app.g.cur]
}

roll :: proc() {
	g := &app.g
	if !game.can_reroll(g) {
		set_msg("THAT WAS YOUR LAST ROLL: SCORE IT", RED)
		return
	}
	any := false
	for m in app.mark {any ||= m}
	if !any {
		set_msg("PICK THE DICE TO RE-ROLL FIRST (1 TO 5 OR TAP)", RED)
		return
	}
	for i in 0 ..< 5 {g.held[i] = !app.mark[i]}
	game.reroll(g)
	app.mark = {}
	rattle()
	set_msg(g.roll == game.ROLLS ? "LAST ROLL: SCORE IT" : "RE-ROLL SOME, OR SCORE IT (E)", TEXT)
}

score :: proc(b: game.Box) {
	g := &app.g
	who := g.cur
	v := game.score(g, b)
	switch v {
	case .Already:
		set_msg("? ? ? ?  YOU'VE SCORED THAT ONE BEFORE ! !  TRY AGAIN ? ? ? ?", RED)
		gfx.tone(160, 160, .Square, 0.04)
		return
	case .Refused:
		set_msg("THAT WON'T GO IN FIVE ALIKE", RED)
		gfx.tone(160, 160, .Square, 0.04)
		return
	case .Extra_Turn:
		set_msg("YOU JUST HAD A DOUBLE FIVE ALIKE, YOU GET ANOTHER TURN", GREEN)
		gfx.tone(523, 100, .Square, 0.05); gfx.tone(659, 100, .Square, 0.05, 110); gfx.tone(784, 100, .Square, 0.05, 220); gfx.tone(1046, 300, .Square, 0.05, 330)
		app.mark = {}
		app.scoring = false
		app.wait = 1.6
		rattle()
		return
	case .Scored:
		gfx.tone(784, 80, .Triangle, 0.05)
		if b == .Five_Alike {gfx.tone(1046, 300, .Square, 0.05, 90)}
	case .Scratched:
		gfx.tone(220, 120, .Triangle, 0.05)
	}
	last := fmt.tprintf("%s: %s %s", app.names[who], game.BOX_NAMES[b], v == .Scratched ? "**" : fmt.tprintf("%d", g.p[who].box[b]))
	if g.over {
		finish()
		return
	}
	new_turn()
	set_msg(last, DIM)
	rattle()
}

finish :: proc() {
	g := &app.g
	app.screen = .Over
	best := 0
	for i in 0 ..< g.n {best = max(best, game.total(&g.p[i]))}
	if best > app.record {
		app.beaten = true
		for i in 0 ..< g.n {
			if game.total(&g.p[i]) == best {
				app.record = best
				delete(app.record_by)
				app.record_by = strings.clone(app.names[i])
				break
			}
		}
		gfx.store_set("record", fmt.tprintf("%d", app.record))
		gfx.store_set("record_by", app.record_by)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.screen == .Game && !g.over && cur().computer {
		app.wait -= d
		if app.wait <= 0 {
			hold, again, box := game.computer_choice(g)
			if again {
				for i in 0 ..< 5 {app.mark[i] = !hold[i]}
				roll()
				app.wait = 1.1
			} else {
				who := g.cur
				score(box)
				if !g.over && app.screen == .Game && g.cur != who {set_msg(fmt.tprintf("%s SCORED %s", app.names[who], game.BOX_NAMES[box]), DIM)}
				app.wait = 1.2
			}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

human_turn :: proc() -> bool {
	return app.screen == .Game && !app.g.over && !cur().computer
}

key_box :: proc(c: int) -> (game.Box, bool) {
	for b in game.Box {if int(game.BOX_KEYS[b]) == c {return b, true}}
	return .Aces, false
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	switch app.screen {
	case .Setup:
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			start()
		case '1' ..= '9':
			app.n = c - '0'
		}
	case .Over:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {app.screen = .Setup}
	case .Game:
		if c == gfx.KEY_ESCAPE {
			if app.scoring {app.scoring = false} else {app.screen = .Setup}
			return
		}
		if !human_turn() {return}
		if !app.scoring {
			switch c {
			case '1' ..= '5':
				if game.can_reroll(&app.g) {app.mark[c - '1'] = !app.mark[c - '1']}
			case 'R', gfx.KEY_ENTER, gfx.KEY_SPACE:
				roll()
			case 'E':
				app.scoring = true
				set_msg("S C O R E  IT: 1-8, F, S, L, Y OR C (ESC TO GO BACK)", GOLD)
			case:
				// the letter boxes need no E
				if c != 'E' && (c < '1' || c > '9') {
					if b, ok := key_box(c); ok {score(b)}
				}
			}
		} else {
			if b, ok := key_box(c); ok {score(b)}
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_N:
		app.n = app.n % game.MAX_PLAYERS + 1
	case id >= ID_WHO && id < ID_WHO + game.MAX_PLAYERS:
		app.computer[id - ID_WHO] = !app.computer[id - ID_WHO]
	case id == ID_START:
		start()
	case id == ID_AGAIN:
		app.screen = .Setup
	case id == ID_MENU:
		app.screen = .Setup
	case !human_turn():
	case id >= ID_DIE && id < ID_DIE + 5:
		if game.can_reroll(&app.g) {app.mark[id - ID_DIE] = !app.mark[id - ID_DIE]}
	case id == ID_ROLL:
		roll()
	case id >= ID_BOX && id < ID_BOX + game.BOXES:
		score(game.Box(id - ID_BOX))
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Setup:
		draw_setup()
	case .Game:
		draw_game()
	case .Over:
		draw_over()
	}
}

draw_die :: proc(x, y, face: int, dim: bool) {
	// a graphics pixel is 4 by 6 here, as on a 64-column screen
	PX :: 5
	PY :: 7
	col := dim ? u32(0x6a7a70) : u32(0xf4f0e4)
	for row in 0 ..< 2 {
		for c in 0 ..< 6 {
			code := DICE[face - 1][row][c] - 128
			for k in 0 ..< 6 {
				if code & (1 << uint(k)) == 0 {continue}
				gfx.rect(x + (c * 2 + k % 2) * PX, y + (row * 3 + k / 2) * PY, PX, PY, col)
			}
		}
	}
}

draw_setup :: proc() {
	gfx.text_c(W / 2, 16, "F I V E   A L I K E", GOLD, 2)
	gfx.text_c(W / 2, 44, "FIVE DICE, THREE ROLLS A TURN, THIRTEEN BOXES TO FILL.", TEXT)
	gfx.text_c(W / 2, 56, "UP TO NINE PLAYERS, ANY OF THEM THE COMPUTER.", TEXT)
	gfx.text(40, 82, "HOW MANY PLAYERS", DIM)
	gfx.button(180, 78, fmt.tprintf("%d (1-9)", app.n), ID_N, TEXT, BTN)
	for i in 0 ..< app.n {
		col := i % 3
		row := i / 3
		gfx.button(40 + col * 150, 108 + row * 26, player_name(i), ID_WHO + i, app.computer[i] ? GOLD : TEXT, BTN)
	}
	gfx.text_c(W / 2, 200, "(TAP A PLAYER TO MAKE IT THE COMPUTER, OR NOT)", DIM)
	gfx.text_c(W / 2, 222, fmt.tprintf("THE RECORD FOR THE HIGHEST SCORE IS %d, SET BY %s", app.record, app.record_by), TEXT)
	gfx.button(W / 2 - 50, 248, "PLAY (ENTER)", ID_START, INK, GOLD)
	gfx.text_c(W / 2, 300, "AFTER \"YAHTZEE\" BY AL LOWE (SOFTSIDE, JULY 1979).", DIM)
	gfx.text_c(W / 2, 312, "FIVE ALIKE IS A WORKING NAME: THE OLD ONE IS A TRADEMARK.", DIM)
	gfx.text_c(W / 2, 324, "DICE, BOXES AND RULES AS HIS LISTING HAS THEM.", DIM)
}

draw_game :: proc() {
	g := &app.g
	pl := cur()
	gfx.rect(0, 0, W, 98, FELT)
	gfx.text_c(W / 2, 4, fmt.tprintf("* * * * * * *  %s'S TURN  * * * * * * *", app.names[g.cur]), GOLD)
	for i in 0 ..< 5 {
		x := 18 + i * 98
		dim := app.mark[i]
		y := dim ? 30 : 22
		draw_die(x, y, g.dice[i], dim)
		gfx.zone(x - 4, 18, 70, 64, ID_DIE + i)
		gfx.text_c(x + 30, 84, dim ? fmt.tprintf("%d RE-ROLL", i + 1) : fmt.tprintf("%d", i + 1), dim ? GOLD : DIM)
	}
	gfx.text_c(W / 2, 104, app.msg, app.msg_col)
	// the card (lines 210 to 275), with what the dice would score in each open box
	for b in game.Box {
		i := int(b)
		col := i < 7 ? 0 : 1
		row := i < 7 ? i : i - 7
		x := 8 + col * 256
		y := 122 + row * 20
		key := game.BOX_KEYS[b]
		label := fmt.tprintf("(%c) %s", key, game.BOX_NAMES[b])
		v := pl.box[b]
		open := game.open(pl, b)
		gfx.rect(x, y - 3, 244, 17, open && !pl.computer ? BTN : 0x101c16)
		if open && !pl.computer {gfx.zone(x, y - 3, 244, 17, ID_BOX + i)}
		gfx.text(x + 4, y + 2, label, open ? TEXT : DIM)
		s := ""
		c := u32(TEXT)
		if v == game.SCRATCH {
			s = "**"
			c = RED
		} else if v > 0 {
			s = fmt.tprintf("%d", v)
		} else {
			p := game.value(g.dice, b)
			s = p > 0 ? fmt.tprintf("%d?", p) : "-"
			c = DIM
		}
		gfx.text(x + 236 - gfx.text_width(s), y + 2, s, c)
	}
	up := game.upper(pl)
	gfx.text(8, 268, up >= game.BONUS_AT ? "BONUS  35" : fmt.tprintf("TOP %d OF 63 FOR THE BONUS", up), up >= game.BONUS_AT ? GREEN : DIM)
	gfx.text(264, 268, fmt.tprintf("TOTAL %d", game.total(pl)), GOLD)
	// everyone's totals
	y := 288
	for i in 0 ..< g.n {
		col := i % 3
		row := i / 3
		gfx.text(8 + col * 170, y + row * 12, fmt.tprintf("%-11s %3d", app.names[i], game.total(&g.p[i])), i == g.cur ? GOLD : DIM)
	}
	by := H - 30
	if human_turn() {
		gfx.button(8, by, fmt.tprintf("R RE-ROLL (%d LEFT)", game.ROLLS - g.roll), ID_ROLL, game.can_reroll(g) ? INK : DIM, game.can_reroll(g) ? GOLD : BTN)
		gfx.text(180, by + 4, "TAP DICE TO PICK, A BOX TO SCORE", DIM)
	} else {
		gfx.text(8, by + 4, "THE COMPUTER IS THINKING...", DIM)
	}
	gfx.button(W - 48, by, "MENU", ID_MENU, DIM, BTN)
}

draw_over :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 20, "F I V E   A L I K E", GOLD, 2)
	gfx.text_c(W / 2, 54, fmt.tprintf("THE RECORD FOR THE HIGHEST SCORE IS .... %d", app.record), TEXT)
	gfx.text_c(W / 2, 66, fmt.tprintf("AND WAS SET BY %s", app.record_by), TEXT)
	for i in 0 ..< g.n {
		t := game.total(&g.p[i])
		gfx.text(60, 96 + i * 18, fmt.tprintf("%s'S SCORE IS %d", app.names[i], t), TEXT)
	}
	if app.beaten {gfx.text_c(W / 2, 270, "A NEW RECORD!", GREEN, 2)}
	gfx.button(W / 2 - 50, 320, "AGAIN (ENTER)", ID_AGAIN, INK, GOLD)
}
