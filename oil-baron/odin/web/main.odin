#+build js
package main

// Oil Baron's page. The listing's ten phases in five screens: oil, sales and smog, investments,
// stocks, and the report, with the board's targets always in view. Orders are set up with arrows,
// digits or taps and placed together on ENTER. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import "core:strings"
import game "../game"
import "proto:gfx"

W :: 640
H :: 480

BG :: 0x060a08
PANEL :: 0x0e1612
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
BLUE :: 0x7ab8e8
PINK :: 0xe89ac8
BTN :: 0x182420
INK :: 0x060a08

CO_COL := [4]u32{GOLD, BLUE, GREEN, PINK}
CO_NAME := [4]string{"LONE STAR OIL", "PRAIRIE PETROL", "BIG PIPE CO.", "GUSHER INC."}

Seat :: enum {
	Human,
	Cautious,
	Wildcatter,
	Tycoon,
	Empty,
}
SEAT_NAMES := [Seat]string{.Human = "A PLAYER", .Cautious = "CAUTIOUS", .Wildcatter = "WILDCATTER", .Tycoon = "TYCOON", .Empty = "NOBODY"}

Screen :: enum {
	Title,
	Handoff, // several players at one screen
	News, // a new half year
	Oil,
	Smog,
	Invest,
	Stocks,
	Report,
	Rivals,
	Over,
}

Row :: struct {
	label:          string,
	value, lo, hi:  int,
	step:           int,
	cost:           f64, // each: plus is money out
}

App :: struct {
	screen:  Screen,
	seats:   [4]Seat,
	g:       game.Game,
	i:       int, // whose turn
	rows:    [6]Row,
	n:       int,
	sel:     int,
	typing:  bool,
	release_set: bool, // the player has chosen how much to release
	note:    string,
	note_col: u32,
	report:  game.Report,
	last:    [4]game.Report,
	winner:  int,
	how:     enum {Baron, Last, Richest, Nobody},
	best:    int, // fewest half years to a baronage
	record:  bool,
	t:       f32,
}

app: App

ID_SEAT :: 1
ID_NEXT :: 10
ID_MENU :: 11
ID_RESEARCH :: 12
ID_ROW :: 20
ID_LO :: 30
ID_LESS :: 40
ID_MORE :: 50
ID_MAX :: 60

main :: proc() {
	app.seats = {.Human, .Cautious, .Wildcatter, .Empty}
	buf: [16]u8
	if v, ok := gfx.store_get("best", buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {app.best = n}
	}
	if v, ok := gfx.store_get("seats", buf[:]); ok && len(v) == 4 {
		for i in 0 ..< 4 {app.seats[i] = Seat(clamp(int(v[i]) - '0', 0, len(Seat) - 1))}
		app.seats[0] = .Human
	}
}

// ---- words ----

commas :: proc(n: int) -> string {
	s := fmt.tprintf("%d", abs(n))
	b := strings.builder_make(context.temp_allocator)
	if n < 0 {strings.write_byte(&b, '-')}
	for i in 0 ..< len(s) {
		if i > 0 && (len(s) - i) % 3 == 0 {strings.write_byte(&b, ',')}
		strings.write_byte(&b, s[i])
	}
	return strings.to_string(b)
}

money :: proc(v: f64) -> string {
	n := int(v < 0 ? v - 0.5 : v + 0.5)
	return n < 0 ? fmt.tprintf("-$%s", commas(-n)) : fmt.tprintf("$%s", commas(n))
}

years :: proc(half: int) -> string {return half % 2 == 0 ? fmt.tprintf("%d", half / 2) : fmt.tprintf("%d.5", half / 2)}

humans :: proc() -> int {
	n := 0
	for c in app.g.co[:app.g.n] {if c.kind == .Human && !c.out {n += 1}}
	return n
}

say :: proc(s: string, col: u32) {
	app.note = strings.clone(s)
	app.note_col = col
}

// ---- the flow ----

start :: proc() {
	kinds: [4]game.Kind
	n := 0
	v: [4]u8
	for s, i in app.seats {
		v[i] = u8('0' + int(s))
		switch s {
		case .Human:
			kinds[n] = .Human
		case .Cautious:
			kinds[n] = .Cautious
		case .Wildcatter:
			kinds[n] = .Wildcatter
		case .Tycoon:
			kinds[n] = .Tycoon
		case .Empty:
			continue
		}
		n += 1
	}
	gfx.store_set("seats", string(v[:]))
	game.start(&app.g, kinds[:n], u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.last = {}
	gfx.tone(440, 90, .Square, 0.04)
	next_half()
}

next_half :: proc() {
	if app.g.half >= app.g.term {
		app.winner = app.g.n == 1 ? -1 : game.richest(&app.g)
		app.how = app.g.n == 1 ? .Nobody : .Richest
		over()
		return
	}
	game.new_half(&app.g)
	app.last = {}
	app.i = -1
	app.screen = .News
}

// On to the next company with a turn to take; the computers play as they come up.
next_company :: proc() {
	for {
		app.i += 1
		if app.i >= app.g.n {
			if app.g.n > 1 {app.screen = .Rivals} else {next_half()}
			return
		}
		c := &app.g.co[app.i]
		if c.out {continue}
		if c.kind == .Human {
			if humans() > 1 {app.screen = .Handoff} else {begin()}
			return
		}
		game.begin_turn(&app.g, app.i)
		game.computer_turn(&app.g, app.i)
		app.last[app.i] = game.end_turn(&app.g, app.i)
		if judge(app.last[app.i]) {return}
	}
}

// Is it decided? Line 9936, line 9970, or nobody left.
judge :: proc(r: game.Report) -> bool {
	switch {
	case r.baron:
		app.winner = app.i
		app.how = .Baron
	case game.left(&app.g) == 0:
		app.winner = -1
		app.how = .Nobody
	case app.g.n > 1 && game.left(&app.g) == 1:
		app.winner = game.richest(&app.g)
		app.how = .Last
	case humans() == 0:
		app.winner = game.richest(&app.g) // nobody is left to watch the rest
		app.how = .Richest
	case:
		return false
	}
	over()
	return true
}

over :: proc() {
	app.screen = .Over
	mine := app.winner >= 0 && app.g.co[app.winner].kind == .Human
	app.record = app.how == .Baron && mine && (app.best == 0 || app.g.half < app.best)
	if app.record {
		app.best = app.g.half
		gfx.store_set("best", fmt.tprintf("%d", app.best))
	}
	if mine {
		gfx.tone(523, 120, .Square, 0.04); gfx.tone(659, 120, .Square, 0.04, 130); gfx.tone(784, 260, .Square, 0.04, 260)
	} else {
		gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
	}
}

begin :: proc() {
	game.begin_turn(&app.g, app.i)
	set_rows(.Oil)
}

set_rows :: proc(s: Screen) {
	g := &app.g
	c := &g.co[app.i]
	o := &g.offer
	app.screen = s
	app.sel = 0
	app.typing = false
	app.note = ""
	#partial switch s {
	case .Oil:
		d, f, r := game.suggest_oil(g, app.i)
		app.rows[0] = {"BUY DOMESTIC OIL", d, 0, o.domestic, 1000, o.domestic_price}
		app.rows[1] = {"BUY FOREIGN OIL", f, 0, o.imported, 1000, o.foreign_price}
		app.rows[2] = {"RELEASE TO REFINERIES", r, 0, r, 1000, 0}
		app.n = 3
		app.release_set = false
		fit_release()
	case .Smog:
		app.rows[0] = {"SELL OIL WHOLESALE", c.oil, 0, c.oil, 1000, -g.whole * 50}
		app.rows[1] = {"BUY SMOG CONTROL UNITS", 0, 0, game.smog_need(c), 1, o.smog_price}
		app.n = 2
	case .Invest:
		names := [game.Buy]string {
			.Class_A        = "CLASS A STATIONS",
			.Class_B        = "CLASS B STATIONS",
			.Refinery       = "REFINERY UNITS",
			.Well           = "OIL WELLS",
			.Foreign_Lobby  = "FOREIGN LOBBY",
			.Domestic_Lobby = "DOMESTIC LOBBY",
		}
		for b in game.Buy {app.rows[int(b)] = {names[b], 0, 0, 999, 1, game.COST[b]}}
		app.n = 6
	case .Stocks:
		for k in game.Stock {app.rows[int(k)] = {game.STOCK_NAMES[k], 0, -c.shares[k], 9_999_900, 100, g.price[k]}}
		app.n = 6
	}
}

// What can be released depends on what is bought; it stays at the most until the player says otherwise.
fit_release :: proc() {
	if app.screen != .Oil {return}
	most := game.most_release(&app.g, app.i, app.g.co[app.i].oil + app.rows[0].value + app.rows[1].value)
	app.rows[2].hi = most
	if !app.release_set || app.rows[2].value > most {app.rows[2].value = most}
}

planned :: proc() -> f64 {
	v: f64
	for r in app.rows[:app.n] {v += f64(r.value) * r.cost}
	return v
}

set_value :: proc(k, v: int) {
	r := &app.rows[k]
	r.value = clamp(v, r.lo, r.hi)
	if app.screen == .Oil {
		if k == 2 {app.release_set = r.value < r.hi}
		fit_release()
	}
}

// The most: all there is, or all the cash will buy.
set_most :: proc(k: int) {
	r := &app.rows[k]
	if r.cost <= 0 {set_value(k, r.hi); return}
	spare := app.g.co[app.i].cash - (planned() - f64(r.value) * r.cost)
	set_value(k, spare <= 0 ? min(r.value, 0) : int(spare / r.cost) / r.step * r.step)
	if app.screen == .Oil && spare >= f64(r.hi) * r.cost {set_value(k, r.hi)}
}

research :: proc() {
	if app.screen != .Smog {return}
	c := &app.g.co[app.i]
	if c.yield > game.MAX_YIELD {say("THE LABORATORY CAN DO NO MORE.", DIM); return}
	cost := game.research_cost(c)
	if game.do_research(&app.g, app.i) {
		say(fmt.tprintf("A MAJOR BREAKTHROUGH!! CRUDE TO REFINED IS NOW %.0f%%", c.yield * 100), GREEN)
		gfx.tone(784, 90, .Square, 0.04); gfx.tone(1046, 160, .Square, 0.04, 90)
	} else {
		say(fmt.tprintf("%s SPENT. %s", money(cost), c.research < 32000 ? "MORE IS NEEDED BEFORE RESULTS." : "NOTHING THIS TIME."), DIM)
		gfx.tone(220, 60, .Square, 0.03)
	}
}

commit :: proc() {
	g := &app.g
	i := app.i
	#partial switch app.screen {
	case .Title:
		start()
		return
	case .News:
		next_company()
		return
	case .Handoff:
		begin()
	case .Oil:
		game.trade_oil(g, i, app.rows[0].value, app.rows[1].value, app.rows[2].value)
		set_rows(.Smog)
		app.rows[0].value = g.co[i].oil // anything left over is worth more sold, unless you say so
	case .Smog:
		game.sell_wholesale(g, i, app.rows[0].value)
		game.buy_smog(g, i, app.rows[1].value)
		set_rows(.Invest)
	case .Invest:
		for b in game.Buy {game.invest(g, i, b, app.rows[int(b)].value)}
		set_rows(.Stocks)
	case .Stocks:
		for k in game.Stock {game.trade_stock(g, i, k, app.rows[int(k)].value)}
		app.report = game.end_turn(g, i)
		app.last[i] = app.report
		app.screen = .Report
		if app.report.bankrupt || app.report.epa || app.report.crisis {
			gfx.tone(330, 160, .Square, 0.04); gfx.tone(247, 320, .Square, 0.04, 170)
		}
	case .Report:
		if !judge(app.report) {next_company()}
	case .Rivals:
		next_half()
	case .Over:
		app.screen = .Title
	}
	gfx.tone(520, 40, .Square, 0.03)
}

editing :: proc() -> bool {
	return app.screen == .Oil || app.screen == .Smog || app.screen == .Invest || app.screen == .Stocks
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
	if down == 0 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {app.screen = .Title; return}
	if app.screen == .Title && c >= '2' && c <= '4' && down == 1 {cycle(c - '1'); return}
	if c == gfx.KEY_ENTER {
		if down == 1 {commit()}
		return
	}
	if !editing() {return}
	r := &app.rows[app.sel]
	switch c {
	case gfx.KEY_UP:
		app.sel = (app.sel + app.n - 1) % app.n
		app.typing = false
	case gfx.KEY_DOWN, gfx.KEY_TAB:
		app.sel = (app.sel + 1) % app.n
		app.typing = false
	case gfx.KEY_LEFT:
		app.typing = false
		set_value(app.sel, r.value - r.step)
	case gfx.KEY_RIGHT:
		app.typing = false
		set_value(app.sel, r.value + r.step)
	case '0' ..= '9':
		v := app.typing ? r.value : 0
		app.typing = true
		set_value(app.sel, min(v, 99_999_999) * 10 + (v < 0 ? -(c - '0') : c - '0'))
	case '-':
		set_value(app.sel, -r.value)
	case gfx.KEY_BACKSPACE:
		app.typing = true
		set_value(app.sel, r.value / 10)
	case 'M':
		app.typing = false
		set_most(app.sel)
	case 'N':
		app.typing = false
		set_value(app.sel, r.lo)
	case 'R':
		research()
	}
}

cycle :: proc(k: int) {app.seats[k] = Seat((int(app.seats[k]) + 1) % len(Seat))}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if id < 0 {return}
	switch {
	case id > ID_SEAT && id < ID_SEAT + 4:
		cycle(id - ID_SEAT)
	case id == ID_NEXT:
		commit()
	case id == ID_MENU:
		app.screen = .Title
	case id == ID_RESEARCH:
		research()
	case id >= ID_ROW && editing():
		k := id % 10
		if k >= app.n {return}
		app.sel = k
		app.typing = false
		r := &app.rows[k]
		switch id - k {
		case ID_LO:
			set_value(k, r.lo)
		case ID_LESS:
			set_value(k, r.value - r.step)
		case ID_MORE:
			set_value(k, r.value + r.step)
		case ID_MAX:
			set_most(k)
		}
	}
}

// ---- drawing ----

MARKET := [game.Market]string{.Bear = "BEAR", .Stable = "STABLE", .Bull = "BULL"}
MOOD := [game.Mood]string{.Liberal = "LIBERAL", .Conservative = "CONSERVATIVE", .Middle_Road = "MIDDLE ROAD"}

next_button :: proc(label: string) {
	gfx.button(16, H - 36, label, ID_NEXT, INK, GOLD, 2)
	gfx.button(W - 64, H - 30, "MENU", ID_MENU, TEXT, BTN)
}

rule :: proc(y: int) {gfx.rect(16, y, W - 32, 1, 0x2c3a32)}

header :: proc(title: string) {
	g := &app.g
	c := &g.co[app.i]
	gfx.rect(0, 0, W, 44, PANEL)
	gfx.text(16, 8, CO_NAME[app.i], CO_COL[app.i], 2)
	gfx.text(16, 30, title, TEXT)
	when_ := fmt.tprintf("YEAR %s OF %s", years(g.half), years(g.term))
	gfx.text(W - 16 - len(when_) * 8, 30, when_, g.term - g.half < 3 ? RED : DIM)
	now := c.cash - (editing() ? planned() : 0)
	cash := money(now)
	gfx.text(W - 16 - len(cash) * 16, 8, cash, now < 0 ? RED : GREEN, 2)
}

draw_rows :: proc(y0: int, detail: proc(k: int) -> string) {
	for k in 0 ..< app.n {
		r := &app.rows[k]
		y := y0 + k * 30
		on := k == app.sel
		if on {gfx.rect(8, y - 5, W - 16, 28, 0x14201a)}
		gfx.zone(8, y - 5, W - 16, 28, ID_ROW + k)
		gfx.text(16, y - 1, r.label, on ? GOLD : TEXT)
		gfx.text(16, y + 11, detail(k), DIM)
		x := 382
		gfx.button(x, y + 1, r.lo < 0 ? "SELL ALL" : "NONE", ID_LO + k, TEXT, BTN)
		gfx.button(x + 78, y + 1, "-", ID_LESS + k, TEXT, BTN)
		v := commas(r.value)
		gfx.text_c(x + 138, y + 4, v, r.value == 0 ? DIM : on ? GOLD : TEXT)
		if on && app.typing && int(app.t * 3) % 2 == 0 {gfx.rect(x + 139 + len(v) * 4, y + 3, 6, 9, GOLD)}
		gfx.button(x + 178, y + 1, "+", ID_MORE + k, TEXT, BTN)
		gfx.button(x + 200, y + 1, "MOST", ID_MAX + k, TEXT, BTN)
	}
}

// Line 9936's list, with how far along it is. With orders waiting, they are counted in.
draw_targets :: proc(y0: int) {
	c := app.g.co[app.i]
	if app.screen == .Invest {
		for b in game.Buy {c.own[b] += app.rows[int(b)].value}
	}
	if app.screen == .Smog {c.smog += app.rows[1].value}
	if editing() {c.cash -= planned()}
	names := [game.Target]string {
		.Cash           = "CASH",
		.Refineries     = "REFINERY UNITS",
		.Class_A        = "CLASS A",
		.Class_B        = "CLASS B",
		.Wells          = "OIL WELLS",
		.Foreign_Lobby  = "FOREIGN LOBBY",
		.Domestic_Lobby = "DOMESTIC LOBBY",
		.Yield          = "CRUDE TO REFINED",
		.Smog           = "SMOG UNITS",
	}
	rule(y0 - 8)
	gfx.text(16, y0, "THE BOARD WANTS ALL OF THESE AT ONCE, OVER:", DIM)
	for t in game.Target {
		k := int(t)
		x := 16 + (k % 2) * 308
		y := y0 + 16 + (k / 2) * 18
		have, least, sure := game.target(&c, t)
		met := have > sure + 1e-9
		maybe := !met && have > least + 1e-9 && sure > least
		col: u32 = met ? GREEN : maybe ? GOLD : TEXT
		gfx.text(x, y, names[t], col)
		q := f32(clamp(have / sure, 0, 1))
		gfx.rect(x + 136, y, 70, 8, BTN)
		gfx.rect(x + 136, y, int(70 * q), 8, col)
		s: string
		#partial switch t {
		case .Cash:
			s = "$10M"
		case .Foreign_Lobby, .Domestic_Lobby:
			s = money(least)
		case .Yield:
			s = fmt.tprintf("%.0f OF 90%%", have)
		case .Smog:
			s = fmt.tprintf("%.0f OF %.0f", have, least)
		case:
			s = fmt.tprintf("%.0f OF %.0f-%.0f", have, least, sure)
		}
		gfx.text(x + 212, y, s, DIM)
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	g := &app.g
	switch app.screen {
	case .Title:
		draw_title()
	case .Handoff:
		gfx.text_c(W / 2, 170, CO_NAME[app.i], CO_COL[app.i], 3)
		gfx.text_c(W / 2, 214, fmt.tprintf("PLAYER %d, IT IS YOUR TURN.", app.i + 1), TEXT)
		next_button("READY (ENTER)")
	case .News:
		draw_news()
	case .Oil:
		header("OIL PURCHASES & DISBURSEMENT")
		c := &g.co[app.i]
		o := &g.offer
		y := 58
		gfx.text(16, y, fmt.tprintf("YOUR STATIONS NEED %s BARRELS OF CRUDE. IN RESERVE: %s.", commas(o.need), commas(c.oil)), TEXT)
		gfx.text(16, y + 14, fmt.tprintf("REFINERIES CAN TAKE %s. A BARREL REFINED SELLS FOR $%.2f AT THE PUMP,", commas(c.own[.Refinery] * 10000), g.retail * 50 * c.yield), DIM)
		gfx.text(16, y + 28, fmt.tprintf("OR FOR $%.2f WHOLESALE AS IT IS.", g.whole * 50), DIM)
		draw_rows(114, proc(k: int) -> string {
			switch k {
			case 0:
				return fmt.tprintf("$%.2f A BARREL, %s ON SALE", app.g.offer.domestic_price, commas(app.g.offer.domestic))
			case 1:
				return fmt.tprintf("$%.2f A BARREL, %s ON SALE", app.g.offer.foreign_price, commas(app.g.offer.imported))
			}
			return fmt.tprintf("UP TO %s: %s AT THE PUMPS", commas(app.rows[2].hi), money(f64(app.rows[2].value) * 50 * app.g.retail * app.g.co[app.i].yield))
		})
		if g.co[app.i].cash - planned() < 0 {gfx.text(16, 222, "OVERDRAWN BEFORE THE PUMPS PAY: A TENTH MORE IS OWED.", RED)}
		draw_targets(328)
		next_button("SELL IT (ENTER)")
	case .Smog:
		header("GAS SALES, POLLUTION CONTROL AND RESEARCH")
		c := &g.co[app.i]
		gfx.text(16, 58, fmt.tprintf("THE STATIONS TOOK IN %s FOR %s BARRELS.", money(c.sales), commas(c.released)), GREEN)
		gfx.text(16, 72, fmt.tprintf("POLITICAL ATMOSPHERE: %s.", MOOD[g.mood]), DIM)
		draw_rows(104, proc(k: int) -> string {
			cc := &app.g.co[app.i]
			if k == 0 {return fmt.tprintf("$%.2f A BARREL, %s IN RESERVE", app.g.whole * 50, commas(cc.oil))}
			return fmt.tprintf("%s EACH. HAVE %d, NEED %d MORE", money(app.g.offer.smog_price), cc.smog, game.smog_need(cc))
		})
		y := 172
		rule(y)
		gfx.text(16, y + 12, "RESEARCH", TEXT)
		gfx.text(16, y + 26, fmt.tprintf("CRUDE TO REFINED: %.0f%%. SPENT SO FAR: %s.", c.yield * 100, money(c.research)), DIM)
		gfx.text(16, y + 40, "ONCE $32,000 TO $65,000 IS SPENT, ONE TRY IN THREE IS A BREAKTHROUGH.", DIM)
		if c.yield <= game.MAX_YIELD {gfx.button(382, y + 8, fmt.tprintf("R: SPEND %s", money(game.research_cost(c))), ID_RESEARCH, INK, BLUE)}
		if len(app.note) > 0 {gfx.text(16, y + 60, app.note, app.note_col)}
		draw_targets(328)
		next_button("INVEST (ENTER)")
	case .Invest:
		header("INVESTMENTS")
		draw_rows(64, proc(k: int) -> string {
			cc := &app.g.co[app.i]
			b := game.Buy(k)
			switch b {
			case .Class_A:
				return fmt.tprintf("$65,000. HAVE %d. 1,450 GALLONS A DAY", cc.own[b])
			case .Class_B:
				return fmt.tprintf("$40,000. HAVE %d. 925 GALLONS A DAY", cc.own[b])
			case .Refinery:
				return fmt.tprintf("$100,000. HAVE %d. 10,000 BARRELS EACH", cc.own[b])
			case .Well:
				return fmt.tprintf("$150,000. HAVE %d. 10,000 BARRELS EACH", cc.own[b])
			case .Foreign_Lobby:
				return fmt.tprintf("$10,000 A TIME: %d%% OFF FOREIGN OIL", min(15, cc.own[b] + app.rows[k].value))
			case .Domestic_Lobby:
				return fmt.tprintf("$5,000 A TIME: %d%% OFF, FEWER CHECKS", min(15, cc.own[b] + app.rows[k].value))
			}
			return ""
		})
		cc := &g.co[app.i]
		sold := f64(cc.own[.Class_A] + app.rows[0].value) * 1450 + f64(cc.own[.Class_B] + app.rows[1].value) * 925
		need := int(sold * 3.6 / cc.yield)
		cap := (cc.own[.Refinery] + app.rows[2].value) * 10000
		oil := int(f64(need) * 0.45) + (cc.own[.Well] + app.rows[3].value) * 10000
		gfx.text(16, 252, "NEXT HALF YEAR, ABOUT:", DIM)
		gfx.text(16, 268, fmt.tprintf("STATIONS SELL %s", commas(need)), TEXT)
		gfx.text(224, 268, fmt.tprintf("REFINERIES TAKE %s", commas(cap)), cap < need ? RED : TEXT)
		gfx.text(440, 268, fmt.tprintf("HOME OIL %s", commas(oil)), oil < need * 9 / 10 ? RED : TEXT)
		gfx.text(16, 286, g.offer.smog_price > 0 && game.smog_need(cc) + app.rows[2].value > 0 ? fmt.tprintf("%d REFINERY UNITS WILL BE WITHOUT SMOG CONTROL WHEN THE E.P.A. CALLS.", game.smog_need(cc) + app.rows[2].value) : "", RED)
		draw_targets(328)
		next_button("STOCKS (ENTER)")
	case .Stocks:
		header(fmt.tprintf("STOCKS.  STOCK MARKET STATUS = %s", MARKET[g.market]))
		draw_rows(64, proc(k: int) -> string {
			s := game.Stock(k)
			kinds := [3]string{"BLUE CHIP", "GROWTH", "SPECULATIVE"}
			return fmt.tprintf("%s $%.2f. HAVE %s", kinds[k / 2], app.g.price[s], commas(app.g.co[app.i].shares[s]))
		})
		gfx.text(16, 252, "EACH HALF YEAR IS A BEAR, STABLE OR BULL MARKET, ONE AS LIKELY AS ANOTHER.", DIM)
		gfx.text(16, 268, "BLUE CHIPS MOVE A LITTLE, GROWTH MORE, SPECULATIVE STOCKS WILDLY.", DIM)
		gfx.text(16, 284, "END IN DEBT AND HALF AS MUCH AGAIN IS OWED. OVER $149,000 SELLS YOU UP.", g.co[app.i].cash - planned() < 0 ? RED : DIM)
		draw_targets(328)
		next_button("END TURN (ENTER)")
	case .Report:
		draw_report()
	case .Rivals:
		draw_rivals()
	case .Over:
		draw_over()
	}
}

draw_news :: proc() {
	g := &app.g
	gfx.text_c(W / 2, 40, fmt.tprintf("YEAR %s", years(g.half)), GOLD, 3)
	left := g.term - g.half
	gfx.text_c(W / 2, 76, left == 0 ? "THE LAST HALF YEAR OF YOUR TERM" : fmt.tprintf("THE BOARD GIVES YOU UNTIL YEAR %s", years(g.term)), left < 3 ? RED : DIM)
	gfx.text(80, 118, "STOCK MARKET", DIM)
	gfx.text(240, 114, MARKET[g.market], g.market == .Bull ? GREEN : g.market == .Bear ? RED : TEXT, 2)
	gfx.text(80, 146, "POLITICS", DIM)
	gfx.text(240, 142, MOOD[g.mood], TEXT, 2)
	gfx.text(80, 174, "GASOLINE", DIM)
	gfx.text(240, 174, fmt.tprintf("%.1f CENTS RETAIL, %.1f WHOLESALE", g.retail * 100, g.whole * 100), TEXT)
	rule(200)
	for s in game.Stock {
		y := 214 + int(s) * 20
		gfx.text(80, y, game.STOCK_NAMES[s], TEXT)
		p := fmt.tprintf("$%.2f", g.price[s])
		gfx.text(240 - len(p) * 8 + 40, y, p, GOLD)
		if s in g.split {gfx.text(300, y, "STOCK SPLIT !!! 2 FOR 1", GREEN)}
	}
	next_button("BEGIN (ENTER)")
}

draw_report :: proc() {
	g := &app.g
	c := &g.co[app.i]
	r := &app.report
	header("REFINERY EMISSIONS AND CONTROL")
	y := 64
	line :: proc(y: ^int, s: string, col: u32) {gfx.text(16, y^, s, col); y^ += 18}
	if r.lost_smog > 0 {line(&y, fmt.tprintf("EQUIPMENT FAILURE!!!! YOUR FOREMAN REPORTS THE LOSS OF %d SMOG UNITS.", r.lost_smog), RED)}
	if r.epa {
		line(&y, fmt.tprintf("E.P.A. INVESTIGATION FINES YOU %s FOR INSUFFICIENT POLLUTION CONTROL.", money(r.fine)), RED)
		line(&y, fmt.tprintf("YOU ARE FORCED TO BUY %d UNITS AT %s EACH.", r.epa_units, money(g.offer.smog_price)), RED)
	}
	if r.interest > 0 {line(&y, fmt.tprintf("YOU ENDED IN DEBT. INTEREST: %s.", money(r.interest)), RED)}
	if r.crisis {
		line(&y, "FINANCIAL CRISIS!!! IRRESPONSIBLE MANAGEMENT! ASSETS ARE LIQUIDATED:", RED)
		line(&y, fmt.tprintf("%s OF STOCK, %d CLASS A AND %d CLASS B STATIONS.", money(r.sold_stock), r.sold_a, r.sold_b), RED)
	}
	if r.bankrupt {
		line(&y, "ASSETS CANNOT SATISFY CREDITORS.", RED)
		line(&y, fmt.tprintf("%s GOES BANKRUPT..... YOU'RE OUT OF THE GAME.", CO_NAME[app.i]), RED)
	}
	if y == 64 {line(&y, "A QUIET HALF YEAR. NO FAILURES, NO FINES.", GREEN)}
	// lines 9500 to 9570: a bar for each refinery unit, arrows over those without control
	n := min(c.own[.Refinery], 64)
	need := game.smog_need(c)
	base := 288
	gfx.rect(16, base, W - 32, 8, DIM)
	for k in 0 ..< n {
		x := 20 + k * 9
		gfx.rect(x, base - 44, 5, 44, TEXT)
		if k < need {
			for a in 0 ..< 3 {gfx.text(x - 1, base - 58 - a * 9 - int(app.t * 6 + f32(k)) % 4, "^", RED)}
		}
	}
	gfx.text(16, base + 14, fmt.tprintf("%d REFINERY UNITS, %d WITHOUT SMOG CONTROL.", c.own[.Refinery], need), need > 0 ? GOLD : DIM)
	draw_targets(328)
	next_button("GO ON (ENTER)")
}

standings :: proc(y0: int) {
	g := &app.g
	top := 1.0
	for i in 0 ..< g.n {top = max(top, game.worth(g, i))}
	for i in 0 ..< g.n {
		y := y0 + i * 52
		c := &g.co[i]
		gfx.text(16, y, CO_NAME[i], CO_COL[i])
		who := c.kind == .Human ? (humans() > 1 ? fmt.tprintf("PLAYER %d", i + 1) : "YOU") : c.kind == .Cautious ? "CAUTIOUS" : c.kind == .Tycoon ? "TYCOON" : "WILDCATTER"
		gfx.text(16, y + 12, who, DIM)
		w := game.worth(g, i)
		gfx.rect(144, y, int(300 * max(0, w) / top), 18, CO_COL[i])
		if c.out {
			gfx.text(144, y + 5, "BANKRUPT", RED)
			continue
		}
		gfx.text(456, y + 1, fmt.tprintf("WORTH %s", money(w)), TEXT)
		gfx.text(456, y + 13, fmt.tprintf("CASH  %s", money(c.cash)), DIM)
		gfx.text(144, y + 24, fmt.tprintf("REFINERY %d  A %d  B %d  WELLS %d  REFINED %.0f%%", c.own[.Refinery], c.own[.Class_A], c.own[.Class_B], c.own[.Well], c.yield * 100), DIM)
	}
}

draw_rivals :: proc() {
	g := &app.g
	gfx.text(16, 12, fmt.tprintf("THE COMPANIES AFTER YEAR %s", years(g.half)), GOLD, 2)
	standings(48)
	y := 274
	rule(y - 10)
	for i in 0 ..< g.n {
		r := &app.last[i]
		if g.co[i].kind == .Human {continue}
		s := ""
		switch {
		case r.bankrupt:
			s = "HAS GONE BANKRUPT!"
		case r.crisis:
			s = "WAS SOLD UP TO PAY ITS DEBTS."
		case r.epa:
			s = fmt.tprintf("WAS FINED %s BY THE E.P.A.", money(r.fine))
		case r.lost_smog > 0:
			s = fmt.tprintf("LOST %d SMOG UNITS TO EQUIPMENT FAILURE.", r.lost_smog)
		case:
			continue
		}
		gfx.text(16, y, fmt.tprintf("%s %s", CO_NAME[i], s), CO_COL[i])
		y += 18
	}
	next_button("NEXT HALF YEAR (ENTER)")
}

draw_over :: proc() {
	g := &app.g
	if app.winner >= 0 {
		mine := g.co[app.winner].kind == .Human
		gfx.text_c(W / 2, 24, mine ? "C O N G R A T U L A T I O N S !!!!" : "THE GAME IS OVER", mine ? GOLD : RED, 2)
		gfx.text_c(W / 2, 54, CO_NAME[app.winner], CO_COL[app.winner], 2)
		s := ""
		switch app.how {
		case .Baron:
			s = fmt.tprintf("THE BOARD OF DIRECTORS HAS JUST DECLARED %s AN OIL BARON!!", mine ? "YOU" : "ITS CHAIRMAN")
		case .Last:
			s = "THE LAST OIL COMPANY STANDING."
		case .Richest:
			s = g.half >= g.term ? "NO BARON THIS TIME, BUT THE RICHEST COMPANY WHEN THE TERM RAN OUT." : "THE RICHEST COMPANY LEFT."
		case .Nobody:
		}
		gfx.text_c(W / 2, 80, s, TEXT)
	} else {
		gfx.text_c(W / 2, 24, "YOU ARE FIRED.....", RED, 2)
		bust := game.left(g) == 0
		gfx.text_c(W / 2, 54, bust ? "NO MORE ACTIVE PLAYERS..... GAME ENDS" : fmt.tprintf("AFTER %s YEARS THE BOARD OF DIRECTORS HAS DECIDED ADEQUATE", years(g.half)), TEXT)
		if !bust {gfx.text_c(W / 2, 68, "PROGRESS HAS NOT BEEN MADE BY THE COMPANY UNDER YOUR DIRECTION.", TEXT)}
	}
	standings(116)
	if app.how == .Baron && app.winner >= 0 && g.co[app.winner].kind == .Human {
		gfx.text(16, 340, app.record ? fmt.tprintf("YOUR QUICKEST YET: YEAR %s.", years(g.half)) : fmt.tprintf("YEAR %s. YOUR QUICKEST: YEAR %s.", years(g.half), years(app.best)), app.record ? GREEN : DIM)
	}
	next_button("MENU (ENTER)")
}

draw_title :: proc() {
	gfx.text_c(W / 2, 20, "OIL BARON", GOLD, 4)
	lines := [?]string {
		"HERE'S YOUR CHANCE TO STRIKE BACK! AS CHAIRMAN OF THE BOARD OF YOUR OWN OIL",
		"COMPANY, BUY OIL, REFINE IT AND SELL IT, THEN PUT THE MONEY INTO STATIONS,",
		"REFINERIES, WELLS, RESEARCH, LOBBYING AND STOCKS.",
		"",
		"MEET EVERY ONE OF THE BOARD'S TARGETS TO BE DECLARED AN OIL BARON. IF NOBODY",
		"DOES BEFORE THE TERM ENDS, IN 8 TO 10 YEARS, THE RICHEST COMPANY WINS.",
		"",
		"WATCH THE SMOG: THE E.P.A. FINES EVERY REFINERY UNIT WITHOUT CONTROLS.",
		"",
		"ARROWS OR DIGITS SET AN ORDER, M IS THE MOST, N IS NONE, ENTER PLACES THEM.",
	}
	for l, i in lines {gfx.text(16, 72 + i * 14, l, TEXT)}
	gfx.text(16, 228, "THE COMPANIES (KEYS 2 TO 4, OR TAP, CHANGE WHO RUNS THEM)", DIM)
	for s, i in app.seats {
		y := 248 + i * 24
		gfx.text(16, y + 3, fmt.tprintf("%d  %s", i + 1, CO_NAME[i]), s == .Empty ? DIM : CO_COL[i])
		if i == 0 {
			gfx.text(180, y + 3, "YOU", TEXT)
		} else {
			gfx.button(176, y, SEAT_NAMES[s], ID_SEAT + i, s == .Empty ? DIM : TEXT, BTN)
		}
	}
	gfx.text(300, 272, "RIVALS, EASIEST FIRST: CAUTIOUS,", DIM)
	gfx.text(300, 286, "WILDCATTER, TYCOON.", DIM)
	if app.best > 0 {gfx.text(300, 312, fmt.tprintf("YOUR QUICKEST BARONAGE: YEAR %s", years(app.best)), GREEN)}
	gfx.button(W / 2 - 104, 366, "PLAY (ENTER)", ID_NEXT, INK, GOLD, 2)
	gfx.text_c(W / 2, 444, "AFTER \"OIL BARON\" BY PAUL KNECHTEL (SOFTSIDE, DECEMBER 1979).", DIM)
}
