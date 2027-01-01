package skunk

// Skunk, after John Daoust's program for the Apple (SoftSide, April 1981), from a much older dice game.
// Roll two dice and add them up for as long as you dare. A one is a skunk and wipes out the turn; two ones wipe
// out the whole score. Once somebody has the goal, everyone else gets one more turn.

Seat :: enum {Nobody, Player, Apple, Careful}

Roll :: enum {None, Good, Skunk, Double}

Game :: struct {
	seat:   [4]Seat,
	score:  [4]int,
	pot:    int, // this turn's points
	rolls:  int,
	dice:   [2]int,
	last:   Roll,
	lost:   int, // what the last skunk cost
	turn:   int,
	goal:   int,
	over:   bool,
	winner: int,
	rng:    u64,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, seat: [4]Seat, goal: int, seed: u64) {
	g^ = {seat = seat, goal = goal, rng = seed | 1, winner = -1, turn = 3}
	for _ in 0 ..< 8 {random(g, 2)}
	next(g)
}

// The seat after this one; the game ends when the turn comes back to somebody who has the goal.
next :: proc(g: ^Game) {
	g.pot, g.rolls = 0, 0
	for {
		g.turn = (g.turn + 1) % 4
		if g.seat[g.turn] != .Nobody {break}
	}
	if g.score[g.turn] >= g.goal {
		g.over = true
		for s, i in g.score {if g.seat[i] != .Nobody && (g.winner < 0 || s > g.score[g.winner]) {g.winner = i}}
	}
}

// The score to beat, once somebody has reached the goal.
mark :: proc(g: ^Game) -> (m: int) {
	for s, i in g.score {if i != g.turn && s >= g.goal {m = max(m, s)}}
	return
}

roll :: proc(g: ^Game) -> Roll {
	if g.over {return .None}
	g.dice = {random(g, 6) + 1, random(g, 6) + 1}
	g.rolls += 1
	g.lost = 0
	switch {
	case g.dice == {1, 1}:
		g.last, g.lost = .Double, g.score[g.turn] + g.pot
		g.score[g.turn], g.pot = 0, 0
	case g.dice[0] == 1 || g.dice[1] == 1:
		g.last, g.lost = .Skunk, g.pot
		g.pot = 0
	case:
		g.last = .Good
		g.pot += g.dice[0] + g.dice[1]
	}
	return g.last
}

stop :: proc(g: ^Game) -> bool {
	if g.over || g.pot == 0 {return false}
	g.score[g.turn] += g.pot
	next(g)
	return true
}

// Does the computer roll again?
again :: proc(g: ^Game) -> bool {
	if g.pot == 0 {return true}
	have := g.score[g.turn] + g.pot
	if m := mark(g); m > 0 {return have <= m} // the last turn: beat it or bust
	if have >= g.goal {return false}
	if g.seat[g.turn] == .Apple {return random(g, 4) != 0} // the listing: one chance in four to stop
	return g.pot < 20
}
