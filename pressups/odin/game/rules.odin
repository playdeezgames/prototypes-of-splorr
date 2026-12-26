package pressups

import "base:intrinsics"

// Pressups, after the program by Carl and Ellen Weaver (SoftSide, January 1981). Seven by seven squares; both sides
// push the same marker, one step in any direction, and every square it leaves is gone. The top and bottom edges
// score for side 0, the left and right edges for side 1, whoever moves there. Pure rules.

SIZE :: 7
ALL :: 49
FULL :: 10 // the whole of an edge pair
Level :: enum u8 {Listing, Sharp, Master}

Game :: struct {
	gone:  u64,
	at:    int, // -1 before the first move
	turn:  int,
	score: [2]int,
	over:  bool,
	rng:   u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

start :: proc(g: ^Game, seed: u64, first := 0) {
	g^ = {at = -1, turn = first, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
}

// Whose square it is: 0, 1 or -1. The corners are nobody's.
owner :: proc(sq: int) -> int {
	x, y := sq % SIZE, sq / SIZE
	ex, ey := x == 0 || x == SIZE - 1, y == 0 || y == SIZE - 1
	return ex == ey ? -1 : ey ? 0 : 1
}

near :: proc(a, b: int) -> bool {
	return a != b && abs(a % SIZE - b % SIZE) <= 1 && abs(a / SIZE - b / SIZE) <= 1
}

// Squares that may be played, as bits. The first must be one that scores for nobody.
moves :: proc(g: ^Game) -> (m: u64) {
	if g.over {return 0}
	for sq in 0 ..< ALL {
		if g.gone & (1 << uint(sq)) != 0 {continue}
		if g.at < 0 ? owner(sq) < 0 : near(g.at, sq) {m |= 1 << uint(sq)}
	}
	return
}

play :: proc(g: ^Game, sq: int) -> bool {
	if sq < 0 || sq >= ALL || moves(g) & (1 << uint(sq)) == 0 {return false}
	g.gone |= 1 << uint(sq)
	g.at = sq
	if o := owner(sq); o >= 0 {g.score[o] += 1}
	g.turn = 1 - g.turn
	g.over = max(g.score[0], g.score[1]) == FULL || moves(g) == 0
	return true
}

// The winner, or -1 for a tie. Being stuck does not lose: the points decide.
winner :: proc(g: ^Game) -> int {
	return g.score[0] == g.score[1] ? -1 : g.score[0] > g.score[1] ? 0 : 1
}

// ---- the computer ----

NEXT := [8][2]int{{-1, -1}, {-1, 0}, {-1, 1}, {0, 1}, {1, 1}, {1, 0}, {1, -1}, {0, -1}} // row, column: lines 980-1050

// Lines 670-950: a few traps at the corners, then its own square, then any neutral one away from the top and
// bottom, then whatever is left. It plays side 1; for side 0 the board is seen on its side.
listing_move :: proc(g: ^Game) -> int {
	me := g.turn
	sq :: proc(me, r, c: int) -> int {return me == 1 ? r * SIZE + c : c * SIZE + r}
	free :: proc(g: ^Game, me, r, c: int) -> bool {
		return r >= 0 && c >= 0 && r < SIZE && c < SIZE && g.gone & (1 << uint(sq(me, r, c))) == 0
	}
	m := moves(g)
	if m == 0 {return -1}
	if g.at < 0 {
		for {
			s := rnd(g, ALL)
			if m & (1 << uint(s)) != 0 {return s}
		}
	}
	r, c := g.at / SIZE, g.at % SIZE
	if me == 0 {r, c = c, r}
	E := SIZE - 1
	for a in ([4][2]int{{0, 0}, {0, E}, {E, 0}, {E, E}}) {
		ir, ic := a[0] == 0 ? 1 : E - 1, a[1] == 0 ? 1 : E - 1 // the square inside the corner
		// 670-700: from inside, into the corner, if both ways on are open
		if r == ir && c == ic && free(g, me, a[0], ic) && free(g, me, ir, a[1]) && free(g, me, a[0], a[1]) {return sq(me, a[0], a[1])}
	}
	for n in NEXT { 	// 710-770: to the inside of a corner that is gone
		y, x := r + n[0], c + n[1]
		if free(g, me, y, x) && (y == 1 || y == E - 1) && (x == 1 || x == E - 1) && !free(g, me, y == 1 ? 0 : E, x == 1 ? 0 : E) {return sq(me, y, x)}
	}
	if (r == 0 || r == E) && (c == 0 || c == E) { 	// 780-810: out of a corner along the edge
		x := c == 0 ? 1 : E - 1
		if free(g, me, r, x) && !free(g, me, r == 0 ? 1 : E - 1, x) {return sq(me, r, x)}
	}
	best := -1
	inner, neutral, n_in, n_ne := [8]int{}, [8]int{}, 0, 0
	for n in NEXT {
		y, x := r + n[0], c + n[1]
		if !free(g, me, y, x) {continue}
		s := sq(me, y, x)
		switch owner(s) {
		case me:
			return s
		case -1:
			neutral[n_ne] = s
			n_ne += 1
			if y != 1 && y != E - 1 {inner[n_in] = s; n_in += 1}
		case:
			best = s
		}
	}
	if n_in > 0 {return inner[rnd(g, n_in)]}
	if n_ne > 0 {return neutral[rnd(g, n_ne)]}
	return best
}

Search :: struct {
	nodes, limit: int,
}

WIN :: 10000

Masks :: struct {
	near: [ALL]u64,
	own:  [2]u64,
}

masks :: proc() -> (m: Masks) {
	for a in 0 ..< ALL {
		if o := owner(a); o >= 0 {m.own[o] |= 1 << uint(a)}
		for b in 0 ..< ALL {if near(a, b) {m.near[a] |= 1 << uint(b)}}
	}
	return
}

// The value to the side to move, who has mine points; the marker is at a square with every other one in gone used.
value :: proc(s: ^Search, k: ^Masks, gone: u64, at, turn, mine, theirs, depth, alpha0, beta: int) -> int {
	s.nodes += 1
	d := mine - theirs
	m := k.near[at] &~ gone
	if m == 0 || theirs == FULL || mine == FULL {return d == 0 ? 0 : d > 0 ? WIN + d : -WIN + d}
	if depth == 0 || s.nodes > s.limit {return d * 100}
	alpha := alpha0
	a, b := m & k.own[turn], m & k.own[1 - turn]
	for part, pass in ([3]u64{a, m &~ (a | b), b}) { 	// own squares first, then nobody's
		for left := part; left != 0; left &= left - 1 {
			sq := int(intrinsics.count_trailing_zeros(left))
			v := -value(s, k, gone | left & -left, sq, 1 - turn, theirs + (pass == 2 ? 1 : 0), mine + (pass == 0 ? 1 : 0), depth - 1, -beta, -alpha)
			if v > alpha {alpha = v}
			if alpha >= beta {return alpha}
		}
	}
	return alpha
}

best_move :: proc(g: ^Game, level: Level) -> int {
	if level == .Listing || g.at < 0 {return listing_move(g)}
	most := level == .Sharp ? 3 : 40
	limit := level == .Sharp ? 1 << 30 : 250_000
	m := moves(g)
	order: [8]int
	n := 0
	for sq in 0 ..< ALL {if m & (1 << uint(sq)) != 0 {order[n] = sq; n += 1}}
	for i := n - 1; i > 0; i -= 1 {j := rnd(g, i + 1); order[i], order[j] = order[j], order[i]}
	best := n > 0 ? order[0] : -1
	s := Search{limit = limit}
	k := masks()
	for depth in 1 ..= most {
		top, pick := -2 * WIN, best
		// the last best first
		for i in 0 ..< n {if order[i] == best {order[0], order[i] = order[i], order[0]}}
		for i in 0 ..< n {
			h := g^
			play(&h, order[i])
			v := -value(&s, &k, h.gone, h.at, h.turn, h.score[h.turn], h.score[1 - h.turn], depth - 1, -2 * WIN, -top)
			if v > top {top, pick = v, order[i]}
		}
		if s.nodes > limit {break}
		best = pick
		if abs(top) > WIN / 2 {break} // the end is seen
	}
	return best
}
