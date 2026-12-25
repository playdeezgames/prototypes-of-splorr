#+build js
package main

// Super Barricade's page: the field above, a pad of eight arrows for each player below. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
SQ :: 7
FX :: 14
FY :: 40
PAD :: 52
PAD_Y :: 302

BG :: 0x080a14
FIELD :: 0x10142a
TEXT :: 0xe8ecff
DIM :: 0x8088b0
GOLD :: 0xffc840
BTN :: 0x242a48
INK :: 0x080a14
BLUE :: 0x4898ff
RED :: 0xff5848

COL := [2]u32{BLUE, RED}
NAME := [2]string{"BLUE", "RED"}
LEVELS := [3]string{"EASY", "FAIR", "HARD"}
SPEEDS := [3]string{"SLOW", "BRISK", "FAST"}
RATE := [3]f32{8, 13, 20}
ARROWS := [9]int{7, 0, 1, 6, -1, 2, 5, 4, 3}

App :: struct {
	playing: bool,
	paused:  bool,
	g:       game.Game,
	two:     bool,
	level:   int,
	speed:   int,
	tally:   [3][2]int, // games against the computer: won, lost
	clock:   f32,
	over:    f32, // since a crash
	held:    [4]bool, // up, right, down, left
	loose:   f32, // a key of a pair let go: how long until that counts
	t:       f32,
}

app: App

ID_ONE :: 1
ID_LEVEL :: 3
ID_SPEED :: 6
ID_PLAY :: 9
ID_MENU :: 10
ID_NEXT :: 11
ID_PAUSE :: 12
ID_PAD :: 20 // and 9 for each player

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
	app.level, app.speed = 1, 1
	if v, ok := gfx.store_get("how", buf[:]); ok && len(v) == 3 {
		app.two = v[0] == '1'
		app.level, app.speed = clamp(int(v[1]) - '0', 0, 2), clamp(int(v[2]) - '0', 0, 2)
	}
}

play :: proc() {
	gfx.store_set("how", fmt.tprintf("%d%d%d", app.two ? 1 : 0, app.level, app.speed))
	game.start(&app.g, game.Level(app.level), u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.paused = true, false
	app.held = {}
	app.clock, app.over, app.loose = 0, 0, 0
	gfx.tone(330, 80, .Square, 0.04)
	gfx.tone(495, 140, .Square, 0.04, 90)
}

next :: proc() {
	if app.over < 0.5 {return}
	if game.won(&app.g) >= 0 {play()} else {
		game.round(&app.g)
		app.clock, app.over = 0, 0
	}
}

steer :: proc(p, d: int) {
	if app.paused || p == 1 && !app.two {return}
	if app.g.want[p] != d {gfx.tone(p == 0 ? 300 : 240, 14, .Triangle, 0.05)}
	game.steer(&app.g, p, d)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.playing && !app.paused {
		if app.loose > 0 {
			app.loose -= d
			if app.loose <= 0 {arrows()}
		}
		if g.crashed >= 0 {app.over += d}
		if g.going && g.crashed < 0 {
			app.clock += d * RATE[app.speed]
			for app.clock >= 1 && g.crashed < 0 {
				app.clock -= 1
				game.tick(g, !app.two)
				gfx.tone(g.ticks % 2 == 0 ? 66 : 82, 22, .Square, 0.016)
			}
			if g.crashed >= 0 {crash()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

crash :: proc() {
	g := &app.g
	app.over = 0
	gfx.noise(420, 0.12)
	gfx.tone(110, 380, .Saw, 0.06)
	w := game.won(g)
	if w < 0 {return}
	if !app.two {
		app.tally[app.level][w] += 1
		t := app.tally
		gfx.store_set("tally", fmt.tprintf("%d,%d,%d,%d,%d,%d", t[0][0], t[0][1], t[1][0], t[1][1], t[2][0], t[2][1]))
	}
	up := app.two || w == 0
	for f, i in ([5]f32{392, 494, 587, 784, 988}) {gfx.tone(up ? f : 900 - f * 0.7, 130, .Square, 0.05, 450 + f32(i) * 120)}
}

// The arrow keys, one or two at a time.
arrows :: proc() {
	h := app.held
	x, y := int(h[1]) - int(h[3]), int(h[2]) - int(h[0])
	for d in 0 ..< 8 {
		if game.DX[d] == x && game.DY[d] == y {steer(app.two ? 1 : 0, d)}
	}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	if down == 2 {return}
	if !app.playing {
		if down == 0 {return}
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		case 'P':
			app.two = !app.two
		case 'L':
			app.level = (app.level + 1) % 3
		case 'S':
			app.speed = (app.speed + 1) % 3
		}
		return
	}
	switch c {
	case gfx.KEY_UP, gfx.KEY_RIGHT, gfx.KEY_DOWN, gfx.KEY_LEFT:
		i := c == gfx.KEY_UP ? 0 : c == gfx.KEY_RIGHT ? 1 : c == gfx.KEY_DOWN ? 2 : 3
		app.held[i] = down == 1
		// letting go of one of two keys is usually the start of letting go of both
		if down == 1 {app.loose = 0; arrows()} else {app.loose = 0.09}
		return
	}
	if down == 0 {return}
	left := [8]u8{'W', 'E', 'D', 'C', 'X', 'Z', 'A', 'Q'}
	right := [8]u8{'I', 'O', 'L', '.', ',', 'M', 'J', 'U'}
	pad := [8]u8{'8', '9', '6', '3', '2', '1', '4', '7'}
	for d in 0 ..< 8 {
		if c == int(left[d]) {steer(0, d); return}
		if c == int(right[d]) || c == int(pad[d]) {steer(app.two ? 1 : 0, d); return}
	}
	switch c {
	case 'S':
		steer(0, 4)
	case 'K':
		steer(app.two ? 1 : 0, 4)
	case 'P':
		app.paused = !app.paused
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		if app.paused {app.paused = false} else if app.g.crashed >= 0 {next()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch id {
	case ID_ONE, ID_ONE + 1:
		app.two = id == ID_ONE + 1
	case ID_LEVEL ..< ID_LEVEL + 3:
		app.level = id - ID_LEVEL
	case ID_SPEED ..< ID_SPEED + 3:
		app.speed = id - ID_SPEED
	case ID_PLAY:
		play()
	case ID_MENU:
		app.playing = false
	case ID_NEXT:
		next()
	case ID_PAUSE:
		app.paused = !app.paused
	case ID_PAD ..< ID_PAD + 18:
		i := id - ID_PAD
		if d := ARROWS[i % 9]; d >= 0 {steer(i / 9, d)}
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.playing {draw_play()} else {draw_title()}
}

arrow :: proc(cx, cy, d: int, col: u32) {
	x, y := game.DX[d], game.DY[d]
	for i in -7 ..= 7 {
		gfx.rect(cx + x * i - 1, cy + y * i - 1, 3, 3, col)
	}
	tx, ty := cx + x * 8, cy + y * 8
	for i in 0 ..= 6 {
		if x != 0 && y != 0 {
			gfx.rect(tx - x * i - 1, ty - 1, 3, 3, col)
			gfx.rect(tx - 1, ty - y * i - 1, 3, 3, col)
		} else {
			gfx.rect(tx - x * i + y * i - 1, ty - y * i + x * i - 1, 3, 3, col)
			gfx.rect(tx - x * i - y * i - 1, ty - y * i - x * i - 1, 3, 3, col)
		}
	}
}

pad :: proc(p, px: int) {
	for i in 0 ..< 9 {
		x, y := px + i % 3 * (PAD + 3), PAD_Y + i / 3 * (PAD + 3)
		d := ARROWS[i]
		if d < 0 {
			gfx.rect(x + 16, y + 16, PAD - 32, PAD - 32, COL[p])
			continue
		}
		on := app.g.going && app.g.want[p] == d
		gfx.rect(x, y, PAD, PAD, on ? COL[p] : BTN)
		arrow(x + PAD / 2, y + PAD / 2, d, on ? INK : COL[p])
		gfx.zone(x - 1, y - 1, PAD + 3, PAD + 3, ID_PAD + p * 9 + i)
	}
}

draw_play :: proc() {
	g := &app.g
	gfx.text(FX, 12, fmt.tprintf("BLUE %d", g.score[0]), BLUE, 2)
	s := fmt.tprintf("RED %d", g.score[1])
	gfx.text(W - FX - gfx.text_width(s, 2), 12, s, RED, 2)
	gfx.text_c(W / 2, 16, app.two ? "FIRST TO 5" : fmt.tprintf("FIRST TO 5 - %s", LEVELS[app.level]), DIM)
	gfx.rect(FX, FY, game.W * SQ, game.H * SQ, 0x586090)
	gfx.rect(FX + SQ, FY + SQ, (game.W - 2) * SQ, (game.H - 2) * SQ, FIELD)
	flash := g.crashed >= 0 && app.over < 0.8 && int(app.over * 12) % 2 == 0
	for row, y in g.cells {
		for x := 1; x < game.W - 1; x += 1 {
			c := row[x]
			if c == 0 || c == 3 {continue}
			n := 1
			for row[x + n] == c {n += 1}
			gfx.rect(FX + x * SQ, FY + y * SQ, n * SQ, SQ, flash && int(c) - 1 == g.crashed ? 0xffffff : COL[c - 1])
			x += n - 1
		}
	}
	for p in 0 ..< 2 {
		gfx.rect(FX + g.x[p] * SQ + 1, FY + g.y[p] * SQ + 1, SQ - 2, SQ - 2, 0xffffff)
	}
	mid := FY + game.H * SQ / 2
	switch {
	case app.paused:
		panel(mid, "PAUSED", GOLD, "P OR ENTER TO GO ON")
	case !g.going:
		gfx.text_c(W / 2, mid - 12, "TURN TO START", int(app.t * 2) % 2 == 0 ? TEXT : GOLD, 2)
		if !app.two {gfx.text_c(W / 2, mid + 12, "YOU ARE BLUE", BLUE)}
	case g.crashed >= 0 && app.over > 0.5:
		w := game.won(g)
		if w >= 0 {
			panel(mid, app.two ? fmt.tprintf("%s WINS", NAME[w]) : w == 0 ? "YOU WIN" : "RED WINS", COL[w], fmt.tprintf("%d TO %d", g.score[0], g.score[1]))
		} else {panel(mid, fmt.tprintf("%s HIT A WALL", NAME[g.crashed]), COL[g.crashed], fmt.tprintf("%s SCORES", NAME[1 - g.crashed]))}
		gfx.button(W / 2 - 100, mid + 34, w >= 0 ? "AGAIN (ENTER)" : "ON (ENTER) ", ID_NEXT, INK, GOLD, 2)
	}
	size := PAD * 3 + 6
	if app.two {
		pad(0, FX)
		pad(1, W - FX - size)
		gfx.text_c(W / 2, 316, "Q W E", BLUE)
		gfx.text_c(W / 2, 328, "A   D", BLUE)
		gfx.text_c(W / 2, 340, "Z X C", BLUE)
		gfx.text_c(W / 2, 364, "ARROWS, OR", RED)
		gfx.text_c(W / 2, 376, "U I O", RED)
		gfx.text_c(W / 2, 388, "J   L", RED)
		gfx.text_c(W / 2, 400, "M , .", RED)
	} else {
		pad(0, W / 2 - size / 2)
		gfx.text(14, 316, "ARROW KEYS, TWO", DIM)
		gfx.text(14, 330, "FOR A DIAGONAL,", DIM)
		gfx.text(14, 344, "OR Q W E", DIM)
		gfx.text(14, 356, "   A   D", DIM)
		gfx.text(14, 368, "   Z X C", DIM)
		gfx.text(352, 316, "A DIAGONAL WALL", DIM)
		gfx.text(352, 330, "HAS GAPS. CROSS IT", DIM)
		gfx.text(352, 344, "ON THE OTHER", DIM)
		gfx.text(352, 358, "DIAGONAL.", DIM)
	}
	gfx.button(W - 56, 464, "MENU", ID_MENU, TEXT, BTN)
	gfx.button(8, 464, app.paused ? "GO ON" : "PAUSE", ID_PAUSE, TEXT, BTN)
}

panel :: proc(y: int, big: string, col: u32, small: string) {
	gfx.rect(W / 2 - 150, y - 34, 300, 60, INK)
	gfx.frame(W / 2 - 150, y - 34, 300, 60, col)
	gfx.text_c(W / 2, y - 22, big, col, 2)
	gfx.text_c(W / 2, y + 6, small, TEXT)
}

pick :: proc(x, y: int, label: string, id: int, on: bool) -> int {
	return gfx.button(x, y, label, id, on ? INK : TEXT, on ? GOLD : BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "SUPER BARRICADE", GOLD, 3)
	// two walls, one slipping through the other
	for i in 0 ..< 22 {gfx.rect(60 + i * 8, 66, 8, 8, BLUE)}
	for i in 0 ..< 9 {gfx.rect(236 + i * 8, 74 + i * 8, 8, 8, BLUE)}
	for i in 0 ..< 18 {gfx.rect(308 + i * 8, 146, 8, 8, BLUE)}
	for i in 0 ..< 18 {gfx.rect(84 + i * 8, 146, 8, 8, RED)}
	for i in 0 ..< 9 {gfx.rect(228 + i * 8, 138 - i * 8, 8, 8, RED)}
	for i in 0 ..< 14 {gfx.rect(300 + i * 8, 66, 8, 8, RED)}
	lines := [?]string {
		"YOUR WALL GROWS AS YOU GO. DO NOT RUN INTO IT, OR INTO THE",
		"OTHER WALL, OR THE EDGE. THE FIRST TO CRASH LOSES THE ROUND,",
		"AND FIVE ROUNDS WIN.",
		"",
		"THERE ARE EIGHT WAYS TO GO. A DIAGONAL WALL IS NOT SOLID: THE",
		"OTHER DIAGONAL SLIPS RIGHT THROUGH IT.",
	}
	for l, i in lines {gfx.text(12, 172 + i * 14, l, TEXT)}
	gfx.text(60, 274, "PLAYERS", DIM)
	x := 150
	x += pick(x, 270, "ONE", ID_ONE, !app.two) + 8
	x += pick(x, 270, "TWO", ID_ONE + 1, app.two) + 8
	gfx.text(x + 6, 274, "(P)", DIM)
	x = 150
	if !app.two {
		gfx.text(60, 300, "COMPUTER", DIM)
		for l, i in LEVELS {x += pick(x, 296, l, ID_LEVEL + i, app.level == i) + 8}
		gfx.text(x + 6, 300, "(L)", DIM)
	}
	gfx.text(60, 326, "SPEED", DIM)
	x = 150
	for l, i in SPEEDS {x += pick(x, 322, l, ID_SPEED + i, app.speed == i) + 8}
	gfx.text(x + 6, 326, "(S)", DIM)
	gfx.button(W / 2 - 92, 356, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if t := app.tally[app.level]; !app.two && t != {} {
		gfx.text_c(W / 2, 400, fmt.tprintf("GAMES AGAINST %s: WON %d, LOST %d", LEVELS[app.level], t[0], t[1]), GOLD)
	}
	gfx.text_c(W / 2, 432, "AFTER \"SUPER BARRICADE\" BY PAUL JOHNSON", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, SEPTEMBER 1980).", DIM)
}
