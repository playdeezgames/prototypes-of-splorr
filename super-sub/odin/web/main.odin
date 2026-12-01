#+build js
package main

// Super Sub's page: drawing, keys and taps. Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 384
H :: 240
SX :: 3 // screen pixels per listing column
SY :: 4 // and per row
TOP :: 24

DEEP :: 0x06182c
WATER_HI :: 0x174a6e
WATER_LO :: 0x0a2440
HUD :: 0x0b1220
TEXT :: 0xe6efe9
DIM :: 0x7f93a6
GOLD :: 0xf4c542
RED :: 0xe8503a
STEEL :: 0xb8c2cc
STEEL_DARK :: 0x6c7884
SUB :: 0xe2b23a
SUB_DARK :: 0x9a7420
MINE :: 0xcf4a3a
TORP :: 0xf7f2d0
SAND :: 0x3d3426
BTN :: 0x1c2a40

Screen :: enum {
	Title,
	Coin,
	Playing,
	Over,
}

Spark :: struct {
	x, y, vx, vy, t: f32,
	col:             u32,
}

App :: struct {
	screen:  Screen,
	level:   game.Level,
	g:       game.Game,
	t:       f32,
	banner:  string,
	banner_t: f32,
	sparks:  [64]Spark,
	best:    [game.Level]int,
	coins:   int,
	held_l:  bool,
	held_r:  bool,
	touch_l: bool,
	touch_r: bool,
}

app: App

ID_LEVEL :: 1 // + level
ID_COIN :: 10
ID_LEFT :: 20
ID_RIGHT :: 21
ID_FIRE :: 22
ID_MENU :: 23
ID_AGAIN :: 24

main :: proc() {
	buf: [32]u8
	for l in game.Level {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(l)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok && n >= 0 {app.best[l] = n}
		}
	}
	game.new_game(&app.g, 11, .Easy)
}

start :: proc() {
	seed := u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9)
	game.new_game(&app.g, seed, app.level)
	app.screen = .Playing
	app.held_l, app.held_r, app.touch_l, app.touch_r = false, false, false, false
	say(fmt.tprintf("THE EVILS OF THE %s OCEAN AWAIT", game.OCEANS[app.g.ocean]), 3)
	gfx.tone(330, 120, .Square, 0.04)
	gfx.tone(440, 160, .Square, 0.04, 130)
}

say :: proc(s: string, secs: f32) {
	// banners outlive the frame's temporary memory
	if len(app.banner) > 0 {delete(app.banner)}
	app.banner = strings.clone(s)
	app.banner_t = secs
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.banner_t > 0 {app.banner_t -= d}
	for &s in app.sparks {
		if s.t > 0 {
			s.t -= d
			s.x += s.vx * d
			s.y += s.vy * d
			s.vy += 30 * d
		}
	}
	if app.screen == .Playing {
		g := &app.g
		l := app.held_l || app.touch_l
		r := app.held_r || app.touch_r
		g.move = l && !r ? -1 : (r && !l ? 1 : 0)
		game.update(g, d)
		sounds()
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

cx :: proc(x: int) -> f32 {return f32(x * SX) + f32(SX) / 2}
cy :: proc(y: int) -> f32 {return f32(TOP + y * SY) + f32(SY) / 2}

burst :: proc(x, y: f32, n: int, col: u32) {
	k := 0
	for &s in app.sparks {
		if s.t <= 0 {
			a := f32(gfx.random()) * 6.283
			sp := 15 + f32(gfx.random()) * 55
			s = {x, y, sp * math.cos(a), sp * math.sin(a) - 20, 0.5 + f32(gfx.random()) * 0.7, col}
			k += 1
			if k >= n {break}
		}
	}
}

sounds :: proc() {
	g := &app.g
	ev := g.events
	g.events = {}
	if .Fire in ev {gfx.noise(90, 0.08); gfx.tone(220, 160, .Saw, 0.03)}
	if .Mine_Hit in ev {
		gfx.noise(220, 0.14)
		burst(cx(g.hit_at.x), cy(g.hit_at.y), 12, MINE)
	}
	if .Glance in ev {
		gfx.tone(140, 120, .Square, 0.05)
		burst(cx(g.hit_at.x), cy(g.hit_at.y), 8, STEEL)
		say("A GLANCING BLOW: AIM FOR THE STERN", 1.5)
	}
	if .Sunk in ev {
		gfx.noise(700, 0.25)
		gfx.tone(90, 600, .Saw, 0.06, 80)
		burst(cx(g.hit_at.x), cy(g.hit_at.y), 40, GOLD)
		say(fmt.tprintf("%s SUNK!", game.KIND_NAMES[g.sunk_kind]), 1.2)
	}
	if .New_Ship in ev {
		// the sonar ping
		gfx.tone(1200, 60, .Sine, 0.04)
		gfx.tone(1200, 220, .Sine, 0.015, 70)
	}
	if .Charge_Dropped in ev {gfx.tone(500, 90, .Triangle, 0.05); gfx.tone(380, 90, .Triangle, 0.05, 100)}
	if .Charge_Missed in ev {gfx.noise(260, 0.1)}
	if .Game_Over in ev {
		app.screen = .Over
		app.t = 0
		if g.destroyed {
			gfx.noise(900, 0.3)
			gfx.tone(70, 900, .Saw, 0.07)
			burst(cx(g.sub + 4), cy(game.TOWER_ROW), 50, SUB)
		} else {
			gfx.tone(392, 160, .Square, 0.04)
			gfx.tone(330, 160, .Square, 0.04, 170)
			gfx.tone(262, 300, .Square, 0.04, 340)
		}
		if g.score > app.best[g.level] {
			app.best[g.level] = g.score
			gfx.store_set(fmt.tprintf("best%d", int(g.level)), fmt.tprintf("%d", g.score))
		}
	}
}

// ---- input ----

to_title :: proc() {
	app.screen = .Title
	game.new_game(&app.g, 11, .Easy)
}

pick_level :: proc(l: game.Level) {
	app.level = l
	app.screen = .Coin
	app.coins = 0
}

coin :: proc() {
	app.coins += 1
	gfx.tone(1568, 50, .Square, 0.04)
	gfx.tone(2093, 90, .Square, 0.03, 55)
	if app.coins >= 1 {start()}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	c := int(code)
	if app.screen == .Playing {
		switch c {
		case gfx.KEY_LEFT, 'A':
			app.held_l = down != 0
		case gfx.KEY_RIGHT, 'D':
			app.held_r = down != 0
		}
	}
	if down != 1 {return}
	switch app.screen {
	case .Title:
		switch c {
		case '1':
			pick_level(.Easy)
		case '2':
			pick_level(.Hard)
		case '3':
			pick_level(.Very_Hard)
		case '4':
			pick_level(.Expert)
		}
	case .Coin:
		switch c {
		case '2', '5', gfx.KEY_ENTER, gfx.KEY_SPACE, 'C':
			coin()
		case gfx.KEY_ESCAPE:
			to_title()
		}
	case .Playing:
		switch c {
		case gfx.KEY_UP, gfx.KEY_SPACE, 'W':
			game.fire(&app.g)
		case gfx.KEY_ESCAPE:
			to_title()
		}
	case .Over:
		if app.t > 1 {
			if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {pick_level(app.level)}
			if c == gfx.KEY_ESCAPE {to_title()}
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {
		app.touch_l, app.touch_r = false, false
		return
	}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch app.screen {
	case .Title:
		if id >= ID_LEVEL && id < ID_LEVEL + 4 {pick_level(game.Level(id - ID_LEVEL))}
	case .Coin:
		if id == ID_COIN {coin()}
		if id == ID_MENU {to_title()}
	case .Playing:
		switch id {
		case ID_LEFT:
			app.touch_l = true
		case ID_RIGHT:
			app.touch_r = true
		case ID_FIRE:
			game.fire(&app.g)
		case ID_MENU:
			to_title()
		}
	case .Over:
		if app.t > 1 {
			if id == ID_AGAIN {pick_level(app.level)}
			if id == ID_MENU {to_title()}
		}
	}
}

// ---- drawing ----

draw :: proc() {
	gfx.begin_buttons()
	draw_world()
	switch app.screen {
	case .Title:
		draw_title()
	case .Coin:
		draw_coin()
	case .Playing:
		draw_hud()
		draw_controls()
	case .Over:
		draw_hud()
		draw_over()
	}
}

cell :: proc(x, y: int, col: u32) {
	gfx.rect(x * SX, TOP + y * SY, SX, SY, col)
}

draw_world :: proc() {
	g := &app.g
	gfx.clear(HUD)
	// the water, lighter near the surface
	for i in 0 ..< 12 {
		t := f32(i) / 11
		r := u32(f32(0x17) + (f32(0x06) - f32(0x17)) * t)
		gg := u32(f32(0x4a) + (f32(0x18) - f32(0x4a)) * t)
		b := u32(f32(0x6e) + (f32(0x2c) - f32(0x6e)) * t)
		gfx.rect(game.LEFT_WALL * SX, TOP + i * 16, (game.RIGHT_WALL - game.LEFT_WALL) * SX, 16, r << 16 | gg << 8 | b)
	}
	// the listing's box and the sea bed
	gfx.rect(game.LEFT_WALL * SX, TOP, (game.RIGHT_WALL - game.LEFT_WALL + 1) * SX, SY, STEEL_DARK)
	gfx.rect(game.LEFT_WALL * SX, TOP + game.BOTTOM * SY, (game.RIGHT_WALL - game.LEFT_WALL + 1) * SX, SY, SAND)
	gfx.rect(game.LEFT_WALL * SX, TOP, SX, (game.BOTTOM + 1) * SY, STEEL_DARK)
	gfx.rect(game.RIGHT_WALL * SX, TOP, SX, (game.BOTTOM + 1) * SY, STEEL_DARK)
	// the depth meter, as in the listing (10 to 140)
	gfx.text(0, TOP - 9, "METER", DIM)
	for i in 1 ..= 14 {
		y := TOP + (i * game.BOTTOM * SY) / 15
		s := fmt.tprintf("%d", i * 10)
		gfx.text(game.LEFT_WALL * SX - 2 - gfx.text_width(s), y - 3, s, DIM)
	}
	// bubbles drifting up
	for i in 0 ..< 10 {
		bx := 40 + (i * 37) % 320
		by := TOP + game.BOTTOM * SY - int(app.t * f32(8 + i % 5) + f32(i * 41)) % (game.BOTTOM * SY)
		gfx.rect(bx, by, 1, 1, 0x4f7ea0)
	}
	for m in g.mines {
		gfx.rect(m.x * SX, TOP + m.y * SY + 1, SX, SY - 2, MINE)
		if int(app.t * 2 + f32(m.x)) % 4 == 0 {gfx.rect(m.x * SX + 1, TOP + m.y * SY, 1, 1, 0xffb0a0)}
	}
	draw_ship()
	if g.charge.active {
		c := g.charge
		gfx.rect(c.x * SX, TOP + c.y * SY, SX, SY, 0x2a2a2a)
		gfx.rect(c.x * SX, TOP + c.y * SY, SX, 1, 0x9a9a9a)
	}
	if g.torpedo.active {
		tp := g.torpedo
		gfx.rect(tp.x * SX, TOP + tp.y * SY, SX, SY, TORP)
		gfx.rect(tp.x * SX + 1, TOP + (tp.y + 1) * SY, 1, SY * 2, 0x7fb0d0)
	}
	if !(app.screen == .Over && g.destroyed) {draw_sub()}
	for s in app.sparks {
		if s.t > 0 {gfx.rectf(s.x, s.y, 2, 2, s.col)}
	}
}

draw_ship :: proc() {
	g := &app.g
	s := g.ship
	if !s.active {return}
	n := game.SHIP_LEN[s.kind]
	for x in s.x ..< s.x + n {
		col := u32(STEEL)
		// the stern on the harder levels: where a hit counts
		if g.level != .Easy && game.in_kill_zone(g.level, s, x) {col = 0xd5dde4}
		cell(x, s.z, col)
	}
	lo, hi, ok := game.deck_cells(s, game.DECK1[s.kind])
	if ok {for x in lo ..= hi {cell(x, s.z - 1, STEEL_DARK)}}
	lo, hi, ok = game.deck_cells(s, game.DECK2[s.kind])
	if ok {for x in lo ..= hi {cell(x, s.z - 2, STEEL_DARK)}}
	// wake at the stern
	sx := game.stern_x(s) + (s.ltr ? -1 : 1)
	if int(app.t * 10) % 2 == 0 {gfx.rect(sx * SX, TOP + s.z * SY + 1, SX, 2, 0x8fc0dc)}
}

draw_sub :: proc() {
	g := &app.g
	k := g.sub
	gfx.rect(k * SX, TOP + game.HULL_ROW * SY, game.SUB_LEN * SX, SY, SUB)
	gfx.rect(k * SX + 1, TOP + game.HULL_ROW * SY + SY - 1, game.SUB_LEN * SX - 2, 1, SUB_DARK)
	gfx.rect((k + 3) * SX, TOP + game.TOWER_ROW * SY, 2 * SX, SY, SUB)
	gfx.rect((k + 4) * SX + 1, TOP + game.SCOPE_ROW * SY, 1, SY, SUB_DARK)
	// portholes
	for i in 0 ..< 3 {gfx.rect((k + 2 + i * 2) * SX + 1, TOP + game.HULL_ROW * SY + 1, 1, 1, SUB_DARK)}
}

draw_hud :: proc() {
	g := &app.g
	gfx.rect(0, 0, W, TOP - 10, HUD)
	gfx.text(6, 4, fmt.tprintf("TL %d", g.torpedoes), TORP)
	gfx.text(70, 4, fmt.tprintf("SD %d", g.sunk), GOLD)
	gfx.text_c(W / 2 + 40, 4, game.LEVEL_NAMES[g.level], DIM)
	s := fmt.tprintf("BEST %d", app.best[g.level])
	gfx.text(W - 6 - gfx.text_width(s), 4, s, DIM)
	if app.banner_t > 0 && app.banner != "" {
		bw := gfx.text_width(app.banner)
		gfx.rect(W / 2 - bw / 2 - 6, 60, bw + 12, 16, HUD)
		gfx.text_c(W / 2, 64, app.banner, GOLD)
	}
}

draw_controls :: proc() {
	g := &app.g
	y := H - 22
	gfx.rect(0, y - 2, W, 24, HUD)
	x := 4
	x += gfx.button(x, y, "< LEFT", ID_LEFT, TEXT, BTN) + 4
	gfx.button(x, y, "RIGHT >", ID_RIGHT, TEXT, BTN)
	gfx.button(W / 2 - 24, y, "MENU", ID_MENU, DIM, BTN)
	label := "^ FIRE"
	bw := gfx.text_width(label) + 8
	gfx.button(W - 4 - bw, y, label, ID_FIRE, game.can_fire(g) ? GOLD : DIM, BTN)
}

panel :: proc(x, y, w, h: int) {
	gfx.rect(x, y, w, h, HUD)
	gfx.frame(x, y, w, h, DIM)
}

draw_title :: proc() {
	gfx.rect(0, 0, W, TOP - 10, HUD)
	panel(40, 30, W - 80, 172)
	gfx.text_c(W / 2, 40, "SUPER SUB", GOLD, 3)
	gfx.text_c(W / 2, 70, "SINK THE SHIPS OVERHEAD, DODGE THEIR", TEXT)
	gfx.text_c(W / 2, 80, "DEPTH CHARGES, MIND THE MINES.", TEXT)
	gfx.text_c(W / 2, 92, "ARROWS MOVE  UP OR SPACE FIRES", DIM)
	for l in game.Level {
		i := int(l)
		bx := 60 + (i % 2) * 140
		by := 108 + (i / 2) * 22
		gfx.button(bx, by, fmt.tprintf("%d %s (%d)", i + 1, game.LEVEL_NAMES[l], game.TORPEDOES[l]), ID_LEVEL + i, TEXT, BTN)
	}
	gfx.text_c(W / 2, 156, "HARDER LEVELS: FEWER TORPEDOES, HIT NEARER", DIM)
	gfx.text_c(W / 2, 166, "THE STERN (SHOWN LIGHTER)", DIM)
	gfx.text_c(W / 2, 182, "AFTER \"SUPER SUB\" BY MICHAEL WINTER", DIM)
	gfx.text_c(W / 2, 192, "(SOFTSIDE, MAY 1979)", DIM)
}

draw_coin :: proc() {
	gfx.rect(0, 0, W, TOP - 10, HUD)
	panel(70, 70, W - 140, 90)
	gfx.text_c(W / 2, 84, game.LEVEL_NAMES[app.level], GOLD)
	gfx.text_c(W / 2, 100, "DEPOSIT 25 CENTS TO PLAY", TEXT)
	gfx.button(W / 2 - 24, 118, " 25c ", ID_COIN, GOLD, BTN)
	gfx.text_c(W / 2, 144, "(IT'S ON THE HOUSE: PRESS ENTER)", DIM)
	gfx.button(78, 136, "MENU", ID_MENU, DIM, BTN)
}

draw_over :: proc() {
	g := &app.g
	panel(30, 64, W - 60, 110)
	if g.destroyed {
		gfx.text_c(W / 2, 74, "YOU BLEW IT, CAPTAIN!", RED)
		gfx.text_c(W / 2, 90, fmt.tprintf("YOU SANK %d SHIPS", g.sunk), TEXT)
	} else {
		gfx.text_c(W / 2, 74, "ALL TORPEDOES EXPENDED, CAPTAIN", GOLD)
		gfx.text_c(W / 2, 90, fmt.tprintf("%d SHIPS WITH %d TORPEDOES", g.sunk, game.TORPEDOES[g.level]), TEXT)
		if game.BONUS[g.level] > 0 {
			gfx.text_c(W / 2, 102, fmt.tprintf("LEVEL BONUS %d: RATING %d", game.BONUS[g.level], g.score), TEXT)
		}
		r := game.rating(g.score)
		// two lines at the first space past the middle
		cut := len(r)
		if len(r) > 40 {
			for i in len(r) / 2 ..< len(r) {if r[i] == ' ' {cut = i; break}}
		}
		gfx.text_c(W / 2, 118, r[:cut], DIM)
		if cut < len(r) {gfx.text_c(W / 2, 128, r[cut + 1:], DIM)}
	}
	if app.t > 1 {
		gfx.button(80, 148, "AGAIN", ID_AGAIN, TEXT, BTN)
		gfx.button(W - 80 - 48, 148, "MENU", ID_MENU, DIM, BTN)
	}
}
