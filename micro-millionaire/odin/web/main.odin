#+build js
package main

// Micro Millionaire's page: a desk with three trays (programs, offers, office) and the month's report. The listing
// asked one question after another; here every order can be given and changed until the month ends. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x101812
PANEL :: 0x1a261d
LINE :: 0x2c4032
TEXT :: 0xe4f0e4
DIM :: 0x86a08c
FAINT :: 0x4a5e50
GOLD :: 0xf4c542
GREEN :: 0x74dc84
RED :: 0xf07058
BLUE :: 0x78b8f0
BTN :: 0x24382a
INK :: 0x101812

MONTHS := [12]string{"JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"}
MAGS := [game.Mag]string{.Octet = "OCTET", .Inventive = "INVENTIVE", .Pennywise = "PENNYWISE", .Solder = "SOLDER"}
LIKES := [game.Mag]string{.Octet = "READERS PAY FOR QUALITY AND A THICK MANUAL.", .Inventive = "READERS LIKE A MIDDLING PRICE.", .Pennywise = "READERS WANT BARGAINS. SMALL, BUT IT WORKS.", .Solder = "READERS BUY ANYTHING, EVEN WHAT IS NO GOOD."}
GOALS := [game.Goal]string{.Comfortable = "$100,000: COMFORTABLE", .Millionaire = "$1,000,000: A MILLIONAIRE"}

Tray :: enum {
	Programs,
	Offers,
	Office,
}

Field :: enum {
	Price,
	Copies,
	Octet,
	Inventive,
	Pennywise,
	Solder,
}

Desk :: enum {
	Hours,
	Takers,
	Coders,
	Lines,
	Catalog,
}

App :: struct {
	playing:  bool,
	g:        game.Game,
	goal:     game.Goal,
	best:     [game.Goal]int, // months, 0 none
	record:   bool,
	kept:     bool,
	tray:     Tray,
	pick:     int, // program
	offer:    int,
	field:    Field,
	desk:     Desk,
	amount:   int, // index into COPIES
	report:   bool, // the month's report is up
	signing:  bool, // the offer picked is being published
	price:    int,
	pages:    int,
	dropping: bool, // asked once
	ticks:    [game.SITTING / game.TICK]game.Tick,
	testing:  bool,
	tick:     f32,
	last_tick: int,
	said:     [64]u8,
	said_n:   int,
	t:        f32,
}

app: App
store: [8192]u8

COPIES := [9]int{10, 25, 50, 100, 250, 500, 1000, 2500, 5000}

ID_GOAL :: 1
ID_PLAY :: 4
ID_KEPT :: 5
ID_MENU :: 6
ID_END :: 7
ID_TRAY :: 10
ID_ROW :: 20
ID_LESS :: 30 // + field
ID_MORE :: 40
ID_BUY :: 50
ID_TEST :: 51
ID_DROP :: 52
ID_FIELD :: 55
ID_LOOK :: 70
ID_SIGN :: 74
ID_NO :: 78
ID_OK :: 82
ID_CANCEL :: 83
ID_PRICE_LESS :: 84
ID_PRICE_MORE :: 85
ID_PAGES_LESS :: 86
ID_PAGES_MORE :: 87
ID_DESK_LESS :: 90
ID_DESK_MORE :: 100
ID_SKIP :: 110

main :: proc() {
	buf: [16]u8
	for s in game.Goal {
		if v, ok := gfx.store_get(fmt.tprintf("best%d", int(s)), buf[:]); ok {
			if n, nok := strconv.parse_int(v); nok {app.best[s] = n}
		}
	}
	look_for_kept()
}

look_for_kept :: proc() {
	v, ok := gfx.store_get("house", store[:])
	g: game.Game
	app.kept = ok && game.load(&g, v)
	if app.kept {app.g = g}
}

keep :: proc() {gfx.store_set("house", game.save(&app.g, context.temp_allocator))}

say :: proc(format: string, args: ..any) {app.said_n = len(fmt.bprintf(app.said[:], format, ..args))}

no :: proc(why: string) {
	say("%s", why)
	gfx.tone(130, 110, .Square, 0.05)
}

click :: proc(f: f32 = 600) {gfx.tone(f, 25, .Triangle, 0.06)}

opened :: proc() {
	app.playing, app.report, app.signing, app.testing, app.record, app.dropping = true, false, false, false, false, false
	app.goal = app.g.goal
	app.tray = len(app.g.list) == 0 ? .Offers : .Programs
	app.pick, app.offer, app.said_n = 0, 0, 0
	gfx.tone(440, 80, .Triangle, 0.08)
	gfx.tone(660, 120, .Triangle, 0.08, 80)
}

play :: proc() {
	game.begin(&app.g, app.goal, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	opened()
	say("YOU RAISED %s AND SPENT $2,000 OF IT ON A COMPUTER.", money(app.g.cash + 2000))
	keep()
}

leave :: proc() {
	app.playing = false
	look_for_kept()
}

money :: proc(n: int) -> string {
	a := abs(n)
	sign := n < 0 ? "-" : ""
	if a >= 1000000 {return fmt.tprintf("%s$%d,%03d,%03d", sign, a / 1000000, a / 1000 % 1000, a % 1000)}
	if a >= 1000 {return fmt.tprintf("%s$%d,%03d", sign, a / 1000, a % 1000)}
	return fmt.tprintf("%s$%d", sign, a)
}

title :: proc(first, last: int) -> string {return fmt.tprintf("%s %s", game.FIRST[first], game.LAST[last])}

// ---- orders ----

STEPS := [?]int{0, 100, 200, 300, 400, 500, 750, 1000, 1500, 2000, 2500, 3000, 4000, 5000, 6000, 8000, 10000, 12000, 15000, 20000}

ladder :: proc(v, way: int) -> int {
	if way > 0 {
		for s in STEPS {if s > v {return s}}
		return STEPS[len(STEPS) - 1]
	}
	#reverse for s in STEPS {if s < v {return s}}
	return 0
}

change :: proc(f: Field, way: int) {
	g := &app.g
	app.field = f
	app.said_n = 0
	if f == .Copies {
		app.amount = clamp(app.amount + way, 0, len(COPIES) - 1)
		click()
		return
	}
	if app.pick >= len(g.list) {return}
	p := g.list[app.pick]
	if f == .Price {
		game.set_price(g, app.pick, p.price + way)
	} else {
		m := game.Mag(int(f) - int(Field.Octet))
		game.set_ads(g, app.pick, m, ladder(p.ads[m], way))
		total := 0
		for q in g.list {total += q.ads[m]}
		if total > game.CEILING[m] {say("%s HAS NO MORE READERS TO GIVE THAN %s BUYS.", MAGS[m], money(game.CEILING[m]))} else {say("%s", LIKES[m])}
	}
	click(way > 0 ? 700 : 500)
	keep()
}

buy :: proc() {
	g := &app.g
	if app.pick >= len(g.list) {return}
	n := COPIES[app.amount]
	if game.copies_cost(g.list[app.pick], n) > g.cash {
		no("NOT THE CASH FOR THAT.")
		return
	}
	game.copies(g, app.pick, n)
	say("%d COPIES, WITH MANUALS.", n)
	gfx.noise(180, 0.05)
	gfx.tone(520, 60, .Square, 0.03, 160)
	keep()
}

test :: proc() {
	g := &app.g
	if app.pick >= len(g.list) {return}
	r, ok := game.debug(g, app.pick)
	if !ok {
		no("NOT THE TIME FOR THAT: IT TAKES FOUR HOURS.")
		return
	}
	app.ticks, app.testing, app.tick, app.last_tick = r, true, 0, -1
	app.said_n = 0
	keep()
}

tested :: proc() {
	app.testing = false
	seen, zapped := 0, 0
	for k in app.ticks {
		if k != .Fine {seen += 1}
		if k == .Zapped {zapped += 1}
	}
	if seen == 0 {say("NO BUG SEEN IN FOUR HOURS. THAT PROVES NOTHING YET.")} else if zapped == 0 {say("THERE IS A BUG IN THERE, AND IT GOT AWAY.")} else {say("%d BUG%s ZAPPED.", zapped, zapped > 1 ? "S" : "")}
}

drop :: proc() {
	g := &app.g
	if app.pick >= len(g.list) {return}
	if !app.dropping {
		app.dropping = true
		say("STOP SELLING IT FOR GOOD? PRESS X AGAIN.")
		return
	}
	app.dropping = false
	game.drop(g, app.pick)
	app.pick = clamp(app.pick, 0, max(len(g.list) - 1, 0))
	say("GONE. THE TAPES FETCHED A LITTLE.")
	gfx.tone(200, 200, .Triangle, 0.08)
	keep()
}

look :: proc(i: int) {
	g := &app.g
	if i >= len(g.offers) || !g.offers[i].open {return}
	app.offer = i
	o := g.offers[i]
	if o.looked > 1 {
		no("YOU HAVE SEEN ALL THERE IS TO SEE.")
		return
	}
	if !game.look(g, i) {
		no("NO TIME LEFT THIS MONTH.")
		return
	}
	say("%s", o.looked == 0 ? "A QUICK LOOK. ANOTHER TWO HOURS WOULD TELL MORE." : "NOW YOU KNOW ABOUT WHAT IT IS WORTH.")
	for k in 0 ..< 3 {gfx.tone(800 + f32(k) * 100, 40, .Square, 0.03, f32(k) * 60)}
	keep()
}

sign :: proc(i: int) {
	g := &app.g
	if i >= len(g.offers) || !g.offers[i].open {return}
	app.offer = i
	if len(g.list) == game.MAX_ON_SALE {
		no("EIGHT PROGRAMS ARE ALL YOU CAN HANDLE. DROP ONE FIRST.")
		return
	}
	app.signing = true
	app.price = g.offers[i].worth > 0 ? g.offers[i].worth : 15
	app.pages = min(14, g.minutes / 30)
	click()
}

signed :: proc() {
	g := &app.g
	if !game.publish(g, app.offer, app.price, app.pages) {
		no("NOT THE TIME TO WRITE THAT MANY PAGES.")
		return
	}
	app.signing = false
	app.pick = len(g.list) - 1
	app.tray = .Programs
	app.field = .Octet
	say("NOW ADVERTISE IT. ORDERS COME TWO MONTHS LATER.")
	for f, i in ([3]f32{392, 494, 587}) {gfx.tone(f, 90, .Square, 0.04, f32(i) * 90)}
	keep()
}

turn_down :: proc(i: int) {
	if i >= len(app.g.offers) {return}
	game.turn_down(&app.g, i)
	click(300)
	keep()
}

set_desk :: proc(k: Desk, way: int) {
	g := &app.g
	app.desk = k
	app.said_n = 0
	ok := true
	switch k {
	case .Hours:
		ok = game.set_week(g, g.week + 20 * way)
		if !ok {no("YOU HAVE WORKED THOSE HOURS ALREADY.")}
	case .Takers, .Coders:
		c := k == .Coders
		if way > 0 {
			ok = game.hire(g, c)
			if !ok {no(g.cash < (c ? game.CODER_GEAR : game.TAKER_GEAR) ? "NOT THE CASH FOR THEIR EQUIPMENT." : "NO TIME LEFT TO INTERVIEW ANYBODY.")}
		} else {
			had := c ? g.coders : g.takers
			ok = game.let_go(g, c)
			if !ok && had > 0 {no("THEIR TIME IS SPENT ALREADY. WAIT FOR NEXT MONTH.")}
		}
	case .Lines:
		game.set_lines(g, g.lines + way)
	case .Catalog:
		if !game.can_mail(g) {no("A THOUSAND NAMES ARE THE LEAST. ADS BRING THEM IN."); ok = false} else {game.set_mailing(g, !g.mailing)}
	}
	if ok {click(way > 0 ? 700 : 500)}
	keep()
}

end_month :: proc() {
	g := &app.g
	game.end_month(g)
	app.report, app.signing, app.dropping, app.said_n = true, false, false, 0
	app.offer = 0
	if g.end == .Going {
		keep()
		up := g.last.sales > game.to_pay(g)
		gfx.tone(up ? 523 : 392, 90, .Square, 0.04)
		gfx.tone(up ? 659 : 330, 140, .Square, 0.04, 100)
		return
	}
	gfx.store_set("house", "")
	app.kept = false
	if g.end == .Won {
		if app.best[g.goal] == 0 || g.month < app.best[g.goal] {
			app.best[g.goal], app.record = g.month, true
			gfx.store_set(fmt.tprintf("best%d", int(g.goal)), fmt.tprintf("%d", g.month))
		}
		for f, i in ([6]f32{392, 523, 659, 784, 659, 1047}) {gfx.tone(f, 160, .Square, 0.05, f32(i) * 140)}
	} else {
		gfx.tone(220, 400, .Saw, 0.05)
		gfx.tone(147, 800, .Saw, 0.06, 400)
	}
}

go_on :: proc() {
	if app.g.end != .Going {
		play()
		return
	}
	app.report = false
	if len(app.g.list) == 0 {app.tray = .Offers}
	click()
}

show :: proc(t: Tray) {
	app.tray, app.signing, app.dropping, app.said_n = t, false, false, 0
	click()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	if app.playing && app.testing {
		app.tick += d * 9
		k := int(app.tick)
		if k != app.last_tick && k < len(app.ticks) {
			app.last_tick = k
			switch app.ticks[k] {
			case .Fine:
				gfx.tone(k % 2 == 0 ? 740 : 700, 20, .Square, 0.015)
			case .Seen:
				gfx.tone(240, 80, .Saw, 0.05)
			case .Zapped:
				gfx.noise(160, 0.12)
				gfx.tone(1200, 90, .Saw, 0.05)
			}
		}
		if app.tick > f32(len(app.ticks)) + 3 {tested()}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	g := &app.g
	arrow := c >= gfx.KEY_LEFT && c <= gfx.KEY_DOWN
	if down == 2 && !arrow {return}
	if !app.playing {
		switch c {
		case '1', '2':
			app.goal = game.Goal(c - '1')
		case gfx.KEY_ENTER:
			play()
		case 'C':
			if app.kept {opened()}
		}
		return
	}
	if app.testing {
		tested()
		return
	}
	if c == gfx.KEY_ESCAPE {
		if app.signing {app.signing = false} else {leave()}
		return
	}
	if app.report {
		if c == gfx.KEY_ENTER {go_on()}
		return
	}
	way := c == gfx.KEY_LEFT ? -1 : c == gfx.KEY_RIGHT ? 1 : 0
	row := c == gfx.KEY_UP ? -1 : c == gfx.KEY_DOWN ? 1 : 0
	if app.signing {
		if way != 0 {app.price = clamp(app.price + way, 1, 99)}
		if row != 0 {set_pages(-2 * row)}
		if c == gfx.KEY_ENTER {signed()}
		return
	}
	switch c {
	case '1' ..= '3':
		show(Tray(c - '1'))
		return
	case gfx.KEY_ENTER:
		end_month()
		return
	}
	if c != 'X' {app.dropping = false}
	switch app.tray {
	case .Programs:
		if row != 0 {
			app.pick = clamp(app.pick + row, 0, max(len(g.list) - 1, 0))
			app.said_n = 0
		}
		if way != 0 {change(app.field, way)}
		switch c {
		case 'P':
			app.field = .Price
		case 'C':
			app.field = .Copies
		case 'A':
			app.field = app.field < .Octet || app.field == .Solder ? .Octet : Field(int(app.field) + 1)
			if len(g.list) > 0 {say("%s", LIKES[game.Mag(int(app.field) - int(Field.Octet))])}
		case 'B':
			buy()
		case 'T':
			test()
		case 'X':
			drop()
		}
	case .Offers:
		if row != 0 {app.offer = clamp(app.offer + row, 0, max(len(g.offers) - 1, 0))}
		switch c {
		case 'L':
			look(app.offer)
		case 'P':
			sign(app.offer)
		case 'N':
			turn_down(app.offer)
		}
	case .Office:
		if row != 0 {app.desk = Desk(clamp(int(app.desk) + row, 0, len(Desk) - 1))}
		if way != 0 {set_desk(app.desk, way)}
	}
}

set_pages :: proc(n: int) {
	app.pages = clamp(app.pages + n, 0, 40)
	click()
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	if app.playing && app.testing {
		tested()
		return
	}
	id := gfx.hit(x, y)
	if id != ID_DROP {app.dropping = false}
	switch id {
	case ID_GOAL, ID_GOAL + 1:
		app.goal = game.Goal(id - ID_GOAL)
	case ID_PLAY:
		if app.playing {go_on()} else {play()}
	case ID_KEPT:
		opened()
	case ID_MENU:
		leave()
	case ID_END:
		end_month()
	case ID_TRAY ..= ID_TRAY + 2:
		show(Tray(id - ID_TRAY))
	case ID_ROW ..= ID_ROW + 7:
		app.pick, app.said_n = id - ID_ROW, 0
		click()
	case ID_LESS ..= ID_LESS + 5:
		change(Field(id - ID_LESS), -1)
	case ID_MORE ..= ID_MORE + 5:
		change(Field(id - ID_MORE), 1)
	case ID_BUY:
		buy()
	case ID_TEST:
		test()
	case ID_DROP:
		drop()
	case ID_LOOK ..= ID_LOOK + 2:
		look(id - ID_LOOK)
	case ID_SIGN ..= ID_SIGN + 2:
		sign(id - ID_SIGN)
	case ID_NO ..= ID_NO + 2:
		turn_down(id - ID_NO)
	case ID_OK:
		signed()
	case ID_CANCEL:
		app.signing = false
	case ID_PRICE_LESS:
		app.price = max(app.price - 1, 1)
		click()
	case ID_PRICE_MORE:
		app.price = min(app.price + 1, 99)
		click()
	case ID_PAGES_LESS:
		set_pages(-2)
	case ID_PAGES_MORE:
		set_pages(2)
	case ID_DESK_LESS ..= ID_DESK_LESS + 4:
		set_desk(Desk(id - ID_DESK_LESS), -1)
	case ID_DESK_MORE ..= ID_DESK_MORE + 4:
		set_desk(Desk(id - ID_DESK_MORE), 1)
	}
}

// ---- drawing ----

key :: proc(x, y, w: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, 26, on ? bg : PANEL)
	gfx.text_c(x + w / 2, y + 9, label, on ? fg : FAINT)
	if on {gfx.zone(x - 2, y - 2, w + 4, 30, id)}
}

right :: proc(x, y: int, s: string, col: u32) {gfx.text(x - gfx.text_width(s), y, s, col)}

hours :: proc(minutes: int) -> string {return minutes % 60 == 0 ? fmt.tprintf("%d H", minutes / 60) : fmt.tprintf("%.1f H", f64(minutes) / 60)}

date :: proc(m: int) -> string {return fmt.tprintf("%s %d", MONTHS[m % 12], 1980 + m / 12)}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if !app.playing {
		draw_title()
		return
	}
	if app.report {
		draw_report()
		return
	}
	g := &app.g
	gfx.text(8, 6, date(g.month), GOLD, 2)
	gfx.text(160, 6, money(g.cash), g.cash < 0 ? RED : GREEN, 2)
	due := game.to_pay(g)
	right(504, 4, fmt.tprintf("TO PAY %s", money(due)), due > g.cash ? RED : DIM)
	right(504, 16, fmt.tprintf("TIME LEFT %s", hours(g.minutes)), g.minutes < 240 ? RED : DIM)
	open := 0
	for o in g.offers {if o.open {open += 1}}
	names := [Tray]string{.Programs = fmt.tprintf("1 PROGRAMS (%d)", len(g.list)), .Offers = fmt.tprintf("2 OFFERS (%d)", open), .Office = "3 OFFICE"}
	for t in Tray {
		on := app.tray == t
		key(8 + int(t) * 168, 30, 160, names[t], ID_TRAY + int(t), true, on ? INK : TEXT, on ? GOLD : BTN)
	}
	switch app.tray {
	case .Programs:
		draw_programs()
	case .Offers:
		draw_offers()
	case .Office:
		draw_office()
	}
	hint := ""
	if app.said_n > 0 {hint = string(app.said[:app.said_n])} else {hint = advice()}
	gfx.text(8, 426, len(hint) > 62 ? hint[:62] : hint, app.said_n > 0 ? GOLD : DIM)
	if !app.signing {gfx.button(8, 444, fmt.tprintf("END %s (ENTER)", MONTHS[g.month % 12]), ID_END, INK, GREEN, 2)}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
	if app.testing {draw_test()}
}

advice :: proc() -> string {
	g := &app.g
	if len(g.list) == 0 {return app.tray == .Offers ? "LOOK AT WHAT CAME IN. MOST OF IT IS NOT WORTH SELLING." : "NOTHING ON SALE YET. SEE THE OFFERS."}
	for p in g.list {if p.due[0] > p.stock {return fmt.tprintf("%s: %d ORDERS TO SEND, %d COPIES.", title(p.first, p.last), p.due[0], p.stock)}}
	n := 0
	for p in g.list {n += min(p.due[0], p.stock)}
	if n > game.hands(g) {return fmt.tprintf("%d TO SEND, HANDS FOR %d. HIRE AN ORDER TAKER.", n, game.hands(g))}
	if game.all_ads(g) == 0 {return "NO ADS, NO ORDERS. SOME MONEY SHOULD GO TO THE MAGAZINES."}
	if app.tray == .Programs {return "KEYS: ARROWS, P PRICE, A ADS, C COPIES, B BUY, T TEST, X DROP."}
	if app.tray == .Offers {return "KEYS: ARROWS, L LOOK, P PUBLISH, N NO."}
	return "KEYS: ARROWS."
}

draw_programs :: proc() {
	g := &app.g
	gfx.text(12, 66, "ON SALE", DIM)
	right(196, 66, "PRICE", DIM)
	right(252, 66, "NAME", DIM)
	right(316, 66, "ADS", DIM)
	right(380, 66, "COPIES", DIM)
	right(440, 66, "TO SEND", DIM)
	right(504, 66, "COMING", DIM)
	for p, i in g.list {
		y := 78 + i * 20
		on := i == app.pick
		gfx.rect(8, y, 496, 18, on ? LINE : PANEL)
		gfx.text(12, y + 5, title(p.first, p.last), on ? 0xffffff : TEXT)
		right(196, y + 5, money(p.price), TEXT)
		right(252, y + 5, p.standing > 90 ? "GOOD" : p.standing > 65 ? "FAIR" : p.standing > 40 ? "TIRED" : "SPENT", p.standing > 90 ? GREEN : p.standing > 65 ? TEXT : p.standing > 40 ? GOLD : RED)
		right(316, y + 5, money(game.ads_of(p)), game.ads_of(p) == 0 ? DIM : TEXT)
		right(380, y + 5, fmt.tprintf("%d", p.stock), p.stock < p.due[0] ? RED : TEXT)
		right(440, y + 5, fmt.tprintf("%d", p.due[0]), p.due[0] == 0 ? DIM : TEXT)
		right(504 - 4, y + 5, fmt.tprintf("%d", p.due[1]), p.due[1] == 0 ? DIM : TEXT)
		gfx.zone(8, y - 1, 496, 20, ID_ROW + i)
	}
	if len(g.list) == 0 {
		gfx.text_c(W / 2, 130, "YOUR SHELVES ARE EMPTY.", TEXT)
		return
	}
	app.pick = clamp(app.pick, 0, len(g.list) - 1)
	p := g.list[app.pick]
	gfx.rect(8, 246, 496, 170, PANEL)
	gfx.text(16, 252, title(p.first, p.last), GOLD)
	s := p.rating == 0 ? "NEVER LOOKED AT" : fmt.tprintf("RATED %d", p.rating)
	right(496, 252, p.clean == 0 ? fmt.tprintf("%s, %s", s, "UNTESTED OR BUGGY") : fmt.tprintf("%s, %d H WITHOUT A BUG", s, p.clean / 60), p.clean < 480 ? RED : DIM)
	field(16, 266, "P PRICE", money(p.price), .Price)
	if p.worth > 0 {gfx.text(20, 306, fmt.tprintf("WORTH ABOUT %s", money(p.worth)), DIM)}
	field(150, 266, "C COPIES", fmt.tprintf("%d", COPIES[app.amount]), .Copies)
	cost := game.copies_cost(p, COPIES[app.amount])
	key(284, 278, 100, fmt.tprintf("BUY %s", money(cost)), ID_BUY, cost <= g.cash)
	key(390, 278, 106, "TEST: 4 H", ID_TEST, g.minutes >= game.SITTING)
	for m in game.Mag {field(16 + int(m) * 122, 322, fmt.tprintf("%s%s", m == .Octet ? "A " : "", MAGS[m]), money(p.ads[m]), Field(int(m) + int(Field.Octet)))}
	gfx.text(20, 366, "ADS A MONTH, UNTIL YOU CHANGE THEM. ORDERS TAKE TWO MONTHS.", DIM)
	gfx.text(20, 390, fmt.tprintf("LAST MONTH: %d SENT, %d CAME BACK. %d IN ALL.", p.shipped, p.returned, p.total), DIM)
	key(420, 384, 76, app.dropping ? "SURE?" : "DROP IT", ID_DROP, true, app.dropping ? INK : RED, app.dropping ? RED : BTN)
}

field :: proc(x, y: int, name, value: string, f: Field) {
	on := app.field == f
	gfx.text(x + 4, y, name, on ? GOLD : DIM)
	key(x, y + 12, 26, "-", ID_LESS + int(f))
	gfx.rect(x + 28, y + 12, 58, 26, BG)
	if on {gfx.frame(x + 28, y + 12, 58, 26, GOLD)}
	gfx.text_c(x + 57, y + 21, value, TEXT)
	key(x + 88, y + 12, 26, "+", ID_MORE + int(f))
}

draw_offers :: proc() {
	g := &app.g
	if app.signing {
		draw_signing()
		return
	}
	for o, i in g.offers {
		y := 68 + i * 112
		on := i == app.offer
		gfx.rect(8, y, 496, 104, PANEL)
		if on {gfx.frame(8, y, 496, 104, GOLD)}
		gfx.text(18, y + 10, title(o.first, o.last), o.open ? 0xffffff : FAINT, 2)
		if !o.open {
			gfx.text(18, y + 44, "GONE.", FAINT)
			continue
		}
		gfx.rect(18, y + 34, 300, 14, BG)
		if o.looked == 0 {gfx.text(24, y + 37, "NOT LOOKED AT YET", DIM)} else {
			z := o.looked == 1 ? 19 : 7
			a, b := max(o.rating - z, 1), min(o.rating + z, 100)
			gfx.rect(18 + a * 3, y + 34, (b - a) * 3, 14, 0x3a5a42)
			gfx.rect(17 + o.rating * 3, y + 34, 3, 14, o.rating > 70 ? GREEN : o.rating > 50 ? GOLD : RED)
			gfx.text(328, y + 37, fmt.tprintf("%d OF 100", o.rating), TEXT)
		}
		gfx.text(18, y + 54, o.worth > 0 ? fmt.tprintf("PEOPLE WOULD PAY ABOUT %s.", money(o.worth)) : "WHAT IS IT WORTH? THE LONGER LOOK WILL TELL.", o.worth > 0 ? TEXT : DIM)
		key(18, y + 70, 180, o.looked == 0 ? "L: LOOK, HALF AN HOUR" : o.looked == 1 ? "L: LOOK, TWO HOURS" : "SEEN IT ALL", ID_LOOK + i, o.looked < 2)
		key(206, y + 70, 150, "P: PUBLISH IT", ID_SIGN + i, true, INK, GOLD)
		key(364, y + 70, 130, "N: NO, THANKS", ID_NO + i)
	}
}

draw_signing :: proc() {
	g := &app.g
	o := g.offers[app.offer]
	gfx.rect(8, 68, 496, 340, PANEL)
	gfx.text_c(W / 2, 84, title(o.first, o.last), GOLD, 2)
	gfx.text_c(W / 2, 110, o.looked == 0 ? "YOU HAVE NOT EVEN LOOKED AT IT." : o.worth > 0 ? fmt.tprintf("RATED %d. PEOPLE WOULD PAY ABOUT %s.", o.rating, money(o.worth)) : fmt.tprintf("RATED %d, AFTER A QUICK LOOK.", o.rating), o.looked == 0 ? RED : TEXT)
	gfx.text(60, 151, "PRICE", TEXT)
	key(190, 142, 40, "-", ID_PRICE_LESS)
	gfx.text_c(280, 147, money(app.price), TEXT, 2)
	key(330, 142, 40, "+", ID_PRICE_MORE)
	gfx.text(60, 191, "MANUAL PAGES", TEXT)
	key(190, 182, 40, "-", ID_PAGES_LESS, app.pages > 0)
	gfx.text_c(280, 187, fmt.tprintf("%d", app.pages), TEXT, 2)
	key(330, 182, 40, "+", ID_PAGES_MORE, app.pages < 40)
	over := app.pages * 30 > g.minutes
	gfx.text(380, 191, hours(app.pages * 30), over ? RED : DIM)
	lines := [?]string {
		"A PRICE NEAR ITS WORTH TAKES THE MOST MONEY. OVER $25 IT GOES",
		"ON A DISK, AT THREE TIMES THE COST.",
		"A MANUAL HELPS IT SELL. EACH PAGE TAKES YOU HALF AN HOUR NOW,",
		"AND MUST BE PRINTED FOR EVERY COPY.",
		"THE AUTHOR GETS A FIFTH OF WHAT IT SELLS FOR.",
	}
	for l, i in lines {gfx.text(12, 230 + i * 14, l, DIM)}
	key(120, 330, 150, "PUBLISH (ENTER)", ID_OK, !over, INK, GOLD)
	key(290, 330, 100, "NOT NOW", ID_CANCEL)
	gfx.text_c(W / 2, 380, "KEYS: LEFT AND RIGHT PRICE, UP AND DOWN PAGES.", DIM)
}

draw_office :: proc() {
	g := &app.g
	rows := [Desk][2]string {
		.Hours = {"YOUR HOURS A WEEK", fmt.tprintf("%s. OVER 20 AND YOU LIVE OFF THE FIRM.", g.week == 20 ? "FREE" : money(game.living(g)))},
		.Takers = {"ORDER TAKERS", "$1,120 A MONTH EACH, TO SEND 2,000 COPIES."},
		.Coders = {"PROGRAMMERS", "$1,760 A MONTH EACH, FOR 150 MORE HOURS."},
		.Lines = {"FREE TELEPHONE LINES", "$1,000 A MONTH EACH, FOR 6 TO 15% MORE."},
		.Catalog = {"MAIL A CATALOG", g.names < game.MAIL_LEAST ? fmt.tprintf("%d NAMES ON THE LIST. IT TAKES 1,000.", g.names) : fmt.tprintf("%s, TO %d NAMES.%s", money(game.mail_cost(g)), min(g.names, 20000), g.mailed < 3 ? " TOO SOON." : "")},
	}
	value := [Desk]string{.Hours = fmt.tprintf("%d", g.week), .Takers = fmt.tprintf("%d", g.takers), .Coders = fmt.tprintf("%d", g.coders), .Lines = fmt.tprintf("%d", g.lines), .Catalog = g.mailing ? "YES" : "NO"}
	for d in Desk {
		y := 66 + int(d) * 42
		on := app.desk == d
		gfx.rect(8, y, 496, 38, PANEL)
		if on {gfx.frame(8, y, 496, 38, GOLD)}
		gfx.text(16, y + 7, rows[d][0], TEXT)
		gfx.text(16, y + 22, rows[d][1], DIM)
		key(388, y + 6, 26, "-", ID_DESK_LESS + int(d))
		gfx.text_c(441, y + 15, value[d], GOLD)
		key(468, y + 6, 26, "+", ID_DESK_MORE + int(d))
	}
	gfx.rect(8, 280, 496, 136, PANEL)
	gfx.text(16, 288, "TO PAY AT THE END OF THE MONTH", GOLD)
	pay := [?]struct {
		what: string,
		n:    int,
	}{{"PAYROLL", game.payroll(g)}, {"ROOMS, LINES AND POWER", game.rent(g)}, {"YOUR LIVING", game.living(g)}, {"ADS", game.all_ads(g)}, {"CATALOG", g.mailing ? game.mail_cost(g) : 0}}
	for p, i in pay {
		gfx.text(16, 304 + i * 13, p.what, DIM)
		right(296, 304 + i * 13, money(p.n), p.n == 0 ? DIM : TEXT)
	}
	gfx.rect(200, 370, 96, 1, DIM)
	right(296, 375, money(game.to_pay(g)), TEXT)
	gfx.text(16, 396, "NEW STAFF NEED EQUIPMENT: $1,000, A PROGRAMMER $3,000.", DIM)
	gfx.text(320, 288, "THE FIRM", GOLD)
	gfx.text(320, 304, "CASH", DIM)
	right(496, 304, money(g.cash), TEXT)
	gfx.text(320, 317, "STOCK", DIM)
	right(496, 317, money(game.stock_worth(g)), TEXT)
	tax := max((game.worth(g) - g.year0) / 2 - g.new_gear / 10, 0)
	gfx.text(320, 330, "TAX SO FAR", DIM)
	right(496, 330, money(tax), tax > 0 ? GOLD : DIM)
	gfx.text(320, 343, "GOAL", DIM)
	right(496, 343, money(game.TARGET[g.goal]), GREEN)
	gfx.text(320, 360, "IN CASH, AFTER THE", DIM)
	gfx.text(320, 372, "TAX OF ANY DECEMBER", DIM)
}

draw_test :: proc() {
	gfx.rect(96, 90, 320, 180, 0x060a07)
	gfx.frame(96, 90, 320, 180, GOLD)
	p := app.g.list[app.pick]
	gfx.text_c(W / 2, 100, fmt.tprintf("TESTING %s", title(p.first, p.last)), GOLD)
	// a small computer
	gfx.rect(166, 120, 180, 92, 0x9a9484)
	gfx.rect(178, 130, 156, 60, 0x0c1a10)
	gfx.rect(146, 216, 220, 14, 0xb4ae9c)
	for i in 0 ..< 18 {gfx.rect(154 + i * 11, 219, 8, 3, 0x4a463c)}
	k := min(int(app.tick), len(app.ticks) - 1)
	seen, zapped := 0, 0
	for i in 0 ..= k {
		if app.ticks[i] != .Fine {seen += 1}
		if app.ticks[i] == .Zapped {zapped += 1}
	}
	shown := "OK --- -.- "
	line: [18]u8
	for &b, i in line {
		b = shown[(i + k) % len(shown)]
		if j := k - 17 + i; j >= 0 && app.ticks[j] != .Fine {b = '*'}
	}
	gfx.text(184, 138, string(line[:]), GREEN)
	if app.ticks[k] != .Fine {
		f := app.tick - f32(int(app.tick))
		x := 190 + int(f * 90) + k * 3
		y := 160 + (int(f * 8) % 2) * 5
		if app.ticks[k] == .Zapped && f > 0.4 {
			gfx.text(226, 160, "ZAP!", RED, 2)
		} else {
			gfx.rect(x + 2, y, 8, 8, RED)
			for i in 0 ..< 3 {gfx.rect(x, y + i * 3, 12, 1, RED)}
			gfx.rect(x + 3, y - 3, 1, 3, RED)
			gfx.rect(x + 8, y - 3, 1, 3, RED)
		}
	}
	gfx.text(150, 238, fmt.tprintf("%d MIN", (k + 1) * game.TICK), DIM)
	gfx.text(226, 238, fmt.tprintf("SEEN %d", seen), seen > 0 ? GOLD : DIM)
	gfx.text(306, 238, fmt.tprintf("ZAPPED %d", zapped), zapped > 0 ? GREEN : DIM)
	gfx.text_c(W / 2, 254, "ANY KEY SKIPS THIS", FAINT)
}

draw_report :: proc() {
	g := &app.g
	st := g.last
	gfx.text(8, 6, fmt.tprintf("REPORT FOR %s", date(g.month - 1)), GOLD, 2)
	rows := [?]struct {
		what: string,
		n:    int,
	}{{"SALES", st.sales}, {"REFUNDS", -st.refunds}, {"ROYALTIES", -st.royalties}, {"POSTAGE", -st.postage}, {"PAYROLL", -st.payroll}, {"ROOMS, LINES, POWER", -st.rent}, {"YOUR LIVING", -st.living}, {"ADS", -st.ads}, {"CATALOG", -st.mailing}, {"INTEREST", -st.interest}, {"TAX", -st.tax}}
	gfx.rect(8, 30, 244, 188, PANEL)
	sum := 0
	for r, i in rows {
		gfx.text(16, 38 + i * 13, r.what, DIM)
		right(244, 38 + i * 13, money(r.n), r.n == 0 ? FAINT : r.n > 0 ? GREEN : TEXT)
		sum += r.n
	}
	gfx.rect(150, 183, 94, 1, DIM)
	gfx.text(16, 188, sum >= 0 ? "UP" : "DOWN", TEXT)
	right(244, 188, money(sum), sum >= 0 ? GREEN : RED)
	gfx.text(16, 202, "CASH", TEXT)
	right(244, 202, money(g.cash), g.cash < 0 ? RED : GOLD)
	gfx.rect(260, 30, 244, 188, PANEL)
	gfx.text(268, 38, "SENT OUT", DIM)
	right(496, 38, "COPIES   BACK", DIM)
	for p, i in g.list {
		gfx.text(268, 54 + i * 14, title(p.first, p.last), TEXT)
		right(446, 54 + i * 14, fmt.tprintf("%d", p.shipped), p.shipped > 0 ? GREEN : DIM)
		right(496, 54 + i * 14, fmt.tprintf("%d", p.returned), p.returned > 0 ? GOLD : FAINT)
	}
	if len(g.list) == 0 {gfx.text(268, 54, "NOTHING ON SALE", DIM)}
	for n, i in g.notes {
		if i == 9 {break}
		who := n.first >= 0 ? title(n.first, n.last) : ""
		s, col := "", u32(TEXT)
		switch n.what {
		case .Short:
			s, col = fmt.tprintf("%s: TOO FEW COPIES, %d ORDER%s CANCELED.", who, n.n, n.n == 1 ? "" : "S"), RED
		case .Staff:
			s, col = fmt.tprintf("TOO FEW HANDS: %d ORDERS CANCELED.", n.n), RED
		case .Letters:
			s, col = fmt.tprintf("ANGRY LETTERS ABOUT BUGS IN %s.", who), GOLD
		case .Rival:
			s, col = fmt.tprintf("A RIVAL TO %s IS OUT, FOR %s.", who, money(n.n)), RED
		case .Shark:
			s, col = fmt.tprintf("YOU OWE THE LOAN SHARK. HE TAKES 25%% A MONTH: %s.", money(n.n)), RED
		case .Bank:
			s, col = fmt.tprintf("THE BANK LENDS YOU THE REST, AT 2%% A MONTH: %s.", money(n.n)), GOLD
		case .Tax:
			s = n.n > 0 ? fmt.tprintf("THE YEAR'S TAX IS PAID: %s.", money(n.n)) : "NO TAX TO PAY THIS YEAR."
		case .Slow:
			s = "SUMMER. PEOPLE ARE OUT OF DOORS UNTIL SEPTEMBER."
		case .Rush:
			s, col = "A LOT OF PEOPLE GOT COMPUTERS FOR CHRISTMAS.", GREEN
		}
		gfx.text(8, 230 + i * 14, len(s) > 62 ? s[:62] : s, col)
	}
	y := 366
	switch g.end {
	case .Going:
		gfx.button(W / 2 - 134, 404, fmt.tprintf("ON TO %s (ENTER)", MONTHS[g.month % 12]), ID_PLAY, INK, GOLD, 2)
	case .Won:
		gfx.text_c(W / 2, y, g.goal == .Millionaire ? "A MILLIONAIRE!" : "COMFORTABLE!", GREEN, 2)
		gfx.text_c(W / 2, y + 22, fmt.tprintf("IN %d YEAR%s. %s", g.month / 12, g.month > 12 ? "S" : "", app.record ? "YOUR FASTEST YET!" : fmt.tprintf("YOUR FASTEST: %d YEARS.", app.best[g.goal] / 12)), app.record ? GREEN : TEXT)
	case .Closed:
		gfx.text_c(W / 2, y, "THE SHARK HAS THE KEYS", RED, 2)
		gfx.text_c(W / 2, y + 22, fmt.tprintf("YOU LASTED %d MONTHS. THE COMPUTER WAS THE FIRST TO GO.", g.month), TEXT)
	case .Taxed_Out:
		gfx.text_c(W / 2, y, "BANKRUPT", RED, 2)
		gfx.text_c(W / 2, y + 22, fmt.tprintf("JANUARY'S BILLS WERE TOO MUCH, AFTER %d MONTHS.", g.month), TEXT)
	}
	if g.end != .Going {gfx.button(W / 2 - 134, 404, "ANOTHER ONE (ENTER)", ID_PLAY, INK, GOLD, 2)}
	gfx.button(W - 56, 458, "MENU", ID_MENU, TEXT, BTN)
}

draw_title :: proc() {
	gfx.text_c(W / 2, 18, "MICRO MILLIONAIRE", GOLD, 3)
	lines := [?]string {
		"JANUARY 1980. HOME COMPUTERS ARE NEW, AND ANYBODY WITH A",
		"KITCHEN TABLE CAN BE A SOFTWARE HOUSE.",
		"",
		"PEOPLE SEND YOU PROGRAMS. MOST ARE POOR, AND HALF HAVE BUGS.",
		"PICK THE GOOD ONES, TEST THEM, SET A PRICE, HAVE TAPES MADE,",
		"AND BUY ADS IN THE MAGAZINES. ORDERS COME TWO MONTHS LATER.",
		"",
		"KEEP SOME CASH BACK. THE ONLY MAN WHO LENDS TO A SMALL FIRM",
		"TAKES 25% A MONTH. AT THE END OF EACH YEAR HALF YOUR PROFIT",
		"GOES IN TAX, AND THEN YOUR CASH IS COUNTED.",
	}
	for l, i in lines {gfx.text(10, 56 + i * 15, l, TEXT)}
	for s in game.Goal {
		on := app.goal == s
		y := 220 + int(s) * 24
		gfx.button(8, y, fmt.tprintf("%d %s", int(s) + 1, GOALS[s]), ID_GOAL + int(s), on ? INK : TEXT, on ? GOLD : BTN)
		if app.best[s] > 0 {gfx.text(260, y + 4, fmt.tprintf("YOUR FASTEST: %d YEARS", app.best[s] / 12), GREEN)}
	}
	gfx.button(W / 2 - 160, 284, "OPEN A HOUSE (ENTER)", ID_PLAY, INK, GOLD, 2)
	if app.kept {
		gfx.button(W / 2 - 160, 324, "C: GO ON WITH YOURS", ID_KEPT, TEXT, BTN, 2)
		gfx.text_c(W / 2, 352, fmt.tprintf("%s, %s", date(app.g.month), money(app.g.cash)), DIM)
	}
	gfx.text_c(W / 2, 418, "AFTER \"MICRO MILLIONAIRE\" BY GEORGE BLANK", DIM)
	gfx.text_c(W / 2, 432, "(SOFTSIDE, JUNE 1980).", DIM)
	gfx.text_c(W / 2, 446, "THE MAGAZINES AND PROGRAMS IN IT ARE INVENTED.", DIM)
}
