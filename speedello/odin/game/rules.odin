package speedello

// Speedello, after the program by David Bohlke (SoftSide, December 1980): the old game of turning the other side's
// pieces, against a computer and a clock. Pure rules; a side is a u64 with a bit for each square, row by row.

SIZE :: 8
Level :: enum u8 {Listing, Sharp, Master}

Game :: struct {
	side: [2]u64,
	turn: int,
	last: int, // square, or -1
	over: bool,
	rng:  u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

start :: proc(g: ^Game, seed: u64, first: int) {
	g^ = {turn = first, last = -1, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
	// lines 74 to 76: 1, 2 over 2, 1
	g.side[0] = bit(3, 3) | bit(4, 4)
	g.side[1] = bit(4, 3) | bit(3, 4)
}

bit :: proc(x, y: int) -> u64 {return 1 << uint(y * SIZE + x)}
count :: proc(b: u64) -> int {
	n := 0
	for c := b; c != 0; c &= c - 1 {n += 1}
	return n
}

NOT_A :: 0xfefefefefefefefe
NOT_H :: 0x7f7f7f7f7f7f7f7f

shift :: #force_inline proc(b: u64, d: int) -> u64 {
	switch d {
	case 0:
		return (b & NOT_H) << 1
	case 1:
		return (b & NOT_A) >> 1
	case 2:
		return b << 8
	case 3:
		return b >> 8
	case 4:
		return (b & NOT_H) << 9
	case 5:
		return (b & NOT_A) << 7
	case 6:
		return (b & NOT_H) >> 7
	}
	return (b & NOT_A) >> 9
}

moves :: proc(me, you: u64) -> (m: u64) {
	empty := ~(me | you)
	for d in 0 ..< 8 {
		x := shift(me, d) & you
		for _ in 0 ..< 5 {x |= shift(x, d) & you}
		m |= shift(x, d) & empty
	}
	return
}

flips :: proc(me, you: u64, at: u64) -> (f: u64) {
	for d in 0 ..< 8 {
		line: u64
		x := shift(at, d) & you
		for x != 0 {
			line |= x
			n := shift(x, d)
			if n & me != 0 {
				f |= line
				break
			}
			x = n & you
		}
	}
	return
}

// Turns pieces; passes the turn on, or back if the other side cannot move, or ends the game.
play :: proc(g: ^Game, sq: int) -> (turned: u64, ok: bool) {
	at := u64(1) << uint(sq)
	me, you := g.side[g.turn], g.side[1 - g.turn]
	if g.over || moves(me, you) & at == 0 {return 0, false}
	turned = flips(me, you, at)
	g.side[g.turn] |= turned | at
	g.side[1 - g.turn] &~= turned
	g.last = sq
	switch {
	case moves(g.side[1 - g.turn], g.side[g.turn]) != 0:
		g.turn = 1 - g.turn
	case moves(g.side[g.turn], g.side[1 - g.turn]) == 0:
		g.over = true
	}
	return turned, true
}

// The listing's values (lines 81 to 84), the upper half of the board; the lower half is its mirror.
VALUES := [4][8]int{{9, 2, 8, 6, 6, 8, 2, 9}, {2, 1, 3, 4, 4, 3, 1, 2}, {8, 3, 7, 5, 5, 7, 3, 8}, {6, 4, 5, 0, 0, 5, 4, 6}}

value :: proc(sq: int) -> int {
	y := sq / SIZE
	return VALUES[min(y, 7 - y)][sq % SIZE]
}

best_move :: proc(g: ^Game, level: Level) -> int {
	me, you := g.side[g.turn], g.side[1 - g.turn]
	m := moves(me, you)
	if m == 0 {return -1}
	best, at, ties := -1 << 30, -1, 0
	depth := level == .Sharp ? 2 : 5
	empties := 64 - count(me | you)
	solve := level == .Master && empties <= 10 || level == .Sharp && empties <= 6
	if solve {depth = 64}
	for sq in 0 ..< 64 {
		b := u64(1) << uint(sq)
		if m & b == 0 {continue}
		v: int
		if level == .Listing {
			v = value(sq)
		} else {
			f := flips(me, you, b)
			v = -search(you &~ f, me | f | b, depth - 1, -1 << 29, solve ? 1 << 29 : -best + 1, false)
		}
		if v > best {
			best, at, ties = v, sq, 1
		} else if v == best {
			ties += 1
			if rnd(g, ties) == 0 {at = sq}
		}
	}
	return at
}

CORNERS :: 0x8100000000000081
BESIDE :: 0x42c300000000c342 // next to a corner

judge :: proc(me, you: u64) -> int {
	v := 5 * (count(moves(me, you)) - count(moves(you, me)))
	v += 35 * (count(me & CORNERS) - count(you & CORNERS))
	// squares beside a corner only hurt while the corner is empty
	for c in ([4][2]u64{{1 << 0, 0x302}, {1 << 7, 0xc040}, {1 << 56, 0x0203000000000000}, {1 << 63, 0x40c0000000000000}}) {
		if (me | you) & c[0] == 0 {v -= 9 * (count(me & c[1]) - count(you & c[1]))}
	}
	// pieces with empty squares round them can be turned
	e := ~(me | you)
	rim: u64
	for d in 0 ..< 8 {rim |= shift(e, d)}
	v -= 2 * (count(me & rim) - count(you & rim))
	return v
}

search :: proc(me, you: u64, depth: int, alpha, beta: int, passed: bool) -> int {
	if depth <= 0 {return judge(me, you)}
	m := moves(me, you)
	if m == 0 {
		if passed || moves(you, me) == 0 {return 1000 * (count(me) - count(you))}
		return -search(you, me, depth, -beta, -alpha, true)
	}
	a := alpha
	for half in 0 ..< 3 { // corners, then the rest, then beside a corner
		set := m & (half == 0 ? u64(CORNERS) : half == 1 ? ~u64(CORNERS | BESIDE) : u64(BESIDE))
		for set != 0 {
			b := set & (~set + 1)
			set &= set - 1
			f := flips(me, you, b)
			v := -search(you &~ f, me | f | b, depth - 1, -beta, -a, false)
			if v > a {
				a = v
				if a >= beta {return a}
			}
		}
	}
	return a
}
