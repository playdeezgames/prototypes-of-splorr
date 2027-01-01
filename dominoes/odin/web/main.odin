#+build js
package main

// Dominoes' page: the table, the two hands and the boneyard. Rules in ../game.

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

BG :: 0x0c2018
DIM :: 0x80a890
BTN :: 0x1c4c38
OFF :: 0x123024
INK :: 0x101814
FELT :: 0x14382a
BONE :: 0xf4ecd8
EDGE_COL :: 0xa89870
BACK :: 0x6c4028

KINDS := [3]string{"BLOCK", "DRAW", "BERGEN"}
LEVELS := [3]string{"BEGINNER", "TRS-80", "OLD HAND"}

App :: struct {
	playing:  bool,
	kind:     int,
	level:    int,
	g:        game.Game,
	picked:   int, // a bone that fits both ends, waiting for a side; or -1
	cursor:   int,
	keys:     bool,
	digit:    int, // the first number typed, or -1
	wait:     f32,
	t:        f32,
	word:     string,
	word_buf: [80]u8,
	end_at:   [2][4]int, // where the two open bones lie on the screen
	won:      [3][3]int,
	lost:     [3][3]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_DRAW :: 3
ID_PASS :: 4
ID_NEXT :: 5
ID_END :: 6
ID_KIND :: 10
ID_LEVEL :: 20
ID_BONE :: 40

main :: proc() {
	app.kind, app.level = 1, 1
	for k in 0 ..< 3 {for l in 0 ..< 3 {
		app.won[k][l] = stored(fmt.tprintf("won%d%d", k, l))
		app.lost[k][l] = stored(fmt.tprintf("lost%d%d", k, l))
	}}
}

say :: proc(format: string, args: ..any) {app.word = fmt.bprintf(app.word_buf[:], format, ..args)}
clack :: proc(f: f32 = 900) {gfx.noise(30, 0.14); gfx.tone(f, 24, .Triangle, 0.1)}
nope :: proc() {gfx.tone(140, 90, .Square, 0.05)}

play :: proc() {
	g := &app.g
	game.start(g, game.Kind(app.kind), seed())
	app.playing = true
	opened()
	if g.kind == .Draw {
		a, b := g.lot[0], g.lot[1]
		say("YOU DREW %d-%d, IT DREW %d-%d. %s", a[0], a[1], b[0], b[1], g.turn == 0 ? "PLAY ANY BONE." : "IT STARTS.")
	}
}

opened :: proc() {
	g := &app.g
	app.picked, app.cursor, app.digit, app.wait = -1, 0, -1, 1.6
	for i in 0 ..< 6 {gfx.noise(25, 0.08, f32(i) * 60)}
	if g.kind == .Draw {say("%s", g.turn == 0 ? "YOUR TURN TO START. PLAY ANY BONE." : "ITS TURN TO START."); return}
	who := g.starter == 0 ? "YOU HAD" : "IT HAD"
	if g.kind == .Block {say("%s THE HIGHEST DOUBLE, AND IT IS SET.", who)} else {say("%s THE LOWEST DOUBLE: SET, FOR 2 POINTS.", who)}
}

yours :: proc() -> bool {return app.playing && !app.g.over && app.g.turn == 0}

lay :: proc(i, end: int) {
	g := &app.g
	s := g.turn
	t := g.hand[s][i]
	if !game.play(g, i, end) {nope(); return}
	app.picked, app.digit, app.wait = -1, -1, 1
	clack(s == 0 ? 900 : 700)
	if s == 1 {say("IT PLAYS %d-%d.", t[0], t[1])} else {app.word = ""}
	if g.heads > 0 {
		say("%s %s-HEADER: %d POINTS!", s == 0 ? "YOU MAKE A" : "IT MAKES A", g.heads == 3 ? "TRIPLE" : "DOUBLE", g.heads)
		for k in 0 ..< g.heads {gfx.tone(s == 0 ? 520 + f32(k) * 130 : 400 - f32(k) * 60, 90, .Square, 0.05, 90 + f32(k) * 90)}
		app.wait = 1.6
	}
	app.cursor = clamp(app.cursor, 0, max(g.count[0] - 1, 0))
	if g.over {ended()}
}

ended :: proc() {
	g := &app.g
	app.wait = 0.8
	up := g.won >= 0 ? g.won == 0 : g.gained[0] >= g.gained[1]
	if g.won >= 0 {
		if g.won == 0 {app.won[app.kind][app.level] += 1; keep(fmt.tprintf("won%d%d", app.kind, app.level), app.won[app.kind][app.level])} else {
			app.lost[app.kind][app.level] += 1
			keep(fmt.tprintf("lost%d%d", app.kind, app.level), app.lost[app.kind][app.level])
		}
	}
	for i in 0 ..< (g.won >= 0 ? 7 : 3) {gfx.tone(up ? 440 + f32(i) * 80 : 400 - f32(i) * 40, 110, .Triangle, 0.1, 300 + f32(i) * 110)}
	a, b := game.total(g, 0), game.total(g, 1)
	switch {
	case g.out >= 0:
		say("%s OUT, FOR %d.", g.out == 0 ? "YOU GO" : "IT GOES", g.gained[g.out])
	case g.blocked && g.kind == .Bergen:
		say("NOBODY CAN GO. NO POINTS FOR THAT.")
	case g.blocked && a == b:
		say("BLOCKED, WITH %d PIPS EACH. NO POINTS.", a)
	case g.blocked:
		say("BLOCKED. YOU HOLD %d PIPS, IT HOLDS %d: %d TO %s.", a, b, abs(a - b), a < b ? "YOU" : "IT")
	}
}

// The player picks a bone: it goes down at once unless it fits both ends.
pick :: proc(i: int) {
	g := &app.g
	if !yours() || i < 0 || i >= g.count[0] {return}
	app.cursor = i
	t := g.hand[0][i]
	l, r := game.fits(g, t, 0), game.fits(g, t, 1)
	switch {
	case !l && !r:
		nope()
		app.picked = -1
		say("%d-%d FITS NEITHER END.", t[0], t[1])
	case l && r && g.set && (g.ends[0] != g.ends[1] || g.kind == .Bergen):
		if app.picked == i {app.picked = -1; return}
		app.picked = i
		gfx.tone(500, 40, .Triangle, 0.08)
		say("%d-%d FITS BOTH ENDS. WHICH ONE?", t[0], t[1])
	case:
		lay(i, l ? 0 : 1)
	}
}

side :: proc(e: int) {if yours() && app.picked >= 0 {lay(app.picked, e)}}

take :: proc() {
	g := &app.g
	s := g.turn
	if !game.draw(g) {nope(); return}
	gfx.noise(40, 0.1)
	app.picked = -1
	app.wait = 0.6
	if s == 1 {say("IT DRAWS A BONE.")} else {say("%s", game.can_play(g, 0) ? "THAT ONE FITS." : game.can_draw(g) ? "NO GOOD. DRAW AGAIN." : "NO GOOD. YOU HAVE TO PASS.")}
}

knock :: proc() {
	g := &app.g
	s := g.turn
	if !game.pass(g) {nope(); return}
	gfx.tone(180, 60, .Triangle, 0.12); gfx.tone(180, 60, .Triangle, 0.12, 120)
	app.wait = 1.2
	say("%s", s == 0 ? "YOU PASS." : "IT HAS TO PASS.")
	if g.over {ended()}
}

again :: proc() {
	if !app.playing {play(); return}
	if !app.g.over || app.wait > 0 {return}
	if app.g.won >= 0 {play()} else {game.deal(&app.g); opened()}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.wait = max(app.wait - d, 0)
	g := &app.g
	if app.playing && !g.over && g.turn == 1 && app.wait <= 0 {
		if game.can_play(g, 1) {i, e := game.think(g, game.Level(app.level)); lay(i, e)} else if game.can_draw(g) {take()} else {knock()}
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
	enter := c == gfx.KEY_ENTER || c == gfx.KEY_SPACE
	if !app.playing {
		switch {
		case c >= '1' && c <= '3':
			app.kind = c - '1'
		case c == 'L':
			app.level = (app.level + 1) % 3
		case enter:
			play()
		}
		return
	}
	if c == gfx.KEY_ESCAPE {app.playing = false; return}
	if app.g.over {if enter {again()}; return}
	if !yours() {return}
	switch c {
	case '0' ..= '6': // the listing's way: type the two numbers of the bone
		n := c - '0'
		if app.digit < 0 {app.digit = n; return}
		a, b := min(app.digit, n), max(app.digit, n)
		app.digit = -1
		for t, i in app.g.hand[0][:app.g.count[0]] {if t == {a, b} {app.picked = -1; pick(i); return}}
		say("YOU DO NOT HAVE %d-%d.", a, b)
		nope()
	case gfx.KEY_LEFT, gfx.KEY_RIGHT:
		if app.picked >= 0 {side(c == gfx.KEY_LEFT ? 0 : 1); return}
		app.keys = true
		app.cursor = (app.cursor + (c == gfx.KEY_LEFT ? app.g.count[0] - 1 : 1)) % app.g.count[0]
	case 'L':
		side(0)
	case 'R':
		side(1)
	case 'D':
		take()
	case 'P':
		knock()
	case:
		if enter {app.keys = true; pick(app.cursor)}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	app.keys = false
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		play()
	case ID_NEXT:
		again()
	case ID_MENU:
		app.playing = false
	case ID_DRAW:
		if yours() {take()}
	case ID_PASS:
		if yours() {knock()}
	case ID_END, ID_END + 1:
		side(id - ID_END)
	case ID_KIND ..< ID_KIND + 3:
		app.kind = id - ID_KIND
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = id - ID_LEVEL
	case ID_BONE ..< ID_BONE + 28:
		pick(id - ID_BONE)
	}
}

// ---- drawing ----

// One half of a bone, h pixels square; lying bones have their sixes turned.
half :: proc(x, y, h, n: int, lying: bool) {
	p := max(h / 5, 2)
	dot :: proc(x, y, h, p, a, b: int, lying: bool) {
		u, v := a, b
		if lying {u, v = b, a}
		gfx.rect(x + h * u / 4 - p / 2, y + h * v / 4 - p / 2, p, p, INK)
	}
	if n % 2 == 1 {dot(x, y, h, p, 2, 2, lying)}
	if n >= 2 {dot(x, y, h, p, 1, 1, lying); dot(x, y, h, p, 3, 3, lying)}
	if n >= 4 {dot(x, y, h, p, 3, 1, lying); dot(x, y, h, p, 1, 3, lying)}
	if n == 6 {dot(x, y, h, p, 1, 2, lying); dot(x, y, h, p, 3, 2, lying)}
}

bone :: proc(x, y, h, a, b: int, lying: bool, face: u32 = BONE) {
	w, v := lying ? 2 * h : h, lying ? h : 2 * h
	gfx.rect(x, y, w, v, EDGE_COL)
	gfx.rect(x + 1, y + 1, w - 2, v - 2, face)
	if lying {gfx.rect(x + h, y + 2, 1, h - 4, EDGE_COL)} else {gfx.rect(x + 2, y + h, h - 4, 1, EDGE_COL)}
	half(x, y, h, a, lying)
	half(lying ? x + h : x, lying ? y : y + h, h, b, lying)
}

table :: proc() {
	g := &app.g
	gfx.rect(0, 44, W, 252, FELT)
	laid: [28]game.Laid
	n := game.layout(g, &laid)
	for b in laid[:n] {
		bone(b.x, b.y, game.Q, b.a, b.b, b.lying)
		r := [4]int{b.x, b.y, b.lying ? 2 * game.Q : game.Q, b.lying ? game.Q : 2 * game.Q}
		if b.side >= 0 {app.end_at[b.side] = r; continue}
		app.end_at = {r, r}
		if b.lying {app.end_at[0][2], app.end_at[1][2] = game.Q, game.Q; app.end_at[1][0] += game.Q}
	}
}

MAT := [2]u32{0x48c8f0, 0xf09040} // the left end, the right end

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	gfx.text(8, 8, fmt.tprintf("%s TO %d", KINDS[app.kind], game.GOAL[g.kind]), DIM)
	gfx.text(8, 26, fmt.tprintf("YOU %d", g.score[0]), GOLD)
	gfx.text(88, 26, fmt.tprintf("IT %d", g.score[1]), TEXT)
	// the computer's hand: backs, or faces when the hand is over
	n := g.count[1]
	p := n > 0 ? min(24, 250 / n) : 24
	for i in 0 ..< n {
		x := 168 + i * p
		if g.over && n <= 12 {bone(x, 4, 18, g.hand[1][i][0], g.hand[1][i][1], false)} else {
			gfx.rect(x, 4, min(p - 2, 18), 36, BACK)
			gfx.frame(x, 4, min(p - 2, 18), 36, EDGE_COL)
		}
	}
	if g.kind != .Block {gfx.text(430, 8, fmt.tprintf("YARD %d", g.left), TEXT)}
	if g.kind == .Draw && g.left <= game.FROZEN {gfx.text(430, 26, "FROZEN", 0x90d0f0)} else if n > 0 {gfx.text(430, 26, fmt.tprintf("IT: %d", n), DIM)}
	table()
	if g.set && !g.over {
		gfx.text(8, 302, fmt.tprintf("LEFT END %d%s", g.ends[0], g.double[0] ? " (DOUBLE)" : ""), MAT[0])
		s := fmt.tprintf("RIGHT END %d%s", g.ends[1], g.double[1] ? " (DOUBLE)" : "")
		gfx.text(W - 8 - gfx.text_width(s), 302, s, MAT[1])
		for s2 in 0 ..< 2 {
			r := app.end_at[s2]
			if app.picked >= 0 {
				if int(app.t * 4) % 2 == 0 {gfx.frame(r[0] - 3, r[1] - 3, r[2] + 6, r[3] + 6, MAT[s2])}
				gfx.zone(r[0] - 10, r[1] - 10, r[2] + 20, r[3] + 20, ID_END + s2)
			}
			gfx.frame(r[0] - 1, r[1] - 1, r[2] + 2, r[3] + 2, MAT[s2])
		}
	}
	gfx.text_c(W / 2, 320, app.word, WHITE)
	hand()
	if g.over {
		if g.won >= 0 {gfx.rect(30, 236, W - 60, 44, BG); gfx.frame(30, 236, W - 60, 44, GOLD); gfx.text_c(W / 2, 246, g.won == 0 ? "YOU WIN THE MATCH!" : "IT WINS THE MATCH", g.won == 0 ? GOLD : 0xff9080, 3)}
		big(W / 2 - 110, 440, 220, 32, g.won >= 0 ? "PLAY AGAIN (ENTER)" : "NEXT HAND (ENTER)", ID_NEXT, app.wait <= 0, INK, GOLD)
	} else if app.picked >= 0 {
		big(100, 440, 150, 32, "LEFT (L)", ID_END, true, INK, MAT[0])
		big(262, 440, 150, 32, "RIGHT (R)", ID_END + 1, true, INK, MAT[1])
	} else if yours() {
		if game.can_draw(g) {big(W / 2 - 110, 440, 220, 32, "DRAW A BONE (D)", ID_DRAW, true, INK, GOLD)} else if game.can_pass(g) {big(W / 2 - 110, 440, 220, 32, "PASS (P)", ID_PASS, true, INK, GOLD)} else {
			gfx.text_c(W / 2, 452, app.digit >= 0 ? fmt.tprintf("%d AND ...", app.digit) : "TAP A BONE, OR TYPE ITS NUMBERS.", DIM)
		}
	}
	gfx.button(W - 48, 458, "MENU", ID_MENU, TEXT, BTN)
}

hand :: proc() {
	g := &app.g
	n := g.count[0]
	if n == 0 {return}
	rows := n > 14 ? 2 : 1
	h := rows == 1 ? 30 : 22
	per := (n + rows - 1) / rows
	p := min(h + 8, (W - 12) / per)
	for i in 0 ..< n {
		row := i / per
		here := row == 0 ? per : n - per
		x := (W - here * p) / 2 + i % per * p + (p - h) / 2
		y := rows == 1 ? 352 : 340 + row * 48
		t := g.hand[0][i]
		ok := yours() && (game.fits(g, t, 0) || game.fits(g, t, 1))
		if i == app.picked {y -= 8}
		bone(x, y, h, t[0], t[1], false, ok || g.over ? BONE : 0xa8a898)
		if app.keys && i == app.cursor && yours() {gfx.frame(x - 2, y - 2, h + 4, 2 * h + 4, GOLD); gfx.frame(x - 3, y - 3, h + 6, 2 * h + 6, GOLD)}
		gfx.zone(x - (p - h) / 2, y - 2, p, 2 * h + 4, ID_BONE + i)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 18, "DOMINOES", GOLD, 5)
	ROW := [7][2]int{{6, 6}, {6, 3}, {3, 1}, {1, 1}, {1, 5}, {5, 4}, {4, 4}}
	x := 120
	for t in ROW {
		two := t[0] == t[1]
		if two {bone(x, 72, 22, t[0], t[1], false); x += 22} else {bone(x, 83, 22, t[0], t[1], true); x += 44}
	}
	RULES := [3][5]string {
		{"SEVEN BONES EACH, AND NO DRAWING. THE HIGHEST DOUBLE IS SET", "FIRST. IF YOU CANNOT PLAY, YOU PASS.", "GO OUT AND SCORE THE PIPS THE OTHER SIDE STILL HOLDS. IF NOBODY", "CAN PLAY, THE LOWER HAND SCORES THE DIFFERENCE.", "FIRST TO 50."},
		{"SEVEN BONES EACH. IF YOU CANNOT PLAY, DRAW FROM THE YARD UNTIL", "YOU CAN. THE LAST TWO BONES ARE FROZEN; THEN YOU PASS.", "GO OUT AND SCORE THE PIPS THE OTHER SIDE STILL HOLDS. IF NOBODY", "CAN PLAY, THE LOWER HAND SCORES THE DIFFERENCE.", "FIRST TO 100."},
		{"SIX BONES EACH. THE LOWEST DOUBLE IS SET FIRST, FOR 2 POINTS.", "MAKE BOTH ENDS OF THE CHAIN ALIKE: 2 POINTS, OR 3 WHEN ONE OF", "THE ENDS IS A DOUBLE. GOING OUT IS WORTH 1.", "IF YOU CANNOT PLAY, DRAW ONE BONE; IF IT DOES NOT FIT, PASS.", "FIRST TO 15."},
	}
	gfx.text(12, 148, "GAME", DIM)
	xx := 76
	for n, i in KINDS {
		w := gfx.text_width(n) + 48
		big(xx, 138, w, 28, fmt.tprintf("%d %s", i + 1, n), ID_KIND + i, true, i == app.kind ? INK : TEXT, i == app.kind ? GOLD : BTN)
		xx += w + 10
	}
	for l, i in RULES[app.kind] {gfx.text(4, 184 + i * 15, l, TEXT)}
	gfx.text(12, 282, "AGAINST", DIM)
	xx = 76
	for n, i in LEVELS {
		w := gfx.text_width(n) + 32
		big(xx, 272, w, 28, n, ID_LEVEL + i, true, i == app.level ? INK : TEXT, i == app.level ? GOLD : BTN)
		xx += w + 10
	}
	NOTES := [3]string{"PLAYS ANYTHING THAT FITS.", "PLAYS THE WAY THE LISTING DID: KEEPS A BONE FOR ITS NEXT TURN.", "WATCHES WHAT YOU COULD NOT PLAY. IT NEVER SEES YOUR HAND."}
	gfx.text_c(W / 2, 312, NOTES[app.level], DIM)
	big(W / 2 - 110, 334, 220, 38, "PLAY (ENTER)", ID_PLAY, true, INK, GOLD)
	gfx.text_c(W / 2, 386, "KEYS: 1 TO 3 FOR THE GAME, L FOR THE PLAYER.", DIM)
	if w, l := app.won[app.kind][app.level], app.lost[app.kind][app.level]; w + l > 0 {
		gfx.text_c(W / 2, 410, fmt.tprintf("THIS MATCH: YOU WON %d, IT WON %d.", w, l), GOLD)
	}
	credit("AFTER \"DOMINOES\" BY PETER KIRSCH", "(SOFTSIDE, APRIL 1981).")
}
