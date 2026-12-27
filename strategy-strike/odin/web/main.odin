#+build js
package main

// Strategy Strike's page: the board, the setting up and the passing of the screen. Rules in ../game.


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

choices :: proc(x0, y: int, names: []string, on, id: int) {
	x := x0
	for n, i in names {x += gfx.button(x, y, fmt.tprintf("%d %s", i + 1, n), id + i, i == on ? INK : TEXT, i == on ? GOLD : BTN) + 10}
}

credit :: proc(a, b: string) {
	gfx.text_c(W / 2, 436, a, DIM)
	gfx.text_c(W / 2, 450, b, DIM)
}

BG :: 0x101810
DIM :: 0x88a088
BTN :: 0x2c4830
OFF :: 0x182418
INK :: 0x101810
LAND :: 0x3c5430
LAND2 :: 0x40583a
WATER :: 0x2c5c88
COL := [2]u32{0x3878d0, 0xc84038}
PALE := [2]u32{0x90c0ff, 0xffa090}

S :: 40
BX :: 4
BY :: 24
N :: game.N

LEVELS := [4]string{"PRIVATE", "CAPTAIN", "MARSHAL", "A FRIEND"}
NOTES := [4]string{"STRIKES AT ANYTHING, AND FORGETS WHAT IT SAW.", "CAREFUL, BUT FORGETS AFTER A WHILE.", "CAREFUL, AND FORGETS NOTHING.", "PASS THE SCREEN: EACH SEES ONLY THEIR OWN PIECES."}
LABEL := [game.Kind]string{.None = "", .Marshal = "MAR", .General = "GEN", .Colonel = "COL", .Major = "MAJ", .Captain = "CAP", .Lieutenant = "LT", .Sergeant = "SGT", .Miner = "MIN", .Scout = "SCT", .Spy = "SPY", .Flag = "FLAG", .Bomb = "BOMB"}
NAME := [game.Kind]string{.None = "", .Marshal = "MARSHAL", .General = "GENERAL", .Colonel = "COLONEL", .Major = "MAJOR", .Captain = "CAPTAIN", .Lieutenant = "LIEUTENANT", .Sergeant = "SERGEANT", .Miner = "MINER", .Scout = "SCOUT", .Spy = "SPY", .Flag = "FLAG", .Bomb = "BOMB"}
SIGN := [game.Kind]string{.None = "", .Marshal = "1", .General = "2", .Colonel = "3", .Major = "4", .Captain = "5", .Lieutenant = "6", .Sergeant = "7", .Miner = "8", .Scout = "9", .Spy = "S", .Flag = "F", .Bomb = "B"}

Page :: enum {Title, Rules, Setup, Cover, Play}

App :: struct {
	page:    Page,
	level:   int, // 3 a friend
	g:       game.Game,
	view:    int, // whose side of the table
	after:   Page, // where the cover leads
	ready:   int, // armies set up
	picked:  int,
	cursor:  int,
	keys:    bool,
	from:    int, // the last move
	to:      int,
	fight:   f32,
	wait:    f32,
	no_note: bool,
	sure:    bool, // giving up is asked twice
	t:       f32,
	won:     [3]int,
	lost:    [3]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_READY :: 3
ID_NEW :: 4
ID_NOTES :: 5
ID_GIVE :: 6
ID_FIGHT :: 7
ID_RULES :: 8
ID_LEVEL :: 10

main :: proc() {
	for i in 0 ..< 3 {app.won[i], app.lost[i] = stored(fmt.tprintf("won%d", i)), stored(fmt.tprintf("lost%d", i))}
}

friend :: proc() -> bool {return app.level == 3}
cell :: proc(c: int) -> int {return app.view == 1 ? 99 - c : c} // board to screen and back

play :: proc() {
	game.start(&app.g, seed())
	app.view, app.ready, app.picked, app.from, app.to, app.fight, app.sure = 0, 0, -1, -1, -1, 0, false
	app.cursor = 74
	app.page = .Setup
	drum(3)
}

drum :: proc(n: int) {for i in 0 ..< n {gfx.noise(50, 0.1, f32(i) * 110); gfx.tone(130, 60, .Triangle, 0.1, f32(i) * 110)}}

ready :: proc() {
	app.picked = -1
	if friend() && app.view == 0 {
		app.view = 1
		cover(.Setup)
		return
	}
	drum(5)
	app.view, app.wait = 0, 0.6
	if friend() {cover(.Play)} else {app.page = .Play}
}

cover :: proc(next: Page) {app.page, app.after = .Cover, next}

yours :: proc() -> bool {return app.page == .Play && !app.g.over && app.fight <= 0 && (friend() ? app.g.turn == app.view : app.g.turn == 0)}

go :: proc(from, to: int) {
	g := &app.g
	if !game.move(g, from, to) {gfx.tone(140, 90, .Square, 0.05); return}
	app.from, app.to, app.picked, app.wait, app.sure = from, to, -1, 0.7, false
	if g.fight.by != .None {
		app.fight = 3.2
		gfx.noise(160, 0.16)
		up := g.fight.result > 0
		for i in 0 ..< 3 {gfx.tone(up ? 330 + f32(i) * 110 : 330 - f32(i) * 70, 110, .Square, 0.06, 250 + f32(i) * 110)}
	} else {
		gfx.tone(g.fight.side == 0 ? 260 : 200, 50, .Triangle, 0.09)
		passed()
	}
	if g.over {ended()}
}

passed :: proc() {
	if friend() && !app.g.over {app.view = app.g.turn; cover(.Play)}
}

ended :: proc() {
	g := &app.g
	if app.fight <= 0 {app.wait = 0.8}
	if !friend() && g.winner >= 0 {
		l := app.level
		if g.winner == 0 {app.won[l] += 1; keep(fmt.tprintf("won%d", l), app.won[l])} else {app.lost[l] += 1; keep(fmt.tprintf("lost%d", l), app.lost[l])}
	}
	up := friend() || g.winner == 0
	for i in 0 ..< 7 {gfx.tone(up ? 392 + f32(i) * 70 : 392 - f32(i) * 35, 130, .Triangle, 0.09, 700 + f32(i) * 130)}
}

touch :: proc(c: int) {
	g := &app.g
	#partial switch app.page {
	case .Setup:
		if g.at[c].kind == .None || int(g.at[c].side) != app.view {app.picked = -1; return}
		if app.picked < 0 || app.picked == c {app.picked = app.picked == c ? -1 : c} else {game.swap(g, app.picked, c); app.picked = -1}
		gfx.tone(330, 40, .Triangle, 0.07)
	case .Play:
		if !yours() {return}
		p := g.at[c]
		if p.kind != .None && int(p.side) == g.turn {
			if app.picked == c {app.picked = -1; return}
			if !can_move(c) {gfx.tone(140, 90, .Square, 0.05); app.picked = -1; return}
			app.picked = c
			gfx.tone(330, 40, .Triangle, 0.07)
		} else if app.picked >= 0 {
			if game.legal(g, g.turn, app.picked, c) {go(app.picked, c)} else {app.picked = -1; gfx.tone(140, 60, .Square, 0.04)}
		}
	}
}

can_move :: proc(c: int) -> bool {
	for d in 0 ..< 4 {if t, ok := game.next(c, d); ok && game.legal(&app.g, app.g.turn, c, t) {return true}}
	return false
}

give_up :: proc() {
	if !yours() {return}
	if !app.sure {app.sure = true; return}
	game.finish(&app.g, 1 - app.g.turn, .Gave_Up)
	ended()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.fight > 0 {
		app.fight -= d
		if app.fight <= 0 {app.fight = 0; app.wait = 0.5; passed()}
	} else {app.wait = max(app.wait - d, 0)}
	if app.page == .Play && !friend() && !app.g.over && app.g.turn == 1 && app.fight <= 0 && app.wait <= 0 {
		go(game.think(&app.g, game.Level(app.level)))
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down != 1 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.page = .Title; return}
	enter := c == gfx.KEY_ENTER || c == gfx.KEY_SPACE
	switch app.page {
	case .Title:
		switch {
		case c >= '1' && c <= '4':
			app.level = c - '1'
		case c == 'R':
			app.page = .Rules
		case enter:
			play()
		}
	case .Rules:
		if enter || c == 'R' {app.page = .Title}
	case .Cover:
		if enter {app.page = app.after}
	case .Setup, .Play:
		if app.fight > 0 {if enter {app.fight = 0.001}; return}
		if app.g.over {if enter && app.wait <= 0 {play()}; return}
		dir := -1
		switch c {
		case gfx.KEY_UP:
			dir = 0
		case gfx.KEY_RIGHT:
			dir = 1
		case gfx.KEY_DOWN:
			dir = 2
		case gfx.KEY_LEFT:
			dir = 3
		case 'N':
			if app.page == .Setup {again()} else {app.no_note = !app.no_note}
		case 'R':
			if app.page == .Setup {ready()}
		case 'G':
			if app.page == .Play {give_up()}
		case:
			if enter {app.keys = true; touch(cell(app.cursor))}
		}
		if dir >= 0 {
			app.keys = true
			if dir == 1 && app.cursor % N == N - 1 || dir == 3 && app.cursor % N == 0 {return}
			t := app.cursor + game.STEP[dir]
			if t < 0 || t >= N * N {return}
			// with a piece in hand an arrow moves it
			if app.page == .Play && app.picked >= 0 && app.picked == cell(app.cursor) {
				if game.legal(&app.g, app.g.turn, app.picked, cell(t)) {go(app.picked, cell(t)); app.cursor = t}
			} else {app.cursor = t}
		}
	}
}

again :: proc() {
	game.arrange(&app.g, app.view)
	app.picked = -1
	drum(2)
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if app.page != .Play || app.wait <= 0 {play()}
	case ID_MENU:
		app.page = .Title
	case ID_READY:
		if app.page == .Cover {app.page = app.after} else {ready()}
	case ID_NEW:
		again()
	case ID_NOTES:
		app.no_note = !app.no_note
	case ID_GIVE:
		give_up()
	case ID_FIGHT:
		app.fight = 0.001
	case ID_RULES:
		app.page = app.page == .Rules ? .Title : .Rules
	case ID_LEVEL ..< ID_LEVEL + 4:
		app.level = id - ID_LEVEL
	case:
		if app.page != .Setup && app.page != .Play {return}
		if x < BX || y < BY || x >= BX + N * S || y >= BY + N * S {return}
		app.keys = false
		app.cursor = int(y - BY) / S * N + int(x - BX) / S
		touch(cell(app.cursor))
	}
}

// ---- drawing ----

emblem :: proc(x, y: int, k: game.Kind, col: u32, z := 1) {
	#partial switch k {
	case .Flag:
		gfx.rect(x - 7 * z, y, 2 * z, 18 * z, col)
		gfx.rect(x - 5 * z, y, 13 * z, 9 * z, col)
	case .Bomb:
		gfx.rect(x - 5 * z, y + 5 * z, 11 * z, 12 * z, col)
		gfx.rect(x - 7 * z, y + 7 * z, 15 * z, 8 * z, col)
		gfx.rect(x + 1 * z, y + 1 * z, 2 * z, 4 * z, col)
		gfx.rect(x + 3 * z, y - 1 * z, 3 * z, 3 * z, GOLD)
	case:
		gfx.text_c(x + z, y + z, SIGN[k], col, 2 * z)
	}
}

piece :: proc(x, y, side: int, k: game.Kind, open, noted, moved: bool) {
	gfx.rect(x + 2, y + 2, S - 4, S - 4, COL[side])
	gfx.rect(x + 2, y + 2, S - 4, 3, PALE[side])
	if open {
		emblem(x + S / 2, y + 7, k, WHITE)
		gfx.text_c(x + S / 2, y + 27, LABEL[k], PALE[side])
	} else {
		for i in 0 ..< 3 {gfx.rect(x + 10 + i * 8, y + 14, 4, 14, side == 0 ? 0x2c60a8 : 0xa03028)}
		if noted {gfx.text_c(x + S / 2, y + 16, LABEL[k], GOLD)}
	}
	if moved && !open {gfx.rect(x + S - 9, y + S - 9, 4, 4, PALE[side])}
}

board :: proc() {
	g := &app.g
	for i in 0 ..< N * N {
		c := cell(i)
		x, y := BX + i % N * S, BY + i / N * S
		if game.lake(c) {
			gfx.rect(x, y, S, S, WATER)
			gfx.rect(x + 6 + (int(app.t * 2) + i) % 3 * 4, y + 12, 12, 2, 0x5888b0)
			gfx.rect(x + 16 - (int(app.t * 2) + i) % 3 * 3, y + 28, 12, 2, 0x5888b0)
			continue
		}
		gfx.rect(x, y, S, S, (i / N + i % N) % 2 == 0 ? LAND : LAND2)
		if app.page == .Play && (c == app.from || c == app.to) {gfx.frame(x, y, S, S, GOLD); gfx.frame(x + 1, y + 1, S - 2, S - 2, GOLD)}
		p := g.at[c]
		if p.kind == .None {continue}
		mine := int(p.side) == app.view
		if app.page == .Setup && !mine {continue}
		both := friend() && app.fight > 0 // two are looking: show neither army
		piece(x, y, int(p.side), p.kind, !both && (mine || g.over), p.seen && !app.no_note && !both, p.moved)
		if mine && p.seen && !g.over && !both && app.page == .Play {gfx.rect(x + 5, y + 7, 4, 4, GOLD)} // the enemy knows it
	}
	if app.picked >= 0 {
		i := cell(app.picked)
		x, y := BX + i % N * S, BY + i / N * S
		for k in 0 ..< 3 {gfx.frame(x + k, y + k, S - 2 * k, S - 2 * k, WHITE)}
		if app.page == .Play {
			for d in 0 ..< 4 {
				if t, ok := game.next(app.picked, d); ok && game.legal(g, g.turn, app.picked, t) {
					j := cell(t)
					xx, yy := BX + j % N * S, BY + j / N * S
					foe := g.at[t].kind != .None
					for k in 0 ..< 3 {gfx.frame(xx + k, yy + k, S - 2 * k, S - 2 * k, foe ? 0xff6050 : 0xa0e080)}
				}
			}
		}
	}
	if app.keys {
		x, y := BX + app.cursor % N * S, BY + app.cursor / N * S
		if int(app.t * 4) % 2 == 0 {gfx.frame(x + 3, y + 3, S - 6, S - 6, GOLD); gfx.frame(x + 4, y + 4, S - 8, S - 8, GOLD)}
	}
}

panel :: proc() {
	g := &app.g
	army := game.ARMY
	x := BX + N * S + 6
	gfx.text(x, BY + 2, "LEFT", DIM)
	gfx.rect(x + 50, BY, 20, 12, COL[app.view])
	gfx.rect(x + 76, BY, 20, 12, COL[1 - app.view])
	y := BY + 20
	for k in game.Kind.Marshal ..= game.Kind.Bomb {
		gfx.text(x, y, SIGN[k], GOLD)
		gfx.text(x + 14, y, LABEL[k], TEXT)
		for s in 0 ..< 2 {
			n := army[k] - g.lost[s == 0 ? app.view : 1 - app.view][k]
			gfx.text_c(x + 61 + s * 26, y, fmt.tprintf("%d", n), n == 0 ? DIM : WHITE)
		}
		y += 15
	}
	if app.page == .Play && !g.over {
		big(x, 236, 98, 34, app.no_note ? "N: NOTES" : "N: NO NOTES", ID_NOTES)
		big(x, 276, 98, 34, app.sure ? "SURE?" : "G: GIVE UP", ID_GIVE, yours())
		gfx.text(x, 322, "GOLD NAMES", app.no_note ? DIM : GOLD)
		gfx.text(x, 334, "ARE PIECES", DIM)
		gfx.text(x, 346, "YOU MET.", DIM)
		gfx.text(x, 364, "A DOT IN THE", DIM)
		gfx.text(x, 376, "CORNER: IT", DIM)
		gfx.text(x, 388, "HAS MOVED.", DIM)
	}
}

who :: proc(side: int) -> string {return friend() ? side == 0 ? "PLAYER 1" : "PLAYER 2" : side == 0 ? "YOU" : LEVELS[app.level]}

fight_box :: proc() {
	f := app.g.fight
	x, y, w, h := 34, 130, 340, 186
	gfx.rect(x - 4, y - 4, w + 8, h + 8, INK)
	gfx.frame(x - 2, y - 2, w + 4, h + 4, GOLD)
	gfx.text_c(x + w / 2, y + 10, friend() ? fmt.tprintf("PLAYER %d STRIKES. BOTH MAY LOOK.", f.side + 1) : f.side == 0 ? "YOU STRIKE!" : "THE ENEMY STRIKES!", GOLD)
	for k, i in ([2]game.Kind{f.by, f.on}) {
		side := i == 0 ? f.side : 1 - f.side
		cx := x + 90 + i * 160
		gone := app.fight < 2.4 && (i == 0 ? f.result <= 0 : f.result >= 0)
		gfx.rect(cx - 44, y + 32, 88, 88, gone ? 0x302c28 : COL[side])
		emblem(cx, y + 42, k, gone ? 0x706860 : WHITE, 2)
		gfx.text_c(cx, y + 98, NAME[k], gone ? 0x706860 : PALE[side])
		if gone {for j in 0 ..< 80 {gfx.rect(cx - 40 + j, y + 36 + j, 4, 4, 0xff6050); gfx.rect(cx + 36 - j, y + 36 + j, 4, 4, 0xff6050)}}
	}
	gfx.text_c(x + w / 2, y + 72, "ON", TEXT)
	word := f.on == .Flag ? "THE FLAG IS TAKEN!" : f.result > 0 ? fmt.tprintf("THE %s TAKES THE SQUARE.", NAME[f.by]) : f.result == 0 ? "BOTH ARE GONE." : fmt.tprintf("THE %s HOLDS.", NAME[f.on])
	if app.fight < 2.4 {gfx.text_c(x + w / 2, y + 134, word, WHITE)}
	big(x + w / 2 - 80, y + 150, 160, 28, "GO ON (ENTER)", ID_FIGHT)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	switch app.page {
	case .Title:
		draw_title()
		return
	case .Rules:
		draw_rules()
		return
	case .Cover:
		gfx.text_c(W / 2, 150, fmt.tprintf("PLAYER %d", app.view + 1), PALE[app.view], 4)
		gfx.text_c(W / 2, 206, app.after == .Setup ? "TAKE THE SCREEN AND SET UP YOUR ARMY." : "TAKE THE SCREEN. IT IS YOUR TURN.", TEXT)
		gfx.text_c(W / 2, 224, fmt.tprintf("PLAYER %d, LOOK AWAY.", 2 - app.view), DIM)
		big(W / 2 - 120, 260, 240, 60, "READY (ENTER)", ID_READY, true, INK, GOLD)
		gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
		return
	case .Setup, .Play:
	}
	gfx.text(BX, 8, "STRATEGY STRIKE", GOLD)
	board()
	panel()
	if app.page == .Setup {
		gfx.text(BX, 430, friend() ? fmt.tprintf("PLAYER %d: TAP TWO PIECES TO CHANGE THEM ROUND.", app.view + 1) : "TAP TWO OF YOUR PIECES TO CHANGE THEM ROUND.", TEXT)
		big(BX, 442, 200, 34, "R: READY FOR BATTLE", ID_READY, true, INK, GOLD)
		big(BX + 208, 442, 200, 34, "N: ANOTHER ARMY", ID_NEW)
	} else if g.over && app.fight <= 0 {
		word: string
		if friend() || g.winner < 0 {word = g.winner < 0 ? "NOBODY WINS" : fmt.tprintf("PLAYER %d WINS", g.winner + 1)} else {word = g.winner == 0 ? "YOU WIN!" : "YOU ARE BEATEN"}
		gfx.text(BX, 432, word, g.winner < 0 ? TEXT : PALE[g.winner], 2)
		why := ""
		#partial switch g.why {
		case .Flag:
			why = "THE FLAG IS TAKEN."
		case .Stuck:
			why = g.winner == 0 && !friend() ? "THE ENEMY HAS NOTHING LEFT TO MOVE." : g.winner == 1 && !friend() ? "YOU HAVE NOTHING LEFT TO MOVE." : "THE OTHER ARMY CANNOT MOVE."
		case .Quiet:
			why = "TOO LONG WITHOUT A FIGHT."
		case .Gave_Up:
			why = "THE BATTLE WAS GIVEN UP."
		}
		gfx.text(BX, 456, why, TEXT)
		big(BX + 290, 430, 156, 44, "AGAIN (ENTER)", ID_PLAY, true, INK, GOLD)
	} else {
		word := app.fight > 0 ? "" : g.turn == app.view ? app.picked >= 0 ? "NOW TAP A SQUARE NEXT TO IT, OR USE AN ARROW." : "YOUR TURN. TAP A PIECE TO MOVE." : "THE ENEMY IS THINKING."
		if app.sure {word = "TAP \"SURE?\" TO GIVE UP, OR JUST PLAY ON."}
		gfx.text(BX, 434, word, PALE[g.turn])
		gfx.text(BX, 450, "FEWER IS STRONGER: 1 BEATS 2. MINERS (8) CLEAR BOMBS.", DIM)
		gfx.text(BX, 464, "THE SPY TAKES THE MARSHAL, IF IT STRIKES FIRST.", DIM)
		if app.fight > 0 {fight_box()}
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "STRATEGY STRIKE", GOLD, 4)
	show := [6]game.Kind{.Marshal, .Miner, .Flag, .Bomb, .Spy, .Scout}
	for k, i in show {
		x := W / 2 - 3 * 50 + i * 50
		gfx.rect(x, 62, 48, 48, LAND)
		piece(x + 4, 66, i < 3 ? 0 : 1, k, i < 3 || int(app.t) % 4 == i - 3, false, false)
	}
	lines := [?]string {
		"FORTY PIECES A SIDE, AND YOU CANNOT SEE WHAT THE ENEMY'S ARE.",
		"SOMEWHERE AT THE BACK IS A FLAG. FIND IT AND TAKE IT.",
		"",
		"MOVE ONE PIECE ONE SQUARE A TURN, OR STRIKE AT THE SQUARE NEXT",
		"TO IT. THE WEAKER PIECE IS LOST, AND BOTH SIDES SEE THE TWO",
		"THAT FOUGHT.",
	}
	for l, i in lines {gfx.text(8, 130 + i * 14, l, TEXT)}
	gfx.text(8, 232, "THE ENEMY", DIM)
	choices(92, 228, LEVELS[:], app.level, ID_LEVEL)
	gfx.text(92, 250, NOTES[app.level], DIM)
	gfx.button(W / 2 - 100, 280, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W / 2 - 72, 320, "R: ALL THE RULES", ID_RULES, TEXT, BTN)
	if app.level < 3 && app.won[app.level] + app.lost[app.level] > 0 {gfx.text_c(W / 2, 356, fmt.tprintf("AGAINST THIS ENEMY: WON %d, LOST %d.", app.won[app.level], app.lost[app.level]), GOLD)}
	credit("AFTER \"STRATEGY STRIKE\" BY DAVID STEENSON", "(SOFTSIDE, MARCH 1981).")
}

draw_rules :: proc() {
	army := game.ARMY
	gfx.text_c(W / 2, 14, "THE RULES", GOLD, 2)
	for k, i in ([12]game.Kind{.Marshal, .General, .Colonel, .Major, .Captain, .Lieutenant, .Sergeant, .Miner, .Scout, .Spy, .Bomb, .Flag}) {
		x, y := 12 + i / 6 * 250, 44 + i % 6 * 28
		gfx.rect(x, y, 26, 24, COL[0])
		emblem(x + 12, y + 3, k, WHITE)
		gfx.text(x + 36, y + 8, fmt.tprintf("%d %s%s", army[k], NAME[k], army[k] > 1 ? "S" : ""), TEXT)
	}
	lines := [?]string {
		"ONE SQUARE A TURN, NEVER DIAGONALLY, AND NOT INTO THE LAKES.",
		"BOMBS AND THE FLAG NEVER MOVE.",
		"",
		"STRIKE A PIECE NEXT TO YOURS AND BOTH ARE SHOWN. THE LOWER",
		"NUMBER STAYS, AND A STRIKER THAT WINS TAKES THE SQUARE. TWO OF",
		"A KIND ARE BOTH LOST.",
		"",
		"THE SPY TAKES THE MARSHAL IF THE SPY STRIKES FIRST, AND LOSES",
		"TO EVERYTHING ELSE. A BOMB DESTROYS WHATEVER STRIKES IT, BUT A",
		"MINER CLEARS IT AWAY.",
		"",
		"TAKE THE FLAG TO WIN. AN ARMY THAT CANNOT MOVE HAS LOST.",
		"240 TURNS WITHOUT A FIGHT IS A DRAW.",
	}
	for l, i in lines {gfx.text(8, 226 + i * 14, l, TEXT)}
	gfx.button(W / 2 - 100, 424, "BACK (ENTER)", ID_RULES, INK, GOLD, 2)
}
