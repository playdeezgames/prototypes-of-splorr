#+build js
package main

// Numbagels' page: the turns above, the number being made and the keys below. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x1a1410
PANEL :: 0x2a2018
TEXT :: 0xf6ead8
DIM :: 0xa89478
FAINT :: 0x5a4a3a
GOLD :: 0xf4b942
GREEN :: 0x7cd07c
RED :: 0xe86a50
BTN :: 0x3c2e20
INK :: 0x1a1410

SIZES := [game.Size]string{.Three = "THREE DIGITS", .Four = "FOUR DIGITS", .Five = "FIVE DIGITS"}

Stats :: struct {
	games, turns, lost, best: int,
}

App :: struct {
	playing:  bool,
	g:        game.Game,
	size:     game.Size,
	reversed: bool,
	entry:    [dynamic; game.MOST]int,
	marks:    [10]int, // 1 in, 2 out
	marking:  bool, // the next digit is marked, not entered
	showing:  bool, // how many still fit
	fits:     int,
	clue:     game.Clue, // being given
	bad:      bool, // that clue cannot be
	stats:    [game.Size]Stats,
	record:   bool,
	t, since: f32,
}

app: App

ID_SIZE :: 1
ID_WAY :: 5
ID_PLAY :: 8
ID_MENU :: 9
ID_KEY :: 10
ID_MARK :: 20
ID_ENTER :: 30
ID_BACK :: 31
ID_GIVE :: 32
ID_FITS :: 33
ID_C :: 40
ID_R :: 50

main :: proc() {
	buf: [64]u8
	for s in game.Size {
		v, ok := gfx.store_get(fmt.tprintf("stats%d", int(s)), buf[:])
		if !ok {continue}
		n: [4]int
		i := 0
		for f in strings.split_iterator(&v, " ") {
			if k, fine := strconv.parse_int(f); fine && i < 4 {n[i] = k}
			i += 1
		}
		app.stats[s] = {n[0], n[1], n[2], n[3]}
	}
}

play :: proc() {
	game.start(&app.g, app.size, app.reversed, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record, app.marking, app.bad = true, false, false, false
	app.marks, app.clue = {}, {}
	clear(&app.entry)
	app.since = 0
	app.fits = game.left(&app.g)
	gfx.tone(392, 90, .Triangle, 0.08)
	gfx.tone(523, 120, .Triangle, 0.08, 90)
}

digit :: proc(d: int) {
	g := &app.g
	if g.end != .Going || g.reversed {return}
	if app.marking {
		app.marks[d] = (app.marks[d] + 1) % 3
		app.marking = false
		gfx.tone(660, 30, .Triangle, 0.06)
		return
	}
	n := game.DIGITS[g.size]
	bad := len(app.entry) == n || d == 0 && len(app.entry) == 0
	for e in app.entry {if e == d {bad = true}}
	if bad {
		gfx.tone(130, 100, .Square, 0.05)
		return
	}
	append(&app.entry, d)
	gfx.tone(440 + f32(d) * 30, 40, .Triangle, 0.08)
}

back :: proc() {
	if app.g.reversed {
		app.clue, app.bad = {}, false
	} else if len(app.entry) > 0 {pop(&app.entry)}
	gfx.tone(300, 30, .Triangle, 0.06)
}

enter :: proc() {
	g := &app.g
	if g.end != .Going {
		play()
		return
	}
	if g.reversed {
		if !game.answer(g, app.clue) {
			app.bad = true
			gfx.tone(130, 120, .Square, 0.05)
			return
		}
		app.clue, app.bad = {}, false
	} else {
		if len(app.entry) < game.DIGITS[g.size] {
			gfx.tone(130, 100, .Square, 0.05)
			return
		}
		c: game.Code
		for e, i in app.entry {c[i] = e}
		game.guess(g, c)
		clear(&app.entry)
	}
	app.since = 0
	app.fits = game.left(g)
	if g.end != .Going {
		over()
		return
	}
	k := g.turns[len(g.turns) - 1].clue
	for i in 0 ..< k.right {gfx.tone(784, 70, .Square, 0.04, f32(i) * 90)}
	for i in 0 ..< k.elsewhere {gfx.tone(494, 70, .Triangle, 0.08, f32(i + k.right) * 90)}
	if k.right + k.elsewhere == 0 {gfx.tone(180, 180, .Triangle, 0.08)}
}

over :: proc() {
	g := &app.g
	if g.end == .Found {
		for f, i in ([4]f32{523, 659, 784, 1047}) {gfx.tone(f, 130, .Square, 0.05, f32(i) * 110)}
	} else {
		gfx.tone(220, 250, .Saw, 0.05)
		gfx.tone(165, 400, .Saw, 0.05, 250)
	}
	if g.reversed {return}
	s := &app.stats[g.size]
	s.games += 1
	s.turns += game.counts(g)
	if g.end == .Found {
		if s.best == 0 || len(g.turns) < s.best {
			s.best = len(g.turns)
			app.record = true
		}
	} else {s.lost += 1}
	gfx.store_set(fmt.tprintf("stats%d", int(g.size)), fmt.tprintf("%d %d %d %d", s.games, s.turns, s.lost, s.best))
}

give_up :: proc() {
	if app.g.end != .Going || app.g.reversed {return}
	game.give_up(&app.g)
	over()
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	app.since += f32(min(dt, 0.1))
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if !app.playing {
		if c >= '1' && c <= '3' {app.size = game.Size(c - '1')}
		if c == 'C' {app.reversed = !app.reversed}
		if c == gfx.KEY_ENTER {play()}
		return
	}
	switch c {
	case gfx.KEY_ESCAPE:
		app.playing = false
	case gfx.KEY_ENTER:
		enter()
	case gfx.KEY_BACKSPACE:
		back()
	case '0' ..= '9':
		digit(c - '0')
	case 'N':
		app.marking = !app.marking && !app.g.reversed
	case 'F':
		app.showing = !app.showing
	case 'G':
		give_up()
	case 'C':
		add(&app.clue.right)
	case 'R':
		add(&app.clue.elsewhere)
	}
}

add :: proc(v: ^int) {
	if !app.g.reversed || app.g.end != .Going {return}
	v^ = v^ == game.DIGITS[app.g.size] ? 0 : v^ + 1
	app.bad = false
	gfx.tone(500, 30, .Triangle, 0.06)
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch id {
	case ID_SIZE ..= ID_SIZE + 2:
		app.size = game.Size(id - ID_SIZE)
	case ID_WAY, ID_WAY + 1:
		app.reversed = id == ID_WAY + 1
	case ID_PLAY:
		play()
	case ID_MENU:
		app.playing = false
	case ID_KEY ..= ID_KEY + 9:
		digit(id - ID_KEY)
	case ID_MARK ..= ID_MARK + 9:
		app.marking = true
		digit(id - ID_MARK)
	case ID_ENTER:
		enter()
	case ID_BACK:
		back()
	case ID_GIVE:
		give_up()
	case ID_FITS:
		app.showing = !app.showing
	case ID_C ..= ID_C + 5:
		app.clue.right, app.bad = id - ID_C, false
	case ID_R ..= ID_R + 5:
		app.clue.elsewhere, app.bad = id - ID_R, false
	}
}

// ---- drawing ----

// A bagel: a ring, for a digit in its place; half of one for a digit that belongs elsewhere.
bagel :: proc(x, y: int, col: u32, whole: bool) {
	if whole {
		gfx.rect(x + 2, y, 8, 12, col)
		gfx.rect(x, y + 2, 12, 8, col)
		gfx.rect(x + 4, y + 4, 4, 4, BG)
	} else {
		gfx.frame(x + 1, y + 1, 10, 10, col)
		gfx.frame(x + 2, y + 2, 8, 8, col)
	}
}

pad :: proc(x, y, w, h: int, label: string, id: int, on: bool, fg: u32 = TEXT, bg: u32 = BTN, size := 1) {
	gfx.rect(x, y, w, h, on ? bg : PANEL)
	gfx.text_c(x + w / 2, y + h / 2 - 4 * size, label, on ? fg : FAINT, size)
	if on {gfx.zone(x - 1, y - 1, w + 2, h + 2, id)}
}

spaced :: proc(x, y: int, c: game.Code, n: int, col: u32) {
	for i in 0 ..< n {gfx.text(x + i * 20, y, fmt.tprintf("%d", c[i]), col, 2)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	n := game.DIGITS[g.size]
	gfx.text(8, 10, g.reversed ? "THE COMPUTER LOOKS FOR YOUR NUMBER" : "FIND THE NUMBER", GOLD)
	s := fmt.tprintf("TURN %d OF %d", min(len(g.turns) + (g.end == .Going ? 1 : 0), game.TURNS[g.size]), game.TURNS[g.size])
	gfx.text(W - 8 - gfx.text_width(s), 10, s, TEXT)
	for i in 0 ..< game.TURNS[g.size] {
		x, y := 8 + i / 12 * 252, 30 + i % 12 * 20
		if i % 2 == 0 {gfx.rect(x, y - 2, 244, 20, PANEL)}
		gfx.text(x + 4, y + 4, fmt.tprintf("%2d", i + 1), FAINT)
		if i >= len(g.turns) {continue}
		t := g.turns[i]
		last := i == len(g.turns) - 1
		spaced(x + 30, y, t.code, n, last ? 0xffffff : TEXT)
		k := 0
		for _ in 0 ..< t.clue.right {
			if !last || app.since > f32(k) * 0.09 {bagel(x + 150 + k * 18, y + 2, GREEN, true)}
			k += 1
		}
		for _ in 0 ..< t.clue.elsewhere {
			if !last || app.since > f32(k) * 0.09 {bagel(x + 150 + k * 18, y + 2, GOLD, false)}
			k += 1
		}
		if k == 0 {gfx.text(x + 150, y + 4, "NOTHING", DIM)}
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
	if g.end != .Going {
		draw_end()
		return
	}
	if g.reversed {
		draw_answer()
		return
	}
	for i in 0 ..< n {
		gfx.rect(8 + i * 42, 282, 36, 40, PANEL)
		gfx.frame(8 + i * 42, 282, 36, 40, i == len(app.entry) ? GOLD : FAINT)
		if i < len(app.entry) {gfx.text(8 + i * 42 + 6, 290, fmt.tprintf("%d", app.entry[i]), TEXT, 3)}
	}
	pad(228, 282, 130, 40, "ENTER", ID_ENTER, len(app.entry) == n, INK, GOLD, 2)
	pad(366, 282, 138, 40, "BACKSPACE", ID_BACK, len(app.entry) > 0)
	for d in 0 ..< 10 {
		used := d == 0 && len(app.entry) == 0
		for e in app.entry {if e == d {used = true}}
		m := app.marks[d]
		pad(8 + d % 5 * 58, 334 + d / 5 * 42, 52, 36, fmt.tprintf("%d", d), ID_KEY + d, !used && len(app.entry) < n, m == 1 ? GREEN : m == 2 ? RED : TEXT, BTN, 2)
		x, y := 310 + d % 5 * 40, 350 + d / 5 * 34
		gfx.rect(x, y, 34, 28, m == 1 ? 0x24482c : m == 2 ? 0x54241c : PANEL)
		gfx.text_c(x + 17, y + 10, fmt.tprintf("%d", d), m == 1 ? GREEN : m == 2 ? RED : DIM)
		if m == 2 {gfx.rect(x + 5, y + 13, 24, 2, RED)}
		gfx.zone(x - 2, y - 2, 38, 32, ID_MARK + d)
	}
	gfx.text(310, 334, app.marking ? "WHICH DIGIT?" : "NOTES (N): IN, OUT", app.marking ? GOLD : DIM)
	pad(8, 424, 160, 26, app.showing ? fmt.tprintf("F: %d STILL FIT", app.fits) : "F: HOW MANY FIT?", ID_FITS, true, app.showing ? GOLD : TEXT)
	pad(176, 424, 110, 26, "G: GIVE UP", ID_GIVE, true)
	bagel(8, 458, GREEN, true)
	gfx.text(26, 460, "IN PLACE", DIM)
	bagel(104, 458, GOLD, false)
	gfx.text(122, 460, "IN THE NUMBER, ELSEWHERE", DIM)
}

draw_answer :: proc() {
	g := &app.g
	n := game.DIGITS[g.size]
	gfx.text(8, 292, "IS IT", TEXT)
	for i in 0 ..< n {
		gfx.rect(60 + i * 42, 280, 36, 40, PANEL)
		gfx.text(66 + i * 42, 288, fmt.tprintf("%d", g.next[i]), GOLD, 3)
	}
	gfx.text(280, 288, "HOW MANY DIGITS ARE...", TEXT)
	gfx.text(280, 304, fmt.tprintf("(%d NUMBERS STILL FIT)", app.fits), DIM)
	bagel(8, 342, GREEN, true)
	gfx.text(28, 344, "IN PLACE (C)", TEXT)
	bagel(8, 384, GOLD, false)
	gfx.text(28, 386, "ELSEWHERE (R)", TEXT)
	for i in 0 ..= n {
		a, b := app.clue.right == i, app.clue.elsewhere == i
		pad(150 + i * 50, 332, 44, 34, fmt.tprintf("%d", i), ID_C + i, true, a ? INK : TEXT, a ? GREEN : BTN, 2)
		pad(150 + i * 50, 374, 44, 34, fmt.tprintf("%d", i), ID_R + i, true, b ? INK : TEXT, b ? GOLD : BTN, 2)
	}
	pad(150, 418, 244, 32, "THAT'S IT (ENTER)", ID_ENTER, true, INK, GOLD)
	if app.bad {gfx.text(8, 460, "THAT CANNOT BE. COUNT AGAIN.", RED)} else {gfx.text(8, 460, "KEYS C AND R COUNT UP, BACKSPACE CLEARS.", DIM)}
}

draw_end :: proc() {
	g := &app.g
	n := game.DIGITS[g.size]
	big, col := "", u32(GREEN)
	small := ""
	#partial switch g.end {
	case .Found:
		big = g.reversed ? "FOUND IT!" : "RIGHT!"
		small = fmt.tprintf("IN %d TURN%s%s", len(g.turns), len(g.turns) > 1 ? "S" : "", app.record ? ", YOUR BEST YET!" : ".")
	case .Out_Of_Turns:
		big, col = g.reversed ? "YOU WIN" : "OUT OF TURNS", g.reversed ? GREEN : RED
	case .Given_Up:
		big, col = "GIVEN UP", RED
	case .Muddled:
		big, col = "NO NUMBER FITS", RED
		small = "ONE OF YOUR ANSWERS MUST HAVE BEEN WRONG."
	}
	gfx.text_c(W / 2, 286, big, col, 3)
	if !g.reversed && g.end != .Found {
		gfx.text(130, 322, "IT WAS", TEXT)
		spaced(200, 318, g.secret, n, GOLD)
	} else {gfx.text_c(W / 2, 322, small, TEXT)}
	if !g.reversed {
		s := app.stats[g.size]
		gfx.text_c(W / 2, 346, fmt.tprintf("%d PLAYED, %.1f TURNS A GAME, %d NOT FOUND", s.games, f64(s.turns) / f64(max(s.games, 1)), s.lost), DIM)
	}
	gfx.button(W / 2 - 110, 376, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "NUMBAGELS", GOLD, 5)
	lines := [?]string {
		"THE COMPUTER THINKS OF A NUMBER. NO TWO OF ITS DIGITS ARE",
		"ALIKE, AND IT NEVER STARTS WITH 0. FIND IT IN AS FEW TURNS",
		"AS YOU CAN. EACH GUESS EARNS",
	}
	for l, i in lines {gfx.text(8, 88 + i * 15, l, TEXT)}
	bagel(24, 138, GREEN, true)
	gfx.text(44, 140, "A WHOLE BAGEL FOR A DIGIT IN ITS PLACE,", TEXT)
	bagel(24, 156, GOLD, false)
	gfx.text(44, 158, "AN EMPTY ONE FOR A DIGIT THAT BELONGS ELSEWHERE.", TEXT)
	gfx.text(8, 178, "THEY DO NOT SAY WHICH DIGIT IS MEANT.", TEXT)
	for s in game.Size {
		on := app.size == s
		y := 206 + int(s) * 24
		gfx.button(8, y, fmt.tprintf("%d %s", int(s) + 1, SIZES[s]), ID_SIZE + int(s), on ? INK : TEXT, on ? GOLD : BTN)
		if k := app.stats[s]; k.games > 0 {
			gfx.text(150, y + 4, k.best > 0 ? fmt.tprintf("BEST %d, AVERAGE %.1f IN %d GAMES", k.best, f64(k.turns) / f64(k.games), k.games) : fmt.tprintf("NOT FOUND YET, %d PLAYED", k.games), GREEN)
		} else {gfx.text(150, y + 4, fmt.tprintf("%d TURNS", game.TURNS[s]), DIM)}
	}
	x := 8
	gfx.text(x, 290, "C:", DIM)
	x += 24
	x += gfx.button(x, 286, "YOU GUESS", ID_WAY, !app.reversed ? INK : TEXT, !app.reversed ? GOLD : BTN) + 12
	gfx.button(x, 286, "THE COMPUTER GUESSES YOURS", ID_WAY + 1, app.reversed ? INK : TEXT, app.reversed ? GOLD : BTN)
	gfx.button(W / 2 - 96, 330, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 432, "AFTER \"NUMBAGELS\" BY PETER KRISCH", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JUNE 1980).", DIM)
}
