#+build js
package main

// Convoy's pages: loading, the map, three fights, the evening and the port. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x0a1420
SEA :: 0x14304c
LAND :: 0x5c6448
ICE :: 0xc4d8e4
TEXT :: 0xdce6ee
DIM :: 0x8098ac
FAINT :: 0x40586c
GOLD :: 0xf6c040
WHITE :: 0xffffff
BTN :: 0x20405c
INK :: 0x0a1420
RED :: 0xf06048
GREEN :: 0x68d088
SCOPE :: 0x04180c
SCOPE_LINE :: 0x18482c

LENGTHS := [3]int{1, 6, 18}
LENGTH_NAME := [3]string{"1 VOYAGE", "6 VOYAGES", "THE WHOLE 18"}
COLOR := [game.Cargo]u32{.Fuel = 0xe8843c, .Ammo = 0xe05050, .Tanks = 0x90a850, .Planes = 0x9cc4e0, .Ore = 0xa87860, .Food = 0xe8d070, .Grain = 0xd0a850, .Timber = 0x88603c}
SHORT := [game.Cargo]string{.Fuel = "FU", .Ammo = "AM", .Tanks = "TA", .Planes = "PL", .Ore = "OR", .Food = "FO", .Grain = "GR", .Timber = "TI"}

App :: struct {
	playing: bool,
	size:    int, // of LENGTHS
	g:       game.Game,
	banner:  string,
	color:   u32,
	pause:   f32, // the fight waits for the banner
	fell:    bool,
	record:  bool,
	held:    [4]bool, // left, up, right, down
	t:       f32,
	kept:    bool,
	best:    [3]int,
	msg:     [96]u8,
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_KEPT :: 3
ID_UNDO :: 4
ID_FILL :: 5
ID_YES :: 6
ID_NO :: 7
ID_NEXT :: 8
ID_DROP :: 9
ID_SIZE :: 10
ID_CARGO :: 20
ID_PORT :: 30
ID_EVENING :: 34
ID_UP :: 38
ID_DOWN :: 39
ID_STEP :: 40 // nine
ID_FIELD :: 50

main :: proc() {
	buf: [16]u8
	for i in 0 ..< 3 {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", LENGTHS[i]), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[i] = n}
		}
	}
	app.size = 1
	look()
}

look :: proc() {
	buf: [256]u8
	h: game.Game
	v, ok := gfx.store_get("career", buf[:])
	app.kept = ok && game.restore(&h, v)
}

say :: proc(s: string, col: u32, time: f32 = 1.3) {
	n := copy(app.msg[:], s)
	app.banner, app.color, app.pause = string(app.msg[:n]), col, time
}

play :: proc() {
	game.start(&app.g, LENGTHS[app.size], u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	enter()
}

go_on :: proc() {
	buf: [256]u8
	if v, ok := gfx.store_get("career", buf[:]); !ok || !game.restore(&app.g, v) {return}
	for l, i in LENGTHS {if l == app.g.length {app.size = i}}
	enter()
}

enter :: proc() {
	app.playing, app.record, app.held, app.banner, app.pause = true, false, {}, "", 0
	gfx.store_set("career", game.save(&app.g))
	for f, i in ([3]f32{196, 262, 330}) {gfx.tone(f, 160, .Triangle, 0.08, f32(i) * 150)}
}

news_text :: proc(i: game.Item) -> (string, u32) {
	c := game.CARGO[i.cargo]
	switch i.what {
	case .None:
	case .Plane_Down:
		return "AIRCRAFT SHOT DOWN.", GREEN
	case .Bombs_Missed:
		return "THE BOMBS FELL WIDE.", TEXT
	case .Ship_Sunk:
		return fmt.tprintf("A SHIP WAS SUNK. SHE CARRIED %s.", c), RED
	case .Ship_Damaged:
		return fmt.tprintf("A SHIP WITH %s IS DAMAGED.", c), GOLD
	case .Turned_Back:
		return fmt.tprintf("THE SHIP WITH %s TURNED BACK TO BRITAIN.", c), GOLD
	case .Limped_On:
		return fmt.tprintf("THE SHIP WITH %s KEPT UP AFTER ALL.", c), GREEN
	case .Lost_Behind:
		return fmt.tprintf("THE SHIP WITH %s WAS LEFT BEHIND, AND LOST.", c), RED
	case .Repaired:
		return "THE DAMAGED SHIP IS REPAIRED. FULL SPEED AGAIN.", GREEN
	case .Sub_Sunk:
		return "SUBMARINE SUNK!", GREEN
	case .Sub_Escaped:
		return "THE SUBMARINE GOT AWAY.", TEXT
	case .Torpedo_Missed:
		return "A TORPEDO RAN PAST AND HIT NOTHING.", TEXT
	case .Drill_Good:
		return "THE DRILL WENT WELL.", GREEN
	case .Drill_Bad:
		return "THE DRILL WENT BADLY.", GOLD
	case .Quiet_Day:
		return "A QUIET DAY. NOTHING SEEN.", TEXT
	}
	return "", TEXT
}

// After anything that may have moved the game on: say what happened and what is coming.
after :: proc(was: game.Phase, had: int, had_points: int) {
	g := &app.g
	if g.phase == was && g.n_news == had && was != .Air {return}
	last := g.n_news > 0 ? g.news[g.n_news - 1] : game.Item{}
	s, col := news_text(last)
	if last.what == .Ship_Sunk || last.what == .Lost_Behind {
		gfx.noise(700, 0.16)
		gfx.tone(110, 500, .Saw, 0.06)
	}
	#partial switch g.phase {
	case .Air:
		what := g.drill ? "AIR DRILL" : "AIRCRAFT APPROACHING"
		say(last.what != .None && !g.drill && (was == .Air || was == .Repair) ? s : what, was == .Air ? col : GOLD)
		if was != .Air {for i in 0 ..< 3 {gfx.tone(i % 2 == 0 ? 520 : 390, 170, .Square, 0.05, f32(i) * 180)}}
	case .Radar:
		if was != .Radar {
			say(g.drill ? "SUBMARINE DRILL" : "A SUBMARINE IS NEAR!", GOLD)
			for i in 0 ..< 3 {gfx.tone(300, 110, .Square, 0.05, f32(i) * 200)}
		}
	case .Sonar:
		say("ALMOST OVER IT. USE THE SONAR.", GREEN, 1.6)
	case .Rerun, .Repair:
		gfx.tone(180, 250, .Square, 0.05)
	case .Port:
		up := g.ships > 0
		for i in 0 ..< 5 {gfx.tone(up ? 262 + f32(i) * 66 : 262 - f32(i) * 30, 180, .Triangle, 0.08, f32(i) * 160)}
		if g.rank > g.before {for f, i in ([4]f32{523, 659, 784, 1047}) {gfx.tone(f, 160, .Square, 0.05, 900 + f32(i) * 140)}}
	}
}

do_step :: proc(d: [2]int) {
	g := &app.g
	was, had, pts := g.phase, g.n_news, g.points
	ok := false
	#partial switch g.phase {
	case .Sea:
		ok = game.move(g, d)
	case .Radar:
		if app.pause > 0 {return}
		ok = game.radar_move(g, d)
	case:
		return
	}
	if ok {gfx.tone(was == .Sea ? 165 : 880, 40, was == .Sea ? .Triangle : .Sine, 0.07)} else {gfx.tone(110, 90, .Square, 0.04)}
	after(was, had, pts)
}

choose :: proc(yes: bool) {
	g := &app.g
	was, had, pts := g.phase, g.n_news, g.points
	if g.phase == .Repair {game.repair(g, yes)} else {game.rerun(g, yes)}
	after(was, had, pts)
}

evening :: proc(i: int) {
	g := &app.g
	ok := false
	was, had, pts := g.phase, g.n_news, g.points
	switch i {
	case 0:
		ok = game.drill_air(g)
	case 1:
		ok = game.drill_sub(g)
	case 2:
		ok = game.morning(g)
	}
	if !ok {return}
	if i == 2 {gfx.tone(330, 90, .Triangle, 0.07)} else {after(was, had, pts)}
}

next :: proc() {
	g := &app.g
	app.fell = game.next_voyage(g)
	if g.phase == .Done {
		gfx.store_set("career", "")
		app.record = g.points > app.best[app.size]
		if app.record {
			app.best[app.size] = g.points
			gfx.store_set(fmt.tprintf("best%d", g.length), fmt.tprintf("%d", g.points))
		}
		for f, i in ([6]f32{392, 392, 523, 659, 523, 784}) {gfx.tone(f, 170, .Square, 0.05, f32(i) * 170)}
		return
	}
	gfx.store_set("career", game.save(g))
	if app.fell {
		say("MURMANSK HAS FALLEN FOR WANT OF SUPPLIES.", RED, 3)
		gfx.tone(131, 900, .Saw, 0.05)
	}
}

load :: proc(c: game.Cargo) {
	if game.load(&app.g, c) {gfx.tone(220 + f32(app.g.ships) * 14, 60, .Triangle, 0.08)} else {gfx.tone(110, 90, .Square, 0.04)}
}

sail :: proc(p: game.Port) {
	if game.sail(&app.g, p) {gfx.tone(98, 700, .Saw, 0.05); app.pause = 0} else {gfx.tone(110, 90, .Square, 0.04)}
}

fire :: proc(at: [2]f32) {
	if app.pause <= 0 && game.shoot(&app.g, at) {gfx.noise(90, 0.1)}
}

drop :: proc() {
	if app.pause <= 0 && game.drop(&app.g) {gfx.tone(420, 500, .Sine, 0.06); gfx.tone(300, 500, .Sine, 0.05, 400)}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.pause = max(app.pause - d, 0)
	g := &app.g
	if app.playing && app.pause <= 0 && (g.phase == .Air || g.phase == .Sonar) {
		was, had, pts := g.phase, g.n_news, g.points
		planes := g.planes
		if g.phase == .Air {
			v := [2]f32{f32(int(app.held[2]) - int(app.held[0])), f32(int(app.held[3]) - int(app.held[1]))} * 55 * d
			g.air.sight.x = clamp(g.air.sight.x + v.x, 0, game.SKY_W)
			g.air.sight.y = clamp(g.air.sight.y + v.y, 0, game.SKY_H)
		}
		e := g.phase == .Air ? game.air_step(g, d) : game.sonar_step(g, d)
		switch e {
		case .None:
		case .Burst:
			gfx.noise(140, 0.1)
		case .Down:
			gfx.noise(300, 0.14)
			gfx.tone(700, 300, .Saw, 0.05)
			gfx.tone(350, 500, .Saw, 0.05, 300)
		case .Bombs:
			for i in 0 ..< 3 {gfx.noise(250, 0.12, f32(i) * 160)}
		case .Ping:
			gfx.tone(1100, 60, .Sine, 0.05)
			gfx.tone(900, 60, .Sine, 0.03, clamp(game.echo(&g.sonar) * 9, 20, 390))
		case .Boom:
			gfx.noise(500, 0.12)
		case .Blast:
			gfx.noise(900, 0.18)
			gfx.tone(90, 700, .Saw, 0.06)
		}
		if g.phase != was || g.n_news != had || g.planes != planes {after(was, had, pts)}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

STEPS := [9][2]int{{-1, 1}, {0, 1}, {1, 1}, {-1, 0}, {0, 0}, {1, 0}, {-1, -1}, {0, -1}, {1, -1}} // as on a number pad

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	arrow := -1
	switch c {
	case gfx.KEY_LEFT:
		arrow = 0
	case gfx.KEY_UP:
		arrow = 1
	case gfx.KEY_RIGHT:
		arrow = 2
	case gfx.KEY_DOWN:
		arrow = 3
	}
	if arrow >= 0 {app.held[arrow] = down != 0}
	if down == 0 {return}
	g := &app.g
	if !app.playing {
		if down != 1 {return}
		switch c {
		case '1' ..= '3':
			app.size = c - '1'
		case 'C':
			if app.kept {go_on()}
		case gfx.KEY_ENTER, gfx.KEY_SPACE:
			play()
		}
		return
	}
	if c == gfx.KEY_ESCAPE {
		app.playing = false
		look()
		return
	}
	switch g.phase {
	case .Loading:
		switch c {
		case '1' ..= '8':
			load(game.Cargo(c - '1'))
		case gfx.KEY_BACKSPACE:
			game.unload(g)
		case 'F':
			game.fill(g)
		case 'M':
			sail(.Murmansk)
		case 'A':
			sail(.Archangel)
		}
	case .Sea, .Radar:
		if c >= '1' && c <= '9' {do_step(STEPS[c - '1'])}
		if arrow >= 0 {do_step({arrow == 0 ? -1 : arrow == 2 ? 1 : 0, arrow == 1 ? -1 : arrow == 3 ? 1 : 0})}
	case .Air:
		if c == gfx.KEY_SPACE || c == gfx.KEY_ENTER {fire(g.air.sight)}
	case .Sonar:
		if arrow == 1 {game.set_depth(g, g.sonar.set - 1)}
		if arrow == 3 {game.set_depth(g, g.sonar.set + 1)}
		if down == 1 && (c == gfx.KEY_SPACE || c == gfx.KEY_ENTER) {drop()}
	case .Rerun, .Repair:
		if c == 'Y' {choose(true)} else if c == 'N' {choose(false)}
	case .Evening:
		if down != 1 {return}
		if c >= '1' && c <= '3' {evening(c - '1')} else if c == gfx.KEY_ENTER {evening(2)}
	case .Port:
		if c == gfx.KEY_ENTER && down == 1 {next()}
	case .Done:
		if c == gfx.KEY_ENTER && down == 1 {app.playing = false; look()}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	g := &app.g
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		play()
	case ID_KEPT:
		go_on()
	case ID_MENU:
		app.playing = false
		look()
	case ID_SIZE ..< ID_SIZE + 3:
		app.size = id - ID_SIZE
	case ID_CARGO ..< ID_CARGO + 8:
		load(game.Cargo(id - ID_CARGO))
	case ID_UNDO:
		game.unload(g)
	case ID_FILL:
		game.fill(g)
	case ID_PORT, ID_PORT + 1:
		sail(game.Port(id - ID_PORT))
	case ID_YES:
		choose(true)
	case ID_NO:
		choose(false)
	case ID_NEXT:
		next()
	case ID_DROP:
		drop()
	case ID_UP:
		game.set_depth(g, g.sonar.set - 1)
	case ID_DOWN:
		game.set_depth(g, g.sonar.set + 1)
	case ID_EVENING ..< ID_EVENING + 3:
		evening(id - ID_EVENING)
	case ID_STEP ..< ID_STEP + 9:
		do_step(STEPS[id - ID_STEP])
	case ID_FIELD:
		#partial switch g.phase {
		case .Air:
			fire({(x - AX) / AS, (y - AY) / AS})
		case .Sonar:
			game.set_depth(g, int((y - SY) / SS + 0.5))
		case .Sea:
			toward({int(x - MX) / MW, int(y - MY) / MH} - g.at)
		case .Radar:
			toward({int(x - RX) / RS, int(y - RY) / RS} - g.radar.you)
		}
	}
}

// A tap on the map is a step in the nearest of the eight directions.
toward :: proc(d: [2]int) {
	s := [2]int{game.sgn(d.x), game.sgn(d.y)}
	if abs(d.x) > 2 * abs(d.y) {s.y = 0} else if abs(d.y) > 2 * abs(d.x) {s.x = 0}
	do_step(s)
}

// ---- drawing ----

head :: proc(title: string) {
	g := &app.g
	gfx.text(10, 8, title, GOLD)
	s := fmt.tprintf("VOYAGE %d OF %d  %s %d", g.voyage + 1, g.length, game.SEASON[game.season(g)], game.year(g))
	gfx.text(W - 10 - gfx.text_width(s), 8, s, TEXT)
	gfx.text(10, 22, game.RANK[g.rank], DIM)
	s = fmt.tprintf("%d POINTS", g.points)
	gfx.text(W - 10 - gfx.text_width(s), 22, s, DIM)
}

menu :: proc() {gfx.button(W - 52, 458, "MENU", ID_MENU, TEXT, BTN)}

big :: proc(x, y, w, h: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, on ? bg : 0x142434)
	gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? fg : FAINT)
	if on {gfx.zone(x, y, w, h, id)}
}

banner :: proc(y: int) {
	if app.pause <= 0 || app.banner == "" {return}
	gfx.rect(0, y, W, 34, 0x000000)
	gfx.text_c(W / 2, y + 13, app.banner, app.color)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	switch app.g.phase {
	case .Loading:
		draw_loading()
	case .Sea:
		draw_sea()
	case .Air:
		draw_air()
	case .Radar:
		draw_radar()
	case .Sonar:
		draw_sonar()
	case .Rerun, .Repair, .Evening:
		draw_evening()
	case .Port:
		draw_port()
	case .Done:
		draw_done()
	}
	menu()
}

// The place in the formation: the first three in the middle, six above and below them, six at the ends.
slot :: proc(i: int) -> [2]int {
	if i < 3 {return {1 + i, 1}}
	if i < 9 {return {1 + (i - 3) % 3, (i - 3) / 3 * 2}}
	return {(i - 9) % 2 * 4, (i - 9) / 2}
}

formation :: proc(x, y: int, s := 1) {
	g := &app.g
	for i in 0 ..< game.SHIPS {
		p := slot(i)
		px, py := x + p.x * 44, y + p.y * 32
		if i < g.ships {
			hull(px, py + 4, COLOR[g.ship[i]])
			gfx.text_c(px + 19, py + 20, SHORT[g.ship[i]], TEXT)
		} else {gfx.frame(px + 4, py + 6, 30, 12, FAINT)}
	}
}

hull :: proc(x, y: int, col: u32) {
	gfx.rect(x + 2, y + 7, 34, 4, 0x8898a4)
	gfx.rect(x + 5, y + 11, 28, 3, 0x687884)
	gfx.rect(x + 14, y + 1, 7, 6, 0xb0bcc4)
	gfx.rect(x + 6, y + 4, 6, 3, col)
	gfx.rect(x + 23, y + 4, 9, 3, col)
}

draw_loading :: proc() {
	g := &app.g
	head("LOAD THE CONVOY")
	gfx.text(10, 44, "WHAT RUSSIA NEEDS", DIM)
	m := game.limit(g)
	for c, i in game.Cargo {
		y := 58 + i * 28
		n := game.left_after(g, c)
		gfx.rect(8, y, 262, 25, BTN)
		gfx.rect(8, y, 5, 25, COLOR[c])
		gfx.text(18, y + 9, fmt.tprintf("%d %s", i + 1, game.CARGO[c]), TEXT)
		gfx.rect(100, y + 7, 120, 11, INK)
		gfx.rect(100, y + 7, n * 120 / 1000, 11, n > m ? RED : COLOR[c])
		gfx.rect(100 + m * 120 / 1000, y + 4, 2, 17, WHITE)
		s := fmt.tprintf("%d", n)
		gfx.text(264 - gfx.text_width(s), y + 9, s, n > m ? RED : TEXT)
		gfx.zone(8, y - 1, 262, 27, ID_CARGO + i)
	}
	gfx.text(286, 44, fmt.tprintf("SHIP %d OF %d", min(g.ships + 1, 15), game.SHIPS), GOLD)
	formation(286, 62)
	gfx.text(286, 168, "THE FIRST THREE ARE SAFEST,", DIM)
	gfx.text(286, 180, "THE LAST SIX LEAST SAFE.", DIM)
	gfx.text(286, 200, fmt.tprintf("ESCORTS: %d", g.escorts), TEXT)
	big(286, 220, 100, 28, "UNDO", ID_UNDO, g.ships > 0)
	big(394, 220, 110, 28, "F: FILL UP", ID_FILL, g.ships < game.SHIPS)
	y := 296
	if g.fallen {gfx.text(10, y, "MURMANSK HAS FALLEN. ONLY ARCHANGEL IS LEFT.", RED)} else {
		n := game.critical(g)
		gfx.text(10, y, "WHITE MARK: WHAT RUSSIA CAN BEAR. 50 LESS EACH VOYAGE.", DIM)
		gfx.text(10, y + 14, fmt.tprintf("MURMANSK FALLS IF MORE THAN TWO NEEDS ARE OVER IT. NOW: %d.", n), n > 2 ? RED : TEXT)
	}
	gfx.text(10, y + 34, "FUEL AND AMMO SINK AT THE FIRST HIT. OTHERS MAY SURVIVE ONE.", DIM)
	big(8, 356, 244, 40, "M: SAIL FOR MURMANSK", ID_PORT, g.ships > 0 && !g.fallen, INK, GOLD)
	big(260, 356, 244, 40, "A: SAIL FOR ARCHANGEL", ID_PORT + 1, g.ships > 0, INK, GOLD)
	gfx.text(12, 404, "10 DAYS TO BE ON TIME", DIM)
	gfx.text(264, 404, g.fallen ? "12 DAYS TO BE ON TIME" : "12 DAYS, AND 300 POINTS", DIM)
	gfx.text(10, 430, "TAP A CARGO TO LOAD A SHIP WITH IT, OR 1 TO 8.", TEXT)
	banner(200)
}

MX, MY :: 21, 38
MW, MH :: 10, 21

draw_map :: proc() {
	g := &app.g
	s := game.season(g)
	for y in 0 ..< game.ROWS {
		for x in 0 ..< game.COLS {
			c := game.LAND[y][x]
			col: u32 = c != '.' ? LAND : game.ice(s, {x, y}) ? ICE : SEA
			gfx.rect(MX + x * MW, MY + y * MH, MW, MH, col)
		}
	}
	gfx.text(MX + 10, MY + 4 * MH + 6, "ICELAND", INK)
	gfx.text(MX + 74, MY + 10 * MH + 8, "BRITAIN", INK)
	gfx.text(MX + 270, MY + 6 * MH + 4, "NORWAY", INK)
	gfx.text(MX + 390, MY + 6 * MH + 4, "RUSSIA", INK)
	for b in game.BASES {
		x, y := MX + b.x * MW, MY + b.y * MH
		gfx.rect(x + 1, y + 9, 9, 3, 0x1c1c1c)
		gfx.rect(x + 4, y + 5, 3, 11, 0x1c1c1c)
	}
	for h, p in game.HARBOR {
		if p == .Murmansk && g.fallen {continue}
		x, y := MX + h.x * MW, MY + h.y * MH
		on := p == g.port && int(app.t * 3) % 2 == 0
		gfx.rect(x - 1, y + 3, 12, 14, on ? WHITE : GOLD)
		gfx.text(x + 2, y + 6, p == .Murmansk ? "M" : "A", INK)
	}
}

pad :: proc(x, y: int, can: proc(d: [2]int) -> bool) {
	NAMES := [9]string{"SW", "S", "SE", "W", "WAIT", "E", "NW", "N", "NE"}
	for d, i in STEPS {
		big(x + (d.x + 1) * 58, y + (d.y + 1) * 42, 55, 39, NAMES[i], ID_STEP + i, can(d))
	}
}

draw_sea :: proc() {
	g := &app.g
	head(fmt.tprintf("DAY %d, FOR %s", g.day, game.PORT[g.port]))
	draw_map()
	gfx.zone(MX, MY, game.COLS * MW, game.ROWS * MH, ID_FIELD)
	for b in g.boat[:g.boats] {
		x, y := MX + b.x * MW, MY + b.y * MH
		gfx.rect(x - 1, y + 10, 12, 4, RED)
		gfx.rect(x + 3, y + 6, 4, 4, RED)
		gfx.rect(x + 5, y + 2, 1, 4, RED)
	}
	x, y := MX + g.at.x * MW, MY + g.at.y * MH
	gfx.rect(x - 2, y + 9, 14, 5, WHITE)
	gfx.rect(x + 2, y + 4, 5, 5, GOLD)
	if int(app.t * 2) % 2 == 0 {gfx.frame(x - 5, y, 20, 19, GOLD)}
	pad(14, 288, proc(d: [2]int) -> bool {return d == {} || game.can_move(&app.g, d)})
	tx := 206
	late := g.day - game.DUE[g.port]
	gfx.text(tx, 292, fmt.tprintf("%d MOVE%s LEFT TODAY%s", g.moves, g.moves == 1 ? "" : "S", g.slow ? ", GOING SLOW" : ""), GOLD)
	gfx.text(tx, 310, late > 0 ? fmt.tprintf("%d DAY%s LATE: 250 POINTS A DAY", late, late == 1 ? "" : "S") : fmt.tprintf("DUE ON DAY %d", game.DUE[g.port]), late > 0 ? RED : TEXT)
	gfx.text(tx, 328, fmt.tprintf("%d OF %d SHIPS, %d ESCORT%s", g.ships, g.log.sailed, g.escorts, g.escorts == 1 ? "" : "S"), TEXT)
	r := game.air_risk(g, g.at)
	gfx.text(tx, 350, fmt.tprintf("AIRCRAFT HERE TONIGHT: %d IN 100", r), r >= 30 ? RED : r > 0 ? GOLD : GREEN)
	near := 99
	for b in g.boat[:g.boats] {near = min(near, game.far(b, g.at))}
	gfx.text(tx, 368, near > 6 ? "NO SUBMARINE NEAR" : fmt.tprintf("NEAREST SUBMARINE: %d SQUARES", near), near <= 3 ? RED : near <= 6 ? GOLD : GREEN)
	gfx.text(tx, 392, "AIRFIELDS ARE BLACK, SUBMARINES", DIM)
	gfx.text(tx, 404, "RED. THEY MOVE AT NIGHT.", DIM)
	gfx.text(14, 424, "TAP THE MAP OR THE PAD, OR KEYS 1 TO 9 AS ON A NUMBER PAD.", DIM)
	gfx.text(14, 438, "ARROWS TOO.", DIM)
	banner(140)
}

AX, AY :: 6, 40
AS :: 5

draw_air :: proc() {
	g := &app.g
	a := &g.air
	head(g.drill ? "AIR DRILL" : fmt.tprintf("AIRCRAFT: %d TO COME", g.planes))
	winter := game.season(g) == .Winter
	gfx.rect(AX, AY, 500, 250, winter ? 0x283c5c : 0x5888ac)
	for i in 0 ..< 5 {
		x := AX + (i * 113 + 30 + int(app.t * f32(3 + i))) % 440
		gfx.rect(x, AY + 24 + i * 37, 58, 8, winter ? 0x3c5070 : 0x88acc4)
		gfx.rect(x + 12, AY + 18 + i * 37, 30, 6, winter ? 0x3c5070 : 0x88acc4)
	}
	gfx.zone(AX, AY, 500, 250, ID_FIELD)
	// the plane
	px, py := AX + a.at.x * AS, AY + a.at.y * AS
	if px > -20 && px < 530 && app.pause <= 0 {
		part :: proc(x, y, w, h: f32, c: u32) {
			l, r := max(x, AX), min(x + w, AX + 500)
			if r > l {gfx.rectf(l, y, r - l, h, c)}
		}
		c: u32 = a.hit > 0 && int(app.t * 16) % 2 == 0 ? RED : 0x202428
		part(px - 18, py - 2, 36, 6, c)
		part(px - 6, py - 14, 9, 30, c)
		part(px - 20, py - 8, 5, 15, c)
		part(px + 14, py - 1, 6, 4, 0x687078)
		if a.hit > 0 {for i in 0 ..< 5 {part(px - 22 - f32(i) * 9, py - 4 - f32(i) * 7, 8, 8, 0x484848)}}
	}
	if a.shell > 0 {
		k := a.shell / game.FLIGHT
		x := AX + a.mark.x * AS
		gfx.rectf(x + (AX + 250 - x) * k - 2, AY + a.mark.y * AS + (250 - a.mark.y * AS) * k - 2, 4, 4, GOLD)
	}
	if a.flash > 0 {
		x, y := AX + a.mark.x * AS, AY + a.mark.y * AS
		r := f32(game.BURST * AS)
		gfx.rectf(x - r, y - r * 0.5, 2 * r, r, 0x606468)
		gfx.rectf(x - r * 0.5, y - r, r, 2 * r, 0x606468)
		gfx.rectf(x - r * 0.4, y - r * 0.4, r * 0.8, r * 0.8, GOLD)
	}
	sx, sy := AX + int(a.sight.x * AS), AY + int(a.sight.y * AS)
	col: u32 = a.reload > 0 ? 0x984030 : WHITE
	gfx.frame(sx - 12, sy - 12, 24, 24, col)
	gfx.rect(sx - 18, sy, 12, 1, col)
	gfx.rect(sx + 6, sy, 12, 1, col)
	gfx.rect(sx, sy - 18, 1, 12, col)
	gfx.rect(sx, sy + 6, 1, 12, col)
	// the convoy below; whatever leaned out of the sky is covered
	gfx.rect(0, 290, W, 60, SEA)
	gfx.rect(0, 0, W, 6, BG)
	gfx.rect(0, AY, AX, 250, BG)
	for i in 0 ..< g.ships {hull(6 + i * 33, 296 + i % 2 * 18 + int(app.t * 2 + f32(i)) % 2, COLOR[g.ship[i]])}
	gfx.rect(8, 362, 496, 8, 0x142434)
	gfx.rect(8, 362, int(496 * (1 - a.reload)), 8, a.reload > 0 ? 0x984030 : GREEN)
	gfx.text(10, 378, a.reload > 0 ? "LOADING" : "READY", a.reload > 0 ? DIM : GREEN)
	gfx.text(10, 402, "TAP WHERE THE PLANE WILL BE WHEN THE SHELL ARRIVES,", TEXT)
	gfx.text(10, 416, "HALF A SECOND LATER. AHEAD OF IT, THAT IS.", TEXT)
	gfx.text(10, 438, "OR HOLD THE ARROWS TO AIM, AND SPACE TO FIRE.", DIM)
	banner(140)
}

RX, RY :: 18, 38
RS :: 28

draw_radar :: proc() {
	g := &app.g
	r := &g.radar
	head(g.drill ? "SUBMARINE DRILL: RADAR" : "RADAR")
	gfx.rect(RX, RY, game.RADAR_W * RS, game.RADAR_H * RS, SCOPE)
	for i in 0 ..= game.RADAR_W {gfx.rect(RX + i * RS, RY, 1, game.RADAR_H * RS, SCOPE_LINE)}
	for i in 0 ..= game.RADAR_H {gfx.rect(RX, RY + i * RS, game.RADAR_W * RS, 1, SCOPE_LINE)}
	sweep := int(app.t * 160) % (game.RADAR_H * RS)
	gfx.rect(RX, RY + sweep, game.RADAR_W * RS, 3, 0x2c8048)
	gfx.zone(RX, RY, game.RADAR_W * RS, game.RADAR_H * RS, ID_FIELD)
	x, y := RX + r.sub.x * RS, RY + r.sub.y * RS
	gfx.rect(x + 6, y + 10, 16, 8, RED)
	gfx.rect(x + 11, y + 5, 6, 5, RED)
	x, y = RX + r.you.x * RS, RY + r.you.y * RS
	gfx.rect(x + 4, y + 13, 20, 6, WHITE)
	gfx.rect(x + 10, y + 7, 6, 6, WHITE)
	pad(14, 300, proc(d: [2]int) -> bool {
		p := app.g.radar.you + d
		return p.x >= 0 && p.y >= 0 && p.x < game.RADAR_W && p.y < game.RADAR_H
	})
	gfx.text(206, 306, fmt.tprintf("%d MOVE%s LEFT", r.turns, r.turns == 1 ? "" : "S"), r.turns < 3 ? RED : GOLD, 2)
	gfx.text(206, 338, "TAKE THE DESTROYER, WHITE, RIGHT", TEXT)
	gfx.text(206, 352, "UP TO THE SUBMARINE, RED, BEFORE", TEXT)
	gfx.text(206, 366, "IT CAN FIRE. IT DODGES.", TEXT)
	if !g.drill {gfx.text(206, 390, fmt.tprintf("ESCORTS THAT CAN TRY: %d", g.runs), DIM)}
	gfx.text(14, 438, "TAP, OR KEYS 1 TO 9, OR ARROWS.", DIM)
	banner(140)
}

SX, SY :: 60, 40
SS :: 7

draw_sonar :: proc() {
	g := &app.g
	s := &g.sonar
	head(g.drill ? "SUBMARINE DRILL: SONAR" : "SONAR")
	SH :: 38 * SS
	gfx.rect(SX, SY, 440, SH, SCOPE)
	gfx.zone(0, SY, 500, SH, ID_FIELD)
	for d := 0; d <= 19; d += 1 {
		gfx.rect(SX, SY + d * SS, d % 5 == 0 ? 440 : 8, 1, SCOPE_LINE)
		if d % 5 == 0 && d > 0 {gfx.text(8, SY + d * SS - 4, fmt.tprintf("%d FT", d * 10), DIM)}
	}
	// the echoes so far, each as long as it took
	for i in 0 ..< s.n_trace {
		e := min(s.trace[i], 38)
		last := i == s.n_trace - 1
		gfx.rectf(f32(SX + 6 + i * 16), SY, 11, e * SS, last ? 0x48c070 : 0x1c5430)
		gfx.rectf(f32(SX + 6 + i * 16), SY + e * SS - 2, 11, 3, last ? WHITE : 0x48c070)
	}
	y := SY + s.set * SS
	gfx.rect(SX, y - 1, 440, 3, GOLD)
	gfx.text(SX + 330, y - 12, fmt.tprintf("CHARGE %d FT", s.set * 10), GOLD)
	if s.fuse > 0 {gfx.text_c(SX + 220, SY + SH - 24, "THE CHARGE IS SINKING...", WHITE)}
	big(8, 318, 100, 52, "UP", ID_UP)
	big(114, 318, 100, 52, "DOWN", ID_DOWN)
	big(230, 318, 274, 52, "DROP THE CHARGE", ID_DROP, s.fuse <= 0, INK, GOLD)
	gfx.text(10, 382, "EACH ECHO IS THE DEPTH AND THE WAY STILL TO GO TOGETHER. IT IS", TEXT)
	gfx.text(10, 396, "SHORTEST RIGHT OVER THE SUBMARINE: THEN IT SHOWS THE DEPTH.", TEXT)
	gfx.text(10, 410, fmt.tprintf("SET THE CHARGE TO THAT, WITHIN %d FT, AND DROP IT THERE.", game.tolerance(g) * 10), TEXT)
	gfx.text(10, 432, "TAP THE SCREEN OR UP AND DOWN TO SET, SPACE TO DROP.", DIM)
	banner(140)
}

draw_evening :: proc() {
	g := &app.g
	head(fmt.tprintf("DAY %d, EVENING", g.day))
	gfx.text(10, 46, "THE LOG", DIM)
	for i in 0 ..< g.n_news {
		s, col := news_text(g.news[i])
		gfx.text(10, 62 + i * 15, s, col)
	}
	formation(146, 196)
	gfx.text(10, 300, fmt.tprintf("%d SHIPS LEFT OF %d. SUBMARINES SUNK: %d. AIRCRAFT DOWN: %d.", g.ships, g.log.sailed, g.log.subs, g.log.planes), DIM)
	#partial switch g.phase {
	case .Evening:
		gfx.text(10, 330, "THE NIGHT IS YOURS.", TEXT)
		big(8, 350, 160, 46, "1: AIR DRILL", ID_EVENING, !g.drilled)
		big(176, 350, 160, 46, "2: SUBMARINE DRILL", ID_EVENING + 1, !g.drilled)
		big(344, 350, 160, 46, "3: SAIL ON", ID_EVENING + 2, true, INK, GOLD)
		gfx.text(10, 408, g.drilled ? "ONE DRILL AN EVENING." : "A GOOD DRILL IS WORTH 20 OR 40 POINTS; A BAD ONE COSTS SOME.", DIM)
	case .Repair:
		gfx.text(10, 324, fmt.tprintf("WILL YOU SLOW DOWN FOR THE SHIP WITH %s?", game.CARGO[g.ship[g.hurt]]), GOLD)
		gfx.text(10, 338, "TWO MOVES A DAY UNTIL REPAIRED, AND ANY HIT THEN SINKS A SHIP.", DIM)
		big(8, 356, 244, 46, "Y: STAY WITH HER", ID_YES, true, INK, GOLD)
		big(260, 356, 244, 46, "N: LEAVE HER", ID_NO)
	case .Rerun:
		gfx.text(10, 324, "THE SUBMARINE IS STILL THERE.", GOLD)
		gfx.text(10, 338, fmt.tprintf("%d MORE ESCORT%s CAN TRY. IF THAT FAILS, IT FIRES AGAIN.", g.runs, g.runs == 1 ? "" : "S"), DIM)
		big(8, 356, 244, 46, "Y: AFTER IT", ID_YES, true, INK, GOLD)
		big(260, 356, 244, 46, "N: STEAM AWAY", ID_NO)
	}
}

draw_port :: proc() {
	g := &app.g
	head(g.ships > 0 ? game.PORT[g.port] : "NOBODY LEFT")
	gfx.text(10, 48, g.ships > 0 ? "THE CONVOY IS IN" : "THE CONVOY IS LOST", g.ships > 0 ? GREEN : RED, 2)
	l := &g.log
	lines := [?]string {
		fmt.tprintf("SHIPS SAILED     %d", l.sailed),
		fmt.tprintf("ARRIVED          %d", l.delivered),
		fmt.tprintf("SUNK             %d", l.sunk),
		fmt.tprintf("TURNED BACK      %d", l.back),
		fmt.tprintf("SUBMARINES SUNK  %d", l.subs),
		fmt.tprintf("AIRCRAFT DOWN    %d", l.planes),
		fmt.tprintf("DAYS             %d OF %d", g.day, game.DUE[g.port]),
	}
	for s, i in lines {gfx.text(10, 82 + i * 17, s, TEXT)}
	gfx.text(10, 212, fmt.tprintf("%d POINTS FOR THIS VOYAGE, %d IN ALL.", l.points, g.points), GOLD)
	if g.rank > g.before {
		gfx.text(10, 236, fmt.tprintf("PROMOTED TO %s!", game.RANK[g.rank]), GREEN, 2)
	} else if g.rank < g.before {gfx.text(10, 236, fmt.tprintf("DEMOTED TO %s.", game.RANK[g.rank]), RED, 2)} else if g.rank < .Commodore {
		gfx.text(10, 240, fmt.tprintf("%s AT %d POINTS.", game.RANK[game.Rank(int(g.rank) + 1)], (int(g.rank) + 1) * game.rank_step(g)), DIM)
	}
	gfx.text(286, 82, "STILL NEEDED", DIM)
	for c, i in game.Cargo {
		gfx.text(286, 98 + i * 14, game.CARGO[c], TEXT)
		gfx.rect(350, 98 + i * 14, g.need[c] * 150 / 1000, 8, COLOR[c])
	}
	big(8, 290, 300, 44, g.voyage + 1 < g.length ? "NEXT VOYAGE (ENTER)" : "THE END (ENTER)", ID_NEXT, true, INK, GOLD)
	gfx.text(10, 346, "YOUR CAREER IS KEPT BETWEEN VOYAGES.", DIM)
}

draw_done :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 40, g.length == 1 ? "HOME AGAIN" : "YOUR SERVICE IS OVER", GOLD, 3)
	gfx.text_c(W / 2, 84, game.RANK[g.rank], WHITE, 3)
	gfx.text_c(W / 2, 124, fmt.tprintf("%d POINTS. %s", g.points, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d.", app.best[app.size])), TEXT)
	t := &g.total
	lines := [?]string {
		fmt.tprintf("%d SHIPS SAILED, AND %d ARRIVED.", t.sailed, t.delivered),
		fmt.tprintf("%d WERE SUNK, AND %d TURNED BACK.", t.sunk, t.back),
		fmt.tprintf("SUBMARINES SUNK: %d. AIRCRAFT SHOT DOWN: %d.", t.subs, t.planes),
		g.fallen ? "MURMANSK FELL." : "MURMANSK HELD.",
	}
	for s, i in lines {gfx.text_c(W / 2, 164 + i * 20, s, i == 3 ? g.fallen ? RED : GREEN : TEXT)}
	gfx.button(W / 2 - 108, 270, "AGAIN (ENTER)", ID_MENU, INK, GOLD, 2)
}

draw_title :: proc() {
	gfx.rect(0, 0, W, 150, 0x101c30)
	for i in 0 ..< 26 {gfx.rect((i * 97 + 31) % W, (i * 41 + 7) % 100, 2, 2, 0x5c7088)}
	gfx.text_c(W / 2, 22, "CONVOY", GOLD, 6)
	gfx.rect(0, 122, W, 34, SEA)
	for i in 0 ..< 7 {
		x := (int(app.t * 12) + i * 82) % (W + 60) - 45
		hull(x, 108 + i % 2 * 12 + int(app.t * 1.5 + f32(i)) % 2, COLOR[game.Cargo(i)])
	}
	lines := [?]string {
		"1941. RUSSIA NEEDS EVERYTHING, AND THE WAY THERE IS ROUND THE",
		"NORTH OF NORWAY, BETWEEN THE ICE AND THE AIRFIELDS. TAKE YOUR",
		"SHIPS TO MURMANSK OR ARCHANGEL, PAST SUBMARINES AND BOMBERS,",
		"AND DO IT AGAIN UNTIL IT IS OVER.",
	}
	for l, i in lines {gfx.text(10, 172 + i * 15, l, TEXT)}
	gfx.text(10, 252, "SERVE FOR", DIM)
	x := 92
	for n, i in LENGTH_NAME {
		on := app.size == i
		x += gfx.button(x, 248, n, ID_SIZE + i, on ? INK : TEXT, on ? GOLD : BTN) + 10
	}
	gfx.text(10, 274, app.size == 0 ? "SOME TEN DAYS AT SEA, AND A RANK AT THE END." : app.size == 1 ? "A VOYAGE IN EACH SEASON, FALL 1941 TO WINTER 1942." : "THE MAGAZINE'S FULL CAREER. KEPT BETWEEN VOYAGES.", DIM)
	gfx.button(40, 304, "START (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.kept {gfx.button(40, 342, "C: GO ON WITH THE LAST ONE", ID_KEPT, TEXT, BTN)}
	if app.best[app.size] > 0 {gfx.text(40, 372, fmt.tprintf("YOUR BEST: %d POINTS", app.best[app.size]), GOLD)}
	gfx.text_c(W / 2, 432, "AFTER \"CONVOY\" BY WILLIAM MORRIS AND JOHN COPE", DIM)
	gfx.text_c(W / 2, 446, "(SOFTSIDE, JANUARY 1981).", DIM)
}
