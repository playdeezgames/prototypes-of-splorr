package bridges

// International Bridge Contractors, after Phillip Case's program for the TRS-80 (SoftSide, April 1981).
// Hire crews, buy steel and stone, pay for research, and bid for bridges, from office manager to chairman.

// Money is 64 bits wide: int has only 32 in the browser, and a long bridge's sums do not fit.
Money :: i64

Kind :: enum {Pontoon, Beam, Truss, Arch, Cantilever, Suspension}

// The listing's figures: dollars for 100 feet, the longest in feet, crews and materials for 100 feet.
LIST := [Kind]Money{.Pontoon = 75000, .Beam = 210000, .Truss = 300000, .Arch = 345000, .Cantilever = 525000, .Suspension = 998000}
LONGEST := [Kind]int{.Pontoon = 5000, .Beam = 150, .Truss = 2000, .Arch = 2200, .Cantilever = 3500, .Suspension = 6000}
CREWS := [Kind]int{.Pontoon = 1, .Beam = 2, .Truss = 3, .Arch = 4, .Cantilever = 5, .Suspension = 6}
STUFF := [Kind]Money{.Pontoon = 50000, .Beam = 80000, .Truss = 150000, .Arch = 250000, .Cantilever = 340000, .Suspension = 500000}

MILLION :: 1000000
CREW_LOT, CREW_COST :: 5, MILLION
STUFF_LOT :: 2 * MILLION
STUDY_LOT :: 5 * MILLION

// Cash that earns each step up; the last is the chair.
RUNG := [7]Money{50 * MILLION, 100 * MILLION, 150 * MILLION, 200 * MILLION, 300 * MILLION, 400 * MILLION, 500 * MILLION}

Seat :: enum {Nobody, Player, Computer}

Firm :: struct {
	seat:   Seat,
	cash:   Money,
	crews:  int,
	stuff:  Money,
	study:  Money,
	cost:   [Kind]Money,
	rank:   int, // 0 to 7; 7 is the chairman
	turns:  int,
	bust:   bool,
	built:  [Kind]int,
}

Offer :: struct {
	kind:   Kind,
	feet:   int,
	lo, hi: int, // the client's sort: the price it will stand is 0.9 times one of these, times the list cost
	top:    Money, // the most it will pay; never shown
	asked:  bool, // it has let one bid pass and wants a better one
	gone:   bool,
}

Result :: enum {None, No_Crews, No_Stuff, Won, Again, Lost}

Game :: struct {
	firm:    [4]Firm,
	turn:    int,
	offer:   [2]Offer,
	news:    int, // an item of NEWS, or -1
	study:   int, // the kind research has made cheaper, or -1
	done:    bool, // a bridge was won, or both clients are gone
	profit:  Money,
	over:    bool,
	winner:  int,
	rng:     u64,
}

// The listing's amounts for its secretary's thirty reports: fourteen that cost, ten that pay, six that do neither.
NEWS := [30]Money {
	-1000000, -10000, -5000, -100000, -3000, -300000, -2000, -500, -1000, -50000, -1000000, -7000, -30000, -300000,
	0, 20000, 50000, 50000, 2000000, 1000000, 3000, 10000, 800000, 4000, 50000, 50000,
	0, 0, 0, 0,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, seat: [4]Seat, seed: u64) {
	g^ = {rng = seed | 1, winner = -1, turn = 3}
	for _ in 0 ..< 8 {random(g, 2)}
	for s, i in seat {g.firm[i] = {seat = s, cash = 40 * MILLION, cost = LIST}}
	next(g)
}

in_play :: proc(f: ^Firm) -> bool {return f.seat != .Nobody && !f.bust}

// The next firm's turn: the secretary's news, the laboratory, and two clients at the door.
next :: proc(g: ^Game) {
	left := 0
	for &f in g.firm {if in_play(&f) {left += 1}}
	if left == 0 {g.over = true; return}
	for {
		g.turn = (g.turn + 1) % 4
		if in_play(&g.firm[g.turn]) {break}
	}
	f := &g.firm[g.turn]
	f.turns += 1
	g.news, g.study, g.done, g.profit = -1, -1, false, 0
	if x := random(g, 40); x >= 10 {g.news = x - 10; f.cash += NEWS[g.news]}
	if f.study > Money(random(g, 30) + 1) * MILLION {
		k := Kind(random(g, 6))
		g.study = int(k)
		f.cost[k] = f.cost[k] * 3 / 4
		f.study -= Money(random(g, int(f.study / STUDY_LOT)) + 1) * STUDY_LOT
	}
	for &o, i in g.offer {
		for {
			o = {kind = Kind(random(g, 6))}
			if i == 0 || o.kind != g.offer[0].kind {break}
		}
		o.feet = max(LONGEST[o.kind] * (random(g, 91) + 10) / 100, 1)
		k := random(g, 11) + 2
		o.lo = clamp(k - random(g, 5), 2, 8)
		o.hi = o.lo + 4
		o.top = price(&o, 9 * k)
	}
}

// A price in tenths of the list cost.
price :: proc(o: ^Offer, tenths: int) -> Money {return LIST[o.kind] * Money(o.feet) / 100 * Money(tenths) / 10}
our_cost :: proc(f: ^Firm, o: ^Offer) -> Money {return f.cost[o.kind] * Money(o.feet) / 100}
need_crews :: proc(o: ^Offer) -> int {return (o.feet * CREWS[o.kind] + 99) / 100}
need_stuff :: proc(o: ^Offer) -> Money {return Money(o.feet) * STUFF[o.kind] / 100}

// What it costs to buy the crews and materials a job still wants, in the listing's lots.
short_of :: proc(f: ^Firm, o: ^Offer) -> (crews, stuff: int, dollars: Money) {
	crews = (max(need_crews(o) - f.crews, 0) + CREW_LOT - 1) / CREW_LOT
	stuff = int((max(need_stuff(o) - f.stuff, 0) + STUFF_LOT - 1) / STUFF_LOT)
	return crews, stuff, Money(crews) * CREW_COST + Money(stuff) * STUFF_LOT
}

hire :: proc(g: ^Game, lots := 1) {f := &g.firm[g.turn]; f.crews += lots * CREW_LOT; f.cash -= Money(lots) * CREW_COST}
buy :: proc(g: ^Game, lots := 1) {f := &g.firm[g.turn]; f.stuff += Money(lots) * STUFF_LOT; f.cash -= Money(lots) * STUFF_LOT}
research :: proc(g: ^Game) {f := &g.firm[g.turn]; f.study += STUDY_LOT; f.cash -= STUDY_LOT}

outfit :: proc(g: ^Game, i: int) {
	c, s, _ := short_of(&g.firm[g.turn], &g.offer[i])
	hire(g, c); buy(g, s)
}

bid :: proc(g: ^Game, i: int, dollars: Money) -> Result {
	f, o := &g.firm[g.turn], &g.offer[i]
	if g.done || o.gone {return .None}
	if f.crews < need_crews(o) {return .No_Crews}
	if f.stuff < need_stuff(o) {return .No_Stuff}
	if dollars > o.top {
		// New: a client who is nearly there asks once for a better price.
		if !o.asked && dollars * 4 <= o.top * 5 {o.asked = true; return .Again}
		o.gone = true
		g.done = g.offer[0].gone && g.offer[1].gone
		return .Lost
	}
	g.profit = dollars - our_cost(f, o)
	f.cash += g.profit
	f.stuff -= need_stuff(o)
	f.built[o.kind] += 1
	g.done = true
	return .Won
}

// The chance in 300 that the creditors will close a firm that ends its turn with this much cash.
ruin :: proc(cash: Money) -> int {
	if cash >= 0 {return 0}
	return int(clamp((-cash * 3 / 2 - 1) / MILLION, 0, 300))
}

Ending :: enum {Same, Promoted, Bust, Chairman}

// Debts grow by half a turn, and the bank's patience is anybody's guess. Cash brings promotion, one step a turn.
end_turn :: proc(g: ^Game) -> Ending {
	f := &g.firm[g.turn]
	if f.cash < 0 {
		odds := ruin(f.cash)
		f.cash = f.cash * 3 / 2
		if random(g, 300) < odds {f.bust = true; return .Bust}
	}
	if f.cash > RUNG[f.rank] {
		f.rank += 1
		if f.rank == 7 {g.over, g.winner = true, g.turn; return .Chairman}
		return .Promoted
	}
	return .Same
}

// ---- the computer ----

// The bid with the best return over every price this sort of client might stand, in tenths of the list cost.
best_bid :: proc(f: ^Firm, o: ^Offer) -> (tenths: int, worth: Money) {
	for k in o.lo ..= o.hi {
		w := (price(o, 9 * k) - our_cost(f, o)) * Money(o.hi - k + 1) / 5
		if w > worth {tenths, worth = 9 * k, w}
	}
	return
}

// Plays a whole turn but for the ending. What it did is in the game and in the result.
act :: proc(g: ^Game) -> (result: Result, which: int) {
	f := &g.firm[g.turn]
	which = -1
	best: Money
	for &o, i in g.offer {
		_, w := best_bid(f, &o)
		c, _, d := short_of(f, &o)
		gain := w - d + Money(c) * CREW_COST / 2 // crews stay for the next job
		if ruin(f.cash - d) > 60 {continue}
		if gain > best {best, which = gain, i}
	}
	if f.cash > 90 * MILLION && f.study < 10 * MILLION {research(g)}
	if which < 0 {return .None, -1}
	outfit(g, which)
	o := &g.offer[which]
	tenths, _ := best_bid(f, o)
	result = bid(g, which, price(o, tenths))
	if result == .Again {result = bid(g, which, price(o, tenths) * 4 / 5)}
	return
}
