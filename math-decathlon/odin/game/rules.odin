package math_decathlon

// Math Decathlon, after Jon Voskuil's program for the Apple, printed in four parts (SoftSide, March to June 1981).
// Ten events of three problems each, ten points a problem, for one to four players who each choose a level.
// The ranges are the listing's, but for a few that could come out as nonsense. New here: guessing a number pays ten
// less one for every wrong guess, so that it is worth thirty like the rest, and speed math gives time enough to tap.

EVENTS :: 10
PROBLEMS :: 3

Event :: enum {Missing, Guess, Speed, Stars, Denominator, Magic, Clock, Mental, Penny, Binary}

Country :: enum {Britain, America, France, Scotland}

Player :: struct {
	country: Country,
	level:   int, // 0 to 2
	score:   [Event]int,
}

Step :: struct {
	op: u8, // '=' to begin with, then * - / +
	n:  int,
}

Problem :: struct {
	event:  Event,
	fields: int, // how many answers
	want:   [3]int,
	n:      [9]int, // the series, the square, or the fractions
	hole:   [3]int, // which are missing
	op:     u8,
	a, b:   int,
	count:  int, // fractions shown, or stars
	top:    int, // the highest the number may be, or the minutes in an hour
	h, m, later: int,
	step:   [9]Step,
	steps:  int,
	ask:    enum {To_Decimal, To_Binary, Add}, // binary
	limit:  f32, // seconds
	// guessing and pennies go back and forth
	tries:  int,
	last:   int, // the last guess
	hint:   int, // -1 too low, 1 too high
	left:   int, // pennies
	most:   int,
	mine:   int, // the computer's last take
}

Phase :: enum {Intro, Show, Ask, Told, Board, End}

Game :: struct {
	player: [4]Player,
	np:     int,
	event:  Event,
	who:    int,
	nth:    int, // problem, 0 to 2
	p:      Problem,
	phase:  Phase,
	t:      f32, // since the phase began
	right:  bool,
	points: int, // for the last problem
	answer: [3]int, // what was given
	only:   bool, // just the one event
	rng:    u64,
}

roll :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(max(n, 1)))
}

start :: proc(g: ^Game, players: []Player, seed: u64) {
	g^ = {rng = seed | 1, np = len(players)}
	for p, i in players {g.player[i] = p; g.player[i].score = {}}
	for _ in 0 ..< 8 {roll(g, 2)}
}

start_one :: proc(g: ^Game, players: []Player, event: Event, seed: u64) {
	start(g, players, seed)
	g.event, g.only = event, true
}

level :: proc(g: ^Game) -> int {return g.player[g.who].level}
total :: proc(p: ^Player) -> (n: int) {
	for s in p.score {n += s}
	return
}

@(private)
phase :: proc(g: ^Game, to: Phase) {g.phase, g.t = to, 0}

// On from whatever is on the screen, apart from a question.
next :: proc(g: ^Game) {
	switch g.phase {
	case .Intro:
		g.nth = 0
		deal(g)
	case .Show, .Ask, .End:
	case .Told:
		g.nth += 1
		if g.nth < PROBLEMS {deal(g); return}
		turn(g)
	case .Board:
		if g.only || g.event == max(Event) {phase(g, .End); return}
		g.event += Event(1)
		g.who = 0
		phase(g, .Intro)
	}
}

@(private)
turn :: proc(g: ^Game) {
	g.who += 1
	if g.who < g.np {phase(g, .Intro)} else {g.who = 0; phase(g, .Board)}
}

// Leaves the event out, for this player.
skip :: proc(g: ^Game) {if g.phase == .Intro {turn(g)}}

@(private)
deal :: proc(g: ^Game) {
	g.p = make_problem(g, g.event, level(g), g.nth)
	phase(g, g.event == .Stars || g.event == .Mental ? .Show : .Ask)
}

to_binary :: proc(n: int) -> (out: int) {
	// the digits of a binary number, as if they were decimal: five is 101
	place := 1
	for v := n; v > 0; v /= 2 {out += v % 2 * place; place *= 10}
	return
}

STEP_TIME :: proc(level: int) -> f32 {return 2.7 - 0.3 * f32(level)}
// How long each instruction stays up; they come faster and faster.
step_time :: proc(level, i: int) -> f32 {
	pace := [9]f32{1, 0.9, 0.83, 0.75, 0.67, 0.6, 0.53, 0.47, 0.42}
	return STEP_TIME(level) * pace[i]
}
STARS_TIME :: 2.2

make_problem :: proc(g: ^Game, event: Event, lv, nth: int) -> (p: Problem) {
	p.event, p.fields = event, 1
	s := p.n[:]
	switch event {
	case .Missing:
		kind := roll(g, 3) + lv * 3
		inc := 0
		hole := 5
		switch kind {
		case 0: s[0] = -roll(g, 10); inc = roll(g, 5) + 3; for i in 1 ..< 6 {s[i] = s[i - 1] - inc}
		case 1: s[0] = -roll(g, 10); for i in 1 ..< 6 {s[i] = s[i - 1] - i}
		case 2: s[0] = roll(g, 10); inc = roll(g, 5) + 3; for i in 1 ..< 6 {s[i] = s[i - 1] + inc}
		case 3: s[0] = roll(g, 15) + 5; inc = roll(g, 3) + 2; for i in 1 ..< 6 {s[i] = s[i - 1] + i * inc}; hole = roll(g, 6)
		case 4: s[0] = roll(g, 9) + 1; for i in 1 ..< 6 {s[i] = s[i - 1] * 2}; hole = roll(g, 5) + 1
		case 5: s[0] = roll(g, 9) + 1; for i in 1 ..< 6 {s[i] = s[i - 1] * -2}; hole = roll(g, 5) + 1
		case 6: s[0] = roll(g, 9) + 1; inc = roll(g, 5) + 3; for i in 1 ..< 6 {inc = -inc - 1; s[i] = s[i - 1] + inc}; hole = roll(g, 5) + 1
		case 7: s[0] = roll(g, 4) + 1; for i in 1 ..< 6 {s[i] = s[i - 1] * i}; hole = roll(g, 6)
		case 8: s[0] = -roll(g, 30) - 9; inc = roll(g, 3) + 3; for i in 1 ..< 6 {s[i] = s[i - 1] + i * inc}; hole = roll(g, 5) + 1
		}
		p.hole[0], p.want[0] = hole, s[hole]
	case .Guess:
		tops := [3]int{10, 30, 100}
		p.top = tops[lv]
		p.want[0] = 1 + roll(g, p.top)
	case .Speed:
		tops := [3]int{10, 31, 100}
		switch nth {
		case 0: p.op, p.a, p.b = '+', roll(g, tops[lv]) + 1, roll(g, tops[lv]) + 1; p.want[0] = p.a + p.b
		case 1: p.op, p.a = '-', roll(g, tops[lv]) + 5; p.b = 1 + roll(g, p.a); p.want[0] = p.a - p.b
		case: p.op, p.a, p.b = 'x', roll(g, 10 * (lv + 1)) + 1, roll(g, 7) + 3; p.want[0] = p.a * p.b
		}
		p.limit = 13 - f32(lv)
	case .Stars:
		// the listing's chance that any spot of the sky has a star in it
		share := f32(roll(g, 1000)) / 1000 * 0.09 * f32(lv + 1) + 0.03 + 0.02 * f32(lv)
		p.count = int(share * 959)
		p.want[0] = p.count
	case .Denominator:
		p.count = lv == 0 ? 2 : 3
		s[0] = roll(g, 4 + lv * 3) + 3
		for {s[1] = roll(g, 4 + lv * 3) + 3; if s[1] != s[0] {break}}
		for p.count == 3 {s[2] = roll(g, 4) + 2; if s[2] != s[0] && s[2] != s[1] {break}}
		for n := 2;; n += 1 {
			if n % s[0] == 0 && n % s[1] == 0 && (p.count == 2 || n % s[2] == 0) {p.want[0] = n; break}
		}
	case .Magic:
		a, b := roll(g, 17 * (lv + 1)) + 1, roll(g, 4 * (lv + 1)) + 1
		c := b
		for c == b {c = roll(g, 3 * (lv * lv + 1)) + 1}
		p.n = {a - b, a + b - c, a + c, a + b + c, a, a - b - c, a - c, a - b + c, a + b}
		p.fields = lv + 1
		for i in 0 ..< p.fields {
			again: for {
				p.hole[i] = roll(g, 9)
				for j in 0 ..< i {if p.hole[j] == p.hole[i] {continue again}}
				break
			}
		}
		// asked for in the order they stand in
		for i in 0 ..< p.fields {for j in i + 1 ..< p.fields {if p.hole[j] < p.hole[i] {p.hole[i], p.hole[j] = p.hole[j], p.hole[i]}}}
		for i in 0 ..< p.fields {p.want[i] = p.n[p.hole[i]]}
	case .Clock:
		p.fields = 2
		p.top = lv == 0 ? 50 : lv == 1 ? (2 + roll(g, 8)) * 10 : (4 + roll(g, 17)) * 5
		if p.top == 60 {p.top = 70} // an ordinary hour is no problem
		p.h, p.m = 1 + roll(g, 8 + lv * 2), roll(g, p.top)
		p.later = (roll(g, 10) + p.top - p.m) * (lv + 1)
		h, m := p.h + (p.m + p.later) / p.top, (p.m + p.later) % p.top
		p.want = {(h - 1) % 12 + 1, m, 0}
	case .Mental:
		p.step[0] = {'=', roll(g, 7) + 3}
		p.step[1] = {'*', (roll(g, 3) + 2) * 2}
		p.step[2] = {'-', (roll(g, 4) + 2) * 2}
		p.step[3] = {'/', 2}
		p.step[4] = {'+', roll(g, 10) + 5}
		p.step[5] = {'*', roll(g, 2) + 2}
		p.step[6] = {'+', roll(g, 8) + 5}
		p.step[7] = {'-', roll(g, 10) + 3}
		p.step[8] = {'*', 2}
		p.steps = 5 + 2 * lv
		p.want[0] = work(&p)
	case .Penny:
		p.left, p.most = 23, 3
		for lv > 0 {
			p.left = 20 + roll(g, 10)
			if lv == 2 {p.most = 3 + roll(g, 4)}
			if p.left % (p.most + 1) != 1 {break} // else you could not win
		}
	case .Binary:
		n := 4 << uint(lv) + 0
		v := roll(g, 12 << uint(lv)) + n
		p.ask = nth == 1 ? .To_Binary : nth == 0 || lv == 0 ? .To_Decimal : .Add
		switch p.ask {
		case .To_Decimal: p.a = to_binary(v); p.want[0] = v
		case .To_Binary: p.a = v; p.want[0] = to_binary(v)
		case .Add:
			x, y := roll(g, 12 * lv) + 4 * lv, roll(g, 12 * lv) + 4 * lv
			p.a, p.b, p.want[0] = to_binary(x), to_binary(y), to_binary(x + y)
		}
	}
	return
}

work :: proc(p: ^Problem) -> (v: int) {
	for s in p.step[:p.steps] {
		switch s.op {
		case '=': v = s.n
		case '*': v *= s.n
		case '-': v -= s.n
		case '/': v /= s.n
		case '+': v += s.n
		}
	}
	return
}

// Which instruction of mental math is up, or -1 when they are done.
showing :: proc(g: ^Game) -> int {
	at := f32(0)
	for i in 0 ..< g.p.steps {
		at += step_time(level(g), i)
		if g.t < at {return i}
	}
	return -1
}

// Returns true when something changed by itself: the sky went dark, or time ran out.
tick :: proc(g: ^Game, dt: f32) -> bool {
	g.t += dt
	#partial switch g.phase {
	case .Show:
		done := g.event == .Stars ? g.t > STARS_TIME : showing(g) < 0
		if done {phase(g, .Ask); return true}
	case .Ask:
		if g.p.limit > 0 && g.t > g.p.limit {tell(g, false, 0); return true}
	}
	return false
}

@(private)
tell :: proc(g: ^Game, right: bool, points: int) {
	g.right, g.points = right, points
	g.player[g.who].score[g.event] += points
	phase(g, .Told)
}

// An answer. Returns false when it is no answer at all, such as too many pennies.
submit :: proc(g: ^Game, v: [3]int) -> bool {
	if g.phase != .Ask {return false}
	g.answer = v
	p := &g.p
	right := true
	for i in 0 ..< p.fields {right &= v[i] == p.want[i]}
	#partial switch p.event {
	case .Guess:
		if v[0] < 1 || v[0] > p.top {return false}
		p.tries += 1
		p.last = v[0]
		p.hint = v[0] < p.want[0] ? -1 : v[0] > p.want[0] ? 1 : 0
		if right {tell(g, true, 11 - p.tries)} else if p.tries == 10 {tell(g, false, 0)}
	case .Speed: tell(g, right, right ? 10 - int(10 * g.t / p.limit) : 0)
	case .Stars: tell(g, right, max(10 - 20 * abs(v[0] - p.count) / p.count, 0))
	case .Penny:
		if v[0] < 1 || v[0] > p.most || v[0] > p.left {return false}
		p.left -= v[0]
		if p.left < 1 {tell(g, false, 0); return true} // took the last one
		if p.left == 1 {tell(g, true, 10); return true}
		p.mine = reply(g)
		p.left -= p.mine
		if p.left <= 1 {tell(g, p.left < 1, p.left < 1 ? 10 : 0)}
	case: tell(g, right, right ? 10 : 0)
	}
	return true
}

// Leaves one more than a multiple of (most + 1) when it can, but for a slip now and then.
@(private)
reply :: proc(g: ^Game) -> int {
	p := &g.p
	n := (p.left - 1) % (p.most + 1)
	slips := [3]int{40, 20, 13}
	if n == 0 || p.left >= p.most * 2 && roll(g, 100) < slips[level(g)] {n = 1 + roll(g, p.most)}
	return min(n, p.left - 1)
}

// Who won an event, or the whole; -1 for a tie.
winner :: proc(g: ^Game, whole := false) -> int {
	best, who := 0, -1
	for &p, i in g.player[:g.np] {
		s := whole ? total(&p) : p.score[g.event]
		if s > best {best, who = s, i} else if s == best {who = -1}
	}
	return who
}
