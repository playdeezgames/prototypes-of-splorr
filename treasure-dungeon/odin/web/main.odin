#+build js
package main

// Treasure Dungeon's page: each section drawn as the listing drew it (lines 6000 to 6100: its
// description, the walls WH$ and WV$, the door and passage marks, the player or the monster), the
// messages below, a map of the sections seen and buttons for touch. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 640
H :: 480
CW :: 8
CH :: 24
ROOM_ROWS :: 8
LOG_Y :: ROOM_ROWS * CH + 6
PANEL_Y :: 404
MAP_X :: 516

BG :: 0x08080a
TEXT :: 0xe6e2d6
DIM :: 0x807c74
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
STONE :: 0xb0a890
BTN :: 0x221f1a
INK :: 0x08080a

COLOURS := [4]u32{STONE, GOLD, RED, GREEN}

// Line 6025 (the east wall moved to 292 so the four walls make a room; the listing had 252).
L := [4]int{156, 292, 412, 276}

App :: struct {
	g:      game.Game,
	scr:    trs80.Screen,
	t:      f32,
	record: int, // fewest dungeon hours to defeat them all
	beaten: bool,
}

app: App

ID_KEY :: 1 // + character code

main :: proc() {
	buf: [16]u8
	if v, ok := gfx.store_get("record", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.record = n}
	}
	new_game()
}

new_game :: proc() {
	game.init(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.beaten = false
}

press :: proc(c: u8) {
	g := &app.g
	before := g.state
	ir := g.ir
	mk := g.mk
	if g.state == .Dead || g.state == .Won || g.state == .Quit {
		if c == 13 || c == ' ' {new_game()}
		return
	}
	game.press(g, c)
	// sounds
	if g.ir != ir {gfx.tone(160, 60, .Triangle, 0.05)}
	if g.mk != mk {
		for i in 0 ..< 4 {gfx.tone(392 + f32(i) * 131, 110, .Square, 0.05, f32(i) * 120)}
	}
	if g.state == .Monster && before != .Monster {gfx.tone(110, 300, .Square, 0.06)}
	if before == .Monster && g.state == .Monster {gfx.noise(60, 0.08)}
	if g.state == .Dead {gfx.tone(90, 900, .Square, 0.06)}
	if g.state == .Won && before != .Won {
		h := game.hours(g)
		if app.record == 0 || h < app.record {
			app.record = h
			app.beaten = true
			gfx.store_set("record", fmt.tprintf("%d", h))
		}
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	switch {
	case c == gfx.KEY_UP: press('N')
	case c == gfx.KEY_RIGHT: press('E')
	case c == gfx.KEY_DOWN: press('S')
	case c == gfx.KEY_LEFT: press('W')
	case c == gfx.KEY_ENTER: press(13)
	case c >= 32 && c < 127: press(u8(c))
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if id >= ID_KEY && id < ID_KEY + 128 {press(u8(id - ID_KEY))}
}

// ---- drawing ----

// Lines 140 to 170 on the screen, CHR$(8) as a step back.
put :: proc(s: ^trs80.Screen, pos: int, codes: []u8, tint: u8) {
	p := pos
	for ch in codes {
		switch ch {
		case 8:
			p -= 1
		case 26:
			p += trs80.COLS
		case 27:
			p -= trs80.COLS
		case:
			if p >= 0 && p < trs80.ROWS * trs80.COLS {
				s.c[p / trs80.COLS][p % trs80.COLS] = ch
				s.tint[p / trs80.COLS][p % trs80.COLS] = tint
			}
			p += 1
		}
	}
}

P_GFX := [?]u8{174, 132, 26, 8, 8, 129, 129}
M_GFX := [?]u8{138, 191, 133, 26, 8, 8, 8, 8, 8, 140, 143, 171, 191, 151, 143, 140, 26, 8, 8, 8, 8, 8, 8, 160, 191, 151, 191, 144}
WH := [?]u8{8, 8, 8, 8, 8, 8, 8, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140}
WV := [?]u8{27, 27, 188, 26, 8, 191, 26, 8, 191, 26, 8, 191, 26, 8, 143}

draw_room :: proc() {
	g := &app.g
	s := &app.scr
	trs80.cls(s)
	// line 6010: the description, wrapping at 64
	d := game.desc(g.ir)
	pos := 0
	for i in 0 ..< len(d) {
		if d[i] == '\n' {
			pos = (pos / trs80.COLS + 1) * trs80.COLS
			continue
		}
		b := [1]u8{d[i]}
		put(s, pos, b[:], 0)
		pos += 1
	}
	for i in 0 ..< 4 {
		k := g.ptr[g.ir][i].key
		if k == 'C' {continue}
		put(s, L[i], i == 0 || i == 2 ? WH[:] : WV[:], 0)
		switch k {
		case 'D', 'F': put(s, L[i] - 1, transmute([]u8)string(" D "), 1)
		case 'O': put(s, L[i] - 1, transmute([]u8)string(" O "), 1)
		case 'P': put(s, L[i] - 1, transmute([]u8)string("   "), 0)
		}
	}
	// line 6095
	if g.rm[g.ir] != 0 && g.md[g.rm[g.ir]] > 0 {
		put(s, 219, M_GFX[:], 2)
	} else {
		put(s, 284, P_GFX[:], 3)
	}
	trs80.draw(s, 0, 0, CW, CH, COLOURS[:], BG)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	if g.state == .Intro {
		draw_intro()
		return
	}
	draw_room()
	gfx.rect(0, ROOM_ROWS * CH, 512, 2, 0x2a2620)
	for i in 0 ..< g.lines {
		l := game.line(g, i)
		col := u32(TEXT)
		if i == g.lines - 1 && g.state != .Command {col = GOLD}
		gfx.text(8, LOG_Y + i * 15, l, col)
	}
	if g.state == .Command {gfx.text(8, LOG_Y + g.lines * 15 + 4, "COMMAND (N, E, S, W, D, Q)", GOLD)}
	draw_side()
	draw_buttons()
}

key_button :: proc(x, y: int, label: string, ch: u8, hot := false) -> int {
	return gfx.button(x, y, label, ID_KEY + int(ch), hot ? INK : TEXT, hot ? GOLD : BTN)
}

draw_buttons :: proc() {
	g := &app.g
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x121010)
	y := PANEL_Y + 14
	x := 8
	#partial switch g.state {
	case .Command:
		// a compass
		key_button(64, PANEL_Y + 4, "N", 'N')
		key_button(34, PANEL_Y + 26, "W", 'W')
		key_button(94, PANEL_Y + 26, "E", 'E')
		key_button(64, PANEL_Y + 48, "S", 'S')
		x = 160
		x += key_button(x, y, "D REDRAW", 'D') + 8
		key_button(x, y, "Q STATUS / REST", 'Q')
	case .Search, .Enter, .Quit_Ask:
		x += key_button(x, y, "Y YES", 'Y', true) + 8
		key_button(x, y, "N NO", 'N')
	case .Door:
		x += key_button(x, y, "L LISTEN", 'L') + 8
		x += key_button(x, y, "O OPEN", 'O', true) + 8
		key_button(x, y, "R RETURN", 'R')
	case .Monster:
		x += key_button(x, y, "R RUN", 'R') + 8
		key_button(x, y, "F FIGHT", 'F', true)
	case .Rest:
		for h in 0 ..= 9 {
			b := [1]u8{u8('0' + h)}
			x += key_button(x, y, string(b[:]), u8('0' + h)) + 6
		}
	case .Dead, .Won, .Quit:
		key_button(x, y, "PLAY AGAIN (ENTER)", 13, true)
		msg := g.state == .Won ? fmt.tprintf("ALL THIRTEEN IN %d HOURS%s", game.hours(g), app.beaten ? ": A NEW RECORD!" : "") : fmt.tprintf("%d HOURS, %d GOLD PIECES", game.hours(g), g.pt)
		gfx.text(200, y + 4, msg, g.state == .Won ? GREEN : DIM)
	}
}

draw_side :: proc() {
	g := &app.g
	gfx.rect(MAP_X - 4, 0, W - MAP_X + 4, PANEL_Y, 0x0e0d0c)
	gfx.text(MAP_X, 6, "MAP", GOLD)
	draw_map(MAP_X, 20, W - MAP_X - 4, 220)
	y := 250
	gfx.text(MAP_X, y, fmt.tprintf("%dH %02dM", g.tm / 60, g.tm % 60), TEXT)
	gfx.text(MAP_X, y + 14, fmt.tprintf("%d GP", g.pt), GOLD)
	gfx.text(MAP_X, y + 28, fmt.tprintf("%d OF 13", g.mk), TEXT)
	gfx.text(MAP_X, y + 40, "DEFEATED", DIM)
	gfx.text(MAP_X, y + 58, game.strength(g.pa), g.pa <= 3 ? RED : g.pa <= 6 ? GOLD : GREEN)
	gfx.text(MAP_X, y + 72, fmt.tprintf("%s", g.pd > 8 ? "UNHURT" : game.wounds(g.pd)), g.pd <= 3 ? RED : g.pd <= 8 ? GOLD : GREEN)
	if g.pd <= 8 && g.pd > 0 {gfx.text(MAP_X, y + 84, "WOUNDED", DIM)}
	if app.record > 0 {gfx.text(MAP_X, y + 110, fmt.tprintf("BEST %dH", app.record), DIM)}
}

// New here: the sections seen, laid out from the entrance by their ways (the dungeon is not
// always square, so a section that would land on another is left off).
draw_map :: proc(x0, y0, w, h: int) {
	g := &app.g
	STEP :: 9
	pos: [game.NR + 1][2]int
	placed: [game.NR + 1]bool
	taken: map[[2]int]bool
	taken.allocator = context.temp_allocator
	queue: [game.NR + 1]int
	head, tail := 0, 0
	placed[1] = true
	taken[{0, 0}] = true
	queue[tail] = 1
	tail += 1
	DX := [4]int{0, 1, 0, -1}
	DY := [4]int{-1, 0, 1, 0}
	for head < tail {
		r := queue[head]
		head += 1
		for i in 0 ..< 4 {
			to := g.ptr[r][i].to
			k := g.ptr[r][i].key
			if to < 1 || to > game.NR || placed[to] || !g.seen[to] || k == 'W' {continue}
			p := [2]int{pos[r][0] + DX[i], pos[r][1] + DY[i]}
			if taken[p] {continue}
			taken[p] = true
			pos[to] = p
			placed[to] = true
			queue[tail] = to
			tail += 1
		}
	}
	cx := x0 + w / 2 - pos[g.ir][0] * STEP
	cy := y0 + h / 2 - pos[g.ir][1] * STEP
	for r in 1 ..= game.NR {
		if !placed[r] {continue}
		px := cx + pos[r][0] * STEP
		py := cy + pos[r][1] * STEP
		if px < x0 || px > x0 + w - 6 || py < y0 || py > y0 + h - 6 {continue}
		for i in 0 ..< 4 {
			to := g.ptr[r][i].to
			if to >= 1 && to <= game.NR && placed[to] && pos[to] == ([2]int{pos[r][0] + DX[i], pos[r][1] + DY[i]}) {
				gfx.rect(px + 2 + DX[i] * 4, py + 2 + DY[i] * 4, 2, 2, DIM)
			}
		}
		col := u32(STONE)
		if r == 1 {col = GREEN}
		if g.rm[r] != 0 && g.md[g.rm[r]] > 0 {col = RED}
		if r == g.ir {col = int(app.t * 3) % 2 == 0 ? GOLD : TEXT}
		gfx.rect(px, py, 6, 6, col)
	}
}

draw_intro :: proc() {
	gfx.text_c(W / 2, 24, "T R E A S U R E   D U N G E O N   2", GOLD, 2)
	y := 70
	gfx.text_c(W / 2, y, "YOU ARE ABOUT TO ENTER ON AN ADVENTURE.", TEXT)
	gfx.text_c(W / 2, y + 14, "IF YOU ARE WARY AND WISE, YOU MAY SURVIVE.", TEXT)
	for l, i in game.ADVENTURE {gfx.text_c(W / 2, y + 40 + i * 14, l, i == 0 ? GOLD : TEXT)}
	gfx.text_c(W / 2, y + 110, fmt.tprintf("THERE ARE %d SECTIONS AND", game.NR), TEXT)
	gfx.text_c(W / 2, y + 124, fmt.tprintf("THERE ARE %d MONSTERS IN THE DUNGEON.", game.NM), TEXT)
	gfx.text_c(W / 2, y + 150, "COMMANDS:  N-NORTH, E-EAST, S-SOUTH, W-WEST, D-DRAW, Q-QUERY", TEXT)
	gfx.text_c(W / 2, y + 170, "(THE ARROW KEYS MOVE TOO.) DEFEAT EVERY MONSTER; UNDER 100", DIM)
	gfx.text_c(W / 2, y + 184, "HOURS IN DUNGEON TIME IS PRETTY GOOD. Q AT THE ENTRANCE QUITS.", DIM)
	if app.record > 0 {gfx.text_c(W / 2, y + 210, fmt.tprintf("YOUR BEST: %d HOURS", app.record), GREEN)}
	key_button(W / 2 - 50, 320, "ENTER (ENTER)", 13, true)
	gfx.text_c(W / 2, 420, "AFTER DAVID E. WHITE'S TREASURE DUNGEON 2 (SOFTSIDE, SEPTEMBER 1979).", DIM)
	gfx.text_c(W / 2, 434, "HIS ADVENTURE # 1: 75 SECTIONS, 13 MONSTERS, 13 TREASURES, AS PRINTED.", DIM)
}
