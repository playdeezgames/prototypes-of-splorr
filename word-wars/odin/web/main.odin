#+build js
package main

// Word Wars' page: letters to tap or type, the words by length, and turns for up to six people. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x141c18
PANEL :: 0x20302a
TEXT :: 0xf0ecd8
DIM :: 0x90a89c
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x30503f
INK :: 0x101410
GOOD :: 0x80e090
BAD :: 0xff8068
TILE :: 0xf4e4b8
COLORS := [game.PEOPLE]u32{0xf6c040, 0x70b8ff, 0xff8888, 0x90e070, 0xd098ff, 0xffa850}

Scene :: enum {Title, Ready, Play, Up, Review, Round, Final}

App :: struct {
	scene:  Scene,
	g:      game.Game,
	people: int,
	order:  [game.MANY]int, // where each letter lies on the table
	pick:   [game.MANY]int, // the letters of the word being made, as places in the roll
	n:      int,
	say:    string,
	words:  [96]u8,
	tint:   u32,
	shown:  f32,
	sec:    int,
	look:   int, // whose words are under review
	miss:   [8]string,
	misses: int,
	rest:   f32,
	best:   int, // a round alone
	most:   int, // a tournament alone
	record: bool,
}
app: App

ID_GO :: 1
ID_MENU :: 2
ID_ENTER :: 3
ID_BACK :: 4
ID_CLEAR :: 5
ID_MIX :: 6
ID_NEW :: 7
ID_PEOPLE :: 10
ID_TILE :: 20
ID_PICK :: 50

stored :: proc(key: string, other: int) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return other
}

main :: proc() {
	app.people = clamp(stored("people", 1), 1, game.PEOPLE)
	app.best, app.most = stored("best", 0), stored("most", 0)
}

note :: proc(tint: u32, f: string, args: ..any) {
	app.say = fmt.bprintf(app.words[:], f, ..args)
	app.tint, app.shown = tint, 3
}

begin :: proc() {
	app.n, app.shown = 0, 0
	for i in 0 ..< app.g.n {app.order[i] = i}
	app.sec = int(app.g.clock)
	app.scene = .Play
	for f, i in ([3]f32{392, 523, 659}) {gfx.tone(f, 90, .Triangle, 0.1, f32(i) * 90)}
}

onward :: proc() {
	if app.rest > 0 {return}
	g := &app.g
	switch app.scene {
	case .Title:
		game.start(g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9), app.people)
		gfx.store_set("people", fmt.tprintf("%d", app.people))
		app.scene, app.record = .Ready, false
	case .Ready: begin()
	case .Play: submit()
	case .Up:
		if game.pass(g) {app.look = 0; app.scene = .Review; search()} else {app.scene = .Ready}
	case .Review:
		app.look += 1
		if app.look < g.people {search()} else {
			app.scene = .Round
			if g.people == 1 {
				s := &g.seat[0]
				if s.score > app.best {app.best = s.score; gfx.store_set("best", fmt.tprintf("%d", app.best))}
				if g.round == game.ROUNDS && s.score + s.total > app.most {app.most = s.score + s.total; app.record = true; gfx.store_set("most", fmt.tprintf("%d", app.most))}
			}
		}
	case .Round:
		if game.advance(g) {app.scene = .Ready} else {
			app.scene = .Final
			for f, i in ([6]f32{523, 659, 784, 1047, 784, 1047}) {gfx.tone(f, 130, .Square, 0.06, f32(i) * 130)}
		}
	case .Final: app.scene = .Title
	}
}

search :: proc() {app.misses = game.missed(&app.g, app.look, app.miss[:])}

used :: proc(place: int) -> bool {
	for p in app.pick[:app.n] {if p == place {return true}}
	return false
}

take :: proc(place: int) {
	if app.n >= game.LONGEST || used(place) {return}
	app.pick[app.n] = place
	app.n += 1
	gfx.tone(500 + f32(app.n) * 30, 30, .Triangle, 0.07)
}

submit :: proc() {
	if app.n == 0 {return}
	g := &app.g
	buf: [game.LONGEST]u8
	for p, i in app.pick[:app.n] {buf[i] = g.roll[p]}
	w := string(buf[:app.n])
	v, paid, doubled := game.enter(g, w)
	app.n = 0
	switch v {
	case .Good:
		if doubled {note(GOLD, "%s PAYS %d! BONUSES DOUBLE, AND A MINUTE MORE.", w, paid)} else {note(GOOD, "%s PAYS %d.", w, paid)}
		k := min(len(w), 9) - 3
		for i in 0 ..= k {gfx.tone(523 + f32(i) * 110, 70, .Square, 0.05, f32(i) * 60)}
		if doubled {for i in 0 ..< 6 {gfx.tone(700 + f32(i) * 150, 80, .Saw, 0.05, 400 + f32(i) * 70)}}
	case .Short: note(BAD, "THREE LETTERS AT LEAST.")
	case .Had: note(BAD, "YOU ALREADY HAVE %s.", w)
	case .Full: note(BAD, "YOU HAVE FIVE OF THAT LENGTH. TRY ANOTHER.")
	case .Unknown: note(BAD, "%s IS NOT ON THE LIST. THREE SECONDS GONE.", w)
	case .No_Such_Letter, .Too_Many: note(BAD, "NOT ENOUGH OF THE LETTER %c.", rune(g.bad))
	}
	if v != .Good {gfx.tone(140, 160, .Saw, 0.06)}
}

mix :: proc() {
	g := &app.g
	for i := g.n - 1; i > 0; i -= 1 {
		j := int(gfx.random() * f64(i + 1))
		app.order[i], app.order[j] = app.order[j], app.order[i]
	}
	gfx.noise(60, 0.06)
}

fresh :: proc() {
	// alone you may throw the letters back, and the round with them
	if app.scene != .Play || app.g.people > 1 {return}
	app.g.seat[0].score = 0
	game.deal(&app.g)
	begin()
	note(TEXT, "NEW LETTERS. THE ROUND STARTS OVER.")
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.25))
	app.shown = max(app.shown - d, 0)
	app.rest = max(app.rest - d, 0)
	if app.scene == .Play {
		g := &app.g
		g.clock -= d
		if s := int(g.clock); s != app.sec {
			if s < 10 {gfx.tone(880, 40, .Square, 0.04)}
			if app.sec >= 60 && s < 60 {note(GOLD, "SIXTY SECONDS LEFT"); gfx.tone(220, 250, .Saw, 0.05)}
			app.sec = s
		}
		if g.clock <= 0 {
			g.clock = 0
			app.scene, app.rest = .Up, 0.8
			gfx.tone(110, 700, .Saw, 0.08)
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
	if down == 0 {return}
	c := int(code)
	if down == 2 && c != gfx.KEY_BACKSPACE {return}
	switch c {
	case gfx.KEY_ENTER: onward(); return
	case gfx.KEY_ESCAPE: app.scene = .Title; return
	}
	if app.scene == .Title {
		if c >= '1' && c <= '6' {app.people = c - '0'}
		return
	}
	if app.scene != .Play {return}
	switch c {
	case gfx.KEY_BACKSPACE: app.n = max(app.n - 1, 0)
	case gfx.KEY_DELETE: app.n = 0
	case gfx.KEY_SPACE: mix()
	case gfx.KEY_TAB: fresh()
	case 'A' ..= 'Z':
		for i in 0 ..< app.g.n {
			p := app.order[i]
			if app.g.roll[p] == u8(c) && !used(p) {take(p); return}
		}
		note(BAD, "NO %s%c.", app.g.n > 0 && has_letter(u8(c)) ? "MORE OF THE LETTER " : "LETTER ", rune(c))
		gfx.tone(160, 60, .Square, 0.04)
	}
}

has_letter :: proc(c: u8) -> bool {
	for r in app.g.roll[:app.g.n] {if r == c {return true}}
	return false
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_GO, ID_ENTER: onward()
	case ID_MENU: app.scene = .Title
	case ID_BACK: app.n = max(app.n - 1, 0)
	case ID_CLEAR: app.n = 0
	case ID_MIX: mix()
	case ID_NEW: fresh()
	case ID_PEOPLE ..< ID_PEOPLE + 6: app.people = id - ID_PEOPLE + 1
	case ID_TILE ..< ID_TILE + game.MANY: take(id - ID_TILE)
	case ID_PICK ..< ID_PICK + game.LONGEST:
		// tap a letter of the word to put it back
		k := id - ID_PICK
		for i in k ..< app.n - 1 {app.pick[i] = app.pick[i + 1]}
		app.n -= 1
	}
}

// ---- drawing ----

wide :: proc(x, y, w, h: int, s: string, id: int, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, bg)
	gfx.text_c(x + w / 2, y + h / 2 - 4, s, fg)
	gfx.zone(x, y, w, h, id)
}

name :: proc(i: int) -> string {return app.g.people == 1 ? "YOU" : fmt.tprintf("PLAYER %d", i + 1)}

COLS := [game.LENGTHS]int{8, 46, 92, 146, 208, 278, 356}

table :: proc(s: ^game.Seat, y: int, next: bool) {
	heads := [game.LENGTHS]string{"3", "4", "5", "6", "7", "8", "9 AND UP"}
	gfx.rect(0, y - 6, W, 20, PANEL)
	for h, l in heads {
		gfx.text(COLS[l], y, h, s.count[l] == game.EACH ? GOOD : DIM)
		for i in 0 ..< game.EACH {
			yy := y + 22 + i * 18
			if i < s.count[l] {
				w := game.spelled(&s.word[l][i])
				gfx.text(COLS[l], yy, w, TEXT)
			} else {gfx.rect(COLS[l], yy + 6, (l + 3) * 8, 1, 0x34483e)}
		}
		if next {
			if s.count[l] < game.EACH {
				pays := (l + 3) * 10 + game.BONUS[l] * (s.count[l] + 1) * (s.double ? 2 : 1)
				gfx.text(COLS[l], y + 116, l == 6 ? fmt.tprintf("%d AND UP", pays) : fmt.tprintf("%d", pays), s.double ? GOLD : DIM)
			} else {gfx.text(COLS[l], y + 116, "-", DIM)}
		}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	if app.scene == .Title {title(); return}
	gfx.text(8, 6, fmt.tprintf("ROUND %d OF %d", g.round, game.ROUNDS), DIM)
	gfx.button(W - 48, 8, "MENU", ID_MENU, TEXT, BTN)
	switch app.scene {
	case .Title:
	case .Ready:
		gfx.text_c(W / 2, 110, fmt.tprintf("%s, READY?", name(g.turn)), COLORS[g.turn], 3)
		gfx.text_c(W / 2, 160, fmt.tprintf("%d LETTERS, THREE MINUTES.", g.n), TEXT)
		if g.n == game.MANY {gfx.text_c(W / 2, 178, "TWENTY LETTERS: IT IS THE LAST ROUND.", GOLD)}
		if g.people > 1 {gfx.text_c(W / 2, 196, "THE SAME LETTERS FOR EVERYONE, SO NO PEEKING.", DIM)}
		if g.turn > 0 {
			top := 0
			for s in g.seat[:g.turn] {top = max(top, s.score)}
			gfx.text_c(W / 2, 220, fmt.tprintf("THE SCORE TO BEAT IS %d.", top), TEXT)
		}
		wide(W / 2 - 110, 250, 220, 44, "GO (ENTER)", ID_GO, INK, GOLD)
	case .Play, .Up: play()
	case .Review: review()
	case .Round, .Final: board()
	}
}

play :: proc() {
	g := &app.g
	s := &g.seat[g.turn]
	gfx.text(8, 20, name(g.turn), COLORS[g.turn])
	gfx.text(136, 8, fmt.tprintf("%d", s.score), WHITE, 3)
	if g.people > 1 {
		top := 0
		for o in g.seat[:g.turn] {top = max(top, o.score)}
		if top > 0 {gfx.text(250, 6, "TO BEAT", DIM); gfx.text(250, 20, fmt.tprintf("%d", top), s.score > top ? GOOD : TEXT)}
	} else if app.best > 0 {gfx.text(250, 6, "BEST", DIM); gfx.text(250, 20, fmt.tprintf("%d", app.best), TEXT)}
	sec := int(g.clock + 0.99)
	gfx.text(352, 8, fmt.tprintf("%d:%02d", sec / 60, sec % 60), sec <= 10 ? BAD : sec <= 60 ? GOLD : TEXT, 3)
	gfx.rect(0, 38, W, 4, PANEL)
	gfx.rect(0, 38, clamp(int(W * g.clock / game.SECONDS), 0, W), 4, sec <= 10 ? BAD : sec <= 60 ? GOLD : GOOD)
	// the word so far
	gfx.rect(8, 50, 496, 34, PANEL)
	if app.n == 0 {
		if app.shown > 0 {gfx.text_c(W / 2, 63, app.say, app.tint)} else {gfx.text_c(W / 2, 63, "TYPE, OR TAP THE LETTERS", 0x587060)}
	}
	x0 := W / 2 - app.n * 16
	for p, i in app.pick[:app.n] {
		gfx.rect(x0 + i * 32 + 1, 52, 30, 30, TILE)
		gfx.text(x0 + i * 32 + 8, 59, string(g.roll[p:p + 1]), INK, 2)
		gfx.zone(x0 + i * 32, 50, 32, 34, ID_PICK + i)
	}
	// the letters
	row := g.n == game.MANY ? 10 : 7
	tw := g.n == game.MANY ? 50 : 70
	for i in 0 ..< g.n {
		r, c := i / row, i % row
		n := r == 0 ? row : g.n - row
		x := W / 2 - n * tw / 2 + c * tw
		y := 92 + r * 48
		p := app.order[i]
		gone := used(p)
		gfx.rect(x + 2, y, tw - 4, 44, gone ? 0x283830 : 0xc8b480)
		if !gone {gfx.rect(x + 2, y, tw - 4, 40, TILE)}
		gfx.text(x + tw / 2 - 12, y + 9, string(g.roll[p:p + 1]), gone ? 0x40584c : INK, 3)
		gfx.zone(x, y, tw, 48, ID_TILE + p)
	}
	wide(8, 194, 148, 36, "ENTER", ID_ENTER, INK, GOLD)
	wide(162, 194, 80, 36, "BACK", ID_BACK)
	wide(248, 194, 80, 36, "CLEAR", ID_CLEAR)
	wide(334, 194, 80, 36, "SHUFFLE", ID_MIX)
	if g.people == 1 {wide(420, 194, 84, 36, "NEW ROLL", ID_NEW, DIM)}
	table(s, 248, true)
	gfx.text(8, 382, "WHAT THE NEXT ONE PAYS, BY LENGTH", DIM)
	if s.double {gfx.text(8, 404, "DOUBLE BONUS", GOLD)} else {
		gfx.text(8, 404, fmt.tprintf("PAST %d, BONUSES DOUBLE AND THE CLOCK GAINS A MINUTE.", game.DOUBLE_AT), TEXT)
		gfx.rect(8, 418, 496, 6, PANEL)
		gfx.rect(8, 418, min(496, 496 * s.score / game.DOUBLE_AT), 6, GOLD)
	}
	gfx.text(8, 440, "SPACE SHUFFLES, BACKSPACE ERASES, DELETE CLEARS.", DIM)
	if g.people == 1 {gfx.text(8, 456, "TAB THROWS THE LETTERS BACK AND STARTS OVER.", DIM)}
	if app.scene == .Up {
		gfx.rect(96, 96, 320, 92, INK)
		gfx.frame(96, 96, 320, 92, GOLD)
		gfx.text_c(W / 2, 106, "TIME'S UP", GOLD, 3)
		wide(W / 2 - 110, 142, 220, 36, g.turn + 1 < g.people ? "NEXT PLAYER (ENTER)" : "THE WORDS (ENTER)", ID_GO, INK, GOLD)
	}
}

review :: proc() {
	g := &app.g
	s := &g.seat[app.look]
	n := 0
	for c in s.count {n += c}
	gfx.text(8, 30, app.look == 0 && g.people == 1 ? "YOUR WORDS" : fmt.tprintf("PLAYER %d'S WORDS", app.look + 1), COLORS[app.look], 2)
	gfx.text(8, 54, fmt.tprintf("%d %s, %d POINTS%s", n, n == 1 ? "WORD" : "WORDS", s.score, s.double ? ", WITH DOUBLE BONUS" : ""), TEXT)
	table(s, 84, false)
	gfx.text(8, 218, "THE LETTERS WERE", DIM)
	gfx.text(8, 232, string(g.roll[:g.n]), TILE, 2)
	gfx.text(8, 264, "AND STILL IN THERE:", DIM)
	up: [game.LONGEST]u8
	for w, i in app.miss[:app.misses] {
		for k in 0 ..< len(w) {up[k] = w[k] & 0xdf}
		gfx.text(8 + i % 2 * 250, 284 + i / 2 * 24, string(up[:len(w)]), GOLD, 2)
	}
	wide(W / 2 - 110, 400, 220, 40, app.look + 1 < g.people ? fmt.tprintf("PLAYER %d (ENTER)", app.look + 2) : "THE SCORES (ENTER)", ID_GO, INK, GOLD)
}

board :: proc() {
	g := &app.g
	final := app.scene == .Final
	last := g.round == game.ROUNDS
	gfx.text_c(W / 2, 50, final ? "THE TOURNAMENT" : fmt.tprintf("AFTER ROUND %d", g.round), GOLD, 3)
	order := game.ranks(g, true)
	if !final {gfx.text(280, 100, "ROUND", DIM)}
	gfx.text(372, 100, "TOTAL", DIM)
	for p, i in order[:g.people] {
		s := &g.seat[p]
		y := 122 + i * 36
		gfx.rect(50, y - 8, 412, 32, PANEL)
		gfx.text(60, y, fmt.tprintf("%d", i + 1), DIM, 2)
		gfx.text(92, y, name(p), COLORS[p], 2)
		if !final {gfx.text(280, y, fmt.tprintf("%d", s.score), TEXT, 2)}
		gfx.text(372, y, fmt.tprintf("%d", s.total + s.score), WHITE, 2)
	}
	if final {
		a := &g.seat[order[0]]
		if g.people == 1 {
			gfx.text_c(W / 2, 200, app.record ? "YOUR BEST TOURNAMENT YET!" : fmt.tprintf("YOUR BEST TOURNAMENT IS %d.", app.most), app.record ? GOLD : TEXT)
		} else {
			b := &g.seat[order[1]]
			tie := a.total + a.score == b.total + b.score
			gfx.text_c(W / 2, 352, tie ? "A TIE AT THE TOP" : fmt.tprintf("%s WINS THE WAR", name(order[0])), GOLD, 2)
		}
	}
	wide(W / 2 - 110, 400, 220, 40, final ? "BACK TO THE START (ENTER)" : last ? "THE END (ENTER)" : fmt.tprintf("ROUND %d (ENTER)", g.round + 1), ID_GO, INK, GOLD)
}

title :: proc() {
	t := "WORD WARS"
	for i in 0 ..< len(t) {
		if t[i] == ' ' {continue}
		x := 22 + i * 52
		gfx.rect(x, 24, 48, 52, 0xc8b480)
		gfx.rect(x, 24, 48, 47, TILE)
		gfx.text(x + 8, 32, t[i:i + 1], i < 4 ? 0xb03028 : 0x2848a0, 4)
	}
	lines := [?]string {
		"THIRTEEN LETTERS AND THREE MINUTES. MAKE WORDS OF",
		"THREE LETTERS OR MORE, USING EACH LETTER ONCE.",
		"",
		"ONLY FIVE WORDS OF ANY LENGTH COUNT, SO THE SHORT",
		"ONES RUN OUT. TEN POINTS A LETTER, AND LONG WORDS",
		"PAY A BONUS THAT GROWS WITH EACH ONE YOU FIND.",
		"",
		"PAST 1,750 IN A ROUND, BONUSES DOUBLE AND YOU GET",
		"ANOTHER MINUTE. A WORD THAT IS NOT ON THE LIST",
		"COSTS THREE SECONDS. FIVE ROUNDS, AND THE LAST ONE",
		"HAS TWENTY LETTERS.",
	}
	for l, i in lines {gfx.text(56, 98 + i * 16, l, TEXT)}
	gfx.text_c(W / 2, 290, "HOW MANY PLAYERS? THEY TAKE TURNS.", DIM)
	for i in 0 ..< game.PEOPLE {
		on := app.people == i + 1
		wide(40 + i * 73, 306, 66, 36, fmt.tprintf("%d", i + 1), ID_PEOPLE + i, on ? INK : TEXT, on ? COLORS[i] : BTN)
	}
	wide(W / 2 - 120, 358, 240, 42, "ROLL THE LETTERS (ENTER)", ID_GO, INK, GOLD)
	if app.people == 1 && app.best > 0 {
		gfx.text_c(W / 2, 412, app.most > 0 ? fmt.tprintf("YOUR BEST ROUND: %d. TOURNAMENT: %d.", app.best, app.most) : fmt.tprintf("YOUR BEST ROUND: %d.", app.best), GOLD)
	}
	gfx.text_c(W / 2, 436, "WORD LIST: SCOWL, BY KEVIN ATKINSON AND OTHERS.", DIM)
	gfx.text_c(W / 2, 456, "AFTER ROWLAND ARCHER (SOFTSIDE, JULY 1981).", DIM)
}
