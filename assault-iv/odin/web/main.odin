#+build js
package main

// Assault IV's page: the map, the corps and the sums. Rules in ../game.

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

BG :: 0x141810
DIM :: 0x98a080
BTN :: 0x3c4828
OFF :: 0x202818
INK :: 0x101408
OURS :: 0x5090d8
OURS2 :: 0x2c5080
FOE :: 0xc84838
FOE2 :: 0x702820
GREEN :: 0x90e080
RED :: 0xff8868

NAMES := [5]string{"I", "II", "III", "IV", "RESERVE"}
DIVS := [game.Div]string{.Infantry = "INFANTRY", .Armor = "ARMORED", .Airborne = "AIRBORNE"}
LEVELS := [3]string{"RECRUIT", "VETERAN", "GENERAL"}
NOTES := [3]string{"THE LISTING'S WAR: THE ENEMY SPREADS ITS STRENGTH EVENLY.", "IT LEANS ON SOME CORPS, LOSES LESS, AND ROUTS THE WEAK.", "AS VETERAN, AND IT GETS FRESH TROOPS EVERY DAY."}

Page :: enum {Title, Rules, Play}

App :: struct {
	page:   Page,
	level:  int,
	g:      game.Game,
	div:    game.Div,
	from:   int, // the place a division was picked up, or -1
	typed:  bool, // a kind was typed (X, T or A) and waits for its place
	event:  game.Event,
	wait:   f32, // the event or the battle is on
	flash:  f32,
	fought: bool, // there is a battle to report
	word:   string,
	buf:    [96]u8,
	t:      f32,
	best:   [3]int,
	won:    [3]int,
	lost:   [3]int,
	record: bool,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_FIGHT :: 3
ID_RULES :: 4
ID_LEVEL :: 10
ID_PLACE :: 20
ID_DIV :: 30 // place * 3 + kind

main :: proc() {
	for i in 0 ..< 3 {app.best[i], app.won[i], app.lost[i] = stored(fmt.tprintf("best%d", i)), stored(fmt.tprintf("won%d", i)), stored(fmt.tprintf("lost%d", i))}
}

say :: proc(format: string, args: ..any) {app.word = fmt.bprintf(app.buf[:], format, ..args)}
nope :: proc() {gfx.tone(140, 90, .Square, 0.05)}
drum :: proc(n: int) {for i in 0 ..< n {gfx.noise(50, 0.1, f32(i) * 110); gfx.tone(120, 60, .Triangle, 0.1, f32(i) * 110)}}

play :: proc() {
	game.start(&app.g, game.Level(app.level), seed())
	app.page, app.from, app.typed, app.event, app.wait, app.flash, app.fought, app.record = .Play, -1, false, .None, 0, 0, false, false
	app.word = "TAP A DIVISION, THEN WHERE IT SHOULD GO."
	drum(4)
}

free_to_act :: proc() -> bool {return app.page == .Play && app.g.ending == .None && app.wait <= 0}

lift :: proc(d: game.Div, from: int) {
	app.typed = false
	if app.g.at[from][d] == 0 {say("NO %s DIVISION THERE.", DIVS[d]); nope(); app.from = -1; return}
	app.div, app.from = d, from
	gfx.tone(330, 40, .Triangle, 0.08)
	say("WHERE SHOULD THE %s DIVISION GO?", DIVS[d])
}

drop :: proc(to: int) {
	g := &app.g
	if app.from < 0 {return}
	if to == app.from {app.from = -1; app.word = ""; return}
	if game.count(g, to) >= game.FULL {say("THERE IS ROOM FOR ONLY FOUR DIVISIONS THERE."); nope(); return}
	ev := game.move(g, app.div, app.from, to)
	app.from = -1
	switch ev {
	case .None:
		gfx.tone(260, 40, .Triangle, 0.1); gfx.tone(330, 40, .Triangle, 0.1, 60)
		app.word = ""
	case .Enemy_Attacks:
		say("THE ENEMY ATTACKS ALL ALONG THE LINE!")
	case .Corps_Attacks:
		say("%s CORPS IS TOO SURE OF ITSELF, AND ATTACKS!", NAMES[g.rash])
	}
	if ev != .None {app.event, app.wait = ev, 2; for i in 0 ..< 4 {gfx.tone(i % 2 == 0 ? 520 : 390, 140, .Square, 0.05, f32(i) * 150)}}
}

fight :: proc() {
	if !free_to_act() {return}
	if !game.ready(&app.g) {say("NO CORPS MAY BE LEFT EMPTY."); nope(); return}
	app.from, app.typed = -1, false
	clash()
}

clash :: proc() {
	g := &app.g
	game.battle(g)
	app.event, app.wait, app.flash, app.fought = .None, 1.3, 1.3, true
	app.word = ""
	for i in 0 ..< 8 {gfx.noise(120, 0.16, f32(i) * 140); gfx.tone(70 + f32(i * 37 % 50), 110, .Triangle, 0.16, f32(i) * 140)}
	if g.ending == .None {return}
	l := app.level
	up := game.won(g)
	if up {
		app.won[l] += 1; keep(fmt.tprintf("won%d", l), app.won[l])
		if s := game.score(g); s > app.best[l] {app.best[l] = s; app.record = true; keep(fmt.tprintf("best%d", l), s)}
	} else {app.lost[l] += 1; keep(fmt.tprintf("lost%d", l), app.lost[l])}
	for i in 0 ..< 7 {gfx.tone(up ? 392 + f32(i) * 70 : 392 - f32(i) * 35, 130, .Triangle, 0.1, 1200 + f32(i) * 130)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.flash = max(app.flash - d, 0)
	if app.page == .Play && app.wait > 0 {
		app.wait -= d
		if app.wait <= 0 {app.wait = 0; if app.event != .None {clash()}}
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
	if c == gfx.KEY_ESCAPE {
		if app.page == .Play && (app.from >= 0 || app.typed) {app.from, app.typed, app.word = -1, false, ""} else {app.page = .Title}
		return
	}
	switch app.page {
	case .Title:
		switch {
		case c >= '1' && c <= '3':
			app.level = c - '1'
		case c == 'R':
			app.page = .Rules
		case enter:
			play()
		}
	case .Rules:
		app.page = .Title
	case .Play:
		if app.g.ending != .None {if enter && app.wait <= 0 {play()}; return}
		if !free_to_act() {return}
		k := -1
		switch c {
		case 'X', 'I':
			k = 0
		case 'T':
			k = 1
		case 'A':
			k = 2
		case '1' ..= '5':
			if app.from >= 0 {drop(c - '1')} else if app.typed {lift(app.div, c - '1')} else {say("FIRST THE KIND: X INFANTRY, T ARMORED, A AIRBORNE.")}
		case:
			if enter {fight()}
		}
		if k >= 0 {
			app.div, app.typed, app.from = game.Div(k), true, -1
			say("%s: FROM WHERE? 1 TO 4 A CORPS, 5 THE RESERVE.", DIVS[app.div])
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if app.page == .Title || app.wait <= 0 {play()}
	case ID_MENU:
		app.page = .Title
	case ID_RULES:
		app.page = app.page == .Rules ? .Title : .Rules
	case ID_FIGHT:
		fight()
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = id - ID_LEVEL
	case ID_PLACE ..< ID_PLACE + 5:
		if free_to_act() {drop(id - ID_PLACE)}
	case ID_DIV ..< ID_DIV + 15:
		if !free_to_act() {return}
		p, d := (id - ID_DIV) / 3, game.Div((id - ID_DIV) % 3)
		if app.from >= 0 && p != app.from {drop(p)} else if app.from == p && app.div == d {drop(p)} else {lift(d, p)}
	}
}

// ---- drawing ----

// The usual signs: a cross for infantry, a track for armor, wings for airborne.
unit :: proc(x, y: int, d: game.Div, col: u32 = OURS) {
	gfx.rect(x, y, 20, 14, col)
	gfx.frame(x, y, 20, 14, WHITE)
	switch d {
	case .Infantry:
		for i in 0 ..< 20 {gfx.rect(x + i, y + i * 13 / 19, 1, 1, WHITE); gfx.rect(x + i, y + 13 - i * 13 / 19, 1, 1, WHITE)}
	case .Armor:
		gfx.rect(x + 6, y + 4, 8, 1, WHITE); gfx.rect(x + 6, y + 9, 8, 1, WHITE)
		gfx.rect(x + 4, y + 5, 2, 4, WHITE); gfx.rect(x + 14, y + 5, 2, 4, WHITE)
	case .Airborne:
		gfx.rect(x + 3, y + 6, 1, 4, WHITE); gfx.rect(x + 4, y + 5, 5, 1, WHITE); gfx.rect(x + 9, y + 6, 1, 4, WHITE)
		gfx.rect(x + 10, y + 6, 1, 4, WHITE); gfx.rect(x + 11, y + 5, 5, 1, WHITE); gfx.rect(x + 16, y + 6, 1, 4, WHITE)
	}
}

units :: proc(p, x, y, per: int) {
	i := 0
	for n, d in app.g.at[p] {
		for k in 0 ..< n {
			ux, uy := x + i % per * 23, y + i / per * 22
			held := app.from == p && app.div == d && k == 0
			unit(ux, uy - (held ? 3 : 0), d, held ? 0xd09020 : OURS)
			gfx.zone(ux - 1, uy - 5, 23, 24, ID_DIV + p * 3 + int(d))
			i += 1
		}
	}
}

MX :: 8
MY :: 28
ROW :: 27
COLW :: 98
// the top of a corps' box at a line
top :: proc(line: int) -> int {return MY + (5 - line) * ROW + 27}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.page {
	case .Title:
		draw_title(); return
	case .Rules:
		draw_rules(); return
	case .Play:
	}
	g := &app.g
	gfx.text(8, 8, fmt.tprintf("DAY %d", g.turn), GOLD)
	gfx.text(80, 8, LEVELS[app.level], DIM)
	gfx.text(170, 8, fmt.tprintf("GROUND %s%d OF +13", game.ground(g) > 0 ? "+" : "", game.ground(g)), TEXT)
	gfx.text(350, 8, fmt.tprintf("SCORE %d", game.score(g)), TEXT)
	// the map: theirs above the line, ours below
	bottom := top(-5) + 46
	for c in 0 ..< 4 {
		x := MX + c * COLW
		y := top(g.line[c])
		gfx.rect(x, MY, COLW - 2, y - MY, 0x3c2820)
		gfx.rect(x, y, COLW - 2, bottom - y, 0x283820)
		for l in -5 ..= 5 {gfx.rect(x, top(l) - 1, COLW - 2, 1, l == 0 ? 0x706848 : 0x343820)}
		if app.from >= 0 || free_to_act() {gfx.zone(x, MY, COLW - 2, bottom - MY, ID_PLACE + c)}
		s, e := game.strength(g, c), game.facing(g, c)
		shake := app.flash > 0 ? int(app.t * 30 + f32(c) * 2) % 3 - 1 : 0
		gfx.rect(x + 2 + shake, y - 26, COLW - 6, 24, FOE2)
		gfx.frame(x + 2 + shake, y - 26, COLW - 6, 24, FOE)
		gfx.text_c(x + 48, y - 20, fmt.tprintf("%d", e), 0xffc0b0, 1)
		bg: u32 = app.from >= 0 && app.from != c && game.count(g, c) < 4 && int(app.t * 3) % 2 == 0 ? 0x3c6090 : OURS2
		gfx.rect(x + 2, y + 1, COLW - 6, 44, bg)
		gfx.frame(x + 2, y + 1, COLW - 6, 44, OURS)
		gfx.text(x + 6, y + 5, NAMES[c], WHITE)
		gfx.text(x + 40, y + 5, fmt.tprintf("%d", s), WHITE)
		if game.rash(g, c) {gfx.text(x + 84, y + 5, "!", GOLD)}
		units(c, x + 4, y + 16, 4)
		if app.flash > 0 {
			for k in 0 ..< 5 {
				r := (int(app.t * 14) * (k + 3) * 17 + c * 29) % 84
				gfx.rect(x + 4 + r, y - 6 + r * 7 % 12, 6, 6, k % 2 == 0 ? GOLD : 0xff8030)
			}
		} else if g.ending == .None {
			l, lost, hurt := game.outcome(g.level, s, e)
			gfx.text(x + 5, y + 34, game.count(g, c) == 0 ? "EMPTY" : l > 0 ? hurt > 0 ? fmt.tprintf("UP, FOE -%d", hurt) : "UP" : l == 0 ? "HOLD" : lost > 0 ? fmt.tprintf("%s LOSE %d", l < -1 ? "ROUT" : "BACK", min(lost, game.count(g, c))) : "BACK", l > 0 ? GREEN : l == 0 ? TEXT : RED)
		}
	}
	// the side panel
	px := MX + 4 * COLW + 4
	pw := W - 8 - px
	gfx.text(px, 32, "ENEMY", FOE)
	gfx.text(px, 46, fmt.tprintf("%d", g.enemy), WHITE, 2)
	gfx.rect(px, 66, pw, 6, FOE2); gfx.rect(px, 66, pw * g.enemy / game.ENEMY, 6, FOE)
	gfx.rect(px + pw * 28 / game.ENEMY, 64, 1, 10, GOLD)
	gfx.text(px, 78, "GONE BELOW", DIM); gfx.text(px, 90, "28", DIM)
	gfx.text(px, 112, "WE HAVE", OURS)
	gfx.text(px, 126, fmt.tprintf("%d", game.army(g)), WHITE, 2)
	gfx.text(px, 146, "DIVISIONS", DIM)
	KEYS := [game.Div]string{.Infantry = "X 8", .Armor = "T 10", .Airborne = "A 6"}
	for k, d in KEYS {unit(px, 166 + int(d) * 20, d); gfx.text(px + 26, 169 + int(d) * 20, k, TEXT)}
	ry := 236
	gfx.rect(px, ry, pw, 76, app.from >= 0 && app.from != 4 && game.count(g, 4) < 4 && int(app.t * 3) % 2 == 0 ? 0x3c6090 : OURS2)
	gfx.frame(px, ry, pw, 76, OURS)
	gfx.zone(px, ry, pw, 76, ID_PLACE + 4)
	gfx.text(px + 6, ry + 6, "RESERVE", WHITE)
	units(4, px + 24, ry + 24, 2)
	// what happened, and what to do
	y := bottom + 8
	if app.word == "" && g.ending == .None && app.wait <= 0 && !game.ready(g) {gfx.text(8, y, "EVERY CORPS NEEDS A DIVISION BEFORE YOU CAN FIGHT.", GOLD)}
	if app.word != "" {gfx.text(8, y, app.word, app.event != .None ? int(app.t * 6) % 2 == 0 ? GOLD : RED : WHITE)}
	if app.fought && app.event == .None && app.flash <= 0 {
		for f, c in g.fight {
			lost := f.losses[.Infantry] + f.losses[.Armor] + f.losses[.Airborne]
			tail := f.ground > 0 ? f.enemy_lost > 0 ? fmt.tprintf("WON A LINE, ENEMY -%d", f.enemy_lost) : "WON A LINE" : f.ground < 0 ? lost > 0 ? fmt.tprintf("FELL BACK%s, LOST %d", f.ground < -1 ? " TWO" : "", lost) : "FELL BACK" : f.enemy_lost > 0 ? fmt.tprintf("HELD, ENEMY -%d", f.enemy_lost) : lost > 0 ? fmt.tprintf("HELD, LOST %d", lost) : "HELD"
			gfx.text(8, y + 16 + c * 12, fmt.tprintf("%-4s%d TO %d: %s", NAMES[c], f.ours, f.theirs, tail), f.ground > 0 ? GREEN : f.ground < 0 ? RED : DIM)
		}
	}
	if g.ending == .None {
		big(px - 92, bottom + 24, W - 8 - px + 92, 38, "FIGHT (ENTER)", ID_FIGHT, free_to_act() && game.ready(g), INK, GOLD)
	} else if app.wait <= 0 {
		up := game.won(g)
		gfx.rect(12, 110, 384, 110, BG)
		gfx.frame(12, 110, 384, 110, up ? GOLD : RED)
		H1 := [game.Ending]string{.None = "", .Won_Ground = "THE LINE IS BROKEN!", .Won_Enemy = "THE ENEMY GIVES UP!", .Broken = "THEY ARE THROUGH", .Destroyed = "THE ARMY IS GONE", .Relieved = "YOU ARE RELIEVED"}
		H2 := [game.Ending]string{.None = "", .Won_Ground = "THE WAR IS OVER, AND THE PAPERS KNOW YOUR NAME.", .Won_Enemy = "THE WAR IS OVER. THERE IS TALK OF A STATUE.", .Broken = "A CORPS WAS PUSHED OFF THE MAP.", .Destroyed = "FEWER THAN FOUR DIVISIONS ARE LEFT.", .Relieved = "TOO MUCH GROUND IS LOST. SOMEBODY ELSE WILL TRY."}
		gfx.text_c(204, 124, H1[g.ending], up ? GOLD : RED, 2)
		gfx.text_c(204, 152, H2[g.ending], TEXT)
		gfx.text_c(204, 172, fmt.tprintf("SCORE %d%s", game.score(g), app.record ? ": YOUR BEST!" : ""), WHITE)
		big(104, 188, 200, 26, "AGAIN (ENTER)", ID_PLAY, true, INK, GOLD)
	}
	gfx.button(W - 48, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 18, "ASSAULT IV", GOLD, 5)
	ROW := [8]game.Div{.Infantry, .Infantry, .Armor, .Infantry, .Airborne, .Infantry, .Armor, .Infantry}
	for i in 0 ..< 8 {
		x := 76 + i * 46
		unit(x, 96 - (i % 3) * 6, ROW[i])
		gfx.rect(x, 72 - (i % 3) * 6, 20, 14, FOE2); gfx.frame(x, 72 - (i % 3) * 6, 20, 14, FOE)
	}
	lines := [?]string {
		"IT IS 1993, IN A WAR THAT NEVER CAME. AN ARMY IS MASSING IN THE",
		"MIDDLE OF GERMANY, AND YOU HAVE SIXTEEN DIVISIONS TO STOP IT.",
		"",
		"SHARE THEM OUT AMONG FOUR CORPS AND A RESERVE, THEN FIGHT. A",
		"CORPS STRONGER THAN WHAT IT FACES MOVES UP; A WEAKER ONE FALLS",
		"BACK. WIN THIRTEEN LINES, OR WEAR THE ENEMY DOWN.",
	}
	for l, i in lines {gfx.text(4, 130 + i * 16, l, TEXT)}
	for n, i in LEVELS {big(76 + i * 124, 244, 112, 30, fmt.tprintf("%d %s", i + 1, n), ID_LEVEL + i, true, i == app.level ? INK : TEXT, i == app.level ? GOLD : BTN)}
	gfx.text_c(W / 2, 286, NOTES[app.level], DIM)
	big(W / 2 - 110, 312, 220, 38, "PLAY (ENTER)", ID_PLAY, true, INK, GOLD)
	big(W / 2 - 80, 362, 160, 28, "HOW IT WORKS (R)", ID_RULES)
	if l := app.level; app.won[l] + app.lost[l] > 0 {
		gfx.text_c(W / 2, 410, fmt.tprintf("%s: WON %d, LOST %d, BEST SCORE %d.", LEVELS[l], app.won[l], app.lost[l], app.best[l]), GOLD)
	}
	credit("AFTER \"ASSAULT IV\" BY JERALD UPTAIN", "(SOFTSIDE, APRIL 1981).")
}

draw_rules :: proc() {
	gfx.text_c(W / 2, 12, "HOW IT WORKS", GOLD, 2)
	lines := [?]string {
		"AN INFANTRY DIVISION COUNTS 8, AN ARMORED ONE 10, AIRBORNE 6.",
		"AT MOST FOUR IN A CORPS, AND NO CORPS MAY STAND EMPTY.",
		"",
		"THE ENEMY COMMITS THE SAME SHARE OF ITS STRENGTH AS YOU DO.",
		"HOLD DIVISIONS IN RESERVE, AND IT HOLDS BACK TOO. THE RED BOXES",
		"SHOW WHAT EACH CORPS FACES, AND CHANGE AS YOU MOVE.",
		"",
		"AHEAD BY 2: UP A LINE. BY 4 OR MORE: THE ENEMY ALSO LOSES MEN.",
		"BEHIND BY 2: BACK A LINE. BY 4: YOU LOSE A DIVISION. BY 6: TWO.",
		"VETERAN AND GENERAL: BEHIND BY 12, BACK TWO LINES.",
		"",
		"EVERY MOVE IS A RISK. ABOUT ONE IN TEN BRINGS ON THE ENEMY'S",
		"ATTACK BEFORE YOU ARE READY. A CORPS MARKED ! IS SO STRONG THAT",
		"ITS COMMANDER MAY ATTACK WITHOUT ORDERS.",
		"",
		"YOU WIN WITH 13 LINES IN ALL, OR WHEN THE ENEMY IS BELOW 28.",
		"YOU LOSE WHEN A CORPS IS PUSHED OFF THE MAP, WITH FEWER THAN",
		"4 DIVISIONS, OR WITH 15 LINES LOST IN ALL.",
		"",
		"KEYS: X, T OR A FOR THE KIND, THEN FROM AND TO: 1 TO 4, OR 5",
		"FOR THE RESERVE. ENTER FIGHTS.",
	}
	for l, i in lines {gfx.text(4, 40 + i * 16, l, TEXT)}
	big(W / 2 - 80, 400, 160, 32, "BACK (ENTER)", ID_RULES, true, INK, GOLD)
}
