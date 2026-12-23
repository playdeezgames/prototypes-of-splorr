#+build js
package main

// Backgammon's page: the board, the dice, and a turn made a man at a time, by tapping or with the
// arrows. Player 0 is gold and goes home at the bottom right; player 1 is blue, home at the top right.
// Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x0a0806
BOARD :: 0x1c1610
PANEL :: 0x14100c
TEXT :: 0xf0e8d8
DIM :: 0x98886c
GOLD :: 0xf4c542
BLUE :: 0x6ab0f0
RED :: 0xe8603a
GREEN :: 0x8ad06a
BTN :: 0x2a2018
INK :: 0x0a0806
PT_A :: 0x4a3420
PT_B :: 0x2e4038
MAN := [2]u32{GOLD, BLUE}
EDGE := [2]u32{0x9a7418, 0x2c5c94}

BX :: 8 // the board
BY :: 30
PW :: 35 // a point
BAR_W :: 34
TRAY_X :: BX + PW * 12 + BAR_W + 6
BH :: 330
MR :: 28 // a man

LEVELS := [game.Level]string{.Learner = "LEARNER", .Adams = "ADAMS", .Sharp = "SHARP"}
ABOUT := [game.Level]string {
	.Learner = "PLAYS QUICKLY AND NOT VERY CAREFULLY.",
	.Adams   = "SCOTT ADAMS'S OWN WAY OF JUDGING A MOVE, FROM 1978.",
	.Sharp   = "COUNTS YOUR SHOTS AND BUILDS WALLS.",
}

State :: enum {
	Title,
	Opening, // a die each
	Roll, // waiting for the player to roll
	Move,
	Stuck, // nothing to play: shown for a moment
	Think,
	Watch, // the computer's men moving
	Won,
}

App :: struct {
	state:  State,
	b:      game.Board,
	s:      int, // whose turn
	friend: bool,
	level:  game.Level,
	length: int, // points to win the match
	score:  [2]int,
	dice:   [4]int, // still to play
	nd:     int,
	rolled: [2]int,
	list:   [dynamic; 64]game.Move,
	from:   int, // the place picked up from, or -1
	cursor: int, // keyboard: index among the choices
	keys:   bool,
	undo:   [4]struct {b: game.Board, dice: [4]int, nd: int},
	nu:     int,
	turn:   game.Turn, // the computer's
	at:     int,
	clock:  f32,
	last:   [2]game.Move, // the latest man moved, to point out
	marks:  int,
	kind:   int, // 1, 2 or 3
	rng:    u64,
	tally:  [2]int, // matches won and lost against the computer
	t:      f32,
}

app: App
room: [game.MAX_TURNS]game.Turn

ID_PLAY :: 1
ID_MENU :: 2
ID_ROLL :: 3
ID_DONE :: 4
ID_UNDO :: 5
ID_FRIEND :: 6
ID_LEVEL :: 10
ID_LENGTH :: 20
ID_PLACE :: 100 // + the place, as player 0 counts it
ID_BAR :: 100
ID_TRAY :: 125

main :: proc() {
	app.length = 1
	app.level = .Adams
	app.from = -1
	app.b = game.setup()
	buf: [16]u8
	for i in 0 ..< 2 {
		if v, ok := gfx.store_get(fmt.tprintf("tally%d", i), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.tally[i] = n}
		}
	}
}

human :: proc() -> bool {return app.friend || app.s == 0}

new_match :: proc() {
	app.rng = (u64(gfx.now_ms()) ~ u64(gfx.random() * 1e12)) | 1
	for _ in 0 ..< 8 {game.next(&app.rng)}
	app.score = {}
	new_game()
}

click :: proc() {gfx.noise(35, 0.12)}
rattle :: proc() {for i in 0 ..< 4 {gfx.noise(30, 0.07, f32(i) * 55)}}

// Lines 90 to 110: a die each, and the higher starts with both.
new_game :: proc() {
	app.b = game.setup()
	app.marks = 0
	for {
		app.rolled = {game.die(&app.rng), game.die(&app.rng)}
		if app.rolled[0] != app.rolled[1] {break}
	}
	app.s = app.rolled[0] > app.rolled[1] ? 0 : 1
	app.state = .Opening
	app.clock = 0
	app.nu = 0
	app.from = -1
	app.nd = 0
	rattle()
}

roll :: proc() {
	app.rolled = {game.die(&app.rng), game.die(&app.rng)}
	rattle()
	begin()
}

// With the dice down.
begin :: proc() {
	a, c := app.rolled[0], app.rolled[1]
	app.dice = {a, c, a, a}
	app.nd = a == c ? 4 : 2
	app.nu = 0
	app.from = -1
	app.cursor = 0
	app.clock = 0
	app.marks = 0
	if !human() {
		app.state = .Think
		return
	}
	look()
	app.state = len(app.list) == 0 ? .Stuck : .Move
}

look :: proc() {
	game.legal(&app.b, app.s, app.dice[:app.nd], &app.list)
	app.cursor = 0
}

pass_turn :: proc() {
	app.s = 1 - app.s
	app.nd = 0
	app.nu = 0
	app.from = -1
	app.clock = 0
	if human() {app.state = .Roll} else {roll()}
}

finish :: proc() {
	app.kind = game.won(&app.b, app.s)
	app.score[app.s] += app.kind
	app.state = .Won
	if match_over() && !app.friend {
		app.tally[app.s] += 1
		gfx.store_set(fmt.tprintf("tally%d", app.s), fmt.tprintf("%d", app.tally[app.s]))
	}
	good := app.friend || app.s == 0
	for f, i in (good ? [4]f32{523, 659, 784, 1047} : [4]f32{392, 330, 262, 196}) {gfx.tone(f, 180, .Square, 0.04, f32(i) * 150)}
}

match_over :: proc() -> bool {return app.score[0] >= app.length || app.score[1] >= app.length}

// Move one man for the player whose turn it is.
shift :: proc(m: game.Move) {
	hit := game.apply(&app.b, app.s, m)
	app.last[0] = m
	app.marks = 1
	if hit {gfx.noise(90, 0.2); gfx.tone(160, 140, .Square, 0.06)} else {click()}
}

make :: proc(m: game.Move) {
	app.undo[app.nu] = {app.b, app.dice, app.nd}
	app.nu += 1
	shift(m)
	for i in 0 ..< app.nd {
		if app.dice[i] == m.die {
			for k in i ..< app.nd - 1 {app.dice[k] = app.dice[k + 1]}
			app.nd -= 1
			break
		}
	}
	app.from = -1
	look()
	if game.won(&app.b, app.s) > 0 {finish()}
}

take_back :: proc() {
	if app.state != .Move || app.nu == 0 {return}
	app.nu -= 1
	u := app.undo[app.nu]
	app.b, app.dice, app.nd = u.b, u.dice, u.nd
	app.from = -1
	app.marks = 0
	look()
	click()
}

done :: proc() {
	if app.state == .Move && len(app.list) == 0 {pass_turn()}
}

can_leave :: proc(p: int) -> bool {
	for m in app.list {if m.from == p {return true}}
	return false
}

// A tap on a place, as the player whose turn it is counts it.
touch :: proc(p: int) {
	if app.state != .Move {return}
	if app.from >= 0 {
		if p == app.from { // again on the same man: the first way it can go
			for m in app.list {if m.from == p {make(m); return}}
		}
		for m in app.list {if m.from == app.from && m.to == p {make(m); return}}
	}
	if can_leave(p) {
		app.from = p
		app.cursor = 0
		gfx.tone(660, 40, .Triangle, 0.05)
	} else {app.from = -1}
}

// What the keyboard can point at: men that can move, or where the one picked up can go.
choice :: proc(i: int) -> (p, n: int) {
	seen: bit_set[0 ..= 25]
	for q in 0 ..= 25 {
		for m in app.list {
			if app.from < 0 && m.from == q || app.from >= 0 && m.from == app.from && m.to == q {seen += {q}}
		}
	}
	p = -1
	for q in 0 ..= 25 {
		if q in seen {
			if n == i {p = q}
			n += 1
		}
	}
	return
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.clock += d
	#partial switch app.state {
	case .Opening:
		if app.clock > 2 {begin()}
	case .Stuck:
		if app.clock > 1.8 {pass_turn()}
	case .Think:
		if app.clock > 0.8 {
			app.turn = game.choose(&app.b, app.s, app.rolled[0], app.rolled[1], app.level, &app.rng, room[:])
			app.at = 0
			app.clock = 0
			app.state = app.turn.n == 0 ? .Stuck : .Watch
		}
	case .Watch:
		if app.clock > 0.55 {
			app.clock = 0
			if app.at < app.turn.n {
				shift(app.turn.moves[app.at])
				app.at += 1
				if game.won(&app.b, app.s) > 0 {finish()}
			} else {pass_turn()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if down == 2 && c != gfx.KEY_LEFT && c != gfx.KEY_RIGHT {return}
	if c == gfx.KEY_ESCAPE {app.state = .Title; return}
	if app.state == .Title {
		switch c {
		case '1' ..= '3':
			app.level = game.Level(c - '1')
		case 'P':
			app.friend = !app.friend
		case 'M':
			app.length = app.length == 5 ? 1 : app.length + 2
		case gfx.KEY_ENTER:
			new_match()
		}
		return
	}
	switch c {
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		#partial switch app.state {
		case .Roll:
			roll()
		case .Won:
			if match_over() {new_match()} else {new_game()}
		case .Move:
			if len(app.list) == 0 {done(); return}
			if !app.keys {app.keys = true; return}
			p, _ := choice(app.cursor)
			if p >= 0 {touch(p)}
		}
	case gfx.KEY_LEFT, gfx.KEY_RIGHT:
		if app.state != .Move {return}
		_, n := choice(0)
		if n == 0 {return}
		if !app.keys {app.keys = true; return}
		app.cursor = (app.cursor + (c == gfx.KEY_RIGHT ? 1 : n - 1)) % n
	case gfx.KEY_BACKSPACE, 'U':
		if app.from >= 0 {app.from = -1; app.cursor = 0} else {take_back()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	app.keys = false
	id := gfx.hit(x, y)
	switch {
	case id >= ID_PLACE && id <= ID_TRAY:
		p := id - ID_PLACE
		if p == 0 || p == 25 {touch(p)} else {touch(app.s == 0 ? p : 25 - p)}
	case id >= ID_LENGTH && id < ID_LENGTH + 6:
		app.length = id - ID_LENGTH
	case id >= ID_LEVEL && id < ID_LEVEL + 3:
		app.level = game.Level(id - ID_LEVEL)
	case id == ID_FRIEND:
		app.friend = !app.friend
	case id == ID_PLAY:
		if app.state == .Won && !match_over() {new_game()} else {new_match()}
	case id == ID_MENU:
		app.state = .Title
	case id == ID_ROLL:
		if app.state == .Roll {roll()}
	case id == ID_DONE:
		done()
	case id == ID_UNDO:
		take_back()
	}
}

// ---- drawing ----

man :: proc(cx, cy: int, s: int, lit := false) {
	r :: MR / 2
	for part in ([3][2]int{{r, r - 7}, {r - 3, r - 3}, {r - 7, r}}) {
		gfx.rect(cx - part[0], cy - part[1], part[0] * 2, part[1] * 2, lit ? 0xffffff : EDGE[s])
	}
	q :: r - 3
	for part in ([3][2]int{{q, q - 6}, {q - 3, q - 3}, {q - 6, q}}) {
		gfx.rect(cx - part[0], cy - part[1], part[0] * 2, part[1] * 2, MAN[s])
	}
}

// The left of a point's column, and whether it hangs from the top. p as player 0 counts it: 24 is
// the last of the home board, at the bottom right.
column :: proc(p: int) -> (x: int, top: bool) {
	i: int
	if p <= 12 {top = true; i = 12 - p} else {i = p - 13}
	x = BX + i * PW + (i >= 6 ? BAR_W : 0)
	return
}

stack :: proc(x: int, top: bool, s, n: int, lit: bool) {
	gap := n > 5 ? (MR + 1) * 4 / (n - 1) : MR + 1
	for i in 0 ..< n {
		y := top ? BY + 2 + MR / 2 + i * gap : BY + BH - 2 - MR / 2 - i * gap
		man(x, y, s, lit && i == n - 1)
	}
}

pip_die :: proc(x, y, n: int, face: u32, used: bool) {
	gfx.rect(x, y, 34, 34, used ? 0x302820 : face)
	ink: u32 = used ? 0x60503c : INK
	SPOTS := [7][]int{{}, {4}, {0, 8}, {0, 4, 8}, {0, 2, 6, 8}, {0, 2, 4, 6, 8}, {0, 2, 3, 5, 6, 8}}
	for k in SPOTS[n] {gfx.rect(x + 5 + (k % 3) * 9, y + 5 + (k / 3) * 9, 6, 6, ink)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.state == .Title {
		draw_title()
		return
	}
	draw_board()
	draw_panel()
}

draw_board :: proc() {
	b := &app.b
	s := app.s
	mine := app.state == .Move
	gfx.rect(BX - 4, BY - 4, PW * 12 + BAR_W + 8, BH + 8, 0x5a4028)
	gfx.rect(BX, BY, PW * 12 + BAR_W, BH, BOARD)
	gfx.rect(BX + PW * 6, BY, BAR_W, BH, 0x3a2a1a)
	at, _ := choice(app.cursor)
	mark :: proc(s, p, at: int) -> (to, cur: bool) {
		if app.state != .Move {return}
		if app.from >= 0 {for m in app.list {if m.from == app.from && m.to == p {to = true}}}
		cur = app.keys && at == p
		return
	}
	for p in 1 ..= 24 {
		x, top := column(p)
		col: u32 = p % 2 == 0 ? PT_A : PT_B
		for k in 0 ..< 10 {
			w := PW - 4 - k * 3
			y := top ? BY + k * 14 : BY + BH - 14 - k * 14
			gfx.rect(x + (PW - w) / 2, y, w, 14, col)
		}
		n0, n1 := int(b[0][p]), int(b[1][25 - p])
		own := s == 0 ? p : 25 - p
		lit := mine && app.from < 0 && can_leave(own) || mine && app.from == own
		cx := x + PW / 2
		if n0 > 0 {stack(cx, top, 0, n0, lit && s == 0)} else if n1 > 0 {stack(cx, top, 1, n1, lit && s == 1)}
		to, cur := mark(s, own, at)
		tip := top ? BY + 146 : BY + BH - 158
		if to {gfx.rect(x + 3, top ? tip : tip + 6, PW - 6, 6, GREEN)}
		if cur {gfx.frame(x, top ? BY : BY + BH - 160, PW, 160, 0xffffff)}
		if mine && app.from == own {gfx.rect(x + 3, top ? tip : tip + 6, PW - 6, 6, MAN[s])}
		// the numbers as the player to move counts down, the way the listing asks for moves
		num := fmt.tprintf("%d", app.friend && s == 1 ? p : 25 - p)
		gfx.text_c(cx, top ? BY - 18 : BY + BH + 8, num, DIM)
		gfx.zone(x, top ? BY : BY + BH / 2, PW, BH / 2, ID_PLACE + p)
		if app.marks > 0 && app.last[0].to == (app.state == .Roll || app.state == .Think ? (s == 0 ? 25 - p : p) : own) && app.state != .Move {
			gfx.rect(cx - 3, top ? BY + 160 : BY + BH - 164, 6, 4, TEXT)
		}
	}
	bx := BX + PW * 6 + BAR_W / 2
	for side in 0 ..< 2 {
		n := int(b[side][game.BAR])
		for i in 0 ..< min(n, 4) {
			y := side == 0 ? BY + BH / 2 - 24 - i * 30 : BY + BH / 2 + 24 + i * 30
			man(bx, y, side, mine && side == s && can_leave(game.BAR) && i == min(n, 4) - 1)
		}
		if n > 4 {gfx.text_c(bx, side == 0 ? BY + 4 : BY + BH - 12, fmt.tprintf("%d", n), TEXT)}
	}
	gfx.zone(BX + PW * 6, BY, BAR_W, BH, ID_BAR)
	_, cur0 := mark(s, 0, at)
	if cur0 {gfx.frame(BX + PW * 6, s == 0 ? BY : BY + BH / 2, BAR_W, BH / 2, 0xffffff)}
	// the men borne off
	for side in 0 ..< 2 {
		y := side == 0 ? BY + BH / 2 + 6 : BY
		gfx.rect(TRAY_X, y, 36, BH / 2 - 6, 0x241a12)
		n := int(b[side][game.OFF])
		for i in 0 ..< n {gfx.rect(TRAY_X + 3, side == 0 ? y + BH / 2 - 17 - i * 10 : y + 3 + i * 10, 30, 8, MAN[side])}
		if side == s {
			to, cur := mark(s, 25, at)
			if to {gfx.frame(TRAY_X, y, 36, BH / 2 - 6, GREEN); gfx.frame(TRAY_X + 1, y + 1, 34, BH / 2 - 8, GREEN)}
			if cur {gfx.frame(TRAY_X - 2, y - 2, 40, BH / 2 - 2, 0xffffff)}
			gfx.zone(TRAY_X, y, 36, BH / 2 - 6, ID_TRAY)
		}
	}
}

name :: proc(s: int) -> string {
	if app.friend {return s == 0 ? "GOLD" : "BLUE"}
	return s == 0 ? "YOU" : LEVELS[app.level]
}

draw_panel :: proc() {
	y0 := BY + BH + 24
	gfx.rect(0, y0, W, H - y0, PANEL)
	for s in 0 ..< 2 {
		x := s == 0 ? 8 : 420
		gfx.text(x, y0 + 8, name(s), MAN[s])
		gfx.text(x, y0 + 22, fmt.tprintf("PIPS %d", game.pips(&app.b, s)), DIM)
		if app.length > 1 {gfx.text(x, y0 + 36, fmt.tprintf("%d OF %d", app.score[s], app.length), TEXT)}
	}
	gfx.button(W - 56, H - 24, "MENU", ID_MENU, TEXT, BTN)
	s := app.s
	x := 108
	switch app.state {
	case .Title:
	case .Opening:
		pip_die(x, y0 + 8, app.rolled[0], MAN[0], false)
		pip_die(x + 42, y0 + 8, app.rolled[1], MAN[1], false)
		verb := !app.friend && s == 0 ? "GO" : "GOES"
		gfx.text(x + 90, y0 + 18, fmt.tprintf("%s %s FIRST", name(s), verb), TEXT)
	case .Roll:
		gfx.button(x, y0 + 10, app.friend ? (s == 0 ? "GOLD: ROLL (ENTER)" : "BLUE: ROLL (ENTER)") : "ROLL (ENTER)", ID_ROLL, INK, MAN[s], 2)
	case .Move, .Stuck, .Think, .Watch:
		draw_dice(x, y0 + 8)
		tx := x + 176
		#partial switch app.state {
		case .Think:
			gfx.text(tx - 80, y0 + 20, "... COGITATING ...", DIM)
		case .Stuck:
			gfx.text(tx - (app.rolled[0] == app.rolled[1] ? 4 : 80), y0 + 14, human() && !app.friend ? "YOU CAN'T MOVE" : fmt.tprintf("%s CAN'T MOVE", name(s)), RED)
		case .Move:
			if len(app.list) == 0 {
				gfx.button(x, y0 + 52, "DONE (ENTER)", ID_DONE, INK, GREEN, 2)
			} else {
				gfx.text(x, y0 + 54, app.from < 0 ? (app.b[s][0] > 0 ? "BRING YOUR MAN IN FROM THE BAR" : "PICK A MAN") : "NOW WHERE TO? (GREEN)", TEXT)
			}
			if app.nu > 0 {gfx.button(8, H - 24, "U: UNDO", ID_UNDO, TEXT, BTN)}
		}
	case .Won:
		how := [4]string{"", "", " WITH A GAMMON", " WITH A BACKGAMMON"}
		verb := !app.friend && s == 0 ? "WIN" : "WINS"
		over := match_over()
		line := fmt.tprintf("%s %s%s%s", name(s), verb, over && app.length > 1 ? " THE MATCH" : "", how[app.kind])
		gfx.text(x, y0 + 8, line, MAN[s])
		if over && !app.friend {gfx.text(x, y0 + 22, fmt.tprintf("SO FAR YOU HAVE WON %d AND LOST %d", app.tally[0], app.tally[1]), DIM)}
		gfx.button(x, y0 + 44, over ? "AGAIN (ENTER)" : "NEXT GAME (ENTER)", ID_PLAY, INK, GOLD, 2)
	}
}

// Dice still to play are bright.
draw_dice :: proc(x, y: int) {
	twin := app.rolled[0] == app.rolled[1]
	left := app.nd
	if app.state == .Watch {left = (twin ? 4 : 2) - app.at}
	for i in 0 ..< (twin ? 4 : 2) {
		n := app.rolled[twin ? 0 : i]
		used: bool
		if twin {used = i >= left} else if app.state == .Watch {
			for k in 0 ..< app.at {if app.turn.moves[k].die == n {used = true}}
		} else {
			used = true
			for k in 0 ..< app.nd {if app.dice[k] == n {used = false}}
		}
		pip_die(x + i * 42, y, n, MAN[app.s], used)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "BACKGAMMON", GOLD, 4)
	lines := [?]string {
		"BRING YOUR FIFTEEN MEN ROUND THE BOARD AND OFF IT BEFORE THE",
		"OTHER SIDE DOES. A MAN ALONE ON A POINT CAN BE HIT, AND MUST",
		"START AGAIN FROM THE BAR. TWO OR MORE TOGETHER ARE SAFE, AND",
		"NOBODY ELSE CAN LAND THERE. A DOUBLE IS PLAYED FOUR TIMES.",
		"",
		"TAP A MAN, THEN WHERE HE GOES. TAP HIM TWICE FOR THE FIRST",
		"DIE. OR USE THE LEFT AND RIGHT ARROWS AND ENTER.",
	}
	for l, i in lines {gfx.text(12, 66 + i * 14, l, TEXT)}
	gfx.button(12, 180, app.friend ? "P: AGAINST A FRIEND" : "P: AGAINST THE COMPUTER", ID_FRIEND, TEXT, BTN)
	if !app.friend {
		x := 12
		for l in game.Level {
			lit := app.level == l
			x += gfx.button(x, 210, fmt.tprintf("%d %s", int(l) + 1, LEVELS[l]), ID_LEVEL + int(l), lit ? INK : TEXT, lit ? GOLD : BTN) + 14
		}
		gfx.text(12, 232, ABOUT[app.level], DIM)
		if app.tally != {} {gfx.text(300, 184, fmt.tprintf("WON %d, LOST %d", app.tally[0], app.tally[1]), GREEN)}
	}
	gfx.text(12, 266, "M: MATCH TO", DIM)
	x := 116
	for n in ([3]int{1, 3, 5}) {
		lit := app.length == n
		x += gfx.button(x, 262, n == 1 ? "1 POINT" : fmt.tprintf("%d POINTS", n), ID_LENGTH + n, lit ? INK : TEXT, lit ? GOLD : BTN) + 14
	}
	if app.length > 1 {gfx.text(12, 286, "A GAMMON (THE LOSER HAS NO MAN OFF) COUNTS 2, A BACKGAMMON 3.", DIM)}
	gfx.button(W / 2 - 104, 326, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"BACKGAMMON\" BY SCOTT ADAMS", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, FEBRUARY 1980).", DIM)
}
