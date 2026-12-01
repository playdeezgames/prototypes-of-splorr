package mathdrill

// Math Drill. After "Math Drill" (Math Flash Card Drill) by D. L. Brown (SoftSide, May 1979;
// dated March 24, 1979). From the listing: flash cards for addition and subtraction (numbers to
// 99, a subtraction never below zero), multiplication (to 12 times 12) and division (a product of
// two numbers to 12, divided by one of them). The answer is typed left to right without ENTER,
// each digit within the time limit (1 to 20 seconds); a slow digit is "YOU TOOK TOO LONG" and a
// wrong answer "SORRY, THAT'S NOT CORRECT", and either shows the right answer to study. The cards
// keep coming until 25 are right, then the score is given as a percentage ("VERY GOOD"); after 50
// cards without 25 right, "YOU SHOULD STUDY MORE". The time limit and the kind of problem can be
// changed between cards.
// New here (gamified): points for every right answer (10, plus up to 10 for speed, plus a streak
// bonus of 2 a card in a row, at most 10); a mixed deck; two players taking cards in turn, each
// with a time limit of their own (the article suggests the time limit as a handicap for a friendly
// contest), first to 25 right winning, the second player getting a last card to draw level, points
// breaking a tie.
// Pure rules: no platform imports.

TARGET :: 25
GIVE_UP :: 50
MIN_LIMIT :: 1
MAX_LIMIT :: 20

Op :: enum {
	Add,
	Subtract,
	Multiply,
	Divide,
	Mixed,
}

OP_NAMES := [Op]string{.Add = "ADDITION", .Subtract = "SUBTRACTION", .Multiply = "MULTIPLICATION", .Divide = "DIVISION", .Mixed = "MIXED"}
OP_SHORT := [Op]string{.Add = "ADD", .Subtract = "SUBTRACT", .Multiply = "MULTIPLY", .Divide = "DIVIDE", .Mixed = "MIXED"}
OP_SIGNS := [Op]u8{.Add = '+', .Subtract = '-', .Multiply = 'X', .Divide = '/', .Mixed = '?'}

Card :: struct {
	op:     Op, // never Mixed
	a, b:   int, // a op b; for division a is the divisor and b the dividend
	answer: int,
}

Phase :: enum {
	Asking,
	Right,
	Wrong,
	Too_Long,
	Over,
}

Player :: struct {
	limit:  int, // seconds a digit
	right:  int,
	tried:  int,
	points: int,
	streak: int,
	best_streak: int,
}

Drill :: struct {
	op:       Op,
	players:  int, // 1 or 2
	p:        [2]Player,
	turn:     int, // whose card it is
	card:     Card,
	typed:    [4]u8,
	n_typed:  int,
	clock:    f32, // seconds left for this digit
	phase:    Phase,
	gained:   int, // points from the last card
	winner:   int, // -1 a tie (two players)
	gave_up:  bool, // one player reached 50 cards without 25 right
	last_turn: bool, // player two's card to draw level
	rng:      u64,
}

next_random :: proc(d: ^Drill) -> f32 {
	x := d.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	d.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

// 1 ..= n, as RND(n)
rnd :: proc(d: ^Drill, n: int) -> int {
	return min(n, int(next_random(d) * f32(n)) + 1)
}

new_drill :: proc(d: ^Drill, seed: u64, op: Op, players: int, limits: [2]int) {
	d^ = {}
	d.rng = seed | 1
	for _ in 0 ..< 4 {next_random(d)}
	d.op = op
	d.players = clamp(players, 1, 2)
	for i in 0 ..< 2 {d.p[i].limit = clamp(limits[i], MIN_LIMIT, MAX_LIMIT)}
	d.winner = -1
	deal(d)
}

make_card :: proc(d: ^Drill, op: Op) -> Card {
	switch op {
	case .Add:
		a, b := rnd(d, 99), rnd(d, 99)
		return {.Add, a, b, a + b}
	case .Subtract:
		a, b := rnd(d, 99), rnd(d, 99)
		if b > a {a, b = b, a}
		return {.Subtract, a, b, a - b}
	case .Multiply:
		a, b := rnd(d, 12), rnd(d, 12)
		return {.Multiply, a, b, a * b}
	case .Divide:
		x, y := rnd(d, 12), rnd(d, 12)
		return {.Divide, x, x * y, y}
	case .Mixed:
	}
	return make_card(d, Op(rnd(d, 4) - 1))
}

digits :: proc(n: int) -> int {
	if n > 99 {return 3}
	if n > 9 {return 2}
	return 1
}

deal :: proc(d: ^Drill) {
	d.card = make_card(d, d.op)
	d.n_typed = 0
	d.clock = f32(d.p[d.turn].limit)
	d.phase = .Asking
}

typed_value :: proc(d: ^Drill) -> int {
	v := 0
	for i in 0 ..< d.n_typed {v = v * 10 + int(d.typed[i] - '0')}
	return v
}

// A digit key during a card.
type_digit :: proc(d: ^Drill, ch: u8) {
	if d.phase != .Asking || ch < '0' || ch > '9' {return}
	d.typed[d.n_typed] = ch
	d.n_typed += 1
	if d.n_typed >= digits(d.card.answer) {
		judge(d, typed_value(d) == d.card.answer)
		return
	}
	d.clock = f32(d.p[d.turn].limit) // each digit has the full time
}

update :: proc(d: ^Drill, dt: f32) {
	if d.phase != .Asking {return}
	d.clock -= dt
	if d.clock <= 0 {
		d.clock = 0
		judge(d, false)
		d.phase = .Too_Long
	}
}

judge :: proc(d: ^Drill, right: bool) {
	pl := &d.p[d.turn]
	pl.tried += 1
	d.gained = 0
	if right {
		pl.right += 1
		pl.streak += 1
		pl.best_streak = max(pl.best_streak, pl.streak)
		speed := int(10 * d.clock / f32(pl.limit))
		d.gained = 10 + speed + min(10, 2 * (pl.streak - 1))
		pl.points += d.gained
		d.phase = .Right
	} else {
		pl.streak = 0
		d.phase = .Wrong
	}
}

// After a card has been judged (and studied): the next card, or the end.
next :: proc(d: ^Drill) {
	if d.phase == .Asking || d.phase == .Over {return}
	pl := &d.p[d.turn]
	if d.players == 1 {
		if pl.right >= TARGET || pl.tried >= GIVE_UP {
			d.gave_up = pl.right < TARGET
			d.winner = 0
			d.phase = .Over
			return
		}
		deal(d)
		return
	}
	a, b := &d.p[0], &d.p[1]
	if d.last_turn || (d.turn == 1 && (a.right >= TARGET || b.right >= TARGET)) {
		end_two(d)
		return
	}
	if d.turn == 0 && a.right >= TARGET {
		// player two gets a last card to draw level, if it can
		if b.right == TARGET - 1 {
			d.last_turn = true
		} else {
			end_two(d)
			return
		}
	}
	if a.tried >= GIVE_UP && b.tried >= GIVE_UP {
		d.gave_up = true
		end_two(d)
		return
	}
	d.turn = 1 - d.turn
	deal(d)
}

end_two :: proc(d: ^Drill) {
	a, b := d.p[0], d.p[1]
	d.phase = .Over
	switch {
	case a.right > b.right:
		d.winner = 0
	case b.right > a.right:
		d.winner = 1
	case a.points > b.points:
		d.winner = 0
	case b.points > a.points:
		d.winner = 1
	case:
		d.winner = -1
	}
}

percent :: proc(pl: Player) -> int {
	if pl.tried == 0 {return 0}
	return int(f32(pl.right) / f32(pl.tried) * 100)
}
