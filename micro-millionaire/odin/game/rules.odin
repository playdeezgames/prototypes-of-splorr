// Micro Millionaire: a new take on "Micro Millionaire" by George Blank (SoftSide, June 1980).
//
// Run a software house from January 1980, a month at a time. Kept from the listing: the money you raise, the
// computer for $2,000, one to three programs offered a month with a hidden quality and a fair price, looking longer
// for a truer rating, bugs in half of them and the odds of finding one, the prices of tapes and manuals, staff,
// telephone lines, four magazines with a ceiling and a taste each, orders that come two months after an ad, the slow
// summer, the mailing list, rivals, the loan shark and the bank, and January's tax, after which you win or fail.
//
// Readings and changes: everything shown on the statement is paid (the listing forgets royalties, postage and new
// staff's equipment). Money taken peaks near a program's fair price; in the listing the lowest price always took the
// most. Tapes and manuals are ordered together. All of a month's orders are given in any order at one desk, ads
// stand until changed, and eight programs can be on sale. What cannot be shipped is half canceled, half kept
// waiting. A house whose debts pass what the shark will bear closes at once. The magazines are invented.
// Added: a shorter goal, $100,000.
//
// Pure rules: no platform imports.
package micro_millionaire

import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"

MAX_ON_SALE :: 8
MAX_NOTES :: 12

Goal :: enum {
	Comfortable,
	Millionaire,
}

TARGET := [Goal]int{.Comfortable = 100000, .Millionaire = 1000000}

Mag :: enum {
	Octet, // dear, well-made programs
	Inventive, // the middle
	Pennywise, // bargains
	Solder, // takes anything
}

CEILING := [Mag]int{.Octet = 20000, .Inventive = 10000, .Pennywise = 5000, .Solder = 15000}
PULL := [Mag]f64{.Octet = 1.3, .Inventive = 1.5, .Pennywise = 2, .Solder = 0.7}

Offer :: struct {
	first, last: int, // its name
	quality:     int, // 1 to 100, hidden
	fair:        int, // hidden
	rating:      int, // 0 not looked at
	worth:       int, // estimated fair price, 0 unknown
	looked:      int, // times
	open:        bool,
}

Program :: struct {
	first, last:     int,
	quality, fair:   int,
	rating, worth:   int, // as last seen, or the rival's price
	price:           int,
	pages:           int,
	standing:        int, // 100 at the start
	bugs:            int,
	clean:           int, // minutes tested since a bug was last seen
	stock:           int,
	ads:             [Mag]int, // dollars a month
	due:             [2]int, // orders to ship at the end of this month, and of the next
	shipped, orders: int, // last month
	returned:        int,
	total:           int,
}

What :: enum {
	Short, // too few copies: n orders canceled
	Staff, // too few hands: n orders canceled
	Letters, // n copies sent back because of bugs
	Rival, // a new product; n its price
	Shark,
	Bank,
	Tax, // n paid
	Slow, // summer
	Rush, // new year
}

Note :: struct {
	what:        What,
	first, last: int,
	n:           int,
}

Statement :: struct {
	sales, refunds, royalties, postage, payroll, rent, ads, mailing, living, interest, tax: int,
}

End :: enum {
	Going,
	Won,
	Closed, // debts
	Taxed_Out, // could not pay in January
}

Game :: struct {
	goal:    Goal,
	month:   int, // 0 is January 1980
	cash:    int,
	week:    int, // your own hours a week: 20, 40 or 60
	minutes: int, // left this month, yours and your programmers'
	spent:   int,
	takers:  int,
	coders:  int,
	fresh:   int, // programmers hired this month
	lines:   int,
	names:   int, // mailing list
	mailing: bool, // a catalog goes out this month
	mailed:  int, // months since the last one
	gear:    int, // equipment, as bought
	new_gear: int, // this year's, for the tax credit
	year0:   int, // worth at the last tax day
	taste:   [8]int,
	offers:  [dynamic; 3]Offer,
	list:    [dynamic; MAX_ON_SALE]Program,
	last:    Statement,
	notes:   [dynamic; MAX_NOTES]Note,
	end:     End,
	rng:     u64,
}

rand :: proc(g: ^Game) -> u64 {
	g.rng += 0x9E3779B97F4A7C15
	z := g.rng
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return z ~ (z >> 31)
}

// BASIC's RND: 1 to n.
rnd :: proc(g: ^Game, n: int) -> int {return n < 1 ? 1 : int(rand(g) % u64(n)) + 1}

FIRST := [?]string{"TURNIP", "LAUNDRY", "BADGER", "GOBLIN", "PAYROLL", "SOCK", "COMET", "RECIPE", "PARSNIP", "LEDGER", "MOOSE", "ZEPPELIN", "TROMBONE", "CASTLE", "INVOICE", "HAMSTER", "PIRATE", "BUDGET", "ORCHID", "PENGUIN"}
LAST := [?]string{"TYCOON", "PLANNER", "TUTOR", "FILER", "QUEST", "WIZARD", "SORTER", "PATROL", "CHASER", "DERBY", "MATE", "CALC", "TRACKER", "PANIC"}

begin :: proc(g: ^Game, goal: Goal, seed: u64) {
	g^ = {goal = goal, rng = seed, week = 40, mailed = 3}
	g.cash = (rnd(g, 10) + 5) * 1000 - 2000
	g.gear, g.new_gear = 2000, 2000
	g.year0 = g.cash + 2000
	for &v, i in g.taste {
		switch i {
		case 0: v = 20 + rnd(g, 20) // Octet: dearer than this
		case 1: v = 5 + rnd(g, 10) // Inventive: from
		case 2: v = 25 + rnd(g, 10) // to
		case 3: v = 8 + rnd(g, 10) // Pennywise: cheaper than this
		case: v = 10 + rnd(g, 25) // what the taste adds, in cents a dollar
		}
	}
	new_month(g)
}

new_month :: proc(g: ^Game) {
	g.fresh, g.spent, g.mailing = 0, 0, false
	g.minutes = time_of(g)
	clear(&g.offers)
	for _ in 0 ..< rnd(g, 3) {
		o := Offer{quality = rnd(g, 100), fair = rnd(g, 10) + rnd(g, 10) + rnd(g, 10), open = true}
		if rnd(g, 7) == 1 {o.fair *= 2}
		if o.quality < 60 {o.fair = max(o.fair * 2 / 5, 1)}
		again: for {
			o.first, o.last = rnd(g, len(FIRST)) - 1, rnd(g, len(LAST)) - 1
			for p in g.list {if p.first == o.first {continue again}}
			for p in g.offers {if p.first == o.first {continue again}}
			break
		}
		append(&g.offers, o)
	}
}

// Minutes for looking, testing and writing manuals. Half of your own hours go on running the shop, and staff want
// two hours each of the rest, a third of it at most.
time_of :: proc(g: ^Game) -> int {
	h := g.week * 2
	h -= min((g.takers + g.coders) * 2, h / 3)
	return h * 60 + (g.coders - g.fresh) * 150 * 60 + g.fresh * 60 * 60
}

set_week :: proc(g: ^Game, hours: int) -> bool {
	was := g.week
	g.week = clamp(hours, 20, 60)
	if time_of(g) < g.spent {
		g.week = was
		return false
	}
	g.minutes = time_of(g) - g.spent
	return true
}

use :: proc(g: ^Game, minutes: int) -> bool {
	if g.minutes < minutes {return false}
	g.minutes -= minutes
	g.spent += minutes
	return true
}

TAKER_GEAR :: 1000
CODER_GEAR :: 3000

hire :: proc(g: ^Game, coder: bool) -> bool {
	cost := coder ? CODER_GEAR : TAKER_GEAR
	if g.end != .Going || g.cash < cost || !use(g, coder ? 180 : 60) {return false}
	g.cash -= cost
	g.gear += cost
	g.new_gear += cost
	if coder {
		g.coders += 1
		g.fresh += 1
	} else {g.takers += 1}
	g.minutes = max(time_of(g) - g.spent, 0)
	return true
}

let_go :: proc(g: ^Game, coder: bool) -> bool {
	if coder ? g.coders == 0 : g.takers == 0 {return false}
	g_ := g^
	if coder {
		g.coders -= 1
		g.fresh = min(g.fresh, g.coders)
	} else {g.takers -= 1}
	if time_of(g) < g.spent {
		g^ = g_ // their time is spent already
		return false
	}
	g.minutes = time_of(g) - g.spent
	return true
}

set_lines :: proc(g: ^Game, n: int) {g.lines = clamp(n, 0, 5)}

SCREEN :: 30
TEST :: 120

// The first look at an offer takes half an hour, each later one two hours, and comes closer.
look :: proc(g: ^Game, i: int) -> bool {
	o := &g.offers[i]
	if g.end != .Going || !o.open || o.looked > 1 || !use(g, o.looked == 0 ? SCREEN : TEST) {return false}
	z := o.looked == 0 ? 20 : 8
	o.rating = clamp(o.quality + rnd(g, z) - rnd(g, z), 1, 100)
	if o.looked == 1 {
		s := max(o.fair / 4, 1)
		o.worth = max(o.fair + rnd(g, s) - rnd(g, s), 1)
	}
	o.looked += 1
	return true
}

turn_down :: proc(g: ^Game, i: int) {g.offers[i].open = false}

// A page of the manual takes half an hour to write.
publish :: proc(g: ^Game, i, price, pages: int) -> bool {
	o := &g.offers[i]
	if g.end != .Going || !o.open || len(g.list) == MAX_ON_SALE || price < 1 || !use(g, pages * 30) {return false}
	p := Program{first = o.first, last = o.last, quality = o.quality, fair = o.fair, rating = o.rating, worth = o.worth, price = price, pages = pages, standing = 100}
	if rnd(g, 2) == 1 {p.bugs = rnd(g, 7)}
	append(&g.list, p)
	o.open = false
	return true
}

Tick :: enum {
	Fine,
	Seen,
	Zapped,
}

SITTING :: 240 // minutes
TICK :: 12

// Four hours of testing, twelve minutes at a time.
debug :: proc(g: ^Game, i: int) -> (ticks: [SITTING / TICK]Tick, ok: bool) {
	p := &g.list[i]
	if g.end != .Going || !use(g, SITTING) {return}
	for &t in ticks {
		p.clean += TICK
		if p.bugs == 0 || rnd(g, 12 - p.bugs) > 1 {continue}
		p.clean = 0
		t = .Seen
		if rnd(g, 3) == 1 {
			t = .Zapped
			p.bugs -= 1
		}
	}
	return ticks, true
}

// Tapes and manuals; over $25 it is a disk.
copies_cost :: proc(p: Program, n: int) -> int {
	if n <= 0 {return 0}
	c := f64(max(n * 3 / 2, 50))
	if n > 100 {c = f64(n)}
	if n > 250 {c = f64(n) * 0.7}
	if n > 1000 {c = f64(n) * 0.35}
	if p.price > 25 {c *= 3}
	sheets := n * p.pages
	return int(math.ceil(c + f64(sheets) * (sheets > 5000 ? 0.015 : sheets > 1000 ? 0.03 : 0.05)))
}

copies :: proc(g: ^Game, i, n: int) -> bool {
	cost := copies_cost(g.list[i], n)
	if g.end != .Going || n <= 0 || cost > g.cash {return false}
	g.cash -= cost
	g.list[i].stock += n
	return true
}

set_price :: proc(g: ^Game, i, price: int) {g.list[i].price = clamp(price, 1, 99)}

set_ads :: proc(g: ^Game, i: int, m: Mag, dollars: int) {g.list[i].ads[m] = clamp(dollars, 0, 20000)}

ads_of :: proc(p: Program) -> (n: int) {
	for a in p.ads {n += a}
	return
}

all_ads :: proc(g: ^Game) -> (n: int) {
	for p in g.list {n += ads_of(p)}
	return
}

// Stock left over is sold for a quarter of its price.
drop :: proc(g: ^Game, i: int) {
	g.cash += g.list[i].stock * copies_cost(g.list[i], 1000) / 4000
	ordered_remove(&g.list, i)
}

MAIL_LEAST :: 1000

can_mail :: proc(g: ^Game) -> bool {return g.names >= MAIL_LEAST && len(g.list) > 0}

mail_cost :: proc(g: ^Game) -> int {return min(g.names, 20000) / 2}

set_mailing :: proc(g: ^Game, on: bool) {g.mailing = on && can_mail(g)}

payroll :: proc(g: ^Game) -> int {return g.takers * 160 * 5 + g.fresh * 75 * 9 + (g.coders - g.fresh) * 160 * 9}
rent :: proc(g: ^Game) -> int {return (g.takers + g.coders) * 320 + g.lines * 1000 + 150}
living :: proc(g: ^Game) -> int {return (g.week - 20) * 25}

// What the end of the month will cost before anything is sold.
to_pay :: proc(g: ^Game) -> int {return payroll(g) + rent(g) + living(g) + all_ads(g) + (g.mailing ? mail_cost(g) : 0)}

// Copies that you and your order takers can send out this month.
hands :: proc(g: ^Game) -> int {return min(g.minutes / 60, g.week * 2) * 20 + g.takers * 2000 + 20}

stock_worth :: proc(g: ^Game) -> (n: int) {
	for p in g.list {n += p.stock * p.price / 6}
	return
}

worth :: proc(g: ^Game) -> int {return g.cash + stock_worth(g)}

// 0 to 1: how near a price is to the one that takes the most money.
fit :: proc(price, fair: int) -> f64 {
	r := f64(price) / f64(max(fair, 1))
	return r * math.exp(1 - r)
}

note :: proc(g: ^Game, w: What, n := 0, p := Program{first = -1}) {
	if len(g.notes) < MAX_NOTES {append(&g.notes, Note{w, p.first, p.last, n})}
}

end_month :: proc(g: ^Game) {
	if g.end != .Going {return}
	clear(&g.notes)
	st := Statement{payroll = payroll(g), rent = rent(g), living = living(g), ads = all_ads(g), mailing = g.mailing ? mail_cost(g) : 0}
	season := g.month % 12
	if season == 6 {note(g, .Slow)}
	if season == 0 && g.month > 0 {note(g, .Rush)}

	// this month's orders go out
	wanted, able := 0, hands(g)
	for p in g.list {wanted += min(p.due[0], p.stock)}
	bugs := 0
	turned_away := 0
	for &p in g.list {
		p.orders = p.due[0]
		p.shipped = min(p.due[0], p.stock)
		if wanted > able {
			n := p.shipped * able / wanted
			turned_away += p.shipped - n
			p.shipped = n
			p.orders = min(p.orders, p.stock)
			p.due[0] = n + max(p.due[0] - p.stock, 0)
		}
		p.stock -= p.shipped
		p.total += p.shipped
		st.sales += p.shipped * p.price
		p.returned = 0
		if p.shipped > 3 {
			pc := rnd(g, 3 + 6 * p.bugs) - 1
			p.returned = p.shipped * pc / 100
			if pc > 3 {
				p.standing -= 1 + pc / 5
				note(g, .Letters, p.returned, p)
			}
			st.refunds += p.returned * p.price
		}
		short := p.due[0] - p.shipped
		p.due[0] = p.due[1] + short / 2
		if short > 1 {note(g, .Short, short - short / 2, p)}
		bugs += p.bugs
	}
	if turned_away > 0 {note(g, .Staff, turned_away)}
	st.royalties = (st.sales - st.refunds) / 5
	units := 0
	for p in g.list {units += p.shipped + p.returned}
	st.postage = units / 2

	// new orders, for two months on
	total: [Mag]int
	for p in g.list {for a, m in p.ads {total[m] += a}}
	spare := min(g.minutes / 60, g.week * 2) - 20
	for &p in g.list {
		core := f64(p.standing + p.pages) / 100 * f64(p.quality) / 100 * (0.6 + f64(p.fair) / 40) * fit(p.price, p.fair) * f64(RETURN) / 100
		money: f64
		for a, m in p.ads {
			if a == 0 {continue}
			like: f64
			switch m {
			case .Octet: if p.price > g.taste[0] && p.pages > 12 {like = f64(g.taste[4]) / 100}
			case .Inventive: if p.price > g.taste[1] && p.price < g.taste[2] {like = f64(g.taste[5]) / 100}
			case .Pennywise: if p.price < g.taste[3] {like = f64(g.taste[6]) / 100}
			case .Solder: if p.price < 5 || p.bugs > 4 || p.quality < 50 {like = f64(g.taste[7]) / 100}
			}
			money += f64(a) * min(1, f64(CEILING[m]) / f64(total[m])) * (PULL[m] * core + like)
		}
		if g.mailing {money += f64(mail_cost(g)) * MAIL_PULL * min(1, f64(g.mailed) / 3) * core / f64(len(g.list))}
		new := money * f64(90 + rnd(g, 20)) / 100 / f64(p.price)
		new += f64(p.shipped) / f64(3 + rnd(g, 10)) * f64(p.quality) / 100
		for _ in 0 ..< g.lines {new *= 1 + f64(5 + rnd(g, 10)) / 100}
		if season == 6 || season == 7 {new *= 0.9}
		if season < 2 {new *= 1.1}
		if spare > 0 && p.shipped > 22 {
			h := rnd(g, spare)
			new += f64(h)
			spare -= h / 2
		}
		p.due[1] = int(new)
		p.standing -= rnd(g, 5)
		if bugs > 1 {p.standing -= rnd(g, rnd(g, bugs)) - 1}
		if f := ads_of(p) / 1000; f > 0 {p.standing += rnd(g, f + 1)}
		p.standing = clamp(p.standing, 10, 120)
	}
	g.names += (total[.Octet] + total[.Inventive]) / 3
	g.mailed = g.mailing ? 1 : g.mailed + 1

	if n := rnd(g, 35); n <= len(g.list) {
		p := &g.list[n - 1]
		q := rnd(g, 50) + 75
		if q > p.quality {p.quality = max(p.quality - (q - p.quality), 40)}
		p.fair = max(min(p.fair, p.price) * (rnd(g, 2) == 1 ? 9 : 7) / 10, 1)
		p.worth = p.fair
		note(g, .Rival, p.fair, p^)
	}

	g.cash += st.sales - st.refunds - st.royalties - st.postage - st.payroll - st.rent - st.living - st.ads - st.mailing
	if g.cash < 0 {
		shark := stock_worth(g) < 50000
		st.interest = -g.cash * (shark ? 25 : 2) / 100
		g.cash -= st.interest
		note(g, shark ? .Shark : .Bank, st.interest)
	}
	if season == 11 {
		profit := worth(g) - g.year0
		st.tax = max(profit / 2 - g.new_gear / 10, 0)
		g.cash -= st.tax
		g.year0 = worth(g)
		g.new_gear = 0
		note(g, .Tax, st.tax)
		if g.cash + stock_worth(g) / 3 < 0 {g.end = .Taxed_Out} else if g.cash >= TARGET[g.goal] {g.end = .Won}
	}
	g.last = st
	owed := 0
	for p in g.list {owed += min(p.due[0], p.stock) * p.price}
	if g.end == .Going && g.cash + (stock_worth(g) + owed) / 2 < -5000 {g.end = .Closed}
	g.month += 1
	if g.end == .Going {new_month(g)}
}

MAIL_PULL :: 1.6
RETURN :: 240 // percent of what the listing's ads bring in, since here every cost is paid (chosen by simulation)

save :: proc(g: ^Game, allocator := context.allocator) -> string {
	b := strings.builder_make(allocator)
	put :: proc(b: ^strings.Builder, v: ..int) {for n in v {fmt.sbprintf(b, "%d ", n)}}
	put(&b, 1, int(g.goal), g.month, g.cash, g.week, g.minutes, g.spent, g.takers, g.coders, g.fresh, g.lines, g.names, int(g.mailing), g.mailed, g.gear, g.new_gear, g.year0, int(g.rng >> 1), len(g.offers), len(g.list))
	put(&b, ..g.taste[:])
	for o in g.offers {put(&b, o.first, o.last, o.quality, o.fair, o.rating, o.worth, o.looked, int(o.open))}
	for p in g.list {
		put(&b, p.first, p.last, p.quality, p.fair, p.rating, p.price, p.pages, p.standing, p.bugs, p.clean, p.stock, p.due[0], p.due[1], p.shipped, p.orders, p.returned, p.total, p.worth)
		for a in p.ads {put(&b, a)}
	}
	return strings.to_string(b)
}

HEAD :: 20 + 8
OFFER :: 8
PROGRAM :: 18 + 4

load :: proc(g: ^Game, s: string) -> bool {
	v: [dynamic; HEAD + 3 * OFFER + MAX_ON_SALE * PROGRAM]int
	rest := s
	for f in strings.split_iterator(&rest, " ") {
		if f == "" {continue}
		n, ok := strconv.parse_int(f, 10)
		if !ok || len(v) == cap(v) {return false}
		append(&v, n)
	}
	if len(v) < HEAD || v[0] != 1 || v[1] < 0 || v[1] > 1 || v[18] < 0 || v[18] > 3 || v[19] < 0 || v[19] > MAX_ON_SALE {return false}
	if len(v) != HEAD + v[18] * OFFER + v[19] * PROGRAM {return false}
	n: Game
	n.goal, n.month, n.cash, n.week, n.minutes, n.spent = Goal(v[1]), v[2], v[3], v[4], v[5], v[6]
	n.takers, n.coders, n.fresh, n.lines, n.names, n.mailing, n.mailed = v[7], v[8], v[9], v[10], v[11], v[12] != 0, v[13]
	n.gear, n.new_gear, n.year0, n.rng = v[14], v[15], v[16], u64(v[17]) << 1
	for i in 0 ..< 8 {n.taste[i] = v[20 + i]}
	named :: proc(a, b: int) -> bool {return a >= 0 && a < len(FIRST) && b >= 0 && b < len(LAST)}
	for i in 0 ..< v[18] {
		k := v[HEAD + i * OFFER:]
		if !named(k[0], k[1]) {return false}
		append(&n.offers, Offer{k[0], k[1], k[2], k[3], k[4], k[5], k[6], k[7] != 0})
	}
	for i in 0 ..< v[19] {
		k := v[HEAD + v[18] * OFFER + i * PROGRAM:]
		if !named(k[0], k[1]) || k[5] < 1 || k[8] < 0 || k[8] > 7 {return false}
		p := Program{first = k[0], last = k[1], quality = k[2], fair = k[3], rating = k[4], price = k[5], pages = k[6], standing = k[7], bugs = k[8], clean = k[9], stock = k[10], due = {k[11], k[12]}, shipped = k[13], orders = k[14], returned = k[15], total = k[16], worth = k[17]}
		for m in Mag {p.ads[m] = k[18 + int(m)]}
		append(&n.list, p)
	}
	g^ = n
	return true
}
