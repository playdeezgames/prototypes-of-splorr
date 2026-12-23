#+build js
package main

// Stud Poker's page: five rows of cards, as the listing laid them out. Rules and players in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import art "proto:cardart"
import "proto:cards"
import "proto:gfx"

W :: 512
H :: 480
ROW :: 61
Y0 :: 26

BG :: 0x07130c
FELT :: 0x0e2c1a
FELT_LIT :: 0x1a4a2c
TEXT :: 0xeaf4e4
DIM :: 0x86a890
GOLD :: 0xf4c542
RED :: 0xf0705a
GREEN :: 0x84e08a
BTN :: 0x163a24
INK :: 0x07130c

NAMES := [game.SEATS]string{"TRS", "KID", "DOC", "BALK", "LAST"} // the listing's
PEOPLE := [4]string{"PLAYER 1", "PLAYER 2", "PLAYER 3", "PLAYER 4"}
PLACES := [6]string{"", "FIRST", "SECOND", "THIRD", "FOURTH", "FIFTH"}

App :: struct {
	playing: bool,
	g:       game.Game,
	people:  int,
	did:     [game.SEATS]string, // what each last did; constants
	did_n:   [game.SEATS]int, // and how much
	round:   int, // cards dealt when that was
	look:    bool, // somebody is looking at their down card
	wait:    f32,
	best:    int,
	record:  bool,
	saved:   bool,
	t:       f32,
}

app: App

ID_PEOPLE :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_SEE :: 12
ID_DROP :: 13
ID_LOOK :: 14
ID_NEXT :: 15
ID_RAISE :: 20

main :: proc() {
	app.people = 1
	buf: [16]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = n}
	}
}

play :: proc() {
	game.start(&app.g, app.people, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record, app.saved = true, false, false
	new_deal()
}

new_deal :: proc() {
	app.did, app.did_n = {}, {}
	app.round = 2
	app.look = false
	app.wait = 0.9
	for i in 0 ..< 10 {gfx.noise(18, 0.05, f32(i) * 45)}
}

name :: proc(p: int) -> string {
	if !app.g.seats[p].human {return NAMES[p]}
	return app.people == 1 ? "YOU" : PEOPLE[p]
}

yours :: proc() -> bool {return app.playing && app.g.phase == .Betting && app.g.seats[app.g.turn].human}

do_it :: proc(a: game.Act, n := 0) {
	g := &app.g
	p := g.turn
	owe := game.owes(g, p)
	dealt := g.dealt
	if !game.act(g, a, n) {
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	app.look = false
	app.wait = 0.75
	switch a {
	case .See:
		app.did[p], app.did_n[p] = owe > 0 ? "SEES" : "CHECKS", owe
		if owe > 0 {gfx.tone(700, 40, .Triangle, 0.07)} else {gfx.noise(25, 0.05)}
	case .Raise:
		app.did[p], app.did_n[p] = "RAISES", n
		gfx.tone(700, 40, .Triangle, 0.07)
		gfx.tone(940, 60, .Triangle, 0.07, 50)
	case .Drop:
		app.did[p], app.did_n[p] = "DROPS", 0
		gfx.tone(180, 120, .Triangle, 0.08)
	}
	if g.phase == .Betting && g.dealt != dealt {
		app.round = g.dealt
		app.wait = 1.1
		for i in 0 ..< game.in_hand(g) {gfx.noise(18, 0.05, 150 + f32(i) * 60)}
	}
	if g.phase == .Shown {
		won := false
		for s, i in g.seats {if s.human && g.won[i] > 0 {won = true}}
		if won {for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 110, .Square, 0.04, 200 + f32(i) * 110)}} else {gfx.tone(262, 220, .Triangle, 0.07, 200)}
	}
}

go_on :: proc() {
	g := &app.g
	if g.phase == .Over {
		play()
		return
	}
	if g.phase != .Shown {return}
	game.next_deal(g)
	if g.phase == .Over {
		if app.people == 1 && !app.saved {
			app.saved = true
			if m := g.seats[0].money; m > max(app.best, game.STAKE) {
				app.best, app.record = m, true
				gfx.store_set("best", fmt.tprintf("%d", m))
			}
		}
		for f, i in ([4]f32{392, 523, 659, 784}) {gfx.tone(f, 140, .Square, 0.04, f32(i) * 130)}
	} else {new_deal()}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.playing && g.phase == .Betting && !yours() {
		app.wait -= d
		if app.wait <= 0 {
			a, n := game.think(g)
			do_it(a, n)
			left := false // hurry when no person is still in
			for s in g.seats {if s.human && !s.folded {left = true}}
			if !left && app.people > 0 {app.wait *= 0.35}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if down != 1 {return}
	if !app.playing {
		if c >= '0' && c <= '4' {app.people = c - '0'}
		if c == gfx.KEY_ENTER {play()}
		return
	}
	switch {
	case c == gfx.KEY_ESCAPE:
		app.playing = false
	case yours():
		switch c {
		case 'C', 'X', gfx.KEY_ENTER:
			do_it(.See)
		case 'D':
			do_it(.Drop)
		case 'Y':
			if app.people > 1 {app.look = !app.look}
		case '1' ..= '9':
			do_it(.Raise, c - '0')
		}
	case c == gfx.KEY_ENTER:
		go_on()
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_PEOPLE && id < ID_PEOPLE + 5:
		app.people = id - ID_PEOPLE
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.playing = false
	case id == ID_NEXT:
		go_on()
	case !yours():
	case id == ID_SEE:
		do_it(.See)
	case id == ID_DROP:
		do_it(.Drop)
	case id == ID_LOOK:
		app.look = !app.look
	case id > ID_RAISE && id <= ID_RAISE + 9:
		do_it(.Raise, id - ID_RAISE)
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	if g.phase == .Over {
		draw_over()
		return
	}
	gfx.text(8, 9, fmt.tprintf("DEAL %d OF %d", g.deal, g.deals), DIM)
	pt := fmt.tprintf("POT $%d", game.pot(g))
	gfx.text(W - 8 - gfx.text_width(pt, 2), 5, pt, GOLD, 2)
	shown := g.phase == .Shown
	for &s, i in g.seats {
		y := Y0 + i * ROW
		turn := g.phase == .Betting && g.turn == i
		won := shown && g.won[i] > 0
		gfx.rect(4, y, W - 8, ROW - 3, turn || won ? FELT_LIT : FELT)
		if turn || won {gfx.frame(4, y, W - 8, ROW - 3, GOLD)}
		gfx.text(12, y + 8, name(i), s.human ? GOLD : TEXT)
		gfx.text(12, y + 24, fmt.tprintf("$%d", s.money), s.folded ? DIM : TEXT, 2)
		if s.out {
			gfx.text(120, y + 26, "OUT OF MONEY", DIM)
			continue
		}
		gfx.text(12, y + 45, s.folded ? "DROPPED" : fmt.tprintf("IN FOR $%d", s.put), DIM)
		for k in 0 ..< s.got {
			x := 112 + k * 44
			open := k > 0 || s.human && app.people == 1 || app.look && turn || shown && !g.alone && !s.folded || app.people == 0
			if open {art.face(s.hand[k], x, y + 3, .Small, s.folded)} else {art.back(x, y + 3)}
		}
		if shown && !s.folded && !g.alone {
			// a long name goes on two lines
			say(340, y + 8, cards.describe(game.hand_score(g, i)), won ? GREEN : TEXT)
		} else if len(app.did[i]) > 0 {
			n := app.did_n[i]
			gfx.text(340, y + 10, n > 0 ? fmt.tprintf("%s $%d", app.did[i], n) : app.did[i], app.did[i] == "RAISES" ? GOLD : DIM)
		}
		if won {gfx.text(340, y + 40, fmt.tprintf("WINS $%d", g.won[i]), GOLD)}
	}
	y := Y0 + 5 * ROW + 4
	if shown {
		if g.alone {gfx.text_c(W / 2, y + 8, "EVERYBODY ELSE DROPPED.", TEXT)}
		gfx.button(W / 2 - 104, y + 30, "GO ON (ENTER)", ID_NEXT, INK, GOLD, 2)
	} else if yours() {
		p := g.turn
		owe := game.owes(g, p)
		who := app.people > 1 ? fmt.tprintf("%s: ", name(p)) : ""
		gfx.text(8, y + 4, owe > 0 ? fmt.tprintf("%sIT IS $%d TO YOU.", who, owe) : fmt.tprintf("%sIT IS UP TO YOU.", who), TEXT)
		if app.people == 1 || app.look {
			s := fmt.tprintf("YOU HAVE %s", cards.describe(game.hand_score(g, p)))
			gfx.text(W - 8 - gfx.text_width(s), y + 4, s, GREEN)
		}
		x := 8
		x += gfx.button(x, y + 22, owe > 0 ? fmt.tprintf("C: SEE $%d", owe) : "C: CHECK", ID_SEE, INK, GOLD, 2) + 14
		x += gfx.button(x, y + 22, "D: DROP", ID_DROP, TEXT, BTN, 2) + 14
		if app.people > 1 {gfx.button(x, y + 26, app.look ? "Y: HIDE" : "Y: MY CARD", ID_LOOK, TEXT, BTN)}
		most := game.can_raise(g)
		if most > 0 {
			gfx.text(8, y + 68, "RAISE", DIM)
			for n in 1 ..= 9 {
				bx := 56 + (n - 1) * 50
				ok := n <= most
				gfx.rect(bx, y + 56, 44, 32, BTN)
				gfx.frame(bx, y + 56, 44, 32, ok ? GOLD : FELT)
				gfx.text_c(bx + 22, y + 68, fmt.tprintf("$%d", n), ok ? TEXT : DIM)
				if ok {gfx.zone(bx, y + 54, 50, 36, ID_RAISE + n)}
			}
		} else {gfx.text(8, y + 68, g.again ? "THE RAISES ARE OVER FOR THIS CARD." : "THERE IS NOTHING LEFT TO RAISE WITH.", DIM)}
	} else {
		gfx.text(8, y + 4, fmt.tprintf("%s IS THINKING...", name(g.turn)), DIM)
	}
	if app.people > 1 && yours() && app.look {gfx.text(8, 458, "OTHER PLAYERS, LOOK AWAY!", RED)}
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

say :: proc(x, y: int, s: string, col: u32) {
	if len(s) <= 20 {
		gfx.text(x, y, s, col)
		return
	}
	cut := 20
	for cut > 0 && s[cut] != ' ' {cut -= 1}
	gfx.text(x, y, s[:cut], col)
	gfx.text(x, y + 12, s[cut + 1:], col)
}

draw_over :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 30, "THE GAME IS OVER", GOLD, 3)
	y := 84
	for pl in 1 ..= game.SEATS {
		for s, i in g.seats {
			if game.place(g, i) != pl {continue}
			gfx.rect(100, y, 312, 34, pl == 1 ? FELT_LIT : FELT)
			gfx.text(112, y + 13, PLACES[pl], DIM)
			gfx.text(190, y + 9, name(i), s.human ? GOLD : TEXT, 2)
			m := fmt.tprintf("$%d", s.money)
			gfx.text(400 - gfx.text_width(m, 2), y + 9, m, TEXT, 2)
			y += 40
		}
	}
	if app.people == 1 {
		s := g.seats[0].money <= 0 ? "YOU WILL BE WALKING HOME." : game.place(g, 0) == 1 ? "YOU TAKE THE TABLE!" : "THERE IS ALWAYS ANOTHER NIGHT."
		gfx.text_c(W / 2, 298, s, TEXT)
		gfx.text_c(W / 2, 316, app.record ? "YOUR BEST YET!" : app.best > 0 ? fmt.tprintf("YOUR BEST: $%d", app.best) : "", app.record ? GREEN : DIM)
	}
	gfx.button(W / 2 - 152, 350, "ANOTHER GAME (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "STUD POKER", GOLD, 4)
	for c, i in ([5]cards.Card{12, 11 + 13, 11 + 39, 9 + 26, 8}) {
		if i == 0 {art.back(150 + i * 44, 70)} else {art.face(c, 150 + i * 44, 70)}
	}
	lines := [?]string {
		"FIVE SEATS, $200 EACH, AND $10 FROM EVERYBODY FOR A HAND. ONE",
		"CARD COMES DOWN AND FOUR COME UP, WITH A BET AFTER EACH. RAISE",
		"BY $1 TO $9; ONCE ROUND THE TABLE, THEN SEE THEM OR DROP. THE",
		"MOST MONEY AFTER FIFTEEN TO TWENTY DEALS WINS.",
		"",
		"THE COMPUTER'S PLAYERS KNOW ONLY WHAT YOU WOULD IN THEIR SEAT.",
		"SOME ARE CAREFUL. ONE IS NOT.",
	}
	for l, i in lines {gfx.text(8, 144 + i * 15, l, TEXT)}
	gfx.text(8, 270, "HOW MANY PEOPLE ARE PLAYING?", DIM)
	x := 8
	labels := [5]string{"0 JUST WATCH", "1", "2", "3", "4"}
	for l, i in labels {
		on := app.people == i
		x += gfx.button(x, 288, l, ID_PEOPLE + i, on ? INK : TEXT, on ? GOLD : BTN) + 14
	}
	if app.best > 0 {gfx.text(330, 292, fmt.tprintf("YOUR BEST: $%d", app.best), GREEN)}
	gfx.button(W / 2 - 96, 330, "DEAL (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 396, "PLAY MONEY ONLY.", DIM)
	gfx.text_c(W / 2, 432, "AFTER \"FIVE CARD STUD\" BY DAVID BOHLKE", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, APRIL 1980).", DIM)
}
