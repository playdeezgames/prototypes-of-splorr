package dairy_farming

// Dairy Farming, after Scott Tapley's program for the TRS-80 (SoftSide, May 1981). From the listing: half a million
// dollars and three farms, five breeds bought at an auction where a crowd drives up the bids, feed or free grass that
// runs out, milk at 90 cents to $1.25 a gallon and 75 cents for what the cooler cannot hold, land at $850 to $1,750
// an acre, and holdings that earn points every turn until there are 10,000.
// Changed: a turn is a month, not a day, so there are seasons to plan for; the breeds eat and give differently;
// buildings score by how full they are (an empty barn was the listing's best buy); hands are paid.

Breed :: enum u8 {Holstein, Swiss, Ayrshire, Guernsey, Jersey}
BASE := [Breed]int{.Holstein = 1500, .Swiss = 1400, .Ayrshire = 1325, .Guernsey = 1250, .Jersey = 1185}
MILK := [Breed]int{.Holstein = 90, .Swiss = 82, .Ayrshire = 75, .Guernsey = 67, .Jersey = 60} // tenths of a gallon a day
RICH := [Breed]int{.Holstein = 100, .Swiss = 101, .Ayrshire = 103, .Guernsey = 110, .Jersey = 118} // percent of the price
EATS := [Breed]int{.Holstein = 100, .Swiss = 94, .Ayrshire = 86, .Guernsey = 76, .Jersey = 66} // percent of a ration
SHARE := [Breed]int{.Holstein = 3, .Swiss = 4, .Ayrshire = 5, .Guernsey = 6, .Jersey = 7} // cows to a point

// Rations an acre of grass puts on each month, in hundredths, and what a ration of hay costs.
GROWS := [12]int{0, 0, 6, 18, 34, 38, 30, 26, 20, 10, 3, 0}
HAY := [12]int{92, 98, 100, 90, 74, 56, 50, 48, 54, 66, 78, 86}
SEASON := [12]int{112, 110, 106, 100, 94, 90, 92, 96, 102, 108, 112, 114} // the price of milk, in cents

BARN :: 25 // cows
COOLER :: 500 // gallons a day
SILO :: 90 // rations
COST_BARN :: 5000
COST_COOLER :: 4500
COST_SILO :: 6000
WAGE :: 30 // a cow a month, for the hired hands
LOT :: 10 // acres
GOALS := [2]int{4000, 10000} // a short game, and the listing's
LOAN :: 10000
SCRAP :: 1000 // what the dealer gives for a cow

// The bigger farms come with a herd and a second barn, so that each is worth a try (new here).
Farm :: struct {acres, price, cows, barns, hay: int}
FARMS := [3]Farm{{140, 439000, 36, 2, 80}, {115, 399000, 18, 1, 50}, {95, 369000, 0, 1, 0}}
PURSE :: 500000

Lot :: struct {
	head:  int,
	crowd: int,
	top:   int, // what somebody else will pay a head; kept secret
	bid:   int, // yours, the last one
	done:  bool,
	won:   bool,
}

Report :: struct {
	gallons, spilled: int, // a day; spilled is what the coolers could not hold
	milk, wages, interest: int,
	grass, hay: int, // rations eaten
	short:  int, // rations nobody had
	died:   int,
	points: int,
}

Game :: struct {
	month:  int, // since the first April
	farm:   int,
	cash:   int,
	debt:   int,
	acres:  int,
	cows:   [Breed]int,
	barns:  int,
	coolers: int,
	silos:  int,
	hay:    int,
	grass:  int, // hundredths of a ration, over the whole farm
	graze:  bool,
	points: int,
	goal:   int,
	lot:    [Breed]Lot,
	milk_price: int, // cents
	land_price: int,
	hay_price: int,
	rain:   int, // percent of the usual growth
	rate:   int, // percent a year
	last:   Report,
	won, lost: bool,
	rng:    u64,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, farm, goal: int, seed: u64) {
	f := FARMS[farm]
	g^ = {farm = farm, goal = goal, rng = seed | 1, acres = f.acres, cash = PURSE - f.price, barns = 1, coolers = 1, silos = 1, graze = true, rain = 100}
	for _ in 0 ..< 8 {random(g, 2)}
	g.grass = f.acres * 20
	g.cows[.Guernsey], g.barns, g.hay = f.cows, f.barns, f.hay
	prices(g)
}

// 0 for January; the first turn is April.
calendar :: proc(g: ^Game, ahead := 0) -> int {return (g.month + ahead + 3) % 12}
year :: proc(g: ^Game) -> int {return (g.month + 3) / 12 + 1}
count :: proc(g: ^Game) -> (n: int) {for c in g.cows {n += c}; return}
room :: proc(g: ^Game) -> int {return g.barns * BARN - count(g)}

prices :: proc(g: ^Game) {
	m := calendar(g)
	g.milk_price = clamp(SEASON[m] + random(g, 21) - 10, 90, 125)
	g.land_price = 850 + random(g, 901)
	g.hay_price = HAY[m] + random(g, 11) - 5
	g.rate = 6 + random(g, 13)
	for b in Breed {
		l := Lot{head = 3 + random(g, 10), crowd = 2 + random(g, 48)}
		l.top = BASE[b] + l.crowd * 14 + random(g, 300)
		l.bid = (BASE[b] + l.crowd * 14 + 150) / 25 * 25
		g.lot[b] = l
	}
}

// The chance in a hundred that a bid wins: the crowd is there to be counted, its mood is not.
chance :: proc(g: ^Game, b: Breed, bid: int) -> int {
	return clamp((bid - BASE[b] - g.lot[b].crowd * 14) * 100 / 300, 0, 100)
}

// One bid a breed a month. ok is false when it cannot be made at all.
offer :: proc(g: ^Game, b: Breed, bid: int) -> (ok: bool) {
	l := &g.lot[b]
	if l.done || bid * l.head > g.cash || l.head > room(g) {return false}
	l.done, l.bid = true, bid
	l.won = bid >= l.top
	if l.won {g.cows[b] += l.head; g.cash -= bid * l.head}
	return true
}

sell_cow :: proc(g: ^Game, b: Breed, n: int) -> bool {
	k := min(n, g.cows[b])
	g.cows[b] -= k
	g.cash += k * SCRAP
	return k > 0
}

buy_hay :: proc(g: ^Game, n: int) -> int {
	k := min(n, g.silos * SILO - g.hay, g.cash / g.hay_price)
	if k <= 0 {return 0}
	g.hay += k; g.cash -= k * g.hay_price
	return k
}

build :: proc(g: ^Game, what: ^int, cost: int) -> bool {
	if g.cash < cost {return false}
	what^ += 1; g.cash -= cost
	return true
}

buy_land :: proc(g: ^Game) -> bool {
	if g.cash < LOT * g.land_price {return false}
	g.acres += LOT; g.cash -= LOT * g.land_price
	return true
}
// The dealer keeps a tenth; the last 20 acres stay with the house.
land_pays :: proc(g: ^Game) -> int {return LOT * g.land_price * 9 / 10}
sell_land :: proc(g: ^Game) -> bool {
	if g.acres < LOT + 20 {return false}
	g.grass -= g.grass * LOT / g.acres
	g.acres -= LOT; g.cash += land_pays(g)
	return true
}

// What the bank will lend in all: half of what the farm is worth.
credit :: proc(g: ^Game) -> int {return (g.acres * 1200 + count(g) * SCRAP) / 2 / LOAN * LOAN}
borrow :: proc(g: ^Game) -> bool {
	if g.debt + LOAN > credit(g) {return false}
	g.debt += LOAN; g.cash += LOAN
	return true
}
repay :: proc(g: ^Game) -> bool {
	k := min(LOAN, g.debt, g.cash)
	if k <= 0 {return false}
	g.debt -= k; g.cash -= k
	return true
}

rations :: proc(g: ^Game) -> int {
	n := 0
	for b in Breed {n += g.cows[b] * EATS[b]}
	return (n + 99) / 100
}
gallons :: proc(g: ^Game) -> int {
	n := 0
	for b in Breed {n += g.cows[b] * MILK[b]}
	return n / 10
}

Points :: struct {cows, land, barns, coolers, silos, cash, debt: int} // all in hundredths

worth :: proc(g: ^Game) -> (p: Points) {
	for b in Breed {p.cows += g.cows[b] * 100 / SHARE[b]}
	p.land = g.acres * 20
	p.barns = min(count(g), g.barns * BARN) * 500 / BARN
	p.coolers = min(gallons(g), g.coolers * COOLER) * 200 / COOLER
	p.silos = g.hay * 500 / SILO
	p.cash = max(g.cash, 0) / 100
	p.debt = g.debt / 50
	return
}
total :: proc(p: Points) -> int {return max(p.cows + p.land + p.barns + p.coolers + p.silos + p.cash - p.debt, 0) / 100}

end_month :: proc(g: ^Game) {
	if g.won || g.lost {return}
	r: Report
	m := calendar(g)
	g.grass = min(g.grass + g.acres * GROWS[m] * g.rain / 100, g.acres * 60)
	need := rations(g)
	if g.graze {r.grass = min(need, g.grass / 100)}
	g.grass -= r.grass * 100
	r.hay = min(need - r.grass, g.hay)
	g.hay -= r.hay
	r.short = need - r.grass - r.hay
	if m >= 9 || m < 2 {g.grass = g.grass * 3 / 4} // what is left standing withers
	// hungry cows give less, and some die
	r.gallons = gallons(g)
	if need > 0 {r.gallons -= r.gallons * r.short / need * 7 / 10}
	if r.short > 0 {
		for _ in 0 ..< (r.short + 7) / 8 {
			k := random(g, max(count(g), 1))
			for b in Breed {
				if k < g.cows[b] {g.cows[b] -= 1; r.died += 1; break}
				k -= g.cows[b]
			}
		}
	}
	rich, all := 0, 0
	for b in Breed {rich += g.cows[b] * MILK[b] * RICH[b]; all += g.cows[b] * MILK[b]}
	r.spilled = max(r.gallons - g.coolers * COOLER, 0)
	kept := r.gallons - r.spilled
	if all > 0 {r.milk = kept * 30 * g.milk_price / 100 * (rich / all) / 100 + r.spilled * 30 * 3 / 4}
	r.wages = count(g) * WAGE + 400
	r.interest = g.debt * g.rate / 1200
	g.cash += r.milk - r.wages - r.interest
	for g.cash < 0 {g.cash += LOAN; g.debt += LOAN} // the listing's forced loan
	r.points = total(worth(g))
	g.points += r.points
	g.last = r
	if g.points >= g.goal {g.won = true}
	g.month += 1
	if g.debt > credit(g) + 3 * LOAN {g.lost = true}
	g.rain = 60 + random(g, 81)
	prices(g)
}

Rating :: enum {Hired_Hand, Farmer, Good_Farmer, Master, Legend}
PAR := [2][4]int{{28, 31, 35, 42}, {43, 47, 53, 65}}
rating :: proc(months, goal: int) -> Rating {
	p := PAR[goal == GOALS[0] ? 0 : 1]
	for m, i in p {if months <= m {return Rating(4 - i)}}
	return .Hired_Hand
}
