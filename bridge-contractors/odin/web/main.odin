#+build js
package main

// International Bridge Contractors' page: the desk, the letters and the bid. Rules in ../game.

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

credit :: proc(a, b: string) {
	gfx.text_c(W / 2, 446, a, DIM)
	gfx.text_c(W / 2, 460, b, DIM)
}

BG :: 0x141822
DIM :: 0x8c98b4
BTN :: 0x2c3c60
OFF :: 0x1c2438
INK :: 0x141822
PAPER :: 0xe8dfc4
RED :: 0xff8070
GREEN :: 0x80e090
COL := [4]u32{0xf08058, 0x60b8f0, 0x80d078, 0xd090f0}
FIRM := [4]string{"RED", "BLUE", "GREEN", "VIOLET"}
SEATS := [game.Seat]string{.Nobody = "NOBODY", .Player = "PLAYER", .Computer = "COMPUTER"}
RANKS := [8]string{"OFFICE MANAGER", "DISTRICT MANAGER", "REGIONAL SUPERVISOR", "CORPORATE ADVISOR", "COMPANY REPRESENTATIVE", "V.P. OF PRODUCTION", "COMPANY PRESIDENT", "CHAIRMAN OF THE BOARD"}
KINDS := [game.Kind]string{.Pontoon = "PONTOON", .Beam = "SINGLE BEAM", .Truss = "TRUSS", .Arch = "ARCH", .Cantilever = "CANTILEVER", .Suspension = "SUSPENSION"}
CLIENTS := [9]string{2 = "A POOR VILLAGE", 3 = "A THRIFTY COUNCIL", 4 = "A CAREFUL COUNTY", 5 = "A RAILWAY", 6 = "A BUSY PORT", 7 = "A RICH CITY", 8 = "A KING IN A HURRY"}

// New words for the listing's thirty reports; the amounts are in ../game.
NEWS := [30]string {
	"A NEW TARIFF ON STEEL COSTS THE FIRM $1,000,000.",
	"SOMEBODY ADDED A COLUMN TWICE. IT COSTS $10,000.",
	"THE CHAIRMAN WANTS A HOME FOR OTTERS. IT COSTS $5,000.",
	"AN OLD INSURANCE CLAIM IS SETTLED FOR $100,000.",
	"THE CREWS WORK SLOWLY THIS WEEK. IT COSTS $3,000.",
	"INSPECTORS CONDEMN A BRANCH OFFICE. A NEW ONE COSTS $300,000.",
	"NEW RULES FOR WORK ABROAD COST $2,000.",
	"A BALL COMES THROUGH THE OFFICE WINDOW. IT COSTS $500.",
	"A BARREL OF BOLTS GOES IN THE RIVER. IT COSTS $1,000.",
	"A STRIKE COSTS $50,000 OF WORK.",
	"SOMEBODY HAS STOLEN A CRANE. ANOTHER COSTS $1,000,000.",
	"THE TELEPHONES ARE OUT. IT COSTS $7,000.",
	"THE OLD CHAIRMAN RETIRES. THE PARTY COSTS $30,000.",
	"A BRANCH OFFICE BURNS DOWN. A NEW ONE COSTS $300,000.",
	"THE GOVERNMENT HAS CHANGED ITS MIND. IT MAKES NO DIFFERENCE.",
	"AN OLD CLIENT LIKES ITS BRIDGE SO MUCH IT SENDS $20,000.",
	"THE NEW LABOR CONTRACT SAVES $50,000.",
	"THE FIRM CATCHES A SPY. THE REWARD IS $50,000.",
	"A SHIPLOAD OF MACHINES, BOUGHT CHEAP, SAVES $2,000,000.",
	"THE LABORATORY SELLS A NEW RADIO FOR $1,000,000.",
	"THE BOOKS WERE WRONG, FOR ONCE IN OUR FAVOR: $3,000.",
	"A FRIENDLY LAW SAVES THE FIRM $10,000.",
	"THE FIRM'S SHARES PAY $800,000.",
	"A NEW WAY OF KEEPING THE BOOKS SAVES $4,000.",
	"A RIVAL CLOSES ITS DOORS. ITS CLIENTS BRING $50,000.",
	"A NEW COMPUTER SAVES $50,000.",
	"SOMEBODY PROTESTS IN THE SWAMP. IT MAKES NO DIFFERENCE.",
	"THERE IS TALK OF AN INVESTIGATION. NOTHING COMES OF IT.",
	"THE SECRETARY HAS A NEW GRANDCHILD. CONGRATULATIONS!",
	"THE SECRETARY HAS A COLD AND IS GOING HOME.",
}

Page :: enum {Title, Rules, Desk, Report, Ending}

App :: struct {
	page:   Page,
	seat:   [4]game.Seat,
	g:      game.Game,
	which:  int, // the letter on top
	tenths: [2]int, // the two bids, in tenths of the list cost
	result: game.Result,
	ending: game.Ending,
	odds:   int,
	was:    game.Money, // the cash before the interest
	word:   string,
	buf:    [96]u8,
	t:      f32,
	wait:   f32,
	best:   int, // the fewest turns to the chair
}
app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_CREW :: 3
ID_STUFF :: 4
ID_STUDY :: 5
ID_NEED :: 6
ID_BID :: 7
ID_END :: 8
ID_GO :: 9
ID_SEAT :: 10
ID_LETTER :: 20
ID_PRICE :: 30
ID_RULES :: 40

STEPS := [4]int{-9, -1, 1, 9}

main :: proc() {
	app.seat = {.Player, .Computer, .Nobody, .Nobody}
	app.best = stored("best")
}

say :: proc(format: string, args: ..any) {app.word = fmt.bprintf(app.buf[:], format, ..args)}
nope :: proc() {gfx.tone(140, 90, .Square, 0.05)}
chink :: proc(n := 2) {for i in 0 ..< n {gfx.tone(900 + f32(i) * 180, 40, .Square, 0.04, f32(i) * 50)}}
firm :: proc() -> ^game.Firm {return &app.g.firm[app.g.turn]}
person :: proc() -> bool {return firm().seat == .Player}
seats :: proc(a: game.Seat) -> (n: int) {for s in app.seat {n += int(s == a)}; return}

// Dollars with commas.
cash :: proc(n: game.Money) -> string {
	a := abs(n)
	s: string
	switch {
	case a >= 1000000:
		s = fmt.tprintf("%d,%3d,%3d", a / 1000000, a / 1000 % 1000, a % 1000)
	case a >= 1000:
		s = fmt.tprintf("%d,%3d", a / 1000, a % 1000)
	case:
		s = fmt.tprintf("%d", a)
	}
	b := transmute([]u8)s
	for &c in b {if c == ' ' {c = '0'}}
	return fmt.tprintf("%s$%s", n < 0 ? "-" : "", s)
}

short :: proc(n: game.Money) -> string {return fmt.tprintf("%s$%.1fM", n < 0 ? "-" : "", f32(abs(n)) / 1e6)}

play :: proc() {
	if seats(.Player) == 0 {nope(); return}
	game.start(&app.g, app.seat, seed())
	for i in 0 ..< 5 {gfx.tone(262 + f32(i) * 66, 80, .Square, 0.05, f32(i) * 80)}
	desk()
}

desk :: proc() {
	app.page, app.which, app.wait, app.result = .Desk, 0, 1.4, .None
	app.word = ""
	for &o, i in app.g.offer {app.tenths[i] = 9 * (o.lo + 2)}
}

bid :: proc() {
	o := &app.g.offer[app.which]
	r := game.bid(&app.g, app.which, game.price(o, app.tenths[app.which]))
	switch r {
	case .No_Crews:
		say("YOU NEED %d CREWS FOR THIS BRIDGE.", game.need_crews(o)); nope()
	case .No_Stuff:
		say("YOU NEED %s OF MATERIALS FOR IT.", cash(game.need_stuff(o))); nope()
	case .Again:
		say("\"THAT IS NEARLY RIGHT. ONE BETTER OFFER?\"")
		gfx.tone(440, 90, .Triangle, 0.1); gfx.tone(550, 120, .Triangle, 0.1, 110)
	case .Won:
		report(r)
	case .Lost:
		if app.g.done {report(r)} else {say("\"FAR TOO MUCH!\" THAT CLIENT HAS GONE."); app.which = 1 - app.which; nope()}
	case .None:
		nope()
	}
}

report :: proc(r: game.Result) {
	app.page, app.result, app.wait = .Report, r, person() ? 0.5 : 2.6
	if r == .Won {chink(6)} else {gfx.tone(220, 160, .Triangle, 0.1); gfx.tone(175, 220, .Triangle, 0.1, 170)}
}

finish :: proc() {
	app.was = firm().cash
	app.odds = game.ruin(app.was)
	app.ending = game.end_turn(&app.g)
	if app.ending == .Same && !(app.was < 0 && person()) {onward(); return}
	app.page, app.wait = .Ending, person() ? 0.5 : 2.4
	switch app.ending {
	case .Promoted, .Chairman:
		for i in 0 ..< (app.ending == .Chairman ? 9 : 4) {gfx.tone(392 + f32(i) * 66, 110, .Triangle, 0.1, f32(i) * 110)}
	case .Bust:
		for i in 0 ..< 6 {gfx.tone(330 - f32(i) * 36, 160, .Saw, 0.06, f32(i) * 160)}
	case .Same:
		gfx.tone(160, 200, .Saw, 0.05)
	}
	if app.ending == .Chairman && person() && (app.best == 0 || firm().turns < app.best) {app.best = firm().turns; keep("best", app.best)}
}

onward :: proc() {
	if app.ending == .Chairman || app.g.over {app.page = .Title; return}
	game.next(&app.g)
	// with every player bust there is nobody left to play for
	alive := false
	for &f in app.g.firm {if f.seat == .Player && !f.bust {alive = true}}
	if app.g.over || !alive {app.page = .Title; return}
	desk()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.wait = max(app.wait - d, 0)
	if app.page > .Rules && app.wait <= 0 && !person() {
		#partial switch app.page {
		case .Desk:
			r, i := game.act(&app.g)
			if i >= 0 {app.which = i}
			report(r)
		case .Report:
			finish()
		case .Ending:
			if app.ending != .Chairman {onward()}
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

spend :: proc(id: int) {
	g := &app.g
	switch id {
	case ID_CREW:
		game.hire(g)
	case ID_STUFF:
		game.buy(g)
	case ID_STUDY:
		game.research(g)
	case ID_NEED:
		if _, _, n := game.short_of(firm(), &g.offer[app.which]); n == 0 {return}
		game.outfit(g, app.which)
	}
	app.word = ""
	chink()
}

nudge :: proc(n: int) {
	app.tenths[app.which] = clamp(app.tenths[app.which] + n, 5, 120)
	gfx.tone(400 + f32(app.tenths[app.which]) * 4, 20, .Square, 0.03)
}

look :: proc(i: int) {if !app.g.offer[i].gone {app.which = i; app.word = ""; gfx.noise(30, 0.06)} else {nope()}}

carry_on :: proc() {
	if app.wait > 0 {return}
	if app.page == .Report {finish()} else if app.page == .Ending {onward()}
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	c := int(code)
	arrow := c == gfx.KEY_LEFT || c == gfx.KEY_RIGHT || c == gfx.KEY_UP || c == gfx.KEY_DOWN
	if down == 0 || down == 2 && !(arrow && app.page == .Desk) {return}
	enter := c == gfx.KEY_ENTER || c == gfx.KEY_SPACE
	if c == gfx.KEY_ESCAPE {app.page = .Title; return}
	switch app.page {
	case .Title:
		switch {
		case c >= '1' && c <= '4':
			cycle(c - '1')
		case c == 'R':
			app.page = .Rules
		case enter:
			play()
		}
	case .Rules:
		app.page = .Title
	case .Desk:
		if !person() {return}
		switch c {
		case '1', '2':
			look(c - '1')
		case 'C':
			spend(ID_CREW)
		case 'M':
			spend(ID_STUFF)
		case 'R':
			spend(ID_STUDY)
		case 'N':
			spend(ID_NEED)
		case gfx.KEY_LEFT:
			nudge(-1)
		case gfx.KEY_RIGHT:
			nudge(1)
		case gfx.KEY_DOWN:
			nudge(-9)
		case gfx.KEY_UP:
			nudge(9)
		case 'E':
			finish()
		case gfx.KEY_ENTER:
			bid()
		}
	case .Report, .Ending:
		if enter && person() || enter && app.ending == .Chairman {carry_on()}
	}
}

cycle :: proc(i: int) {app.seat[i] = game.Seat((int(app.seat[i]) + 1) % len(game.Seat))}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	switch id := gfx.hit(x, y); id {
	case ID_PLAY:
		play()
	case ID_MENU:
		app.page = .Title
	case ID_RULES:
		app.page = app.page == .Rules ? .Title : .Rules
	case ID_CREW ..= ID_NEED:
		spend(id)
	case ID_BID:
		bid()
	case ID_END:
		finish()
	case ID_GO:
		carry_on()
	case ID_SEAT ..< ID_SEAT + 4:
		cycle(id - ID_SEAT)
	case ID_LETTER, ID_LETTER + 1:
		look(id - ID_LETTER)
	case ID_PRICE ..< ID_PRICE + 4:
		nudge(STEPS[id - ID_PRICE])
	}
}

// ---- drawing ----

IRON :: 0x606c80

// A slanting bar, as a run of little squares.
bar :: proc(x0, y0, x1, y1: int, col: u32, z := 2) {
	n := max(abs(x1 - x0), abs(y1 - y0), 1)
	for i in 0 ..= n {gfx.rect(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, z, z, col)}
}

// A bridge of each kind over w by 64 pixels of river.
bridge :: proc(x, y, w: int, k: game.Kind) {
	gfx.rect(x, y, w, 64, 0xb8d4e8)
	gfx.rect(x, y + 50, w, 14, 0x3c78a8)
	for i in 0 ..< w / 24 {gfx.rect(x + i * 24 + int(app.t * 6 + f32(i * 7)) % 12, y + 54 + i % 3 * 3, 8, 1, 0x80b0d0)}
	gfx.rect(x, y + 36, 14, 28, 0x6c8848); gfx.rect(x + w - 14, y + 36, 14, 28, 0x6c8848)
	a, b := x + 14, x + w - 14
	l := b - a
	deck := y + 36
	switch k {
	case .Pontoon:
		for i in 0 ..< l / 22 {gfx.rect(a + 4 + i * 22, y + 46 + (int(app.t * 2) + i) % 2, 15, 7, 0x8c6440)}
		gfx.rect(x, y + 42, w, 4, IRON)
		return
	case .Beam:
		gfx.rect(x + 4, deck - 2, w - 8, 7, IRON)
		gfx.rect(a + 2, deck + 5, 6, 18, 0x989080); gfx.rect(b - 8, deck + 5, 6, 18, 0x989080)
	case .Truss:
		n := l / 18
		for i in 0 ..< n {
			x0, x1 := a + l * i / n, a + l * (i + 1) / n
			top0, top1 := i == 0 ? deck : deck - 18, i == n - 1 ? deck : deck - 18
			bar(x0, top0, x1, top1, IRON)
			if i % 2 == 0 {bar(x0, top0, x1, deck, IRON, 1)} else {bar(x0, deck, x1, top1, IRON, 1)}
			gfx.rect(x1, deck - (i == n - 1 ? 0 : 18), 1, 18, IRON)
		}
	case .Arch:
		for i := 0; i < l; i += 2 {
			u := f32(i * 2 - l) / f32(l)
			h := int(40 * (1 - u * u))
			gfx.rect(a + i, y + 48 - h, 3, 4, 0xa85038)
			if i % 12 == 0 && y + 48 - h < deck {gfx.rect(a + i, y + 50 - h, 1, deck - (y + 50 - h), IRON)}
		}
	case .Cantilever:
		for s in 0 ..< 2 {
			p := a + l * (1 + 2 * s) / 4
			gfx.rect(p - 3, deck, 7, 22, 0x989080)
			gfx.rect(p - 1, deck - 26, 3, 26, IRON)
			bar(p, deck - 26, p - l / 4, deck, IRON); bar(p, deck - 26, p + l / 4 - 2, deck - 2, IRON)
			bar(p, deck - 14, p - l / 8, deck, IRON, 1); bar(p, deck - 14, p + l / 8, deck, IRON, 1)
		}
	case .Suspension:
		t0, t1 := a + l / 5, b - l / 5
		for t in ([2]int{t0, t1}) {gfx.rect(t - 2, y + 4, 5, 52, 0xb04830)}
		bar(t0, y + 5, x, deck, IRON, 1); bar(t1, y + 5, x + w - 2, deck, IRON, 1)
		for i := t0; i <= t1; i += 1 {
			u := f32(2 * i - t0 - t1) / f32(t1 - t0)
			h := y + 30 - int(25 * u * u)
			gfx.rect(i, h, 1, 2, IRON)
			if (i - t0) % 8 == 0 {gfx.rect(i, deck - 1, 1, 1, IRON); gfx.rect(i, h, 1, deck - h, 0x8c98a8)}
		}
	}
	gfx.rect(x, deck, w, 3, 0x404858)
}

ladder :: proc(y: int) {
	for i in 0 ..< 4 {
		f := &app.g.firm[i]
		if f.seat == .Nobody {continue}
		x := 8 + i * 126
		on := i == app.g.turn
		gfx.rect(x, y, 118, 30, on ? 0x28344c : 0x1a2130)
		if on {gfx.frame(x, y, 118, 30, COL[i])}
		gfx.text(x + 5, y + 4, FIRM[i], COL[i])
		s := f.bust ? "BUST" : short(f.cash)
		gfx.text(x + 114 - gfx.text_width(s), y + 4, s, f.cash < 0 || f.bust ? RED : TEXT)
		for r in 0 ..< 7 {gfx.rect(x + 5 + r * 16, y + 18, 13, 7, r < f.rank ? GOLD : 0x0c1018)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.page {
	case .Title:
		draw_title(); return
	case .Rules:
		draw_rules(); return
	case .Desk, .Report, .Ending:
	}
	g := &app.g
	f := firm()
	ladder(4)
	gfx.text(8, 42, fmt.tprintf("%s %s", FIRM[g.turn], RANKS[f.rank]), COL[g.turn])
	s := fmt.tprintf("TURN %d", f.turns)
	gfx.text(W - 8 - gfx.text_width(s), 42, s, DIM)
	#partial switch app.page {
	case .Desk:
		draw_desk()
	case .Report:
		draw_report()
	case .Ending:
		draw_ending()
	}
	gfx.button(W - 48, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_desk :: proc() {
	g := &app.g
	f := firm()
	gfx.text(8, 60, "CASH", DIM); gfx.text(48, 60, cash(f.cash), f.cash < 0 ? RED : GOLD)
	gfx.text(184, 60, "CREWS", DIM); gfx.text(232, 60, fmt.tprintf("%d", f.crews), TEXT)
	gfx.text(280, 60, "MATERIALS", DIM); gfx.text(360, 60, short(f.stuff), TEXT)
	gfx.text(424, 60, "LAB", DIM); gfx.text(456, 60, fmt.tprintf("$%dM", f.study / game.MILLION), TEXT)
	gfx.text(8, 80, g.news < 0 ? "NOTHING IN THE NEWS." : NEWS[g.news], g.news < 0 ? DIM : game.NEWS[g.news] < 0 ? RED : game.NEWS[g.news] > 0 ? GREEN : TEXT)
	if g.study >= 0 {gfx.text(8, 94, fmt.tprintf("THE LABORATORY: %s BRIDGES NOW COST US A QUARTER LESS!", KINDS[game.Kind(g.study)]), GREEN)}
	me := person()
	for &o, i in g.offer {
		x := 8 + i * 252
		on := i == app.which && me
		gfx.rect(x, 112, 244, 188, o.gone ? 0x8c8674 : PAPER)
		if on {gfx.frame(x - 2, 110, 248, 192, GOLD); gfx.frame(x - 3, 109, 250, 194, GOLD)}
		if me {gfx.zone(x, 112, 244, 188, ID_LETTER + i)}
		bridge(x + 8, 120, 228, o.kind)
		gfx.text(x + 8, 192, fmt.tprintf("%s BRIDGE", KINDS[o.kind]), INK)
		ft := fmt.tprintf("%d FT", o.feet)
		gfx.text(x + 236 - gfx.text_width(ft), 192, ft, INK)
		gfx.text(x + 8, 208, fmt.tprintf("FOR %s", CLIENTS[o.lo]), 0x705838)
		if o.gone {gfx.text(x + 8, 236, "WENT ELSEWHERE", 0x903020, 2); continue}
		line :: proc(x, y: int, a, b: string, ok: bool) {
			gfx.text(x + 8, y, a, 0x705838)
			gfx.text(x + 236 - gfx.text_width(b), y, b, ok ? INK : 0xb02818)
		}
		line(x, 228, "OUR COST", cash(game.our_cost(f, &o)), true)
		line(x, 242, "CREWS NEEDED", fmt.tprintf("%d", game.need_crews(&o)), f.crews >= game.need_crews(&o))
		line(x, 256, "MATERIALS", cash(game.need_stuff(&o)), f.stuff >= game.need_stuff(&o))
		_, _, n := game.short_of(f, &o)
		line(x, 276, n > 0 ? "TO BUY FIRST" : "READY TO BUILD", n > 0 ? cash(n) : "", true)
	}
	if !me {gfx.text_c(W / 2, 340, fmt.tprintf("%s IS READING ITS LETTERS.", FIRM[g.turn]), COL[g.turn]); return}
	o := &g.offer[app.which]
	tn := app.tenths[app.which]
	// what such a client may pay, on a scale of ten times the list cost and more
	X :: 8
	WIDE :: 496
	at :: proc(t: int) -> int {return X + t * WIDE / 124}
	gfx.rect(X, 322, WIDE, 12, 0x0c1018)
	gfx.rect(at(9 * o.lo), 322, at(9 * o.hi) - at(9 * o.lo), 12, 0x3c7048)
	for k in o.lo ..= o.hi {gfx.rect(at(9 * k) - 1, 322, 2, 12, 0x70b880)}
	c := at(int(game.our_cost(f, o) * 10 / max(game.price(o, 10), 1)))
	gfx.rect(c - 1, 320, 2, 16, RED)
	gfx.rect(at(tn) - 2, 317, 4, 22, GOLD)
	if app.word != "" {gfx.text(8, 306, app.word, WHITE)} else {gfx.text(8, 306, "RED: OUR COST. GREEN: WHAT SUCH A CLIENT MAY PAY, AT MOST.", DIM)}
	gfx.text(8, 346, "BID", DIM)
	gfx.text(40, 342, cash(game.price(o, tn)), GOLD, 2)
	p := game.price(o, tn) - game.our_cost(f, o)
	gfx.text(8, 364, fmt.tprintf("PROFIT %s", cash(p)), p < 0 ? RED : GREEN)
	L := [4]string{"--", "-", "+", "++"}
	for l, i in L {big(262 + i * 36, 342, 32, 30, l, ID_PRICE + i)}
	big(412, 342, 92, 30, "BID (ENTER)", ID_BID, true, INK, GOLD)
	_, _, n := game.short_of(f, o)
	big(8, 380, 244, 30, n > 0 ? "BUY ALL IT NEEDS (N)" : "WE HAVE ALL IT NEEDS", ID_NEED, n > 0, INK, GREEN)
	big(260, 380, 244, 30, "RESEARCH $5,000,000 (R)", ID_STUDY)
	big(8, 416, 160, 30, "5 CREWS $1M (C)", ID_CREW)
	big(176, 416, 160, 30, "MATERIALS $2M (M)", ID_STUFF)
	big(344, 416, 160, 30, "END TURN (E)", ID_END)
	if f.cash < 0 {gfx.text(8, 460, fmt.tprintf("END IN DEBT: IT GROWS BY HALF, AND %d%% RISK OF RUIN.", max(game.ruin(f.cash) * 100 / 300, 1)), RED)}
}

draw_report :: proc() {
	g := &app.g
	o := &g.offer[app.which]
	who := person() ? "YOU" : FIRM[g.turn]
	if app.result == .Won {
		bridge(56, 90, 400, o.kind)
		gfx.text_c(W / 2, 176, fmt.tprintf("%s %s THE CONTRACT!", who, person() ? "GET" : "GETS"), GOLD, 2)
		gfx.text_c(W / 2, 206, fmt.tprintf("%s %s BRIDGE OF %d FEET FOR %s.", o.kind == .Arch ? "AN" : "A", KINDS[o.kind], o.feet, CLIENTS[o.lo]), TEXT)
		gfx.text_c(W / 2, 236, fmt.tprintf("PROFIT %s", cash(g.profit)), g.profit < 0 ? RED : GREEN, 2)
		gfx.text_c(W / 2, 266, fmt.tprintf("THE CLIENT WOULD HAVE PAID %s.", cash(o.top)), DIM)
	} else {
		gfx.text_c(W / 2, 176, "NO CONTRACT THIS TURN", TEXT, 2)
		if app.result == .Lost {gfx.text_c(W / 2, 206, "THE PRICE WAS TOO HIGH, AND THE CLIENTS WENT ELSEWHERE.", DIM)} else {gfx.text_c(W / 2, 206, "NEITHER LETTER LOOKED WORTH AN ANSWER.", DIM)}
	}
	gfx.text_c(W / 2, 310, fmt.tprintf("CASH %s", cash(firm().cash)), firm().cash < 0 ? RED : TEXT, 2)
	if person() {big(W / 2 - 110, 350, 220, 36, "CARRY ON (ENTER)", ID_GO, app.wait <= 0, INK, GOLD)}
}

draw_ending :: proc() {
	g := &app.g
	f := firm()
	name := person() && seats(.Player) == 1 ? "YOU" : FIRM[g.turn]
	be := name == "YOU" ? "ARE" : "IS"
	switch app.ending {
	case .Chairman:
		gfx.text_c(W / 2, 110, fmt.tprintf("%s %s DECLARED", name, be), COL[g.turn], 2)
		gfx.text_c(W / 2, 140, "CHAIRMAN OF THE BOARD", GOLD, 3)
		gfx.text_c(W / 2, 180, fmt.tprintf("IN %d TURNS, WITH %s.", f.turns, cash(f.cash)), TEXT)
		gfx.text_c(W / 2, 204, "BUILT:", DIM)
		y := 222
		for n, k in f.built {if n > 0 {gfx.text_c(W / 2, y, fmt.tprintf("%d %s", n, KINDS[k]), TEXT); y += 14}}
	case .Promoted:
		gfx.text_c(W / 2, 130, fmt.tprintf("%s %s NOW", name, be), COL[g.turn], 2)
		gfx.text_c(W / 2, 160, RANKS[f.rank], GOLD, 2)
		if f.rank < 7 {gfx.text_c(W / 2, 200, fmt.tprintf("THE NEXT STEP TAKES MORE THAN %s.", cash(game.RUNG[f.rank])), TEXT)}
	case .Bust:
		gfx.text_c(W / 2, 130, "THE BANK CALLS IN ITS MONEY", RED, 2)
		gfx.text_c(W / 2, 164, fmt.tprintf("%s %s BANKRUPT, OWING %s.", name, be, cash(-f.cash)), TEXT)
		gfx.text_c(W / 2, 184, fmt.tprintf("THE RISK WAS %d IN 300.", app.odds), DIM)
	case .Same:
		gfx.text_c(W / 2, 130, "THE BANK WAITS", TEXT, 2)
		gfx.text_c(W / 2, 164, fmt.tprintf("THE DEBT GROWS FROM %s TO %s.", cash(-app.was), cash(-f.cash)), RED)
		gfx.text_c(W / 2, 184, fmt.tprintf("THE RISK OF RUIN WAS %d IN 300.", app.odds), DIM)
	}
	if person() || app.ending == .Chairman {big(W / 2 - 110, 350, 220, 36, "CARRY ON (ENTER)", ID_GO, app.wait <= 0, INK, GOLD)}
}

draw_title :: proc() {
	gfx.text_c(W / 2, 14, "INTERNATIONAL BRIDGE", GOLD, 3)
	gfx.text_c(W / 2, 42, "CONTRACTORS", GOLD, 3)
	bridge(56, 76, 400, .Suspension)
	lines := [?]string {
		"YOU ARE AN OFFICE MANAGER WITH $40,000,000 TO SPEND.",
		"PICK A LETTER, BUY THE CREWS AND MATERIALS THE BRIDGE NEEDS,",
		"AND NAME A PRICE. TOO HIGH, AND THE CLIENT GOES ELSEWHERE.",
		"GET PAST $500,000,000 AND RISE TO CHAIRMAN OF THE BOARD",
		"BEFORE ANYBODY ELSE, OR BEFORE THE BANK LOSES PATIENCE.",
	}
	for l, i in lines {gfx.text(12, 156 + i * 15, l, TEXT)}
	for s, i in app.seat {
		x := 8 + i * 126
		gfx.text_c(x + 59, 248, FIRM[i], COL[i])
		big(x, 260, 118, 34, SEATS[s], ID_SEAT + i, true, s == .Nobody ? DIM : INK, s == .Nobody ? OFF : COL[i])
	}
	gfx.text_c(W / 2, 304, "TAP A FIRM TO CHANGE WHO RUNS IT (KEYS 1 TO 4).", DIM)
	ok := seats(.Player) > 0
	big(W / 2 - 110, 324, 220, 38, ok ? "PLAY (ENTER)" : "NEEDS A PLAYER", ID_PLAY, ok, INK, GOLD)
	big(W / 2 - 80, 372, 160, 28, "HOW IT WORKS (R)", ID_RULES)
	if app.best > 0 {gfx.text_c(W / 2, 414, fmt.tprintf("YOUR QUICKEST RISE: %d TURNS.", app.best), GOLD)}
	credit("AFTER \"INTERNATIONAL BRIDGE CONTRACTORS\" BY PHILLIP CASE", "(SOFTSIDE, APRIL 1981).")
}

draw_rules :: proc() {
	gfx.text_c(W / 2, 12, "HOW IT WORKS", GOLD, 2)
	lines := [?]string {
		"EVERY TURN TWO CLIENTS WRITE. YOU CAN BUILD FOR ONE OF THEM.",
		"",
		"CREWS STAY WITH THE FIRM. MATERIALS ARE USED UP.",
		"",
		"THE GREEN BAR SHOWS WHAT SUCH A CLIENT MAY PAY. ITS FIVE",
		"MARKS ARE THE POSSIBLE LIMITS, ALL ABOUT AS LIKELY. BID NO",
		"HIGHER THAN THE LIMIT AND THE BRIDGE IS YOURS. IF YOU ARE OVER",
		"BY A QUARTER OR LESS, THE CLIENT ASKS ONCE FOR A BETTER PRICE.",
		"",
		"RESEARCH SOMETIMES MAKES ONE KIND OF BRIDGE A QUARTER CHEAPER.",
		"THE MORE MONEY IN THE LAB, THE BETTER THE CHANCE: $30,000,000",
		"IS NEARLY SURE. A FIND USES SOME OF IT UP.",
		"",
		"YOU MAY SPEND MORE THAN YOU HAVE. AT THE END OF A TURN A DEBT",
		"GROWS BY HALF, AND THE BANK MAY CLOSE YOU DOWN. THE DEEPER THE",
		"DEBT, THE LIKELIER; THE DESK SHOWS THE RISK.",
		"",
		"THE STEPS: $50, $100, $150, $200, $300, $400 AND $500 MILLION,",
		"ONE STEP A TURN AT MOST. YOU KEEP A RANK EVEN IF THE CASH GOES.",
	}
	for l, i in lines {gfx.text(4, 44 + i * 17, l, TEXT)}
	big(W / 2 - 80, 400, 160, 32, "BACK (ENTER)", ID_RULES, true, INK, GOLD)
}
