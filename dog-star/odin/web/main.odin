#+build js
package main

// Dog Star's page: a 64-column screen, a command line and a tap keyboard. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 384
COLS :: 64
LINE_H :: 10
TEXT_ROWS :: 26
INPUT_Y :: 4 + TEXT_ROWS * LINE_H + 2
PAD_Y :: INPUT_Y + 16

BG :: 0x05080a
TEXT :: 0xd8f0d8
BRIGHT :: 0xffffff
DIM :: 0x6f8a78
GOLD :: 0xf4c542
RED :: 0xe8603a
BTN :: 0x16241c
KEYC :: 0x1d2c24

Screen :: enum {
	Title,
	Playing,
}

App :: struct {
	screen: Screen,
	g:      game.Game,
	lines:  [dynamic]string,
	cols:   [dynamic]u32,
	input:  [dynamic]u8,
	t:      f32,
	best:   int,
	asked_again: bool,
}

app: App

ID_QUICK :: 100 // + index
ID_KEY :: 200 // + character code
ID_DEL :: 400
ID_ENTER :: 401
ID_SPACE :: 402
ID_START :: 403

QUICK := [?]string{"NORTH", "EAST", "SOUTH", "WEST", "UP", "DOWN", "LOOK", "INVEN", "HELP", "SCORE", "GET ", "DROP ", "SHOOT ", "SAY ", "READ ", "SAVE", "LOAD"}
KEYROWS := [?]string{"QWERTYUIOP", "ASDFGHJKL.", "ZXCVBNM"}

main :: proc() {
	buf: [32]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = n}
	}
}

// Word-wraps s to the 64-column screen and adds it to the scrollback.
put :: proc(s: string, col: u32 = TEXT) {
	rest := s
	for {
		nl := strings.index_byte(rest, '\n')
		part := nl < 0 ? rest : rest[:nl]
		wrap(part, col)
		if nl < 0 {break}
		rest = rest[nl + 1:]
	}
	for len(app.lines) > 300 {
		delete(app.lines[0])
		ordered_remove(&app.lines, 0)
		ordered_remove(&app.cols, 0)
	}
}

wrap :: proc(s: string, col: u32) {
	p := s
	if len(p) == 0 {
		append(&app.lines, strings.clone(""))
		append(&app.cols, col)
		return
	}
	for len(p) > 0 {
		if len(p) <= COLS {
			append(&app.lines, strings.clone(p))
			append(&app.cols, col)
			return
		}
		cut := COLS
		for i := COLS; i > 0; i -= 1 {
			if p[i] == ' ' {cut = i; break}
		}
		append(&app.lines, strings.clone(p[:cut]))
		append(&app.cols, col)
		p = strings.trim_left(p[cut:], " ")
	}
}

drain :: proc() {
	out := game.take_output(&app.g)
	for s in out {
		col := u32(TEXT)
		if strings.has_prefix(s, "HOLY SMOKES") || strings.has_prefix(s, "H E L P") || strings.contains(s, "CROAK") {col = RED}
		if strings.has_prefix(s, ">>") || strings.has_prefix(s, "IT SAYS") {col = GOLD}
		put(s, col)
		delete(s)
	}
	delete(out)
}

start :: proc() {
	for s in app.lines {delete(s)}
	clear(&app.lines)
	clear(&app.cols)
	clear(&app.input)
	app.asked_again = false
	put("DOG STAR", GOLD)
	put("BY LANCE MICKLUS, WINOOSKI, VT. 05404", DIM)
	put("COPYRIGHT 1979", DIM)
	put("")
	put(game.INTRO, DIM)
	put("")
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.new_game(&app.g, seed)
	drain()
	app.screen = .Playing
}

finish :: proc() {
	g := &app.g
	put("")
	switch g.outcome {
	case .Blasted_Off:
		gfx.tone(220, 300, .Saw, 0.05)
		gfx.tone(440, 500, .Saw, 0.05, 250)
		gfx.tone(880, 700, .Saw, 0.04, 600)
	case .Captured, .Croaked:
		gfx.tone(196, 300, .Square, 0.05)
		gfx.tone(147, 500, .Square, 0.05, 320)
	case .Quit, .None:
	}
	if g.outcome == .Blasted_Off && g.score > app.best {
		app.best = g.score
		gfx.store_set("best", fmt.tprintf("%d", g.score))
		put(fmt.tprintf("A NEW BEST: %d POINTS.", g.score), GOLD)
	}
	put("DO YOU WANT TO PLAY AGAIN (Y OR N)?", BRIGHT)
	app.asked_again = true
}

submit :: proc() {
	line := strings.clone(string(app.input[:]), context.temp_allocator)
	clear(&app.input)
	g := &app.g
	if app.asked_again {
		put(fmt.tprintf("? %s", line), DIM)
		if len(line) > 0 && (line[0] == 'Y' || line[0] == 'y') {start()} else if len(line) > 0 {app.screen = .Title}
		return
	}
	put("")
	put(fmt.tprintf("WHAT SHOULD I DO? %s", line), BRIGHT)
	game.command(g, line)
	switch g.io {
	case .Save:
		gfx.store_set("save", game.save_string(g, context.temp_allocator))
		game.say(g, "O.K.")
	case .Load:
		buf: [1024]u8
		v, ok := gfx.store_get("save", buf[:])
		if ok && game.load_string(g, v) {
			game.before_prompt(g)
		} else {
			game.say(g, "THERE'S NO SAVED GAME.")
		}
	case .None:
	}
	g.io = .None
	drain()
	if g.mode == .Guard || g.mode == .Vault_Who {gfx.tone(880, 80, .Square, 0.05); gfx.tone(660, 120, .Square, 0.05, 90)}
	if g.mode == .Over {finish()}
}

type_char :: proc(c: u8) {
	if len(app.input) < 40 {append(&app.input, c)}
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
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
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {start()}
		return
	}
	switch {
	case c == gfx.KEY_ENTER:
		if down == 1 {submit()}
	case c == gfx.KEY_BACKSPACE:
		if len(app.input) > 0 {pop(&app.input)}
	case c == gfx.KEY_ESCAPE:
		clear(&app.input)
	case c >= 32 && c < 127:
		type_char(u8(c))
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if app.screen == .Title {
		if id == ID_START {start()}
		return
	}
	switch {
	case id >= ID_QUICK && id < ID_QUICK + len(QUICK):
		w := QUICK[id - ID_QUICK]
		if strings.has_suffix(w, " ") {
			// a verb waiting for its noun
			clear(&app.input)
			for i in 0 ..< len(w) {append(&app.input, w[i])}
		} else {
			clear(&app.input)
			for i in 0 ..< len(w) {append(&app.input, w[i])}
			submit()
		}
	case id >= ID_KEY && id < ID_KEY + 128:
		type_char(u8(id - ID_KEY))
	case id == ID_SPACE:
		type_char(' ')
	case id == ID_DEL:
		if len(app.input) > 0 {pop(&app.input)}
	case id == ID_ENTER:
		submit()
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
		draw_screen()
		draw_pad()
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 40, "DOG STAR", GOLD, 4)
	gfx.text_c(W / 2, 82, "ADVENTURE", GOLD, 2)
	gfx.text_c(W / 2, 112, "BY LANCE MICKLUS, WINOOSKI, VT.", TEXT)
	gfx.text_c(W / 2, 124, "COPYRIGHT 1979", DIM)
	gfx.text_c(W / 2, 150, "RESCUE PRINCESS LEYA AND THE TREASURY OF THE", TEXT)
	gfx.text_c(W / 2, 162, "FREEDOM FIGHTING FORCE FROM GENERAL DOOM'S", TEXT)
	gfx.text_c(W / 2, 174, "BATTLE CRUISER. TELL YOUR COMPUTER-PUPPET WHAT", TEXT)
	gfx.text_c(W / 2, 186, "TO DO IN ONE OR TWO WORDS.", TEXT)
	gfx.button(W / 2 - 60, 212, "PRESS ENTER", ID_START, GOLD, BTN)
	if app.best > 0 {gfx.text_c(W / 2, 240, fmt.tprintf("BEST %d OF %d POINTS", app.best, game.MAX_SCORE), DIM)}
	gfx.text_c(W / 2, 300, "A PORT OF \"DOG STAR ADVENTURE\" BY LANCE MICKLUS", DIM)
	gfx.text_c(W / 2, 312, "(SOFTSIDE, MAY 1979), HIS ROOMS, PUZZLES AND WORDS", DIM)
	gfx.text_c(W / 2, 336, "HISTORY, HINTS AND TIPS: USE CHILDLIKE LOGIC.", DIM)
	gfx.text_c(W / 2, 348, "EVERYTHING HERE HAS A PURPOSE.", DIM)
}

draw_screen :: proc() {
	n := len(app.lines)
	first := max(0, n - TEXT_ROWS)
	for i in first ..< n {
		gfx.text(0, 4 + (i - first) * LINE_H, app.lines[i], app.cols[i])
	}
	g := &app.g
	prompt := "WHAT SHOULD I DO? "
	if app.asked_again {prompt = "? "}
	if g.mode == .Guard {prompt = "QUICK! "}
	s := fmt.tprintf("%s%s", prompt, string(app.input[:]))
	gfx.rect(0, INPUT_Y - 2, W, 12, 0x0c1410)
	gfx.text(0, INPUT_Y, s, BRIGHT)
	if int(app.t * 2) % 2 == 0 {gfx.rect(gfx.text_width(s), INPUT_Y, 7, 8, TEXT)}
}

draw_pad :: proc() {
	y0 := PAD_Y
	// quick words on the left
	x := 2
	y := y0
	for w, i in QUICK {
		label := strings.trim_space(w)
		bw := gfx.text_width(label) + 8
		if x + bw > 226 {
			x = 2
			y += 18
		}
		gfx.button(x, y, label, ID_QUICK + i, strings.has_suffix(w, " ") ? GOLD : TEXT, BTN)
		x += bw + 3
	}
	// a keyboard on the right
	kx := 226
	for row, r in KEYROWS {
		for i in 0 ..< len(row) {
			bx := kx + i * 28 + r * 4
			by := y0 + r * 18
			gfx.rect(bx, by, 25, 15, KEYC)
			gfx.frame(bx, by, 25, 15, DIM)
			buf := [1]u8{row[i]}
			gfx.text(bx + 9, by + 4, string(buf[:]), TEXT)
			gfx.zone(bx, by, 25, 15, ID_KEY + int(row[i]))
		}
	}
	by := y0 + 3 * 18
	gfx.button(kx, by, "SPACE", ID_SPACE, TEXT, BTN)
	gfx.button(kx + 60, by, "DEL", ID_DEL, TEXT, BTN)
	gfx.button(kx + 100, by, "ENTER", ID_ENTER, GOLD, BTN)
}
