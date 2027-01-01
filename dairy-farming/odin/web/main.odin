#+build js
package main

// Dairy Farming's page: the farm in its season, one screen for the month's business, and the auction. Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x1a2420
TEXT :: 0xece8dc
DIM :: 0x94a494
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x35503e
OFF :: 0x222c27
INK :: 0x141814
GOOD :: 0x88e088
BAD :: 0xff8868
BOX :: 0x24322b

MONTHS := [12]string{"JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"}
LETTER := [12]string{"J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"}
BREEDS := [game.Breed]string{.Holstein = "HOLSTEIN", .Swiss = "BROWN SWISS", .Ayrshire = "AYRSHIRE", .Guernsey = "GUERNSEY", .Jersey = "JERSEY"}
COAT := [game.Breed][2]u32{.Holstein = {0xf8f8f4, 0x202020}, .Swiss = {0xa08870, 0x6c5848}, .Ayrshire = {0xf8f0e4, 0xb04828}, .Guernsey = {0xd89850, 0xf8f0e0}, .Jersey = {0xb87840, 0x885028}}
HERDS := [game.Breed]string{.Holstein = "HOLSTEINS", .Swiss = "BROWN SWISS", .Ayrshire = "AYRSHIRES", .Guernsey = "GUERNSEYS", .Jersey = "JERSEYS"}
RATE := [game.Rating]string{.Hired_Hand = "HIRED HAND", .Farmer = "FARMER", .Good_Farmer = "GOOD FARMER", .Master = "MASTER FARMER", .Legend = "LEGEND OF THE COUNTY"}
SHIRTS := [5]string{"YELLOW", "GREEN", "STRIPED", "RED", "CHECKED"}

Page :: enum {Title, Rules, Farm, Auction, End}

App :: struct {
	page:   Page,
	farm:   int,
	long:   int,
	g:      game.Game,
	pick:   game.Breed,
	said:   string,
	buf:    [96]u8,
	tone:   u32,
	t:      f32,
	best:   [2]int,
	record: bool,
	told:   bool, // there is a last month to report on
	rest:   f32,
}
app: App

Act :: enum {None, Auction, Hay, Fill, Land, Sell_Land, Barn, Cooler, Silo, Borrow, Repay, Graze, End, Menu, Play, Rules, Back, Less, More, Bid, Sell_Cow}
ID_FARM :: 40
ID_LONG :: 45
ID_BREED :: 50

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}
keep :: proc(key: string, n: int) {gfx.store_set(key, fmt.tprintf("%d", n))}

big :: proc(x, y, w, h: int, label: string, id: int, on := true, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, on ? bg : OFF)
	gfx.text_c(x + w / 2, y + h / 2 - 4, label, on ? fg : 0x5c6c60)
	if on {gfx.zone(x, y, w, h, id)}
}

commas :: proc(n: int) -> string {
	a := abs(n)
	s := n < 0 ? "-" : ""
	if a >= 1000000 {return fmt.tprintf("%s%d,%03d,%03d", s, a / 1000000, a / 1000 % 1000, a % 1000)}
	if a >= 1000 {return fmt.tprintf("%s%d,%03d", s, a / 1000, a % 1000)}
	return fmt.tprintf("%d", n)
}

say :: proc(s: string, tone: u32 = TEXT) {app.said = fmt.bprintf(app.buf[:], "%s", s); app.tone = tone}

main :: proc() {
	app.farm = 1
	for i in 0 ..< 2 {app.best[i] = stored(fmt.tprintf("best%d", i))}
}

play :: proc() {
	game.start(&app.g, app.farm, game.GOALS[app.long], u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.page, app.record, app.told, app.pick = .Farm, false, false, .Holstein
	say("SPRING. BUY COWS AT THE AUCTION, AND LET THEM GRAZE.")
	moo()
}

moo :: proc() {for i in 0 ..< 6 {gfx.tone(150 - f32(abs(i - 2)) * 9, 110, .Saw, 0.05, f32(i) * 95)}}
yes :: proc() {gfx.tone(520, 50, .Triangle, 0.08); gfx.tone(700, 60, .Triangle, 0.08, 50)}
no :: proc() {gfx.tone(150, 110, .Square, 0.04)}

do_ok :: proc(ok: bool, good, bad: string) {
	if ok {yes(); say(good)} else {no(); say(bad, BAD)}
}

act :: proc(a: Act) {
	g := &app.g
	#partial switch a {
	case .Menu: app.page = .Title; return
	case .Play: if app.page != .End || app.rest <= 0 {play()}; return
	case .Rules: app.page = .Rules; return
	case .Back: app.page = app.page == .Rules ? .Title : .Farm; return
	}
	if app.page == .Auction {
		l := &g.lot[app.pick]
		#partial switch a {
		case .Less: if !l.done {l.bid = max(l.bid - 25, 25)}
		case .More: if !l.done {l.bid += 25}
		case .Bid: bid()
		case .Sell_Cow: do_ok(game.sell_cow(g, app.pick, 5), fmt.tprintf("THE DEALER PAYS $%s A HEAD.", commas(game.SCRAP)), "YOU HAVE NONE OF THOSE.")
		case .End: app.page = .Farm
		}
		return
	}
	if app.page != .Farm {return}
	poor :: "YOU DO NOT HAVE THE MONEY."
	#partial switch a {
	case .Auction:
		app.page = .Auction
		say("ONE BID A BREED EACH MONTH. A BIG CROWD BIDS HIGH.")
	case .Hay, .Fill:
		k := game.buy_hay(g, a == .Hay ? 10 : 9999)
		do_ok(k > 0, fmt.tprintf("%d RATIONS OF HAY FOR $%s.", k, commas(k * g.hay_price)), g.hay >= g.silos * game.SILO ? "THE SILOS ARE FULL." : poor)
	case .Land: do_ok(game.buy_land(g), "TEN ACRES MORE.", poor)
	case .Sell_Land: do_ok(game.sell_land(g), "TEN ACRES SOLD.", "THAT LAND STAYS WITH THE HOUSE.")
	case .Barn: do_ok(game.build(g, &g.barns, game.COST_BARN), "A BARN, WITH ROOM FOR 25 COWS.", poor)
	case .Cooler: do_ok(game.build(g, &g.coolers, game.COST_COOLER), "A COOLER FOR 500 GALLONS A DAY.", poor)
	case .Silo: do_ok(game.build(g, &g.silos, game.COST_SILO), "A SILO FOR 90 RATIONS.", poor)
	case .Borrow: do_ok(game.borrow(g), "THE BANK LENDS YOU $10,000.", "THE BANK WILL LEND NO MORE.")
	case .Repay: do_ok(game.repay(g), "PAID BACK.", g.debt == 0 ? "YOU OWE NOTHING." : poor)
	case .Graze:
		g.graze = !g.graze
		yes()
		say(g.graze ? "THE COWS MAY GRAZE." : "THE COWS STAY IN AND EAT HAY. THE GRASS GROWS.")
	case .End: month()
	}
}

bid :: proc() {
	g := &app.g
	b := app.pick
	l := &g.lot[b]
	if l.done {return}
	if l.head > game.room(g) {no(); say(fmt.tprintf("NO ROOM: %d COWS, AND SPACE FOR %d. BUILD A BARN.", l.head, game.room(g)), BAD); return}
	if !game.offer(g, b, l.bid) {no(); say("YOU DO NOT HAVE THE MONEY FOR THAT BID.", BAD); return}
	if l.won {
		say(fmt.tprintf("SOLD! %d %s FOR $%s.", l.head, HERDS[b], commas(l.head * l.bid)), GOOD)
		moo()
	} else {
		no()
		say(fmt.tprintf("SOLD, TO SOMEBODY IN A %s SHIRT, AT $%s A HEAD.", SHIRTS[(l.top / 7) % 5], commas(l.top)), BAD)
	}
}

month :: proc() {
	g := &app.g
	game.end_month(g)
	r := g.last
	app.told = true
	if g.won || g.lost {
		app.page, app.rest = .End, 0.8
		if g.won {
			b := &app.best[app.long]
			app.record = b^ == 0 || g.month < b^
			if app.record {b^ = g.month; keep(fmt.tprintf("best%d", app.long), g.month)}
		}
		for i in 0 ..< 7 {gfx.tone(g.won ? 392 + f32(i) * 70 : 300 - f32(i) * 25, 120, .Triangle, 0.1, f32(i) * 110)}
		return
	}
	switch {
	case r.died > 0: say(fmt.tprintf("%d COWS STARVED! %d RATIONS WERE MISSING.", r.died, r.short), BAD); gfx.noise(400, 0.1)
	case r.short > 0: say("THE COWS WENT HUNGRY, AND GAVE LITTLE MILK.", BAD)
	case r.spilled > 0: say(fmt.tprintf("THE COOLERS WERE FULL: %d GALLONS A DAY WENT CHEAP.", r.spilled), GOLD)
	case g.rain < 75: say("A DRY MONTH IS COMING. THE GRASS WILL BE SLOW.", GOLD)
	case g.rain > 125: say("GOOD RAIN. THE GRASS WILL SHOOT UP.", GOOD)
	case game.calendar(g) == 6: say("HAY IS CHEAP FROM NOW TO SEPTEMBER. FILL THE SILOS.", GOLD)
	case game.calendar(g) == 9: say("THE GRASS IS FADING. IS THERE HAY FOR THE WINTER?", GOLD)
	case: say(fmt.tprintf("THE MILK BROUGHT $%s.", commas(r.milk)))
	}
	gfx.tone(330, 60, .Triangle, 0.07); gfx.tone(440, 60, .Triangle, 0.07, 60); gfx.tone(550, 90, .Triangle, 0.07, 120)
}

@(export)
step :: proc(dt: f64) -> bool {
	app.t += f32(min(dt, 0.1))
	app.rest = max(app.rest - f32(min(dt, 0.1)), 0)
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down == 0 {return}
	c := int(code)
	again := c == 'H' || c == 'B' || c == gfx.KEY_LEFT || c == gfx.KEY_RIGHT
	if down == 2 && !again {return}
	enter := c == gfx.KEY_ENTER || c == gfx.KEY_SPACE
	switch app.page {
	case .Title:
		switch {
		case c >= '1' && c <= '3': app.farm = c - '1'
		case c == 'G': app.long = 1 - app.long
		case c == 'R': act(.Rules)
		case enter: play()
		}
	case .Rules: act(.Back)
	case .End: if enter {act(.Play)} else if c == gfx.KEY_ESCAPE {act(.Menu)}
	case .Auction:
		switch {
		case c >= '1' && c <= '5': app.pick = game.Breed(c - '1')
		case c == gfx.KEY_UP: app.pick = game.Breed((int(app.pick) + 4) % 5)
		case c == gfx.KEY_DOWN: app.pick = game.Breed((int(app.pick) + 1) % 5)
		case c == gfx.KEY_LEFT: act(.Less)
		case c == gfx.KEY_RIGHT: act(.More)
		case enter: act(.Bid)
		case c == 'S': act(.Sell_Cow)
		case c == 'A' || c == gfx.KEY_ESCAPE || c == gfx.KEY_BACKSPACE: act(.End)
		}
	case .Farm:
		switch c {
		case 'A': act(.Auction)
		case 'H': act(.Hay)
		case 'F': act(.Fill)
		case 'L': act(.Land)
		case 'K': act(.Sell_Land)
		case '1': act(.Barn)
		case '2': act(.Cooler)
		case '3': act(.Silo)
		case 'B': act(.Borrow)
		case 'P': act(.Repay)
		case 'G': act(.Graze)
		case gfx.KEY_ENTER: act(.End)
		case gfx.KEY_ESCAPE: act(.Menu)
		}
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id >= ID_BREED && id < ID_BREED + 5: app.pick = game.Breed(id - ID_BREED)
	case id >= ID_LONG && id < ID_LONG + 2: app.long = id - ID_LONG
	case id >= ID_FARM && id < ID_FARM + 3: app.farm = id - ID_FARM
	case id > 0 && id <= int(max(Act)): act(Act(id))
	}
}

// ---- drawing ----

COW := [9]string {
	"..........h.h.",
	"..........aaa.",
	".aabbaaabaaaka",
	"t.abbaabbaaapp",
	"t.aaaaabbaa...",
	"t.aaaaaaaaa...",
	"..aaaaaapa....",
	"..k.k...k.k...",
	"..k.k...k.k...",
}

cow :: proc(x, y: int, b: game.Breed, z := 1, flip := false, eat := false) {
	for row, j in COW {
		for i in 0 ..< len(row) {
			col: u32
			switch row[i] {
			case 'a': col = COAT[b][0]
			case 'b', 't': col = COAT[b][1]
			case 'p': col = 0xf0a8a0
			case 'k': col = 0x202020
			case 'h': col = 0xe8e0c8
			case: continue
			}
			down := eat && i >= 10 && j < 4 ? 3 : 0
			gfx.rect(x + (flip ? len(row) - 1 - i : i) * z, y + (j + down) * z, z, z, col)
		}
	}
}

scene :: proc(y: int) {
	g := &app.g
	m := game.calendar(g)
	winter := m == 11 || m < 2
	sky := [12]u32{0xb8c4d0, 0xb8c8d8, 0xa8c8e0, 0x98c8e8, 0x88c8f0, 0x80c8f8, 0x80c8f8, 0x88c8f0, 0x98c0e0, 0xa8b8d0, 0xb0b8c8, 0xb0bcc8}
	gfx.rect(0, y, W, 112, sky[m])
	if !winter {gfx.rect(440, y + 10, 18, 18, 0xffe870); gfx.rect(443, y + 7, 12, 24, 0xffe870)}
	gfx.rect(0, y + 42, W, 70, winter ? 0xe8ecf0 : m == 9 || m == 10 || m == 2 ? 0xa89858 : 0x78a848)
	// the pasture is as green as the grass is deep
	share := g.grass / max(g.acres * 6 / 10, 1)
	if !winter {
		for i in 0 ..< min(share * 5 / 2, 250) {
			px, py := 190 + (i * 97) % 316, y + 48 + (i * 53) % 60
			gfx.rect(px, py, 2, 4, i % 3 == 0 ? 0x3c8030 : 0x4c9838)
		}
	}
	// barns, silos and coolers
	for i in 0 ..< min(g.barns, 8) {
		bx, by := 6 + (i % 4) * 34, y + 36 + (i / 4) * 30
		gfx.rect(bx, by, 30, 22, 0xb03828)
		for k in 0 ..< 6 {gfx.rect(bx + 2 + k * 2, by - 2 - k * 2, 26 - k * 4, 2, winter ? 0xf4f4f8 : 0x604038)}
		gfx.rect(bx + 10, by + 9, 10, 13, 0xf0e8d8); gfx.rect(bx + 12, by + 11, 6, 11, 0x502018)
	}
	for i in 0 ..< min(g.silos, 7) {
		sx, sy := 144 + (i % 4) * 11, y + 26 + (i / 4) * 34
		full := clamp(g.hay - i * game.SILO, 0, game.SILO) * 28 / game.SILO
		gfx.rect(sx, sy, 9, 30, 0xb8c0c8); gfx.rect(sx + 1, sy - 3, 7, 3, 0x8890a0)
		gfx.rect(sx + 2, sy + 29 - full, 5, full, 0xd8b850)
	}
	n := game.count(g)
	shown, k := min(n, 26), 0
	for b in game.Breed {
		c := n > 0 ? (g.cows[b] * shown + n - 1) / n : 0
		for _ in 0 ..< c {
			cow(196 + (k * 71) % 300 + int(app.t * 0.5 + f32(k)) % 3, y + 46 + (k * 37) % 54, b, 1, k % 2 == 0, g.graze && !winter && int(app.t * 0.7 + f32(k) * 0.37) % 3 > 0)
			k += 1
		}
	}
	if winter {for i in 0 ..< 40 {gfx.rect((i * 83 + int(app.t * f32(8 + i % 5))) % W, y + (i * 29 + int(app.t * f32(20 + i % 7))) % 110, 2, 2, WHITE)}}
}

// How full something is, with words on either side.
meter :: proc(x, y, w, n, most: int, col: u32, mark := -1) {
	gfx.rect(x, y, w, 8, INK)
	gfx.rect(x, y, clamp(n * w / max(most, 1), 0, w), 8, col)
	if mark >= 0 {gfx.rect(x + clamp(mark * w / max(most, 1), 0, w - 2), y - 1, 2, 10, WHITE)}
}

// The year ahead: how the grass grows and what hay costs.
almanac :: proc(x, y: int) {
	g := &app.g
	gfx.text(x, y, "GRASS", 0x70c860)
	gfx.text(x + 48, y, "AND HAY PRICES", 0xe0c060)
	for i in 0 ..< 12 {
		m := game.calendar(g, i)
		px := x + i * 20
		a, b := game.GROWS[m] * 30 / 38, game.HAY[m] * 30 / 100
		gfx.rect(px, y + 44 - a, 8, a, 0x58a848)
		gfx.rect(px + 9, y + 44 - b, 5, b, 0xc8a040)
		gfx.text(px + 3, y + 47, LETTER[m], i == 0 ? WHITE : DIM)
	}
}

draw_farm :: proc() {
	g := &app.g
	m := game.calendar(g)
	gfx.text(6, 5, fmt.tprintf("%s, YEAR %d", MONTHS[m], game.year(g)), WHITE)
	s := fmt.tprintf("%s OF %s POINTS", commas(g.points), commas(g.goal))
	gfx.text(506 - gfx.text_width(s), 5, s, GOLD)
	gfx.rect(0, 16, W, 4, INK); gfx.rect(0, 16, W * min(g.points, g.goal) / g.goal, 4, GOLD)
	scene(20)
	gfx.text(6, 138, app.said, app.tone)
	// what there is
	need := game.rations(g)
	gfx.rect(4, 152, 248, 124, BOX)
	gfx.text(10, 158, fmt.tprintf("CASH $%s", commas(g.cash)), WHITE)
	if g.debt > 0 {gfx.text(130, 158, fmt.tprintf("OWE $%s", commas(g.debt)), BAD)}
	n := game.count(g)
	gfx.text(10, 174, fmt.tprintf("COWS %d IN %d STALLS", n, g.barns * game.BARN), n > g.barns * game.BARN ? BAD : TEXT)
	meter(10, 184, 236, n, g.barns * game.BARN, 0xd08060)
	gfx.text(10, 198, fmt.tprintf("MILK %d, COOLERS %d", game.gallons(g), g.coolers * game.COOLER), game.gallons(g) > g.coolers * game.COOLER ? GOLD : TEXT)
	meter(10, 208, 236, game.gallons(g), g.coolers * game.COOLER, 0xe8f0f8)
	gfx.text(10, 222, fmt.tprintf("HAY %d OF %d RATIONS", g.hay, g.silos * game.SILO), TEXT)
	meter(10, 232, 236, g.hay, g.silos * game.SILO, 0xd8b850, need)
	gfx.text(10, 246, fmt.tprintf("GRASS %d ON %d ACRES", g.grass / 100, g.acres), TEXT)
	meter(10, 256, 236, g.grass, g.acres * 60, 0x58a848, need * 100)
	gfx.text(10, 267, fmt.tprintf("WHITE MARK: THEY EAT %d.", need), DIM)
	gfx.rect(256, 152, 252, 124, BOX)
	almanac(264, 158)
	gfx.text(262, 222, fmt.tprintf("MILK SELLS AT $%d.%02d", g.milk_price / 100, g.milk_price % 100), TEXT)
	if app.told {
		r := g.last
		net := r.milk - r.wages - r.interest
		gfx.text(262, 236, fmt.tprintf("LAST MONTH: %s$%s", net < 0 ? "-" : "+", commas(abs(net))), net < 0 ? BAD : GOOD)
	}
	p := game.worth(g)
	gfx.text(262, 250, fmt.tprintf("WORTH %d POINTS A MONTH", game.total(p)), GOLD)
	gfx.text(262, 263, fmt.tprintf("HERD %d LAND %d REST %d", p.cows / 100, p.land / 100, (p.barns + p.coolers + p.silos + p.cash - p.debt) / 100), DIM)
	// what to do
	B :: 122
	row :: proc(i: int) -> int {return 282 + i * 30}
	col :: proc(i: int) -> int {return 4 + i * 127}
	big(4, row(0), 250, 27, "COW AUCTION (A)", int(Act.Auction), true, INK, 0xe0a070)
	big(col(2), row(0), B, 27, "HAY +10 (H)", int(Act.Hay), g.cash >= g.hay_price && g.hay < g.silos * game.SILO)
	big(col(3), row(0), B + 1, 27, "FILL UP (F)", int(Act.Fill), g.cash >= g.hay_price && g.hay < g.silos * game.SILO)
	big(col(0), row(1), B, 27, "BARN (1)", int(Act.Barn), g.cash >= game.COST_BARN)
	big(col(1), row(1), B, 27, "COOLER (2)", int(Act.Cooler), g.cash >= game.COST_COOLER)
	big(col(2), row(1), B, 27, "SILO (3)", int(Act.Silo), g.cash >= game.COST_SILO)
	big(col(3), row(1), B + 1, 27, g.graze ? "GRAZING (G)" : "KEPT IN (G)", int(Act.Graze), true, g.graze ? INK : TEXT, g.graze ? 0x78b860 : BTN)
	gfx.text(6, 345, "BARN $5,000, COOLER $4,500, SILO $6,000.", DIM)
	gfx.text(338, 345, fmt.tprintf("HAY $%d A RATION", g.hay_price), 0xe0c060)
	big(col(0), 360, B, 27, "10 ACRES (L)", int(Act.Land), g.cash >= game.LOT * g.land_price)
	big(col(1), 360, B, 27, "SELL 10 (K)", int(Act.Sell_Land), g.acres >= game.LOT + 20)
	big(col(2), 360, B, 27, "BORROW (B)", int(Act.Borrow), g.debt + game.LOAN <= game.credit(g))
	big(col(3), 360, B + 1, 27, "REPAY (P)", int(Act.Repay), g.debt > 0 && g.cash > 0)
	gfx.text(6, 392, fmt.tprintf("LAND $%s AN ACRE", commas(g.land_price)), g.land_price < 1050 ? GOOD : DIM)
	gfx.text(258, 392, fmt.tprintf("LOANS OF $10,000 AT %d%% A YEAR", g.rate), DIM)
	hungry := need > g.hay + (g.graze ? (g.grass + g.acres * game.GROWS[m] * g.rain / 100) / 100 : 0)
	big(106, 410, 300, 40, hungry ? "END THE MONTH, AND STARVE (ENTER)" : "END THE MONTH (ENTER)", int(Act.End), true, INK, hungry ? BAD : GOLD)
	gfx.button(W - 48, 458, "MENU", int(Act.Menu), TEXT, BTN)
}

draw_auction :: proc() {
	g := &app.g
	gfx.text(8, 8, "THE AUCTION", GOLD, 2)
	s := fmt.tprintf("CASH $%s", commas(g.cash))
	gfx.text(504 - gfx.text_width(s), 8, s, WHITE)
	s = fmt.tprintf("ROOM FOR %d COWS", game.room(g))
	gfx.text(504 - gfx.text_width(s), 20, s, game.room(g) > 0 ? TEXT : BAD)
	gfx.text(8, 36, app.said, app.tone)
	gfx.text(60, 54, "BREED", DIM); gfx.text(164, 54, "MILK", DIM); gfx.text(212, 54, "EATS", DIM); gfx.text(260, 54, "POINT", DIM); gfx.text(316, 54, "HERD", DIM); gfx.text(364, 54, "LOT", DIM); gfx.text(404, 54, "CROWD", DIM)
	for b, i in game.Breed {
		y := 66 + i * 42
		l := g.lot[b]
		on := b == app.pick
		gfx.rect(4, y, 504, 38, on ? 0x3c5444 : BOX)
		if on {gfx.frame(4, y, 504, 38, GOLD)}
		gfx.zone(4, y, 504, 38, ID_BREED + i)
		cow(10, y + 7, b, 3)
		gfx.text(60, y + 8, BREEDS[b], TEXT)
		gfx.text(60, y + 21, l.done ? (l.won ? "YOURS" : "SOLD") : fmt.tprintf("%d", i + 1), l.won ? GOOD : DIM)
		gfx.text(164, y + 14, fmt.tprintf("%d.%d", game.MILK[b] / 10, game.MILK[b] % 10), TEXT)
		gfx.text(212, y + 14, fmt.tprintf("%d%%", game.EATS[b]), TEXT)
		gfx.text(260, y + 14, fmt.tprintf("1/%d", game.SHARE[b]), TEXT)
		gfx.text(316, y + 14, fmt.tprintf("%d", g.cows[b]), WHITE)
		if l.done {continue}
		gfx.text(364, y + 14, fmt.tprintf("%d", l.head), WHITE)
		for k in 0 ..< l.crowd {gfx.rect(404 + k % 17 * 6, y + 8 + k / 17 * 9, 4, 6, l.crowd > 30 ? BAD : l.crowd > 15 ? GOLD : GOOD)}
	}
	b := app.pick
	l := g.lot[b]
	gfx.rect(4, 282, 504, 112, BOX)
	if l.done {
		gfx.text_c(W / 2, 320, l.won ? fmt.tprintf("THE %s ARE YOURS.", HERDS[b]) : fmt.tprintf("THE %s ARE SOLD. MORE NEXT MONTH.", HERDS[b]), l.won ? GOOD : DIM)
	} else {
		gfx.text(12, 292, fmt.tprintf("%d %s, AND %d OTHER BIDDERS.", l.head, HERDS[b], l.crowd), TEXT)
		gfx.text(12, 312, fmt.tprintf("$%s A HEAD", commas(l.bid)), GOLD, 2)
		gfx.text(12, 334, fmt.tprintf("$%s FOR THE LOT", commas(l.bid * l.head)), l.bid * l.head > g.cash ? BAD : TEXT)
		c := game.chance(g, b, l.bid)
		gfx.text(270, 318, fmt.tprintf("%d%% CHANCE", c), c >= 70 ? GOOD : c >= 35 ? GOLD : BAD)
		meter(270, 332, 226, c, 100, c >= 70 ? GOOD : c >= 35 ? GOLD : BAD)
		big(12, 350, 76, 36, "- $25", int(Act.Less))
		big(94, 350, 76, 36, "+ $25", int(Act.More))
		big(270, 350, 228, 36, "BID (ENTER)", int(Act.Bid), true, INK, GOLD)
	}
	big(4, 402, 166, 32, "SELL 5 AT $1,000 (S)", int(Act.Sell_Cow), g.cows[b] > 0)
	big(258, 402, 250, 32, "BACK TO THE FARM (A)", int(Act.End), true, INK, 0x78b860)
	gfx.text(8, 444, "MILK IS GALLONS A DAY. JERSEY AND GUERNSEY MILK IS RICHER AND", DIM)
	gfx.text(8, 458, "SELLS FOR MORE. THREE HOLSTEINS EARN A POINT A MONTH.", DIM)
}

draw_end :: proc() {
	g := &app.g
	scene(20)
	gfx.text_c(W / 2, 160, g.won ? "YOU DID IT!" : "THE BANK TAKES THE FARM", g.won ? GOLD : BAD, g.won ? 4 : 2)
	if g.won {
		gfx.text_c(W / 2, 206, fmt.tprintf("%s POINTS IN %d MONTHS.", commas(g.points), g.month), WHITE)
		gfx.text_c(W / 2, 228, RATE[game.rating(g.month, g.goal)], GOOD, 2)
		gfx.text_c(W / 2, 256, app.record ? "YOUR QUICKEST YET!" : fmt.tprintf("YOUR QUICKEST: %d MONTHS.", app.best[app.long]), GOLD)
	} else {
		gfx.text_c(W / 2, 206, fmt.tprintf("YOU OWED $%s AFTER %d MONTHS.", commas(g.debt), g.month), WHITE)
	}
	gfx.text_c(W / 2, 282, fmt.tprintf("COWS %d, ACRES %d, BARNS %d, SILOS %d.", game.count(g), g.acres, g.barns, g.silos), TEXT)
	big(W / 2 - 110, 310, 220, 40, "AGAIN (ENTER)", int(Act.Play), app.rest <= 0, INK, GOLD)
	gfx.button(W - 48, 458, "MENU", int(Act.Menu), TEXT, BTN)
}

draw_rules :: proc() {
	gfx.text(8, 10, "HOW IT WORKS", GOLD, 2)
	lines := [?]string {
		"EACH MONTH THE FARM EARNS POINTS FOR WHAT IS ON IT:",
		"  COWS: A POINT FOR 3 HOLSTEINS, 4 BROWN SWISS, 5 AYRSHIRES,",
		"  6 GUERNSEYS OR 7 JERSEYS. LAND: A POINT FOR 5 ACRES.",
		"  A FULL BARN 5, A SILO FULL OF HAY 5, A FULL COOLER 2.",
		"  $10,000 IN CASH 1. EVERY $5,000 YOU OWE COSTS 1.",
		"AN EMPTY BUILDING EARNS NOTHING.",
		"",
		"GRASS IS FREE. IT GROWS FROM MARCH TO NOVEMBER, MOST OF ALL",
		"IN MAY AND JUNE. WHAT THE COWS DO NOT FIND OUTSIDE THEY EAT",
		"FROM THE SILOS. HAY COSTS HALF AS MUCH IN AUGUST AS IN MARCH,",
		"SO FILL THE SILOS IN SUMMER.",
		"",
		"HUNGRY COWS GIVE LITTLE MILK, AND SOME DIE.",
		"",
		"MILK ABOVE WHAT THE COOLERS HOLD SELLS FOR 75 CENTS.",
		"EVERY COW COSTS $30 A MONTH IN WAGES.",
		"",
		"AT THE AUCTION YOU GET ONE BID A BREED EACH MONTH. COUNT THE",
		"CROWD: EVERY OTHER BIDDER DRIVES UP THE PRICE.",
		"",
		"A LOAN HELPS YOU GROW. IF YOU OWE FAR MORE THAN HALF OF WHAT",
		"THE FARM IS WORTH, THE BANK TAKES IT.",
	}
	for l, i in lines {gfx.text(8, 42 + i * 17, l, TEXT)}
	big(W / 2 - 80, 430, 160, 32, "BACK", int(Act.Back), true, INK, GOLD)
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.page {
	case .Farm: draw_farm()
	case .Auction: draw_auction()
	case .End: draw_end()
	case .Rules: draw_rules()
	case .Title:
		gfx.text_c(W / 2, 16, "DAIRY FARMING", GOLD, 4)
		gfx.rect(0, 62, W, 46, 0x88c8f0); gfx.rect(0, 92, W, 32, 0x68a848)
		for b, i in game.Breed {cow(18 + i * 98, 74, b, 5, i % 2 == 1, int(app.t * 0.6 + f32(i) * 0.7) % 3 == 0)}
		lines := [?]string {
			"YOU HAVE $500,000. BUY A FARM, BID FOR COWS, AND SELL THE MILK.",
			"GRASS IS FREE IN SUMMER. WINTER NEEDS HAY, AND HAY IS DEAR BY",
			"THEN. WHAT IS ON THE FARM EARNS POINTS EVERY MONTH.",
		}
		for l, i in lines {gfx.text(4, 138 + i * 16, l, TEXT)}
		for f, i in game.FARMS {
			x := 8 + i * 168
			on := i == app.farm
			gfx.rect(x, 196, 160, 92, on ? 0x3c5c48 : BOX)
			if on {gfx.frame(x, 196, 160, 92, GOLD)}
			gfx.zone(x, 196, 160, 92, ID_FARM + i)
			gfx.text(x + 8, 204, fmt.tprintf("FARM %d", i + 1), on ? GOLD : TEXT)
			gfx.text(x + 8, 220, fmt.tprintf("%d ACRES", f.acres), TEXT)
			gfx.text(x + 8, 234, f.cows > 0 ? fmt.tprintf("%d GUERNSEYS", f.cows) : "NO COWS", TEXT)
			gfx.text(x + 8, 248, f.barns > 1 ? "TWO BARNS" : "ONE BARN", TEXT)
			gfx.text(x + 8, 268, fmt.tprintf("LEAVES $%s", commas(game.PURSE - f.price)), GOOD)
		}
		for n, i in game.GOALS {big(92 + i * 168, 298, 160, 26, fmt.tprintf("TO %s POINTS", commas(n)), ID_LONG + i, true, i == app.long ? INK : TEXT, i == app.long ? GOLD : BTN)}
		gfx.text_c(W / 2, 330, app.long == 0 ? "A SHORT GAME: ABOUT THREE YEARS." : "AS LISTED: ABOUT FOUR YEARS AND A HALF.", DIM)
		big(W / 2 - 110, 346, 220, 38, "BUY IT (ENTER)", int(Act.Play), true, INK, GOLD)
		big(W / 2 - 80, 392, 160, 26, "HOW IT WORKS (R)", int(Act.Rules))
		if app.best[app.long] > 0 {gfx.text_c(W / 2, 426, fmt.tprintf("YOUR QUICKEST: %d MONTHS.", app.best[app.long]), GOLD)}
		gfx.text_c(W / 2, 448, "AFTER \"DAIRY FARMING\" BY SCOTT TAPLEY", DIM)
		gfx.text_c(W / 2, 462, "(SOFTSIDE, MAY 1981).", DIM)
	}
}
