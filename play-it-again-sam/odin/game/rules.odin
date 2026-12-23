package game

// Play It Again, Sam, after Alan J. Zett's listing (SoftSide, February 1980): the computer plays a
// tune on four squares, a note longer each time, and you play it back. Eight to thirty-two notes;
// one wrong note ends it. Asking to hear it again is free, as printed, but counted.
//
// Two ways to play are added: Backwards (play it back from the last note to the first) and Duel (two
// players take turns to play the whole tune and add a note of their own; there is no last note).

Way :: enum {
	Sam,
	Backwards,
	Duel,
}

LONGEST :: 32
DUEL_LONGEST :: 64

Game :: struct {
	way:    Way,
	goal:   int, // notes to win: 8, 16, 24 or 32
	tune:   [DUEL_LONGEST]int, // 0 to 3
	n:      int, // notes so far
	at:     int, // notes of it played back
	player: int, // Duel: 0 or 1
	repeats: int,
	over, won: bool,
	rng:    u64,
}

Result :: enum {
	Right,
	Round, // the whole tune: a new note comes
	Your_Note, // Duel: now add one
	Added, // Duel: added, and it is the other's turn
	Won,
	Wrong,
}

@(private)
note :: proc(g: ^Game) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int(g.rng >> 30) & 3
}

start :: proc(g: ^Game, way: Way, level: int, seed: u64) {
	g^ = {way = way, goal = way == .Duel ? DUEL_LONGEST : level * 8, rng = seed | 1}
	for _ in 0 ..< 6 {note(g)}
	if way != .Duel {add(g)}
}

@(private)
add :: proc(g: ^Game) {
	g.tune[g.n] = note(g)
	g.n += 1
}

// The note that is wanted now, or -1 for any (a duellist's own).
wanted :: proc(g: ^Game) -> int {
	if g.way == .Duel && g.at == g.n {return -1}
	return g.tune[g.way == .Backwards ? g.n - 1 - g.at : g.at]
}

press :: proc(g: ^Game, key: int) -> Result {
	if g.over {return .Wrong}
	w := wanted(g)
	if w < 0 {
		g.tune[g.n] = key
		g.n += 1
		g.at = 0
		g.player = 1 - g.player
		if g.n == g.goal {
			g.over, g.won = true, true
			return .Won
		}
		return .Added
	}
	if key != w {
		g.over = true
		return .Wrong
	}
	g.at += 1
	if g.at < g.n {return .Right}
	if g.way == .Duel {return .Your_Note}
	g.at = 0
	if g.n == g.goal {
		g.over, g.won = true, true
		return .Won
	}
	add(g)
	return .Round
}
