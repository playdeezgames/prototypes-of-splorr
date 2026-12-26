#+build js
package main

// Kriegspiel's page: the board above, the odds and the orders below. Rules and the computer's general in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
STEP_X :: 31 // from one column of hexes to the next
HALF :: 18 // half a hex's height, and from one row to the next
BX :: 2
BY :: 20
PANEL_Y :: 314

BG :: 0x10140f
LAND :: 0x3c5434
LINE :: 0x2c4028
TEXT :: 0xeef0e0
DIM :: 0x98a488
GOLD :: 0xffc840
GREEN :: 0x78d870
BTN :: 0x2c3828
INK :: 0x10140f
RED :: 0xff6050
WATER :: 0x50a0f0

ARMY := [2]u32{0x4888f0, 0xe85848}
DARK := [2]u32{0x1c3c80, 0x802018}
NAME := [2]string{"NORTHWEST", "SOUTHEAST"}
LEVELS := [3]string{"CADET", "CAPTAIN", "GENERAL"}
KINDS := [game.Kind]string{.Capital = "CAPITAL", .Engineer = "ENGINEER", .Tank = "TANK", .Infantry = "INFANTRY"}
HILLS := [4]int{0, 8, 15, 25}
HILL_NAMES := [4]string{"NONE", "FEW", "SOME", "MANY"}

Phase :: enum u8 {March, Think, Fight, Over}

App :: struct {
	playing:  bool,
	g:        game.Game,
	back:     [16]game.Game, // before each move of this turn
	n_back:   int,
	two:      bool,
	level:    int,
	hills:    int,
	river:    bool,
	map_n:    int,
	tally:    [3][2]int,
	phase:    Phase,
	pick:     int, // the piece chosen, or -1
	can:      game.Reach,
	cur:      int, // the keyboard's hex
	keys:     bool, // the keyboard has been used, so show it
	wait:     f32,
	report:   game.Report,
	told:     bool, // there is a report
	note:     string,
	slide:    int, // a piece on its way
	from:     int,
	slide_t:  f32,
	rules:    bool,
	t:        f32,
}

app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_FIGHT :: 3
ID_UNDO :: 4
ID_NEXT :: 5
ID_ONE :: 6
ID_TWO :: 7
ID_RIVER :: 8
ID_MAP_LESS :: 9
ID_MAP_MORE :: 10
ID_RULES :: 11
ID_LEVEL :: 20
ID_HILLS :: 30

main :: proc() {
	app.level, app.hills, app.river, app.map_n = 0, 2, true, 1
	buf: [64]u8
	if v, ok := gfx.store_get("how", buf[:]); ok && len(v) >= 5 {
		app.two = v[0] == '1'
		app.level = clamp(int(v[1]) - '0', 0, 2)
		app.hills = clamp(int(v[2]) - '0', 0, 3)
		app.river = v[3] == '1'
		if n, nok := strconv.parse_int(v[4:]); nok {app.map_n = clamp(n, 1, 999)}
	}
	for &l, i in app.tally {for &n, j in l {
		if v, ok := gfx.store_get(fmt.tprintf("won%d%d", i, j), buf[:]); ok {
			if k, nok := strconv.parse_int(v); nok {n = k}
		}
	}}
}

keep_how :: proc() {
	gfx.store_set("how", fmt.tprintf("%d%d%d%d%d", app.two ? 1 : 0, app.level, app.hills, app.river ? 1 : 0, app.map_n))
}

play :: proc() {
	keep_how()
	game.setup(&app.g, app.map_n, HILLS[app.hills], app.river, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	game.begin_turn(&app.g)
	app.playing, app.told, app.rules = true, false, false
	app.cur = app.g.p[2].at
	app.slide = -1
	for f, i in ([4]f32{262, 262, 262, 392}) {gfx.tone(f, 90, .Square, 0.04, f32(i) * 110)}
	begin()
}

is_computer :: proc() -> bool {return !app.two && app.g.turn == 1}

begin :: proc() {
	app.pick, app.n_back, app.note = -1, 0, ""
	app.phase = is_computer() ? .Think : .March
	app.wait = 0.6
}

choose :: proc(i: int) {
	app.pick = i
	if i >= 0 {
		app.can = game.reach(&app.g, i)
		app.cur = app.g.p[i].at
		gfx.tone(500, 25, .Triangle, 0.05)
	}
}

go :: proc(i, to: int) {
	g := &app.g
	app.slide, app.from, app.slide_t = i, g.p[i].at, 0
	hill := g.hill[to] > 0
	game.move(g, i, to)
	if hill {gfx.noise(160, 0.08)} else {
		n := g.p[i].kind == .Tank ? 3 : 2
		for k in 0 ..< n {gfx.tone(g.p[i].kind == .Tank ? 82 : 160, 40, .Square, 0.03, f32(k) * 70)}
	}
	if g.won >= 0 {finish()}
}

finish :: proc() {
	app.phase, app.wait = .Over, 0
	app.pick = -1
	w := app.g.won
	if !app.two {
		app.tally[app.level][w] += 1
		gfx.store_set(fmt.tprintf("won%d%d", app.level, w), fmt.tprintf("%d", app.tally[app.level][w]))
	}
	up := app.two || w == 0
	for f, i in ([6]f32{392, 392, 523, 659, 523, 784}) {gfx.tone(up ? f : 700 - f * 0.6, 150, .Square, 0.05, f32(i) * 150)}
}

// A hex pointed at: choose a piece, send it there, or aim it.
touch :: proc(c: int) {
	g := &app.g
	if app.phase != .March || c < 0 {return}
	app.cur, app.note = c, ""
	w := int(g.who[c])
	if app.pick >= 0 {
		p := g.p[app.pick]
		if w >= 0 && game.can_attack(g, app.pick, w) {
			aim(app.pick, w)
			return
		}
		if c != p.at && !p.moved && app.can.left[c] >= 0 {
			if app.n_back < len(app.back) {
				app.back[app.n_back] = g^
				app.n_back += 1
			}
			i := app.pick
			go(i, c)
			// a piece that has a choice of enemies stays chosen
			app.pick = g.won < 0 && targets(i) > 1 ? i : -1
			return
		}
	}
	if w >= 0 && game.side_of(w) == g.turn && w % game.SIDE != 0 {
		choose(app.pick == w ? -1 : w)
		return
	}
	app.pick = -1
}

targets :: proc(i: int) -> (n: int) {
	for d in 0 ..< 6 {
		c := game.next(app.g.p[i].at, d)
		if c >= 0 && app.g.who[c] >= 0 && game.can_attack(&app.g, i, int(app.g.who[c])) {n += 1}
	}
	return
}

aim :: proc(i, foe: int) {
	p := &app.g.p[i]
	if p.target != foe {
		p.target = foe
		gfx.tone(700, 40, .Square, 0.04)
	} else if p.must {
		app.note = "IT CAME UP AGAINST AN ENEMY THIS TURN, SO IT MUST ATTACK."
	} else {
		p.target = -1
		gfx.tone(300, 40, .Square, 0.04)
	}
}

undo :: proc() {
	if app.phase != .March || app.n_back == 0 {return}
	app.n_back -= 1
	app.g = app.back[app.n_back]
	app.pick, app.slide = -1, -1
	gfx.tone(240, 60, .Triangle, 0.06)
}

// The next of ours that has not moved.
next_piece :: proc() {
	g := &app.g
	if app.phase != .March {return}
	at := app.pick >= 0 ? app.pick % game.SIDE : 0
	for n in 1 ..= game.SIDE {
		i := g.turn * game.SIDE + (at + n) % game.SIDE
		if i % game.SIDE != 0 && g.p[i].at >= 0 && !g.p[i].moved {
			choose(i)
			return
		}
	}
}

fight :: proc() {
	if app.phase != .March {return}
	app.pick = -1
	app.phase, app.wait = .Fight, 0.1
	app.told = false
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.slide >= 0 {
		app.slide_t += d * 4
		if app.slide_t >= 1 {app.slide = -1}
	}
	if app.playing && !app.rules {run(d)}
	draw()
	free_all(context.temp_allocator)
	return true
}

run :: proc(d: f32) {
	g := &app.g
	app.wait -= d
	#partial switch app.phase {
	case .Think:
		if app.wait > 0 || app.slide >= 0 {return}
		level := game.Level(app.level)
		if i, to, ok := game.advise(g, level); ok {
			go(i, to)
			app.wait = 0.32
		} else {
			game.join_in(g, level)
			app.phase, app.wait, app.told = .Fight, 0.7, false
		}
	case .Fight:
		if app.wait > 0 {return}
		foe := game.next_fight(g)
		if foe < 0 {
			game.end_turn(g)
			begin()
			return
		}
		app.report = game.resolve(g, foe)
		app.told = true
		app.wait = 1.8
		gfx.noise(260, 0.12)
		gfx.noise(200, 0.1, 160)
		gfx.tone(70, 300, .Saw, 0.06)
		if g.won >= 0 {finish()}
	}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	if down == 0 {return}
	if app.rules {
		if down == 1 {app.rules = false}
		return
	}
	if !app.playing {
		if down != 1 && c != gfx.KEY_LEFT && c != gfx.KEY_RIGHT {return}
		switch c {
		case gfx.KEY_ENTER:
			play()
		case 'P':
			app.two = !app.two
		case 'L':
			app.level = (app.level + 1) % 3
		case 'M':
			app.hills = (app.hills + 1) % 4
		case 'R':
			app.river = !app.river
		case 'H':
			app.rules = true
		case gfx.KEY_LEFT:
			app.map_n = max(app.map_n - 1, 1)
		case gfx.KEY_RIGHT:
			app.map_n = min(app.map_n + 1, 999)
		}
		return
	}
	x, y := app.cur % game.W, app.cur / game.W
	switch c {
	case gfx.KEY_LEFT, gfx.KEY_RIGHT:
		x += c == gfx.KEY_LEFT ? -1 : 1
		// the next column's hexes sit half a hex off: down and up by turns, to go straight on
		y += x % 2 == 0 ? 1 : -1
		if x < 0 || x >= game.W {return}
		if !game.is_hex(x, y) {y += y < 0 ? 2 : -2}
	case gfx.KEY_UP:
		y -= 2
	case gfx.KEY_DOWN:
		y += 2
	case:
		if down != 1 {return}
		switch c {
		case gfx.KEY_SPACE:
			touch(app.cur)
		case gfx.KEY_ENTER:
			if app.phase == .Over {play()} else {fight()}
		case 'N', gfx.KEY_TAB:
			next_piece()
		case 'U', gfx.KEY_BACKSPACE:
			undo()
		case 'H':
			app.rules = true
		case gfx.KEY_ESCAPE:
			if app.pick >= 0 {app.pick = -1} else {app.playing = false}
		}
		app.keys = true
		return
	}
	app.keys = true
	if game.is_hex(x, y) {app.cur = game.cell(x, y)}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	if app.rules {
		app.rules = false
		return
	}
	id := gfx.hit(x, y)
	switch id {
	case ID_PLAY:
		play()
	case ID_MENU:
		app.playing = false
	case ID_FIGHT:
		fight()
	case ID_UNDO:
		undo()
	case ID_NEXT:
		next_piece()
	case ID_ONE, ID_TWO:
		app.two = id == ID_TWO
	case ID_RIVER:
		app.river = !app.river
	case ID_MAP_LESS:
		app.map_n = max(app.map_n - 1, 1)
	case ID_MAP_MORE:
		app.map_n = min(app.map_n + 1, 999)
	case ID_RULES:
		app.rules = true
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = id - ID_LEVEL
	case ID_HILLS ..< ID_HILLS + 4:
		app.hills = id - ID_HILLS
	case:
		if app.playing && y < PANEL_Y {
			app.keys = false
			best, least := -1, f32(HALF * HALF * 1.4)
			for c in 0 ..< game.CELLS {
				if !game.is_hex(c % game.W, c / game.W) {continue}
				cx, cy := middle(c)
				if d := (x - cx) * (x - cx) + (y - cy) * (y - cy); d < least {best, least = c, d}
			}
			touch(best)
		}
	}
}

// ---- drawing ----

middle :: proc(c: int) -> (x, y: f32) {return f32(BX + 21 + c % game.W * STEP_X), f32(BY + HALF + c / game.W * HALF)}

hex :: proc(c: int, col: u32, inset: int) {
	x, y := middle(c)
	for i := -HALF + inset; i < HALF - inset; i += 2 {
		k := i < 0 ? -i - 1 : i + 1
		w := (HALF * 2 - k) * 41 / (HALF * 4) - inset
		if w > 0 {gfx.rect(int(x) - w, int(y) + i, w * 2, 2, col)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.rules {draw_rules()} else if app.playing {draw_play()} else {draw_title()}
}

counter :: proc(x, y: f32, side: int, kind: game.Kind, dim, lit: bool) {
	b := ARMY[side]
	if dim {b = side == 0 ? 0x3860a0 : 0xa04840}
	if kind == .Capital {
		gfx.rectf(x - 13, y - 9, 26, 20, DARK[side])
		gfx.rectf(x - 11, y - 1, 22, 10, b)
		for i in 0 ..< 3 {gfx.rectf(x - 11 + f32(i) * 8, y - 7, 6, 8, b)}
		gfx.rectf(x - 2, y + 3, 4, 6, DARK[side])
		gfx.rectf(x + 1, y - 15, 1, 8, TEXT)
		gfx.rectf(x + 2, y - 15, 7, 5, GOLD)
		return
	}
	gfx.rectf(x - 13, y - 10, 26, 20, lit ? 0xffffff : DARK[side])
	gfx.rectf(x - 12, y - 9, 24, 18, b)
	#partial switch kind {
	case .Tank:
		gfx.rectf(x - 9, y + 1, 18, 6, INK)
		gfx.rectf(x - 7, y + 3, 14, 2, b)
		gfx.rectf(x - 5, y - 4, 9, 5, INK)
		if side == 0 {gfx.rectf(x + 4, y - 3, 7, 2, INK)} else {gfx.rectf(x - 12, y - 3, 7, 2, INK)}
	case .Infantry:
		for i in 0 ..< 3 {
			px := x - 8 + f32(i) * 6
			gfx.rectf(px + 1, y - 6, 3, 3, INK)
			gfx.rectf(px, y - 2, 5, 5, INK)
			gfx.rectf(px + 1, y + 3, 3, 4, INK)
		}
	case .Engineer:
		for i in 0 ..< 5 {gfx.rectf(x - 5 + f32(i) * 2, y - 2 + f32(i) * 2, 3, 3, INK)}
		gfx.rectf(x - 9, y - 6, 3, 7, INK)
		gfx.rectf(x - 9, y - 6, 9, 3, INK)
		gfx.rectf(x + 4, y - 6, 5, 5, INK)
	}
}

hill :: proc(c, n: int) {
	x, y := middle(c)
	for k in 0 ..< n {
		px := x + f32(k) * 9 - f32(n - 1) * 4.5
		h := 12 + (k == 1 ? 5 : 0)
		for i in 0 ..< h / 2 {
			gfx.rectf(px - f32(i) - 1, y + 9 - f32(h) + f32(i) * 2, f32(i) * 2 + 2, 2, i < 2 ? 0xf0f0f0 : k % 2 == 0 ? 0x8c8474 : 0xa09880)
		}
	}
}

dots :: proc(a, b: int, col: u32) {
	ax, ay := middle(a)
	bx, by := middle(b)
	for i in 3 ..= 9 {
		f := f32(i) / 12
		gfx.rectf(ax + (bx - ax) * f - 1.5, ay + (by - ay) * f - 1.5, 4, 4, col)
	}
	gfx.rectf(ax + (bx - ax) * 0.75 - 3.5, ay + (by - ay) * 0.75 - 3.5, 8, 8, col)
}

board :: proc() {
	g := &app.g
	for c in 0 ..< game.CELLS {
		if !game.is_hex(c % game.W, c / game.W) {continue}
		hex(c, LINE, 0)
		col: u32 = LAND
		if app.pick >= 0 && !g.p[app.pick].moved && c != g.p[app.pick].at && app.can.left[c] >= 0 {
			col = app.can.left[c] == 0 && g.hill[c] == 0 && game.contact(g, c, g.turn) ? 0x8c5030 : 0x6c9048
		}
		if app.told && app.phase == .Fight {
			for i in 0 ..< 7 {if (i == 6 || i < app.report.fight.n) && app.report.from[i] == c {col = i == 6 ? 0x904028 : 0x807030}}
		}
		hex(c, col, 1)
		if g.hill[c] > 0 {hill(c, int(g.hill[c]))}
	}
	// the river runs along the sides of hexes
	for c in 0 ..< game.CELLS {
		if g.river[c] == 0 {continue}
		x, y := middle(c)
		// the lower half of each, so that no side is drawn twice
		for d in 1 ..= 3 {
			if !game.crosses(g, c, d) {continue}
			switch d {
			case 1:
				for i in 0 ..= 9 {gfx.rectf(x + 20 - f32(i) * 1.1 - 2, y + f32(i) * 2 - 1, 5, 4, WATER)}
			case 2:
				gfx.rectf(x - 12, y + 16, 24, 4, WATER)
			case 3:
				for i in 0 ..= 9 {gfx.rectf(x - 20 + f32(i) * 1.1 - 3, y + f32(i) * 2 - 1, 5, 4, WATER)}
			}
		}
	}
	for c in 0 ..< game.CELLS {
		for d in 0 ..< 6 {
			if g.bridge[c] & (1 << uint(d)) == 0 {continue}
			x, y := middle(c)
			ox, oy := middle(game.next(c, d))
			for i in 4 ..= 8 {
				f := f32(i) / 12
				gfx.rectf(x + (ox - x) * f - 5, y + (oy - y) * f - 5, 10, 10, i % 2 == 0 ? 0xb88850 : 0x7c5830)
			}
		}
	}
	for p, i in g.p {
		if p.at < 0 {continue}
		x, y := middle(p.at)
		if i == app.slide {
			ax, ay := middle(app.from)
			x, y = ax + (x - ax) * app.slide_t, ay + (y - ay) * app.slide_t
		}
		side := game.side_of(i)
		counter(x, y, side, p.kind, side == g.turn && p.moved && app.phase == .March, i == app.pick)
	}
	for p in g.p {if p.at >= 0 && p.target >= 0 && g.p[p.target].at >= 0 {dots(p.at, g.p[p.target].at, GOLD)}}
	if app.keys && app.phase == .March {
		x, y := middle(app.cur)
		if int(app.t * 3) % 3 != 0 {
			for s in ([4][2]f32{{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) {
				gfx.rectf(x + s.x * 15 - (s.x > 0 ? 6 : 0), y + s.y * 14 - 1, 6, 2, 0xffffff)
				gfx.rectf(x + s.x * 15 - 1, y + s.y * 14 - (s.y > 0 ? 6 : 0), 2, 6, 0xffffff)
			}
		}
	}
}

RESULTS := [5]string{"ATTACKERS RETREAT", "ATTACKERS LOST", "EXCHANGE", "DEFENDER LOST", "DEFENDER RETREATS"}

// The odds of an attack in words, and the six throws.
odds_panel :: proc(f: ^game.Fight, y: int) {
	foe := app.g.p[f.foe]
	gfx.text(10, y, fmt.tprintf("%s ATTACKED AT %s", KINDS[foe.kind], game.ODDS[f.column]), GOLD)
	s := fmt.tprintf("%d AGAINST %d%s%s", f.attack, f.defense, f.river ? ", OVER RIVER" : "", f.support > 0 ? ", SUPPORTED" : "")
	gfx.text(W - 10 - gfx.text_width(s), y, s, DIM)
	n := game.chances(f.column)
	x := 10
	COL := [5]u32{0xb08050, 0xd05040, 0xa090a0, 0x68c860, 0x90b050}
	for k in ([5]int{3, 4, 2, 0, 1}) {
		if n[k] == 0 {continue}
		w := n[k] * 82
		gfx.rect(x, y + 12, w - 2, 26, COL[k])
		SHORT := [5]string{"BACK 2", "YOU LOSE", "EXCHANGE", "HE IS LOST", "HE BACKS 2"}
		if w > 100 {gfx.text_c(x + w / 2, y + 16, SHORT[k], INK)} else {gfx.text_c(x + w / 2, y + 16, k == 0 ? "BACK 2" : k == 1 ? "LOSE" : k == 2 ? "SWAP" : k == 3 ? "KILL" : "HE BACKS", INK)}
		gfx.text_c(x + w / 2, y + 27, fmt.tprintf("%d IN 6", n[k]), INK)
		x += w
	}
}

draw_play :: proc() {
	g := &app.g
	board()
	gfx.text(8, 6, fmt.tprintf("%s %d", NAME[0], game.army(g, 0)), ARMY[0])
	s := fmt.tprintf("%s %d", NAME[1], game.army(g, 1))
	gfx.text(W - 8 - gfx.text_width(s), 6, s, ARMY[1])
	gfx.text_c(W / 2, 6, fmt.tprintf("MAP %d  TURN %d", g.map_n, g.round), DIM)

	y := PANEL_Y + 18
	switch app.phase {
	case .March:
		say := app.two ? fmt.tprintf("%s TO MOVE", NAME[g.turn]) : "YOUR MOVE"
		gfx.text(10, y - 8, say, ARMY[g.turn], 2)
		march_panel(y + 14)
		fights := game.next_fight(g) >= 0
		gfx.button(W - 232, 432, fights ? "FIGHT (ENTER)" : " END (ENTER) ", ID_FIGHT, INK, GOLD, 2)
		gfx.button(10, 436, "NEXT PIECE (N)", ID_NEXT, TEXT, BTN)
		gfx.button(146, 436, "TAKE BACK (U)", ID_UNDO, app.n_back > 0 ? TEXT : 0x586450, BTN)
	case .Think:
		gfx.text(10, y - 8, fmt.tprintf("%s MOVES", NAME[1]), ARMY[1], 2)
		gfx.text(10, y + 20, "WATCH WHERE IT COMES UP AGAINST YOU.", DIM)
	case .Fight:
		if app.told {report_panel(y)} else {gfx.text(10, y - 8, "ATTACK!", GOLD, 2)}
	case .Over:
		w := g.won
		gfx.text_c(W / 2, y - 6, app.two ? fmt.tprintf("%s WINS", NAME[w]) : w == 0 ? "VICTORY" : "DEFEAT", ARMY[w], 3)
		gfx.text_c(W / 2, y + 30, g.taken ? fmt.tprintf("THE %s CAPITAL IS TAKEN ON TURN %d.", NAME[1 - w], g.round) : fmt.tprintf("THE %s ARMY IS NO MORE.", NAME[1 - w]), TEXT)
		if !app.two {gfx.text_c(W / 2, y + 46, fmt.tprintf("AGAINST THE %s: WON %d, LOST %d", LEVELS[app.level], app.tally[app.level][0], app.tally[app.level][1]), GOLD)}
		gfx.button(W / 2 - 108, y + 68, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	}
	gfx.button(10, 460, "RULES (H)", ID_RULES, TEXT, BTN)
	gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)
}

march_panel :: proc(y: int) {
	g := &app.g
	if app.note != "" {
		gfx.text(10, y, app.note, RED)
		return
	}
	// what is pointed at: an enemy being attacked, or a piece
	at := app.pick >= 0 ? app.pick : int(g.who[app.cur])
	foe := -1
	if at >= 0 {foe = game.side_of(at) == g.turn ? g.p[at].target : at}
	if foe >= 0 {
		f := game.fight_with(g, foe)
		if f.n > 0 {
			odds_panel(&f, y)
			hint := "SEND ANOTHER PIECE UP BESIDE IT FOR BETTER ODDS."
			if app.pick >= 0 && targets(app.pick) > 1 {hint = "TAP ANOTHER ENEMY NEXT TO IT TO ATTACK THAT ONE."} else if app.pick >= 0 && !g.p[app.pick].must {hint = "TAP THE ENEMY AGAIN TO CALL IT OFF."}
			gfx.text(10, y + 50, hint, DIM)
			return
		}
	}
	if app.pick >= 0 {
		p := g.p[app.pick]
		gfx.text(10, y, fmt.tprintf("%s: WORTH %d, MOVES %d.", KINDS[p.kind], game.VALUE[p.kind], game.MOVES[p.kind]), GOLD)
		gfx.text(10, y + 16, p.moved ? "IT HAS MOVED THIS TURN." : "TAP A GREEN HEX TO MOVE. A BROWN ONE IS UP AGAINST THE ENEMY:", TEXT)
		if !p.moved {gfx.text(10, y + 28, "THERE IT MUST STOP, AND ATTACK.", TEXT)}
		if targets(app.pick) > 0 {gfx.text(10, y + 44, "OR TAP THE ENEMY NEXT TO IT TO ATTACK FROM WHERE IT IS.", GOLD)}
		if p.kind == .Engineer && !p.moved {gfx.text(10, y + 60, "ENGINEERS CUT THROUGH MOUNTAINS, ONE PEAK A TURN.", DIM)}
		return
	}
	gfx.text(10, y, "TAP A PIECE, THEN WHERE IT SHOULD GO. ALL OF THEM MAY MOVE.", TEXT)
	gfx.text(10, y + 16, "THEN ALL THE ATTACKS ARE FOUGHT. INTO THEIR CAPITAL IS VICTORY.", TEXT)
	gfx.text(10, y + 40, "KEYS: N, ARROWS, SPACE.", DIM)
}

report_panel :: proc(y: int) {
	r := &app.report
	mine := game.side_of(r.fight.foe) != app.g.turn
	gfx.text(10, y - 8, RESULTS[int(r.result) + 2], int(r.result) > 0 ? GREEN : int(r.result) < 0 ? RED : GOLD, 2)
	gfx.text(10, y + 16, fmt.tprintf("%s ATTACK%s ON %s, %s.", NAME[mine ? app.g.turn : 1 - app.g.turn], r.fight.n > 1 ? fmt.tprintf(" OF %d", r.fight.n) : "", app.g.p[r.fight.foe].kind == .Infantry ? "INFANTRY" : app.g.p[r.fight.foe].kind == .Tank ? "A TANK" : "THE ENGINEER", game.ODDS[r.fight.column]), TEXT)
	n := 0
	for i in 0 ..< r.fight.n {n += r.lost[i] ? 1 : 0}
	if n > 0 {gfx.text(10, y + 32, fmt.tprintf("ATTACKERS LOST: %d OF %d.%s", n, r.fight.n, r.result == .Attackers_Retreat ? " THERE WAS NOWHERE TO GO." : ""), DIM)}
	if r.lost[6] && r.result == .Defender_Retreats {gfx.text(10, y + 32, "THERE WAS NOWHERE TO GO: HE IS LOST.", DIM)}
}

pick :: proc(x, y: int, label: string, id: int, on: bool) -> int {
	return gfx.button(x, y, label, id, on ? INK : TEXT, on ? GOLD : BTN) + 8
}

draw_title :: proc() {
	gfx.text_c(W / 2, 16, "KRIEGSPIEL", GOLD, 4)
	counter(70, 74, 0, .Capital, false, false)
	for i in 0 ..< 3 {counter(118 + f32(i) * 34, 74, 0, i == 0 ? .Engineer : i == 1 ? .Infantry : .Tank, false, false)}
	for i in 0 ..< 3 {counter(326 + f32(i) * 34, 74, 1, i == 2 ? .Engineer : i == 1 ? .Infantry : .Tank, false, false)}
	counter(442, 74, 1, .Capital, false, false)
	gfx.text_c(W / 2, 70, "AGAINST", DIM)
	lines := [?]string {
		"TWO ARMIES, EACH WITH A CAPITAL TO GUARD: SIX TANKS, EIGHT",
		"INFANTRY AND AN ENGINEER A SIDE. MARCH INTO THE OTHER CAPITAL",
		"AND THE WAR IS WON.",
		"",
		"MOVE AS MANY PIECES AS YOU LIKE, THEN FIGHT. ONE AGAINST ONE IS",
		"A POOR BET. TWO OR THREE AGAINST ONE IS HOW BATTLES ARE WON.",
	}
	for l, i in lines {gfx.text(4, 104 + i * 14, l, TEXT)}
	y := 202
	gfx.text(20, y + 4, "PLAYERS", DIM)
	x := 130
	x += pick(x, y, "ONE", ID_ONE, !app.two)
	x += pick(x, y, "TWO", ID_TWO, app.two)
	gfx.text(x + 6, y + 4, "(P)", DIM)
	y += 26
	if !app.two {
		gfx.text(20, y + 4, "COMPUTER", DIM)
		x = 130
		for l, i in LEVELS {x += pick(x, y, l, ID_LEVEL + i, app.level == i)}
		gfx.text(x + 6, y + 4, "(L)", DIM)
	}
	y += 26
	gfx.text(20, y + 4, "MOUNTAINS", DIM)
	x = 130
	for l, i in HILL_NAMES {x += pick(x, y, l, ID_HILLS + i, app.hills == i)}
	gfx.text(x + 6, y + 4, "(M)", DIM)
	y += 26
	gfx.text(20, y + 4, "RIVER", DIM)
	x = 130
	x += pick(x, y, app.river ? "YES" : "NO", ID_RIVER, app.river)
	gfx.text(x + 6, y + 4, "(R)", DIM)
	y += 26
	gfx.text(20, y + 4, "MAP", DIM)
	x = 130
	x += pick(x, y, " < ", ID_MAP_LESS, false)
	gfx.text(x, y + 4, fmt.tprintf("%3d", app.map_n), GOLD)
	x += pick(x + 32, y, " > ", ID_MAP_MORE, false) + 32
	gfx.text(x + 6, y + 4, "THE SAME NUMBER IS THE SAME MAP", DIM)
	gfx.button(W / 2 - 100, 342, "MARCH (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W / 2 - 40, 380, "RULES (H)", ID_RULES, TEXT, BTN)
	if t := app.tally[app.level]; !app.two && t != {} {
		gfx.text_c(W / 2, 408, fmt.tprintf("AGAINST THE %s: WON %d, LOST %d", LEVELS[app.level], t[0], t[1]), GOLD)
	}
	gfx.text_c(W / 2, 436, "AFTER \"KRIEGSPIEL\" BY RON POTKIN", DIM)
	gfx.text_c(W / 2, 450, "(SOFTSIDE, NOVEMBER 1980).", DIM)
}

draw_rules :: proc() {
	gfx.text_c(W / 2, 10, "THE RULES OF WAR", GOLD, 2)
	lines := [?]string {
		"TANKS ARE WORTH 2 AND MOVE 5. INFANTRY 1 AND 3. ENGINEERS 1, 5.",
		"NOBODY PASSES THROUGH ANOTHER PIECE, OR PAST AN ENEMY: A PIECE",
		"NEXT TO ONE STOPS THERE AND MUST ATTACK. ONE THAT WAS THERE",
		"ALREADY MAY ATTACK, STAY OR GO.",
		"",
		"CROSSING THE RIVER COSTS TWO MOVES, EXCEPT AT A BRIDGE. ONLY",
		"ENGINEERS ENTER MOUNTAINS, A PEAK A TURN, AND NOT ACROSS THE",
		"RIVER.",
		"",
		"ATTACKERS COUNT HALF AS MUCH AGAIN AS THEY ARE WORTH. THE",
		"DEFENDER COUNTS DOUBLE IF ALL OF THEM ARE ACROSS THE RIVER.",
		"HIS FRIENDS NEXT TO YOUR ATTACKERS HELP HIM, UNLESS THEY ARE",
		"ATTACKED THEMSELVES.",
	}
	for l, i in lines {gfx.text(4, 38 + i * 13, l, TEXT)}
	gfx.text(4, 216, "ONE THROW OF A DIE SETTLES IT:", GOLD)
	for c in 1 ..= 11 {gfx.text(46 + (c - 1) * 42, 234, game.ODDS[c], c == 6 ? GOLD : DIM)}
	table := game.TABLE
	WORD := [5]string{"A<<", "A X", "SWAP", "D X", "D>>"}
	for row, i in table {
		gfx.text(8, 252 + i * 18, fmt.tprintf("%d", i + 1), DIM)
		for v, c in row {
			gfx.rect(42 + c * 42, 248 + i * 18, 40, 16, v > 0 ? 0x2c5c30 : v < 0 ? 0x6c2c24 : 0x54503c)
			gfx.text_c(62 + c * 42, 252 + i * 18, WORD[int(v) + 2], TEXT)
		}
	}
	more := [?]string {
		"A ATTACKERS, D DEFENDER. X IS LOST. << AND >> GO BACK TWO HEXES,",
		"OUT OF REACH OF ANY ENEMY, OR ARE LOST. SWAP: THE DEFENDER IS",
		"LOST, AND ATTACKERS WORTH AS MUCH AS HE WAS.",
	}
	for l, i in more {gfx.text(0, 366 + i * 14, l, TEXT)}
	gfx.text_c(W / 2, 440, "ANY KEY OR A TAP TO GO BACK", int(app.t * 2) % 2 == 0 ? GOLD : TEXT)
}
