package show_and_tell

// Show and Tell. After "Christmas Show and Tell" by Randy Hawkins, modified by Freida Day (SoftSide,
// December 1979). From the listing: nine answers, numbered, are shown for a while and hidden (lines
// 1000 to 1040); the questions are asked in a random order (lines 40 to 90), the first player at
// random; a right number scores the round and keeps the turn, a wrong one shows what is there and
// passes it (lines 260 to 425); right answers' questions are not asked again; round two is worth
// two each (line 3010), so somebody always wins, 27 points in all.
// New here: five sets of questions written new, and a computer player that remembers, more or less.
// Pure rules: no platform imports.

SQUARES :: 9
ROUNDS :: 2

Opponent :: enum {
	Friend, // the listing's game
	Scatterbrain,
	Steady,
	Elephant,
}

Phase :: enum {
	Showing, // the board, before the questions
	Asking,
	Telling, // what the player's number hides
	Between, // the round is over
	Over,
}

Game :: struct {
	set:     Set,
	opp:     Opponent,
	phase:   Phase,
	round:   int, // 1 or 2
	q:       [SQUARES]int, // the order the questions come in, as entries of the set
	board:   [SQUARES]int, // the entry each square hides
	asked:   [SQUARES]bool, // answered right already
	turn:    int, // which question
	player:  int,
	score:   [2]int,
	picked:  int,
	right:   bool,
	knows:   [SQUARES]f32, // how sure the computer is of each square
	rng:     u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rand_int :: proc(g: ^Game, n: int) -> int {
	return min(n - 1, int(next_random(g) * f32(n)))
}

start :: proc(g: ^Game, set: Set, opp: Opponent, seed: u64) {
	g^ = {set = set, opp = opp, rng = seed | 1}
	for _ in 0 ..< 4 {next_random(g)}
	new_round(g)
}

@(private)
shuffle :: proc(g: ^Game, a: ^[SQUARES]int) {
	for i := SQUARES - 1; i > 0; i -= 1 {
		j := rand_int(g, i + 1)
		a[i], a[j] = a[j], a[i]
	}
}

SEEN := [Opponent]f32{.Friend = 0, .Scatterbrain = 0.3, .Steady = 0.55, .Elephant = 0.85}
RECALL := [Opponent]f32{.Friend = 0, .Scatterbrain = 0.5, .Steady = 0.8, .Elephant = 1}

new_round :: proc(g: ^Game) {
	g.round += 1
	first := (g.round - 1) * SQUARES
	for i in 0 ..< SQUARES {
		g.q[i] = first + i
		g.board[i] = first + i
		g.asked[i] = false
	}
	shuffle(g, &g.q)
	shuffle(g, &g.board)
	for i in 0 ..< SQUARES {
		g.knows[i] = next_random(g) < SEEN[g.opp] ? 1 : 0
	}
	g.player = rand_int(g, 2)
	g.turn = 0
	g.phase = .Showing
}

hide :: proc(g: ^Game) {
	if g.phase == .Showing {g.phase = .Asking}
}

question :: proc(g: ^Game) -> string {return SETS[g.set][g.q[g.turn]].q}
answer :: proc(g: ^Game, square: int) -> string {return SETS[g.set][g.board[square]].a}

// The computer's go at the question: the square it remembers, or a guess among those it does not.
computer_pick :: proc(g: ^Game) -> int {
	for i in 0 ..< SQUARES {
		if g.knows[i] > 0 && g.board[i] == g.q[g.turn] {return i}
	}
	free: [SQUARES]int
	n := 0
	for i in 0 ..< SQUARES {
		if g.knows[i] == 0 {free[n] = i; n += 1}
	}
	return n == 0 ? rand_int(g, SQUARES) : free[rand_int(g, n)]
}

// Line 330 on: what is under the number.
pick :: proc(g: ^Game, square: int) -> bool {
	if g.phase != .Asking || square < 0 || square >= SQUARES {return false}
	g.picked = square
	g.right = g.board[square] == g.q[g.turn]
	if g.right {
		g.score[g.player] += g.round
		g.asked[g.turn] = true
	}
	if next_random(g) < RECALL[g.opp] {g.knows[square] = 1}
	g.phase = .Telling
	return true
}

// Lines 385 to 425: the next question not yet answered, to the same player only after a right one.
carry_on :: proc(g: ^Game) {
	if g.phase != .Telling {return}
	if !g.right {g.player = 1 - g.player}
	left := false
	for a in g.asked {if !a {left = true}}
	if !left {
		g.phase = g.round == ROUNDS ? .Over : .Between
		return
	}
	for {
		g.turn = (g.turn + 1) % SQUARES
		if !g.asked[g.turn] {break}
	}
	g.phase = .Asking
}

winner :: proc(g: ^Game) -> int {return g.score[0] > g.score[1] ? 0 : 1}
