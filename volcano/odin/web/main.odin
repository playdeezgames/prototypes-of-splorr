#+build js
package main

// Volcano's page: a picture, a few lines and a choice. Story and rules in ../game.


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

BG :: 0x14100e
DIM :: 0x988878
BTN :: 0x4a3024
OFF :: 0x241a16
INK :: 0x14100e
RED :: 0xff7050

PH :: 186 // the picture's height

Page :: enum {Title, Facts, Story}

App :: struct {
	page:   Page,
	fact:   int,
	g:      game.Game,
	t:      f32,
	rest:   f32,
	best:   int, // fewest wrong turns, plus one
	record: bool,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_GO :: 3
ID_BACK :: 4
ID_FACTS :: 5
ID_CHOICE :: 10

main :: proc() {app.best = stored("best")}

play :: proc() {
	game.start(&app.g)
	app.page, app.rest, app.record = .Story, 0.3, false
	rumble()
}

rumble :: proc() {
	gfx.noise(900, 0.14)
	for i in 0 ..< 5 {gfx.tone(60 - f32(i) * 6, 220, .Saw, 0.07, f32(i) * 170)}
}

choose :: proc(i: int) {
	g := &app.g
	if app.rest > 0 || !game.choose(g, i) {return}
	app.rest = 0.35
	if g.phase == .Wrong {for k in 0 ..< 4 {gfx.tone(220 - f32(k) * 35, 200, .Triangle, 0.09, f32(k) * 180)}} else {for k in 0 ..< 3 {gfx.tone(392 + f32(k) * 98, 110, .Triangle, 0.09, f32(k) * 100)}}
}

go_on :: proc() {
	g := &app.g
	if app.rest > 0 || !game.go_on(g) {return}
	app.rest = 0.3
	if g.phase == .Saved {
		if app.best == 0 || g.wrong + 1 < app.best {
			app.record = app.best > 0 || g.wrong == 0
			app.best = g.wrong + 1
			keep("best", app.best)
		}
		for i in 0 ..< 12 {gfx.noise(50, 0.1, f32(i) * 90)}
		for f, i in ([5]f32{392, 523, 659, 523, 784}) {gfx.tone(f, 180, .Triangle, 0.09, 1100 + f32(i) * 150)}
	} else if g.scene == 3 {rumble()} else {gfx.tone(330, 80, .Triangle, 0.06)}
}

facts :: proc() {
	if app.page == .Title {app.page, app.fact = .Facts, 0} else if app.fact == 2 {app.page = .Title} else {app.fact += 1}
	gfx.tone(330, 60, .Triangle, 0.06)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.rest = max(app.rest - d, 0)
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
	g := &app.g
	switch app.page {
	case .Title:
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		case 'F':
			facts()
		}
	case .Facts:
		switch c {
		case gfx.KEY_ENTER, gfx.KEY_SPACE, 'F':
			facts()
		case gfx.KEY_ESCAPE:
			app.page = .Title
		}
	case .Story:
		switch c {
		case '1' ..= '5':
			choose(c - '1')
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			#partial switch g.phase {
			case .Right:
				go_on()
			case .Wrong:
				if app.rest <= 0 {game.back(g); app.rest = 0.2}
			case .Saved:
				if app.rest <= 0 {play()}
			}
		case gfx.KEY_ESCAPE:
			app.page = .Title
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
		if app.rest <= 0 {play()}
	case ID_MENU:
		app.page = .Title
	case ID_GO:
		go_on()
	case ID_BACK:
		if app.rest <= 0 {game.back(&app.g); app.rest = 0.2}
	case ID_FACTS:
		facts()
	case ID_CHOICE ..< ID_CHOICE + 5:
		choose(id - ID_CHOICE)
	}
}

// ---- pictures, 512 by 186 ----

noise_at :: proc(a, b: int) -> int {
	h := u32(a * 374761393 + b * 668265263)
	h = (h ~ (h >> 13)) * 1274126177
	return int((h ~ (h >> 16)) & 0xffff)
}

sky :: proc(top, low: [3]f32, y1 := PH) {
	for i in 0 ..< 12 {
		k := f32(i) / 11
		c := top + (low - top) * k
		gfx.rect(0, i * y1 / 12, W, y1 / 12 + 1, u32(c.r) << 16 | u32(c.g) << 8 | u32(c.b))
	}
}

// A broken cone with its top blown off.
mountain :: proc(cx, base, high, half: int, col, snow: u32) {
	for y := 0; y < high; y += 4 {
		w := half * (y + 34) / (high + 34)
		j := noise_at(y, 1) % 7
		gfx.rect(cx - w - j, base - high + y, 2 * w + j + noise_at(y, 2) % 7, 4, col)
		if y < high / 3 {
			for k in 0 ..< 5 {
				x := cx - w + (2 * w) * k / 5
				gfx.rect(x, base - high + y, max(2 * w / 5 - y / 2 - noise_at(y, k) % 6, 0), 4, snow)
			}
		}
	}
}

plume :: proc(cx, base: int, lean, size: f32) {
	for i in 0 ..< 46 {
		k := f32(i) / 46
		r := int((10 + 46 * k + f32(noise_at(i, 5) % 14)) * size)
		x := f32(cx) + lean * k * k * 160 + f32(noise_at(i, 6) % 40 - 20) * (0.3 + k) + 3 * wave(app.t * 0.8 + f32(i))
		y := f32(base) - k * 150 * size
		s := u32(0x24 + noise_at(i, 7) % 40)
		gfx.rect(int(x) - r / 2, int(y) - r / 2, r, r * 3 / 4, s << 16 | (s - 4) << 8 | (s - 6))
	}
}

wave :: proc(x: f32) -> f32 { // a triangle wave, -1 to 1
	k := x - f32(int(x))
	return k < 0.5 ? k * 4 - 1 : 3 - k * 4
}

fir :: proc(x, y, h: int, col: u32) {
	gfx.rect(x - 1, y - h / 5, 3, h / 5, 0x3a2618)
	for i in 0 ..< h / 4 {
		w := (i % 3 + 1) * 2 + i * h / 60 / 2
		gfx.rect(x - w, y - h + i * 4 - h / 6, 2 * w + 1, 4, col)
	}
}

trunk :: proc(x, y, l: int, up: f32, col: u32 = 0x5a3c26) {
	for i := 0; i < l; i += 6 {gfx.rect(x + i, y - int(f32(i) * up), 7, 9, col); gfx.rect(x + i, y - int(f32(i) * up), 7, 2, 0x7c5636)}
	for i := 12; i < l; i += 22 {gfx.rect(x + i, y - int(f32(i) * up) - 8, 2, 8, 0x3a4a2a)}
}

person :: proc(x, y: int, col: u32 = 0xc84838, up := false) {
	gfx.rect(x + 2, y - 20, 6, 6, 0xe0b090)
	gfx.rect(x + 1, y - 22, 8, 3, 0x402818)
	gfx.rect(x, y - 14, 10, 8, col)
	gfx.rect(x + 1, y - 6, 3, 6, 0x303c58)
	gfx.rect(x + 6, y - 6, 3, 6, 0x303c58)
	if up {gfx.rect(x - 2, y - 24, 2, 11, col); gfx.rect(x + 10, y - 24, 2, 11, col)}
}

flame :: proc(x, y: int) {
	gfx.rect(x - 6, y - 2, 13, 3, 0x4a3020)
	h := 8 + int(4 * wave(app.t * 3))
	gfx.rect(x - 3, y - h, 7, h - 1, 0xf07828)
	gfx.rect(x - 1, y - h + 3, 3, h - 4, 0xf8d048)
}

ash :: proc(n: int, col: u32, speed: f32 = 40) {
	for i in 0 ..< n {
		x := (noise_at(i, 11) + int(app.t * 12)) % W
		y := (noise_at(i, 12) + int(app.t * (speed + f32(i % 5) * 8))) % PH
		gfx.rect(x, y, 2, 2, col)
	}
}

picture :: proc(scene: int, phase: game.Phase) {
	switch scene {
	case 0:
		sky({96, 150, 200}, {190, 200, 205})
		plume(300, 60, -1, 1)
		mountain(300, 160, 100, 200, 0x5c5660, 0xe8e8f0)
		gfx.rect(0, 150, W, PH - 150, 0x384a28)
		for i in 0 ..< 26 {fir(i * 21 + noise_at(i, 3) % 9 + int(2 * wave(app.t * 2 + f32(i) * 0.3)), 162 + noise_at(i, 4) % 8, 34 + noise_at(i, 9) % 22, 0x24401f)}
		for i in 0 ..< 16 {gfx.rect(70 - i, 146 + i * 2, 2 * i + 2, 2, 0xd88030)}
		gfx.rect(67, 164, 8, 14, 0x5c3414)
		flame(120, 178)
		person(142, 180)
	case 1:
		sky({80, 90, 100}, {150, 140, 130})
		plume(420, 70, -1.5, 1.1)
		for i in 0 ..< 18 {fir(i * 30 + noise_at(i, 3) % 12, 128 + noise_at(i, 4) % 10, 50 + noise_at(i, 9) % 40, 0x1e3420)}
		gfx.rect(0, 122, W, PH - 122, 0x34402a)
		for i in 0 ..< 16 {gfx.rect(150 - i * 5, 122 + i * 4, 60 + i * 11, 4, 0x6a5640)}
		trunk(60, 146, 210, 0.05)
		trunk(130, 172, 230, 0.16)
		trunk(200, 182, 190, -0.02)
		trunk(20, 128, 170, -0.03)
		person(228, 124)
	case 2:
		sky({70, 74, 84}, {140, 120, 108})
		plume(90, 60, 1, 1.1)
		gfx.rect(0, 120, W, PH - 120, 0x38402c)
		gfx.rect(0, 140, W, 34, 0x7a6448)
		for i in 0 ..< 12 {fir(i * 46 + noise_at(i, 3) % 20, 126, 40 + noise_at(i, 9) % 30, 0x203420)}
		gfx.rect(150, 138, 84, 16, 0x3868a8)
		gfx.rect(166, 126, 46, 13, 0x3868a8)
		gfx.rect(170, 128, 18, 10, 0xa8c8d8)
		gfx.rect(192, 128, 17, 10, 0xa8c8d8)
		gfx.rect(230, 142, 4, 5, 0xf8e080)
		for x in ([2]int{160, 212}) {gfx.rect(x, 150, 14, 12, 0x181818); gfx.rect(x + 4, 153, 6, 5, 0x909090)}
		for i in 0 ..< 9 {
			s := 14 + noise_at(i, 21) % 18
			x, y := 290 + i * 13 - s / 2, 168 - s - noise_at(i, 22) % 16
			gfx.rect(x, y, s, s, 0x6c6868); gfx.rect(x + 2, y + 2, s - 6, 4, 0x8c8888)
		}
		person(256, 168)
	case 3:
		gfx.rect(0, 0, W, PH, 0x080606)
		ash(260, 0x302824, 50)
		person(250, 128, 0x3a1c18)
		ash(60, 0x4a403a, 70)
	case 4:
		gfx.rect(0, 0, W, PH, 0x080606)
		ash(150, 0x282220, 50)
		for i in 0 ..< 9 {
			y := 134 + i * 6
			for k in 0 ..< 12 {gfx.rect((noise_at(i, k) + int(app.t * 40)) % W, y, 18 + noise_at(k, i) % 24, 2, 0x20303c)}
		}
		person(250, 142, 0x3a1c18)
	case 5:
		gfx.rect(0, 0, W, PH, 0x0a0808)
		gfx.rect(0, 96, W, 90, 0x2a221c)
		for i in 0 ..< 14 {
			y := 100 + i * 6
			for k in 0 ..< 9 {gfx.rect((noise_at(i, k) + int(app.t * (90 + f32(i) * 8))) % (W + 60) - 60, y, 30 + noise_at(k, i) % 40, 2, 0x4a3c30)}
		}
		bob := int(3 * wave(app.t * 0.7))
		trunk((noise_at(3, 3) + int(app.t * 70)) % 700 - 150, 116, 110, 0.02, 0x3c2a1c)
		trunk((noise_at(4, 3) + int(app.t * 100)) % 700 - 150, 172, 130, -0.03, 0x3c2a1c)
		trunk(170, 142 + bob, 190, 0.03)
		gfx.rect(262, 122 + bob, 6, 6, 0xb08868)
		gfx.rect(261, 120 + bob, 8, 3, 0x302010)
		gfx.rect(258, 128 + bob, 14, 7, 0x803028)
		ash(120, 0x302824, 50)
	case 6:
		sky({80, 150, 210}, {190, 215, 225}, 110)
		gfx.rect(400, 20, 22, 22, 0xf8e8a0)
		gfx.rect(0, 100, W, PH - 100, 0x8c8880)
		for i in 0 ..< 60 {gfx.rect(noise_at(i, 31) % W, 104 + noise_at(i, 32) % 80, 20 + noise_at(i, 33) % 40, 2, 0x7a766e)}
		for i in 0 ..< 26 {trunk(noise_at(i, 34) % 300, 118 + noise_at(i, 35) % 64, 26, 0.04, 0x68645c)}
		for i in 0 ..< 26 {gfx.rect(300 + i * 5, 150 - i * 4, 400, 5, i % 5 == 0 ? 0x787068 : 0x6c665e)}
		person(286, 156, 0x9c8078)
	case 7:
		sky({80, 150, 210}, {190, 215, 225}, 130)
		mountain(110, 134, 76, 150, 0x68646c, 0x8c8890)
		plume(110, 60, -0.6, 0.8)
		gfx.rect(0, 122, W, PH - 122, 0x3c3836)
		for i in 0 ..< 30 {x := (noise_at(i, 41) + int(app.t * 5)) % (W + 80) - 80; gfx.rect(x, 124 + noise_at(i, 42) % 30, 80, 14, i % 2 == 0 ? 0x4c4846 : 0x5a5654)}
		for i in 0 ..< 11 {gfx.rect(170 - i * 16, 142 + i * 4, 300 + i * 32, 5, 0x787068)}
		person(330, 146, 0x9c8078, phase != .Choose)
		if phase == .Right || phase == .Saved {
			flame(366, 150)
			for l, i in ([3][5]u8{{7, 4, 7, 1, 7}, {7, 5, 5, 5, 7}, {7, 4, 7, 1, 7}}) {
				for r, j in l {for b in 0 ..< 3 {if r >> uint(2 - b) & 1 == 1 {gfx.rect(200 + i * 26 + b * 6, 144 + j * 5, 5, 4, 0xe0dcd4)}}}
			}
		}
		if phase == .Saved {
			x := 300 + int(6 * wave(app.t * 0.3))
			y := 40 + int(4 * wave(app.t * 0.5))
			gfx.rect(x, y, 60, 22, 0x4c6438)
			gfx.rect(x + 4, y + 4, 16, 11, 0xa8c8d8)
			gfx.rect(x + 58, y + 5, 52, 6, 0x4c6438)
			gfx.rect(x + 104, y - 6, 5, 18, 0x4c6438)
			gfx.rect(x + 28, y - 7, 4, 7, 0x202020)
			w := int(app.t * 20) % 2 == 0 ? 74 : 40
			gfx.rect(x + 30 - w, y - 9, 2 * w, 3, 0x202020)
			gfx.rect(x + 34, y + 22, 1, 44, 0x202020)
			gfx.rect(x + 26, y + 64, 18, 12, 0xb08040)
		}
	}
	gfx.rect(0, PH, W, 2, DIM)
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.page {
	case .Title:
		draw_title()
	case .Facts:
		picture(6, .Choose)
		gfx.text(8, 200, "THE REAL MOUNTAIN", GOLD)
		for l, i in game.FACTS[app.fact] {gfx.text(8, 222 + i * 16, l, TEXT)}
		gfx.button(W / 2 - 100, 424, app.fact == 2 ? "BACK (ENTER)" : "MORE (ENTER)", ID_FACTS, INK, GOLD, 2)
	case .Story:
		draw_story()
	}
}

draw_story :: proc() {
	g := &app.g
	s := &game.SCENES[g.scene]
	picture(g.scene, g.phase)
	switch g.phase {
	case .Choose:
		for l, i in s.text {gfx.text(8, 196 + i * 14, l, TEXT)}
		gfx.text(8, 272, "WHAT SHOULD YOU DO?", GOLD)
		for c, i in s.choices {
			seen := i in g.tried[g.scene]
			y := 288 + i * 33
			gfx.rect(8, y, W - 16, 28, seen ? OFF : BTN)
			gfx.text(20, y + 10, fmt.tprintf("%d  %s", i + 1, c.label), seen ? DIM : WHITE)
			gfx.zone(8, y, W - 16, 32, ID_CHOICE + i)
		}
	case .Right, .Wrong:
		c := s.choices[g.picked]
		gfx.text(8, 200, c.label, GOLD)
		for l, i in c.reply {gfx.text(8, 222 + i * 16, l, TEXT)}
		if g.phase == .Right {
			gfx.button(W / 2 - 100, 340, "GO ON (ENTER)", ID_GO, INK, GOLD, 2)
		} else {
			gfx.text_c(W / 2, 306, "THE MOUNTAIN WINS", RED, 2)
			gfx.button(W / 2 - 180, 340, "CHOOSE AGAIN (ENTER)", ID_BACK, INK, GOLD, 2)
			gfx.button(W / 2 - 84, 384, "FROM THE BEGINNING", ID_PLAY, TEXT, BTN)
		}
	case .Saved:
		gfx.text_c(W / 2, 204, "YOU GOT AWAY", GOLD, 3)
		lines := [3]string{"THEY PULL YOU ABOARD, GRAY FROM HEAD TO FOOT, AND SOMEBODY", "HANDS YOU A CUP OF WATER. BEHIND YOU THE MOUNTAIN GOES ON", "ROARING UNTIL EVENING."}
		for l, i in lines {gfx.text(8, 244 + i * 16, l, TEXT)}
		gfx.text_c(W / 2, 308, g.wrong == 0 ? "WITHOUT ONE WRONG TURN." : fmt.tprintf("WRONG TURNS: %d", g.wrong), WHITE)
		if app.record {gfx.text_c(W / 2, 324, "YOUR BEST YET.", GOLD)}
		gfx.button(W / 2 - 108, 348, "AGAIN (ENTER)", ID_PLAY, INK, GOLD, 2)
	}
	if g.phase != .Saved {
		gfx.text(8, 462, fmt.tprintf("CHOICE %d OF 8   WRONG TURNS: %d", g.scene + 1, g.wrong), DIM)
	}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	picture(0, .Choose)
	gfx.text_c(W / 2 + 3, 23, "VOLCANO", INK, 5)
	gfx.text_c(W / 2, 20, "VOLCANO", GOLD, 5)
	lines := [?]string {
		"MAY 18, 1980. YOU ARE CAMPED ON MOUNT ST. HELENS WHEN IT GOES",
		"UP. EIGHT TIMES YOU MUST CHOOSE WHAT TO DO NEXT, AND EACH TIME",
		"ONE ANSWER GETS YOU FARTHER.",
		"",
		"A WRONG ONE IS THE END, BUT YOU MAY GO BACK AND CHOOSE AGAIN.",
	}
	for l, i in lines {gfx.text(8, 204 + i * 14, l, TEXT)}
	gfx.button(W / 2 - 100, 296, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W / 2 - 96, 336, "F: THE REAL MOUNTAIN", ID_FACTS, TEXT, BTN)
	if app.best > 0 {gfx.text_c(W / 2, 372, app.best == 1 ? "YOU HAVE COME THROUGH WITHOUT A WRONG TURN." : fmt.tprintf("FEWEST WRONG TURNS: %d", app.best - 1), GOLD)}
	credit("AFTER \"VOLCANO\" BY VICTOR T. ALBINO", "(SOFTSIDE, MARCH 1981).")
}
