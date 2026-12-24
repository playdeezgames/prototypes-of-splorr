#+build js
package main

// Lost Dutchman's Gold's page: the story above, a line to type on, and under it every word that is of use here, to be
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

BG :: 0x140e08
PANEL :: 0x241a10
TEXT :: 0xf0dcc0
DIM :: 0xa08866
FAINT :: 0x5c4a34
GOLD :: 0xf6c040
RED :: 0xf07850
WHITE :: 0xffffff
BTN :: 0x38281a
BLUE :: 0x90c0d8
INK :: 0x140e08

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
	is_way:  [40]bool,
	n_words: int,
}

app: App
store: [16384]u8

VERBS := [?]string{"LOOK", "TAKE", "DROP", "PUT", "GIVE", "GO", "CLIMB", "DIG", "UNLOCK", "LIGHT", "FILL", "SHOOT", "LEAD", "FOLLOW", "LISTEN", "INVENTORY"}
// These say enough alone.
ALONE := [?]string{"DIG", "UNLOCK", "LIGHT", "FILL", "LEAD", "FOLLOW", "LISTEN", "INVENTORY"}
DIRS := [?]string{"NORTH", "EAST", "SOUTH", "WEST", "HELP", "UNDO"}

ID_PLAY :: 1
ID_KEPT :: 2
ID_MENU :: 3
ID_ENTER :: 4
ID_CLEAR :: 5
ID_UP :: 6
ID_DOWN :: 7
ID_VERB :: 100
ID_DIR :: 130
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
	put("THEY SAY A DUTCHMAN FOUND GOLD IN THESE MOUNTAINS AND DIED BEFORE HE COULD SAY WHERE. THIS WAS HIS SHACK.", DIM)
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
	turns, stored := g.turns, game.stored(g)
	game.order(g, line)
	news := strings.contains(strings.to_string(g.out), "*")
	told()
	if g.turns != turns {
		if strings.builder_len(app.orders) > 0 {strings.write_byte(&app.orders, '|')}
		strings.write_string(&app.orders, line)
		keep()
	}
	switch {
	case g.end == .Rich:
		if app.best == 0 || g.turns < app.best {
			app.best, app.record = g.turns, true
			gfx.store_set("best", fmt.tprintf("%d", g.turns))
		}
		gfx.store_set("story", "")
		for f, i in ([6]f32{392, 494, 587, 784, 587, 784}) {gfx.tone(f, 170, .Square, 0.05, f32(i) * 150)}
	case g.end == .Dead:
		gfx.tone(196, 300, .Saw, 0.05)
		gfx.tone(131, 700, .Saw, 0.05, 280)
	case game.stored(g) > stored:
		for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 110, .Square, 0.05, f32(i) * 100)}
	case news:
		gfx.tone(587, 90, .Triangle, 0.08)
		gfx.tone(784, 140, .Triangle, 0.08, 90)
	case:
		gfx.tone(330, 35, .Triangle, 0.05)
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
	if cur == "" {cur = app.is_way[i] ? "GO" : "LOOK"}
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
	case c >= 'A' && c <= 'Z' || c == ' ' || c == '\'':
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
	case ID_DIR ..< ID_DIR + len(DIRS):
		write(DIRS[id - ID_DIR])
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
	info := fmt.tprintf("TURN %d  STORED %d/4%s", g.turns, game.stored(g), g.lit ? fmt.tprintf("  OIL %d", g.oil) : "")
	gfx.text(W - 8 - gfx.text_width(info), 301, info, g.lit && g.oil <= 10 ? RED : DIM)
	cur := strings.trim_space(string(app.input[:]))
	for v, i in VERBS {
		on := cur == v
		key(8 + i % 8 * 62, 318 + i / 8 * 23, 60, v == "INVENTORY" ? "HAVE" : v, ID_VERB + i, true, on ? INK : TEXT, on ? GOLD : BTN)
	}
	for d, i in DIRS {
		on := i > 3 || !game.dark(g) && game.leads(g, game.Dir(i)) != .Nowhere || game.dark(g)
		key(8 + i * 62, 366, 60, d, ID_DIR + i, on, i > 3 ? GOLD : BLUE)
	}
	key(8 + 6 * 62, 366, 60, "ENTER", ID_ENTER, len(cur) > 0, INK, GOLD)
	key(8 + 7 * 62, 366, 60, "CLEAR", ID_CLEAR, len(cur) > 0)
	draw_words()
	gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)
	gfx.text(8, 464, cur == "" ? "TAP A WORD TO LOOK, OR A VERB FIRST. OR TYPE." : "NOW A THING, OR ENTER.", DIM)
}

// Every word of use here: what lies about, what you hold, and where you could go.
draw_words :: proc() {
	g := &app.g
	app.n_words = 0
	x, y := 8, 392
	one :: proc(x, y: ^int, w: string, way: bool, fg, bg: u32) {
		if app.n_words == len(app.words) {return}
		width := gfx.text_width(w) + 12
		if x^ + width > W - 8 {
			x^ = 8
			y^ += 23
		}
		if y^ > 440 {return}
		key(x^, y^, width, w, ID_WORD + app.n_words, true, fg, bg)
		app.words[app.n_words], app.is_way[app.n_words] = w, way
		app.n_words += 1
		x^ += width + 4
	}
	blind := game.dark(g)
	if !blind {
		for t in game.Thing {if t != .None && game.here(g, t) {one(&x, &y, game.ITEMS[t].word, false, TEXT, 0x4a3a24)}}
	}
	for t in game.Thing {if t != .None && game.has(g, t) {one(&x, &y, game.ITEMS[t].word, false, GOLD, BTN)}}
	if game.bags_near(g) {
		for t in game.Thing {if g.kind[t] == .Bags {one(&x, &y, game.ITEMS[t].word, false, DIM, BTN)}}
	}
	if !blind {for w in game.SPOTS[g.at].ways {one(&x, &y, w.word, true, BLUE, BTN)}}
	if g.at == .Shack && g.trap {one(&x, &y, "TRAPDOOR", true, BLUE, BTN)}
}

draw_end :: proc() {
	g := &app.g
	if g.end == .Rich {
		gfx.text_c(W / 2, 330, "RICH!", GOLD, 4)
		gfx.text_c(W / 2, 374, app.record ? fmt.tprintf("%d TURNS, YOUR SHORTEST YET.", g.turns) : fmt.tprintf("%d TURNS. YOUR SHORTEST: %d.", g.turns, app.best), TEXT)
		gfx.button(W / 2 - 110, 400, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		gfx.text_c(W / 2, 330, "THE STORY ENDS HERE", RED, 2)
		gfx.text_c(W / 2, 356, "UNLESS YOU TAKE THAT BACK.", TEXT)
		gfx.button(80, 390, "TAKE IT BACK", ID_DIR + 5, INK, GOLD, 2)
		gfx.button(330, 390, "NEW STORY", ID_PLAY, TEXT, BTN)
		gfx.text(330, 412, "(ENTER)", DIM)
	}
	gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	// the mountains, the Needle, and the sun going down
	gfx.rect(0, 0, W, 150, 0x3a1c18)
	gfx.rect(0, 90, W, 60, 0x6a3018)
	for i in 0 ..< 24 {
		w := 60 - (i - 12) * (i - 12) / 4
		gfx.rect(384 - w / 2, 84 + i * 2, w, 2, GOLD)
	}
	for i in 0 ..< 128 {
		a, b := i * 13 % 23, i * 7 % 31
		h := 26 + (a > 11 ? 23 - a : a) + (b > 15 ? 31 - b : b) / 2 + (i > 58 && i < 66 ? 62 - abs(i - 62) * 12 : 0)
		gfx.rect(i * 4, 150 - h, 4, h, 0x20100c)
	}
	gfx.text_c(W / 2, 16, "LOST DUTCHMAN'S GOLD", GOLD, 3)
	lines := [?]string {
		"SOMEWHERE IN THE SUPERSTITION MOUNTAINS OF ARIZONA THERE IS A",
		"MINE, AND THE ONE MAN WHO KNEW THE WAY IS DEAD. YOU HAVE HIS",
		"SHACK, HIS SHOVEL, AND, IF YOU ARE POLITE, HIS MULE.",
		"",
		"BRING FOUR TREASURES TO THE SALOON IN THE GHOST TOWN.",
		"",
		"SAY WHAT TO DO IN ONE OR TWO WORDS: LOOK BED, TAKE SHOVEL,",
		"NORTH. TYPE THEM OR TAP THEM. UNDO TAKES BACK ANY STEP, EVEN",
		"THE LAST ONE YOU EVER TAKE.",
	}
	for l, i in lines {gfx.text(10, 166 + i * 15, l, TEXT)}
	gfx.button(W / 2 - 96, 316, "START (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.kept {gfx.button(W / 2 - 96, 352, "C: GO ON", ID_KEPT, TEXT, BTN, 2)}
	if app.best > 0 {gfx.text_c(W / 2, 394, fmt.tprintf("YOUR SHORTEST WAY TO RICHES: %d TURNS", app.best), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"LOST DUTCHMAN'S GOLD\" BY TERI LI", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JULY 1980).", DIM)
}
