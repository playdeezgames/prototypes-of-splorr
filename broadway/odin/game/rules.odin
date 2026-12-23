package game

// Broadway, after Robert Saturn's listing (SoftSide, March 1980): raise a million dollars, hire a
// company, choose a theatre and designs, rehearse for five weeks, take what the critics say, then set
// the advertising and the ticket price each week until you post the closing notice.
//
// The figures are the listing's DATA and sums; line numbers are given where they come from. Changed
// or added, and marked where they are: whom to ask for money, going on with less than the million, a
// tip or two about the people for hire, saying no to the director, and a public that tires faster as
// the years go by (as printed a show could run for ever).

NEED :: 1_000_000
ENOUGH :: 600_000 // added: with this much after eight asks you may go on
ASKS :: 8
TIPS :: 4
MAX_AD :: 60_000
AD_STEP :: 10_000

// The box office, tuned by the simulations in rules_test.odin. As printed (60, 1 and 2) hardly a show ever
// paid its investors back, while the few that got away on advertising made twenty-five times their money.
FULL :: 36.0 // pull times points that fills the house
FADE :: 0.85 // of last week's advertising that is still remembered
AGE :: 0.5 // points lost every third week, and one more for every half year

Part :: struct {
	name: string,
	fee:  [3]int, // once
	week: [3]int,
	q:    [3]f32, // quality
}

JOBS :: 12
// Lines 2600 to 2760: twelve people, then five designs.
PARTS := [17]Part {
	{"DIRECTOR", {15000, 7500, 2500}, {500, 250, 100}, {10, 1, .25}},
	{"MALE STAR", {0, 0, 0}, {20000, 10000, 2500}, {10, 1, .5}},
	{"FEMALE STAR", {0, 0, 0}, {16000, 8000, 2000}, {7, 1, .75}},
	{"SET DESIGNER", {10000, 5000, 1500}, {300, 200, 50}, {3, 1, .85}},
	{"COSTUME DESIGNER", {10000, 5000, 1500}, {300, 200, 50}, {2, 1, .9}},
	{"LIGHTING DESIGNER", {8000, 4000, 1000}, {300, 200, 50}, {1.5, 1, .8}},
	{"SOUND DESIGNER", {4000, 2000, 750}, {200, 100, 25}, {2, 1, .75}},
	{"CHOREOGRAPHER", {10000, 6000, 2000}, {300, 150, 75}, {3, 1, .7}},
	{"COMPOSER", {20000, 10000, 5000}, {800, 400, 150}, {8, 1, .7}},
	{"LYRICIST", {15000, 7500, 3000}, {600, 300, 150}, {7, 1, .8}},
	{"BOOK AUTHOR", {15000, 7500, 3000}, {600, 300, 150}, {7, 1, .8}},
	{"ARRANGER", {8000, 5000, 1500}, {600, 400, 100}, {4, 1, .85}},
	{"SETS", {150000, 75000, 50000}, {200, 100, 75}, {2, 1, .75}},
	{"LIGHTS", {3000, 1500, 1000}, {750, 500, 200}, {2, 1, .75}},
	{"COSTUMES", {100000, 50000, 15000}, {2000, 1000, 250}, {2, 1, .75}},
	{"SOUND", {3000, 1500, 1000}, {1000, 500, 200}, {2, 1, .75}},
	{"PROPS", {40000, 20000, 5000}, {1000, 500, 150}, {1.75, 1, .9}},
}

Theatre :: struct {
	seats, staff: int,
	rent:         f32, // of the gross
}
THEATRES := [3]Theatre{{1400, 19000, .22}, {1500, 20000, .25}, {1600, 21000, .28}} // lines 1110 to 1130
PAYROLL :: 37_950 // line 780, though its own figures come to 37,750
OPENING :: 85_500 // lines 1330 and 1340
SHOWS_A_WEEK :: 8

Backer :: enum {
	Friend, // added: a little, for certain
	Patron, // the listing's roll
	Angel, // added: a great deal, or a door in the face
}

Tip :: struct {
	part, pick: int,
	good:       bool,
}

Event :: enum {
	None,
	Star_Sick,
	Union_Rise,
	Star_Rise,
	Tonys,
	Press_Agent,
	Critics_Prize,
	Snow,
	Paper_Strike,
	Crime,
	Conventions,
	Good_Word,
	Bad_Word,
}

// Box office points (lines 2240 to 2350); the two pay rises are 3 per cent of the payroll.
EVENT_POINTS := [Event]f32 {
	.None = 0, .Star_Sick = -2, .Union_Rise = 0, .Star_Rise = 0, .Tonys = 2, .Press_Agent = 1, .Critics_Prize = 1,
	.Snow = -1, .Paper_Strike = -1, .Crime = -1, .Conventions = 1, .Good_Word = 1, .Bad_Word = -1,
}

Stage :: enum {
	Money,
	Hiring,
	Rehearsal, // the five weeks
	Extra, // the director wants another
	Reviews,
	Running,
	Closed,
	Bust,
}

Week :: struct {
	n, tickets, gross, costs, net, ad, paid: int,
	event:                                   Event,
}

Show :: struct {
	stage:    Stage,
	track:    int, // your record, 1 to 100
	asked:    int,
	raised:   int, // what the investors put in
	money:    int, // the front money left
	picks:    [17]int, // 0 to 2
	theatre:  int,
	tips:     [TIPS]Tip,
	rehearsed: int, // weeks
	refused:  bool,
	payroll:  int, // each week
	cast_q, look_q, pull: f32, // IT, IU and IX
	reviews:  [5]int, // 1 to 5
	points:   f32, // P9, the box office
	hype:     f32, // points bought with advertising
	price:    int,
	profit:   int, // SD, not yet shared out
	shared:   int, // SF
	week:     Week, // the last one
	most:     int, // tickets in the best week
	rng:      u64,
}

next :: proc(s: ^Show, n: int) -> int {
	s.rng ~= s.rng << 13
	s.rng ~= s.rng >> 7
	s.rng ~= s.rng << 17
	return int((s.rng >> 20) % u64(n))
}

start :: proc(s: ^Show, track: int, seed: u64) {
	s^ = {track = clamp(track, 1, 100), price = 16, rng = seed | 1}
	for _ in 0 ..< 6 {next(s, 2)}
	for &p in s.picks {p = 1}
	s.theatre = 1
	for i in 0 ..< TIPS {
		pick: for {
			t := Tip{part = next(s, JOBS), good = i % 2 == 0}
			t.pick = t.good ? 1 + next(s, 2) : 0
			for k in 0 ..< i {if s.tips[k].part == t.part {continue pick}}
			s.tips[i] = t
			break
		}
	}
}

// ---- money (lines 350 to 710) ----

ask :: proc(s: ^Show, who: Backer) -> (got: int) {
	if s.stage != .Money || s.asked == ASKS {return 0}
	s.asked += 1
	switch who {
	case .Friend:
		got = (6 + next(s, 7)) * 10_000
	case .Patron:
		// line 400: RND(25) times the track record; under 2 is a no
		roll := (1 + next(s, 25)) * s.track
		if roll >= 100 {got = roll * 200}
	case .Angel:
		if next(s, 100) < 20 + s.track / 4 {got = (30 + next(s, 21)) * 10_000}
	}
	s.money += got
	return
}

raised_enough :: proc(s: ^Show) -> bool {return s.money >= NEED || s.asked == ASKS && s.money >= ENOUGH}

// Your general manager steals the extra (line 660).
stop_asking :: proc(s: ^Show) -> (stolen: int) {
	if s.stage != .Money {return}
	if !raised_enough(s) {
		if s.asked == ASKS {s.stage = .Bust}
		return
	}
	stolen = max(s.money - NEED, 0)
	s.money -= stolen
	s.raised = s.money
	s.stage = .Hiring
	return
}

// ---- the company ----

tip_on :: proc(s: ^Show, part, pick: int) -> (good, any: bool) {
	for t in s.tips {if t.part == part && t.pick == pick {return t.good, true}}
	return
}

// A tipped name is one grade better than the fee, or worse.
quality :: proc(s: ^Show, part, pick: int) -> f32 {
	good, any := tip_on(s, part, pick)
	if !any {return PARTS[part].q[pick]}
	return PARTS[part].q[good ? pick - 1 : pick + 1]
}

Bill :: struct {
	fees, rehearsal_week, playing_week: int,
	left: int, // after five weeks and everything that is paid before opening
}

bill :: proc(s: ^Show) -> (b: Bill) {
	b.fees = OPENING
	b.rehearsal_week = PAYROLL
	tech := 0
	for p, i in PARTS {
		b.fees += p.fee[s.picks[i]]
		if i < JOBS {b.rehearsal_week += p.week[s.picks[i]]} else {tech += p.week[s.picks[i]]}
	}
	b.playing_week = b.rehearsal_week + tech + THEATRES[s.theatre].staff
	b.left = s.money - b.fees - 5 * b.rehearsal_week
	return
}

sign :: proc(s: ^Show) {
	if s.stage != .Hiring {return}
	it, iu: f32 = 1, 1
	for i in 0 ..< len(PARTS) {
		if i < JOBS {it *= quality(s, i, s.picks[i])} else {iu *= quality(s, i, s.picks[i])}
	}
	it /= 1000
	// lines 990 to 1040 and 1300 to 1320
	switch {
	case it > 500:
		s.cast_q = 2
	case it > 200:
		s.cast_q = 1.5
	case it > 70:
		s.cast_q = 1.1
	case it < .1:
		s.cast_q = .5
	case it < 1:
		s.cast_q = .75
	case:
		s.cast_q = 1
	}
	s.look_q = iu > 7 ? 2 : iu > 1 ? 1.5 : iu < 1 ? .8 : 1
	s.payroll = bill(s).rehearsal_week
	s.stage = .Rehearsal
}

@(private)
spend :: proc(s: ^Show, n: int) -> bool {
	s.money -= n
	if s.money < 0 {s.stage = .Bust}
	return s.money >= 0
}

rehearse :: proc(s: ^Show) {
	if s.stage != .Rehearsal {return}
	s.rehearsed += 1
	if !spend(s, s.payroll) {return}
	if s.rehearsed == 5 {
		if !spend(s, bill(s).fees) {return}
		want_more(s)
	}
}

@(private)
want_more :: proc(s: ^Show) {
	if next(s, 10) < 5 {s.stage = .Extra} else {open(s)} // line 1460
}

// Lines 1450 to 1520; as printed the director always has his way.
answer :: proc(s: ^Show, yes: bool) {
	if s.stage != .Extra {return}
	if !yes {
		s.refused = true
		open(s)
		return
	}
	s.rehearsed += 1
	if spend(s, s.payroll) {want_more(s)}
}

// Opening night and the critics (lines 1540 to 2020 and 2830).
@(private)
open :: proc(s: ^Show) {
	b := bill(s)
	s.payroll = b.playing_week
	iv := s.cast_q * s.cast_q + s.look_q
	s.pull = iv > 5 ? 2 : iv > 3 ? 1.5 : iv > 2 ? 1.25 : iv > 1 ? 1.1 : 1
	for &r in s.reviews {
		r = clamp(int(f32(1 + next(s, 10)) * iv / 9), 1, 5)
		if s.refused {r = max(r - 1, 1)} // an unready show
		s.points += f32(r)
	}
	s.stage = .Reviews
}

// ---- the run ----

seats :: proc(s: ^Show) -> int {return THEATRES[s.theatre].seats * SHOWS_A_WEEK}

// Line 2410, with the points held at 1 only for the sale (as printed, a price put up until nobody came
// and then down again filled the house).
tickets :: proc(s: ^Show) -> int {
	return min(int(s.pull * max(s.points + s.hype, 1) / FULL * f32(seats(s))), seats(s))
}

// Lines 2900 to 2960: two points for each dollar.
set_price :: proc(s: ^Show, price: int) {
	if s.stage != .Running && s.stage != .Reviews {return}
	p := clamp(price, 1, 60)
	s.points -= f32(p - s.price) * 2
	s.price = p
}

can_spend :: proc(s: ^Show) -> int {return max(min(s.money + s.profit, MAX_AD), 0)}

play_week :: proc(s: ^Show, ad: int) {
	if s.stage == .Reviews {s.stage = .Running}
	if s.stage != .Running {return}
	w := Week{n = s.week.n + 1, ad = clamp(ad, 0, can_spend(s))}
	// the show ages (lines 2140 to 2160, the first softened: see AGE)
	if w.n % 3 == 0 {s.points -= AGE + f32(w.n / 26)}
	if w.n % 10 == 0 {s.points -= 2}
	if w.n % 18 == 0 {s.points -= 2}
	if w.n % 13 == 0 && s.profit > 0 { // line 2980
		w.paid = s.profit * 9 / 10
		s.profit -= w.paid
		s.shared += w.paid
	}
	s.hype = s.hype * FADE + f32(w.ad) / 10_000
	if next(s, 10) >= 6 {
		w.event = Event(1 + next(s, 12))
		s.points += EVENT_POINTS[w.event]
		if w.event == .Union_Rise || w.event == .Star_Rise {s.payroll = s.payroll * 103 / 100}
	}
	s.points = max(s.points, -40)
	w.tickets = tickets(s)
	w.gross = w.tickets * s.price
	w.costs = s.payroll + int(f32(w.gross) * THEATRES[s.theatre].rent) + w.ad
	w.net = w.gross - w.costs
	s.profit += w.net
	if s.profit < 0 {
		s.money += s.profit
		s.profit = 0
	}
	s.most = max(s.most, w.tickets)
	s.week = w
	if s.money < 0 {s.stage = .Bust}
}

close :: proc(s: ^Show) {
	if s.stage == .Running || s.stage == .Reviews {s.stage = .Closed}
}

// What the investors have had back, and what that is on their money (lines 3150 and 3160).
paid_back :: proc(s: ^Show) -> int {return s.stage == .Bust ? s.shared : s.profit + s.shared + s.money}

percent :: proc(s: ^Show) -> int {
	if s.raised == 0 {return 0}
	return int((f32(paid_back(s)) - f32(s.raised)) * 100 / f32(s.raised))
}

// Added: your record goes with you to the next show.
new_track :: proc(s: ^Show) -> int {
	mark := s.raised == 0 ? s.track - 5 : clamp(50 + percent(s) / 2, 5, 100)
	return clamp((s.track + mark) / 2, 20, 100)
}
