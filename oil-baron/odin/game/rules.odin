package oil_baron

// Oil Baron. After "Oil Baron" by Paul Knechtel (SoftSide, December 1979). From the listing: the
// opening position (lines 10 and 150), what the stations need (lines 615 to 640), oil prices and
// supply (lines 650 to 766), sales (lines 953 to 980), smog units and research (lines 1600 to
// 1850), the six stocks, their splits and the bear, stable and bull markets (lines 3000 to 3150 and
// 7100 to 7270), investments (lines 5600 to 6140), equipment failure (lines 9403 to 9416), the
// E.P.A. (lines 9975 to 10035), interest and liquidation (lines 9605 to 9703) and the board's
// targets (line 9936).
// Readings, where the print slips: a split halves the price of the stock that split (line 3050
// halves Amertex for Colectro); the lobby discount stays 15% at its cap (lines 650 and 680 divide it
// away); markets move every half year even when the first company is gone.
// New here: computer rivals; one term for everybody; when it ends with no baron, the richest
// company wins; a try at research costs at least $1,000.
// Pure rules: no platform imports.

MAX_PLAYERS :: 4

Stock :: enum {
	Amertex, // blue chips
	PCGE,
	Colectro, // growth
	Transpek,
	JGM, // speculative
	Paknos,
}

STOCK_NAMES := [Stock]string {
	.Amertex  = "AMERTEX",
	.PCGE     = "PCG&E",
	.Colectro = "COLECTRO",
	.Transpek = "TRANSPEK",
	.JGM      = "JGM INC.",
	.Paknos   = "PAKNOS",
}

SPLIT_AT := [Stock]f64{.Amertex = 90, .PCGE = 80, .Colectro = 65, .Transpek = 60, .JGM = 55, .Paknos = 50}

Market :: enum {
	Bear,
	Stable,
	Bull,
}

Mood :: enum {
	Liberal,
	Conservative,
	Middle_Road,
}

// What line 5600's screen sells.
Buy :: enum {
	Class_A,
	Class_B,
	Refinery, // a tenth of the listing's R: 10,000 barrels a half year
	Well,
	Foreign_Lobby,
	Domestic_Lobby,
}

COST := [Buy]f64{.Class_A = 65000, .Class_B = 40000, .Refinery = 100000, .Well = 150000, .Foreign_Lobby = 10000, .Domestic_Lobby = 5000}

Kind :: enum {
	Human,
	Cautious,
	Tycoon,
	Wildcatter,
}

Company :: struct {
	kind:     Kind,
	out:      bool, // bankrupt
	cash:     f64,
	yield:    f64, // CR, crude to refined
	own:      [Buy]int, // stations, refinery units, wells; lobbies in lots bought
	smog:     int,
	oil:      int, // barrels in reserve
	research: f64,
	shares:   [Stock]int,
	released: int,
	sales:    f64, // station profits last time
}

// A turn's figures, rolled when it begins.
Offer :: struct {
	need:                       int, // barrels the stations want
	domestic, imported:          int, // on sale
	domestic_price, foreign_price: f64,
	smog_price:                 f64,
}

Game :: struct {
	n:       int,
	co:      [MAX_PLAYERS]Company,
	price:   [Stock]f64,
	split:   bit_set[Stock],
	market:  Market,
	mood:    Mood,
	retail:  f64, // G and WH, dollars a gallon
	whole:   f64,
	half:    int, // half years begun
	term:    int, // half years the board gives
	offer:   Offer,
	rng:     u64,
}

next_random :: proc(g: ^Game) -> f64 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f64(x >> 11) / f64(1 << 53)
}

// BASIC's RND(n): 1 to n.
rnd :: proc(g: ^Game, n: int) -> int {
	return min(n, int(next_random(g) * f64(n)) + 1)
}

start :: proc(g: ^Game, kinds: []Kind, seed: u64) {
	g^ = {n = len(kinds), rng = seed | 1}
	for _ in 0 ..< 4 {next_random(g)}
	for k, i in kinds {
		g.co[i] = {kind = k, cash = 800000, yield = 0.6, oil = 20000}
		g.co[i].own = #partial{.Class_A = 3, .Class_B = 10, .Refinery = 10}
	}
	g.price = {.Amertex = 30, .PCGE = 25, .Colectro = 17.5, .Transpek = 16, .JGM = 7, .Paknos = 4.5}
	g.retail = 0.4
	g.whole = 0.2
	g.term = rnd(g, 5) + 15
}

// The start of a half year: prices, the political mood and the stock market.
new_half :: proc(g: ^Game) {
	g.half += 1
	g.whole = f64(int(g.whole * 1.006 * 1000 + 0.5)) / 1000
	g.retail = f64(int(g.retail * 1.004 * 1000 + 0.5)) / 1000
	g.mood = Mood(rnd(g, 3) - 1)
	g.market = Market(rnd(g, 3) - 1)
	x: [3]f64 // blue chip, growth, speculative
	switch g.market {
	case .Bear:
		x = {f64(100 - (rnd(g, 6) + 2)), f64(100 - (rnd(g, 26) + 24)), f64(100 - (rnd(g, 46) + 49))}
	case .Stable:
		x = {f64(100 + rnd(g, 3) + 2), f64(100 + rnd(g, 19) + 1), f64(100 + rnd(g, 81) - 16)}
	case .Bull:
		x = {f64(100 + rnd(g, 11) + 4), f64(100 + rnd(g, 31) + 19), f64(100 + rnd(g, 101) + 50)}
	}
	g.split = {}
	for s in Stock {
		g.price[s] *= x[int(s) / 2] / 100
	}
	g.price[.JGM] = max(g.price[.JGM], 1.5)
	g.price[.Paknos] = max(g.price[.Paknos], 1)
	for s in Stock {
		if g.price[s] > SPLIT_AT[s] {
			g.price[s] /= 2
			g.split += {s}
			for &c in g.co[:g.n] {c.shares[s] *= 2}
		}
	}
}

discount :: proc(lots: int) -> f64 {return f64(min(lots, 15)) / 100}

// Lines 615 to 766 and 1620: what this company faces this time.
begin_turn :: proc(g: ^Game, i: int) {
	c := &g.co[i]
	sold := 0
	for _ in 0 ..< c.own[.Class_B] {sold += rnd(g, 550) + 649}
	for _ in 0 ..< c.own[.Class_A] {sold += rnd(g, 501) + 1199}
	o := &g.offer
	o.need = int(f64(sold) * 180 / 50 / c.yield)
	o.foreign_price = f64(rnd(g, 8) + 11) * (1 - discount(c.own[.Foreign_Lobby]))
	o.domestic_price = f64(rnd(g, 3) + 4) * (1 - discount(c.own[.Domestic_Lobby]))
	o.domestic = 0
	for _ in 0 ..< c.own[.Well] {o.domestic += rnd(g, 10000) + 5000}
	o.domestic += int(f64(rnd(g, 21) + 34) / 100 * f64(o.need))
	o.imported = int(f64(rnd(g, 21) + 39) / 100 * f64(o.need))
	o.smog_price = f64(rnd(g, 3001) + 6999)
}

most_release :: proc(g: ^Game, i: int, oil: int) -> int {
	c := &g.co[i]
	return max(0, min(oil, c.own[.Refinery] * 10000, g.offer.need))
}

// Phase one: buy, release, and sell it at the pumps. An overdraft going into the sale costs a tenth.
trade_oil :: proc(g: ^Game, i: int, domestic, imported, release: int) -> bool {
	c := &g.co[i]
	o := &g.offer
	if domestic < 0 || imported < 0 || domestic > o.domestic || imported > o.imported {return false}
	if release < 0 || release > most_release(g, i, c.oil + domestic + imported) {return false}
	c.oil += domestic + imported - release
	c.cash -= f64(domestic) * o.domestic_price + f64(imported) * o.foreign_price
	o.domestic -= domestic
	o.imported -= imported
	c.released = release
	c.sales = g.retail * f64(release) * 50 * c.yield
	if c.cash < 0 {c.cash *= 1.1}
	c.cash += c.sales
	return true
}

sell_wholesale :: proc(g: ^Game, i: int, barrels: int) -> bool {
	c := &g.co[i]
	if barrels < 0 || barrels > c.oil {return false}
	c.oil -= barrels
	c.cash += f64(barrels) * 50 * g.whole
	return true
}

smog_need :: proc(c: ^Company) -> int {return max(0, c.own[.Refinery] - c.smog)}

buy_smog :: proc(g: ^Game, i: int, units: int) -> bool {
	c := &g.co[i]
	if units < 0 || units > smog_need(c) {return false}
	c.smog += units
	c.cash -= f64(units) * g.offer.smog_price
	return true
}

MAX_YIELD :: 0.94

research_cost :: proc(c: ^Company) -> f64 {return max(1000, abs(c.cash) * 0.02)}

// Lines 1760 to 1840: two per cent of the cash; once enough has been spent, one try in three works.
do_research :: proc(g: ^Game, i: int) -> bool {
	c := &g.co[i]
	spend := research_cost(c)
	c.cash -= spend
	c.research += spend
	if c.yield > MAX_YIELD {return false}
	if c.research > f64(rnd(g, 32700) + 32000) && rnd(g, 3) == 3 {
		c.yield += f64(rnd(g, 5)) / 100
		return true
	}
	return false
}

invest :: proc(g: ^Game, i: int, what: Buy, n: int) -> bool {
	if n < 0 {return false}
	c := &g.co[i]
	c.own[what] += n
	c.cash -= COST[what] * f64(n)
	return true
}

// n shares, bought when plus and sold when minus.
trade_stock :: proc(g: ^Game, i: int, s: Stock, n: int) -> bool {
	c := &g.co[i]
	if c.shares[s] + n < 0 {return false}
	c.shares[s] += n
	c.cash -= f64(n) * g.price[s]
	return true
}

// ---- the end of a turn ----

Report :: struct {
	lost_smog:  int, // equipment failure
	epa:        bool, // came and fined
	epa_units:  int,
	fine:       f64,
	interest:   f64,
	crisis:     bool, // liquidation
	sold_stock: f64,
	sold_a:     int,
	sold_b:     int,
	bankrupt:   bool,
	baron:      bool,
}

end_turn :: proc(g: ^Game, i: int) -> (r: Report) {
	c := &g.co[i]
	// lines 9403 to 9416
	if c.smog > 0 {
		x := rnd(g, 20)
		if x >= 8 && x <= 14 {
			r.lost_smog = rnd(g, c.smog)
			c.smog -= r.lost_smog
		}
	}
	// lines 9980 to 10035
	need := smog_need(c)
	if need > 0 && f64(c.own[.Domestic_Lobby]) * 5000 <= f64(rnd(g, 32000) + rnd(g, 32000) + rnd(g, 32000) + 63000) {
		want := f64(c.own[.Refinery])
		limit: f64
		switch g.mood {
		case .Liberal:
			limit = want - f64(rnd(g, c.own[.Refinery])) + want / 2
		case .Conservative:
			limit = want * f64(rnd(g, 2) + 7) / 10
		case .Middle_Road:
			limit = want * f64(rnd(g, 3) + 3) / 10
		}
		if f64(c.smog) <= limit {
			r.epa = true
			r.epa_units = need
			r.fine = f64(rnd(g, 500) + 10000) * f64(need)
			c.cash -= r.fine + g.offer.smog_price * f64(need)
			c.smog += need
		}
	}
	// lines 9605 to 9703
	if c.cash < 0 {
		r.interest = -c.cash * 0.5
		c.cash *= 1.5
		debt := -c.cash
		if debt > 300000 || debt >= f64(rnd(g, 32700) + 149000) {
			r.crisis = true
			raised: f64
			for s in Stock {
				for c.shares[s] > 0 && raised < debt {
					k := min(100, c.shares[s])
					c.shares[s] -= k
					raised += f64(k) * g.price[s]
				}
			}
			r.sold_stock = raised
			for c.own[.Class_A] > 0 && raised < debt {c.own[.Class_A] -= 1; r.sold_a += 1; raised += COST[.Class_A]}
			for c.own[.Class_B] > 0 && raised < debt {c.own[.Class_B] -= 1; r.sold_b += 1; raised += COST[.Class_B]}
			if raised < debt {
				c.out = true
				r.bankrupt = true
				return
			}
			c.cash = 0 // the listing keeps no change
		}
	}
	r.baron = is_baron(g, i)
	return
}

Target :: enum {
	Cash,
	Refineries,
	Class_A,
	Class_B,
	Wells,
	Foreign_Lobby,
	Domestic_Lobby,
	Yield,
	Smog,
}

// Line 9936's targets: the figure that may do and the one that surely will (the board rolls between).
target :: proc(c: ^Company, t: Target) -> (have, least, sure: f64) {
	switch t {
	case .Cash:
		return c.cash, 10_000_000, 10_000_000
	case .Refineries:
		return f64(c.own[.Refinery]), 41, 61
	case .Class_A:
		return f64(c.own[.Class_A]), 16, 30
	case .Class_B:
		return f64(c.own[.Class_B]), 21, 40
	case .Wells:
		return f64(c.own[.Well]), 21, 40
	case .Foreign_Lobby:
		return f64(c.own[.Foreign_Lobby]) * 10000, 150000, 150000
	case .Domestic_Lobby:
		return f64(c.own[.Domestic_Lobby]) * 5000, 75000, 75000
	case .Yield:
		return c.yield * 100, 90, 90
	case .Smog:
		need := f64(c.own[.Refinery]) * 0.8
		return f64(c.smog), need, need
	}
	return
}

@(private)
is_baron :: proc(g: ^Game, i: int) -> bool {
	c := &g.co[i]
	for t in Target {
		have, least, sure := target(c, t)
		if sure > least {
			span := int(sure - least) + 1
			least += f64(rnd(g, span) - 1)
		}
		if have <= least + 1e-9 {return false}
	}
	return true
}

worth :: proc(g: ^Game, i: int) -> f64 {
	c := &g.co[i]
	if c.out {return 0}
	w := c.cash
	for s in Stock {w += f64(c.shares[s]) * g.price[s]}
	for b in ([]Buy{.Class_A, .Class_B, .Refinery, .Well}) {w += COST[b] * f64(c.own[b])}
	return w
}

// The richest company left, or -1.
richest :: proc(g: ^Game) -> int {
	best := -1
	for i in 0 ..< g.n {
		if g.co[i].out {continue}
		if best < 0 || worth(g, i) > worth(g, best) {best = i}
	}
	return best
}

left :: proc(g: ^Game) -> int {
	n := 0
	for c in g.co[:g.n] {if !c.out {n += 1}}
	return n
}

// ---- the computer's turn ----

// Buys what the pumps can sell at a profit. Shared with the page as the suggested order.
suggest_oil :: proc(g: ^Game, i: int) -> (domestic, imported, release: int) {
	c := &g.co[i]
	o := &g.offer
	per := g.retail * 50 * c.yield
	domestic = o.domestic // it always sells on for more than it costs
	if per * 1.0 > o.foreign_price {
		want := min(o.need, c.own[.Refinery] * 10000) - c.oil - domestic
		imported = clamp(want, 0, o.imported)
	}
	release = most_release(g, i, c.oil + domestic + imported)
	if per < g.whole * 50 {release = 0}
	return
}

// Everything between trade_oil and end_turn, for a computer company.
Style :: struct {
	speculate: f64, // the share of spare cash put in speculative stocks
	growth:    f64, // and in growth stocks
	smog:      f64, // how much of the smog need it buys
	build:     f64, // the share of spare cash it puts into the business
	tries:     int, // research a turn
}

STYLES := [Kind]Style {
	.Human      = {},
	.Cautious   = {0, 0, 1, 0.45, 3},
	.Tycoon     = {0, 0.2, 1, 0.9, 10},
	.Wildcatter = {0.35, 0.1, 0.7, 0.65, 8},
}

computer_turn :: proc(g: ^Game, i: int) {
	c := &g.co[i]
	st := STYLES[c.kind]
	// last time's shares are cash again
	for s in Stock {if c.shares[s] > 0 {trade_stock(g, i, s, -c.shares[s])}}
	d, f, r := suggest_oil(g, i)
	trade_oil(g, i, d, f, r)
	sell_wholesale(g, i, c.oil)
	buy_smog(g, i, clamp(int(f64(smog_need(c)) * st.smog + 0.5), 0, smog_need(c)))
	for _ in 0 ..< st.tries {
		if c.yield > MAX_YIELD || c.cash < 200000 {break}
		do_research(g, i)
	}
	floor := 100000.0 + 9000 * f64(c.own[.Refinery]) // against the E.P.A.
	floor += max(0, c.cash - floor) * (1 - st.build)
	late := g.term - g.half <= 3
	for c.cash - floor > 150000 {
		if late {break}
		barrels := f64(c.own[.Class_B]) * 924 + f64(c.own[.Class_A]) * 1450
		need := barrels * 3.6 / c.yield
		supply := need * 0.45 + f64(c.own[.Well]) * 10000
		what: Buy
		switch {
		case c.own[.Domestic_Lobby] < 16:
			what = .Domestic_Lobby
		case need > f64(c.own[.Refinery]) * 10000:
			what = .Refinery
		case supply < need * 0.95:
			what = .Well
		case c.own[.Class_B] < 41:
			what = .Class_B
		case c.own[.Class_A] < 31:
			what = .Class_A
		case c.own[.Refinery] < 62:
			what = .Refinery
		case c.own[.Well] < 41:
			what = .Well
		case c.own[.Foreign_Lobby] < 16:
			what = .Foreign_Lobby
		case:
			late = true
			continue
		}
		if c.cash - COST[what] < floor {break}
		invest(g, i, what, 1)
	}
	spare := c.cash - 100000 - 9000 * f64(c.own[.Refinery])
	if spare > 0 && g.half < g.term {
		put :: proc(g: ^Game, i: int, s: Stock, dollars: f64) {
			n := int(dollars / g.price[s] / 100) * 100
			if n > 0 {trade_stock(g, i, s, n)}
		}
		put(g, i, .Paknos, spare * st.speculate / 2)
		put(g, i, .JGM, spare * st.speculate / 2)
		put(g, i, .Colectro, spare * st.growth)
	}
}
