#+build js
package main

// Tanks-a-Lot's page: the maze, two tanks, and buttons to hold: four, or two sets for two players. The shim does not
// say which finger moved, so a button is let go by where the finger leaves. Rules in ../game.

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

BG :: 0x10120c
DIM :: 0x8c9080
BTN :: 0x343c28
OFF :: 0x1c2016
INK :: 0x10120c
GROUND :: 0x4c4634
GROUND_2 :: 0x484230
BRICK :: 0x8c5038
BRICK_2 :: 0x6c3c2c

C :: 24
MX :: 4
MY :: 38
COLOR := [2]u32{0x70d070, 0xf09040}
SHADE := [2]u32{0x306830, 0x884818}
NAME := [4]string{"RECRUIT", "SERGEANT", "CAPTAIN", "A FRIEND"}
NOTE := [4]string{"SLOW TO THINK, AND CARELESS.", "KEEPS OUT OF YOUR LINE OF FIRE, MOSTLY.", "QUICK AND CAREFUL.", "TWO PLAYERS, AS IN THE MAGAZINE."}
LABEL := [4]string{"LEFT", "RIGHT", "GO", "FIRE"}

App :: struct {
	playing: bool,
	foe:     int,
	g:       game.Game,
	key:     [2][4]bool,
	finger:  [2][4]bool,
	tap:     [2][4]bool, // pressed since the last step, however short
	t, rest: f32,
	won:     [3]int,
	lost:    [3]int,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_FOE :: 10

main :: proc() {
	for i in 0 ..< 3 {app.won[i], app.lost[i] = stored(fmt.tprintf("won%d", i)), stored(fmt.tprintf("lost%d", i))}
}

play :: proc() {
	game.start(&app.g, game.Driver(app.foe), seed())
	app.playing, app.key, app.finger, app.tap = true, {}, {}, {}
	for f, i in ([4]f32{262, 262, 330, 392}) {gfx.tone(f, 90, .Square, 0.05, f32(i) * 110)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
	g := &app.g
	if app.playing && !g.over {
		hold: [2]game.Input
		for &h, i in hold {
			on: [4]bool
			for k in 0 ..< 4 {on[k] = app.key[i][k] || app.finger[i][k] || app.tap[i][k]}
			h = {on[0], on[1], on[2], on[3]}
			// a press waits until the tank is free to obey it
			for k in 0 ..< 3 {if g.tank[i].busy <= d {app.tap[i][k] = false}}
			if g.tank[i].reload <= d && !g.tank[i].shell.on || g.rest > 0 {app.tap[i][3] = false}
		}
		if g.rest > 0 {app.tap = {}}
		e := game.step(g, hold, d)
		if .Fire in e {gfx.noise(110, 0.12); gfx.tone(180, 70, .Square, 0.06)}
		if .Drive in e {gfx.tone(64, 90, .Saw, 0.025)}
		if .Turn in e {gfx.tone(90, 50, .Saw, 0.025)}
		if .Wall in e {gfx.noise(70, 0.06)}
		if .Hit in e {gfx.noise(700, 0.18); gfx.tone(g.struck == 1 ? 520 : 130, 260, .Square, 0.05, 80)}
		if .Over in e {
			app.rest = 1.2
			mine := g.tank[0].hits == game.HITS
			if app.foe < 3 {
				if mine {app.won[app.foe] += 1; keep(fmt.tprintf("won%d", app.foe), app.won[app.foe])} else {app.lost[app.foe] += 1; keep(fmt.tprintf("lost%d", app.foe), app.lost[app.foe])}
			}
			up := mine || app.foe == 3
			for i in 0 ..< 6 {gfx.tone(up ? 330 + f32(i) * 82 : 330 - f32(i) * 35, 140, .Square, 0.05, 300 + f32(i) * 130)}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

press :: proc(p, k: int, down: i32) {
	app.key[p][k] = down != 0
	if down == 1 {app.tap[p][k] = true}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	two := app.foe == 3 ? 1 : 0 // the right-hand keys belong to the second player if there is one
	switch c {
	case 'A':
		press(0, 0, down)
	case 'S':
		press(0, 1, down)
	case 'D':
		press(0, 2, down)
	case 'F':
		press(0, 3, down)
	case 'J', gfx.KEY_LEFT:
		press(two, 0, down)
	case 'K', gfx.KEY_RIGHT:
		press(two, 1, down)
	case 'L', gfx.KEY_UP:
		press(two, 2, down)
	case ';', ':':
		press(two, 3, down)
	case gfx.KEY_SPACE:
		press(0, 3, down)
	case gfx.KEY_ENTER:
		if app.playing && !app.g.over && two == 1 {press(1, 3, down)}
	}
	if down != 1 {return}
	switch c {
	case '1' ..= '4':
		if !app.playing {app.foe = c - '1'}
	case gfx.KEY_ENTER:
		if !app.playing || app.g.over && app.rest <= 0 {play()}
	case gfx.KEY_ESCAPE:
		app.playing = false
	}
}

// Where button k of player p is.
place :: proc(p, k: int) -> (x, y, w, h: int) {
	if app.foe < 3 {return 8 + k * 125, 364, 121, 84}
	return p * 260 + 4 + k * 62, 364, 59, 84
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if app.playing && !app.g.over {
		p, k := -1, -1
		for i in 0 ..< (app.foe == 3 ? 2 : 1) {
			for j in 0 ..< 4 {
				bx, by, bw, bh := place(i, j)
				if x >= f32(bx) - 2 && x < f32(bx + bw) + 2 && y >= f32(by) - 4 && y < f32(by + bh) + 4 {p, k = i, j}
			}
		}
		switch kind {
		case 0:
			if p >= 0 {app.finger[p][k], app.tap[p][k] = true, true; return}
		case 1:
			// a thumb that slides along the three driving buttons
			if p >= 0 && k < 3 && !app.finger[p][k] {
				for j in 0 ..< 3 {if app.finger[p][j] {app.finger[p][j], app.finger[p][k] = false, true; break}}
			}
			return
		case 2:
			if p >= 0 {app.finger[p][k] = false} else {app.finger = {}}
			return
		}
	}
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		if !app.playing || app.rest <= 0 {play()}
	case ID_MENU:
		app.playing = false
	case ID_FOE ..< ID_FOE + 4:
		app.foe = id - ID_FOE
	}
}

// ---- drawing ----

tank :: proc(x, y: f32, dir, who: int, k: f32 = 1) {
	// drawn facing up, then turned: (x, y, w, h) from the middle
	part :: proc(x, y: f32, dir: int, r: [4]f32, k: f32, col: u32) {
		a := r
		switch dir {
		case 1:
			a = {-r.y - r.w, r.x, r.w, r.z}
		case 2:
			a = {-r.x - r.z, -r.y - r.w, r.z, r.w}
		case 3:
			a = {r.y, -r.x - r.z, r.w, r.z}
		}
		gfx.rectf(x + a.x * k, y + a.y * k, a.z * k, a.w * k, col)
	}
	part(x, y, dir, {-10, -8, 5, 18}, k, SHADE[who])
	part(x, y, dir, {5, -8, 5, 18}, k, SHADE[who])
	for i in 0 ..< 4 {
		part(x, y, dir, {-10, -6 + f32(i) * 4, 5, 1}, k, 0x181810)
		part(x, y, dir, {5, -6 + f32(i) * 4, 5, 1}, k, 0x181810)
	}
	part(x, y, dir, {-5, -6, 10, 15}, k, COLOR[who])
	part(x, y, dir, {-3, -2, 6, 7}, k, SHADE[who])
	part(x, y, dir, {-1.5, -12, 3, 12}, k, 0xe8e8d8)
}

maze :: proc() {
	for r, y in game.MAZE {
		for x in 0 ..< game.W {
			px, py := MX + x * C, MY + y * C
			if r[x] != '#' {
				gfx.rect(px, py, C, C, (x + y) % 2 == 0 ? GROUND : GROUND_2)
				continue
			}
			gfx.rect(px, py, C, C, BRICK_2)
			for j in 0 ..< 3 {
				o := j % 2 * 6
				gfx.rect(px + (o == 0 ? 0 : 7), py + j * 8, o == 0 ? 11 : 10, 7, BRICK)
				gfx.rect(px + (o == 0 ? 12 : 18), py + j * 8, o == 0 ? 11 : 6, 7, BRICK)
				if o != 0 {gfx.rect(px, py + j * 8, 6, 7, BRICK)}
			}
		}
	}
}

center :: proc(p: [2]f32) -> (f32, f32) {return f32(MX) + (p.x + 0.5) * C, f32(MY) + (p.y + 0.5) * C}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {draw_title(); return}
	g := &app.g
	maze()
	for t, i in g.tank {
		a := [2]f32{f32(t.at.x), f32(t.at.y)}
		b := [2]f32{f32(t.from.x), f32(t.from.y)}
		x, y := center(a + (b - a) * t.slide)
		if !(g.struck == i && int(app.t * 10) % 2 == 0) {tank(x, y, t.dir, i)}
		if g.struck == i {
			r := (game.REST - max(g.rest, 0)) * 20 + 6
			for k in 0 ..< 10 {
				v := [2]f32{f32((k * 37) % 21 - 10), f32((k * 53) % 21 - 10)} / 10
				gfx.rectf(x + v.x * r - 2, y + v.y * r - 2, 5, 5, k % 2 == 0 ? GOLD : 0xf06030)
			}
		}
		if t.shell.on {
			dv := game.DIR[t.shell.dir]
			sx, sy := center({f32(t.shell.at.x), f32(t.shell.at.y)} + {f32(dv.x), f32(dv.y)} * t.shell.part)
			gfx.rectf(sx - 3, sy - 3, 6, 6, WHITE)
		}
	}
	two := app.foe == 3
	for i in 0 ..< 2 {
		n := two ? (i == 0 ? "PLAYER 1" : "PLAYER 2") : i == 0 ? "YOU" : NAME[app.foe]
		s := fmt.tprintf("%d", g.tank[i].hits)
		if i == 0 {
			gfx.text(46, 12, n, COLOR[0])
			gfx.text(8, 8, s, WHITE, 2)
		} else {
			gfx.text(W - 46 - gfx.text_width(n), 12, n, COLOR[1])
			gfx.text(W - 8 - gfx.text_width(s, 2), 8, s, WHITE, 2)
		}
	}
	gfx.text_c(W / 2, 12, g.over ? "" : g.rest > 0 ? "A HIT!" : "TEN HITS WIN", g.rest > 0 ? GOLD : DIM)
	if g.over {
		w := g.tank[0].hits == game.HITS ? 0 : 1
		gfx.text_c(W / 2, 366, two ? fmt.tprintf("PLAYER %d IS THE WINNER!", w + 1) : w == 0 ? "YOU ARE THE WINNER!" : fmt.tprintf("THE %s WINS", NAME[app.foe]), COLOR[w], 2)
		gfx.button(W / 2 - 108, 404, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	} else {
		for i in 0 ..< (two ? 2 : 1) {
			for k in 0 ..< 4 {
				x, y, w, h := place(i, k)
				on := app.key[i][k] || app.finger[i][k]
				gfx.rect(x, y, w, h, on ? (two ? COLOR[i] : GOLD) : BTN)
				gfx.text_c(x + w / 2, y + h / 2 - 4, LABEL[k], on ? INK : two ? COLOR[i] : TEXT)
			}
		}
		gfx.text(8, 460, two ? "A S D F, AND J K L ; (OR ARROWS AND ENTER)." : "ARROWS TURN AND DRIVE, SPACE FIRES. OR A S D F.", DIM)
	}
	gfx.button(W - 56, 456, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "TANKS-A-LOT", GOLD, 5)
	gfx.rect(0, 74, W, 90, GROUND)
	for x in 0 ..< 22 {gfx.rect(x * 24, 74, 23, 7, BRICK); gfx.rect(x * 24 - 12, 157, 23, 7, BRICK)}
	x := f32(int(app.t * 60) % 700)
	tank(110, 120, 1, 0, 2.4)
	tank(402, 120, 3, 1, 2.4)
	if x < 250 {gfx.rectf(142 + x, 117, 7, 7, WHITE)}
	lines := [?]string {
		"YOUR ENEMY IS SOMEWHERE IN THE MAZE, AND SO ARE YOU. TURN",
		"LEFT, TURN RIGHT, DRIVE FORWARD, FIRE: A SHELL FLIES UNTIL IT",
		"MEETS A WALL OR A TANK, AND YOU HAVE ONE IN THE AIR AT A TIME.",
		"A HIT SENDS BOTH TANKS HOME. TEN HITS WIN.",
	}
	for l, i in lines {gfx.text(6, 184 + i * 15, l, TEXT)}
	choices(30, 264, NAME[:], app.foe, ID_FOE)
	gfx.text(30, 286, NOTE[app.foe], DIM)
	gfx.button(W / 2 - 100, 316, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.foe < 3 && app.won[app.foe] + app.lost[app.foe] > 0 {gfx.text_c(W / 2, 364, fmt.tprintf("WON %d, LOST %d", app.won[app.foe], app.lost[app.foe]), GOLD)}
	credit("AFTER \"TANKS-A-LOT\" BY MARK KOENIG", "(SOFTSIDE, FEBRUARY 1981).")
}
