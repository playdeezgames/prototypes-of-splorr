#+build js
package main

// Draw Poker's page: the computer's hand above, yours below, the pot between. Rules and the computer in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import art "proto:cardart"
import "proto:cards"
import "proto:gfx"

W :: 512
H :: 480
CX :: 90
CY_TRS :: 38
CY_YOU :: 216

BG :: 0x0c0a16
FELT :: 0x1a1434
TEXT :: 0xeceaf8
DIM :: 0x9490b8
GOLD :: 0xf4c542
RED :: 0xf0705a
GREEN :: 0x84e08a
BTN :: 0x2a2250
INK :: 0x0c0a16

STAKES := [2]int{1000, 300}

App :: struct {
	playing: bool,
	left:    bool, // you took your money and went
	g:       game.Game,
	stake:   int, // which of STAKES
	bet:     int,
	swap:    [5]bool, // the cards you want changed
	said:    string, // what the computer last did; a constant
	said_n:  int,
	did:     string,
	did_n:   int,
	msg:     string,
	wait:    f32,
	best:    int, // most won at one sitting
	record:  bool,
	t:       f32,
}

app: App

ID_STAKE :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_SEE :: 12
ID_RAISE :: 13
ID_FOLD :: 14
ID_LESS :: 15
ID_MORE :: 16
ID_DRAW :: 17
ID_NEXT :: 18
ID_LEAVE :: 19
ID_CARD :: 20
ID_SET :: 30 // $5, $25, $50, $100

SETS := [4]int{5, 25, 50, 100}

main :: proc() {
	buf: [16]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = n}
	}
}

play :: proc() {
	game.start(&app.g, STAKES[app.stake], u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.left, app.record = true, false, false
	app.bet = 20
	new_hand()
}

new_hand :: proc() {
	app.said, app.did, app.msg = "", "", ""
	app.swap = {}
	app.wait = 1
	for i in 0 ..< 10 {gfx.noise(18, 0.05, f32(i) * 45)}
}

yours :: proc() -> bool {
	g := &app.g
	return app.playing && !app.left && g.phase != .Shown && g.phase != .Over && g.turn == game.YOU
}

wager :: proc() -> int {return clamp(app.bet, 0, game.can_raise(&app.g))}

act :: proc(a: game.Act, n := 0) {
	g := &app.g
	p := g.turn
	owe := game.owes(g, p)
	if !game.act(g, a, n) {
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	s: string
	k := n
	switch a {
	case .See:
		s, k = owe > 0 ? "SEE" : "CHECK", owe
		gfx.tone(660, 40, .Triangle, 0.07)
	case .Raise:
		s = owe > 0 ? "RAISE" : "BET"
		gfx.tone(660, 40, .Triangle, 0.07)
		gfx.tone(880, 70, .Triangle, 0.07, 50)
	case .Fold:
		s = "FOLD"
		gfx.tone(170, 140, .Triangle, 0.08)
	}
	if p == game.YOU {app.did, app.did_n = s, k} else {app.said, app.said_n = s, k}
	app.wait = 0.9
	app.msg = ""
	if g.phase == .Shown {
		if g.won[0] > g.put[0] {
			for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 110, .Square, 0.04, 200 + f32(i) * 110)}
		} else {gfx.tone(220, 240, .Triangle, 0.08, 200)}
	}
}

change :: proc() {
	g := &app.g
	keep: [5]bool
	for s, i in app.swap {keep[i] = !s}
	if !game.change(g, keep) {
		app.msg = "THREE AT MOST, OR FOUR IF YOU KEEP AN ACE."
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	dealt(g.drew[game.YOU])
}

dealt :: proc(n: int) {
	for i in 0 ..< n {gfx.noise(18, 0.06, f32(i) * 70)}
	app.wait = 1
	app.msg = ""
	if app.g.phase != .Draw {app.said, app.did = "", ""}
}

go_on :: proc() {
	g := &app.g
	if g.phase != .Shown {return}
	game.next_hand(g)
	if g.phase == .Over {finish()} else {new_hand()}
}

leave :: proc() {
	if app.g.phase != .Shown {return}
	app.left = true
	finish()
}

finish :: proc() {
	won := app.g.money[0] - STAKES[app.stake]
	if won > app.best {
		app.best, app.record = won, true
		gfx.store_set("best", fmt.tprintf("%d", won))
	}
	for f, i in ([4]f32{392, 523, 659, 784}) {gfx.tone(won > 0 ? f : f / 2, 140, .Square, 0.04, f32(i) * 130)}
}

toggle :: proc(i: int) {
	if app.g.phase != .Draw || !yours() {return}
	app.swap[i] = !app.swap[i]
	app.msg = ""
	gfx.tone(app.swap[i] ? 500 : 400, 30, .Triangle, 0.07)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.playing && !app.left && !yours() && g.phase != .Shown && g.phase != .Over {
		app.wait -= d
		if app.wait <= 0 {
			if g.phase == .Draw {
				game.change(g, game.think_change(g))
				dealt(g.drew[game.TRS])
			} else {
				a, n := game.think(g)
				act(a, n)
			}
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
	g := &app.g
	if app.playing && yours() && game.betting(g) {
		if c == gfx.KEY_LEFT || c == gfx.KEY_DOWN {more(-5)}
		if c == gfx.KEY_RIGHT || c == gfx.KEY_UP {more(5)}
	}
	if down != 1 {return}
	switch {
	case !app.playing:
		if c == '1' || c == '2' {app.stake = c - '1'}
		if c == gfx.KEY_ENTER {play()}
	case c == gfx.KEY_ESCAPE:
		app.playing = false
	case app.left || g.phase == .Over:
		if c == gfx.KEY_ENTER {play()}
	case g.phase == .Shown:
		if c == gfx.KEY_ENTER {go_on()}
		if c == 'T' {leave()}
	case !yours():
	case g.phase == .Draw:
		if c >= '1' && c <= '5' {toggle(c - '1')}
		if c == gfx.KEY_ENTER {change()}
	case c == 'C', c == gfx.KEY_ENTER:
		act(.See)
	case c == 'R', c == 'B':
		act(.Raise, wager())
	case c == 'F':
		if game.owes(g, 0) > 0 {act(.Fold)}
	}
}

more :: proc(n: int) {
	app.bet = clamp(wager() + n, min(5, game.can_raise(&app.g)), max(game.can_raise(&app.g), 1))
	gfx.tone(800, 15, .Triangle, 0.05)
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_STAKE, id == ID_STAKE + 1:
		app.stake = id - ID_STAKE
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.playing = false
	case id == ID_NEXT:
		go_on()
	case id == ID_LEAVE:
		leave()
	case !yours():
	case id >= ID_CARD && id < ID_CARD + 5:
		toggle(id - ID_CARD)
	case id == ID_DRAW:
		change()
	case id == ID_SEE:
		act(.See)
	case id == ID_RAISE:
		act(.Raise, wager())
	case id == ID_FOLD:
		act(.Fold)
	case id == ID_LESS:
		more(-5)
	case id == ID_MORE:
		more(5)
	case id >= ID_SET && id < ID_SET + 4:
		app.bet = SETS[id - ID_SET]
		more(0)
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
	if app.left || g.phase == .Over {
		draw_end()
		return
	}
	shown := g.phase == .Shown
	open := shown && g.folded < 0
	gfx.rect(0, 128, W, 78, FELT)
	gfx.text(8, 10, "THE COMPUTER", DIM)
	gfx.text(CX + 42, 5, fmt.tprintf("$%d", g.money[1]), TEXT, 2)
	h := fmt.tprintf("HAND %d", g.hands)
	gfx.text(W - 8 - gfx.text_width(h), 10, h, DIM)
	for c, i in g.hand[1] {
		x := CX + i * 68
		if open {art.face(c, x, CY_TRS, .Big)} else {art.back(x, CY_TRS, .Big)}
	}
	gfx.text_c(W / 2, 134, fmt.tprintf("POT $%d", game.pot(g)), GOLD, 2)
	line := ""
	if len(app.said) > 0 {
		s := app.said == "SEE" ? "SEES" : app.said == "CHECK" ? "CHECKS" : app.said == "FOLD" ? "FOLDS" : app.said == "BET" ? "BETS" : "RAISES"
		line = app.said_n > 0 ? fmt.tprintf("THE COMPUTER %s $%d. ", s, app.said_n) : fmt.tprintf("THE COMPUTER %s. ", s)
	} else if g.drew[1] >= 0 && !shown {
		line = g.drew[1] == 0 ? "THE COMPUTER STANDS PAT." : fmt.tprintf("THE COMPUTER CHANGES %d.", g.drew[1])
	}
	gfx.text_c(W / 2, 158, line, TEXT)
	you := ""
	if len(app.did) > 0 {you = app.did_n > 0 ? fmt.tprintf("YOU %s $%d.", app.did, app.did_n) : fmt.tprintf("YOU %s.", app.did)}
	if g.drew[1] >= 0 && len(app.said) > 0 && !shown {
		you = fmt.tprintf("%s (IT CHANGED %d)", you, g.drew[1])
	}
	gfx.text_c(W / 2, 174, you, DIM)
	for c, i in g.hand[0] {
		x := CX + i * 68
		art.face(c, x, CY_YOU, .Big, app.swap[i] && g.phase == .Draw)
		if g.fresh[0][i] {gfx.rect(x + 26, CY_YOU + 82, 8, 4, GREEN)}
		if g.phase == .Draw && yours() {
			gfx.text_c(x + 30, CY_YOU + 86, app.swap[i] ? "CHANGE" : fmt.tprintf("%d", i + 1), app.swap[i] ? RED : DIM)
			gfx.zone(x - 4, CY_YOU, 68, 98, ID_CARD + i)
		}
	}
	gfx.text(8, CY_YOU + 4, "YOU", GOLD)
	gfx.text(8, CY_YOU + 18, fmt.tprintf("$%d", g.money[0]), TEXT, 2)
	gfx.text_c(W / 2, 318, fmt.tprintf("YOU HAVE %s", cards.describe(game.score(g, 0))), GREEN)
	y := 336
	switch {
	case shown:
		switch {
		case g.folded == game.YOU:
			gfx.text_c(W / 2, y, g.bluff ? "THE COMPUTER WINS. AND WHAT A BLUFF THAT WAS!" : "YOU FOLD. THE COMPUTER WINS.", RED)
		case g.folded == game.TRS:
			gfx.text_c(W / 2, y, fmt.tprintf("THE COMPUTER FOLDS. YOU WIN $%d.", g.won[0]), GREEN)
		case:
			gfx.text_c(W / 2, y, fmt.tprintf("THE COMPUTER HAS %s", cards.describe(game.score(g, 1))), TEXT)
			s := g.won[0] == g.won[1] ? "THE SAME! THE POT IS SHARED." : g.won[0] > g.won[1] ? fmt.tprintf("YOU WIN $%d", g.won[0]) : fmt.tprintf("THE COMPUTER WINS $%d", g.won[1])
			gfx.text_c(W / 2, y + 16, s, g.won[0] > g.won[1] ? GREEN : g.won[0] == g.won[1] ? GOLD : RED, 2)
		}
		gfx.button(W / 2 - 142, y + 44, "NEXT HAND (ENTER)", ID_NEXT, INK, GOLD, 2)
		gfx.button(8, 454, "T: TAKE YOUR MONEY AND GO", ID_LEAVE, TEXT, BTN)
	case !yours():
		gfx.text_c(W / 2, y + 20, "THE COMPUTER IS THINKING...", DIM)
	case g.phase == .Draw:
		n := 0
		for s in app.swap {if s {n += 1}}
		gfx.text_c(W / 2, y, len(app.msg) > 0 ? app.msg : "WHICH CARDS WILL YOU CHANGE? TAP THEM, OR 1 TO 5.", len(app.msg) > 0 ? RED : TEXT)
		s := n == 0 ? "STAND PAT (ENTER)" : fmt.tprintf("CHANGE %d (ENTER)", n)
		gfx.button(W / 2 - gfx.text_width(s, 2) / 2 - 6, y + 24, s, ID_DRAW, INK, GOLD, 2)
	case:
		owe := game.owes(g, 0)
		most := game.can_raise(g)
		gfx.text_c(W / 2, y, owe > 0 ? fmt.tprintf("IT IS $%d TO YOU.", owe) : "WILL YOU BET?", TEXT)
		x := 8
		x += gfx.button(x, y + 18, owe > 0 ? fmt.tprintf("C: SEE $%d", owe) : "C: CHECK", ID_SEE, INK, GOLD, 2) + 12
		if owe > 0 {x += gfx.button(x, y + 18, "F: FOLD", ID_FOLD, TEXT, BTN, 2) + 12}
		if most > 0 {
			gfx.button(x, y + 18, fmt.tprintf("%s $%d", owe > 0 ? "R: RAISE" : "B: BET", wager()), ID_RAISE, INK, GREEN, 2)
			labels := [6]string{"-5", "$5", "$25", "$50", "$100", "+5"}
			ids := [6]int{ID_LESS, ID_SET, ID_SET + 1, ID_SET + 2, ID_SET + 3, ID_MORE}
			for l, i in labels {
				bx := 8 + i * 72
				gfx.rect(bx, y + 60, 64, 32, BTN)
				gfx.frame(bx, y + 60, 64, 32, i == 0 || i == 5 ? GOLD : DIM)
				gfx.text_c(bx + 32, y + 72, l, TEXT)
				gfx.zone(bx - 4, y + 56, 72, 40, ids[i])
			}
			gfx.text(8, y + 102, "ARROWS CHANGE THE BET", DIM)
		} else {gfx.text(8, y + 66, g.raises == game.RAISES ? "THREE RAISES IS THE LIMIT." : "THERE IS NOTHING MORE TO BET WITH.", DIM)}
	}
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_end :: proc() {
	g := &app.g
	won := g.money[0] - STAKES[app.stake]
	broke, broken := g.money[0] == 0, g.money[1] == 0
	gfx.text_c(W / 2, 70, broke ? "YOU ARE BROKE" : broken ? "YOU BROKE THE BANK!" : "YOU CASH IN", broke ? RED : GOLD, 3)
	gfx.text_c(W / 2, 126, fmt.tprintf("AFTER %d HANDS YOU LEAVE WITH $%d,", g.hands, g.money[0]), TEXT)
	gfx.text_c(W / 2, 146, won > 0 ? fmt.tprintf("$%d AHEAD.", won) : won < 0 ? fmt.tprintf("$%d BEHIND.", -won) : "JUST WHAT YOU CAME WITH.", won > 0 ? GREEN : won < 0 ? RED : TEXT, 2)
	gfx.text_c(W / 2, 186, app.record ? "YOUR BEST YET!" : app.best > 0 ? fmt.tprintf("YOUR BEST: $%d AHEAD", app.best) : "THE CARDS WILL TURN.", app.record ? GREEN : DIM)
	gfx.button(W / 2 - 182, 230, "SIT DOWN AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "DRAW POKER", GOLD, 4)
	for c, i in ([5]cards.Card{12 + 13, 11 + 13, 9 + 13, 8 + 13, 1 + 39}) {art.face(c, CX + i * 68, 70, .Big, i == 4)}
	lines := [?]string {
		"YOU AND THE COMPUTER, $5 EACH TO SEE YOUR CARDS. BET UP TO",
		"$100, CHANGE UP TO THREE CARDS (FOUR IF YOU KEEP AN ACE), AND",
		"BET AGAIN. PLAY UNTIL ONE OF YOU IS BROKE, OR TAKE YOUR MONEY",
		"AND GO.",
		"",
		"IT CANNOT SEE YOUR HAND. IT COUNTS THE CARDS YOU CHANGE, IT",
		"MINDS WHAT YOU BET, AND SOMETIMES IT BLUFFS.",
	}
	for l, i in lines {gfx.text(8, 170 + i * 15, l, TEXT)}
	x := 8
	for s, i in STAKES {
		on := app.stake == i
		x += gfx.button(x, 290, i == 0 ? fmt.tprintf("1 $%d EACH, AS PRINTED", s) : fmt.tprintf("2 $%d EACH", s), ID_STAKE + i, on ? INK : TEXT, on ? GOLD : BTN) + 14
	}
	if app.best > 0 {gfx.text(8, 314, fmt.tprintf("YOUR BEST: $%d AHEAD", app.best), GREEN)}
	gfx.button(W / 2 - 96, 340, "DEAL (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 396, "PLAY MONEY ONLY.", DIM)
	gfx.text_c(W / 2, 426, "AFTER \"FIVE CARD DRAW\" BY LEE BLUMENTHAL", DIM)
	gfx.text_c(W / 2, 440, "AND JOEL WILLARD (SOFTSIDE, APRIL 1980).", DIM)
}
