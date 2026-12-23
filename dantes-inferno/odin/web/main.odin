#+build js
package main

// Dante's Inferno's page: the room in the double-width letters of CHR$(23), six ways to go, and,
// unless you would rather draw your own map, a note on each way of where it led last time.
// Rules and map in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x0a0604
PANEL :: 0x1a0e0a
TEXT :: 0xf0dcc8
DIM :: 0x9a7c6c
GOLD :: 0xf4c542
RED :: 0xf05a30
GREEN :: 0x8ad06a
BTN :: 0x2c1812
INK :: 0x0a0604

State :: enum {
	Title,
	Play,
	Offer, // the contract is here: take it?
	Ambush,
	Won,
}

App :: struct {
	state:   State,
	g:       game.Game,
	descent: game.Descent,
	step:    game.Step,
	been:    [game.ROOMS + 1][game.Dir]int, // where each way led last
	notes:   bool,
	best:    [game.Descent]int,
	record:  bool,
	said:    string, // over the room, when something has just happened
	fire:    [64]f32,
	flare:   f32,
	t:       f32,
}

app: App

ID_DESCENT :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_NOTES :: 12
ID_YES :: 13
ID_NO :: 14
ID_DIR :: 20

DIR_NAMES := [game.Dir]string{.Back = "BACK", .Left = "LEFT", .Up = "UP", .Down = "DOWN", .Right = "RIGHT", .Forward = "FORWARD"}

main :: proc() {
	app.notes = true
	buf: [16]u8
	for k in game.Descent {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(k)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[k] = n}
		}
	}
	if v, ok := gfx.store_get("notes", buf[:]); ok {app.notes = v != "0"}
}

play :: proc() {
	game.start(&app.g, app.descent, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.been = {}
	app.step = {}
	app.said = ""
	app.record = false
	app.state = .Play
	gfx.tone(110, 500, .Saw, 0.05); gfx.tone(104, 700, .Saw, 0.05, 300)
}

go :: proc(d: game.Dir) {
	if app.state != .Play {return}
	g := &app.g
	was := g.room
	app.said = ""
	app.step = game.move(g, d)
	s := &app.step
	// what to remember of that way: the first thing met, or the room it ended in
	if was != game.DEAD_END {
		first := s.seen[0]
		app.been[was][d] = g.room == was && first != was ? first : g.room
	}
	switch {
	case g.won:
		app.state = .Won
		app.record = app.best[g.descent] == 0 || g.moves < app.best[g.descent]
		if app.record {
			app.best[g.descent] = g.moves
			gfx.store_set(fmt.tprintf("best%d", int(g.descent)), fmt.tprintf("%d", g.moves))
		}
		for f, i in ([4]f32{392, 523, 659, 784}) {gfx.tone(f, 260, .Square, 0.04, f32(i) * 160)}
	case s.ambush:
		app.state = .Ambush
		app.flare = 1
		gfx.noise(700, 0.2); gfx.tone(90, 700, .Saw, 0.08)
	case s.found:
		app.state = .Offer
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(784, 200, .Square, 0.04, 130)
	case s.n > 1 || s.seen[0] == 2:
		app.flare = 0.6
		gfx.tone(130, 140, .Saw, 0.06)
	case:
		gfx.noise(50, 0.05); gfx.noise(50, 0.05, 140)
	}
}

answer :: proc(yes: bool) {
	if app.state != .Offer {return}
	game.take(&app.g, yes)
	app.state = .Play
	app.step = {}
	app.said = yes ? "THE CONTRACT IS YOURS. NOW GET OUT!" : "YOU LEAVE IT. REMEMBER WHERE IT IS!"
	gfx.tone(yes ? 660 : 220, 160, .Square, 0.04)
}

toggle_notes :: proc() {
	app.notes = !app.notes
	gfx.store_set("notes", app.notes ? "1" : "0")
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.flare = max(0, app.flare - d)
	for &f in app.fire {
		want := f32(gfx.random()) * (0.5 + app.flare)
		f += (want - f) * min(1, d * 7)
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	switch app.state {
	case .Title:
		switch c {
		case '1', '2':
			app.descent = game.Descent(c - '1')
		case 'N':
			toggle_notes()
		case gfx.KEY_ENTER:
			play()
		}
	case .Play:
		switch c {
		case 'B', gfx.KEY_DOWN:
			go(.Back)
		case 'F', gfx.KEY_UP:
			go(.Forward)
		case 'L', gfx.KEY_LEFT:
			go(.Left)
		case 'R', gfx.KEY_RIGHT:
			go(.Right)
		case 'U':
			go(.Up)
		case 'D':
			go(.Down)
		case 'N':
			toggle_notes()
		}
	case .Offer:
		if c == 'Y' || c == 'N' {answer(c == 'Y')}
	case .Ambush:
		if c == gfx.KEY_ENTER {app.state = .Play; app.step = {}}
	case .Won:
		if c == gfx.KEY_ENTER {play()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_DIR && id < ID_DIR + 6:
		go(game.Dir(id - ID_DIR))
	case id == ID_DESCENT || id == ID_DESCENT + 1:
		app.descent = game.Descent(id - ID_DESCENT)
	case id == ID_NOTES:
		toggle_notes()
	case id == ID_YES, id == ID_NO:
		answer(id == ID_YES)
	case id == ID_PLAY:
		if app.state == .Ambush {app.state = .Play; app.step = {}} else {play()}
	case id == ID_MENU:
		app.state = .Title
	}
}

// ---- drawing ----

// Words wrapped to the width; gives the y under them.
wrap :: proc(x, y0, cols: int, s: string, col: u32, size: int) -> int {
	y := y0
	rest := s
	for len(rest) > 0 {
		n := len(rest)
		if n > cols {
			n = strings.last_index_byte(rest[:cols + 1], ' ')
			if n <= 0 {n = cols}
		}
		gfx.text(x, y, rest[:n], col, size)
		y += size * 8 + size * 4
		rest = strings.trim_left_space(rest[n:])
	}
	return y
}

flames :: proc(y, height: int) {
	for f, i in app.fire {
		h := int(f * f32(height))
		gfx.rect(i * 8, y - h, 8, h, 0x8c2410)
		gfx.rect(i * 8, y - h * 2 / 3, 8, h * 2 / 3, 0xd8501c)
		gfx.rect(i * 8, y - h / 3, 8, h / 3, 0xf4b030)
	}
}

way :: proc(x, y: int, d: game.Dir, key: string) {
	g := &app.g
	gfx.rect(x, y, 156, 44, BTN)
	gfx.frame(x, y, 156, 44, DIM)
	gfx.text(x + 8, y + 8, DIR_NAMES[d], TEXT, 2)
	gfx.text(x + 140, y + 6, key, DIM)
	gfx.zone(x, y, 156, 44, ID_DIR + int(d))
	if !app.notes {return}
	to := g.room == game.DEAD_END ? 0 : app.been[g.room][d]
	if to != 0 {gfx.text(x + 8, y + 31, game.WORDS[to].name, to == 2 || to == 10 || to == 15 ? 0x6c5448 : GOLD)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	#partial switch app.state {
	case .Title:
		draw_title()
		return
	case .Won:
		flames(H, 60)
		gfx.text_c(W / 2, 60, "CONGRATULATIONS!", GOLD, 3)
		wrap(16, 120, 30, "THE GATES CLANG SHUT BEHIND YOU. YOU HOLD THE CONTRACT TO A SPARK FROM THE STYX, AND YOUR SOUL IS YOUR OWN AGAIN.", TEXT, 2)
		gfx.text_c(W / 2, 270, fmt.tprintf("IT TOOK %d MOVES", g.moves), GOLD, 2)
		gfx.text_c(W / 2, 300, app.record ? "YOUR FEWEST YET!" : fmt.tprintf("YOUR FEWEST: %d", app.best[g.descent]), app.record ? GREEN : DIM)
		gfx.button(W / 2 - 112, 350, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
		gfx.button(W - 64, 356, "MENU", ID_MENU, TEXT, BTN)
		return
	case .Ambush:
		flames(H, 160)
		gfx.text_c(W / 2, 50, "AMBUSH!", RED, 4)
		wrap(16, 110, 30, "IMPS DROP FROM THE ROOF! THEY TEAR THE CONTRACT OUT OF YOUR HANDS, AND YOU ONLY JUST GET AWAY INTO THE DARK.", TEXT, 2)
		wrap(16, 250, 30, "THEY WILL HIDE IT BETTER NOW. BUT WHILE THEY LOOK FOR YOU, SOME PLACES MAY BE LEFT UNGUARDED.", GOLD, 2)
		gfx.button(W / 2 - 104, 370, "GO ON (ENTER)", ID_PLAY, INK, GOLD, 2)
		return
	}
	gfx.rect(0, 0, W, 26, PANEL)
	gfx.text(16, 6, game.WORDS[g.room].name, GOLD, 2)
	s := fmt.tprintf("%d MOVES", g.moves)
	gfx.text(W - 16 - len(s) * 8, 9, s, DIM)
	flames(318, app.state == .Offer ? 30 : 44)

	y := 36
	st := &app.step
	for i in 0 ..< max(0, st.n - 1) { // what was met on the way
		y = wrap(16, y, 60, game.WORDS[st.seen[i]].text, RED, 1) + 2
	}
	if st.n > 0 && st.seen[st.n - 1] == 2 {y = wrap(16, y, 60, game.WORDS[2].text, RED, 1) + 2}
	if len(app.said) > 0 {y = wrap(16, y, 60, app.said, GREEN, 1) + 2}
	y = max(y + 4, 62)
	y = wrap(16, y, 30, game.WORDS[g.room].text, TEXT, 2)

	gfx.rect(0, 318, W, H - 318, PANEL)
	if app.state == .Offer {
		gfx.text(16, 334, "AND HERE ARE SATAN'S CONTRACTS,", GOLD, 2)
		gfx.text(16, 356, "YOURS AMONG THEM. TAKE IT NOW?", GOLD, 2)
		gfx.button(16, 396, "YES (Y)", ID_YES, INK, GOLD, 2)
		gfx.button(170, 396, "NO (N)", ID_NO, TEXT, BTN, 2)
		return
	}
	if g.room == game.NEAR_RECORDS && g.alerted {gfx.text(16, y + 6, "THE SHELF YOU TOOK IT FROM IS EMPTY.", GOLD)}
	way(12, 328, .Up, "U")
	way(178, 328, .Forward, "F")
	way(344, 328, .Down, "D")
	way(12, 380, .Left, "L")
	way(178, 380, .Back, "B")
	way(344, 380, .Right, "R")
	gfx.text(16, 436, game.holding(g) ? "YOU HAVE YOUR CONTRACT. GET OUT!" : g.alerted ? "THEY HAVE HIDDEN YOUR CONTRACT AGAIN." : "FIND YOUR CONTRACT.", game.holding(g) ? GREEN : DIM)
	gfx.button(12, 454, app.notes ? "N: NOTES ON" : "N: NOTES OFF", ID_NOTES, TEXT, BTN)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	flames(H, 60)
	gfx.text_c(W / 2, 20, "DANTE'S INFERNO", GOLD, 4)
	y := wrap(16, 72, 30, "YOU SOLD YOUR SOUL TO THE DEVIL FOR THE RICHES OF THE WORLD, AND NOW YOU WANT IT BACK. GO IN BY THE GATES OF HELL, FIND YOUR CONTRACT, AND BRING IT OUT.", TEXT, 2)
	names := [game.Descent]string{.First = "1 FIRST DESCENT", .Return = "2 THE RETURN"}
	x := 16
	for k in game.Descent {
		lit := app.descent == k
		w := gfx.button(x, y + 10, names[k], ID_DESCENT + int(k), lit ? INK : TEXT, lit ? GOLD : BTN)
		if app.best[k] > 0 {gfx.text(x + 2, y + 32, fmt.tprintf("BEST: %d MOVES", app.best[k]), GREEN)}
		x += w + 16
	}
	gfx.text(16, y + 48, app.descent == .First ? "GETTING IN IS THE EASY PART." : "IT IS KEPT FURTHER IN NOW, AND THEY WILL HUNT YOU FOR IT.", DIM)
	gfx.button(16, y + 70, app.notes ? "N: NOTES ON" : "N: NOTES OFF", ID_NOTES, TEXT, BTN)
	gfx.text(130, y + 74, app.notes ? "EACH WAY SHOWS WHERE IT LED LAST TIME." : "DRAW YOUR OWN MAP, AS THEY DID IN 1980.", DIM)
	gfx.button(W / 2 - 104, y + 102, "GO IN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 392, "AFTER \"DANTE'S INFERNO\" BY GERARD BERNOR", DIM)
	gfx.text_c(W / 2, 406, "(SOFTSIDE, JANUARY 1980). SEE ALSO \"QUEST\" BY ROGER CHAFFEE", DIM)
	gfx.text_c(W / 2, 420, "(BYTE, JULY 1979), SAID TO BE ITS SOURCE.", DIM)
}
