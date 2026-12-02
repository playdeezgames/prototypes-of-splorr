#+build js
package main

// German Word Quiz's page: the five tests, a keyboard with umlauts, scores kept. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"
import game "../game"
import "proto:gfx"

W :: 512
H :: 320

BG :: 0x101418
PANEL :: 0x1c2228
TEXT :: 0xeae6da
DIM :: 0x8a908e
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x262e36
BTN_LIT :: 0x3a4652
INK :: 0x101418

Screen :: enum {
	Menu,
	Setup,
	Splash, // line 2540: "I JUST LOVE DOING THIS"
	Quiz,
	Results,
}

App :: struct {
	screen:   Screen,
	mode:     game.Mode,
	ask:      game.Ask,
	count:    int,
	z:        game.Quiz,
	p:        game.Progress,
	input:    [dynamic]u8,
	t:        f32,
	splash:   f32,
	note:     string, // feedback under the question
	note_col: u32,
	note_t:   f32, // > 0: the note is showing and the next question waits (choice modes)
	pending:  bool, // a choice answer is being shown before moving on
	sel_left: int, // matching: the English row picked, or -1
	match_res: [game.MATCH]int, // 0 not tried, 1 right, 2 wrong; by left row
	match_with: [game.MATCH]int, // the right row each left row was paired with
	best:     [game.Mode][3]int,
	new_best: bool,
}

app: App

COUNTS := [3]int{10, 20, 40}
DRILL_COUNTS := [3]int{10, 20, game.N_WORDS}

MODE_NAMES := [game.Mode]string {
	.Drill      = "DRILL",
	.Choice     = "MULTIPLE CHOICE",
	.True_False = "TRUE AND FALSE",
	.Matching   = "MATCHING",
	.Fill       = "FILL IN THE BLANK",
}
MODE_NOTES := [game.Mode]string {
	.Drill      = "(VERY SIMPLE)",
	.Choice     = "(A BIT HARDER)",
	.True_False = "(YOU MIGHT OUTGUESS THIS ONE)",
	.Matching   = "(LUCK STILL MIGHT PULL YOU THROUGH)",
	.Fill       = "(YOU MUST KNOW YOUR SUBJECT)",
}

ID_MODE :: 1 // + mode
ID_COUNT :: 10 // + index
ID_ASK :: 20 // + ask
ID_GO :: 30
ID_BACK :: 31
ID_REDO :: 32
ID_MENU :: 33
ID_STOP :: 34
ID_OPT :: 40 // + option
ID_TRUE :: 50
ID_FALSE :: 51
ID_LEFT :: 60 // + row
ID_RIGHT :: 80 // + row
ID_KEY :: 300 // + code point
ID_DEL :: 600
ID_SPACE :: 601
ID_ENTER :: 602

KEYROWS := [3]string{"QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"}
UMLAUTS := [3]rune{'Ä', 'Ö', 'Ü'}

main :: proc() {
	app.count = 0
	app.sel_left = -1
	buf: [512]u8
	if v, ok := gfx.store_get("trouble", buf[:]); ok && len(v) == game.N_WORDS {
		for i in 0 ..< game.N_WORDS {app.p.trouble[i] = u8(clamp(int(v[i]) - '0', 0, 9))}
	}
	if v, ok := gfx.store_get("typed", buf[:]); ok && len(v) == game.N_WORDS {
		for i in 0 ..< game.N_WORDS {
			b := int(v[i]) - '0'
			app.p.typed[i][0] = b & 1 != 0
			app.p.typed[i][1] = b & 2 != 0
		}
	}
	for m in game.Mode {
		for c in 0 ..< 3 {
			if v, ok := gfx.store_get(fmt.tprintf("best%d_%d", int(m), c), buf[:64]); ok {
				if n, nok := strconv.parse_int(v); nok && n >= 0 {app.best[m][c] = n}
			}
		}
	}
	game.seed_random(u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
}

save_progress :: proc() {
	t: [game.N_WORDS]u8
	for i in 0 ..< game.N_WORDS {t[i] = '0' + app.p.trouble[i]}
	gfx.store_set("trouble", string(t[:]))
	for i in 0 ..< game.N_WORDS {
		b: u8 = 0
		if app.p.typed[i][0] {b |= 1}
		if app.p.typed[i][1] {b |= 2}
		t[i] = '0' + b
	}
	gfx.store_set("typed", string(t[:]))
}

typed_mode :: proc() -> bool {
	return app.mode == .Drill || app.mode == .Fill
}

uses_ask :: proc(m: game.Mode) -> bool {
	return m == .Choice || m == .True_False || m == .Fill
}

count_value :: proc() -> int {
	if app.mode == .Matching {return game.MATCH}
	return app.mode == .Drill ? DRILL_COUNTS[app.count] : COUNTS[app.count]
}

pick_mode :: proc(m: game.Mode) {
	app.mode = m
	app.screen = .Setup
}

begin :: proc() {
	game.start(&app.z, &app.p, app.mode, app.ask, count_value())
	clear(&app.input)
	set_note("")
	app.note_t = 0
	app.pending = false
	app.sel_left = -1
	app.match_res = {}
	app.match_with = {}
	app.new_best = false
	app.screen = .Splash
	app.splash = 1.1
}

finish :: proc() {
	save_progress()
	z := &app.z
	slot := app.mode == .Matching ? 0 : app.count
	if z.points > app.best[app.mode][slot] {
		app.best[app.mode][slot] = z.points
		gfx.store_set(fmt.tprintf("best%d_%d", int(app.mode), slot), fmt.tprintf("%d", z.points))
		app.new_best = z.points > 0
	}
	app.screen = .Results
	gfx.tone(523, 100, .Square, 0.04); gfx.tone(659, 100, .Square, 0.04, 110); gfx.tone(784, 220, .Square, 0.04, 220)
}

// Notes outlive the frame, so they are kept off the temp allocator.
set_note :: proc(s: string) {
	delete(app.note)
	app.note = strings.clone(s)
}

good :: proc(got: int, extra := "") {
	set_note(fmt.tprintf("BRAVO: YOU GOT IT ! +%d%s", got, extra))
	if got == 0 {set_note(fmt.tprintf("RIGHT%s", extra))}
	app.note_col = GREEN
	gfx.tone(880, 70, .Square, 0.04)
	gfx.tone(1320, 110, .Square, 0.04, 70)
}

bad :: proc(s: string) {
	set_note(s)
	app.note_col = RED
	gfx.tone(160, 220, .Square, 0.05)
}

submit_typed :: proc() {
	z := &app.z
	line := strings.clone(string(app.input[:]), context.temp_allocator)
	clear(&app.input)
	up := strings.to_upper(strings.trim_space(line), context.temp_allocator)
	if up == "HELP" {
		// lines 3025 and 7110: HELP stops the test
		finish()
		return
	}
	_, wanted, _ := game.prompt_word(z)
	was_retry := z.retry
	v, got := game.answer_typed(z, &app.p, line)
	switch v {
	case .Wrong:
		if app.mode == .Drill {
			bad("WRONG PLEASE REDO THE PROBLEM")
		} else {
			bad(fmt.tprintf("WRONG. THE CORRECT ANSWER IS: %s. PLEASE FILL IN THE CORRECT ANSWER", wanted))
		}
	case .Right:
		good(got, was_retry ? " (NO POINTS ON A REDO)" : "")
		if was_retry {set_note("RIGHT. ON YOU GO")}
	case .Right_But_Umlaut:
		good(got, fmt.tprintf(" (MIND THE UMLAUT: %s)", wanted))
	}
	if z.done {finish()}
}

choose_option :: proc(o: int) {
	z := &app.z
	if app.pending || z.done {return}
	q := game.current(z)
	right_word := game.WORDS[q.word]
	right, got := game.answer_choice(z, &app.p, o)
	if right {good(got)} else {bad(fmt.tprintf("WRONG: %s IS %s", q.for_german ? right_word.en : right_word.de, q.for_german ? right_word.de : right_word.en))}
	app.pending = true
	app.note_t = right ? 0.8 : 1.8
}

choose_tf :: proc(says: bool) {
	z := &app.z
	if app.pending || z.done {return}
	q := game.current(z)
	w := game.WORDS[q.word]
	right, got := game.answer_true_false(z, &app.p, says)
	if right {
		good(got)
	} else {
		bad(fmt.tprintf("WRONG: %s IS %s", w.en, w.de))
	}
	app.pending = true
	app.note_t = right ? 0.8 : 1.8
}

pick_left :: proc(i: int) {
	if i < 0 || i >= game.MATCH || app.z.matched[i] {return}
	app.sel_left = i
	gfx.tone(660, 30, .Triangle, 0.04)
}

pick_right :: proc(j: int) {
	z := &app.z
	i := app.sel_left
	if i < 0 || j < 0 || j >= game.MATCH || game.right_used(z, j) {return}
	right, got := game.answer_match(z, &app.p, i, j)
	app.match_res[i] = right ? 1 : 2
	app.match_with[i] = j
	en := game.WORDS[z.left[i]]
	if right {
		good(got, fmt.tprintf(": %s MATCHES WITH %s", en.en, en.de))
	} else {
		bad(fmt.tprintf("WRONG: %s MATCHES WITH %s", en.en, en.de))
	}
	app.sel_left = -1
	if z.done {app.pending = true; app.note_t = 1.4}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	switch app.screen {
	case .Splash:
		app.splash -= d
		if app.splash <= 0 {app.screen = .Quiz}
	case .Quiz:
		if app.pending {
			app.note_t -= d
			if app.note_t <= 0 {
				app.pending = false
				if app.mode != .Matching {set_note("")}
				if app.z.done {finish()}
			}
		}
	case .Menu, .Setup, .Results:
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

type_rune :: proc(r: rune) {
	if len(app.input) >= 40 {return}
	b, n := utf8.encode_rune(r)
	for i in 0 ..< n {append(&app.input, b[i])}
}

backspace :: proc() {
	if len(app.input) == 0 {return}
	_, n := utf8.decode_last_rune(app.input[:])
	for _ in 0 ..< n {pop(&app.input)}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	switch app.screen {
	case .Menu:
		if c >= '1' && c <= '5' {pick_mode(game.Mode(c - '1'))}
	case .Setup:
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			begin()
		case gfx.KEY_ESCAPE:
			app.screen = .Menu
		case 'A', 'B', 'C':
			app.count = c - 'A'
		case 'E':
			app.ask = .For_German
		case 'G':
			app.ask = .For_English
		case 'R':
			app.ask = .Mixed
		}
	case .Splash:
	case .Results:
		switch c {
		case '1', gfx.KEY_ENTER, gfx.KEY_SPACE:
			begin()
		case '2', gfx.KEY_ESCAPE:
			app.screen = .Menu
		}
	case .Quiz:
		if c == gfx.KEY_ESCAPE {finish(); return}
		switch app.mode {
		case .Drill, .Fill:
			switch {
			case c == gfx.KEY_ENTER:
				if down == 1 && len(app.input) > 0 {submit_typed()}
			case c == gfx.KEY_BACKSPACE:
				backspace()
			case c == 196 || c == 214 || c == 220:
				type_rune(rune(c))
			case c >= 32 && c < 127:
				type_rune(rune(c))
			}
		case .Choice:
			if c >= '1' && c <= '4' {choose_option(c - '1')}
		case .True_False:
			if c == '1' || c == 'T' {choose_tf(true)}
			if c == '2' || c == 'F' {choose_tf(false)}
		case .Matching:
			n := c == '0' ? 9 : c - '1'
			if c >= '0' && c <= '9' {
				if app.sel_left < 0 {pick_left(n)} else {pick_right(n)}
			}
			if c == gfx.KEY_BACKSPACE {app.sel_left = -1}
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_MODE && id < ID_MODE + len(game.Mode):
		pick_mode(game.Mode(id - ID_MODE))
	case id >= ID_COUNT && id < ID_COUNT + 3:
		app.count = id - ID_COUNT
	case id >= ID_ASK && id < ID_ASK + 3:
		app.ask = game.Ask(id - ID_ASK)
	case id == ID_GO || id == ID_REDO:
		begin()
	case id == ID_BACK || id == ID_MENU:
		app.screen = .Menu
	case id == ID_STOP:
		finish()
	case id >= ID_OPT && id < ID_OPT + 4:
		choose_option(id - ID_OPT)
	case id == ID_TRUE:
		choose_tf(true)
	case id == ID_FALSE:
		choose_tf(false)
	case id >= ID_LEFT && id < ID_LEFT + game.MATCH:
		pick_left(id - ID_LEFT)
	case id >= ID_RIGHT && id < ID_RIGHT + game.MATCH:
		pick_right(id - ID_RIGHT)
	case id >= ID_KEY && id < ID_DEL:
		type_rune(rune(id - ID_KEY))
	case id == ID_DEL:
		backspace()
	case id == ID_SPACE:
		type_rune(' ')
	case id == ID_ENTER:
		if len(app.input) > 0 {submit_typed()}
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Menu:
		draw_menu()
	case .Setup:
		draw_setup()
	case .Splash:
		gfx.text_c(W / 2, H / 2 - 8, "I JUST LOVE DOING THIS", GOLD, 2)
	case .Quiz:
		draw_quiz()
	case .Results:
		draw_results()
	}
}

draw_menu :: proc() {
	gfx.text_c(W / 2, 14, "GERMAN WORD QUIZ", GOLD, 3)
	gfx.text_c(W / 2, 48, "SUBJECT: ENGLISH AND GERMAN, 126 WORDS", TEXT)
	gfx.text_c(W / 2, 66, "HOW WOULD YOU LIKE TO TAKE YOUR TEST ????", DIM)
	for m in game.Mode {
		y := 88 + int(m) * 26
		label := fmt.tprintf("%d  %s", int(m) + 1, MODE_NAMES[m])
		gfx.button(60, y, label, ID_MODE + int(m), TEXT, BTN)
		gfx.text(60 + gfx.text_width(label) + 20, y + 4, MODE_NOTES[m], DIM)
	}
	g := game.typed_count(&app.p, true)
	e := game.typed_count(&app.p, false)
	gfx.text_c(W / 2, 228, fmt.tprintf("TYPED RIGHT SO FAR: %d OF 126 IN GERMAN, %d OF 126 IN ENGLISH", g, e), DIM)
	gfx.text_c(W / 2, 270, "AFTER \"GERMAN WORD QUIZ\" BY COMPUTER GRAPHICS (SOFTSIDE, JUNE 1979).", DIM)
	gfx.text_c(W / 2, 282, "ITS 126 WORDS, WITH THE GERMAN CHECKED AND MENDED WHERE IT HAD SLIPPED.", DIM)
	gfx.text_c(W / 2, 294, "UMLAUTS MAY BE TYPED AS AE, OE AND UE; SS FOR THE SHARP S.", DIM)
}

draw_setup :: proc() {
	m := app.mode
	gfx.text_c(W / 2, 18, MODE_NAMES[m], GOLD, 2)
	gfx.text_c(W / 2, 40, MODE_NOTES[m], DIM)
	y := 70
	if m != .Matching {
		gfx.text(60, y + 4, "HOW MANY QUESTIONS", DIM)
		x := 220
		for i in 0 ..< 3 {
			n := m == .Drill ? DRILL_COUNTS[i] : COUNTS[i]
			label := fmt.tprintf("%c %d", 'A' + i, n)
			if m == .Drill && n == game.N_WORDS {label = "C ALL 126 IN ORDER"}
			lit := app.count == i
			gfx.button(x, y, label, ID_COUNT + i, lit ? INK : TEXT, lit ? GOLD : BTN)
			x += gfx.text_width(label) + 20
		}
		y += 30
	} else {
		gfx.text_c(W / 2, y + 4, "TEN ENGLISH WORDS BESIDE THEIR GERMAN, SHUFFLED.", TEXT)
		y += 30
	}
	if uses_ask(m) {
		gfx.text(60, y + 4, "SHOW", DIM)
		asks := [3]string{"E ENGLISH", "G GERMAN", "R RANDOM"}
		x := 220
		for i in 0 ..< 3 {
			lit := int(app.ask) == i
			gfx.button(x, y, asks[i], ID_ASK + i, lit ? INK : TEXT, lit ? GOLD : BTN)
			x += gfx.text_width(asks[i]) + 20
		}
		y += 30
	}
	switch m {
	case .Drill:
		gfx.text_c(W / 2, y + 10, "EACH PAIR IS SHOWN; TYPE THE ENGLISH, THEN THE GERMAN.", TEXT)
	case .Choice:
		gfx.text_c(W / 2, y + 10, "PICK THE RIGHT WORD OF FOUR (1 TO 4).", TEXT)
	case .True_False:
		gfx.text_c(W / 2, y + 10, "1 TRUE OR 2 FALSE.", TEXT)
	case .Matching:
		gfx.text_c(W / 2, y + 10, "PICK A NUMBER ON THE LEFT, THEN ITS MATCH ON THE RIGHT.", TEXT)
	case .Fill:
		gfx.text_c(W / 2, y + 10, "TYPE THE MISSING WORD. A MISS SHOWS THE ANSWER TO TYPE.", TEXT)
	}
	slot := m == .Matching ? 0 : app.count
	if app.best[m][slot] > 0 {gfx.text_c(W / 2, y + 32, fmt.tprintf("BEST: %d POINTS", app.best[m][slot]), DIM)}
	gfx.button(W / 2 - 60, 230, "BEGIN (ENTER)", ID_GO, INK, GOLD)
	gfx.button(W / 2 + 50, 230, "BACK", ID_BACK, TEXT, BTN)
}

status_line :: proc() {
	z := &app.z
	gfx.rect(0, 0, W, 18, PANEL)
	n := app.mode == .Matching ? z.tries : z.at
	gfx.text(6, 5, fmt.tprintf("%s  %d/%d", MODE_NAMES[app.mode], min(n + 1, z.count), z.count), DIM)
	s := fmt.tprintf("RIGHT %d  WRONG %d  STREAK %d  POINTS %d", z.right, z.wrong, z.streak, z.points)
	gfx.text(W - 6 - gfx.text_width(s), 5, s, TEXT)
}

draw_note :: proc(y: int) {
	if app.note == "" {return}
	// wrap long notes to two lines
	s := app.note
	if gfx.text_width(s) > W - 16 {
		cut := len(s) / 2
		for i := cut; i < len(s); i += 1 {if s[i] == ' ' {cut = i; break}}
		gfx.text_c(W / 2, y, s[:cut], app.note_col)
		gfx.text_c(W / 2, y + 12, strings.trim_space(s[cut:]), app.note_col)
	} else {
		gfx.text_c(W / 2, y, s, app.note_col)
	}
}

draw_quiz :: proc() {
	status_line()
	z := &app.z
	switch app.mode {
	case .Drill, .Fill:
		draw_typed()
	case .Choice:
		q := game.current(z)
		w := game.WORDS[q.word]
		gfx.text_c(W / 2, 44, q.for_german ? w.en : w.de, GOLD, 2)
		gfx.text_c(W / 2, 66, q.for_german ? "ENGLISH IS (IN GERMAN):" : "GERMAN WORD IS (IN ENGLISH):", DIM)
		for i in 0 ..< 4 {
			o := game.WORDS[q.options[i]]
			label := fmt.tprintf("%d. %s", i + 1, q.for_german ? o.de : o.en)
			col := u32(TEXT)
			bg := u32(BTN)
			if app.pending && i == q.answer {bg = 0x2e4a2a}
			gfx.button(140, 88 + i * 26, label, ID_OPT + i, col, bg)
		}
		draw_note(200)
		gfx.button(W - 70, H - 26, "STOP", ID_STOP, DIM, BTN)
	case .True_False:
		q := game.current(z)
		w := game.WORDS[q.word]
		o := game.WORDS[q.shown]
		gfx.text_c(W / 2, 40, "TRUE FALSE TEST", DIM)
		if q.for_german {
			gfx.text_c(W / 2, 70, fmt.tprintf("%s, ENGLISH IS", w.en), TEXT, 2)
			gfx.text_c(W / 2, 96, o.de, GOLD, 2)
		} else {
			gfx.text_c(W / 2, 70, fmt.tprintf("%s, GERMAN WORD IS", w.de), TEXT, 2)
			gfx.text_c(W / 2, 96, o.en, GOLD, 2)
		}
		gfx.text_c(W / 2, 128, "IS THE ABOVE STATEMENT 1. TRUE OR 2. FALSE", DIM)
		gfx.button(W / 2 - 110, 148, "1 TRUE", ID_TRUE, INK, GREEN)
		gfx.button(W / 2 + 40, 148, "2 FALSE", ID_FALSE, INK, RED)
		draw_note(200)
		gfx.button(W - 70, H - 26, "STOP", ID_STOP, DIM, BTN)
	case .Matching:
		draw_matching()
	}
}

draw_typed :: proc() {
	z := &app.z
	shown, _, wants_german := game.prompt_word(z)
	if app.mode == .Drill {
		w := game.WORDS[game.current(z).word]
		gfx.text_c(W / 2, 30, fmt.tprintf("%s, ENGLISH IS %s", w.en, w.de), DIM)
		gfx.text_c(W / 2, 42, "TYPE ( HELP ) TO STOP DRILL", DIM)
	} else {
		gfx.text_c(W / 2, 30, "FILL IN THE BLANK  (ENTER HELP TO QUIT)", DIM)
	}
	label := wants_german ? fmt.tprintf("%s, ENGLISH IS", shown) : fmt.tprintf("%s, GERMAN WORD IS", shown)
	gfx.text_c(W / 2, 64, label, TEXT, 2)
	in_s := string(app.input[:])
	box_w := 300
	gfx.rect(W / 2 - box_w / 2, 88, box_w, 24, PANEL)
	gfx.frame(W / 2 - box_w / 2, 88, box_w, 24, z.retry ? RED : GOLD)
	tw := gfx.text_width(in_s, 2)
	gfx.text(W / 2 - tw / 2, 92, in_s, TEXT, 2)
	if int(app.t * 2) % 2 == 0 {gfx.rect(W / 2 + tw / 2 + 2, 92, 10, 16, TEXT)}
	draw_note(122)
	draw_keyboard(160)
}

draw_keyboard :: proc(y0: int) {
	KW :: 34
	KH :: 24
	for row, r in KEYROWS {
		x0 := 20 + r * 16
		for i in 0 ..< len(row) {
			bx := x0 + i * (KW + 4)
			by := y0 + r * (KH + 4)
			gfx.rect(bx, by, KW, KH, BTN)
			gfx.frame(bx, by, KW, KH, DIM)
			buf := [1]u8{row[i]}
			gfx.text(bx + 13, by + 8, string(buf[:]), TEXT)
			gfx.zone(bx, by, KW, KH, ID_KEY + int(row[i]))
		}
	}
	// the umlauts beside the middle and bottom rows
	for u, i in UMLAUTS {
		bx := 20 + 9 * (KW + 4) + 16 + 8 + i * (KW + 4)
		by := y0 + (KH + 4)
		if i == 2 {bx = 20 + 32 + 7 * (KW + 4) + 8; by = y0 + 2 * (KH + 4)}
		if i == 1 {bx = 20 + 9 * (KW + 4) + 16 + 8 + (KW + 4)}
		gfx.rect(bx, by, KW, KH, 0x2c3a2c)
		gfx.frame(bx, by, KW, KH, GOLD)
		b, n := utf8.encode_rune(u)
		gfx.text(bx + 13, by + 8, string(b[:n]), GOLD)
		gfx.zone(bx, by, KW, KH, ID_KEY + int(u))
	}
	by := y0 + 3 * (KH + 4)
	gfx.button(60, by + 2, "SPACE", ID_SPACE, TEXT, BTN)
	gfx.button(140, by + 2, "DEL", ID_DEL, TEXT, BTN)
	gfx.button(200, by + 2, "ENTER", ID_ENTER, INK, GOLD)
	gfx.button(W - 70, by + 2, "STOP", ID_STOP, DIM, BTN)
}

draw_matching :: proc() {
	z := &app.z
	gfx.text(40, 26, "ENGLISH", GOLD)
	gfx.text(280, 26, "GERMAN", GOLD)
	for i in 0 ..< game.MATCH {
		y := 40 + i * 18
		num := (i + 1) % 10
		en := game.WORDS[z.left[i]].en
		col := u32(TEXT)
		bg := u32(BTN)
		if app.match_res[i] == 1 {col = GREEN; bg = 0x1e3020} else if app.match_res[i] == 2 {col = RED; bg = 0x34201c}
		if app.sel_left == i {bg = BTN_LIT}
		gfx.button(40, y, fmt.tprintf("%d. %s", num, en), ID_LEFT + i, col, bg)
		de := game.WORDS[z.right_col[i]].de
		used := game.right_used(z, i)
		gfx.button(280, y, fmt.tprintf("%d. %s", num, de), ID_RIGHT + i, used ? DIM : TEXT, used ? BG : BTN)
	}
	hint := app.sel_left < 0 ? "PICK AN ENGLISH WORD (1 TO 0)" : fmt.tprintf("NOW ITS MATCH FOR %s", game.WORDS[z.left[app.sel_left]].en)
	gfx.text_c(W / 2, 228, hint, DIM)
	draw_note(246)
	gfx.button(W - 70, H - 26, "STOP", ID_STOP, DIM, BTN)
}

draw_results :: proc() {
	z := &app.z
	gfx.text_c(W / 2, 30, MODE_NAMES[app.mode], DIM)
	gfx.text_c(W / 2, 56, fmt.tprintf("YOU GOT %d ANSWERS RIGHT & %d WRONG", z.right, z.wrong), TEXT, 2)
	gfx.text_c(W / 2, 90, fmt.tprintf("%d POINTS   BEST STREAK %d", z.points, z.best_streak), GOLD, 2)
	if app.new_best {gfx.text_c(W / 2, 118, "A NEW BEST!", GREEN)}
	g := game.typed_count(&app.p, true)
	e := game.typed_count(&app.p, false)
	gfx.text_c(W / 2, 140, fmt.tprintf("TYPED RIGHT SO FAR: %d OF 126 IN GERMAN, %d IN ENGLISH", g, e), DIM)
	gfx.button(W / 2 - 150, 176, "1 REDO THE PREVIOUS QUIZ", ID_REDO, INK, GOLD)
	gfx.button(W / 2 + 50, 176, "2 RETURN TO QUIZ MENU", ID_MENU, TEXT, BTN)
}
