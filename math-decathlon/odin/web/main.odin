#+build js
package main

// Math Decathlon's page: the field of contestants, a screen for each event, a keypad, and the tunes. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x10203c
PANEL :: 0x1a3054
TEXT :: 0xe8ecf4
DIM :: 0x8ca0c0
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x2c4a7c
OFF :: 0x1c2c48
INK :: 0x101828
GOOD :: 0x80e090
BAD :: 0xff7860
NIGHT :: 0x04060c

TITLES := [game.Event]string{.Missing = "FIND THE MISSING NUMBER", .Guess = "GUESS A NUMBER", .Speed = "SPEED MATH", .Stars = "STARRY, STARRY NIGHT", .Denominator = "LOWEST COMMON DENOMINATOR", .Magic = "MAGIC SQUARES", .Clock = "CLOCK MATH", .Mental = "MENTAL MATH", .Penny = "PENNY BATTLE", .Binary = "BINARY NUMBERS"}
SHORT := [game.Event]string{.Missing = "MISSING NUMBER", .Guess = "GUESS A NUMBER", .Speed = "SPEED MATH", .Stars = "STARRY NIGHT", .Denominator = "DENOMINATOR", .Magic = "MAGIC SQUARES", .Clock = "CLOCK MATH", .Mental = "MENTAL MATH", .Penny = "PENNY BATTLE", .Binary = "BINARY NUMBERS"}
LANDS := [game.Country]string{.Britain = "GREAT BRITAIN", .America = "UNITED STATES", .France = "FRANCE", .Scotland = "SCOTLAND"}
LEVELS := [3]string{"BEGINNER", "MIDDLING", "ADVANCED"}
WORDS := [game.Event][4]string {
	.Missing = {"SIX NUMBERS GO UP OR DOWN BY SOME RULE, AND ONE OF", "THEM IS MISSING. WHICH NUMBER IS IT?", "", "THREE SERIES, TEN POINTS EACH."},
	.Guess = {"I THINK OF A NUMBER, AND TELL YOU WHETHER YOUR GUESS", "IS TOO HIGH OR TOO LOW.", "", "TEN POINTS, LESS ONE FOR EVERY WRONG GUESS."},
	.Speed = {"A SUM, A DIFFERENCE AND A PRODUCT. THE SOONER YOU", "ANSWER, THE MORE YOU GET, UP TO TEN POINTS EACH.", "", "WRONG OR LATE IS WORTH NOTHING."},
	.Stars = {"YOU SEE A NIGHT SKY FOR TWO SECONDS. HOW MANY STARS", "WERE IN IT?", "", "THE CLOSER THE GUESS, THE MORE OF THE TEN POINTS."},
	.Denominator = {"TWO OR THREE FRACTIONS. WHAT IS THE SMALLEST NUMBER", "THAT ALL OF THEIR DENOMINATORS GO INTO?", "", "THREE SETS, TEN POINTS EACH."},
	.Magic = {"EVERY ROW, EVERY COLUMN AND BOTH DIAGONALS OF A MAGIC", "SQUARE ADD UP TO THE SAME. FILL IN WHAT IS MISSING.", "", "THREE SQUARES, TEN POINTS EACH."},
	.Clock = {"THE DAY STILL HAS TWICE TWELVE HOURS, BUT THE HOURS", "DO NOT HAVE SIXTY MINUTES. WHAT TIME WILL IT BE?", "", "THREE CLOCKS, TEN POINTS EACH."},
	.Mental = {"START WITH A NUMBER AND DO AS YOU ARE TOLD, IN YOUR", "HEAD. EACH STEP IS SHOWN ONCE, AND THEY SPEED UP.", "", "THREE RUNS, TEN POINTS EACH."},
	.Penny = {"WE TAKE TURNS PICKING UP PENNIES FROM A STACK, AND", "WHOEVER PICKS UP THE LAST ONE LOSES. YOU GO FIRST.", "I MAKE MISTAKES, BUT NOT MANY.", "THREE STACKS, TEN POINTS EACH."},
	.Binary = {"BINARY NUMBERS USE ONLY 0 AND 1, AND THEIR PLACES ARE", "WORTH 1, 2, 4, 8 AND SO ON. 1010 IS TEN: NO ONES, ONE", "TWO, NO FOURS, ONE EIGHT.", "THREE PROBLEMS, TEN POINTS EACH."},
}

// Tunes as steps above middle C and beats; all are long out of copyright.
Tone :: struct {n: int, d: f32}
KING := [?]Tone{{7, 1}, {7, 1}, {9, 1}, {6, 1.5}, {7, 0.5}, {9, 1}, {11, 1}, {11, 1}, {12, 1}, {11, 1.5}, {9, 0.5}, {7, 1}, {9, 1}, {7, 1}, {6, 1}, {7, 3}, {14, 1}, {14, 1}, {14, 1}, {14, 1.5}, {12, 0.5}, {11, 1}, {12, 1}, {12, 1}, {12, 1}, {12, 1.5}, {11, 0.5}, {9, 1}, {11, 1}, {12, 0.5}, {11, 0.5}, {9, 0.5}, {7, 0.5}, {11, 1.5}, {12, 0.5}, {14, 1}, {16, 0.5}, {12, 0.5}, {11, 1}, {9, 1}, {7, 3}}
BANNER := [?]Tone{{7, 0.75}, {4, 0.25}, {0, 1}, {4, 1}, {7, 1}, {12, 2}, {16, 0.75}, {14, 0.25}, {12, 1}, {4, 1}, {6, 1}, {7, 2}, {7, 0.5}, {7, 0.5}, {16, 1.5}, {14, 0.5}, {12, 1}, {11, 2}, {9, 0.5}, {11, 0.5}, {12, 1}, {12, 1}, {7, 1}, {4, 1}, {0, 1}, {16, 0.5}, {16, 0.5}, {16, 1}, {17, 1}, {19, 1}, {19, 2}, {17, 0.5}, {16, 0.5}, {14, 1}, {16, 1}, {17, 1}, {17, 2}, {17, 1}, {16, 1.5}, {14, 0.5}, {12, 1}, {11, 2}, {9, 0.5}, {11, 0.5}, {12, 1}, {4, 1}, {6, 1}, {7, 2}, {7, 1}, {12, 1}, {12, 1}, {12, 0.5}, {11, 0.5}, {9, 1}, {9, 1}, {9, 1}, {14, 1}, {17, 0.5}, {16, 0.5}, {14, 0.5}, {12, 0.5}, {12, 1}, {11, 1.5}, {7, 0.5}, {7, 0.5}, {12, 1.5}, {14, 0.5}, {16, 0.5}, {17, 0.5}, {19, 2}, {12, 0.5}, {14, 0.5}, {16, 1.5}, {17, 0.5}, {14, 1}, {12, 3}}
MARCH := [?]Tone{{2, 0.25}, {2, 0.5}, {2, 0.25}, {7, 1}, {7, 1}, {9, 1}, {9, 1}, {14, 1.5}, {11, 0.5}, {7, 0.75}, {7, 0.25}, {11, 0.75}, {7, 0.25}, {4, 1}, {12, 2}, {9, 0.75}, {6, 0.25}, {7, 2.5}}
SYNE := [?]Tone{{0, 1}, {5, 1.5}, {5, 0.5}, {5, 1}, {9, 1}, {7, 1.5}, {5, 0.5}, {7, 1}, {9, 1}, {5, 1.5}, {5, 0.5}, {9, 1}, {12, 1}, {14, 3}, {14, 1}, {12, 1.5}, {9, 0.5}, {9, 1}, {5, 1}, {7, 1.5}, {5, 0.5}, {7, 1}, {9, 1}, {5, 1.5}, {2, 0.5}, {2, 1}, {0, 1}, {5, 3}}

tune :: proc(c: game.Country) -> []Tone {
	switch c {
	case .Britain: return KING[:]
	case .America: return BANNER[:]
	case .France: return MARCH[:]
	case .Scotland: return SYNE[:]
	}
	return nil
}

App :: struct {
	page:    enum {Title, One, Play},
	np:      int,
	team:    [4]game.Player,
	g:       game.Game,
	typed:   [10]u8,
	n:       int,
	field:   int,
	given:   [3]int,
	said:    string,
	buf:     [80]u8,
	heard:   int, // instruction of mental math last sounded
	// the tune
	song:    []Tone,
	at:      int,
	wait:    f32,
	t:       f32,
	best:    [3]int,
	record:  bool,
}
app: App

ID_GO :: 1
ID_MENU :: 2
ID_ONE :: 3
ID_SKIP :: 4
ID_NP :: 10
ID_LEVEL :: 20
ID_LAND :: 30
ID_EVENT :: 40
ID_KEY :: 60 // digits, then minus, erase, enter

stored :: proc(key: string, other := 0) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return other
}

main :: proc() {
	app.np = clamp(stored("players", 1), 1, 4)
	for &p, i in app.team {
		p.country = game.Country(clamp(stored(fmt.tprintf("land%d", i), (i + 1) % 4), 0, 3))
		p.level = clamp(stored(fmt.tprintf("level%d", i)), 0, 2)
	}
	for &b, i in app.best {b = stored(fmt.tprintf("best%d", i))}
}

seed :: proc() -> u64 {return u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)}

begin :: proc(one := false, event := game.Event.Missing) {
	gfx.store_set("players", fmt.tprintf("%d", app.np))
	for p, i in app.team {
		gfx.store_set(fmt.tprintf("land%d", i), fmt.tprintf("%d", int(p.country)))
		gfx.store_set(fmt.tprintf("level%d", i), fmt.tprintf("%d", p.level))
	}
	if one {game.start_one(&app.g, app.team[:app.np], event, seed())} else {game.start(&app.g, app.team[:app.np], seed())}
	app.page, app.record, app.song = .Play, false, nil
	clear_entry()
	for f, i in ([4]f32{392, 523, 659, 784}) {gfx.tone(f, 120, .Square, 0.05, f32(i) * 110)}
}

clear_entry :: proc() {app.n, app.field, app.given, app.said, app.heard = 0, 0, {}, "", -1}

sing :: proc(c: game.Country, whole: bool) {
	s := tune(c)
	app.song, app.at, app.wait = whole ? s : s[:min(16, len(s))], 0, 0.3
}

enter :: proc() {
	g := &app.g
	switch app.page {
	case .Title: begin(); return
	case .One: return
	case .Play:
	}
	#partial switch g.phase {
	case .Show: return
	case .End: app.page = .Title; app.song = nil; return
	case .Ask: give(); return
	}
	app.song = nil
	before := g.phase
	game.next(g)
	clear_entry()
	moved(before)
}

// What follows from a change of phase by itself.
moved :: proc(before: game.Phase) {
	g := &app.g
	if g.phase == before {return}
	if g.phase == .Board || g.phase == .End {
		if w := game.winner(g, g.phase == .End); w >= 0 {sing(g.player[w].country, g.phase == .End)}
	}
	if g.phase == .End && !g.only {
		for &p in g.player[:g.np] {
			if s := game.total(&p); s > app.best[p.level] {app.best[p.level] = s; app.record = true; gfx.store_set(fmt.tprintf("best%d", p.level), fmt.tprintf("%d", s))}
		}
	}
}

// The number typed is the answer, or a part of it.
give :: proc() {
	g := &app.g
	v, ok := strconv.parse_int(string(app.typed[:app.n]), 10)
	if !ok {return}
	app.given[app.field] = v
	app.n = 0
	app.said = ""
	if app.field + 1 < g.p.fields {app.field += 1; gfx.tone(600, 40, .Square, 0.04); return}
	app.field = 0
	if !game.submit(g, app.given) {
		gfx.tone(140, 120, .Square, 0.05)
		app.said = g.event == .Penny ? fmt.bprintf(app.buf[:], "TAKE FROM 1 TO %d.", min(g.p.most, g.p.left)) : fmt.bprintf(app.buf[:], "IT IS FROM 1 TO %d.", g.p.top)
		return
	}
	told()
}

told :: proc() {
	g := &app.g
	if g.phase != .Told {gfx.tone(330, 50, .Square, 0.05); return}
	if g.points > 0 {for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 80)}} else {gfx.tone(196, 160, .Square, 0.05); gfx.tone(147, 260, .Square, 0.05, 160)}
}

key :: proc(c: u8) {
	g := &app.g
	if g.phase != .Ask {return}
	app.said = ""
	if c == '-' {
		if g.event != .Missing && g.event != .Magic && g.event != .Mental {return}
		if app.n > 0 && app.typed[0] == '-' {copy(app.typed[:], app.typed[1:app.n]); app.n -= 1} else if app.n < len(app.typed) {copy(app.typed[1:], app.typed[:app.n]); app.typed[0] = '-'; app.n += 1}
		return
	}
	if app.n < 8 {app.typed[app.n] = c; app.n += 1; gfx.tone(500, 20, .Square, 0.03)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.page == .Play {
		if game.tick(g, d) {if g.phase == .Told {app.n = 0; told()} else {gfx.tone(440, 80, .Square, 0.04)}}
		if g.phase == .Show && g.event == .Mental {
			if s := game.showing(g); s != app.heard {app.heard = s; if s >= 0 {gfx.tone(500 + f32(s) * 50, 50, .Square, 0.04)}}
		}
	}
	if app.at < len(app.song) {
		app.wait -= d
		if app.wait <= 0 {
			n := app.song[app.at]
			beat :: 0.42
			gfx.tone(261.63 * math.pow(2, f32(n.n) / 12), n.d * beat * 920, .Square, 0.05)
			app.wait += n.d * beat
			app.at += 1
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down == 0 || down == 2 && code != gfx.KEY_BACKSPACE {return}
	c := int(code)
	switch {
	case c == gfx.KEY_ENTER: enter()
	case c == gfx.KEY_SPACE: if app.page == .Play && app.g.phase != .Ask && app.g.phase != .End {enter()}
	case c == gfx.KEY_ESCAPE: app.page = .Title; app.song = nil
	case app.page == .Title:
		if c >= '1' && c <= '4' {app.np = c - '0'}
		if c == 'O' {app.page = .One}
	case app.page == .Play:
		if c >= '0' && c <= '9' || c == '-' {key(u8(c))}
		if c == ':' || c == ',' {if app.g.phase == .Ask && app.g.event == .Clock && app.field == 0 {give()}}
		if c == gfx.KEY_BACKSPACE && app.n > 0 {app.n -= 1}
		if c == 'S' {skip()}
	}
}

skip :: proc() {
	before := app.g.phase
	game.skip(&app.g)
	moved(before)
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_GO: enter()
	case ID_MENU: app.page = .Title; app.song = nil
	case ID_ONE: app.page = .One
	case ID_SKIP: skip()
	case ID_NP ..< ID_NP + 4: app.np = id - ID_NP + 1
	case ID_LEVEL ..< ID_LEVEL + 4: app.team[id - ID_LEVEL].level = (app.team[id - ID_LEVEL].level + 1) % 3
	case ID_LAND ..< ID_LAND + 4: p := &app.team[id - ID_LAND]; p.country = game.Country((int(p.country) + 1) % 4)
	case ID_EVENT ..< ID_EVENT + 10: begin(true, game.Event(id - ID_EVENT))
	case ID_KEY ..< ID_KEY + 10: key(u8('0' + id - ID_KEY))
	case ID_KEY + 10: key('-')
	case ID_KEY + 11: if app.n > 0 {app.n -= 1}
	}
}

// ---- drawing ----

flag :: proc(x, y: int, c: game.Country, s := 1) {
	w, h := 36 * s, 24 * s
	RED :: 0xd03040
	BLUE :: 0x2848a0
	cross :: proc(x, y, w, h, t: int, c: u32) {
		for i in 0 ..< h {
			a := i * (w - t) / (h - 1)
			gfx.rect(x + a, y + i, t, 1, c)
			gfx.rect(x + w - t - a, y + i, t, 1, c)
		}
	}
	switch c {
	case .Britain:
		gfx.rect(x, y, w, h, BLUE)
		cross(x, y, w, h, 6 * s, WHITE)
		cross(x, y, w, h, 2 * s, RED)
		gfx.rect(x + 14 * s, y, 8 * s, h, WHITE); gfx.rect(x, y + 8 * s, w, 8 * s, WHITE)
		gfx.rect(x + 16 * s, y, 4 * s, h, RED); gfx.rect(x, y + 10 * s, w, 4 * s, RED)
	case .America:
		gfx.rect(x, y, w, h, WHITE)
		for i in 0 ..< 6 {gfx.rect(x, y + i * 4 * s, w, 2 * s, RED)}
		gfx.rect(x, y, 16 * s, 14 * s, BLUE)
		for j in 0 ..< 3 {for i in 0 ..< 4 {gfx.rect(x + (2 + i * 4) * s, y + (2 + j * 4) * s, s, s, WHITE)}}
	case .France:
		gfx.rect(x, y, 12 * s, h, BLUE); gfx.rect(x + 12 * s, y, 12 * s, h, WHITE); gfx.rect(x + 24 * s, y, 12 * s, h, RED)
	case .Scotland:
		gfx.rect(x, y, w, h, 0x2868b8)
		cross(x, y, w, h, 6 * s, WHITE)
	}
}

big_go :: proc(y: int, label: string) {
	gfx.rect(W / 2 - 110, y, 220, 38, GOLD)
	gfx.text_c(W / 2, y + 15, label, INK)
	gfx.zone(W / 2 - 110, y, 220, 38, ID_GO)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.page {
	case .Title: title(); return
	case .One: choose(); return
	case .Play:
	}
	g := &app.g
	p := &g.player[g.who]
	if g.phase == .Board || g.phase == .End {board(); return}
	gfx.rect(0, 0, W, 40, INK)
	flag(8, 8, p.country)
	gfx.text(52, 8, LANDS[p.country], WHITE)
	gfx.text(52, 23, fmt.tprintf("%s  %d POINTS", LEVELS[p.level], game.total(p)), DIM)
	gfx.text(W - 210, 8, fmt.tprintf("EVENT %d OF 10", int(g.event) + 1), GOLD)
	if g.phase != .Intro {gfx.text(W - 210, 23, fmt.tprintf("PROBLEM %d: %d SO FAR", g.nth + 1, p.score[g.event]), DIM)}
	gfx.button(W - 46, 4, "MENU", ID_MENU, TEXT, BTN)
	if g.phase == .Intro {
		gfx.text_c(W / 2, 80, TITLES[g.event], GOLD, 2)
		for l, i in WORDS[g.event] {gfx.text_c(W / 2, 130 + i * 20, l, TEXT)}
		flag(W / 2 - 54, 226, p.country, 3)
		gfx.text_c(W / 2, 312, fmt.tprintf("%s, IT IS YOUR TURN.", LANDS[p.country]), WHITE)
		big_go(336, "READY (ENTER)")
		gfx.button(W / 2 - 64, 390, "SKIP IT (S)", ID_SKIP, DIM, OFF)
		return
	}
	problem()
	if g.phase == .Told {verdict()} else if g.phase == .Ask {answer_box(); pad()}
}

// A number in size 3, its middle at cx.
big :: proc(cx, y: int, n: int, c: u32, size := 3) {gfx.text_c(cx, y, fmt.tprintf("%d", n), c, size)}

problem :: proc() {
	g := &app.g
	p := &g.p
	told := g.phase == .Told
	gfx.rect(8, 48, W - 16, 200, g.event == .Stars ? NIGHT : PANEL)
	switch g.event {
	case .Missing:
		gfx.text_c(W / 2, 64, "WHICH NUMBER IS MISSING?", DIM)
		for i in 0 ..< 6 {
			cx := 50 + i * 82
			hole := i == p.hole[0]
			gfx.rect(cx - 37, 116, 74, 50, hole ? 0x40341c : INK)
			if hole && !told {gfx.text_c(cx, 130, "?", GOLD, 3)} else {big(cx, 133, p.n[i], hole ? GOLD : WHITE, 2)}
		}
	case .Guess:
		gfx.text_c(W / 2, 64, fmt.tprintf("MY NUMBER IS FROM 1 TO %d.", p.top), DIM)
		// the line of numbers, and what the guess tells
		gfx.rect(56, 160, 400, 6, INK)
		gfx.text(50, 174, "1", DIM); gfx.text_c(456, 174, fmt.tprintf("%d", p.top), DIM)
		if p.tries > 0 {
			x := 56 + (p.last - 1) * 400 / (p.top - 1)
			if !told {if p.hint < 0 {gfx.rect(56, 160, x - 56, 6, 0x604040)} else {gfx.rect(x, 160, 456 - x, 6, 0x604040)}}
			gfx.rect(x - 2, 152, 5, 22, GOLD)
			gfx.text_c(W / 2, 100, fmt.tprintf("%d: %s", p.last, p.hint < 0 ? "TOO LOW" : p.hint > 0 ? "TOO HIGH" : "RIGHT ON"), p.hint == 0 ? GOOD : WHITE, 2)
		} else {gfx.text_c(W / 2, 100, "WHAT IS YOUR GUESS?", WHITE, 2)}
		gfx.text_c(W / 2, 210, fmt.tprintf("GUESSES LEFT: %d. WORTH NOW: %d.", 10 - p.tries, max(10 - p.tries, 0)), DIM)
	case .Speed:
		gfx.text(330 - gfx.text_width(fmt.tprintf("%d", p.a), 4), 72, fmt.tprintf("%d", p.a), WHITE, 4)
		gfx.text(330 - gfx.text_width(fmt.tprintf("%d", p.b), 4), 116, fmt.tprintf("%d", p.b), WHITE, 4)
		gfx.text(180, 116, p.op == '+' ? "+" : p.op == '-' ? "-" : "X", GOLD, 4)
		gfx.rect(176, 156, 160, 4, WHITE)
		if told {gfx.text(330 - gfx.text_width(fmt.tprintf("%d", p.want[0]), 4), 168, fmt.tprintf("%d", p.want[0]), GOLD, 4)} else {
			part := clamp(1 - g.t / p.limit, 0, 1)
			gfx.rect(56, 222, 400, 10, INK)
			gfx.rect(56, 222, int(400 * part), 10, part < 0.3 ? BAD : GOOD)
		}
	case .Stars:
		if g.phase == .Ask {gfx.text_c(W / 2, 140, "HOW MANY STARS WERE THERE?", WHITE); return}
		s := u32(p.count * 7919 + p.hole[1] + g.nth * 31 + 1)
		for _ in 0 ..< p.count {
			s ~= s << 13; s ~= s >> 17; s ~= s << 5
			x := int(s % 484)
			s ~= s << 13; s ~= s >> 17; s ~= s << 5
			gfx.rect(14 + x, 54 + int(s % 186), 2, 2, s >> 8 % 4 == 0 ? 0xa8c0ff : WHITE)
		}
	case .Denominator:
		gfx.text_c(W / 2, 64, "THE LOWEST COMMON DENOMINATOR?", DIM)
		for i in 0 ..< p.count {
			cx := W / 2 + (2 * i - p.count + 1) * 70
			gfx.text_c(cx, 104, "1", WHITE, 3)
			gfx.rect(cx - 28, 136, 56, 4, GOLD)
			big(cx, 150, p.n[i], WHITE)
		}
	case .Magic:
		names := [3]string{"X", "Y", "Z"}
		for v, i in p.n {
			x, y := W / 2 - 126 + i % 3 * 86, 58 + i / 3 * 62
			hole := -1
			for k in 0 ..< p.fields {if p.hole[k] == i {hole = k}}
			gfx.rect(x, y, 80, 56, hole >= 0 ? 0x40341c : INK)
			if hole >= 0 && hole == app.field && !told {gfx.frame(x, y, 80, 56, GOLD)}
			if hole < 0 {big(x + 40, y + 20, v, WHITE, 2)} else if told {big(x + 40, y + 20, v, GOLD, 2)} else if app.field > hole {big(x + 40, y + 20, app.given[hole], GOOD, 2)} else {gfx.text_c(x + 40, y + 20, names[hole], GOLD, 2)}
		}
	case .Clock:
		gfx.text_c(W / 2, 62, fmt.tprintf("IF THERE ARE %d MINUTES IN AN HOUR,", p.top), TEXT)
		gfx.text_c(W / 2, 78, "AND THE TIME NOW IS", TEXT)
		gfx.rect(W / 2 - 90, 98, 180, 52, INK)
		gfx.text_c(W / 2, 108, fmt.tprintf("%d:%02d", p.h, p.m), BAD, 4)
		gfx.text_c(W / 2, 164, fmt.tprintf("WHAT TIME WILL IT BE IN %d MINUTES?", p.later), WHITE)
		if told {gfx.text_c(W / 2, 192, fmt.tprintf("%d:%02d", p.want[0], p.want[1]), GOLD, 4)} else {
			// the odd clock face: a mark for every five minutes
			for i := 0; i < p.top; i += 5 {
				x := 56 + i * 400 / p.top
				gfx.rect(x, 206, 2, i % 10 == 0 ? 14 : 8, DIM)
				if i % 20 == 0 {gfx.text_c(x + 1, 224, fmt.tprintf("%d", i), DIM)}
			}
			gfx.rect(56 + p.m * 400 / p.top - 1, 198, 4, 22, BAD)
		}
	case .Mental:
		if g.phase == .Show {
			i := game.showing(g)
			if i < 0 {return}
			s := p.step[i]
			word := s.op == '=' ? "START WITH" : s.op == '*' ? "MULTIPLY BY" : s.op == '-' ? "SUBTRACT" : s.op == '/' ? "DIVIDE BY" : "ADD"
			gfx.text_c(W / 2, 100, word, TEXT, 2)
			big(W / 2, 134, s.n, GOLD, 6)
			for k in 0 ..< p.steps {gfx.rect(W / 2 - p.steps * 8 + k * 16, 218, 10, 10, k <= i ? GOLD : INK)}
		} else if told {
			// each step, and what it made, so that nobody does the dividing first
			gap := 486 / p.steps
			v := 0
			for s, i in p.step[:p.steps] {
				switch s.op {
				case '=': v = s.n
				case '*': v *= s.n
				case '-': v -= s.n
				case '/': v /= s.n
				case '+': v += s.n
				}
				cx := 13 + gap * i + gap / 2
				gfx.text_c(cx, 86, s.op == '=' ? fmt.tprintf("%d", s.n) : fmt.tprintf("%s%d", s.op == '*' ? "X" : s.op == '/' ? "/" : s.op == '-' ? "-" : "+", s.n), WHITE, 2)
				gfx.text_c(cx, 116, fmt.tprintf("%d", v), DIM)
			}
			gfx.text_c(W / 2, 160, fmt.tprintf("= %d", p.want[0]), GOLD, 3)
		} else {gfx.text_c(W / 2, 130, "AND THE ANSWER IS?", WHITE, 2)}
	case .Penny:
		gfx.text_c(W / 2, 60, fmt.tprintf("TAKE 1 TO %d. WHOEVER TAKES THE LAST ONE LOSES.", p.most), DIM)
		for i in 0 ..< p.left {
			x, y := 50 + i % 10 * 42, 84 + i / 10 * 42
			for r in 0 ..< 32 {
				half := int(math.sqrt(f32(16 * 16 - (r - 16) * (r - 16))))
				gfx.rect(x + 16 - half, y + r, half * 2, 1, r < 5 ? 0xe89858 : 0xb86830)
			}
			gfx.rect(x + 12, y + 9, 8, 7, 0x8a4818); gfx.rect(x + 10, y + 16, 12, 8, 0x8a4818)
		}
		gfx.text_c(W / 2, 224, p.mine > 0 ? fmt.tprintf("I TAKE %d. %d LEFT.", p.mine, p.left) : fmt.tprintf("%d PENNIES.", p.left), p.mine > 0 ? GOLD : WHITE)
	case .Binary:
		switch p.ask {
		case .To_Decimal: gfx.text_c(W / 2, 70, "WRITE THIS BINARY NUMBER AS AN ORDINARY ONE", DIM); big(W / 2, 124, p.a, WHITE, 5)
		case .To_Binary: gfx.text_c(W / 2, 70, "WRITE THIS ORDINARY NUMBER IN BINARY", DIM); big(W / 2, 124, p.a, WHITE, 5)
		case .Add:
			gfx.text_c(W / 2, 64, "ADD THESE TWO, AND ANSWER IN BINARY", DIM)
			a, b := fmt.tprintf("%d", p.a), fmt.tprintf("%d", p.b)
			gfx.text(390 - gfx.text_width(a, 4), 92, a, WHITE, 4)
			gfx.text(390 - gfx.text_width(b, 4), 134, b, WHITE, 4)
			gfx.text(100, 134, "+", GOLD, 4)
			gfx.rect(100, 174, 294, 4, WHITE)
		}
		if told {gfx.text_c(W / 2, 192, fmt.tprintf("%d", p.want[0]), GOLD, 4)}
	}
}

answer_box :: proc() {
	g := &app.g
	label := "YOUR ANSWER"
	#partial switch g.event {
	case .Magic: label = app.field == 0 ? "X IS" : app.field == 1 ? "Y IS" : "Z IS"
	case .Clock: label = app.field == 0 ? "THE HOUR" : fmt.tprintf("%d O'CLOCK AND", app.given[0])
	case .Penny: label = "YOU TAKE"
	case .Guess: label = "YOUR GUESS"
	}
	gfx.rect(8, 256, W - 16, 46, INK)
	gfx.text(20, 274, app.said != "" ? app.said : label, app.said != "" ? BAD : DIM)
	s := fmt.tprintf("%s%s", string(app.typed[:app.n]), int(app.t * 2) % 2 == 0 ? "_" : " ")
	gfx.text(230, 267, s, WHITE, 3)
}

pad :: proc() {
	key_at :: proc(x, y, w: int, label: string, id: int, c: u32, on := true) {
		gfx.rect(x, y, w, 46, on ? c : OFF)
		gfx.text_c(x + w / 2, y + 16, label, on ? (c == GOLD ? INK : WHITE) : 0x40547c, 2)
		if on {gfx.zone(x - 2, y - 2, w + 4, 50, id)}
	}
	for d in 0 ..< 10 {
		k := (d + 9) % 10 // 1 to 9, then 0
		key_at(8 + k % 5 * 100, 314 + k / 5 * 52, 94, fmt.tprintf("%d", d), ID_KEY + d, BTN)
	}
	ev := app.g.event
	key_at(8, 418, 94, "+/-", ID_KEY + 10, BTN, ev == .Missing || ev == .Magic || ev == .Mental)
	key_at(108, 418, 144, "ERASE", ID_KEY + 11, BTN, app.n > 0)
	key_at(258, 418, 244, "ENTER", ID_GO, GOLD, app.n > 0)
}

verdict :: proc() {
	g := &app.g
	p := &g.p
	full := g.points == 10
	head := g.right ? "THAT'S RIGHT!" : g.points > 0 ? "CLOSE." : "SORRY."
	if g.event == .Penny {head = g.right ? "YOU WIN: I TAKE THE LAST." : "I WIN: THE LAST IS YOURS."}
	if g.event == .Speed && !g.right && g.t >= 0 && p.limit > 0 && g.points == 0 {head = "WRONG, OR TOO LATE."}
	gfx.text_c(W / 2, 268, head, full || g.right ? GOOD : g.points > 0 ? GOLD : BAD, 2)
	line := ""
	#partial switch g.event {
	case .Stars: line = fmt.tprintf("THERE WERE %d. YOU SAID %d.", p.count, g.answer[0])
	case .Guess: if !g.right {line = fmt.tprintf("IT WAS %d.", p.want[0])} else {line = fmt.tprintf("IN %d.", p.tries)}
	case .Missing, .Denominator, .Mental: if !g.right {line = fmt.tprintf("THE ANSWER IS %d. YOU SAID %d.", p.want[0], g.answer[0])}
	case .Binary: if !g.right {line = fmt.tprintf("YOU SAID %d.", g.answer[0])}
	case .Clock: if !g.right {line = fmt.tprintf("YOU SAID %d:%02d.", g.answer[0], g.answer[1])}
	case .Magic: line = fmt.tprintf("EVERY LINE ADDS UP TO %d.", 3 * p.n[4])
	}
	gfx.text_c(W / 2, 300, line, TEXT)
	gfx.text_c(W / 2, 326, fmt.tprintf("%d %s", g.points, g.points == 1 ? "POINT" : "POINTS"), WHITE, 2)
	big_go(364, "ON (ENTER)")
}

board :: proc() {
	g := &app.g
	end := g.phase == .End
	gfx.button(W - 46, 4, "MENU", ID_MENU, TEXT, BTN)
	gfx.text_c(W / 2, 14, end && !g.only ? "THE FINAL BOARD" : "THE SCOREBOARD", GOLD, 2)
	for i in 0 ..< g.np {flag(190 + i * 80, 42, g.player[i].country)}
	w := game.winner(g, end)
	for ev in game.Event {
		y := 78 + int(ev) * 22
		now := ev == g.event && !end
		done := g.only ? ev == g.event : ev <= g.event
		gfx.rect(8, y - 6, W - 16, 20, now ? 0x2c4a7c : PANEL)
		gfx.text(16, y, SHORT[ev], done ? TEXT : 0x506890)
		if !done {continue}
		for i in 0 ..< g.np {gfx.text_c(208 + i * 80, y, fmt.tprintf("%d", g.player[i].score[ev]), now && w == i && g.np > 1 ? GOLD : WHITE)}
	}
	gfx.rect(8, 300, W - 16, 30, INK)
	gfx.text(16, 311, "IN ALL", GOLD)
	for i in 0 ..< g.np {gfx.text_c(208 + i * 80, 307, fmt.tprintf("%d", game.total(&g.player[i])), end && w == i ? GOLD : WHITE, 2)}
	if end {
		if w >= 0 {
			hop := app.at < len(app.song) ? int(abs(math.sin(app.t * 5)) * 6) : 0
			flag(W / 2 - 180, 346 - hop, g.player[w].country, 2)
			gfx.text(W / 2 - 92, 352, g.np > 1 ? fmt.tprintf("%s WINS!", LANDS[g.player[w].country]) : fmt.tprintf("%s: %d OF %d", LANDS[g.player[w].country], game.total(&g.player[w]), g.only ? 30 : 300), GOLD)
			gfx.text(W / 2 - 92, 370, app.record ? "AND THAT IS A RECORD." : "PLEASE RISE FOR THE ANTHEM.", TEXT)
		} else {gfx.text_c(W / 2, 358, "A TIE. NO ANTHEM, BY THE RULES.", TEXT)}
		big_go(414, "THE END (ENTER)")
		return
	}
	if g.np > 1 {gfx.text_c(W / 2, 350, w >= 0 ? fmt.tprintf("%s TAKES THE EVENT.", LANDS[g.player[w].country]) : "A TIE, SO NOBODY GETS A SONG.", w >= 0 ? GOLD : DIM)}
	big_go(380, "ON (ENTER)")
}

title :: proc() {
	gfx.text_c(W / 2, 16, "MATH DECATHLON", GOLD, 3)
	lines := [?]string{"TEN EVENTS, THIRTY POINTS EACH, FOR ONE TO FOUR", "COUNTRIES. WHOEVER WINS AN EVENT HEARS A BIT OF THEIR", "SONG, AND THE CHAMPION HEARS MORE OF IT."}
	for l, i in lines {gfx.text_c(W / 2, 54 + i * 15, l, TEXT)}
	gfx.text_c(W / 2, 112, "HOW MANY CONTESTANTS?", DIM)
	for i in 0 ..< 4 {
		lit := app.np == i + 1
		x := 72 + i * 94
		gfx.rect(x, 126, 86, 30, lit ? GOLD : BTN)
		gfx.text_c(x + 43, 133, fmt.tprintf("%d", i + 1), lit ? INK : TEXT, 2)
		gfx.zone(x, 126, 86, 30, ID_NP + i)
	}
	for i in 0 ..< 4 {
		y := 168 + i * 42
		on := i < app.np
		p := app.team[i]
		gfx.rect(40, y, 432, 38, on ? PANEL : 0x142440)
		if !on {gfx.text_c(W / 2, y + 15, "NOBODY", 0x304468); continue}
		flag(50, y + 7, p.country)
		gfx.text(98, y + 15, LANDS[p.country], WHITE)
		gfx.zone(40, y, 250, 38, ID_LAND + i)
		gfx.rect(326, y + 5, 136, 28, BTN)
		gfx.text_c(394, y + 15, LEVELS[p.level], GOLD)
		gfx.zone(300, y, 172, 38, ID_LEVEL + i)
	}
	gfx.text_c(W / 2, 342, "TAP A FLAG OR A LEVEL TO CHANGE IT.", DIM)
	big_go(358, "BEGIN THE GAMES (ENTER)")
	gfx.rect(W / 2 - 110, 402, 220, 26, BTN)
	gfx.text_c(W / 2, 411, "JUST ONE EVENT (O)", TEXT)
	gfx.zone(W / 2 - 110, 402, 220, 26, ID_ONE)
	if b := app.best; b[0] + b[1] + b[2] > 0 {gfx.text_c(W / 2, 438, fmt.tprintf("BEST: BEGINNER %d, MIDDLING %d, ADVANCED %d", b[0], b[1], b[2]), GOLD)}
	gfx.text_c(W / 2, 460, "AFTER JON VOSKUIL (SOFTSIDE, MARCH TO JUNE 1981).", DIM)
}

choose :: proc() {
	gfx.text_c(W / 2, 20, "WHICH EVENT?", GOLD, 2)
	gfx.button(8, 10, "BACK", ID_MENU, TEXT, BTN)
	for ev in game.Event {
		i := int(ev)
		x, y := 12 + i % 2 * 248, 60 + i / 2 * 76
		gfx.rect(x, y, 240, 66, BTN)
		gfx.text_c(x + 120, y + 16, fmt.tprintf("%d", i + 1), GOLD)
		gfx.text_c(x + 120, y + 38, SHORT[ev], WHITE)
		gfx.zone(x, y, 240, 66, ID_EVENT + i)
	}
	gfx.text_c(W / 2, 450, "WITH THE SAME CONTESTANTS AND LEVELS.", DIM)
}
