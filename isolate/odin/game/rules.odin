package isolate

// Isolate. After "Isolate" by James Garon (SoftSide, November 1979). From the listing: a board of
// 6 rows of 8 squares (T(6,8)); the computer starts at row 4, column 1 and the human at row 3,
// column 8 (line 50). A turn is a move to one of the eight squares around (lines 100 to 230),
// then the destruction of any empty square (lines 240 to 310). Whoever has nowhere to go at the
// start of their turn loses (lines 110 and 520). The computer moves to the square with the most
// free squares around it, ties at random (lines 600 to 690), then destroys 1, 2 or 3 random
// squares beside the human, one for each level (lines 540 to 570).
// New here: a sharp computer that destroys one square but picks it, and a second player.
// Pure rules: no platform imports.

ROWS :: 6
COLS :: 8

HUMAN :: 0
COMPUTER :: 1

Cell :: enum u8 {
	Free,
	Human,
	Computer,
	Gone,
}

Opponent :: enum {
	Easy, // the listing's level 1: one square
	Medium, // two
	Hard, // three
	Sharp, // one, chosen
	Friend,
}

Pos :: [2]int // row, column

Game :: struct {
	t:   [ROWS][COLS]Cell,
	at:  [2]Pos,
	rng: u64,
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

init :: proc(g: ^Game, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	new_board(g)
}

new_board :: proc(g: ^Game) {
	g.t = {}
	g.at = {{2, 7}, {3, 0}}
	g.t[2][7] = .Human
	g.t[3][0] = .Computer
}

on_board :: proc(p: Pos) -> bool {
	return p[0] >= 0 && p[0] < ROWS && p[1] >= 0 && p[1] < COLS
}

is_free :: proc(g: ^Game, p: Pos) -> bool {
	return on_board(p) && g.t[p[0]][p[1]] == .Free
}

// The offset for the listing's keys 1 to 9: 1 is up and left, 5 stays put, 9 is down and right.
key_offset :: proc(n: int) -> Pos {
	return {(n - 1) / 3 - 1, (n - 1) % 3 - 1}
}

free_around :: proc(g: ^Game, p: Pos) -> int {
	n := 0
	for k in 1 ..= 9 {
		if k != 5 && is_free(g, p + key_offset(k)) {n += 1}
	}
	return n
}

can_move :: proc(g: ^Game, side: int) -> bool {
	return free_around(g, g.at[side]) > 0
}

move :: proc(g: ^Game, side: int, to: Pos) -> bool {
	d := to - g.at[side]
	if abs(d[0]) > 1 || abs(d[1]) > 1 || !is_free(g, to) {return false}
	from := g.at[side]
	g.t[from[0]][from[1]] = .Free
	g.t[to[0]][to[1]] = side == HUMAN ? .Human : .Computer
	g.at[side] = to
	return true
}

destroy :: proc(g: ^Game, p: Pos) -> bool {
	if !is_free(g, p) {return false}
	g.t[p[0]][p[1]] = .Gone
	return true
}

// Lines 600 to 690. The square being left does not count as free, as in the listing.
listing_move :: proc(g: ^Game) -> Pos {
	best := -1
	options: [8]Pos
	n := 0
	for k in 1 ..= 9 {
		if k == 5 {continue}
		p := g.at[COMPUTER] + key_offset(k)
		if !is_free(g, p) {continue}
		m := free_around(g, p)
		if m > best {
			best = m
			n = 0
		}
		if m == best {
			options[n] = p
			n += 1
		}
	}
	return options[rand_int(g, n)]
}

// Line 540: a random free square beside the human; ok is false when there is none (line 570).
listing_target :: proc(g: ^Game) -> (p: Pos, ok: bool) {
	options: [8]Pos
	n := 0
	for k in 1 ..= 9 {
		if k == 5 {continue}
		q := g.at[HUMAN] + key_offset(k)
		if is_free(g, q) {
			options[n] = q
			n += 1
		}
	}
	if n == 0 {return {}, false}
	return options[rand_int(g, n)], true
}

// How much room a side has: the ways out now, and how good the best of them is.
room :: proc(g: ^Game, side: int) -> int {
	ways, best := 0, 0
	for k in 1 ..= 9 {
		if k == 5 {continue}
		p := g.at[side] + key_offset(k)
		if !is_free(g, p) {continue}
		ways += 1
		best = max(best, free_around(g, p))
	}
	if ways == 0 {return -100}
	return ways * 3 + best * 2
}

// The sharp computer: every move with every square within two of the human, one turn deep.
sharp_turn :: proc(g: ^Game) -> (to: Pos, target: Pos) {
	best := min(int)
	ties := 0
	home := g.at[COMPUTER]
	// if everything near the human is gone already: a roomy square and any free one
	to = listing_move(g)
	for r in 0 ..< ROWS {
		for c in 0 ..< COLS {
			if g.t[r][c] == .Free && (Pos{r, c}) != to {target = {r, c}}
		}
	}
	for k in 1 ..= 9 {
		if k == 5 {continue}
		p := home + key_offset(k)
		if !is_free(g, p) {continue}
		move(g, COMPUTER, p)
		h := g.at[HUMAN]
		for r in h[0] - 2 ..= h[0] + 2 {
			for c in h[1] - 2 ..= h[1] + 2 {
				q := Pos{r, c}
				if !is_free(g, q) {continue}
				g.t[r][c] = .Gone
				s := room(g, COMPUTER) - 2 * room(g, HUMAN)
				g.t[r][c] = .Free
				if s > best {
					best = s
					ties = 0
				}
				if s == best {
					ties += 1
					if rand_int(g, ties) == 0 {
						to = p
						target = q
					}
				}
			}
		}
		move(g, COMPUTER, home)
	}
	return
}

// Squares the computer destroys in a turn.
bites :: proc(o: Opponent) -> int {
	switch o {
	case .Easy, .Sharp, .Friend:
		return 1
	case .Medium:
		return 2
	case .Hard:
		return 3
	}
	return 1
}
