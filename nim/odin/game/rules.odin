package nim

// Nim. After "Nim" by James Garon (SoftSide, June 1979). From the listing: three piles of 3 to 15
// coins, no two the same, dealt again until the player to move first can win (line 50 rejects a
// deal whose binary sum is 0 or 1). A turn takes as many coins as you like, at least one, from a
// single pile; whoever takes the last coin wins. Against the machine the human moves first; two
// humans are given the first move at random. The machine (lines 700 to 750) plays the binary
// strategy: when the piles' binary sum is not zero it finds the highest set bit, picks the first
// pile with that bit and flips it to make the sum zero; when the sum is zero it takes a random
// number from a random pile.
// New here: four or five piles, the misere rule (whoever takes the last coin loses), the machine
// moving first, and Pilfer, a machine who only sees the right move half the time.
// Pure rules: no platform imports.

MAX_PILES :: 5
LOW :: 3
HIGH :: 15

Kind :: enum {
	Two_Players,
	Pilfer, // an apprentice
	Babbage, // the listing's machine
}

Game :: struct {
	kind:    Kind,
	piles:   [MAX_PILES]int,
	n:       int,
	misere:  bool,
	turn:    int, // 0 or 1; against the machine, 0 is the human
	over:    bool,
	winner:  int,
	last_pile, last_took: int,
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

nim_sum :: proc(g: ^Game) -> int {
	s := 0
	for i in 0 ..< g.n {s ~= g.piles[i]}
	return s
}

// Line 5's S: the highest set bit of the binary sum, or -1 when the sum is zero.
high_bit :: proc(s: int) -> int {
	if s == 0 {return -1}
	b := 0
	for (s >> uint(b + 1)) != 0 {b += 1}
	return b
}

total :: proc(g: ^Game) -> int {
	t := 0
	for i in 0 ..< g.n {t += g.piles[i]}
	return t
}

// Whether the player to move can force a win.
mover_wins :: proc(g: ^Game) -> bool {
	s := nim_sum(g)
	if !g.misere {return s != 0}
	big := 0
	for i in 0 ..< g.n {if g.piles[i] > 1 {big += 1}}
	if big == 0 {return total(g) % 2 == 0} // all ones: an even count means you leave the last to them
	return s != 0
}

// Line 50: deal until no two piles match and the first mover can win, as the listing insists
// (its S < 1 test also rejects a sum of exactly 1).
deal :: proc(g: ^Game) {
	for {
		for i in 0 ..< g.n {g.piles[i] = LOW + rand_int(g, HIGH - LOW + 1)}
		same := false
		for i in 0 ..< g.n {
			for j in i + 1 ..< g.n {if g.piles[i] == g.piles[j] {same = true}}
		}
		if same {continue}
		if high_bit(nim_sum(g)) < 1 {continue}
		if !mover_wins(g) {continue}
		return
	}
}

// first: 0 the human (or left player), 1 the machine (or right), -1 at random (line 15).
init :: proc(g: ^Game, kind: Kind, piles: int, misere: bool, first: int, seed: u64) {
	g^ = {}
	g.kind = kind
	g.n = clamp(piles, 3, MAX_PILES)
	g.misere = misere
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	deal(g)
	g.turn = first < 0 ? rand_int(g, 2) : first
	g.last_pile = -1
}

is_computer_turn :: proc(g: ^Game) -> bool {
	return !g.over && g.kind != .Two_Players && g.turn == 1
}

take :: proc(g: ^Game, pile, count: int) -> bool {
	if g.over || pile < 0 || pile >= g.n || count < 1 || count > g.piles[pile] {return false}
	g.piles[pile] -= count
	g.last_pile = pile
	g.last_took = count
	if total(g) == 0 {
		g.over = true
		g.winner = g.misere ? 1 - g.turn : g.turn
		return true
	}
	g.turn = 1 - g.turn
	return true
}

// The right move, if there is one: lines 700 to 720 for the plain game.
best_move :: proc(g: ^Game) -> (pile, count: int, ok: bool) {
	s := nim_sum(g)
	if g.misere {
		big, big_i, ones := 0, -1, 0
		for i in 0 ..< g.n {
			if g.piles[i] > 1 {big += 1; big_i = i} else if g.piles[i] == 1 {ones += 1}
		}
		if big == 1 {
			// shrink the last big pile to leave an odd number of single coins
			keep := ones % 2 == 0 ? 1 : 0
			return big_i, g.piles[big_i] - keep, true
		}
		if big == 0 {
			if ones % 2 == 0 {
				for i in 0 ..< g.n {if g.piles[i] == 1 {return i, 1, true}}
			}
			return -1, 0, false
		}
	}
	if s == 0 {return -1, 0, false}
	b := high_bit(s)
	for i in 0 ..< g.n {
		if (g.piles[i] >> uint(b)) & 1 == 1 {
			return i, g.piles[i] - (g.piles[i] ~ s), true
		}
	}
	return -1, 0, false
}

// Line 750: a random pile, leaving 0 to one less than it held.
random_move :: proc(g: ^Game) -> (pile, count: int) {
	for {
		d := rand_int(g, g.n)
		if g.piles[d] == 0 {continue}
		return d, 1 + rand_int(g, g.piles[d])
	}
}

computer_move :: proc(g: ^Game) -> (pile, count: int) {
	sees := g.kind == .Babbage || next_random(g) < 0.5
	if sees {
		if p, c, ok := best_move(g); ok {return p, c}
	}
	return random_move(g)
}
