#+build js
package main

// Imhotep's page: the pyramid and the four orders of a year, then what the year brought. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x201410
TEXT :: 0xfff0d8
DIM :: 0xb09878
GOLD :: 0xffc840
RED :: 0xff7858
GREEN :: 0xa0d868
BTN :: 0x483020
INK :: 0x201410
BAR_X :: 40
BAR_W :: 432
ROWS :: 228 // the first of the orders
ROW :: 42

Screen :: enum {Title, Orders, Report}
Row :: enum {Workers, Bread, Food, Tels}
NAMES := [Row]string{.Workers = "WORK FORCE", .Bread = "GRAIN FOR THE WORK FORCE", .Food = "GRAIN FOR EVERYONE ELSE", .Tels = "TELS TO SOW"}
STEP := [Row]int{.Workers = 1000, .Bread = 1, .Food = 1, .Tels = 10}

App :: struct {
	screen: Screen,
	g:      game.Game,
	o:      game.Orders,
	row:    Row,
	drag:   bool,
	long:   bool, // fifteen years
	best:   [2]int, // the fewest years, 0 for never
	record: bool,
	shown:  f32, // courses on the screen, rising to what is built
	t:      f32,
}

app: App

ID_YEARS :: 1
ID_PLAY :: 3
ID_MENU :: 4
ID_PLAN :: 5
ID_FEED :: 6
ID_RULE :: 7
ID_ON :: 8
ID_LESS :: 10
ID_MORE :: 14
ID_BAR :: 18

best_key :: proc(long: bool) -> string {return long ? "best15" : "best12"}

main :: proc() {
	buf: [16]u8
	for l in ([2]bool{false, true}) {
		if v, ok := gfx.store_get(best_key(l), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[int(l)] = n}
		}
	}
}

chime :: proc(f: []f32, ms: f32 = 110) {for x, i in f {gfx.tone(x, ms, .Triangle, 0.09, f32(i) * ms)}}

play :: proc() {
	game.start(&app.g, app.long ? 15 : 12, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.o = game.advise(&app.g)
	app.screen, app.record, app.row, app.shown = .Orders, false, .Workers, 0
	chime({330, 392, 440})
}

value :: proc(r: Row) -> int {
	switch r {
	case .Workers: return app.o.workers
	case .Bread: return app.o.bread
	case .Food: return app.o.food
	case .Tels: return app.o.tels
	}
	return 0
}

whole :: proc(r: Row) -> int {
	switch r {
	case .Workers: return app.g.people
	case .Bread, .Food: return app.g.grain
	case .Tels: return app.g.land
	}
	return 1
}

set :: proc(r: Row, n: int) {
	o, g := &app.o, &app.g
	switch r {
	case .Workers:
		o.workers = clamp(n, 0, g.people)
		o.tels = min(o.tels, game.most_tels(g, o.workers))
	case .Bread: o.bread = clamp(n, 0, g.grain - o.food - game.seed_for(o.tels))
	case .Food: o.food = clamp(n, 0, g.grain - o.bread - game.seed_for(o.tels))
	case .Tels: o.tels = clamp(n, 0, min(game.most_tels(g, o.workers), (g.grain - o.bread - o.food) * game.SOWS))
	}
}

feed :: proc() {
	app.o.bread = game.needs(app.o.workers)
	app.o.food = game.needs(app.g.people - app.o.workers)
	app.o = game.trim(&app.g, app.o)
	gfx.tone(520, 40, .Triangle, 0.08)
}

plan :: proc() {
	app.o = game.advise(&app.g)
	gfx.tone(440, 40, .Triangle, 0.08)
}

rule :: proc() {
	was := game.courses(&app.g)
	app.shown = f32(was)
	game.rule(&app.g, app.o)
	app.screen = .Report
	g := &app.g
	#partial switch g.end {
	case .Built:
		chime({392, 523, 659, 784, 1047}, 140)
		if app.best[int(app.long)] == 0 || g.year < app.best[int(app.long)] {
			app.best[int(app.long)], app.record = g.year, true
			gfx.store_set(best_key(app.long), fmt.tprintf("%d", g.year))
		}
	case .None: gfx.noise(200, 0.06); gfx.tone(game.courses(g) > was ? 523 : 262, 160, .Triangle, 0.09, 80)
	case: chime({330, 262, 196, 131}, 200)
	}
}

go_on :: proc() {
	if app.g.end != .None {
		play()
		return
	}
	app.o = game.trim(&app.g, app.o)
	app.screen = .Orders
	gfx.tone(440, 40, .Triangle, 0.08)
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.05))
	app.t += d
	if app.screen != .Title {
		n := f32(app.g.labor) / game.LABOR
		if app.shown < n {app.shown = min(app.shown + d * 2.5, n)} else {app.shown = max(app.shown - d * 5, n)}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

act :: proc(id: int) {
	switch id {
	case ID_YEARS, ID_YEARS + 1: app.long = id != ID_YEARS
	case ID_PLAY: play()
	case ID_MENU: app.screen = .Title
	case ID_PLAN: plan()
	case ID_FEED: feed()
	case ID_RULE: rule()
	case ID_ON: go_on()
	case ID_LESS ..< ID_LESS + 4: nudge(Row(id - ID_LESS), -1)
	case ID_MORE ..< ID_MORE + 4: nudge(Row(id - ID_MORE), 1)
	}
}

nudge :: proc(r: Row, by: int) {
	app.row = r
	set(r, value(r) + by * STEP[r])
	gfx.tone(600, 10, .Square, 0.02)
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if app.screen == .Orders {
		switch c {
		case gfx.KEY_UP: app.row = Row((int(app.row) + 3) % 4); return
		case gfx.KEY_DOWN: app.row = Row((int(app.row) + 1) % 4); return
		case gfx.KEY_LEFT: nudge(app.row, down == 2 ? -5 : -1); return
		case gfx.KEY_RIGHT: nudge(app.row, down == 2 ? 5 : 1); return
		}
	}
	if down == 2 {return}
	if c == gfx.KEY_ESCAPE {
		app.screen = .Title
		return
	}
	switch app.screen {
	case .Title:
		if c == 'Y' {app.long = !app.long}
		if c == gfx.KEY_ENTER {play()}
	case .Orders:
		switch c {
		case 'P': plan()
		case 'F': feed()
		case gfx.KEY_ENTER: rule()
		}
	case .Report:
		if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {go_on()}
	}
}

slide :: proc(x: f32) {
	r := app.row
	n := int(clamp((x - BAR_X) / BAR_W, 0, 1) * f32(whole(r)) + 0.5)
	set(r, n / STEP[r] * STEP[r])
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind == 2 {app.drag = false}
	if kind == 1 && app.drag && app.screen == .Orders {slide(x)}
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if id >= ID_BAR && id < ID_BAR + 4 {
		app.row, app.drag = Row(id - ID_BAR), true
		slide(x)
		return
	}
	act(id)
}

// ---- drawing ----

// 123456 as 123,456
num :: proc(n: int) -> string {
	if n < 0 {return fmt.tprintf("-%s", num(-n))}
	if n < 1000 {return fmt.tprintf("%d", n)}
	return fmt.tprintf("%s,%03d", num(n / 1000), n % 1000)
}

SAND_Y :: 156

palm :: proc(x, y, h: int) {
	for i in 0 ..< h {gfx.rect(x + (i * i) / (h * 3), y - i, 4, 1, i % 5 == 0 ? 0x704818 : 0x8c5c24)}
	tx := x + h / 3
	for s in ([2]int{-1, 1}) {
		for i in 0 ..< 16 {
			gfx.rect(tx + 1 + s * i, y - h - 5 + i * i / 24, 3, 3, 0x4c8c30)
			gfx.rect(tx + 1 + s * i * 3 / 4, y - h - 2 + i * i / 12, 3, 3, 0x3c7428)
		}
	}
	gfx.rect(tx, y - h - 2, 5, 4, 0xa06020)
}

scene :: proc(built: f32) {
	SKY := [6]u32{0x3878b8, 0x5890c0, 0x80a8c0, 0xb0c0b0, 0xe0cc98, 0xf4d488}
	for c, i in SKY {gfx.rect(0, i * SAND_Y / 6, W, SAND_Y / 6 + 1, c)}
	for y := -14; y < 14; y += 1 {
		h := 0
		for h * h + y * y < 196 {h += 1}
		gfx.rect(440 - h, 34 + y, h * 2, 1, 0xfff8c0)
	}
	gfx.rect(0, SAND_Y, W, 34, 0xd8a858)
	gfx.rect(0, SAND_Y + 22, W, 12, 0x4080a8) // the Nile
	for i in 0 ..< 14 {gfx.rect((i * 83 + int(app.t * 8)) % W, SAND_Y + 25 + i * 5 % 8, 14, 1, 0x78b0d0)}
	palm(36, SAND_Y + 14, 40)
	palm(74, SAND_Y + 18, 28)
	palm(462, SAND_Y + 16, 34)
	// 23 courses, each five high and twelve narrower than the last
	for i in 0 ..< game.COURSES {
		if f32(i) >= built {break}
		w := 292 - i * 12
		full := w
		if built < f32(i + 1) {full = int(f32(w) * (built - f32(i))) / 6 * 6}
		x, y := W / 2 - w / 2, SAND_Y + 6 - i * 5
		gfx.rect(x, y, full, 5, i % 2 == 0 ? 0xf0cc80 : 0xe4bc6c)
		gfx.rect(x, y + 4, full, 1, 0xb08840)
		for j := (i % 2) * 6 + 6; j < full; j += 12 {gfx.rect(x + j, y, 1, 5, 0xc09848)}
	}
	if built > 22.9 {
		gfx.rect(W / 2 - 4, SAND_Y - 109 - 4, 8, 4, GOLD)
		gfx.rect(W / 2 - 2, SAND_Y - 113 - 3, 4, 3, 0xfff0a0)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.screen {
	case .Title: draw_title()
	case .Orders: draw_orders()
	case .Report: draw_report()
	}
	if app.screen != .Title {gfx.button(W - 56, 460, "MENU", ID_MENU, TEXT, BTN)}
}

status :: proc() {
	g := &app.g
	left := g.years - g.year
	gfx.text(12, 196, g.year == 0 ? fmt.tprintf("%d YEARS TO BUILD IT", left) : fmt.tprintf("%d YEAR%s DONE, %d LEFT", g.year, g.year == 1 ? "" : "S", left), GOLD)
	s := fmt.tprintf("%d OF %d COURSES", game.courses(g), game.COURSES)
	gfx.text(W - 12 - gfx.text_width(s), 196, s, GOLD)
}

draw_orders :: proc() {
	g, o := &app.g, &app.o
	scene(app.shown)
	status()
	gfx.text(12, 211, fmt.tprintf("%s PEOPLE  %d STOREHOUSES  %s TELS FLOODED", num(g.people), g.grain, num(g.land)), TEXT)
	for r in Row {
		y := ROWS + int(r) * ROW
		on := app.row == r
		if on {gfx.rect(4, y - 3, W - 8, ROW - 4, 0x38241a)}
		gfx.text(12, y, NAMES[r], on ? GOLD : TEXT)
		s, col := "", u32(DIM)
		switch r {
		case .Workers: s = fmt.tprintf("%d.%d COURSES", o.workers / game.LABOR, o.workers * 10 / game.LABOR % 10)
		case .Bread:
			short := o.workers - o.bread * game.FEEDS
			if short > 0 {s, col = fmt.tprintf("%s WILL STARVE", num(short)), RED} else {s = "ALL ARE FED"}
		case .Food:
			more := o.food * game.FEEDS - (g.people - o.workers)
			if more < 0 {s, col = fmt.tprintf("%s WILL STARVE", num(-more)), RED} else if more >= game.FEEDS {s, col = fmt.tprintf("%s MORE WILL COME", num(more)), GREEN} else {s = "ALL ARE FED"}
		case .Tels:
			most := game.most_tels(g, o.workers)
			s = o.tels >= g.land ? "ALL THE LAND" : o.tels >= most ? "NO MORE HANDS" : fmt.tprintf("%d FOR SEED", game.seed_for(o.tels))
		}
		v := num(value(r))
		gfx.text(290 - gfx.text_width(v), y, v, TEXT)
		gfx.text(W - 12 - gfx.text_width(s), y, s, col)
		by := y + 13
		gfx.button(12, by, "-", ID_LESS + int(r), TEXT, BTN)
		gfx.button(W - 28, by, "+", ID_MORE + int(r), TEXT, BTN)
		gfx.rect(BAR_X, by + 2, BAR_W, 10, BTN)
		fill := value(r) * BAR_W / max(whole(r), 1)
		gfx.rect(BAR_X, by + 2, fill, 10, on ? GOLD : 0xc08838)
		gfx.rect(BAR_X + fill - 2, by, 4, 14, TEXT)
		gfx.zone(BAR_X - 8, by - 4, BAR_W + 16, 22, ID_BAR + int(r))
	}
	rest := g.grain - game.used(o^)
	gfx.text(12, 402, fmt.tprintf("%d STOREHOUSES LEFT OVER. ONE FEEDS 1,000 OR SOWS 100 TELS.", rest), rest == 0 ? DIM : TEXT)
	x := 12
	x += gfx.button(x, 424, "FEED ALL (F)", ID_FEED, TEXT, BTN) + 8
	x += gfx.button(x, 424, "OVERSEER'S PLAN (P)", ID_PLAN, TEXT, BTN) + 8
	gfx.button(W - 212, 418, "RULE (ENTER)", ID_RULE, INK, GOLD, 2)
	gfx.text(12, 464, "ARROWS CHOOSE AND CHANGE, OR DRAG THE BARS.", DIM)
}

line :: proc(g: ^game.Game, it: game.Item) -> (a, b: string, col: u32) {
	n := num(it.n)
	col = TEXT
	switch it.kind {
	case .Starved: return fmt.tprintf("%s OF THE PEOPLE STARVED.", n), "", RED
	case .Starved_Workers: return fmt.tprintf("%s OF THE WORK FORCE STARVED. ZOSER HAS HEARD OF IT.", n), "", RED
	case .Rebellion: return fmt.tprintf("THE WORK FORCE REBELLED. %s DIED, WITH YOUR OVERSEER.", n), fmt.tprintf("THE NEW ONE IS %s.", game.OVERSEERS[g.overseer]), RED
	case .Collapse: return fmt.tprintf("%d COURSES FELL, AND A QUARTER OF THE WORK FORCE DIED.", it.n), "", RED
	case .Harvest: return fmt.tprintf("THE HARVEST WAS %s: %d STOREHOUSE%s FROM TEN TELS.", it.n == 1 ? "POOR" : it.n == 2 ? "FAIR" : "RICH", it.n, it.n == 1 ? "" : "S"), "", it.n == 1 ? RED : it.n == 3 ? GREEN : TEXT
	case .Gift: return fmt.tprintf("THE PRIESTS OF AMEN GAVE %d STOREHOUSES.", it.n), "", GREEN
	case .Claim: return fmt.tprintf("THE PRIESTS OF AMEN CLAIMED %d STOREHOUSES.", it.n), "", TEXT
	case .Plague: return fmt.tprintf("A PLAGUE CAME DOWN FROM AMEN-RE. %s DIED.", n), "", RED
	case .Tribute: return fmt.tprintf("NUBIA SENT A TRIBUTE OF %d STOREHOUSES.", it.n), "", GREEN
	case .Campaign: return fmt.tprintf("ZOSER WENT TO WAR AND WON %s TELS FOR THIS YEAR.", n), "", GREEN
	case .Hyksos: return "THE HYKSOS CAME WITH CHARIOTS AND BLACK BLADES.", fmt.tprintf("%s WERE KILLED.", n), RED
	case .Raiders: return "ACHAEANS FROM THE NORTHERN SEA RAIDED THE DELTA.", fmt.tprintf("%s WERE KILLED.", n), RED
	case .Merchants: return fmt.tprintf("MINOANS PAID %d STOREHOUSES TO LEARN HOW YOU BUILD.", it.n), "", GREEN
	case .Bride: return fmt.tprintf("ZOSER'S SYRIAN BRIDE BROUGHT %d STOREHOUSES.", it.n), "", GREEN
	case .Priest: return fmt.tprintf("A REBEL PRIEST LED %s WORKERS OFF INTO SINAI.", n), "", RED
	case .Growth: return fmt.tprintf("%s MORE PEOPLE CAME TO LIVE HERE.", n), "", TEXT
	case .Built:
		if it.n > 0 {return fmt.tprintf("THE PYRAMID ROSE BY %d COURSE%s.", it.n, it.n == 1 ? "" : "S"), "", GOLD}
		return it.n < 0 ? "THE PYRAMID IS LOWER THAN IT WAS." : "NO COURSE WAS FINISHED.", "", GOLD
	case .Low_Flood: return "THE VIZIERS EXPECT A POOR FLOOD.", "", RED
	case .High_Flood: return "THE SNOWS OF ETHIOPIA SWELL THE NILE THIS SPRING.", "", GREEN
	case .Behind: return "PHARAOH IS TROUBLED BY YOUR SLOWNESS.", "", RED
	}
	return
}

draw_report :: proc() {
	g := &app.g
	scene(app.shown)
	status()
	y := 216
	for it in g.items[:g.nitems] {
		a, b, col := line(g, it)
		gfx.text(12, y, a, col)
		y += 14
		if b != "" {gfx.text(28, y, b, col); y += 14}
	}
	y = max(y + 4, 372)
	switch g.end {
	case .None:
	case .Built:
		gfx.text_c(W / 2, y, app.record ? "PHARAOH HAS HIS WISH, SOONER THAN EVER BEFORE HERE." : "PHARAOH HAS HIS WISH. THE PYRAMID IS FINISHED.", GOLD)
		gfx.text_c(W / 2, y + 14, "YOUR REWARD IS THE HONOR OF BEING BURIED WITH HIM.", TEXT)
	case .Late: gfx.text_c(W / 2, y, "THE TIME HAS RUN OUT, AND ZOSER WANTS YOUR HEAD.", RED)
	case .Starved: gfx.text_c(W / 2, y, "SO MANY! YOU WILL BE MADE A MUMMY, AND NOT KILLED FIRST.", RED)
	case .Exiled: gfx.text_c(W / 2, y, "FOR YOUR MISTAKES YOU ARE SENT TO THE RED LAND, FOR GOOD.", RED)
	}
	gfx.button(W / 2 - 112, 420, g.end == .None ? "GO ON (ENTER)" : "AGAIN (ENTER)", ID_ON, INK, GOLD, 2)
}

draw_title :: proc() {
	scene(min(app.t * 6, 23))
	gfx.text_c(W / 2 + 2, 206, "IMHOTEP", 0x6c4418, 4)
	gfx.text_c(W / 2, 204, "IMHOTEP", GOLD, 4)
	L := [7]string {
		"PHARAOH ZOSER WANTS A PYRAMID OF 23 COURSES, AND YOU ARE",
		"HIS MASTER BUILDER. EVERY YEAR, SHARE OUT THE PEOPLE AND",
		"THE GRAIN: SOME BUILD, SOME FARM, AND ALL OF THEM EAT.",
		"90,000 FED WORKERS LAY A COURSE. EVERY TEL OF LAND NEEDS",
		"40 FARMERS. GRAIN TO SPARE BRINGS MORE PEOPLE.",
		"STARVE NEARLY HALF THE PEOPLE, OR THE WORK FORCE TOO OFTEN,",
		"AND IT IS OVER.",
	}
	for l, i in L {gfx.text_c(W / 2, 252 + i * 14, l, i > 4 ? DIM : TEXT)}
	x := 60
	x += gfx.button(x, 360, "TWELVE YEARS", ID_YEARS, app.long ? TEXT : INK, app.long ? BTN : GOLD) + 12
	x += gfx.button(x, 360, "FIFTEEN YEARS", ID_YEARS + 1, app.long ? INK : TEXT, app.long ? GOLD : BTN) + 12
	gfx.text(x, 364, app.long ? "(Y) GENTLER" : "(Y) AS PRINTED", DIM)
	if b := app.best[int(app.long)]; b > 0 {gfx.text_c(W / 2, 382, fmt.tprintf("FINISHED IN %d YEARS", b), GREEN)}
	gfx.button(W / 2 - 104, 396, "PLAY (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 436, "AFTER \"IMHOTEP\" BY TERRY CLARK, APPLE VERSION BY", DIM)
	gfx.text_c(W / 2, 450, "MICHAEL ANTONOVICH (SOFTSIDE, OCTOBER 1980).", DIM)
}
