#+build js
package main

// Picket Duty's page: a plot of the two ships, what each has left, and nine orders. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
CX :: 126 // the plot
CY :: 146
R :: 116

BG :: 0x080a14
PANEL :: 0x101628
ARC_COL :: 0x14243c
RING :: 0x24365a
TEXT :: 0xe0e8f8
DIM :: 0x7c8cb0
GOLD :: 0xf4c542
GREEN :: 0x78e0a0
RED :: 0xf0644c
BLUE :: 0x6ab0f0
BTN :: 0x182440
INK :: 0x080a14

STATIONS := [game.Station]string{.Quiet = "QUIET", .Patrol = "PATROL", .Siege = "SIEGE"}
ABOUT := [game.Station]string {
	.Quiet = "TWO RAIDERS, AND NOT THE STRONGEST.",
	.Patrol = "THREE RAIDERS.",
	.Siege = "FIVE RAIDERS WITH POWER TO SPARE. THINK.",
}
NAMES := [game.Order]string {
	.Forward = "FORWARD BEAMS", .Rear = "REAR BEAM", .Torpedo = "TORPEDO", .Close = "CLOSE IN", .Veer = "VEER OFF",
	.Stand_By = "STAND BY", .Screens = "SCREENS", .Reactor = "RUN REACTOR", .Repair = "REPAIR",
}
PARTS := [game.System]string{.Forward = "FORWARD BEAMS", .Rear = "REAR BEAM", .Torpedo = "TORPEDOES", .Thrusters = "THRUSTERS", .Drive = "MAIN DRIVE"}
THEIRS := [game.System]string{.Forward = "FORWARD BEAMS", .Rear = "REAR BEAM", .Torpedo = "LANCE", .Thrusters = "THRUSTERS", .Drive = "MAIN DRIVE"}
LAST_WORDS := [4]string{"THE PICKET LINE HAS A GAP IN IT.", "SOMEBODY WILL HAVE TO TELL THE YARD.", "THEY WILL NAME A CANTEEN AFTER YOU.", "THE RAIDERS SEND THEIR REGARDS."}

Menu :: enum {
	None,
	Screens,
	Repair,
}

Line :: struct {
	buf: [64]u8,
	n:   int,
	col: u32,
}

Flash :: struct {
	what: game.What,
	t:    f32,
}

App :: struct {
	playing: bool,
	g:       game.Game,
	station: game.Station,
	best:    [game.Station]int,
	record:  bool,
	menu:    Menu,
	wait:    f32,
	lines:   [dynamic; 8]Line,
	flash:   [dynamic; 6]Flash,
	side:    f64, // which side the raider is drawn on
	az, iz:  f64, // drawn bearings and range, on their way to the real ones
	rng:     f64,
	words:   int,
	t:       f32,
}

app: App

ID_STATION :: 1
ID_PLAY :: 10
ID_MENU :: 11
ID_NEXT :: 12
ID_ORDER :: 20
ID_GIVE :: 40 // screens: 500, 1000, 2000; repair: the systems
ID_BACK :: 50

AMOUNTS := [3]int{500, 1000, 2000}

main :: proc() {
	app.station = .Quiet
	buf: [16]u8
	for s in game.Station {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(s)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[s] = n}
		}
	}
}

line :: proc(col: u32, format: string, args: ..any) {
	if len(app.lines) == cap(app.lines) {return}
	l := Line{col = col}
	l.n = len(fmt.bprintf(l.buf[:], format, ..args))
	append(&app.lines, l)
}

play :: proc() {
	game.start(&app.g, app.station, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.playing, app.record = true, false
	comes()
}

comes :: proc() {
	g := &app.g
	clear(&app.lines)
	app.menu = .None
	app.side = gfx.random() < 0.5 ? -1 : 1
	app.az, app.iz, app.rng = f64(g.you.lies), f64(g.it.lies), 30
	line(GOLD, g.raider == 1 ? "A RAIDER IS COMING IN." : "ANOTHER RAIDER. THE CREW HAS MENDED WHAT IT COULD.")
	for i in 0 ..< 3 {gfx.tone(620, 120, .Square, 0.04, f32(i) * 220)}
}

tell :: proc() {
	g := &app.g
	for e in g.log {
		if len(app.flash) < cap(app.flash) {append(&app.flash, Flash{e.what, 0.7})}
		switch e.what {
		case .Hit_Raider:
			line(GREEN, "YOUR %s %s FOR %d.", e.weapon == .Forward ? "FORWARD BEAMS" : e.weapon == .Rear ? "REAR BEAM" : "TORPEDO", e.weapon == .Forward ? "HIT" : "HITS", e.n)
			gfx.tone(e.weapon == .Torpedo ? 220 : 880, 220, .Saw, 0.05)
			gfx.noise(260, 0.09, 160)
		case .Hit_You:
			line(RED, "ITS %s YOU FOR %d.", e.weapon == .Forward ? "FORWARD BEAMS HIT" : e.weapon == .Rear ? "REAR BEAM HITS" : "LANCE HITS", e.n)
			gfx.tone(300, 260, .Saw, 0.05)
			gfx.noise(420, 0.14, 120)
		case .Missed_Raider, .Missed_You:
		case .Kickback_You:
			line(RED, "TOO CLOSE! THE TORPEDO STRIKES BACK AT YOU FOR %d.", e.n)
			gfx.noise(400, 0.12, 300)
		case .Kickback_Raider:
			line(GREEN, "TOO CLOSE! THE LANCE STRIKES BACK AT IT FOR %d.", e.n)
		case .Broke_Yours:
			line(RED, "%s OUT.", PARTS[e.sys])
			gfx.tone(140, 200, .Square, 0.05, 420)
		case .Broke_Theirs:
			line(GREEN, "ITS %s OUT.", e.sys == .Forward ? "FORWARD BEAMS ARE" : e.sys == .Rear ? "REAR BEAM IS" : e.sys == .Torpedo ? "LANCE IS" : e.sys == .Thrusters ? "THRUSTERS ARE" : "MAIN DRIVE IS")
		case .Closed:
			line(TEXT, "YOU TURN YOUR BOW ON IT AND CLOSE IN.")
			gfx.tone(120, 400, .Triangle, 0.1)
		case .Veered:
			line(TEXT, "YOU TURN AWAY AND MAKE FOR OPEN SPACE.")
			gfx.tone(90, 500, .Triangle, 0.1)
		case .Stood_By:
			line(TEXT, "YOU STAND BY.")
		case .Screens_Up:
			line(BLUE, "%d TO THE SCREENS.", e.n)
			gfx.tone(440, 200, .Triangle, 0.08)
			gfx.tone(660, 200, .Triangle, 0.06, 120)
		case .Reactor_Ran:
			line(BLUE, "THE REACTOR GIVES %d. SCREENS AT A QUARTER!", e.n)
			gfx.tone(70, 700, .Saw, 0.05)
		case .Repaired:
			line(BLUE, "%s MENDED.", PARTS[e.sys])
			gfx.tone(520, 90, .Square, 0.04)
			gfx.tone(780, 90, .Square, 0.04, 90)
		case .Raider_Closed:
			line(TEXT, "THE RAIDER CLOSES IN.")
			gfx.tone(130, 300, .Triangle, 0.08)
		case .Raider_Veered:
			line(TEXT, "THE RAIDER TURNS AWAY.")
		case .Raider_Waits:
			line(TEXT, "THE RAIDER WAITS.")
		case .Raider_Destroyed:
			line(GOLD, "THE RAIDER BREAKS UP!")
			gfx.noise(1200, 0.16, 200)
		case .Raider_Blew_Up:
			line(GOLD, "DONE FOR, THE RAIDER BLOWS ITSELF UP: %d ON YOU.", e.n)
			gfx.noise(1300, 0.18)
		case .Raider_Escaped:
			line(DIM, "TOO FAR. YOU HAVE LOST CONTACT WITH IT.")
		case .You_Destroyed:
			line(RED, "YOUR SCREENS FAIL.")
			gfx.noise(1800, 0.2, 200)
			gfx.tone(55, 1500, .Saw, 0.08, 200)
		}
	}
	if g.state == .Won || g.state == .Lost {
		app.words = int(gfx.random() * 4) % 4
		if g.points > app.best[g.station] {
			app.best[g.station] = g.points
			app.record = true
			gfx.store_set(fmt.tprintf("best%d", int(g.station)), fmt.tprintf("%d", g.points))
		}
		if g.state == .Won {for f, i in ([4]f32{392, 523, 659, 784}) {gfx.tone(f, 180, .Square, 0.05, 900 + f32(i) * 160)}}
	}
}

order :: proc(o: game.Order, n := 0, sys := game.System.Forward) {
	g := &app.g
	if g.state != .Yours {return}
	if !game.can(g, o) {
		gfx.tone(130, 120, .Square, 0.05)
		return
	}
	if o == .Screens && n == 0 {
		app.menu = .Screens
		return
	}
	if o == .Repair && app.menu != .Repair {
		app.menu = .Repair
		return
	}
	clear(&app.lines)
	if !game.give(g, o, n, sys) {return}
	app.menu = .None
	app.wait = 1.3
	tell()
}

go_on :: proc() {
	g := &app.g
	#partial switch g.state {
	case .Between:
		game.carry_on(g)
		comes()
	case .Won, .Lost:
		play()
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	g := &app.g
	if app.playing {
		if g.state == .Theirs {
			app.wait -= d
			if app.wait <= 0 {
				game.answer(g)
				tell()
			}
		}
		for i := 0; i < len(app.flash); {
			app.flash[i].t -= d
			if app.flash[i].t <= 0 {ordered_remove(&app.flash, i)} else {i += 1}
		}
		k := min(f64(d) * 4, 1)
		app.az += (f64(g.you.lies) - app.az) * k
		app.iz += (f64(g.it.lies) - app.iz) * k
		app.rng += (g.range - app.rng) * k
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
	if !app.playing {
		if c >= '1' && c <= '3' {app.station = game.Station(c - '1')}
		if c == gfx.KEY_ENTER {play()}
		return
	}
	switch {
	case c == gfx.KEY_ESCAPE:
		if app.menu != .None {app.menu = .None} else {app.playing = false}
	case c == gfx.KEY_ENTER:
		go_on()
	case app.menu != .None:
		if c >= '1' && c <= '5' {pick(c - '1')}
		if c == gfx.KEY_BACKSPACE {app.menu = .None}
	case c >= '1' && c <= '9':
		order(game.Order(c - '1'))
	}
}

pick :: proc(i: int) {
	if app.menu == .Screens {
		if i < 3 {order(.Screens, AMOUNTS[i])}
	} else if i < 5 && !app.g.you.ok[game.System(i)] {order(.Repair, 0, game.System(i))}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_STATION && id < ID_STATION + 3:
		app.station = game.Station(id - ID_STATION)
	case id == ID_PLAY:
		play()
	case id == ID_MENU:
		app.playing, app.menu = false, .None
	case id == ID_NEXT:
		go_on()
	case id == ID_BACK:
		app.menu = .None
	case id >= ID_ORDER && id < ID_ORDER + 9:
		order(game.Order(id - ID_ORDER))
	case id >= ID_GIVE && id < ID_GIVE + 5:
		pick(id - ID_GIVE)
	}
}

// ---- drawing ----

// How far from the middle of the plot: the near distances get most of the room.
out :: proc(r: f64) -> f64 {return min(math.ln(1 + r) / math.ln(f64(31)), 1) * (R - 10)}

dots :: proc(ax, ay, bx, by: f64, gap: f64, size: int, col: u32) {
	n := int(math.hypot(bx - ax, by - ay) / gap)
	for i in 0 ..= n {
		k := f64(i) / f64(max(n, 1))
		gfx.rect(int(ax + (bx - ax) * k) - size / 2, int(ay + (by - ay) * k) - size / 2, size, size, col)
	}
}

// Bow up.
PICKET := [?]string{"......#......", ".....###.....", ".....###.....", "....#####....", "....##.##....", "...###.###...", "...#######...", "..#########..", ".###..#..###.", "##....#....##", "#....###....#", ".....###....."}
RAIDER := [?]string{"#...........#", "##.........##", ".##...#...##.", ".###.###.###.", "..#########..", "..####.####..", "...##...##...", "....##.##....", ".....###.....", ".....###.....", "....#.#.#....", "....#...#...."}

// A ship with its bow to the angle a (0 is up, clockwise), turned a pixel at a time.
ship :: proc(rows: []string, x, y, a: f64, col: u32) {
	s, c := math.sin(a), math.cos(a)
	for v in -10 ..= 10 {
		for u in -10 ..= 10 {
			fu, fv := f64(2 * u), f64(2 * v)
			i := int(math.floor((fu * c + fv * s) / 2 + 6.5))
			j := int(math.floor((-fu * s + fv * c) / 2 + 6))
			if j >= 0 && j < len(rows) && i >= 0 && i < len(rows[j]) && rows[j][i] == '#' {gfx.rect(int(x) + 2 * u, int(y) + 2 * v, 2, 2, col)}
		}
	}
}

hitting :: proc(w: game.What) -> f32 {
	for f in app.flash {if f.what == w {return f.t}}
	return 0
}

bar :: proc(y: int, name: string, v, most: int, col: u32) {
	gfx.text(256, y, name, DIM)
	s := fmt.tprintf("%d", v)
	gfx.text(504 - gfx.text_width(s), y, s, TEXT)
	gfx.rect(256, y + 10, 248, 6, PANEL)
	gfx.rect(256, y + 10, clamp(248 * v / max(most, 1), v > 0 ? 1 : 0, 248), 6, col)
}

draw_plot :: proc() {
	g := &app.g
	for y := -R; y < R; y += 2 {
		k := int(math.sqrt(f64(R * R - y * y)))
		gfx.rect(CX - k, CY + y, 2 * k, 2, y < 0 ? ARC_COL : PANEL)
	}
	for r in ([4]f64{1, 5, 6.8, 20}) {
		q := out(r)
		for i in 0 ..< 60 {
			a := f64(i) * math.TAU / 60
			gfx.rect(int(CX + q * math.sin(a)), int(CY - q * math.cos(a)), 1, 1, r == 5 ? GOLD : 0x5a78a8)
		}
	}
	gfx.text(CX + int(out(1)) - 8, CY + 4, "1", 0x5a78a8)
	gfx.text(CX + int(out(5)) - 11, CY + 4, "5", GOLD)
	gfx.text(CX + int(out(20)) - 18, CY + 4, "20", 0x5a78a8)
	gfx.text_c(CX, CY - R + 6, "AHEAD", DIM)
	a := app.az * math.PI / 180 * app.side
	d := max(out(app.rng), 36)
	x, y := CX + d * math.sin(a), CY - d * math.cos(a)
	gone := g.state == .Between || g.state == .Won
	if t := hitting(.Hit_Raider); t > 0 {dots(CX, CY, x, y, 4, 3, int(t * 20) % 2 == 0 ? GREEN : 0xffffff)}
	if t := hitting(.Hit_You); t > 0 {dots(x, y, CX, CY, 4, 3, int(t * 20) % 2 == 0 ? RED : 0xffffff)}
	if !gone {
		// its bow: it sees you at its own bearing
		ship(RAIDER[:], x, y, a + math.PI + app.iz * math.PI / 180 * app.side, RED)
	} else {
		for i in 0 ..< 14 {
			q := f64(i) * 2.4 + 0.3
			r := 4 + f64(i % 5) * 4
			gfx.rect(int(x + r * math.sin(q)), int(y + r * math.cos(q)), 2, 2, i % 2 == 0 ? GOLD : RED)
		}
	}
	if g.state != .Lost {ship(PICKET[:], CX, CY, 0, BLUE)}
	sc := f64(game.screens_now(g)) / game.MAX_SCREENS
	if sc > 0 {
		for i in 0 ..< int(8 + 28 * sc) {
			q := f64(i) * math.TAU / f64(int(8 + 28 * sc))
			gfx.rect(int(CX + 19 * math.sin(q)), int(CY - 19 * math.cos(q)), 2, 2, hitting(.Hit_You) > 0 ? 0xffffff : BLUE)
		}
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
	gfx.text(8, 9, fmt.tprintf("%s: RAIDER %d OF %d", STATIONS[g.station], g.raider, game.RAIDERS[g.station]), GOLD)
	s := fmt.tprintf("POINTS %d", g.points)
	gfx.text(W - 8 - gfx.text_width(s), 9, s, TEXT)
	draw_plot()
	gfx.text(256, 30, "RANGE", DIM)
	gfx.text(256, 42, fmt.tprintf("%.1f", g.range), GOLD, 2)
	gfx.text(326, 48, "THOUSAND KM", DIM)
	gfx.text(256, 64, fmt.tprintf("IT LIES %d%s", g.you.lies, g.you.lies <= game.ARC ? " OFF YOUR BOW" : ", ASTERN"), TEXT)
	gfx.text(256, 76, fmt.tprintf("YOU LIE %d%s", g.it.lies, g.it.lies <= game.ARC ? " OFF ITS BOW" : ", ASTERN OF IT"), DIM)
	bar(94, "YOUR POWER", g.you.power, game.STRENGTH[g.station] * (game.RAIDERS[g.station] + 1), GREEN)
	bar(116, g.quarter ? "SCREENS (AT A QUARTER!)" : "SCREENS", max(game.screens_now(g), 0), game.MAX_SCREENS, BLUE)
	bar(138, "ITS POWER", max(g.it.power, 0), game.STRENGTH[g.station] * 3 / 2 + 1000, RED)
	gfx.text(360, 164, "YOURS", DIM)
	gfx.text(440, 164, "ITS", DIM)
	for p in game.System {
		y := 178 + int(p) * 13
		gfx.text(256, y, p == .Torpedo ? "TORPEDO" : PARTS[p], DIM)
		gfx.text(376, y, g.you.ok[p] ? "OK" : "OUT", g.you.ok[p] ? GREEN : RED)
		gfx.text(440, y, g.it.ok[p] ? "OK" : "OUT", g.it.ok[p] ? GREEN : RED)
	}
	for l, i in app.lines {
		k := l
		gfx.text(8, 270 + i * 12, string(k.buf[:k.n]), k.col)
	}
	switch g.state {
	case .Won, .Lost:
		won := g.state == .Won
		gfx.text_c(W / 2, 336, won ? "THE LINE HOLDS" : "YOU ARE LOST", won ? GREEN : RED, 2)
		gfx.text_c(W / 2, 360, won ? fmt.tprintf("%d RAIDERS STOPPED. WELL FOUGHT.", g.sunk) : LAST_WORDS[app.words], TEXT)
		gfx.text_c(W / 2, 376, app.record ? fmt.tprintf("%d POINTS, YOUR BEST YET!", g.points) : fmt.tprintf("%d POINTS. YOUR BEST: %d", g.points, app.best[g.station]), app.record ? GREEN : DIM)
		gfx.button(W / 2 - 110, 400, "AGAIN (ENTER)", ID_NEXT, INK, GOLD, 2)
	case .Between:
		gfx.button(W / 2 - 134, 370, "NEXT ONE (ENTER)", ID_NEXT, INK, GOLD, 2)
	case .Yours, .Theirs:
		draw_orders()
	}
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

cell :: proc(i: int, top, below: string, on: bool, id: int) {
	x, y := 8 + i % 3 * 167, 342 + i / 3 * 36
	gfx.rect(x, y, 161, 32, BTN)
	gfx.frame(x, y, 161, 32, on ? BLUE : PANEL)
	gfx.text(x + 6, y + 6, top, on ? TEXT : 0x4a587a)
	gfx.text(x + 6, y + 19, below, on ? DIM : 0x3a4664)
	if on {gfx.zone(x, y, 165, 35, id)}
}

draw_orders :: proc() {
	g := &app.g
	mine := g.state == .Yours
	if app.menu == .Screens {
		for n, i in AMOUNTS {cell(i, fmt.tprintf("%d: %d", i + 1, n), "TO THE SCREENS", true, ID_GIVE + i)}
		cell(3, "BACK (ESC)", "", true, ID_BACK)
		return
	}
	if app.menu == .Repair {
		for p in game.System {cell(int(p), fmt.tprintf("%d: %s", int(p) + 1, p == .Torpedo ? "TORPEDO" : PARTS[p]), g.you.ok[p] ? "WORKS" : "OUT", !g.you.ok[p], ID_GIVE + int(p))}
		cell(5, "BACK (ESC)", "", true, ID_BACK)
		return
	}
	for o in game.Order {
		on := mine && game.can(g, o)
		b := fmt.tprintf("COSTS %d", game.COST[o])
		#partial switch o {
		case .Forward, .Rear, .Torpedo:
			sys := o == .Forward ? game.System.Forward : o == .Rear ? .Rear : .Torpedo
			h := game.would_hit(g, o)
			b = !g.you.ok[sys] ? "OUT" : h == 0 ? (o == .Rear ? "ONLY ASTERN" : "ONLY AHEAD") : fmt.tprintf("HITS %d FOR %d", h, game.COST[o])
			if o == .Torpedo && h > 0 && g.range < 5 && g.you.ok[sys] {b = "HITS YOU AS WELL!"}
		case .Close, .Veer:
			if o == .Close && !g.you.ok[.Thrusters] || o == .Veer && !g.you.ok[.Thrusters] && !g.you.ok[.Drive] {b = "ENGINES OUT"}
		case .Screens:
			b = g.screens >= game.MAX_SCREENS ? "FULL" : "MOVE POWER TO THEM"
		case .Reactor:
			b = fmt.tprintf("GIVES %d", game.reactor_gives(g))
		}
		cell(int(o), fmt.tprintf("%d %s", int(o) + 1, NAMES[o]), b, on, ID_ORDER + int(o))
	}
	if !mine {gfx.text(8, 456, "THE RAIDER'S TURN...", DIM)} else if g.screens < 1430 {gfx.text(8, 456, "DANGER: SCREENS LOW", int(app.t * 3) % 2 == 0 ? RED : DIM)} else {gfx.text(8, 456, "YOUR ORDERS? KEYS 1 TO 9", DIM)}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 22, "PICKET DUTY", GOLD, 4)
	lines := [?]string {
		"YOUR SHIP HOLDS THE LINE ALONE. RAIDERS COME ONE BY ONE.",
		"",
		"BEAMS, ENGINES, SCREENS AND REPAIRS ALL DRAW ON ONE STORE OF",
		"POWER, AND SO DO THEIRS. FORWARD WEAPONS REACH AHEAD, THE REAR",
		"BEAM ASTERN. BEAMS HURT MORE THE CLOSER YOU ARE. A TORPEDO",
		"HITS HARD OUT TO 6.8, BUT INSIDE 5 IT STRIKES BACK AT YOU TOO,",
		"AND SO DOES THE RAIDER'S LANCE AT THE RAIDER.",
		"",
		"RUNNING THE REACTOR COSTS NOTHING BUT DROPS YOUR SCREENS TO A",
		"QUARTER UNTIL THE RAIDER HAS HAD ITS TURN. DO IT FAR AWAY.",
	}
	for l, i in lines {gfx.text(6, 72 + i * 15, l, TEXT)}
	x := 8
	for s in game.Station {
		on := app.station == s
		x += gfx.button(x, 238, fmt.tprintf("%d %s", int(s) + 1, STATIONS[s]), ID_STATION + int(s), on ? INK : TEXT, on ? GOLD : BTN) + 14
	}
	gfx.text(8, 264, ABOUT[app.station], DIM)
	if app.best[app.station] > 0 {gfx.text(8, 282, fmt.tprintf("YOUR BEST: %d POINTS", app.best[app.station]), GREEN)}
	gfx.button(W / 2 - 96, 322, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 414, "AFTER \"ENCOUNTER IN THE NEAR THOLIAN SECTOR\"", DIM)
	gfx.text_c(W / 2, 428, "BY BARRY L. ADAMS (SOFTSIDE, MAY 1980).", DIM)
	gfx.text_c(W / 2, 446, "NAMES AND WORLD ARE OUR OWN.", DIM)
}
