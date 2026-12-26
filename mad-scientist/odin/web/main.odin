#+build js
package main

// Mad Scientist's page: the story above, a line to type on, and under it every word that is of use here, to be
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
ROWS :: 26
LINE_H :: 11

BG :: 0x100a18
PANEL :: 0x201430
TEXT :: 0xe4dcec
DIM :: 0x9484a8
FAINT :: 0x54446c
GOLD :: 0xf6c040
RED :: 0xff6850
WHITE :: 0xffffff
BTN :: 0x34224c
BLUE :: 0x80e8a0
INK :: 0x100a18

App :: struct {
	playing: bool,
	g:       game.Game,
	seed:    u64,
	orders:  strings.Builder,
	lines:   [dynamic]string,
	cols:    [dynamic]u32,
	input:   [dynamic; 40]u8,
	back:    int, // lines scrolled back
	best:    int, // turns, 0 none
	kept:    bool,
	record:  bool,
	t:       f32,
	words:   [40]string, // on the buttons, this frame
	n_words: int,
}

app: App
store: [16384]u8

VERBS := [?]string{"LOOK", "MOVE", "GET", "OPEN", "PULL", "FLIP", "SHOOT", "RUN"}
// These say enough alone.
ALONE := [?]string{"RUN", "OPEN"}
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
	look_for_kept()
}

look_for_kept :: proc() {
	v, ok := gfx.store_get("story", store[:])
	app.kept = ok && strings.index_byte(v, '|') > 0
}

keep :: proc() {gfx.store_set("story", fmt.tprintf("%d|%s", app.seed, strings.to_string(app.orders)))}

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
	app.seed = (u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)) & 0xffffffffffff
	strings.builder_reset(&app.orders)
	app.playing, app.record = true, false
	put("THE MAD SCIENTIST'S DAUGHTER IS SHUT UP SOMEWHERE IN HIS HOUSE. YOU HAVE COME TO GET HER OUT.", DIM)
	put("", DIM)
	game.start(&app.g, app.seed)
	told()
	keep()
	gfx.tone(294, 160, .Triangle, 0.08)
	gfx.tone(392, 260, .Triangle, 0.08, 160)
}

go_on :: proc() {
	v, ok := gfx.store_get("story", store[:])
	cut := strings.index_byte(v, '|')
	if !ok || cut < 0 {return}
	seed, sok := strconv.parse_u64(v[:cut])
	if !sok {return}
	wipe()
	app.seed = seed
	strings.builder_reset(&app.orders)
	strings.write_string(&app.orders, v[cut + 1:])
	app.playing, app.record = true, false
	game.replay(&app.g, app.seed, strings.to_string(app.orders))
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
	game.replay(&app.g, app.seed, left)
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
	n := g.moves
	game.order(g, line)
	news := strings.contains(strings.to_string(g.out), "*")
	told()
	if keeps(line) {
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
	case g.end == .Blown:
		gfx.noise(1400, 0.16)
		gfx.tone(60, 1200, .Saw, 0.07)
	case g.monster != .None:
		for f, i in ([4]f32{880, 932, 880, 988}) {gfx.tone(f, 90, .Saw, 0.04, f32(i) * 80)}
	case g.end == .Caught:
		gfx.tone(196, 300, .Saw, 0.05)
		gfx.tone(131, 700, .Saw, 0.05, 280)
	case news:
		gfx.tone(587, 90, .Triangle, 0.08)
		gfx.tone(784, 140, .Triangle, 0.08, 90)
	case:
		gfx.tone(g.moves != n ? 220 : 330, 35, .Triangle, 0.05)
	}
}

// Orders that change nothing need not be kept, or taken back.
keeps :: proc(line: string) -> bool {
	for w in ([5]string{"HELP", "LOOK", "SCORE", "L ", "EXAMINE"}) {if strings.has_prefix(line, w) {return false}}
	return true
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
		gfx.zone(0, 0, W, 140, ID_UP)
		if app.back > 0 {
			gfx.zone(0, 150, W, 140, ID_DOWN)
			gfx.text_c(W / 2, 284, "- MORE BELOW -", GOLD)
		}
	}
	gfx.rect(0, 296, W, 18, PANEL)
	if g.end != .Going {
		draw_end()
		return
	}
	s := fmt.tprintf("> %s", string(app.input[:]))
	gfx.text(8, 301, s, WHITE)
	if int(app.t * 2) % 2 == 0 {gfx.rect(8 + gfx.text_width(s), 301, 7, 8, GOLD)}
	info := fmt.tprintf("%s%s%d MOVES", g.daughter ? "DAUGHTER  " : "", g.laser ? fmt.tprintf("LASER %d  ", g.shots) : "", g.moves)
	gfx.text(W - 8 - gfx.text_width(info), 301, info, g.daughter ? GOLD : DIM)
	cur := strings.trim_space(string(app.input[:]))
	scared := g.monster != .None
	for v, i in VERBS {
		on := cur == v
		hot := scared && i >= 6
		key(8 + i * 62, 320, 60, v, ID_VERB + i, !scared || hot, on || hot ? INK : TEXT, on || hot ? GOLD : BTN)
	}
	for d, i in WAYS {
		// what can be seen is lit; a shut door or a secret passage is not
		open := game.way(g, game.Dir(i)) > 0
		gfx.rect(8 + i * 83, 346, 80, 30, open && !scared ? 0x245038 : PANEL)
		gfx.text_c(48 + i * 83, 357, d, scared ? FAINT : open ? BLUE : DIM)
		if !scared {gfx.zone(7 + i * 83, 344, 82, 34, ID_DIR + i)}
	}
	draw_words()
	key(8, 456, 60, "ENTER", ID_ENTER, len(cur) > 0, INK, GOLD)
	key(72, 456, 60, "CLEAR", ID_CLEAR, len(cur) > 0)
	for a, i in ACTS {key(136 + i * 64, 456, 60, a, ID_ACT + i, true, GOLD)}
	gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)
	gfx.text(8, 438, scared ? "RUN, OR SHOOT IT. ANYTHING ELSE IS THE END OF YOU." : cur == "" ? "TAP A WORD TO LOOK AT IT, OR A VERB FIRST. OR TYPE." : "NOW A THING, OR ENTER.", DIM)
}

// Every thing here that has a word.
draw_words :: proc() {
	g := &app.g
	app.n_words = 0
	x := 8
	one :: proc(x: ^int, w: string, fg, bg: u32) {
		width := gfx.text_width(w) + 20
		if app.n_words == len(app.words) || x^ + width > W - 8 {return}
		gfx.rect(x^, 386, width, 26, bg)
		gfx.text_c(x^ + width / 2, 395, w, fg)
		gfx.zone(x^ - 1, 382, width + 2, 34, ID_WORD + app.n_words)
		app.words[app.n_words] = w
		app.n_words += 1
		x^ += width + 6
	}
	if g.monster != .None {
		one(&x, game.MONSTER[g.monster], INK, RED)
		return
	}
	if g.at == game.BEDROOM && !g.daughter {one(&x, "DAUGHTER", INK, GOLD)}
	if g.at == game.LAB && !g.laser {one(&x, "LASER", INK, GOLD)}
	s := game.ROOMS[g.at].words
	for w in strings.split_iterator(&s, ",") {if w != "" {one(&x, w, TEXT, 0x4c3468)}}
}

draw_end :: proc() {
	g := &app.g
	if g.end == .Free {
		gfx.text_c(W / 2, 326, "FREE!", GOLD, 4)
		gfx.text_c(W / 2, 370, app.record ? fmt.tprintf("%d MOVES, YOUR QUICKEST RESCUE YET.", g.moves) : fmt.tprintf("%d MOVES. YOUR QUICKEST: %d.", g.moves, app.best), WHITE)
		gfx.text_c(W / 2, 384, "THE WAYS IN THE HOUSE NEVER CHANGE. CAN YOU DO IT IN FEWER?", TEXT)
		gfx.button(W / 2 - 110, 408, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		gfx.text_c(W / 2, 330, g.end == .Blown ? "BLOWN SKY-HIGH" : "ONE GUEST MORE IN THE HOUSE", RED, 2)
		gfx.text_c(W / 2, 356, "UNLESS YOU TAKE THAT BACK.", TEXT)
		gfx.button(80, 390, "TAKE IT BACK", ID_ACT + 1, INK, GOLD, 2)
		gfx.button(330, 390, "START AGAIN", ID_PLAY, TEXT, BTN)
		gfx.text(330, 412, "(ENTER)", DIM)
	}
	gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	// the house on its hill, one window lit, and now and then lightning
	flash := app.t - f32(int(app.t / 5)) * 5 < 0.12 || int(app.t * 20) % 100 == 5
	gfx.rect(0, 0, W, 160, flash ? 0x6c5c94 : 0x241838)
	for i in 0 ..< 20 {
		w := 40 - (i - 10) * (i - 10) / 3
		gfx.rect(90 - w / 2, 50 + i * 2, w, 2, 0xe8e0b0)
	}
	for i in 0 ..< 64 {
		h := 10 + 26 * (32 - abs(i - 38)) / 32
		gfx.rect(i * 8, 160 - max(h, 6), 8, max(h, 6), 0x08040c)
	}
	house: u32 = 0x08040c
	gfx.rect(236, 84, 120, 50, house)
	gfx.rect(228, 82, 136, 5, house)
	gfx.rect(320, 56, 30, 40, house)
	for i in 0 ..< 11 {
		gfx.rect(316 + i * 2, 56 - i * 2, 38 - i * 4, 2, house)
		gfx.rect(236 + i * 3, 82 - i * 2, 70 - i * 6, 2, house)
	}
	lit := int(app.t * 3) % 7 != 0
	gfx.rect(330, 64, 10, 14, lit ? 0x80f8a0 : 0x306040)
	gfx.rect(252, 98, 10, 14, GOLD)
	gfx.rect(270, 98, 10, 14, 0x3c2c10)
	gfx.rect(290, 112, 12, 22, 0x3c2c50)
	gfx.rect(320, 104, 10, 12, 0x3c2c10)
	for i in 0 ..< 16 {gfx.rect(i * 32 + 6, 138, 2, 22, 0x483860)}
	gfx.rect(0, 144, W, 1, 0x483860)
	gfx.text_c(W / 2, 12, "MAD SCIENTIST", GOLD, 3)
	lines := [?]string {
		"HE HAS SHUT HIS DAUGHTER UP IN HIS HAUNTED HOUSE, AND HE IS",
		"BREWING SOMETHING THAT WILL BLOW IT OFF THE MAP. GET HER OUT",
		"BEFORE IT DOES.",
		"",
		"THE HOUSE IS FULL OF HIDDEN WAYS, AND NOT EVERY DOOR LETS YOU",
		"BACK. YOU MAY MEET A GHOST OR A SKELETON. YOU CAN RUN.",
		"",
		"SAY WHAT TO DO IN ONE OR TWO WORDS: SOUTH, OPEN DOOR, LOOK.",
		"TYPE THEM OR TAP THEM. UNDO TAKES BACK ANY STEP.",
	}
	for l, i in lines {gfx.text(10, 176 + i * 15, l, TEXT)}
	gfx.button(W / 2 - 100, 322, "START (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.kept {gfx.button(W / 2 - 68, 358, "C: GO ON", ID_KEPT, TEXT, BTN, 2)}
	if app.best > 0 {gfx.text_c(W / 2, 398, fmt.tprintf("YOUR QUICKEST RESCUE: %d MOVES", app.best), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"MAD SCIENTIST\" BY THOMAS HAMLIN III", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, NOVEMBER 1980).", DIM)
}
