#+build js
package main

// Kidnapped!'s page: the story above, a line to type on, and under it every word that is of use here, to be
// tapped instead of typed. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
COLS :: 62
ROWS :: 23
LINE_H :: 11

BG :: 0x0a1018
PANEL :: 0x142030
TEXT :: 0xdce4ec
DIM :: 0x8496a8
FAINT :: 0x40546c
GOLD :: 0xf6c040
RED :: 0xff6850
WHITE :: 0xffffff
BTN :: 0x22364c
BLUE :: 0x80e8a0
INK :: 0x0a1018

App :: struct {
	playing: bool,
	g:       game.Game,
	orders:  strings.Builder,
	lines:   [dynamic]string,
	cols:    [dynamic]u32,
	input:   [dynamic; 40]u8,
	back:    int, // lines scrolled back
	best:    int, // moves, 0 none
	low:     int, // the lowest floor yet
	kept:    bool,
	record:  bool,
	t:       f32,
	words:   [40]string, // on the buttons, this frame
	n_words: int,
}

app: App
store: [16384]u8

VERBS := [?]string {
	"GET", "DROP", "OPEN", "READ", "GO", "PUSH", "TIE", "TAPE",
	"LIGHT", "MAKE", "GLUE", "INFLATE", "SHOOT", "KNIT", "DRINK", "POUR",
	"PLAY", "THROW", "SWIM", "JUMP", "WAIT", "LOOK",
}
// These say enough alone.
ALONE := [?]string{"SWIM", "JUMP", "WAIT", "KNIT"}
ACTS := [?]string{"HELP", "UNDO"}
WAYS := [?]string{"NORTH", "EAST", "SOUTH", "WEST", "UP", "DOWN"}

ID_PLAY :: 1
ID_KEPT :: 2
ID_MENU :: 3
ID_ENTER :: 4
ID_CLEAR :: 5
ID_UP :: 6
ID_DOWN :: 7
ID_VERB :: 100
ID_DIR :: 130
ID_ACT :: 140
ID_WORD :: 200

main :: proc() {
	buf: [16]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = n}
	}
	if v, ok := gfx.store_get("low", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.low = n}
	}
	look_for_kept()
}

look_for_kept :: proc() {
	v, ok := gfx.store_get("story", store[:])
	app.kept = ok && len(v) > 0
}

keep :: proc() {gfx.store_set("story", strings.to_string(app.orders))}

put :: proc(s: string, col: u32) {
	p := s
	for {
		cut := len(p)
		if cut > COLS {
			cut = COLS
			for i := COLS; i > 0; i -= 1 {if p[i] == ' ' {cut = i; break}}
		}
		append(&app.lines, strings.clone(p[:cut]))
		append(&app.cols, col)
		if cut == len(p) {break}
		p = strings.trim_left(p[cut:], " ")
	}
	for len(app.lines) > 400 {
		delete(app.lines[0])
		ordered_remove(&app.lines, 0)
		ordered_remove(&app.cols, 0)
	}
}

told :: proc() {
	s := strings.to_string(app.g.out)
	for l in strings.split_lines_iterator(&s) {
		switch {
		case len(l) == 0:
		case l[0] == '!':
			put(l[1:], RED)
		case l[0] == '*':
			put(l[1:], GOLD)
		case:
			put(l, TEXT)
		}
	}
	strings.builder_reset(&app.g.out)
	app.back = 0
}

wipe :: proc() {
	for l in app.lines {delete(l)}
	clear(&app.lines)
	clear(&app.cols)
	clear(&app.input)
}

play :: proc() {
	wipe()
	strings.builder_reset(&app.orders)
	app.playing, app.record = true, false
	put("YOU WAKE UP ON THE NINTH FLOOR OF A STRANGE BUILDING. YOU HAVE BEEN KIDNAPPED! NOBODY IS WATCHING YOU, FOR THE MOMENT. GET OUT, FLOOR BY FLOOR.", DIM)
	put("", DIM)
	game.start(&app.g)
	told()
	keep()
	gfx.tone(294, 160, .Triangle, 0.08)
	gfx.tone(392, 260, .Triangle, 0.08, 160)
}

go_on :: proc() {
	v, ok := gfx.store_get("story", store[:])
	if !ok || len(v) == 0 {return}
	wipe()
	strings.builder_reset(&app.orders)
	strings.write_string(&app.orders, v)
	app.playing, app.record = true, false
	game.replay(&app.g, strings.to_string(app.orders))
	again()
}

// Where you are, after a story is taken up or an order taken back.
again :: proc() {
	strings.builder_reset(&app.g.out)
	if app.g.end == .Going {
		game.describe(&app.g)
		told()
	} else {put("THAT STORY HAS ENDED.", DIM)}
}

undo :: proc() {
	s := strings.to_string(app.orders)
	if len(s) == 0 {
		put("THERE IS NOTHING TO TAKE BACK.", DIM)
		return
	}
	cut := max(strings.last_index_byte(s, '|'), 0)
	left := strings.clone(s[:cut], context.temp_allocator)
	last := strings.clone(cut > 0 ? s[cut + 1:] : s, context.temp_allocator)
	strings.builder_reset(&app.orders)
	strings.write_string(&app.orders, left)
	game.replay(&app.g, left)
	put("", DIM)
	put(fmt.tprintf("(%s: TAKEN BACK)", last), DIM)
	app.record = false
	again()
	keep()
	gfx.tone(300, 60, .Triangle, 0.06)
	gfx.tone(240, 80, .Triangle, 0.06, 60)
}

submit :: proc() {
	g := &app.g
	line := strings.trim_space(strings.clone(string(app.input[:]), context.temp_allocator))
	clear(&app.input)
	if g.end != .Going && line != "UNDO" {
		play()
		return
	}
	if line == "" {return}
	if line == "UNDO" {
		undo()
		return
	}
	put("", DIM)
	put(fmt.tprintf("> %s", line), WHITE)
	n, floor := g.moves, game.floor_of(g.at)
	game.order(g, line)
	news := strings.contains(strings.to_string(g.out), "*")
	told()
	if g.moves != n || g.end != .Going {
		if strings.builder_len(app.orders) > 0 {strings.write_byte(&app.orders, '|')}
		strings.write_string(&app.orders, line)
		keep()
	}
	switch {
	case g.end == .Free:
		if app.best == 0 || g.moves < app.best {
			app.best, app.record = g.moves, true
			gfx.store_set("best", fmt.tprintf("%d", g.moves))
		}
		gfx.store_set("story", "")
		for f, i in ([6]f32{392, 494, 587, 784, 587, 784}) {gfx.tone(f, 170, .Square, 0.05, f32(i) * 150)}
	case g.end == .Dead:
		gfx.tone(196, 300, .Saw, 0.05)
		gfx.tone(131, 700, .Saw, 0.05, 280)
	case game.floor_of(g.at) < floor:
		now := game.floor_of(g.at)
		if app.low == 0 || now < app.low {
			app.low = now
			gfx.store_set("low", fmt.tprintf("%d", now))
		}
		for f, i in ([4]f32{784, 659, 523, 659}) {gfx.tone(f, 130, .Triangle, 0.08, f32(i) * 120)}
	case news:
		gfx.tone(587, 90, .Triangle, 0.08)
		gfx.tone(784, 140, .Triangle, 0.08, 90)
	case:
		gfx.tone(g.moves != n ? 220 : 330, 35, .Triangle, 0.05)
	}
}

write :: proc(s: string) {
	clear(&app.input)
	for i in 0 ..< len(s) {append(&app.input, s[i])}
}

// A tapped verb waits for its thing, unless it says enough alone or is tapped twice.
verb :: proc(w: string) {
	cur := strings.trim_space(string(app.input[:]))
	alone := cur == w
	for a in ALONE {if a == w {alone = true}}
	write(w)
	if alone {submit()} else {append(&app.input, ' '); gfx.tone(500, 25, .Triangle, 0.05)}
}

word :: proc(i: int) {
	if i >= app.n_words {return}
	cur := strings.trim_space(string(app.input[:]))
	if cur == "" {cur = "LOOK"}
	write(fmt.tprintf("%s %s", cur, app.words[i]))
	submit()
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
	if !app.playing {
		if down != 1 {return}
		if c == gfx.KEY_ENTER {play()}
		if c == 'C' && app.kept {go_on()}
		return
	}
	switch {
	case c == gfx.KEY_ENTER:
		if down == 1 {submit()}
	case c == gfx.KEY_ESCAPE:
		if len(app.input) > 0 {clear(&app.input)} else {leave()}
	case c == gfx.KEY_BACKSPACE:
		if len(app.input) > 0 {pop(&app.input)}
	case c == gfx.KEY_UP:
		scroll(4)
	case c == gfx.KEY_DOWN:
		scroll(-4)
	case c >= 'A' && c <= 'Z' || c == ' ' || c == '.':
		if len(app.input) < 38 {append(&app.input, u8(c))}
	}
}

leave :: proc() {
	app.playing = false
	look_for_kept()
}

scroll :: proc(n: int) {app.back = clamp(app.back + n, 0, max(len(app.lines) - ROWS, 0))}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch id {
	case ID_PLAY:
		play()
	case ID_KEPT:
		go_on()
	case ID_MENU:
		leave()
	case ID_ENTER:
		submit()
	case ID_CLEAR:
		clear(&app.input)
	case ID_UP:
		scroll(12)
	case ID_DOWN:
		scroll(-12)
	case ID_VERB ..< ID_VERB + len(VERBS):
		verb(VERBS[id - ID_VERB])
	case ID_ACT ..< ID_ACT + len(ACTS):
		write(ACTS[id - ID_ACT])
		submit()
	case ID_DIR ..< ID_DIR + len(WAYS):
		write(WAYS[id - ID_DIR])
		submit()
	case ID_WORD ..< ID_WORD + 40:
		word(id - ID_WORD)
	}
	free_all(context.temp_allocator)
}

// ---- drawing ----

key :: proc(x, y, w: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, 20, on ? bg : PANEL)
	gfx.text_c(x + w / 2, y + 6, label, on ? fg : FAINT)
	if on {gfx.zone(x - 1, y - 1, w + 2, 22, id)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	first := max(len(app.lines) - ROWS - app.back, 0)
	for i in first ..< min(first + ROWS, len(app.lines)) {
		gfx.text(8, 6 + (i - first) * LINE_H, app.lines[i], app.cols[i])
	}
	if len(app.lines) > ROWS {
		gfx.zone(0, 0, W, 125, ID_UP)
		if app.back > 0 {
			gfx.zone(0, 130, W, 125, ID_DOWN)
			gfx.text_c(W / 2, 250, "- MORE BELOW -", GOLD)
		}
	}
	gfx.rect(0, 262, W, 18, PANEL)
	if g.end != .Going {
		draw_end()
		return
	}
	s := fmt.tprintf("> %s", string(app.input[:]))
	gfx.text(8, 267, s, WHITE)
	if int(app.t * 2) % 2 == 0 {gfx.rect(8 + gfx.text_width(s), 267, 7, 8, GOLD)}
	info := fmt.tprintf("FLOOR %d  %d MOVES", game.floor_of(g.at), g.moves)
	gfx.text(W - 8 - gfx.text_width(info), 267, info, DIM)
	cur := strings.trim_space(string(app.input[:]))
	for v, i in VERBS {
		on := cur == v
		key(8 + i % 8 * 62, 284 + i / 8 * 25, 60, v, ID_VERB + i, true, on ? INK : TEXT, on ? GOLD : BTN)
	}
	for a, i in ACTS {key(8 + (6 + i) * 62, 334, 60, a, ID_ACT + i, true, GOLD)}
	for d, i in WAYS {
		// what can be seen is lit
		open := game.leads(g, game.Dir(i))
		gfx.rect(8 + i * 83, 361, 80, 26, open ? 0x245038 : PANEL)
		gfx.text_c(48 + i * 83, 370, d, open ? BLUE : DIM)
		gfx.zone(7 + i * 83, 359, 82, 30, ID_DIR + i)
	}
	draw_words()
	key(8, 454, 60, "ENTER", ID_ENTER, len(cur) > 0, INK, GOLD)
	key(72, 454, 60, "CLEAR", ID_CLEAR, len(cur) > 0)
	gfx.text(142, 460, cur == "" ? "TAP A THING TO LOOK, A VERB FIRST TO DO." : "NOW A THING, OR ENTER.", DIM)
	gfx.button(W - 44, 456, "MENU", ID_MENU, TEXT, BTN)
}

// Every thing here that has a word, and under it what you carry.
draw_words :: proc() {
	g := &app.g
	app.n_words = 0
	x := 8
	one :: proc(x: ^int, y: int, w: string, fg, bg: u32) {
		width := gfx.text_width(w) + 14
		if app.n_words == len(app.words) || x^ + width > W - 4 {return}
		gfx.rect(x^, y, width, 24, bg)
		gfx.text_c(x^ + width / 2, y + 8, w, fg)
		gfx.zone(x^ - 1, y - 2, width + 2, 28, ID_WORD + app.n_words)
		app.words[app.n_words] = w
		app.n_words += 1
		x^ += width + 5
	}
	if !game.dark(g) {
		for l, i in g.loc {if l == g.at {one(&x, 392, game.THINGS[i].word, INK, GOLD)}}
		for s in ([2]string{game.also(g), game.ROOMS[g.at].words}) {
			t := s
			for w in strings.split_iterator(&t, ",") {if w != "" {one(&x, 392, w, TEXT, 0x34506c)}}
		}
	}
	x = 8
	gfx.rect(0, 420, W, 30, PANEL)
	any := false
	for l, i in g.loc {
		if l != game.HAND {continue}
		if !any {gfx.text(8, 431, "YOU HAVE", DIM); x = 80}
		any = true
		one(&x, 423, game.THINGS[i].word, TEXT, 0x4c4430)
	}
	if !any {gfx.text(8, 431, "YOUR HANDS ARE EMPTY.", FAINT)}
}

draw_end :: proc() {
	g := &app.g
	if g.end == .Free {
		gfx.text_c(W / 2, 296, "FREE!", GOLD, 4)
		gfx.text_c(W / 2, 342, app.record ? fmt.tprintf("%d MOVES, YOUR QUICKEST ESCAPE YET.", g.moves) : fmt.tprintf("%d MOVES. YOUR QUICKEST: %d.", g.moves, app.best), WHITE)
		gfx.text_c(W / 2, 358, "THE BUILDING NEVER CHANGES. CAN YOU DO IT IN FEWER?", TEXT)
		gfx.button(W / 2 - 110, 390, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		gfx.text_c(W / 2, 300, "THAT WAS THE END OF YOU", RED, 2)
		gfx.text_c(W / 2, 328, fmt.tprintf("ON FLOOR %d, UNLESS YOU TAKE IT BACK.", game.floor_of(g.at)), TEXT)
		gfx.button(80, 362, "TAKE IT BACK", ID_ACT + 1, INK, GOLD, 2)
		gfx.button(330, 362, "START AGAIN", ID_PLAY, TEXT, BTN)
		gfx.text(330, 384, "FROM THE NINTH FLOOR", DIM)
		gfx.text(80, 394, "(ENTER)", DIM)
	}
	gfx.button(W - 44, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	// the building by night, a light going down it floor by floor
	gfx.rect(0, 0, W, H, 0x0c1424)
	for i in 0 ..< 40 {gfx.rect((i * 97 + 31) % W, (i * 53 + 7) % 250, 1 + i % 2, 1 + i % 2, 0x5c6c88)}
	gfx.rect(0, 444, W, 36, 0x060a10)
	for i in 0 ..< 9 {gfx.rect(30 + i * 60, 444 - 30 - i * 37 % 60, 52, 30 + i * 37 % 60, 0x0a101c)}
	bx, by, fh := 340, 84, 40
	gfx.rect(bx, by, 150, 360, 0x1c2838)
	gfx.rect(bx - 6, by - 8, 162, 8, 0x2c3c50)
	now := int(app.t / 1.2) % 11
	for f in 0 ..< 9 {
		y := by + 10 + f * fh
		gfx.text(bx + 6, y + 6, fmt.tprintf("%d", 9 - f), 0x4c6078)
		for w in 0 ..< 4 {
			lit := f == now && w == (f * 5 + 2) % 4
			gfx.rect(bx + 24 + w * 30, y, 20, 22, lit ? GOLD : 0x101a28)
			if lit {
				gfx.rect(bx + 31 + w * 30, y + 5, 6, 6, INK)
				gfx.rect(bx + 29 + w * 30, y + 12, 10, 10, INK)
			}
		}
	}
	if now >= 9 {
		gfx.rect(bx - 30 - int(app.t * 10) % 3, 426, 6, 6, GOLD)
		gfx.rect(bx - 32 - int(app.t * 10) % 3, 433, 10, 11, GOLD)
	}
	gfx.text(16, 24, "KIDNAPPED!", GOLD, 4)
	lines := [?]string {
		"YOU WAKE UP ON THE NINTH FLOOR OF A",
		"STRANGE BUILDING. THE KIDNAPPER IS",
		"BUSY COUNTING THE RANSOM. GET OUT!",
		"",
		"EVERY FLOOR IS AN ADVENTURE OF ITS",
		"OWN, SOLVED WITH WHAT LIES ON IT.",
		"NOTHING GOES DOWN WITH YOU.",
		"",
		"SAY WHAT TO DO IN ONE OR TWO",
		"WORDS: NORTH, GET KEY, GO WINDOW.",
		"TYPE THEM OR TAP THEM. UNDO TAKES",
		"BACK ANY STEP, EVEN THE LAST ONE.",
	}
	for l, i in lines {gfx.text(16, 84 + i * 15, l, TEXT)}
	gfx.button(40, 290, "START (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.kept {gfx.button(40, 326, "C: GO ON", ID_KEPT, TEXT, BTN, 2)}
	if app.best > 0 {
		gfx.text(16, 364, fmt.tprintf("YOUR QUICKEST ESCAPE: %d MOVES", app.best), GOLD)
	} else if app.low > 0 {gfx.text(16, 364, fmt.tprintf("YOU HAVE BEEN DOWN TO FLOOR %d.", app.low), GOLD)}
	gfx.text(16, 456, "AFTER \"KIDNAPPED!\" BY PETER KIRSCH (SOFTSIDE, DECEMBER 1980).", DIM)
}
