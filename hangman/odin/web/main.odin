#+build js
package main

// Hangman's page: the listing's 32-character screen (CHR$(23)), its time box, its victim drawn a
// piece a miss with the same SETs and POKEs, an on-screen keyboard for touch. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strings"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 480
CW :: 16 // a wide character
CH :: 24
PANEL_Y :: trs80.ROWS * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x182420
BTN_DIM :: 0x0e1612
INK :: 0x060a08

COLOURS := [4]u32{TEXT, GOLD, RED, GREEN}

Screen :: enum {
	Title,
	Enter, // a player types the phrase
	Play,
	Result,
}

Mode :: enum {
	Solitary,
	Two_Players,
}

App :: struct {
	screen:  Screen,
	mode:    Mode,
	g:       game.Game,
	deck:    game.Deck,
	scr:     trs80.Screen,
	typed:   [game.MAX_LEN]u8,
	ntyped:  int,
	setter:  int, // two players: who set this one (0 or 1)
	won:     [2]int, // two players: phrases guessed, by the guesser
	hung:    [2]int,
	// solitary totals (lines 3340): correct, hung, out of time
	correct, hanged, timed_out: int,
	flash:   f32, // the WINNER !!! and HUNG ! animations
	t:       f32,
	note:    string,
}

app: App

ID_KEY :: 1 // + letter
ID_SOLO :: 40
ID_TWO :: 41
ID_SPACE :: 42
ID_DEL :: 43
ID_GO :: 44
ID_NEXT :: 45
ID_MENU :: 46

main :: proc() {
	game.deck_init(&app.deck, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
}

begin :: proc(m: Mode) {
	app.mode = m
	app.won = {}
	app.hung = {}
	app.correct, app.hanged, app.timed_out = 0, 0, 0
	app.setter = 1
	next_round()
}

next_round :: proc() {
	if app.mode == .Solitary {
		game.start(&app.g, game.draw_phrase(&app.deck))
		app.screen = .Play
	} else {
		app.setter = 1 - app.setter
		app.ntyped = 0
		app.screen = .Enter
	}
	app.flash = 0
}

set_note :: proc(s: string) {
	delete(app.note)
	app.note = strings.clone(s)
}

type_char :: proc(c: u8) {
	ch := c
	if ch >= 'a' && ch <= 'z' {ch -= 32}
	if ch < ' ' || ch > 'Z' || app.ntyped >= game.MAX_LEN {return}
	app.typed[app.ntyped] = ch
	app.ntyped += 1
}

go :: proc() {
	if !game.start(&app.g, string(app.typed[:app.ntyped])) {
		set_note("IT NEEDS SOME LETTERS IN IT")
		return
	}
	set_note("")
	app.screen = .Play
}

guess :: proc(c: u8) {
	switch game.guess(&app.g, c) {
	case .Hit:
		gfx.tone(880, 50, .Square, 0.04)
	case .Miss:
		gfx.tone(180, 160, .Square, 0.05)
	case .Repeat:
		gfx.tone(400, 30, .Triangle, 0.03)
	case .Ignored:
	}
	if app.g.state != .Playing {finish()}
}

finish :: proc() {
	g := &app.g
	app.screen = .Result
	app.flash = 0
	guesser := 1 - app.setter
	switch g.state {
	case .Won:
		if app.mode == .Solitary {app.correct += 1} else {app.won[guesser] += 1}
		for i in 0 ..< 6 {gfx.tone(523 + f32(i % 3) * 131, 90, .Square, 0.05, f32(i) * 100)}
	case .Hung:
		if app.mode == .Solitary {app.hanged += 1} else {app.hung[guesser] += 1}
		gfx.tone(220, 300, .Square, 0.05); gfx.tone(110, 600, .Square, 0.05, 320)
	case .Out_Of_Time:
		if app.mode == .Solitary {app.timed_out += 1} else {app.hung[guesser] += 1}
		gfx.tone(150, 700, .Triangle, 0.06)
	case .Playing:
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.screen == .Play {
		before := int(app.g.time_left)
		game.tick(&app.g, d)
		if int(app.g.time_left) != before && app.g.time_left < 10 {gfx.tone(1200, 20, .Square, 0.03)}
		if app.g.state != .Playing {finish()}
	}
	if app.screen == .Result {app.flash += d}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	switch app.screen {
	case .Title:
		if c == '1' || c == 'S' || c == gfx.KEY_ENTER {begin(.Solitary)}
		if c == '2' {begin(.Two_Players)}
	case .Enter:
		switch {
		case c == gfx.KEY_ENTER:
			go()
		case c == gfx.KEY_BACKSPACE:
			if app.ntyped > 0 {app.ntyped -= 1}
		case c == '/':
			app.ntyped = 0 // line 160: / to start over
		case c == gfx.KEY_ESCAPE:
			app.screen = .Title
		case c >= ' ' && c < 127:
			type_char(u8(c))
		}
	case .Play:
		if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
		if c >= 'A' && c <= 'Z' || c >= 'a' && c <= 'z' {guess(u8(c))}
	case .Result:
		if app.flash < 0.6 {return}
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE || c == 'Y' {next_round()}
		if c == gfx.KEY_ESCAPE || c == 'N' {app.screen = .Title}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_SOLO:
		begin(.Solitary)
	case id == ID_TWO:
		begin(.Two_Players)
	case id >= ID_KEY && id < ID_KEY + 26:
		ch := u8('A' + id - ID_KEY)
		if app.screen == .Enter {type_char(ch)} else if app.screen == .Play {guess(ch)}
	case id == ID_SPACE:
		type_char(' ')
	case id == ID_DEL:
		if app.ntyped > 0 {app.ntyped -= 1}
	case id == ID_GO:
		go()
	case id == ID_NEXT:
		next_round()
	case id == ID_MENU:
		app.screen = .Title
	}
}

// ---- drawing ----

poke :: proc(s: ^trs80.Screen, addr: int, ch: u8) {
	if addr < 0 || addr >= trs80.ROWS * trs80.COLS {return}
	s.c[addr / trs80.COLS][addr % trs80.COLS] = ch
}

// Lines 690 to 770: the victim, a piece a miss; 770 is the rope, for the hanging.
piece :: proc(s: ^trs80.Screen, n: int) {
	switch n {
	case 1: // 690 and 700: the head
		for a in 564 ..= 570 {
			poke(s, a, 131)
			poke(s, a + 128, 131)
		}
		poke(s, 564, 151)
		poke(s, 570, 171)
		poke(s, 628, 149)
		poke(s, 634, 170)
	case 2: // 710
		trs80.set(s, 108, 26); trs80.set(s, 113, 26)
	case 3: // 720
		for y in 30 ..= 35 {trs80.set(s, 112, y); trs80.set(s, 109, y)}
	case 4: // 730
		for x in 100 ..= 121 {trs80.set(s, x, 36)}
	case 5: // 740
		for y in 36 ..= 44 {trs80.set(s, 100, y); trs80.set(s, 124, y)}
	case 6: // 750
		for y := 39; y <= 43; y += 2 {trs80.set(s, 109, y); trs80.set(s, 112, y)}
	case 7: // 760
		for y in 32 ..= 34 {trs80.set(s, 105, y); trs80.set(s, 117, y)}
		for x in 105 ..= 117 {trs80.set(s, x, 32); trs80.set(s, x, 34)}
	case 8: // 770: the rope
		for x in 117 ..= 123 {trs80.set(s, x, 33, 2)}
		for y := 33; y >= 0; y -= 1 {trs80.set(s, 124, y, 2)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title:
		draw_title()
	case .Enter:
		draw_enter()
	case .Play, .Result:
		draw_play()
	}
}

keyboard :: proc(typing: bool) {
	g := &app.g
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0c1410)
	for i in 0 ..< 26 {
		ch := u8('A' + i)
		x := 6 + (i % 13) * 39
		y := PANEL_Y + 8 + (i / 13) * 30
		used := !typing && rune(ch) in g.tried
		gfx.rect(x, y, 35, 24, used ? BTN_DIM : BTN)
		gfx.zone(x, y, 35, 24, ID_KEY + i)
		buf := [1]u8{ch}
		gfx.text_c(x + 18, y + 8, string(buf[:]), used ? DIM : TEXT)
	}
}

draw_title :: proc() {
	s := &app.scr
	trs80.cls(s)
	s.wide = true
	trs80.print_at(s, 138, "H A N G M A N", false, 1) // line 60
	trs80.print_at(s, 320, "ENTER  1  FOR  SOLITARY")
	trs80.print_at(s, 448, "ENTER  2  FOR  TWO PLAYER")
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
	gfx.button(96, 280, "1 SOLITARY", ID_SOLO, INK, GOLD)
	gfx.button(300, 280, "2 TWO PLAYER", ID_TWO, INK, GOLD)
	gfx.text_c(W / 2, 330, "SEVEN MISSES OR 120 SECONDS, AND YOU'RE HUNG.", DIM)
	gfx.text_c(W / 2, 400, "AFTER RUSSELL STARKEY'S HANGMAN (SOFTSIDE, SEPTEMBER 1979).", DIM)
	gfx.text_c(W / 2, 414, "HIS SCREEN, HIS VICTIM AND HIS PHRASES, AND SOME MORE.", DIM)
}

draw_enter :: proc() {
	s := &app.scr
	trs80.cls(s)
	s.wide = true
	trs80.print_at(s, 0, fmt.tprintf("PLAYER %d SETS, PLAYER %d GUESSES", app.setter + 1, 2 - app.setter), false, 1)
	trs80.print_at(s, 128, "ENTER YOUR WORDS TO BE GUESSED.")
	// the listing printed the phrase as typed; here it is hidden from the guesser
	stars: [game.MAX_LEN]u8
	for i in 0 ..< app.ntyped {stars[i] = app.typed[i] == ' ' ? ' ' : '*'}
	cursor := int(app.t * 2) % 2 == 0 ? "_" : " "
	trs80.print_at(s, 384, fmt.tprintf("%s%s", string(stars[:app.ntyped]), cursor), false, 1)
	trs80.print_at(s, 512, fmt.tprintf("%d OF 26 CHARACTERS", app.ntyped))
	trs80.print_at(s, 768, "PRESS  /  TO START OVER.")
	trs80.print_at(s, 896, "PRESS ENTER TO PLAY.")
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
	gfx.text_c(W / 2, 260, app.note, RED)
	gfx.text_c(W / 2, 276, fmt.tprintf("SCORE: PLAYER 1 GUESSED %d, HUNG %d; PLAYER 2 GUESSED %d, HUNG %d", app.won[0], app.hung[0], app.won[1], app.hung[1]), DIM)
	keyboard(true)
	gfx.button(6, H - 26, "SPACE", ID_SPACE, TEXT, BTN)
	gfx.button(80, H - 26, "DEL", ID_DEL, TEXT, BTN)
	gfx.button(140, H - 26, "PLAY", ID_GO, INK, GOLD)
	gfx.button(W - 52, H - 26, "MENU", ID_MENU, DIM, BTN)
}

draw_play :: proc() {
	g := &app.g
	s := &app.scr
	trs80.cls(s)
	s.wide = true
	head := app.mode == .Solitary ? "* HANGMAN *   GUESS THE WORD." : "ENTER GUESSES TILL YOU'RE HUNG."
	trs80.print_at(s, 128, head)
	trs80.print_at(s, 256, fmt.tprintf("%d HITS %d MISSES", g.hits, g.misses))
	buf: [game.MAX_LEN]u8
	trs80.print_at(s, 384, game.masked(g, buf[:]), false, 1)
	// line 250: the time box
	trs80.print_at(s, 514, "TIME LEFT")
	trs80.print_at(s, 536, fmt.tprintf("%d SEC.", int(g.time_left + 0.999)), false, g.time_left < 10 ? 2 : 0)
	for x in 0 ..= 92 {trs80.set(s, x, 22); trs80.set(s, x, 27)}
	for y in 23 ..= 26 {trs80.set(s, 0, y); trs80.set(s, 92, y)}
	// line 370: the misses, along the bottom
	for i in 0 ..< g.misses {
		b := [1]u8{g.missed[i]}
		trs80.print_at(s, 832 + i * 4, string(b[:]), false, 2)
	}
	for k in 1 ..= g.misses {piece(s, k)}
	if app.screen == .Result {draw_result(s)}
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
	if app.screen == .Play {
		keyboard(false)
		gfx.button(W - 52, H - 26, "MENU", ID_MENU, DIM, BTN)
	} else {
		gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0c1410)
		gfx.text_c(W / 2, PANEL_Y + 10, totals(), DIM)
		if app.flash >= 0.6 {
			gfx.button(W / 2 - 80, PANEL_Y + 34, "PLAY AGAIN (ENTER)", ID_NEXT, INK, GOLD)
			gfx.button(W - 52, PANEL_Y + 34, "MENU", ID_MENU, DIM, BTN)
		}
	}
}

totals :: proc() -> string {
	if app.mode == .Solitary {
		return fmt.tprintf("CORRECT %d   HUNG %d   OUT OF TIME %d", app.correct, app.hanged, app.timed_out)
	}
	return fmt.tprintf("PLAYER 1: %d GUESSED, %d HUNG    PLAYER 2: %d GUESSED, %d HUNG", app.won[0], app.hung[0], app.won[1], app.hung[1])
}

draw_result :: proc(s: ^trs80.Screen) {
	g := &app.g
	switch g.state {
	case .Won:
		// line 470: WINNER !!! all over the screen for a moment
		if app.flash < 1.5 {
			k := int(app.flash * 8)
			for i in 0 ..< 6 {
				pos := ((k * 7 + i * 13) % 28) * 32 + ((k * 3 + i * 5) % 2) * 2
				trs80.print_at(s, pos * 2 % 900, "WINNER !!!", false, 3)
			}
			return
		}
		trs80.cls(s)
		trs80.print_at(s, 128, "WINNER  WINNER  WINNER !!!", false, 3)
		trs80.print_at(s, 256, fmt.tprintf("YOU NEEDED %d SECONDS", game.TIME - int(g.time_left)))
		trs80.print_at(s, 384, game.secret(g), false, 1)
		trs80.print_at(s, 512, fmt.tprintf("YOU HAD %d MISSES...", g.misses))
	case .Hung:
		piece(s, 8)
		// line 780: HUNG ! slides along
		pos := 640 + min(int(app.flash * 12), 16) * 2
		trs80.print_at(s, pos, "HUNG ! ", false, 2)
		trs80.print_at(s, 128, "                                ")
		trs80.print_at(s, 128, "HUNG !!!!!!!   HUNG !!!!!!!", false, 2)
		trs80.print_at(s, 704, game.secret(g), false, 1)
	case .Out_Of_Time:
		// line 620: the rest of him, then the rope
		for k in g.misses + 1 ..= 8 {piece(s, k)}
		trs80.print_at(s, 128, "                                ")
		trs80.print_at(s, 128, "OUT OF TIME !!! TIME IS GONE !!", false, 2)
		trs80.print_at(s, 704, game.secret(g), false, 1)
	case .Playing:
	}
}
