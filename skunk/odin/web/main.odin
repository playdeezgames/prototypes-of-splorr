#+build js
package main

// Skunk's page: two dice, up to four players, and the nerve to roll again. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
TEXT :: 0xe8e4dc
WHITE :: 0xffffff
GOLD :: 0xf6c040

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

keep :: proc(key: string, n: int) {gfx.store_set(key, fmt.tprintf("%d", n))}

seed :: proc() -> u64 {return u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)}

big :: proc(x, y, w, h: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, on ? bg : OFF)
	gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? fg : DIM)
	if on {gfx.zone(x, y, w, h, id)}
}

credit :: proc(a, b: string) {
	gfx.text_c(W / 2, 446, a, DIM)
	gfx.text_c(W / 2, 460, b, DIM)
}

BG :: 0x141c14
DIM :: 0x8ca88c
BTN :: 0x2c4c34
OFF :: 0x1c2c20
INK :: 0x101410
STINK :: 0x90d848
COL := [4]u32{0xf07048, 0x58b8f0, 0xf0d050, 0xd080f0}
SEATS := [game.Seat]string{.Nobody = "NOBODY", .Player = "PLAYER", .Apple = "APPLE", .Careful = "CAREFUL"}
GOALS := [3]int{50, 100, 200}

Show :: enum {Ready, Rolling, Result}

App :: struct {
	playing: bool,
	seat:    [4]game.Seat,
	goal:    int,
	g:       game.Game,
	show:    Show,
	wait:    f32,
	t:       f32,
	shown:   [4]f32, // the scores, counting up and down
	won:     int,
	lost:    int,
	pot:     int, // the turn's points as shown: behind the game's while the dice roll
	best:    int, // the most ever banked in one turn
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_ROLL :: 3
ID_STOP :: 4
ID_SEAT :: 10
ID_GOAL :: 20

main :: proc() {
	app.seat = {.Player, .Apple, .Careful, .Nobody}
	app.goal = 1
	app.won, app.lost, app.best = stored("won"), stored("lost"), stored("best")
}

count :: proc(a: game.Seat) -> (n: int) {
	for s in app.seat {n += int(s == a)}
	return
}

enough :: proc() -> bool {return count(.Nobody) <= 2}

play :: proc() {
	if !enough() {gfx.tone(140, 90, .Square, 0.05); return}
	game.start(&app.g, app.seat, GOALS[app.goal], seed())
	app.playing, app.show, app.wait, app.shown = true, .Ready, 0.8, {}
	for i in 0 ..< 5 {gfx.tone(330 + f32(i) * 66, 60, .Square, 0.04, f32(i) * 60)}
}

person :: proc() -> bool {return app.g.seat[app.g.turn] == .Player}
yours :: proc() -> bool {return app.playing && !app.g.over && person() && app.show == .Ready}

throw :: proc() {
	app.pot = app.g.pot
	game.roll(&app.g)
	app.show, app.wait = .Rolling, 0.6
	for i in 0 ..< 6 {gfx.noise(20, 0.08, f32(i) * 90); gfx.tone(300 + f32(i * 53 % 200), 18, .Square, 0.04, f32(i) * 90)}
}

bank :: proc() {
	g := &app.g
	if person() && g.pot > app.best {app.best = g.pot; keep("best", g.pot)}
	n := g.pot
	if !game.stop(g) {return}
	for i in 0 ..< min(n / 4 + 1, 10) {gfx.tone(500 + f32(i) * 40, 30, .Square, 0.04, f32(i) * 40)}
	app.wait = 0.9
	check()
}

check :: proc() {
	g := &app.g
	if !g.over {return}
	app.wait = 1
	up := g.seat[g.winner] == .Player
	if app.seat == g.seat && count(.Player) == 1 {
		if up {app.won += 1; keep("won", app.won)} else {app.lost += 1; keep("lost", app.lost)}
	}
	for i in 0 ..< 7 {gfx.tone(up ? 440 + f32(i) * 80 : 400 - f32(i) * 40, 110, .Triangle, 0.1, 300 + f32(i) * 110)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.wait = max(app.wait - d, 0)
	g := &app.g
	for &s, i in app.shown {
		if app.show == .Rolling {break}
		gap := f32(g.score[i]) - s
		s += clamp(gap, -140 * d, 70 * d)
	}
	if app.playing && !g.over && app.wait <= 0 {
		switch app.show {
		case .Rolling:
			app.show = .Ready
			#partial switch g.last {
			case .Good:
				gfx.tone(440 + f32(g.pot) * 8, 70, .Triangle, 0.1)
				app.wait = person() ? 0 : 0.7
			case .Skunk:
				app.show, app.wait = .Result, 1.8
				gfx.noise(300, 0.12)
				for i in 0 ..< 3 {gfx.tone(300 - f32(i) * 60, 130, .Saw, 0.05, f32(i) * 130)}
			case .Double:
				app.show, app.wait = .Result, 2.8
				gfx.noise(700, 0.18)
				for i in 0 ..< 8 {gfx.tone(330 - f32(i) * 30, 140, .Saw, 0.06, f32(i) * 140)}
			}
		case .Result:
			app.show, app.wait = .Ready, 0.6
			g.last = .None
			game.next(g)
			check()
		case .Ready:
			if !person() {if game.again(g) {throw()} else {bank()}}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

cycle :: proc(i: int) {app.seat[i] = game.Seat((int(app.seat[i]) + 1) % len(game.Seat))}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down != 1 {return}
	c := int(code)
	enter := c == gfx.KEY_ENTER
	if !app.playing {
		switch {
		case c >= '1' && c <= '4':
			cycle(c - '1')
		case c == 'G':
			app.goal = (app.goal + 1) % 3
		case enter || c == gfx.KEY_SPACE:
			play()
		}
		return
	}
	switch {
	case c == gfx.KEY_ESCAPE:
		app.playing = false
	case app.g.over:
		if enter && app.wait <= 0 {play()}
	case !yours():
	case c == gfx.KEY_SPACE || c == 'R':
		throw()
	case enter || c == 'S':
		bank()
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.wait <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_ROLL:
		if yours() {throw()}
	case ID_STOP:
		if yours() {bank()}
	case ID_SEAT ..< ID_SEAT + 4:
		cycle(id - ID_SEAT)
	case ID_GOAL ..< ID_GOAL + 3:
		app.goal = id - ID_GOAL
	}
}

// ---- drawing ----

SKUNK := [14]string {
	"..........###...",
	".........#ooo#..",
	"........#oo##o#.",
	"........#o#..#o#",
	".#.#....#o#..#o#",
	".###....#oo#..##",
	"##o##....#o#....",
	"#w#o##...#o##...",
	"####o######o##..",
	".#k##oooooooo#..",
	"..#############.",
	"...###########..",
	"...#.#....#.#...",
	"...#.#....#.#...",
}

// z pixels to a dot, 16 by 14 dots.
skunk :: proc(x, y, z: int, body: u32 = INK) {
	for row, j in SKUNK {
		for i in 0 ..< len(row) {
			col: u32
			switch row[i] {
			case '#':
				col = body
			case 'o', 'w':
				col = WHITE
			case 'k':
				col = 0xf08090
			case:
				continue
			}
			gfx.rect(x + i * z, y + j * z, z, z, col)
		}
	}
}

die :: proc(x, y, s, n: int, hot := false) {
	gfx.rect(x + 4, y, s - 8, s, hot ? STINK : 0xf8f4e8)
	gfx.rect(x, y + 4, s, s - 8, hot ? STINK : 0xf8f4e8)
	if n == 1 {z := s / 20; skunk(x + (s - 16 * z) / 2, y + (s - 14 * z) / 2, z); return}
	p := s / 6
	dot :: proc(x, y, s, p, a, b: int) {gfx.rect(x + s * a / 4 - p / 2, y + s * b / 4 - p / 2, p, p, INK)}
	if n % 2 == 1 {dot(x, y, s, p, 2, 2)}
	dot(x, y, s, p, 1, 1); dot(x, y, s, p, 3, 3)
	if n >= 4 {dot(x, y, s, p, 3, 1); dot(x, y, s, p, 1, 3)}
	if n == 6 {dot(x, y, s, p, 1, 2); dot(x, y, s, p, 3, 2)}
}

name :: proc(i: int) -> string {
	s := app.g.seat[i]
	k := 0
	for o, j in app.g.seat {if o == s && j <= i {k += 1}}
	if s == .Player && count(.Player) == 1 {return "YOU"}
	return k > 1 || s == .Player ? fmt.tprintf("%s %d", SEATS[s], k) : SEATS[s]
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	pot := app.show == .Rolling ? app.pot : g.pot
	// the players, each with a column that grows toward the goal
	for i in 0 ..< 4 {
		x := 8 + i * 126
		if g.seat[i] == .Nobody {continue}
		on := i == g.turn && !g.over
		gfx.rect(x, 300, 118, 116, on ? 0x284030 : 0x1c281e)
		if on {gfx.frame(x, 300, 118, 116, COL[i]); gfx.frame(x + 1, 301, 116, 114, COL[i])}
		gfx.text_c(x + 59, 308, name(i), COL[i])
		gfx.text_c(x + 59, 328, fmt.tprintf("%d", int(app.shown[i] + 0.5)), WHITE, 4)
		w := clamp(int(app.shown[i]) * 102 / g.goal, 0, 102)
		gfx.rect(x + 8, 372, 102, 10, INK)
		gfx.rect(x + 8, 372, w, 10, COL[i])
		if on && pot > 0 {gfx.rect(x + 8 + w, 372, min(pot * 102 / g.goal, 102 - w), 10, int(app.t * 4) % 2 == 0 ? WHITE : STINK)}
		if g.score[i] >= g.goal {gfx.text_c(x + 59, 394, "HAS THE GOAL", GOLD)} else if on && pot > 0 {gfx.text_c(x + 59, 394, fmt.tprintf("+%d = %d", pot, g.score[i] + pot), STINK)}
	}
	gfx.text(8, 10, fmt.tprintf("TO %d", g.goal), DIM)
	if g.over {
		gfx.text_c(W / 2, 60, g.seat[g.winner] == .Player && count(.Player) == 1 ? "YOU WIN!" : fmt.tprintf("%s WINS", name(g.winner)), COL[g.winner], 4)
		skunk(W / 2 - 64, 120, 8, 0x404844)
		big(W / 2 - 110, 250, 220, 36, "AGAIN (ENTER)", ID_PLAY, app.wait <= 0, INK, GOLD)
	} else {
		gfx.text_c(W / 2, 10, fmt.tprintf("%s", person() ? count(.Player) == 1 ? "YOUR TURN" : fmt.tprintf("%s'S TURN", name(g.turn)) : fmt.tprintf("%s IS PLAYING", name(g.turn))), COL[g.turn], 2)
		if g.rolls > 0 {
			rolling := app.show == .Rolling
			for v, i in g.dice {
				n := rolling ? (int(app.t * 20) + i * 3) % 6 + 1 : v
				hop := rolling ? int(app.wait * 10) % 2 * 6 : 0
				die(W / 2 - 110 + i * 120, 44 - hop + (rolling ? i * 4 : 0), 100, n, !rolling && v == 1)
			}
			if !rolling {
				switch g.last {
				case .Good:
					gfx.text_c(W / 2, 156, fmt.tprintf("%d THIS TURN", g.pot), WHITE, 3)
				case .Skunk:
					gfx.text_c(W / 2, 156, "SKUNK!", STINK, 3)
					gfx.text_c(W / 2, 186, g.lost > 0 ? fmt.tprintf("THIS TURN'S %d ARE GONE.", g.lost) : "NOTHING THIS TURN.", TEXT)
				case .Double:
					gfx.text_c(W / 2, 156, "DOUBLE SKUNK!", STINK, 3)
					gfx.text_c(W / 2, 186, g.lost > 0 ? fmt.tprintf("THE WHOLE SCORE IS GONE: %d POINTS.", g.lost) : "LUCKILY THERE WAS NOTHING TO LOSE.", TEXT)
				case .None:
				}
			}
		} else {
			skunk(W / 2 - 64, 46, 8, 0x404844)
		}
		m := game.mark(g)
		if app.show != .Result {
			if m > 0 {gfx.text_c(W / 2, 190, fmt.tprintf("LAST TURN: BEAT %d.", m), GOLD)} else if g.last == .Good && g.rolls > 0 && app.show == .Ready && g.score[g.turn] + g.pot >= g.goal {gfx.text_c(W / 2, 190, "THAT IS ENOUGH FOR THE GOAL.", GOLD)}
		}
		if person() {
			ok := yours()
			big(W / 2 - 210, 214, 200, 52, g.rolls > 0 ? "ROLL AGAIN (SPACE)" : "ROLL (SPACE)", ID_ROLL, ok, INK, STINK)
			big(W / 2 + 10, 214, 200, 52, pot > 0 ? fmt.tprintf("STOP, KEEP %d (ENTER)", pot) : "STOP (ENTER)", ID_STOP, ok && g.pot > 0, INK, GOLD)
			gfx.text_c(W / 2, 276, "A SKUNK COMES UP IN 11 ROLLS OF 36, TWO OF THEM IN 1 OF 36.", DIM)
		}
	}
	gfx.button(W - 48, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text(150, 30, "SKUNK", GOLD, 7)
	skunk(24, 18, 6, 0x586058)
	gfx.text(150, 92, "HOW FAR CAN YOU PUSH YOUR LUCK?", STINK)
	lines := [?]string {
		"ROLL TWO DICE AND ADD THEM UP, AS OFTEN AS YOU DARE, THEN STOP",
		"AND KEEP THE POINTS. THE ONE ON EACH DIE IS A SKUNK.",
		"ONE SKUNK: YOU LOSE WHAT YOU ROLLED THIS TURN.",
		"TWO SKUNKS: YOU LOSE YOUR WHOLE SCORE.",
		"WHEN SOMEBODY REACHES THE GOAL, EVERYONE ELSE GETS ONE LAST",
		"TURN TO BEAT IT.",
	}
	for l, i in lines {gfx.text(8, 124 + i * 16, l, TEXT)}
	for s, i in app.seat {
		x := 8 + i * 126
		gfx.text_c(x + 59, 234, fmt.tprintf("SEAT %d", i + 1), COL[i])
		big(x, 246, 118, 34, SEATS[s], ID_SEAT + i, true, s == .Nobody ? DIM : INK, s == .Nobody ? OFF : COL[i])
	}
	gfx.text_c(W / 2, 290, "TAP A SEAT TO CHANGE WHO SITS THERE.", DIM)
	gfx.text_c(W / 2, 304, "APPLE STOPS ON A WHIM, AS IN THE LISTING. CAREFUL STOPS AT 20.", DIM)
	gfx.text(118, 334, "GOAL", DIM)
	for n, i in GOALS {big(160 + i * 80, 324, 70, 28, fmt.tprintf("%d", n), ID_GOAL + i, true, i == app.goal ? INK : TEXT, i == app.goal ? GOLD : BTN)}
	big(W / 2 - 110, 364, 220, 38, enough() ? "PLAY (ENTER)" : "SEAT TWO OR MORE", ID_PLAY, enough(), INK, GOLD)
	if app.won + app.lost > 0 {gfx.text_c(W / 2, 410, fmt.tprintf("YOU WON %d OF %d GAMES. BEST TURN %d.", app.won, app.won + app.lost, app.best), GOLD)}
	gfx.text_c(W / 2, 426, "KEYS: 1 TO 4 FOR THE SEATS, G FOR THE GOAL.", DIM)
	credit("AFTER \"SKUNK\" BY JOHN DAOUST", "(SOFTSIDE, APRIL 1981).")
}
