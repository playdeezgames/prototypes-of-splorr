#+build js
package main

// Westward 1847's page: the listing's TRS-80 screen, its status lines, its block-graphic wagon,
// fort, mountains, riders, trees, deer, animals, river, fire, rain and snow (the strings of lines
// 5000 to 5220, printed with their cursor controls), and its prompts as buttons, keys and a
// keypad. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 520
CW :: 8
CH :: 24
PANEL_Y :: trs80.ROWS * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
SKY :: 0x8ab8e8
BTN :: 0x182420
INK :: 0x060a08
PANEL :: 0x0e1612

COLOURS := [5]u32{TEXT, GOLD, RED, GREEN, SKY}

Screen :: enum {
	Title,
	Play,
}

App :: struct {
	screen:   Screen,
	g:        game.Game,
	scr:      trs80.Screen,
	scene:    game.Scene,
	scene_seed: u64,
	// typed numbers: the buy screen's five, or one at a fort
	entry:    [8]u8,
	nentry:   int,
	buy:      [5]int,
	buy_field: int,
	buy_confirm: bool,
	err:      string,
	// the shot
	shot_wait: f64, // ms before the word shows (hunting)
	shot_from: f64,
	typed:    [8]u8,
	ntyped:   int,
	// records
	trips, arrivals, best_turns: int,
	saved:    bool,
	t:        f32,
}

app: App

// The listing's pictures (lines 5000 to 5220).
W_S, T_S, E_S, SR_S, LR_S, F_S, MT1_S, MT2_S, WT1_S, WT2_S, WA_S: string

ID_MARK :: 1 // + 1..5
ID_ACT :: 10 // + 1..3
ID_EAT :: 20 // + 1..3
ID_TAC :: 30 // + 1..4
ID_YES :: 40
ID_NO :: 41
ID_OK :: 42
ID_PLAY :: 43
ID_DIGIT :: 50 // + 0..9
ID_DEL :: 60
ID_ENTER :: 61
ID_FIELD :: 70 // + 0..4
ID_LETTER :: 80 // + index in SHOT_KEYS
ID_FIRE :: 99
ID_MENU :: 100

SHOT_KEYS := "BLAMNGWHPO!"

Pic :: struct {
	b: [dynamic]u8,
}

add :: proc(p: ^Pic, codes: ..u8) {
	for c in codes {append(&p.b, c)}
}

rep :: proc(p: ^Pic, n: int, c: u8) {
	for _ in 0 ..< n {append(&p.b, c)}
}

done :: proc(p: ^Pic) -> string {
	return string(p.b[:])
}

build_pictures :: proc() {
	{ 	// W$: the wagon and team (5000 to 5070)
		p: Pic
		rep(&p, 11, 128); add(&p, 172, 172, 188, 188, 156, 188, 188, 156); rep(&p, 3, 188)
		add(&p, 172, 188, 188, 156, 188, 188, 156, 156)
		add(&p, 26); rep(&p, 31, 24)
		add(&p, 160); rep(&p, 12, 128); add(&p, 137, 187, 191, 181, 191, 191, 181); rep(&p, 3, 191)
		add(&p, 186, 191, 191, 181, 191, 183, 150, 128)
		add(&p, 26); rep(&p, 30, 24)
		add(&p, 143, 139); rep(&p, 6, 191); add(&p, 189, 160, 160, 170, 147, 184, 134, 131, 137, 180, 160)
		rep(&p, 3, 176); add(&p, 160, 156, 131, 131, 172, 144)
		add(&p, 149, 128)
		add(&p, 26); rep(&p, 30, 24)
		rep(&p, 2, 128); add(&p, 138, 129, 128, 128, 128, 130, 135); rep(&p, 4, 128); add(&p, 130, 137, 140, 134, 129)
		rep(&p, 5, 128); add(&p, 131, 140, 140, 131); rep(&p, 3, 128)
		W_S = done(&p)
	}
	{ 	// T$: trees (5080 to 5100)
		p: Pic
		add(&p, 128, 176, 156, 188, 152, 180, 156, 144, 128, 26); rep(&p, 9, 24)
		add(&p, 170, 177, 173, 149, 187, 185, 167, 191, 132)
		add(&p, 26); rep(&p, 9, 24); add(&p, 128, 130, 141, 187, 181, 141, 135, 129, 128)
		add(&p, 26); rep(&p, 9, 24); rep(&p, 3, 128); add(&p, 170, 149); rep(&p, 4, 128)
		add(&p, 26); rep(&p, 9, 24); add(&p, 128, 128, 160, 186, 181, 144)
		T_S = done(&p)
	}
	{ 	// E$: the deer (5110)
		p: Pic
		rep(&p, 2, 128); add(&p, 160); rep(&p, 6, 128); add(&p, 26); rep(&p, 9, 24)
		add(&p, 130, 131, 189); rep(&p, 5, 188); add(&p, 148, 26); rep(&p, 9, 24)
		rep(&p, 2, 128); add(&p, 138, 129); rep(&p, 3, 128); add(&p, 139, 129)
		E_S = done(&p)
	}
	{ 	// SR$ and LR$: riders far and near (5120, 5130)
		p: Pic
		add(&p, 156, 141, 158, 129)
		SR_S = done(&p)
		q: Pic
		add(&q, 160, 176, 141, 176, 184, 140, 26); rep(&q, 6, 24); add(&q, 170, 131, 129, 131, 151, 128)
		LR_S = done(&q)
	}
	{ 	// F$: the fort (5140)
		p: Pic
		add(&p, 136, 188, 132, 128, 160); rep(&p, 3, 176); add(&p, 144, 128, 128, 172, 156, 26); rep(&p, 13, 24)
		add(&p, 128); rep(&p, 4, 191); rep(&p, 3, 188); rep(&p, 4, 191); add(&p, 149)
		F_S = done(&p)
	}
	{ 	// MT$(1) and MT$(2): the mountains (5150 to 5200)
		p: Pic
		rep(&p, 3, 128); add(&p, 184, 144); rep(&p, 3, 128); add(&p, 184, 189, 144); rep(&p, 3, 128); add(&p, 144)
		rep(&p, 10, 128); add(&p, 26); rep(&p, 25, 24)
		add(&p, 128, 160, 142, 155, 191, 164, 160, 174, 191, 175, 191, 164, 160, 190, 167, 180); rep(&p, 9, 128)
		add(&p, 26); rep(&p, 25, 24)
		add(&p, 136, 129); rep(&p, 3, 128); add(&p, 152, 129, 128, 131, 128, 129, 128, 137, 144, 128, 129, 137, 144, 128)
		add(&p, 184, 189, 144); rep(&p, 3, 128)
		MT1_S = done(&p)
		q: Pic
		rep(&q, 3, 128); add(&q, 160, 134); rep(&q, 8, 128); add(&q, 130, 164, 128, 128, 162, 134, 130, 128, 130, 164)
		rep(&q, 2, 128); add(&q, 26); rep(&q, 25, 24)
		rep(&q, 2, 128); add(&q, 152, 129); rep(&q, 11, 128); add(&q, 137, 152, 129); rep(&q, 5, 128); add(&q, 137, 144)
		add(&q, 26); rep(&q, 25, 24)
		add(&q, 128, 130); rep(&q, 13, 128); add(&q, 130); rep(&q, 8, 128); add(&q, 130)
		MT2_S = done(&q)
	}
	WT1_S = ";,."
	WT2_S = ",.;"
	{
		p: Pic
		add(&p, 156, 172, 132)
		WA_S = done(&p)
	}
}

main :: proc() {
	build_pictures()
	buf: [32]u8
	keys := [3]string{"trips", "arrivals", "best"}
	vals := [3]^int{&app.trips, &app.arrivals, &app.best_turns}
	for k, i in keys {
		if v, ok := gfx.store_get(k, buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok && n >= 0 {vals[i]^ = n}
		}
	}
	app.screen = .Title
}

set_err :: proc(s: string) {
	n := strings.clone(s)
	delete(app.err)
	app.err = n
}

new_game :: proc() {
	game.init(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.screen = .Play
	app.buy = {200, 0, 0, 0, 0}
	app.buy_field = 0
	app.buy_confirm = false
	app.nentry = 0
	app.saved = false
	app.scene = .Blank
	set_err("")
}

// After every input: take up the scene the messages ask for, start a shot's clock, keep records.
settle :: proc() {
	g := &app.g
	for m in g.msgs {
		if m.scene != .Keep && m.scene != app.scene {
			app.scene = m.scene
			app.scene_seed = u64(gfx.random() * 1e9) | 1
		}
	}
	app.nentry = 0
	if g.need == .Shoot {
		app.ntyped = 0
		app.shot_from = gfx.now_ms()
		app.shot_wait = g.shot_for == .Hunt ? 400 + gfx.random() * 2400 : 300 // line 2160's pause
	}
	if g.need == .Over && !app.saved {
		app.saved = true
		app.trips += 1
		if g.arrived {
			app.arrivals += 1
			if app.best_turns == 0 || g.t < app.best_turns {app.best_turns = g.t}
		}
		gfx.store_set("trips", fmt.tprintf("%d", app.trips))
		gfx.store_set("arrivals", fmt.tprintf("%d", app.arrivals))
		gfx.store_set("best", fmt.tprintf("%d", app.best_turns))
		if g.arrived {
			gfx.tone(523, 140, .Square, 0.04); gfx.tone(659, 140, .Square, 0.04, 150); gfx.tone(784, 140, .Square, 0.04, 300); gfx.tone(1046, 400, .Square, 0.04, 450)
		}
	}
	if g.need == .Funeral && g.died {
		gfx.tone(220, 400, .Triangle, 0.05); gfx.tone(196, 400, .Triangle, 0.05, 420); gfx.tone(147, 800, .Triangle, 0.05, 840)
	}
}

entry_value :: proc() -> int {
	n, _ := strconv.parse_int(string(app.entry[:app.nentry]))
	return n
}

// The Enter key (or OK) on a number.
enter_number :: proc() {
	g := &app.g
	#partial switch g.need {
	case .Buy:
		if app.buy_confirm {return}
		if app.nentry > 0 {app.buy[app.buy_field] = entry_value()}
		app.nentry = 0
		if app.buy_field == 0 {
			if app.buy[0] < 200 {set_err("NOT ENOUGH"); return}
			if app.buy[0] > 300 {set_err("TOO MUCH"); return}
		}
		set_err("")
		if app.buy_field < 4 {
			app.buy_field += 1
		} else {
			left := 700 - app.buy[0] - app.buy[1] - app.buy[2] - app.buy[3] - app.buy[4]
			if left < 0 {
				set_err("YOU OVERSPENT - YOU ONLY HAD $700 TO SPEND. TRY AGAIN")
				app.buy = {200, 0, 0, 0, 0}
				app.buy_field = 0
				return
			}
			app.buy_confirm = true
		}
	case .Fort:
		v := app.nentry > 0 ? entry_value() : 0
		err := game.fort_buy(g, v)
		set_err(err)
		app.nentry = 0
		settle()
	}
}

confirm_buy :: proc(yes: bool) {
	if !yes {
		app.buy = {200, 0, 0, 0, 0}
		app.buy_field = 0
		app.buy_confirm = false
		return
	}
	err := game.buy(&app.g, app.buy[0], app.buy[1], app.buy[2], app.buy[3], app.buy[4])
	set_err(err)
	app.buy_confirm = false
	if err != "" {app.buy_field = 0}
	settle()
}

digit :: proc(d: int) {
	if app.nentry < 4 {
		app.entry[app.nentry] = u8('0' + d)
		app.nentry += 1
	}
}

shot_ticks :: proc() -> int {
	return int((gfx.now_ms() - app.shot_from - app.shot_wait) / game.TICK_MS)
}

word_showing :: proc() -> bool {
	return app.g.need == .Shoot && gfx.now_ms() - app.shot_from >= app.shot_wait
}

shot_key :: proc(c: u8) {
	if !word_showing() {return}
	if c == ' ' {
		gfx.noise(160, 0.2)
		game.shot(&app.g, string(app.typed[:app.ntyped]), shot_ticks(), false)
		settle()
		return
	}
	if app.ntyped < len(app.typed) {
		app.typed[app.ntyped] = c
		app.ntyped += 1
		gfx.tone(900, 15, .Square, 0.03)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	g := &app.g
	if app.screen == .Play && g.need == .Shoot && word_showing() && shot_ticks() > game.shot_limit(g) {
		game.shot(g, "", shot_ticks(), true)
		settle()
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down != 1 {return}
	c := int(code)
	if app.screen == .Title {
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {new_game()}
		return
	}
	g := &app.g
	if c == gfx.KEY_ESCAPE && g.need != .Shoot {app.screen = .Title; return}
	switch g.need {
	case .Marksman:
		if c >= '1' && c <= '5' {game.set_marksman(g, c - '0'); settle()}
	case .Buy:
		if app.buy_confirm {
			if c == 'Y' || c == gfx.KEY_ENTER {confirm_buy(true)}
			if c == 'N' {confirm_buy(false)}
			return
		}
		fallthrough
	case .Fort:
		switch c {
		case '0' ..= '9':
			digit(c - '0')
		case gfx.KEY_BACKSPACE:
			if app.nentry > 0 {app.nentry -= 1}
		case gfx.KEY_ENTER:
			enter_number()
		case gfx.KEY_UP:
			if g.need == .Buy && app.buy_field > 0 {app.buy_field -= 1; app.nentry = 0}
		}
	case .Action:
		if c >= '1' && c <= '3' {game.action(g, c - '0'); settle()}
	case .Eat:
		if c >= '1' && c <= '3' {set_err(game.eat(g, c - '0')); settle()}
	case .Tactics:
		if c >= '1' && c <= '4' {game.tactics(g, c - '0'); settle()}
	case .Shoot:
		if c == gfx.KEY_SPACE {shot_key(' ')} else if c >= 32 && c < 127 {shot_key(u8(c))}
	case .Ack:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {game.ack(g); settle()}
	case .Funeral:
		if c == 'Y' || c == 'N' {game.funeral(g, c == 'Y'); settle()}
	case .Kin:
		if c == 'Y' || c == 'N' {game.kin(g, c == 'Y'); settle()}
	case .Over:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {new_game()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	g := &app.g
	switch {
	case id == ID_PLAY:
		new_game()
	case id == ID_MENU:
		app.screen = .Title
	case id > ID_MARK && id <= ID_MARK + 5:
		game.set_marksman(g, id - ID_MARK); settle()
	case id > ID_ACT && id <= ID_ACT + 3:
		game.action(g, id - ID_ACT); settle()
	case id > ID_EAT && id <= ID_EAT + 3:
		set_err(game.eat(g, id - ID_EAT)); settle()
	case id > ID_TAC && id <= ID_TAC + 4:
		game.tactics(g, id - ID_TAC); settle()
	case id >= ID_DIGIT && id < ID_DIGIT + 10:
		digit(id - ID_DIGIT)
	case id == ID_DEL:
		if app.nentry > 0 {app.nentry -= 1}
	case id == ID_ENTER:
		enter_number()
	case id >= ID_FIELD && id < ID_FIELD + 5:
		if !app.buy_confirm {app.buy_field = id - ID_FIELD; app.nentry = 0}
	case id >= ID_LETTER && id < ID_LETTER + len(SHOT_KEYS):
		shot_key(SHOT_KEYS[id - ID_LETTER])
	case id == ID_FIRE:
		shot_key(' ')
	case id == ID_OK:
		if g.need == .Ack {game.ack(g); settle()} else if g.need == .Over {new_game()}
	case id == ID_YES || id == ID_NO:
		yes := id == ID_YES
		switch g.need {
		case .Buy:
			confirm_buy(yes)
		case .Funeral:
			game.funeral(g, yes); settle()
		case .Kin:
			game.kin(g, yes); settle()
		case .Marksman, .Action, .Fort, .Shoot, .Eat, .Tactics, .Ack, .Over:
		}
	}
}

// ---- the TRS-80 screen ----

p :: proc(pos: int, s: string, tint: u8 = 0) {
	trs80.print_at(&app.scr, pos, s, false, tint)
}

Rand :: struct {
	s: u64,
}

rr :: proc(r: ^Rand, n: int) -> int {
	x := r.s
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	r.s = x
	return 1 + int((x >> 33) % u64(n))
}

// Line 2300 (T$ is a pair of trees).
trail :: proc() {
	g := &app.g
	p(478, W_S)
	if g.m >= game.PLAINS {
		p(256, MT1_S, 4); p(448, MT2_S, 4)
	}
	if g.m < game.PLAINS && g.f == 1 {
		p(387, T_S); p(335, T_S)
	}
}

draw_scene :: proc() {
	s := &app.scr
	r := Rand{app.scene_seed}
	switch app.scene {
	case .Keep, .Blank:
	case .Trail:
		trail()
	case .Fort:
		p(478, W_S); p(512, F_S, 1)
		if app.g.m >= game.PLAINS {p(256, MT1_S, 4); p(448, MT2_S, 4)}
	case .Hunt:
		for x := 0; x <= 20; x += 8 {
			y := rr(&r, 4)
			z := rr(&r, 4)
			p(64 + x + y * 64, T_S)
			p(99 + x + z * 64, T_S)
		}
		p(472, E_S, 1)
	case .Riders:
		p(478, W_S)
		p(256, SR_S, 2); p(278, SR_S, 2); p(393, SR_S, 2)
		p(578, LR_S, 2); p(527, LR_S, 2)
	case .Bandits:
		trail()
		p(583, LR_S, 2); p(526, LR_S, 2); p(595, LR_S, 2)
	case .Fire:
		trail()
		for y := 21; y >= 4; y -= 1 {
			for _ in 1 ..= y - 3 {
				z := 129 - y - rr(&r, y + 2)
				trs80.set(s, z, y, 2)
			}
		}
	case .River:
		trail()
		for x := 0; x <= 62; x += 3 {
			p(640 + x, WT1_S, 4)
			p(576 + x, WT2_S, 4)
		}
	case .Animals:
		trail()
		for x := 5; x <= 15; x += 5 {
			p(644 + x, WA_S, 1)
			p(581 + x, WA_S, 1)
		}
		p(643, WA_S, 1)
	case .Rain:
		trail()
		for _ in 0 ..< 350 {
			x := rr(&r, 126)
			y := rr(&r, 30)
			trs80.set(s, x, y, 4); trs80.set(s, x, y + 1, 4); trs80.set(s, x, y + 2, 4)
		}
	case .Mountains:
		p(478, W_S); p(256, MT1_S, 4); p(448, MT2_S, 4)
	case .Snow:
		p(478, W_S); p(256, MT1_S, 4); p(448, MT2_S, 4)
		for _ in 0 ..< 600 {trs80.set(s, rr(&r, 126), rr(&r, 33))}
	}
}

// Lines 430 and 500 to 520.
draw_status :: proc() {
	g := &app.g
	if g.t >= 1 {
		p(0, fmt.tprintf("MONDAY, %s, 1847", game.date(g)))
	}
	p(30, trs80.repeat(30, ' '))
	p(30, fmt.tprintf("TOTAL MILEAGE IS %d", max(g.m, 0)))
	p(64, " FOOD     BULLETS   CLOTHING   MISC. SUPP.  CASH", 1)
	p(128, fmt.tprintf(" %d", g.a[game.FOOD]))
	p(139, fmt.tprintf(" %d", g.a[game.BULLETS]))
	p(149, fmt.tprintf(" %d", g.a[game.CLOTHING]))
	p(161, fmt.tprintf(" %d", g.a[game.MISC]))
	p(173, fmt.tprintf(" %d", g.a[game.CASH]))
}

// Messages from row 12 (PRINT@768), wrapped at 64.
draw_messages :: proc() {
	row := 12
	for m in app.g.msgs {
		t := m.text
		for len(t) > 0 && row < 16 {
			n := min(len(t), 64)
			if n < len(t) {
				for k := n; k > 20; k -= 1 {
					if t[k] == ' ' {n = k; break}
				}
			}
			p(row * 64, t[:n])
			t = strings.trim_left(t[n:], " ")
			row += 1
		}
	}
}

build_screen :: proc() {
	g := &app.g
	trs80.cls(&app.scr)
	if g.need == .Marksman || g.need == .Buy {
		p(128 + 20, "W E S T W A R D   1 8 4 7", 1)
		return
	}
	draw_scene()
	if g.need != .Shoot && app.scene != .Hunt && app.scene != .Blank {draw_status()}
	if g.need == .Shoot && word_showing() {
		p(20, fmt.tprintf("TYPE  %s  ", g.word), 1)
		p(32, string(app.typed[:app.ntyped]))
	}
	draw_messages()
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.screen == .Title {
		draw_title()
		return
	}
	build_screen()
	trs80.draw(&app.scr, 0, 0, CW, CH, COLOURS[:], BG)
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, PANEL)
	draw_panel()
}

keypad :: proc(y: int) {
	for d in 0 ..< 10 {
		gfx.button(8 + d * 34, y, fmt.tprintf("%d", d), ID_DIGIT + d, TEXT, BTN, 2)
	}
	gfx.button(352, y, "DEL", ID_DEL, TEXT, BTN, 2)
	gfx.button(426, y, "OK", ID_ENTER, INK, GOLD, 2)
}

choices :: proc(y: int, labels: []string, base: int) {
	yy := y
	for l, i in labels {
		gfx.button(16, yy, l, base + i + 1, TEXT, BTN, 1)
		yy += 22
	}
}

trail_map :: proc(y: int) {
	g := &app.g
	x0 :: 16
	w :: W - 32
	gfx.rect(x0, y + 6, w, 2, DIM)
	px :: proc(m: int) -> int {return x0 + clamp(m, 0, game.GOAL) * w / game.GOAL}
	gfx.rect(px(game.PLAINS), y + 2, 1, 10, DIM)
	gfx.rect(px(game.MOUNTAINS), y + 2, 1, 10, SKY)
	gfx.text(x0, y + 14, "INDEPENDENCE", DIM)
	gfx.text(px(game.MOUNTAINS) - 8, y + 14, "MOUNTAINS", SKY)
	gfx.text(W - 16 - 11 * 8, y + 14, "OREGON CITY", DIM)
	gfx.rect(px(g.m) - 3, y + 2, 7, 10, GOLD)
}

draw_panel :: proc() {
	g := &app.g
	y := PANEL_Y + 8
	if app.err != "" {gfx.text(16, H - 14, app.err, RED)}
	switch g.need {
	case .Marksman:
		gfx.text(16, y, "HOW GOOD A SHOT ARE YOU WITH YOUR RIFLE?", TEXT)
		choices(y + 14, {"(1) MARKSMAN", "(2) GOOD SHOT", "(3) FAIR", "(4) NEED PRACTICE", "(5) SHAKY KNEES"}, ID_MARK)
		gfx.text(200, y + 22, "THE BETTER YOU CLAIM TO BE,", DIM)
		gfx.text(200, y + 34, "THE FASTER YOU WILL HAVE TO BE", DIM)
		gfx.text(200, y + 46, "WITH YOUR RIFLE, BUT THE MORE", DIM)
		gfx.text(200, y + 58, "OFTEN YOU WILL HIT.", DIM)
	case .Buy:
		draw_buy(y)
	case .Action:
		trail_map(y)
		labels := []string{"(1) HUNT", "(2) CONTINUE", "(3) STOP AT THE FORT"}
		if !game.fort_here(g) {labels = labels[:2]}
		gfx.text(16, y + 28, "DO YOU WANT TO", TEXT)
		choices(y + 40, labels, ID_ACT)
	case .Fort:
		names := [6]string{"", "", "FOOD", "BULLETS (33 A DOLLAR)", "CLOTHING", "MISC. SUPPLIES"}
		gfx.text(16, y, "ENTER WHAT YOU WISH TO SPEND ON THE FOLLOWING", TEXT)
		gfx.text(16, y + 16, fmt.tprintf("%s: $%s_", names[g.fort_item], string(app.entry[:app.nentry])), GOLD, 2)
		gfx.text(16, y + 40, "PRICES ARE HIGHER AT THE FORTS.", DIM)
		keypad(y + 60)
	case .Eat:
		trail_map(y)
		gfx.text(16, y + 28, "DO YOU WANT TO EAT", TEXT)
		choices(y + 40, {"(1) POORLY", "(2) MODERATELY", "(3) WELL"}, ID_EAT)
	case .Tactics:
		gfx.text(16, y, "TACTICS", TEXT)
		choices(y + 12, {"(1) RUN", "(2) ATTACK", "(3) CONTINUE", "(4) CIRCLE WAGONS"}, ID_TAC)
		gfx.text(200, y + 20, "IF YOU RUN YOU'LL GAIN DISTANCE", DIM)
		gfx.text(200, y + 32, "BUT TIRE YOUR OXEN.", DIM)
		gfx.text(200, y + 50, "IF YOU CIRCLE YOU'LL LOSE TIME", DIM)
		gfx.text(200, y + 62, "BUT BE RELATIVELY SAFE.", DIM)
	case .Shoot:
		if word_showing() {
			left := game.shot_limit(g) - shot_ticks()
			frac := f32(max(left, 0)) / f32(game.shot_limit(g))
			gfx.rect(16, y, int(f32(W - 32) * frac), 6, frac > 0.3 ? GOLD : RED)
			gfx.text(16, y + 12, fmt.tprintf("TYPE %s, THEN THE SPACE BAR!", g.word), TEXT, 2)
		} else {
			gfx.text(16, y + 12, "GET READY...", DIM, 2)
		}
		for i in 0 ..< len(SHOT_KEYS) {
			gfx.button(16 + i * 34, y + 44, string([]u8{SHOT_KEYS[i]}), ID_LETTER + i, TEXT, BTN, 2)
		}
		gfx.button(16, y + 76, "FIRE (SPACE)", ID_FIRE, INK, GOLD, 2)
	case .Ack:
		trail_map(y)
		gfx.button(16, y + 40, "GO ON (ENTER)", ID_OK, INK, GOLD, 2)
	case .Funeral:
		gfx.text(16, y, "WOULD YOU LIKE A FANCY FUNERAL?", TEXT)
		gfx.button(16, y + 20, "YES", ID_YES, TEXT, BTN, 2)
		gfx.button(90, y + 20, "NO", ID_NO, TEXT, BTN, 2)
	case .Kin:
		gfx.text(16, y, "WOULD YOU LIKE US TO INFORM YOUR NEXT OF KIN?", TEXT)
		gfx.button(16, y + 20, "YES", ID_YES, TEXT, BTN, 2)
		gfx.button(90, y + 20, "NO", ID_NO, TEXT, BTN, 2)
	case .Over:
		if g.arrived {gfx.text(16, y, fmt.tprintf("ARRIVED %s, 1847, IN %d TURNS.", game.date(g), g.t), GREEN)}
		gfx.text(16, y + 14, fmt.tprintf("TRIPS %d  ARRIVED %d  BEST %s", app.trips, app.arrivals, app.best_turns > 0 ? game.DATES[app.best_turns - 1] : "-"), DIM)
		gfx.button(16, y + 36, "NEW GAME (ENTER)", ID_OK, INK, GOLD, 2)
		gfx.button(300, y + 36, "MENU", ID_MENU, TEXT, BTN, 2)
	}
}

draw_buy :: proc(y: int) {
	names := [5]string{"YOUR OXEN TEAM ($200 - $300)", "FOOD", "AMMUNITION ($1 = 50 BULLETS)", "CLOTHING", "MISCELLANEOUS SUPPLIES"}
	gfx.text(16, y - 2, "HOW MUCH DO YOU WANT TO SPEND ON -", TEXT)
	for i in 0 ..< 5 {
		yy := y + 10 + i * 13
		lit := i == app.buy_field && !app.buy_confirm
		v := lit && app.nentry > 0 ? string(app.entry[:app.nentry]) : fmt.tprintf("%d", app.buy[i])
		gfx.text(24, yy, names[i], lit ? GOLD : TEXT)
		gfx.text(280, yy, fmt.tprintf("$%s%s", v, lit ? "_" : ""), lit ? GOLD : TEXT)
		gfx.zone(16, yy - 2, 340, 12, ID_FIELD + i)
	}
	left := 700
	for i in 0 ..< 5 {left -= app.buy[i]}
	gfx.text(360, y + 36, "YOU HAVE", DIM)
	gfx.text(360, y + 48, fmt.tprintf("%d DOLLARS", left), left < 0 ? RED : GREEN)
	gfx.text(360, y + 60, "LEFT.", DIM)
	if app.buy_confirm {
		gfx.text(16, y + 78, "ARE ALL OF THE AMOUNTS OK?", TEXT)
		gfx.button(240, y + 74, "YES", ID_YES, INK, GOLD, 2)
		gfx.button(310, y + 74, "NO", ID_NO, TEXT, BTN, 2)
	} else {
		keypad(y + 78)
	}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 24, "WESTWARD", GOLD, 3)
	gfx.text_c(W / 2, 54, "1847", GOLD, 3)
	lines := [?]string {
		"WILLIAM E. TAYLOR AND HIS FAMILY AND HUNDREDS OF OTHERS",
		"DID MAKE IT TO OREGON IN 1846. THOUSANDS CAME IN THE",
		"THREE DECADES FROM 1840 TO 1870. COULD YOU HAVE MADE IT?",
		"",
		"YOU HAVE JUST SPENT $200.00 FOR A NEW WAGON AND HAVE",
		"$700.00 LEFT FOR AN OXEN TEAM, FOOD AND SUPPLIES. THEN",
		"HUNT, STOP AT THE FORTS, EAT WELL OR POORLY, AND MEET",
		"WHAT THE TRAIL BRINGS. WHEN YOU MUST USE YOUR GUN, TYPE",
		"THE WORD SHOWN AND THE SPACE BAR, FAST.",
	}
	for l, i in lines {gfx.text(24, 100 + i * 14, l, TEXT)}
	gfx.button(W / 2 - 84, 250, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.trips > 0 {
		gfx.text_c(W / 2, 292, fmt.tprintf("TRIPS %d  ARRIVED %d  EARLIEST %s", app.trips, app.arrivals, app.best_turns > 0 ? game.DATES[app.best_turns - 1] : "-"), DIM)
	}
	gfx.text_c(W / 2, 430, "AFTER \"WESTWARD 1847\" BY JON C. SHERMAN", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, OCTOBER 1979).", DIM)
}
