#+build js
package main

// Score 4's page: a bouncing ball and one button. Rules in ../game.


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

BG :: 0x101424
DIM :: 0x8088a8
BTN :: 0x28345c
OFF :: 0x181c30
INK :: 0x101424
CELL :: 0x1c2440
KEPT :: 0x38b0a0
BALL :: 0xffffff

S :: 72
GX :: 24
GY :: 84

App :: struct {
	playing: bool,
	speed:   int,
	g:       game.Game,
	t, tick: f32,
	fall:    f32, // the ball on its way in
	rest:    f32,
	flash:   f32,
	new:     [12]bool,
	best:    [10]int,
	record:  bool,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_HIT :: 3
ID_SPEED :: 10

main :: proc() {
	app.speed = 5
	for i in 0 ..< 10 {app.best[i] = stored(fmt.tprintf("best%d", i))}
}

period :: proc() -> f32 {return 0.18 + 0.05 * f32(app.speed)}

play :: proc() {
	game.start(&app.g, seed())
	app.playing, app.record, app.rest, app.flash, app.new = true, false, 0.3, 0, {}
	for f, i in ([3]f32{440, 554, 659}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 90)}
}

press :: proc() {
	g := &app.g
	if app.rest > 0 || app.fall > 0 {return}
	switch g.phase {
	case .Wait:
		game.drop(g)
		app.fall, app.tick, app.flash, app.new = 0.35, 0, 0, {}
		for i in 0 ..< 5 {gfx.tone(900 - f32(i) * 90, 50, .Triangle, 0.07, f32(i) * 60)}
	case .Bounce:
		before := g.kept
		game.stop(g)
		for l in 0 ..< 12 {app.new[l] = game.made(&g.kept, l) && !game.made(&before, l)}
		settled()
	case .Over:
	}
}

settled :: proc() {
	g := &app.g
	app.rest = 0.35
	if g.last == .Kept {
		if g.gained > 0 {
			app.flash = 1.6
			for i in 0 ..< 3 + g.gained {gfx.tone(523 * (1 + 0.25 * f32(i % 4)), 90, .Square, 0.06, f32(i) * 80)}
		} else {gfx.tone(660, 120, .Triangle, 0.1)}
	} else {for i in 0 ..< 4 {gfx.tone(180 - f32(i) * 20, 90, .Saw, 0.05, f32(i) * 90)}}
	if g.phase == .Over {
		app.rest = 0.9
		n := g.score + game.bonus(g)
		if n > app.best[app.speed] {
			app.best[app.speed], app.record = n, true
			keep(fmt.tprintf("best%d", app.speed), n)
		}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	app.flash = max(app.flash - d, 0)
	if app.playing && app.g.phase == .Bounce {
		if app.fall > 0 {app.fall -= d} else {
			app.tick += d
			if app.tick >= period() {
				app.tick -= period()
				game.bounce(&app.g)
				if app.g.phase == .Bounce {gfx.tone(300 + f32(app.g.at) * 25, 40, .Square, 0.04)} else {settled()}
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
	defer free_all(context.temp_allocator)
	if down != 1 {return}
	c := int(code)
	switch c {
	case '0' ..= '9':
		if !app.playing {app.speed = c - '0'}
	case gfx.KEY_ENTER, gfx.KEY_SPACE:
		if !app.playing || app.g.phase == .Over && app.rest <= 0 {play()} else {press()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_HIT:
		press()
	case ID_SPEED ..< ID_SPEED + 10:
		app.speed = id - ID_SPEED
	}
}

// ---- drawing ----

grid :: proc(x0, y0, s: int, g: ^game.Game) {
	for c in 0 ..< 16 {
		x, y := x0 + c % 4 * s, y0 + c / 4 * s
		lit := false
		if app.flash > 0 && int(app.flash * 8) % 2 == 0 {
			for l in 0 ..< 12 {if app.new[l] {for k in game.LINES[l] {if k == c {lit = true}}}}
		}
		gfx.rect(x + 1, y + 1, s - 2, s - 2, lit ? GOLD : g.kept[c] ? KEPT : CELL)
		if g.kept[c] {gfx.rect(x + 5, y + 5, s - 10, s - 10, lit ? 0xffe8a0 : 0x60d8c8)} else {gfx.text(x + 5, y + 5, fmt.tprintf("%d", c + 1), DIM)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	gfx.text(GX, 14, "SCORE", DIM)
	gfx.text(GX, 28, fmt.tprintf("%d", g.score), WHITE, 3)
	s := fmt.tprintf("%d", g.shots)
	gfx.text(GX + 4 * S - 40, 14, "SHOTS", DIM)
	gfx.text(GX + 4 * S - gfx.text_width(s, 3), 28, s, GOLD, 3)
	gfx.rect(GX - 6, GY - 6, 4, 4 * S + 12, DIM)
	gfx.rect(GX + 4 * S + 2, GY - 6, 4, 4 * S + 12, DIM)
	gfx.rect(GX - 6, GY + 4 * S + 2, 4 * S + 12, 4, DIM)
	grid(GX, GY, S, g)
	if g.phase == .Bounce {
		x, y := GX + g.at % 4 * S + 16, GY + g.at / 4 * S + 16
		y -= int(max(app.fall, 0) / 0.35 * 100)
		on := g.kept[g.at] && app.fall <= 0
		gfx.rect(x, y, S - 32, S - 32, on ? 0xff6078 : BALL)
		gfx.rect(x + 6, y + 6, S - 44, S - 44, on ? 0xffa0b0 : 0xd0d8f0)
	}
	// what scores
	px := GX + 4 * S + 24
	gfx.text(px, GY, "FOUR IN A LINE", TEXT)
	gfx.text(px, GY + 14, "1 POINT", GOLD)
	gfx.text(px, GY + 40, "THE CORNERS", TEXT)
	gfx.text(px, GY + 54, "3 POINTS", GOLD)
	gfx.text(px, GY + 80, "THE MIDDLE", TEXT)
	gfx.text(px, GY + 94, "3 POINTS", GOLD)
	gfx.text(px, GY + 120, "FULL GRID", TEXT)
	gfx.text(px, GY + 134, "1 A SHOT LEFT", GOLD)
	gfx.text(px, GY + 180, fmt.tprintf("SPEED %d", app.speed), DIM)
	if app.best[app.speed] > 0 {gfx.text(px, GY + 194, fmt.tprintf("BEST %d", app.best[app.speed]), DIM)}
	if g.phase == .Over {
		n := g.score + game.bonus(g)
		gfx.text_c(W / 2, 390, g.score == game.FULL ? fmt.tprintf("A FULL GRID! 16 AND %d FOR SHOTS LEFT: %d", g.shots, n) : fmt.tprintf("NO SHOTS LEFT. YOU SCORED %d.", n), WHITE)
		if app.record {gfx.text_c(W / 2, 404, "YOUR BEST AT THIS SPEED!", GOLD)}
		gfx.button(W / 2 - 108, 420, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		word := "DROP THE BALL, THEN STOP IT ON AN EMPTY PLACE."
		switch g.last {
		case .None:
			if g.phase == .Bounce {word = "STOP IT ON AN EMPTY PLACE!"}
		case .Kept:
			word = g.gained > 0 ? fmt.tprintf("%d MORE POINT%s!", g.gained, g.gained > 1 ? "S" : "") : "KEPT."
		case .Taken:
			word = "THAT PLACE WAS TAKEN. THE SHOT IS LOST."
		case .Gone:
			word = "TWENTY BOUNCES, AND IT IS GONE."
		}
		gfx.text_c(GX + 2 * S, 386, word, g.gained > 0 && g.last == .Kept ? GOLD : TEXT)
		big(GX - 6, 402, W - 2 * GX + 12, 48, g.phase == .Bounce ? "STOP (SPACE)" : "DROP (SPACE)", ID_HIT, true, INK, g.phase == .Bounce ? 0xff6078 : KEPT)
		gfx.zone(GX, GY, 4 * S, 4 * S, ID_HIT)
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "SCORE 4", GOLD, 5)
	show: game.Game
	for c in ([7]int{0, 3, 5, 6, 9, 12, 15}) {show.kept[c] = true}
	app.flash = 0
	grid(W / 2 - 56, 76, 28, &show)
	path := [6]int{1, 2, 6, 10, 11, 7}
	c := path[int(app.t * 2.5) % 6]
	gfx.rect(W / 2 - 56 + c % 4 * 28 + 7, 76 + c / 4 * 28 + 7, 14, 14, BALL)
	lines := [?]string {
		"A BALL BOUNCES DOWN THROUGH A GRID OF SIXTEEN PLACES. STOP IT",
		"ON AN EMPTY ONE TO KEEP THE PLACE. STOP IT ON A TAKEN ONE, OR",
		"LET IT BOUNCE TWENTY TIMES, AND THE SHOT IS LOST.",
		"",
		"A LINE OF FOUR ANY WAY SCORES 1, THE FOUR CORNERS 3 AND THE",
		"MIDDLE FOUR 3. YOU HAVE NINETEEN SHOTS, AND A SHOT YOU DO NOT",
		"NEED IS WORTH A POINT: 19 IS THE BEST THERE IS.",
	}
	for l, i in lines {gfx.text(8, 204 + i * 14, l, TEXT)}
	gfx.text(24, 318, "SPEED", DIM)
	x := 76
	for i in 0 ..< 10 {x += gfx.button(x, 314, fmt.tprintf("%d", i), ID_SPEED + i, i == app.speed ? INK : TEXT, i == app.speed ? GOLD : BTN, 2) + 8}
	gfx.text(76, 346, "0 IS FAST, 9 IS SLOW.", DIM)
	gfx.button(W / 2 - 100, 368, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.best[app.speed] > 0 {gfx.text_c(W / 2, 406, fmt.tprintf("YOUR BEST AT THIS SPEED: %d", app.best[app.speed]), GOLD)}
	credit("AFTER \"SCORE 4\" BY STEPHEN MILLIKEN", "(SOFTSIDE, MARCH 1981).")
}
