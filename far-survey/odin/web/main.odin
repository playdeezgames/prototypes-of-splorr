#+build js
package main

// Far Survey's page: the region the ship is in at left, the chart of all of them at right, orders below. What
// the listing spread over a dozen screens is in view all the time. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
RX :: 8 // the region
RY :: 22
RC :: 32
MX :: 296 // the chart
MY :: 42
MW :: 200

BG :: 0x070710
SPACE :: 0x10101e
GRID :: 0x1c1c32
TEXT :: 0xe4e4f4
DIM :: 0x8482a4
FAINT :: 0x4a4868
GOLD :: 0xf4c542
GREEN :: 0x70dc8c
RED :: 0xf0604c
BLUE :: 0x68b4f4
VIOLET :: 0xb088f0
BTN :: 0x1e1c38
INK :: 0x070710

SIZES := [game.Size]string{.Short = "SHORT: 50 REGIONS, 70 DAYS", .Full = "FULL: 192 REGIONS, 300 DAYS"}
SYS := [game.System]string{.Reports = "REPORTS", .Science = "SCIENCE", .Computer = "CHART", .Long_Scan = "SCANNER", .Short_Scan = "SIGHT", .Engines = "ENGINES", .Jump = "JUMP", .Beams = "BEAMS", .Torpedoes = "TORPEDOES"}
ALERTS := [4]string{"", "GREEN", "YELLOW", "RED"}
ALERT_COL := [4]u32{0, GREEN, GOLD, RED}
RANKS := [6]string{"DISMISSED", "ASKED TO RESIGN", "PUT BEHIND A DESK", "GIVEN ANOTHER SHIP", "DECORATED", "PROMOTED"}
POWERS := [6]int{50, 100, 200, 400, 600, 1000}

Line :: struct {
	buf: [80]u8,
	n:   int,
	col: u32,
}

App :: struct {
	playing: bool,
	g:       game.Game,
	size:    game.Size,
	best:    [game.Size]int, // rating + 1, 0 none
	record:  bool,
	kept:    bool, // a survey is waiting
	pick:    int, // region chosen on the chart
	level:   int, // of the chart
	charts:  bool, // the arrows move about on the chart
	aiming:  bool, // the next tap or arrow is a torpedo's
	speed:   int,
	shot:    int, // index into POWERS
	lines:   [dynamic; 12]Line,
	show:    [dynamic; 40]game.Event, // what happened, played back one by one
	show_t:  f32,
	show_i:  int,
	sx, sy:  int, // where the ship was when it happened
	t:       f32,
}

app: App
store: [8192]u8

ID_SIZE :: 1
ID_PLAY :: 4
ID_KEPT :: 5
ID_MENU :: 6
ID_LEVEL :: 10
ID_SLOWER :: 14
ID_FASTER :: 15
ID_JUMP :: 16
ID_SCAN :: 20
ID_BEAMS :: 21
ID_LESS :: 22
ID_MORE :: 23
ID_TORPEDO :: 24
ID_ALERT :: 30 // 31 to 33
ID_REPAIR :: 35
ID_WAIT :: 36
ID_REPORT :: 37

SHOW :: 0.34

main :: proc() {
	app.speed, app.shot = 3, 2
	buf: [16]u8
	for s in game.Size {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(s)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[s] = n}
		}
	}
	if app.best[.Short] > 0 {app.size = .Full}
	look_for_kept()
}

look_for_kept :: proc() {
	v, ok := gfx.store_get("survey", store[:])
	g: game.Game
	app.kept = ok && game.load(&g, v)
	if app.kept {app.g = g}
}

line :: proc(col: u32, format: string, args: ..any) {
	if len(app.lines) == cap(app.lines) {return}
	l := Line{col = col}
	l.n = len(fmt.bprintf(l.buf[:], format, ..args))
	append(&app.lines, l)
}

opened :: proc() {
	app.playing, app.record, app.charts, app.aiming = true, false, false, false
	app.size = app.g.size
	clear(&app.lines)
	clear(&app.show)
	app.pick = app.g.at
	_, _, app.level = game.place(app.g.size, app.g.at)
	gfx.tone(392, 140, .Triangle, 0.08)
	gfx.tone(587, 240, .Triangle, 0.08, 140)
}

play :: proc() {
	game.begin(&app.g, app.size, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	opened()
	line(GOLD, "YOU LEAVE HOME WITH %d DAYS TO CHART %d REGIONS.", int(game.DAYS[app.size]), game.regions(app.size))
	line(TEXT, "SCAN FIRST. THEN CHOOSE A REGION ON THE CHART AND JUMP.")
	keep()
}

keep :: proc() {gfx.store_set("survey", game.save(&app.g, context.temp_allocator))}

name :: proc(i: int) -> string {
	x, y, z := game.place(app.g.size, i)
	return fmt.tprintf("%d,%d,%d", x + 1, y + 1, z + 1)
}

// After an order: say what happened, and keep the survey.
told :: proc(done: bool) {
	g := &app.g
	if !done && len(g.log) == 0 {
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	app.aiming = false
	clear(&app.lines)
	clear(&app.show)
	app.show_i, app.show_t = -1, 0
	for e in g.log {
		#partial switch e.what {
		case .Raider_Hit, .Raider_Missed, .Raider_Gone, .You_Hit, .You_Missed, .Torpedo_Past, .Torpedo_Star, .Storm, .Surveyed, .Docked:
			append(&app.show, e)
		}
		switch e.what {
		case .Entered:
			r := g.regions[g.at]
			if r.raiders > 0 {line(RED, "REGION %s: %d RAIDER%s!", name(g.at), r.raiders, r.raiders > 1 ? "S" : "")} else if r.kind == .Living && game.works(g, .Science) {line(GREEN, "REGION %s HAS A LIVING WORLD. FLY TO IT.", name(g.at))} else if r.kind == .Home {line(TEXT, "HOME.")} else {line(TEXT, "REGION %s: %s.", name(g.at), holds(r))}
			gfx.tone(200, 240, .Triangle, 0.07)
			gfx.tone(400, 240, .Triangle, 0.06, 120)
		case .Scanned:
			line(TEXT, e.n > 0 ? "%d MORE REGIONS ON THE CHART." : "NOTHING NEW ON THE CHART.", ..(e.n > 0 ? []any{e.n} : []any{}))
			gfx.tone(1100, 60, .Triangle, 0.06)
			gfx.tone(1100, 60, .Triangle, 0.03, 180)
		case .Docked:
			line(GREEN, "DOCKED. FULL POWER, THREE TORPEDOES%s", game.can_report(g) ? ". REPORT IF YOU ARE DONE." : ".")
		case .Orbit:
			line(DIM, "IN ORBIT. NOTHING LIVES HERE.")
		case .Surveyed:
			line(GOLD, "A LIVING WORLD, SURVEYED!")
		case .Blocked:
			line(DIM, "SOMETHING IS IN THE WAY.")
		case .Edge:
			line(RED, "THE EDGE OF KNOWN SPACE TAKES %d OF YOUR POWER.", e.n)
			gfx.noise(400, 0.12)
		case .Raider_Hit:
			line(GREEN, "BEAMS HIT A RAIDER FOR %d.", e.n)
		case .Raider_Missed:
			line(DIM, "YOUR BEAMS MISS.")
		case .Raider_Gone:
			line(GOLD, "A RAIDER IS DESTROYED.")
		case .You_Hit:
			line(RED, "A RAIDER HITS YOU FOR %d.", e.n)
		case .You_Missed:
			line(DIM, "A RAIDER MISSES.")
		case .Broken:
			if game.works(g, .Reports) || e.sys == .Reports {line(RED, "%s OUT OF ORDER.", SYS[e.sys])}
		case .Mended:
			line(BLUE, "%s MENDED.", SYS[e.sys])
			gfx.tone(620, 80, .Square, 0.04)
		case .Torpedo_Star:
			line(DIM, "THE STAR SWALLOWS THE TORPEDO.")
		case .Torpedo_Past:
			line(DIM, "THE TORPEDO HITS NOTHING.")
		case .Storm:
			line(RED, "A STORM IN SPACE!")
		case .Red_Alert:
			line(RED, "RED ALERT!")
		case .Come_Home:
			line(GOLD, "HOME ASKS YOU TO COME BACK SOON.")
			for i in 0 ..< 3 {gfx.tone(700, 90, .Square, 0.04, f32(i) * 160)}
		case .Nothing_In_Sight:
			line(DIM, "NO RAIDER IN SIGHT.")
		case .Lost:
		}
	}
	if done {
		if app.pick == g.at || !app.charts {_, _, app.level = game.place(g.size, g.at)}
		if g.end == .Going {keep()} else {finish()}
	}
}

finish :: proc() {
	g := &app.g
	gfx.store_set("survey", "")
	app.kept = false
	if g.end == .Reported {
		n := max(game.rating(g), 0) + 1
		if n > app.best[g.size] {
			app.best[g.size] = n
			app.record = true
			gfx.store_set(fmt.tprintf("best%d", int(g.size)), fmt.tprintf("%d", n))
		}
		for f, i in ([4]f32{392, 494, 587, 784}) {gfx.tone(f, 200, .Square, 0.05, f32(i) * 170)}
	} else {
		gfx.noise(1600, 0.18, 200)
		gfx.tone(60, 1400, .Saw, 0.08, 200)
	}
}

mark :: proc() {app.sx, app.sy = app.g.x, app.g.y}

fly :: proc(x, y: int) {
	mark()
	if app.aiming {told(game.torpedo(&app.g, x, y))} else {told(game.fly(&app.g, x, y))}
}

jump :: proc() {
	mark()
	if app.g.regions[app.pick].seen && game.deadly(app.g.regions[app.pick]) {
		clear(&app.lines)
		line(RED, "NOBODY COMES BACK FROM THERE.")
	}
	done := game.jump(&app.g, app.pick, app.speed)
	if done {app.charts = false}
	told(done)
}

aim :: proc() {
	g := &app.g
	if g.torpedoes == 0 || !game.works(g, .Torpedoes) {
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	app.aiming = !app.aiming
	app.charts = false
}

can_fire :: proc() -> bool {return game.works(&app.g, .Beams) && game.raiders_here(&app.g) > 0 && app.g.power - 100 > POWERS[app.shot]}

fire :: proc() {
	mark()
	if game.works(&app.g, .Beams) && game.raiders_here(&app.g) > 0 && !can_fire() {
		clear(&app.g.log)
		clear(&app.lines)
		line(RED, "NOT THE POWER FOR THAT. Q TURNS THE BEAMS DOWN.")
	}
	told(game.beams(&app.g, POWERS[app.shot]))
}

busy :: proc() -> bool {return app.show_i < len(app.show)}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.playing && busy() {
		app.show_t -= d
		if app.show_t <= 0 {
			app.show_i += 1
			app.show_t = SHOW
			if busy() {
				#partial switch app.show[app.show_i].what {
				case .Raider_Hit, .Raider_Missed:
					gfx.tone(900, 160, .Saw, 0.04)
				case .Raider_Gone:
					gfx.noise(420, 0.14)
				case .You_Hit:
					gfx.tone(280, 140, .Saw, 0.05)
					gfx.noise(260, 0.12, 60)
				case .You_Missed:
					gfx.tone(280, 140, .Saw, 0.03)
				case .Torpedo_Past, .Torpedo_Star:
					gfx.tone(220, 260, .Triangle, 0.08)
				case .Storm:
					gfx.noise(700, 0.12)
				case .Docked:
					gfx.tone(392, 90, .Square, 0.04)
					gfx.tone(523, 120, .Square, 0.04, 90)
				case .Surveyed:
					for f, i in ([3]f32{523, 659, 880}) {gfx.tone(f, 130, .Square, 0.04, f32(i) * 120)}
				}
			}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

change_speed :: proc(n: int) {
	app.speed = clamp(app.speed + n, 1, 8)
	gfx.tone(700, 20, .Triangle, 0.05)
}

change_shot :: proc(n: int) {
	app.shot = clamp(app.shot + n, 0, len(POWERS) - 1)
	gfx.tone(700, 20, .Triangle, 0.05)
}

change_level :: proc(z: int) {
	if z < 0 || z >= game.DEEP[app.g.size] {return}
	x, y, _ := game.place(app.g.size, app.pick)
	app.level = z
	app.pick = game.index(app.g.size, x, y, z)
	gfx.tone(500, 20, .Triangle, 0.05)
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	g := &app.g
	if !app.playing {
		if down != 1 {return}
		switch c {
		case '1', '2':
			app.size = game.Size(c - '1')
		case gfx.KEY_ENTER:
			play()
		case 'C':
			if app.kept {opened(); line(GOLD, "THE SURVEY GOES ON.")}
		}
		return
	}
	if g.end != .Going {
		if down == 1 && c == gfx.KEY_ENTER && !busy() {play()}
		if down == 1 && c == gfx.KEY_ESCAPE {leave()}
		return
	}
	dx := c == gfx.KEY_LEFT ? -1 : c == gfx.KEY_RIGHT ? 1 : 0
	dy := c == gfx.KEY_UP ? -1 : c == gfx.KEY_DOWN ? 1 : 0
	if dx != 0 || dy != 0 {
		if app.charts {
			x, y, z := game.place(g.size, app.pick)
			if p := game.index(g.size, x + dx, y + dy, z); p >= 0 {app.pick = p}
		} else if down == 1 {
			mark()
			if app.aiming {told(game.torpedo(g, g.x + dx, g.y + dy))} else {told(game.step(g, dx, dy))}
		}
		return
	}
	if down != 1 {return}
	switch c {
	case gfx.KEY_ESCAPE:
		if app.charts || app.aiming {app.charts, app.aiming = false, false} else {leave()}
	case 'S':
		mark()
		told(game.scan(g))
	case 'F', gfx.KEY_SPACE:
		fire()
	case 'Q':
		change_shot(-1)
	case 'E':
		change_shot(1)
	case 'T':
		aim()
	case 'A':
		alert(g.alert % 3 + 1)
	case 'R':
		mark()
		told(game.repair(g))
	case 'W':
		mark()
		told(game.rest(g))
	case 'J':
		app.charts = !app.charts
		app.aiming = false
	case gfx.KEY_ENTER:
		if app.charts {jump()} else {told(game.report(g))}
	case 'Z':
		change_level(app.level - 1)
	case 'X':
		change_level(app.level + 1)
	case '1' ..= '8':
		app.speed = c - '0'
	}
}

alert :: proc(n: int) {
	game.set_alert(&app.g, n)
	gfx.tone(n == 3 ? 760 : n == 2 ? 600 : 440, 140, .Square, 0.04)
	keep()
}

leave :: proc() {
	app.playing = false
	app.aiming, app.charts = false, false
	look_for_kept()
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	g := &app.g
	id := gfx.hit(x, y)
	if !app.playing {
		switch id {
		case ID_SIZE, ID_SIZE + 1:
			app.size = game.Size(id - ID_SIZE)
		case ID_PLAY:
			play()
		case ID_KEPT:
			opened()
			line(GOLD, "THE SURVEY GOES ON.")
		}
		return
	}
	switch id {
	case ID_MENU:
		leave()
		return
	case ID_PLAY:
		play()
		return
	}
	if g.end != .Going {return}
	px, py := int(x), int(y)
	if px >= RX && py >= RY && px < RX + 8 * RC && py < RY + 8 * RC {
		fly((px - RX) / RC, (py - RY) / RC)
		return
	}
	side := game.SIDE[g.size]
	cell := MW / side
	if px >= MX && py >= MY && px < MX + side * cell && py < MY + side * cell {
		p := game.index(g.size, (px - MX) / cell, (py - MY) / cell, app.level)
		if p == app.pick && p != g.at {jump()} else {
			app.pick = p
			gfx.tone(500, 20, .Triangle, 0.05)
		}
		return
	}
	switch id {
	case ID_LEVEL ..= ID_LEVEL + 2:
		change_level(id - ID_LEVEL)
	case ID_SLOWER:
		change_speed(-1)
	case ID_FASTER:
		change_speed(1)
	case ID_JUMP:
		jump()
	case ID_SCAN:
		mark()
		told(game.scan(g))
	case ID_BEAMS:
		fire()
	case ID_LESS:
		change_shot(-1)
	case ID_MORE:
		change_shot(1)
	case ID_TORPEDO:
		aim()
	case ID_ALERT + 1 ..= ID_ALERT + 3:
		alert(id - ID_ALERT)
	case ID_REPAIR:
		mark()
		told(game.repair(g))
	case ID_WAIT:
		mark()
		told(game.rest(g))
	case ID_REPORT:
		told(game.report(g))
	}
}

// ---- drawing ----

disc :: proc(cx, cy, r: int, col: u32) {
	for dy := -r; dy < r; dy += 1 {
		k := 0
		for (k + 1) * (k + 1) + dy * dy <= r * r {k += 1}
		gfx.rect(cx - k, cy + dy, 2 * k, 1, col)
	}
}

SHIP := [?]string{"....#....", "...###...", "...###...", "..#####..", "..#.#.#..", ".##.#.##.", "##..#..##", "#...#...#"}
RAIDER := [?]string{"#.......#", "##.....##", ".#.###.#.", ".#######.", "..##.##..", "...###...", "...#.#...", "...#.#..."}
BASE := [?]string{"....#....", "..#.#.#..", ".#..#..#.", "#########", "#..###..#", "#########", ".#..#..#.", "..#.#.#.."}

art :: proc(rows: []string, x, y, k: int, col: u32) {
	for row, j in rows {for i in 0 ..< len(row) {if row[i] == '#' {gfx.rect(x + i * k, y + j * k, k, k, col)}}}
}

middle :: proc(x, y: int) -> (int, int) {return RX + x * RC + RC / 2, RY + y * RC + RC / 2}

draw_region :: proc() {
	g := &app.g
	gfx.rect(RX, RY, 8 * RC, 8 * RC, SPACE)
	for i in 1 ..< 8 {
		gfx.rect(RX + i * RC, RY, 1, 8 * RC, GRID)
		gfx.rect(RX, RY + i * RC, 8 * RC, 1, GRID)
	}
	gfx.frame(RX, RY, 8 * RC, 8 * RC, app.aiming ? RED : app.charts ? FAINT : ALERT_COL[g.alert])
	sight := game.works(g, .Short_Scan)
	for y in 0 ..< 8 {
		for x in 0 ..< 8 {
			cx, cy := middle(x, y)
			if !sight {continue}
			switch g.here[y][x] {
			case .Empty:
			case .Raider:
				art(RAIDER[:], cx - 9, cy - 13, 2, RED)
				if game.works(g, .Science) {gfx.text_c(cx, cy + 6, fmt.tprintf("%d", g.force[y][x]), TEXT)}
			case .Base:
				art(BASE[:], cx - 13, cy - 12, 3, BLUE)
			case .Star:
				disc(cx, cy, 8, GOLD)
				disc(cx, cy, 5, 0xfff0b0)
			case .Planet:
				disc(cx, cy, 11, 0x8a7a92)
				disc(cx - 3, cy - 3, 5, 0xa898b0)
			case .World:
				known := game.works(g, .Science)
				disc(cx, cy, 11, known ? 0x3a78c8 : 0x8a7a92)
				if known {
					gfx.rect(cx - 6, cy - 6, 7, 6, GREEN)
					gfx.rect(cx + 1, cy + 1, 6, 5, GREEN)
					if g.regions[g.at].kind == .Living && int(app.t * 3) % 2 == 0 {gfx.frame(cx - 14, cy - 14, 28, 28, GOLD)}
				} else {disc(cx - 3, cy - 3, 5, 0xa898b0)}
			}
		}
	}
	if !sight {gfx.text_c(RX + 4 * RC, RY + 20, "SIGHT IS OUT: FLYING BLIND", RED)}
	sx, sy := middle(g.x, g.y)
	art(SHIP[:], sx - 13, sy - 12, 3, g.end == .Going || g.end == .Reported ? 0xffffff : FAINT)
	if app.playing && busy() && app.show_i >= 0 {
		e := app.show[app.show_i]
		ax, ay := middle(app.sx, app.sy)
		bx, by := middle(e.x, e.y)
		k := 1 - app.show_t / SHOW
		#partial switch e.what {
		case .Raider_Hit, .Raider_Missed:
			ray(ax, ay, bx, by, int(app.t * 30) % 2 == 0 ? GREEN : 0xffffff)
		case .You_Hit, .You_Missed:
			ray(bx, by, sx, sy, int(app.t * 30) % 2 == 0 ? RED : GOLD)
			if e.what == .You_Hit {gfx.frame(sx - 16, sy - 16, 32, 32, RED)}
		case .Raider_Gone:
			for i in 0 ..< 12 {
				r := int(18 * k)
				dx, dy := (i * 7 % 13 - 6) * r / 6, (i * 5 % 13 - 6) * r / 6
				gfx.rect(bx + dx, by + dy, 4, 4, i % 2 == 0 ? GOLD : RED)
			}
		case .Torpedo_Past, .Torpedo_Star:
			gfx.rect(ax + int(f32(bx - ax) * k) - 3, ay + int(f32(by - ay) * k) - 3, 6, 6, GOLD)
		case .Storm:
			gfx.frame(RX, RY, 8 * RC, 8 * RC, VIOLET)
			for i in 0 ..< 20 {gfx.rect(RX + (i * 71 + int(app.t * 400)) % 250, RY + i * 12 + 6, 8, 2, VIOLET)}
		case .Surveyed, .Docked:
			gfx.frame(bx - 16, by - 16, 32, 32, GOLD)
		}
	}
}

ray :: proc(ax, ay, bx, by: int, col: u32) {
	n := max(abs(bx - ax), abs(by - ay)) / 3 + 1
	for i in 2 ..= n {gfx.rect(ax + (bx - ax) * i / n - 1, ay + (by - ay) * i / n - 1, 3, 3, col)}
}

holds :: proc(r: game.Region) -> string {
	#partial switch r.kind {
	case .Black_Hole:
		return "BLACK HOLE"
	case .Blue_Giant:
		return "BLUE GIANT"
	case .Pulsar:
		return "PULSAR"
	case .Home:
		return "HOME"
	}
	if game.void(r) {return "EMPTY"}
	s := ""
	add :: proc(s: string, n: int, what: string) -> string {
		if n == 0 {return s}
		return fmt.tprintf("%s%s%d %s%s", s, len(s) > 0 ? " " : "", n, what, n > 1 ? "S" : "")
	}
	s = add(s, r.raiders, "RAIDER")
	s = add(s, r.bases, "BASE")
	s = add(s, r.stars, "STAR")
	return add(s, r.planets, "PLANET")
}

draw_chart :: proc() {
	g := &app.g
	for z in 0 ..< game.DEEP[g.size] {
		on := z == app.level
		x := MX + z * 68
		gfx.rect(x, 22, 64, 16, on ? 0x34305c : BTN)
		_, _, az := game.place(g.size, g.at)
		gfx.text(x + 4, 26, fmt.tprintf("LEVEL %d", z + 1), z == az ? 0xffffff : on ? TEXT : DIM)
		gfx.zone(x, 20, 68, 21, ID_LEVEL + z)
	}
	side := game.SIDE[g.size]
	c := MW / side
	works := game.works(g, .Computer)
	for y in 0 ..< side {
		for x in 0 ..< side {
			i := game.index(g.size, x, y, app.level)
			r := g.regions[i]
			px, py := MX + x * c, MY + y * c
			gfx.rect(px, py, c - 1, c - 1, !r.seen || !works ? 0x141224 : r.been ? 0x2c2a50 : 0x201e3a)
			if !works {continue}
			mx, my := px + c / 2, py + c / 2
			switch {
			case !r.seen && r.noise && near(i):
				for k in 0 ..< 5 {gfx.rect(px + 2 + (k * 7 + int(app.t * 9) * 5) % (c - 6), py + 3 + k * (c - 6) / 5, 3, 1, VIOLET)}
			case !r.seen:
				gfx.rect(mx - 1, my - 1, 2, 2, FAINT)
			case r.kind == .Home:
				art(BASE[:], mx - 9, my - 8, 2, GOLD)
			case r.kind == .Black_Hole:
				disc(mx, my, 8, VIOLET)
				disc(mx, my, 6, 0)
			case r.kind == .Blue_Giant:
				disc(mx, my, 9, BLUE)
				disc(mx, my, 6, 0xffffff)
			case r.kind == .Pulsar:
				disc(mx, my, int(app.t * 6) % 2 == 0 ? 8 : 4, VIOLET)
			case game.void(r):
			case:
				if r.raiders > 0 {gfx.text(px + 2, py + 3, fmt.tprintf("%d", r.raiders), RED)}
				if r.bases > 0 {gfx.rect(px + c - 9, py + 3, 6, 6, BLUE)}
				if r.stars > 0 {gfx.rect(px + 4, py + c - 8, 3, 3, GOLD)}
				if r.planets > 0 {
					living := r.been && (r.kind == .Living || r.kind == .Visited)
					disc(px + c - 7, py + c - 7, 4, living ? GREEN : 0x8a7a92)
					if r.kind == .Living && r.been {gfx.frame(px + c - 13, py + c - 13, 12, 12, GOLD)}
				}
			}
			if i == g.at {gfx.frame(px, py, c - 1, c - 1, 0xffffff)}
			if i == app.pick && (i != g.at || app.charts) {gfx.frame(px - 1, py - 1, c + 1, c + 1, app.charts && int(app.t * 4) % 2 == 0 ? 0xffffff : GOLD)}
		}
	}
	if !works {gfx.text_c(MX + MW / 2, MY + MW / 2, "THE CHART IS OUT", RED)}
}

// Has the long scan been held up by the pulsar here? Only then is there noise to draw.
near :: proc(i: int) -> bool {
	g := &app.g
	x, y, z := game.place(g.size, i)
	for d in 0 ..< 27 {
		q := game.index(g.size, x + d % 3 - 1, y + d / 3 % 3 - 1, z + d / 9 - 1)
		if q >= 0 && g.regions[q].seen {return true}
	}
	return false
}

key :: proc(x, y, w: int, label: string, id: int, on: bool, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, 28, bg)
	gfx.frame(x, y, w, 28, on ? DIM : GRID)
	gfx.text_c(x + w / 2, y + 10, label, on ? fg : FAINT)
	if on {gfx.zone(x - 2, y - 2, w + 4, 32, id)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	g := &app.g
	low := g.power < 1000
	gfx.text(8, 7, fmt.tprintf("DAY %.1f OF %d", g.day, int(game.DAYS[g.size])), g.day > game.DAYS[g.size] * 0.9 ? RED : TEXT)
	gfx.text(176, 7, fmt.tprintf("POWER %d", g.power), low && int(app.t * 3) % 2 == 0 ? RED : low ? GOLD : TEXT)
	gfx.text(296, 7, fmt.tprintf("TORPEDOES %d", g.torpedoes), TEXT)
	gfx.text(504 - gfx.text_width(ALERTS[g.alert]), 7, ALERTS[g.alert], ALERT_COL[g.alert])
	draw_region()
	if g.end != .Going && !busy() {
		draw_end()
		return
	}
	draw_chart()
	// the region chosen on the chart
	r := g.regions[app.pick]
	what := !game.works(g, .Computer) ? "?" : !r.seen ? (r.noise && near(app.pick) ? "NOISE" : "UNKNOWN") : holds(r)
	can := game.can_jump(g, app.pick, app.speed)
	if app.pick == g.at {
		gfx.text(MX, 246, fmt.tprintf("%s %s", name(app.pick), r.kind == .Living ? "HAS A LIVING WORLD" : r.kind == .Visited ? "WORLD SURVEYED" : "YOU ARE HERE"), r.kind == .Living || r.kind == .Visited ? GREEN : GOLD)
	} else {
		p, d := game.jump_cost(g, app.pick, app.speed)
		gfx.text(MX, 246, name(app.pick), GOLD)
		gfx.text(MX + 48, 246, fmt.tprintf("%d POWER %.1f DAYS", p, d), can ? TEXT : RED)
	}
	// four kinds of things do not fit on one line
	cut := len(what)
	if cut > 26 {for cut = 26; what[cut] != ' ' || what[cut - 1] >= '0' && what[cut - 1] <= '9'; {cut -= 1}}
	tint := r.seen && r.raiders > 0 && what != "?" ? RED : u32(TEXT)
	gfx.text(MX, 258, what[:cut], tint)
	if cut < len(what) {gfx.text(MX, 270, what[cut + 1:], tint)}
	key(MX, 284, 26, "-", ID_SLOWER, app.speed > 1)
	gfx.text_c(MX + 60, 294, fmt.tprintf("SPEED %d", app.speed), TEXT)
	key(MX + 92, 284, 26, "+", ID_FASTER, app.speed < 8)
	key(MX + 124, 284, 80, app.charts ? "GO: ENTER" : "J: JUMP", ID_JUMP, can, INK, can ? GOLD : BTN)

	gfx.text(8, 284, fmt.tprintf("CHARTED %d OF %d", game.seen(g), game.regions(g.size)), DIM)
	gfx.text(8, 296, fmt.tprintf("WORLDS %d OF %d, RAIDERS %d OF %d", game.surveyed(g), game.WORLDS[g.size], g.sunk, game.RAIDERS[g.size]), DIM)
	n := len(app.lines)
	for i in 0 ..< min(n, 4) {
		l := app.lines[i]
		if i == 3 && n > 4 {
			gfx.text(8, 318 + i * 11, fmt.tprintf("AND %d MORE THINGS.", n - 3), DIM)
		} else {gfx.text(8, 318 + i * 11, string(l.buf[:l.n]), l.col)}
	}
	if n == 0 || app.aiming || app.charts {
		if app.aiming || app.charts {gfx.rect(0, 316, W, 46, BG)}
		gfx.text(8, 318, app.aiming ? "WHERE TO? TAP A PLACE, OR AN ARROW. NOT AT A PLANET OR A BASE!" : app.charts ? "ARROWS: REGION. Z X: LEVEL. 1 TO 8: SPEED. ENTER: GO." : "TAP A PLACE TO FLY THERE, OR USE THE ARROWS.", app.aiming ? RED : TEXT)
	}
	// what works
	x, y := 8, 365
	tells := game.works(g, .Reports)
	for s in game.System {
		if s == .Jump {x, y = 8, 376}
		b := g.broken[s]
		col: u32 = !tells && s != .Reports ? DIM : b == 0 ? 0x4c9a64 : b < 10 ? GOLD : RED
		x += (gfx.text_width(SYS[s])) + 0
		gfx.text(x - gfx.text_width(SYS[s]), y, SYS[s], col)
		x += 16
	}
	gfx.text(x, y, tells ? "" : "(NO REPORTS)", RED)
	broke := false
	for b in g.broken {if b > 0 {broke = true}}
	y = 390
	key(8, y, 74, "S: SCAN", ID_SCAN, game.works(g, .Long_Scan))
	key(88, y, 144, fmt.tprintf("F: BEAMS %d", POWERS[app.shot]), ID_BEAMS, can_fire(), INK, can_fire() ? GREEN : BTN)
	key(238, y, 34, "Q -", ID_LESS, app.shot > 0)
	key(278, y, 34, "E +", ID_MORE, app.shot < len(POWERS) - 1)
	key(318, y, 100, "T: TORPEDO", ID_TORPEDO, g.torpedoes > 0 && game.works(g, .Torpedoes), app.aiming ? INK : TEXT, app.aiming ? RED : BTN)
	key(424, y, 80, "W: WAIT", ID_WAIT, true)
	y = 424
	gfx.text(8, y + 10, "A:", DIM)
	for a in 1 ..= 3 {key(28 + (a - 1) * 66, y, 60, ALERTS[a], ID_ALERT + a, true, a == g.alert ? INK : ALERT_COL[a], a == g.alert ? ALERT_COL[a] : BTN)}
	key(238, y, 100, "R: REPAIR", ID_REPAIR, broke)
	if game.can_report(g) {key(344, y, 160, "REPORT (ENTER)", ID_REPORT, true, INK, GOLD)}
	gfx.text(8, 462, "KEPT AFTER EVERY ORDER", FAINT)
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_end :: proc() {
	g := &app.g
	home := g.end == .Reported
	why := ""
	switch g.end {
	case .Going:
	case .Reported:
		why = fmt.tprintf("YOU ARE %s.", RANKS[game.rank(g)])
	case .No_Power:
		why = "THE POWER RAN OUT, AND THE LIGHTS WITH IT."
	case .In_Battle:
		why = "LOST IN BATTLE WITH THE RAIDERS."
	case .Black_Hole:
		why = "YOU JUMPED INTO A BLACK HOLE."
	case .Blue_Giant:
		why = "YOU JUMPED INTO A BLUE GIANT."
	case .Pulsar:
		why = "YOU JUMPED INTO THE PULSAR."
	case .Dismissed:
		why = "PEOPLE LIVED THERE. YOU ARE RELIEVED OF COMMAND."
	}
	x := MX
	gfx.text(x, 34, home ? "HOME AGAIN" : "SURVEY LOST", home ? GREEN : RED, 2)
	rows := [?]string {
		fmt.tprintf("DAY %.1f", g.day),
		fmt.tprintf("REGIONS: %d OF %d", game.seen(g), game.regions(g.size)),
		fmt.tprintf("WORLDS: %d OF %d", game.surveyed(g), game.WORLDS[g.size]),
		fmt.tprintf("RAIDERS: %d OF %d", g.sunk, game.RAIDERS[g.size]),
		game.late(g) > 0 ? fmt.tprintf("%d DAYS LATE", game.late(g)) : "",
	}
	for s, i in rows {gfx.text(x, 70 + i * 16, s, TEXT)}
	gfx.text_c(W / 2, 306, why, home ? GOLD : TEXT)
	if home {
		gfx.text_c(W / 2, 326, fmt.tprintf("RATING: %d OF 100", max(game.rating(g), 0)), GOLD, 2)
		gfx.text_c(W / 2, 352, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d", app.best[g.size] - 1), app.record ? GREEN : DIM)
	}
	gfx.button(W / 2 - 142, 384, "ANOTHER ONE (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "FAR SURVEY", GOLD, 4)
	lines := [?]string {
		"CHART EVERY REGION, FIND THE LIVING WORLDS AND ORBIT THEM,",
		"DEAL WITH THE RAIDERS, AND REPORT HOME IN TIME.",
		"",
		"A SCAN CHARTS THE REGIONS ROUND YOU, ON THE LEVELS ABOVE AND",
		"BELOW TOO. IT SHOWS PLANETS; ONLY A VISIT TELLS WHICH LIVE.",
		"JUMP FROM REGION TO REGION: FASTER SAVES DAYS, BURNS POWER.",
		"DOCK AT A BASE TO REFUEL AND MEND.",
		"",
		"BEAMS WEAKEN WITH DISTANCE. A TORPEDO DESTROYS WHAT IT HITS,",
		"WHATEVER THAT IS. RED ALERT HALVES THE HITS YOU TAKE AND",
		"COSTS 90 POWER A TURN. NEVER JUMP INTO A BLACK HOLE.",
	}
	for l, i in lines {gfx.text(6, 66 + i * 14, l, TEXT)}
	for s in game.Size {
		on := app.size == s
		y := 232 + int(s) * 24
		gfx.button(8, y, fmt.tprintf("%d %s", int(s) + 1, SIZES[s]), ID_SIZE + int(s), on ? INK : TEXT, on ? GOLD : BTN)
		if app.best[s] > 0 {gfx.text(290, y + 4, fmt.tprintf("BEST RATING: %d", app.best[s] - 1), GREEN)}
	}
	gfx.button(W / 2 - 160, 296, "NEW SURVEY (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.kept {gfx.button(W / 2 - 160, 334, "C: GO ON WITH YOURS", ID_KEPT, TEXT, BTN, 2)}
	gfx.text_c(W / 2, 414, "AFTER \"STAR TREK III.4\" BY LANCE MICKLUS", DIM)
	gfx.text_c(W / 2, 428, "(SOFTSIDE, MAY 1980).", DIM)
	gfx.text_c(W / 2, 446, "NAMES AND WORLD ARE OUR OWN.", DIM)
}
