#+build js
package main

// ICBM's page: the listing's radar map and its table of miles and percentages, with a second view from the
// side for the height. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x040a08
SCOPE :: 0x081a12
GRID :: 0x14402c
TEXT :: 0xd8f0e0
DIM :: 0x6a9a80
GREEN :: 0x6af08a
RED :: 0xf0604a
GOLD :: 0xf4c542
BTN :: 0x10301e
INK :: 0x040a08

MX :: 8 // the map
MY :: 28
MW :: 270
MH :: 258
SX :: 292 // the side view
SW :: 212

CLASSES := [game.Class]string{.Base = "BASE", .Towns = "TOWNS", .Weavers = "WEAVERS"}
ABOUT := [game.Class]string {
	.Base = "AS PRINTED: IT IS COMING FOR YOU, AND IT WAITS FOR YOUR LAUNCH.",
	.Towns = "IT IS MEANT FOR ONE OF THREE TOWNS. HEAD IT OFF. NO WAITING.",
	.Weavers = "FASTER, AND EACH OF THEM CHANGES ITS MIND ONCE.",
}

TRAIL :: 80

App :: struct {
	playing: bool,
	g:       game.Game,
	class:   game.Class,
	best:    [game.Class]int,
	clock:   f32, // until the next scan
	hold:    f32, // showing a hit or a dud
	was:     game.Vec, // for flying smoothly between scans
	sam_was: game.Vec,
	trail:   [TRAIL]game.Vec,
	strail:  [TRAIL]game.Vec,
	nt, ns:  int,
	press:   int, // a steering button held down
	press_t: f32,
	paused:  bool,
	record:  bool,
	t:       f32,
}

app: App

SCAN :: 0.75

ID_CLASS :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_FIRE :: 12
ID_GIVE :: 13
ID_PAUSE :: 14
ID_STEER :: 20 // bearing -10 -1 +1 +10, climb -10 -1 +1 +10
STEPS := [4]int{-10, -1, 1, 10}

main :: proc() {
	buf: [16]u8
	for c in game.Class {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(c)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[c] = n}
		}
	}
}

play :: proc() {
	game.start(&app.g, app.class, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record, app.paused = true, false, false
	fresh()
	siren()
}

siren :: proc() {
	for i in 0 ..< 3 {
		gfx.tone(520, 160, .Saw, 0.03, f32(i) * 330)
		gfx.tone(690, 160, .Saw, 0.03, f32(i) * 330 + 165)
	}
}

fresh :: proc() {
	app.clock = SCAN
	app.nt, app.ns = 0, 0
	app.was, app.sam_was = app.g.foe, app.g.sam
}

launch :: proc() {
	if app.paused {return}
	if game.launch(&app.g) {
		app.ns = 0
		app.sam_was = app.g.sam
		gfx.noise(700, 0.12)
		gfx.tone(90, 500, .Saw, 0.06)
	}
}

give_up :: proc() {
	if !app.paused && game.give_up(&app.g) {
		app.ns = 0
		gfx.noise(200, 0.08)
	}
}

steer :: proc(turn, climb: int) {
	if app.paused {return}
	game.steer(&app.g, turn, climb)
}

press :: proc(i: int) {
	if i < 4 {steer(STEPS[i], 0)} else {steer(0, STEPS[i - 4])}
	gfx.tone(900, 15, .Triangle, 0.04)
}

over :: proc() -> bool {return app.g.state == .Lost || app.g.state == .Done}

scan :: proc() {
	g := &app.g
	if g.state == .Ready && g.class == .Base && !g.up {return}
	app.was, app.sam_was = g.foe, g.sam
	if app.nt < TRAIL {app.trail[app.nt] = g.foe; app.nt += 1}
	if g.up && app.ns < TRAIL {app.strail[app.ns] = g.sam; app.ns += 1}
	game.scan(g)
	gfx.tone(1200, 20, .Triangle, 0.04)
	#partial switch g.state {
	case .Hit:
		app.hold = 2.2
		gfx.noise(600, 0.16)
		for f, i in ([3]f32{523, 659, 784}) {gfx.tone(f, 120, .Square, 0.04, 500 + f32(i) * 120)}
	case .Dud:
		app.hold = 2.2
		gfx.noise(300, 0.12)
		gfx.tone(160, 400, .Saw, 0.05, 400)
	case .Lost:
		app.hold = 0
		gfx.noise(1600, 0.2)
		gfx.tone(60, 1400, .Saw, 0.08)
		save()
	}
}

save :: proc() {
	g := &app.g
	if g.points > app.best[g.class] {
		app.best[g.class] = g.points
		app.record = true
		gfx.store_set(fmt.tprintf("best%d", int(g.class)), fmt.tprintf("%d", g.points))
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.playing && !app.paused {
		if app.press > 0 {
			app.press_t -= d
			if app.press_t <= 0 {
				app.press_t = 0.07
				press(app.press - 1)
			}
		}
		#partial switch g.state {
		case .Ready, .Flying:
			app.clock -= d
			if app.clock <= 0 {
				app.clock += SCAN
				scan()
			}
		case .Hit, .Dud:
			app.hold -= d
			if app.hold <= 0 {
				hit := g.state == .Hit
				game.carry_on(g)
				if g.state == .Done {
					save()
					for f, i in ([4]f32{523, 659, 784, 1047}) {gfx.tone(f, 160, .Square, 0.05, f32(i) * 150)}
				} else if hit {
					fresh()
					siren()
				} else {
					app.ns = 0
					app.clock = SCAN
					app.was, app.sam_was = g.foe, g.sam
				}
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
	if app.playing && !over() {
		switch c {
		case gfx.KEY_LEFT:
			steer(-1, 0)
		case gfx.KEY_RIGHT:
			steer(1, 0)
		case gfx.KEY_UP:
			steer(0, 1)
		case gfx.KEY_DOWN:
			steer(0, -1)
		}
		if down != 1 {return}
		switch c {
		case 'A':
			steer(-10, 0)
		case 'D':
			steer(10, 0)
		case 'W':
			steer(0, 10)
		case 'S':
			steer(0, -10)
		case gfx.KEY_SPACE, gfx.KEY_ENTER:
			launch()
		case 'X':
			give_up()
		case 'P':
			app.paused = !app.paused
		case gfx.KEY_ESCAPE:
			app.playing = false
		}
		return
	}
	if down != 1 {return}
	switch c {
	case '1' ..= '3':
		if !app.playing {app.class = game.Class(c - '1')}
	case gfx.KEY_ENTER:
		play()
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.press = 0}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_CLASS && id < ID_CLASS + 3:
		app.class = game.Class(id - ID_CLASS)
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.playing = false
	case id == ID_FIRE:
		launch()
	case id == ID_GIVE:
		give_up()
	case id == ID_PAUSE:
		app.paused = !app.paused
	case id >= ID_STEER && id < ID_STEER + 8:
		press(id - ID_STEER)
		app.press, app.press_t = id - ID_STEER + 1, 0.4
	}
}

// ---- drawing ----

// Places on the map; the base sits in the corner the missile is not in.
map_at :: proc(v: game.Vec) -> (x, y: int) {
	fx, fy := v.x / game.EAST * (MW - 24), v.y / game.NORTH * (MH - 24)
	x = app.g.east ? MX + 12 + int(fx) : MX + MW - 12 - int(fx)
	y = app.g.north ? MY + MH - 12 - int(fy) : MY + 12 + int(fy)
	return
}

side_at :: proc(v: game.Vec) -> (x, y: int) {
	ground := math.sqrt(v.x * v.x + v.y * v.y)
	return SX + 10 + int(ground / 130 * (SW - 20)), MY + MH - 12 - int(v.z / 145 * (MH - 24))
}

dot :: proc(x, y, r: int, col: u32, x0, w: int) {
	if x - r < x0 || x + r > x0 + w || y - r < MY || y + r > MY + MH {return}
	gfx.rect(x - r, y - r, 2 * r, 2 * r, col)
}

ray :: proc(at: proc(v: game.Vec) -> (int, int), x0, w: int) {
	h := game.heading(&app.g)
	from := app.g.up ? app.g.sam : game.Vec{}
	for k in 1 ..= 9 {
		x, y := at(from + h * f64(k) * 2.4)
		dot(x, y, 1, GREEN, x0, w)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	flying := g.state == .Ready || g.state == .Flying
	k := g.state == .Flying ? f64(clamp(1 - app.clock / SCAN, 0, 1)) : 1
	foe := app.was + (g.foe - app.was) * k
	sam := app.sam_was + (g.sam - app.sam_was) * k
	gfx.text(8, 10, fmt.tprintf("%s: MISSILE %d OF %d", CLASSES[g.class], min(g.stopped + (g.state == .Hit || g.state == .Done ? 0 : 1), game.WATCH), game.WATCH), GOLD)
	pt := fmt.tprintf("POINTS %d", g.points)
	gfx.text(W - 8 - gfx.text_width(pt), 10, pt, TEXT)

	gfx.rect(MX, MY, MW, MH, SCOPE)
	gfx.rect(SX, MY, SW, MH, SCOPE)
	for i in 1 ..= 4 {
		x, y := map_at({f64(i) * 20, f64(i) * 20, 0})
		gfx.rect(x, MY, 1, MH, GRID)
		gfx.rect(MX, y, MW, 1, GRID)
	}
	for i in 1 ..= 5 {
		_, y := side_at({0, 0, f64(i) * 25})
		gfx.rect(SX, y, SW, 1, GRID)
	}
	gfx.frame(MX, MY, MW, MH, DIM)
	gfx.frame(SX, MY, SW, MH, DIM)
	gfx.text(MX + (g.east ? MW - 76 : 6), MY + (g.north ? 6 : MH - 14), fmt.tprintf("%s%s", g.north ? "NORTH" : "SOUTH", g.east ? "EAST" : "WEST"), DIM)
	gfx.text(SX + 6, MY + 6, "FROM THE SIDE", DIM)
	bx, by := map_at({})
	gfx.rect(bx - 5, by - 5, 10, 10, GOLD)
	gfx.rect(SX, MY + MH - 12, SW, 2, DIM)
	ex, _ := side_at({})
	gfx.rect(ex - 4, MY + MH - 19, 8, 8, GOLD)
	if g.class != .Base {
		for t, i in g.towns {
			x, y := map_at({t.x, t.y, 0})
			lit := g.state == .Lost && g.aim == i
			gfx.rect(x - 4, y - 2, 8, 6, lit ? RED : 0x8ab4d8)
			gfx.rect(x - 2, y - 5, 3, 4, lit ? RED : 0x8ab4d8)
		}
	}
	for v in app.trail[:app.nt] {
		x, y := map_at(v)
		dot(x, y, 1, 0x8a3428, MX, MW)
		x, y = side_at(v)
		dot(x, y, 1, 0x8a3428, SX, SW)
	}
	for v in app.strail[:app.ns] {
		x, y := map_at(v)
		dot(x, y, 1, 0x347a48, MX, MW)
		x, y = side_at(v)
		dot(x, y, 1, 0x347a48, SX, SW)
	}
	boom := g.state == .Hit || g.state == .Dud || g.state == .Lost
	for view in 0 ..< 2 {
		at := view == 0 ? map_at : side_at
		x0, w := view == 0 ? MX : SX, view == 0 ? MW : SW
		x, y := at(foe)
		if boom {
			r := 4 + int(app.t * 20) % 9
			dot(x, y, r, g.state == .Lost ? RED : GOLD, x0, w)
			dot(x, y, r / 2, 0xffffff, x0, w)
		} else {dot(x, y, 4, int(app.t * 5) % 2 == 0 ? RED : 0xffa090, x0, w)}
		if g.up {
			x, y = at(sam)
			dot(x, y, 3, GREEN, x0, w)
		}
		if flying {ray(at, x0, w)}
	}

	if over() {
		draw_over()
		return
	}
	// the listing's table
	y := 294
	p := game.percent(g)
	cols := [4]int{8, 104, 184, 264}
	heads := [4]string{"MILES", "MISSILE", "YOURS", "OF IT"}
	for h, i in heads {gfx.text(cols[i], y, h, DIM)}
	names := [3]string{g.east ? "EAST" : "WEST", g.north ? "NORTH" : "SOUTH", "UP"}
	for r in 0 ..< 3 {
		yy := y + 13 + r * 13
		gfx.text(cols[0], yy, names[r], DIM)
		gfx.text(cols[1], yy, fmt.tprintf("%.1f", g.foe[r]), RED)
		gfx.text(cols[2], yy, g.up ? fmt.tprintf("%.1f", g.sam[r]) : "-", GREEN)
		gfx.text(cols[3], yy, g.up ? fmt.tprintf("%d%%", p[r]) : "-", TEXT)
	}
	gfx.text(336, y, "APART", DIM)
	gfx.text(336, y + 14, g.up ? fmt.tprintf("%.1f", game.apart(g)) : "-", GOLD, 2)
	gfx.text(336, y + 38, fmt.tprintf("LAUNCHED %d", g.used), DIM)

	#partial switch g.state {
	case .Hit:
		gfx.text_c(W / 2, 372, "MISSILE DESTROYED", GREEN, 2)
		gfx.text_c(W / 2, 400, fmt.tprintf("MET %d MILES OUT: %d POINTS", g.gained, g.gained), TEXT)
		return
	case .Dud:
		gfx.text_c(W / 2, 372, "IT IS STILL COMING!", RED, 2)
		gfx.text_c(W / 2, 400, "YOURS WENT OFF, BUT DID NOT STOP IT. LAUNCH ANOTHER.", TEXT)
		return
	}
	// steering
	dials := [2]string{"BEARING", "CLIMB"}
	for i in 0 ..< 2 {
		x := 8 + i * 252
		yy := 356
		gfx.text(x, yy, dials[i], DIM)
		v := i == 0 ? fmt.tprintf("%d", g.bearing) : fmt.tprintf("%d", g.climb)
		gfx.text(x + 72, yy - 4, v, GREEN, 2)
		for s, j in STEPS {
			bb := x + j * 61
			gfx.rect(bb, yy + 18, 55, 30, BTN)
			gfx.frame(bb, yy + 18, 55, 30, GREEN)
			gfx.text_c(bb + 27, yy + 29, fmt.tprintf("%s%d", s > 0 ? "+" : "", s), TEXT)
			gfx.zone(bb, yy + 18, 58, 32, ID_STEER + i * 4 + j)
		}
	}
	if g.up {
		gfx.button(8, 418, "X: GIVE IT UP", ID_GIVE, TEXT, BTN)
	} else {
		gfx.button(8, 414, "LAUNCH (SPACE)", ID_FIRE, INK, GOLD, 2)
	}
	if g.state == .Ready && g.class == .Base {gfx.text(262, 420, "IT WAITS FOR YOUR LAUNCH", DIM)}
	gfx.text(8, 454, "ARROWS STEER; W A S D BY TENS", DIM)
	if app.paused {
		gfx.rect(120, 120, 272, 60, INK)
		gfx.frame(120, 120, 272, 60, GOLD)
		gfx.text_c(W / 2, 142, "PAUSED", GOLD, 2)
	}
	gfx.button(W - 150, 450, app.paused ? "P: GO ON" : "P: PAUSE", ID_PAUSE, TEXT, BTN)
	gfx.button(W - 56, 450, "MENU", ID_MENU, TEXT, BTN)
}

draw_over :: proc() {
	g := &app.g
	won := g.state == .Done
	gfx.text_c(W / 2, 302, won ? "THE WATCH IS OVER" : g.aim < 0 ? "THE BASE IS GONE" : "THE TOWN IS GONE", won ? GREEN : RED, 2)
	gfx.text_c(W / 2, 330, won ? "TEN CAME, AND NONE GOT THROUGH." : fmt.tprintf("YOU STOPPED %d OF THEM.", g.stopped), TEXT)
	gfx.text_c(W / 2, 348, fmt.tprintf("%d POINTS", g.points), GOLD, 2)
	gfx.text_c(W / 2, 372, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d", app.best[g.class]), app.record ? GREEN : DIM)
	gfx.button(W / 2 - 104, 396, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 450, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "ICBM", GOLD, 5)
	lines := [?]string {
		"RED ALERT! YOU ARE AT THE RADAR, AND A MISSILE IS ON ITS WAY.",
		"SEND ONE OF YOURS TO MEET IT: SET ITS COMPASS BEARING AND ITS",
		"ANGLE OF CLIMB, AND CORRECT THEM AS THE RADAR SCANS. COME",
		"WITHIN A MILE AND A HALF AND IT GOES OFF, WHICH WORKS FOUR",
		"TIMES IN FIVE. YOURS IS A QUARTER FASTER, SO YOU CAN TURN AND",
		"CHASE.",
		"",
		"WHEN ALL THREE PERCENTAGES AGREE, YOU ARE RIGHT IN ITS WAY.",
		"THE FARTHER OUT YOU MEET IT, THE MORE POINTS. TEN TO A WATCH.",
	}
	for l, i in lines {gfx.text(8, 84 + i * 15, l, l[:min(4, len(l))] == "WHEN" ? GREEN : TEXT)}
	x := 8
	for c in game.Class {
		on := app.class == c
		x += gfx.button(x, 236, fmt.tprintf("%d %s", int(c) + 1, CLASSES[c]), ID_CLASS + int(c), on ? INK : TEXT, on ? GOLD : BTN) + 14
	}
	gfx.text(8, 262, ABOUT[app.class], DIM)
	if app.best[app.class] > 0 {gfx.text(8, 280, fmt.tprintf("YOUR BEST: %d POINTS", app.best[app.class]), GREEN)}
	gfx.button(W / 2 - 96, 316, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 380, "ARROWS STEER, SPACE LAUNCHES, OR USE THE BUTTONS.", DIM)
	gfx.text_c(W / 2, 432, "AFTER \"I.C.B.M.\" BY ROD FITZGERALD", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, APRIL 1980).", DIM)
}
