#+build js
package main

// Foosball's page: the field across the screen, a panel under it. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
UX :: 12 // pixels a square, across
UY :: 10 // and down
FX :: 16
FY :: 34

BG :: 0x061208
FIELD :: 0x0c3018
CHALK :: 0x2c6440
TEXT :: 0xe8f4e8
DIM :: 0x80a488
GOLD :: 0xffd040
BTN :: 0x1c4028
INK :: 0x061208
ORANGE :: 0xff8830
YELLOW :: 0xf4ec50

COL := [2]u32{ORANGE, YELLOW}
SHADE := [2]u32{0xb85010, 0xb0a020}
NAME := [2]string{"ORANGE", "YELLOW"}
LEVELS := [3]string{"EASY", "FAIR", "HARD"}
SPEEDS := [3]string{"SLOW", "BRISK", "FAST"}
MEN := [3]string{"SMALL", "MIDDLING", "BIG"}
TO := [2]int{5, 15}
KEYS :: 26 // squares a second, with the keys

App :: struct {
	playing: bool,
	paused:  bool,
	g:       game.Game,
	two:     bool,
	level:   int,
	speed:   int,
	men:     int,
	to:      int,
	tally:   [3][2]int, // games against the computer: won, lost
	key:     [4]bool, // orange up, down; yellow up, down
	hand:    [2]f32, // where a pointer holds the rods, below 0 nowhere
	begun:   bool, // the first ball has been put in
	rest:    f32, // before the next ball
	over:    f32,
	trail:   [8][2]f32,
	t:       f32,
}

app: App

ID_PLAYERS :: 1
ID_LEVEL :: 3
ID_SPEED :: 6
ID_MEN :: 9
ID_TO :: 12
ID_PLAY :: 14
ID_MENU :: 15
ID_PAUSE :: 16

main :: proc() {
	buf: [64]u8
	if v, ok := gfx.store_get("tally", buf[:]); ok {
		i := 0
		s := v
		for f in strings.split_iterator(&s, ",") {
			if n, nok := strconv.parse_int(f); nok && i < 6 {app.tally[i / 2][i % 2] = n}
			i += 1
		}
	}
	app.speed, app.men = 1, 1
	if v, ok := gfx.store_get("how", buf[:]); ok && len(v) == 5 {
		at :: proc(v: string, i, most: int) -> int {return clamp(int(v[i]) - '0', 0, most)}
		app.two = v[0] == '1'
		app.level, app.speed, app.men, app.to = at(v, 1, 2), at(v, 2, 2), at(v, 3, 2), at(v, 4, 1)
	}
}

play :: proc() {
	gfx.store_set("how", fmt.tprintf("%d%d%d%d%d", app.two ? 1 : 0, app.level, app.speed, app.men, app.to))
	game.start(&app.g, app.men + 1, app.speed, TO[app.to], game.Level(app.level), u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.paused, app.begun = true, false, false
	app.key = {}
	app.hand = -1
	app.rest, app.over = 0, 0
	app.trail = {0 ..< 8 = {app.g.x, app.g.y}}
	gfx.tone(440, 80, .Triangle, 0.08)
	gfx.tone(660, 120, .Triangle, 0.08, 90)
}

put_in :: proc() {
	g := &app.g
	if app.paused {
		app.paused = false
		return
	}
	if game.won(g) >= 0 {
		if app.over > 0.6 {play()}
		return
	}
	if g.playing {return}
	app.begun, app.rest = true, 0
	game.serve(g)
	gfx.tone(500, 60, .Triangle, 0.08)
}

heard :: proc() {
	g := &app.g
	e := g.events
	g.events = {}
	if .Kick in e {gfx.tone(g.dx > 0 ? 330 : 392, 28, .Square, 0.05); gfx.noise(14, 0.05)}
	if .Wall in e {gfx.tone(180, 20, .Triangle, 0.06)}
	if .Goal in e {
		app.rest = 1.1
		app.trail = {0 ..< 8 = {g.x, g.y}}
		good := app.two || g.scorer == 0
		gfx.noise(260, 0.07)
		for f, i in ([3]f32{440, 554, 659}) {gfx.tone(good ? f : f * 0.5, 100, good ? .Square : .Saw, 0.045, f32(i) * 90)}
		if w := game.won(g); w >= 0 {
			app.over = 0
			if !app.two {
				app.tally[app.level][w] += 1
				t := app.tally
				gfx.store_set("tally", fmt.tprintf("%d,%d,%d,%d,%d,%d", t[0][0], t[0][1], t[1][0], t[1][1], t[2][0], t[2][1]))
			}
			for f, i in ([5]f32{523, 659, 784, 1047, 1319}) {gfx.tone(good ? f : 700 - f * 0.4, 130, .Square, 0.05, 350 + f32(i) * 120)}
		}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	g := &app.g
	if app.playing && !app.paused {
		app.over += d
		for p in 0 ..< 2 {
			by := f32(int(app.key[p * 2 + 1]) - int(app.key[p * 2])) * KEYS * d
			if by != 0 {
				game.move(g, p, by)
				app.hand[p] = -1
			}
			if app.hand[p] >= 0 {game.pull(g, p, app.hand[p], game.HAND * d)}
		}
		if app.begun && !g.playing && game.won(g) < 0 {
			app.rest -= d
			if app.rest <= 0 {put_in()}
		}
		for i := len(app.trail) - 1; i > 0; i -= 1 {app.trail[i] = app.trail[i - 1]}
		app.trail[0] = {g.x, g.y}
		game.step(g, d, !app.two)
		if g.events != {} {heard()}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	if down == 2 {return}
	on := down == 1
	if !app.playing {
		if !on {return}
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		case 'P':
			app.two = !app.two
		case 'L':
			app.level = (app.level + 1) % 3
		case 'S':
			app.speed = (app.speed + 1) % 3
		case 'M':
			app.men = (app.men + 1) % 3
		case 'G':
			app.to = 1 - app.to
		}
		return
	}
	switch c {
	case 'W', 'Q', 'A':
		app.key[0] = on
	case 'S', 'Z':
		app.key[1] = on
	case gfx.KEY_UP:
		app.key[app.two ? 2 : 0] = on
	case gfx.KEY_DOWN:
		app.key[app.two ? 3 : 1] = on
	case 'P':
		if on {app.paused = !app.paused}
	case gfx.KEY_SPACE, gfx.KEY_ENTER:
		if on {put_in()}
	case gfx.KEY_ESCAPE:
		if on {app.playing = false}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind == 0 {
		id := gfx.hit(x, y)
		switch id {
		case ID_PLAYERS, ID_PLAYERS + 1:
			app.two = id == ID_PLAYERS + 1
			return
		case ID_LEVEL ..< ID_LEVEL + 3:
			app.level = id - ID_LEVEL
			return
		case ID_SPEED ..< ID_SPEED + 3:
			app.speed = id - ID_SPEED
			return
		case ID_MEN ..< ID_MEN + 3:
			app.men = id - ID_MEN
			return
		case ID_TO, ID_TO + 1:
			app.to = id - ID_TO
			return
		case ID_PLAY:
			play()
			return
		case ID_MENU:
			app.playing = false
			return
		case ID_PAUSE:
			app.paused = !app.paused
			return
		}
	}
	if !app.playing || kind == 2 {return}
	p := app.two && x > W / 2 ? 1 : 0
	app.hand[p] = clamp((y - FY) / UY, 0, game.SIZE)
	if kind == 0 {put_in()}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.playing {draw_play()} else {draw_title()}
}

// A man seen from above: shoulders, a head, and the foot that meets the ball. Cut off at the edges of the field.
man :: proc(cx, top, tall: f32, p: int) {
	bar :: proc(x, y, w, h: f32, col: u32) {
		a, b := max(y, FY), min(y + h, FY + game.SIZE * UY)
		if b > a {gfx.rectf(math.round(x), math.round(a), w, math.round(b) - math.round(a), col)}
	}
	bar(cx - 7, top + 1, 14, tall - 2, SHADE[p])
	bar(cx - 5, top, 10, tall, COL[p])
	bar(cx - 4, top + tall / 2 - 5, 8, 10, 0xe0b088)
	bar(cx - 4, top + tall / 2 - 5, 8, 4, 0x402418)
}

draw_play :: proc() {
	g := &app.g
	wide, high :: game.SIZE * UX, game.SIZE * UY
	gfx.text(FX, 10, fmt.tprintf("ORANGE %d", g.score[0]), ORANGE, 2)
	s := fmt.tprintf("YELLOW %d", g.score[1])
	gfx.text(W - FX - gfx.text_width(s, 2), 10, s, YELLOW, 2)
	gfx.text_c(W / 2, 14, fmt.tprintf("FIRST TO %d", g.to), DIM)
	gfx.rect(FX, FY - 4, wide, high + 8, 0xd8e8d8)
	gfx.rect(FX, FY, wide, high, FIELD)
	for i in 0 ..< 5 {gfx.rect(FX + i * 96, FY, 48, high, 0x0e381c)}
	gfx.rect(FX + wide / 2 - 1, FY, 2, high, CHALK)
	for i in 0 ..< 60 {
		a := f32(i) * math.TAU / 60
		gfx.rectf(math.round(FX + wide / 2 + math.cos(a) * 50) - 1, math.round(FY + high / 2 + math.sin(a) * 50) - 1, 3, 3, CHALK)
	}
	gfx.rect(FX - 6, FY, 6, high, SHADE[0])
	gfx.rect(FX + wide, FY, 6, high, SHADE[1])
	for p in 0 ..< 2 {
		for r in game.RODS[p] {
			x := FX + r * UX
			gfx.rectf(x - 1, FY, 2, high, 0xa0b0a8)
			for k in -1 ..= 3 {
				top := (g.at[p] + f32(k * game.EVERY)) * UY + FY
				man(x, top, g.men * UY, p)
			}
		}
	}
	if g.playing {
		for q, i in app.trail {
			if i % 2 == 1 {gfx.rectf(math.round(FX + q.x * UX) - 2, math.round(FY + q.y * UY) - 2, 4, 4, 0x78a080)}
		}
	}
	if game.won(g) < 0 && (g.playing || int(app.t * 6) % 2 == 0) {
		bx, by := math.round(FX + g.x * UX), math.round(FY + g.y * UY)
		gfx.rectf(bx - 3, by - 5, 6, 10, 0xffffff)
		gfx.rectf(bx - 5, by - 3, 10, 6, 0xffffff)
	}
	w := game.won(g)
	switch {
	case app.paused:
		panel("PAUSED", GOLD, "P, ENTER OR A TAP TO GO ON")
	case w >= 0:
		panel(app.two ? fmt.tprintf("%s WINS", NAME[w]) : w == 0 ? "YOU WIN" : "YELLOW WINS", COL[w], fmt.tprintf("%d TO %d. ENTER OR A TAP FOR ANOTHER.", g.score[0], g.score[1]))
	case !app.begun:
		panel(app.two ? "READY?" : "YOU ARE ORANGE", app.two ? GOLD : ORANGE, "SPACE OR A TAP PUTS THE BALL IN")
	case !g.playing:
		gfx.text_c(W / 2, 170, "GOAL!", COL[g.scorer], 4)
	}
	gfx.text(62, 446, app.two ? "ORANGE: W AND S, OR THE LEFT HALF. YELLOW: UP" : "MOVE THE POINTER UP AND DOWN, OR USE THE ARROW", DIM)
	gfx.text(62, 459, app.two ? "AND DOWN, OR THE RIGHT HALF." : "KEYS. MIND YOUR OWN MEN: THEY TURN IT BACK TOO.", DIM)
	gfx.button(W - 50, 458, "MENU", ID_MENU, TEXT, BTN)
	gfx.button(6, 458, app.paused ? "GO ON" : "PAUSE", ID_PAUSE, TEXT, BTN)
}

panel :: proc(big: string, col: u32, small: string) {
	gfx.rect(W / 2 - 160, 200, 320, 62, INK)
	gfx.frame(W / 2 - 160, 200, 320, 62, col)
	gfx.text_c(W / 2, 212, big, col, 2)
	gfx.text_c(W / 2, 240, small, TEXT)
}

pick :: proc(x, y: int, label: string, id: int, on: bool) -> int {
	return gfx.button(x, y, label, id, on ? INK : TEXT, on ? GOLD : BTN)
}

row :: proc(y: int, name, key: string, labels: []string, id, on: int) {
	gfx.text(50, y + 4, name, DIM)
	x := 150
	for l, i in labels {x += pick(x, y, l, id + i, i == on) + 8}
	gfx.text(x + 6, y + 4, key, DIM)
}

draw_title :: proc() {
	gfx.rect(0, 62, W, 84, FIELD)
	gfx.rect(0, 62, W, 3, CHALK)
	gfx.rect(0, 143, W, 3, CHALK)
	gfx.text_c(W / 2, 18, "FOOSBALL", GOLD, 4)
	sway := math.sin(app.t * 1.3) * 10
	for i in 0 ..< 6 {
		p := i % 2
		x := 56 + i * 80
		gfx.rect(x - 1, 65, 2, 78, 0xa0b0a8)
		y := 84 + int(p == 0 ? sway : -sway)
		gfx.rect(x - 7, y + 1, 14, 38, SHADE[p])
		gfx.rect(x - 5, y, 10, 40, COL[p])
		gfx.rect(x - 4, y + 15, 8, 10, 0xe0b088)
		gfx.rect(x - 4, y + 15, 8, 4, 0x402418)
	}
	gfx.rect(250, 98, 6, 10, 0xffffff)
	gfx.rect(248, 100, 10, 6, 0xffffff)
	lines := [?]string {
		"THREE RODS OF MEN EACH, AND ALL OF YOURS MOVE TOGETHER. GET",
		"THE BALL PAST THE LAST YELLOW ROD; KEEP IT FROM YOUR OWN END.",
		"",
		"THE BALL TURNS BACK FROM ANY MAN IT MEETS, YOUR OWN AS WELL,",
		"SO LET IT THROUGH ON ITS WAY OUT. WHERE IT HITS A MAN DECIDES",
		"HOW IT SLANTS.",
	}
	for l, i in lines {gfx.text(12, 160 + i * 14, l, TEXT)}
	two := [2]string{"ONE", "TWO"}
	to := [2]string{"5", "15"}
	row(254, "PLAYERS", "(P)", two[:], ID_PLAYERS, app.two ? 1 : 0)
	if !app.two {row(276, "COMPUTER", "(L)", LEVELS[:], ID_LEVEL, app.level)}
	row(298, "MEN", "(M)", MEN[:], ID_MEN, app.men)
	row(320, "BALL", "(S)", SPEEDS[:], ID_SPEED, app.speed)
	row(342, "GOALS", "(G)", to[:], ID_TO, app.to)
	gfx.button(W / 2 - 92, 370, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if t := app.tally[app.level]; !app.two && t != {} {
		gfx.text_c(W / 2, 410, fmt.tprintf("GAMES AGAINST %s: WON %d, LOST %d", LEVELS[app.level], t[0], t[1]), GOLD)
	}
	gfx.text_c(W / 2, 432, "AFTER \"FOOSBALL\" BY DOUGLAS JOHNSON", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, SEPTEMBER 1980).", DIM)
}
