package game

// Backgammon. The rules are the traditional ones, so they are fuller than Scott Adams's listing
// (SoftSide, February 1980): the larger die must be played if only one can be, and gammons and
// backgammons count in a match. There is no doubling cube, as there was none in the listing.
//
// Each side counts its own way round: its men start from place 1 and go home to 19-24. Place 0 is
// the bar and 25 is off the board. One side's place p is the other's 25 - p.

BAR :: 0
OFF :: 25
MEN :: 15

Board :: [2][26]i8

Move :: struct {
	from, to: int,
	die:      int,
}

Turn :: struct {
	board: Board,
	moves: [4]Move,
	n:     int,
}

setup :: proc() -> (b: Board) {
	for s in 0 ..< 2 {b[s][1], b[s][12], b[s][17], b[s][19] = 2, 5, 3, 5}
	return
}

pips :: proc(b: ^Board, s: int) -> (n: int) {
	for p in 0 ..= 24 {n += int(b[s][p]) * (25 - p)}
	return
}

all_home :: proc(b: ^Board, s: int) -> bool {
	for p in 0 ..< 19 {if b[s][p] > 0 {return false}}
	return true
}

// Whether one man may go from here with this die, and where to.
single :: proc(b: ^Board, s, from, die: int) -> (to: int, ok: bool) {
	if from < 0 || from > 24 || b[s][from] <= 0 {return}
	if b[s][BAR] > 0 && from != BAR {return}
	to = from + die
	if to <= 24 {return to, b[1 - s][25 - to] < 2}
	if !all_home(b, s) {return}
	if to > OFF {
		for p in 19 ..< from {if b[s][p] > 0 {return}}
	}
	return OFF, true
}

apply :: proc(b: ^Board, s: int, m: Move) -> (hit: bool) {
	b[s][m.from] -= 1
	b[s][m.to] += 1
	if m.to <= 24 && b[1 - s][25 - m.to] == 1 {
		b[1 - s][25 - m.to] = 0
		b[1 - s][BAR] += 1
		hit = true
	}
	return
}

// The most dice of these that can still be played.
depth :: proc(b: ^Board, s: int, dice: []int) -> int {
	if len(dice) == 0 {return 0}
	best := 0
	for die, i in dice {
		if i > 0 && die == dice[i - 1] {continue}
		rest: [4]int
		n := 0
		for d, j in dice {if j != i {rest[n] = d; n += 1}}
		for from in 0 ..= 24 {
			to, ok := single(b, s, from, die)
			if !ok {continue}
			c := b^
			apply(&c, s, {from, to, die})
			best = max(best, 1 + depth(&c, s, rest[:n]))
			if best == len(dice) {return best}
		}
	}
	return best
}

// The moves of one man that the rules allow now: those that leave as many dice playable as can be,
// and the larger die if only one of two can be played.
legal :: proc(b: ^Board, s: int, dice: []int, out: ^[dynamic; 64]Move) {
	clear(out)
	most := depth(b, s, dice)
	if most == 0 {return}
	big := 0
	for die, i in dice {
		if i > 0 && die == dice[i - 1] {continue}
		rest: [4]int
		n := 0
		for d, j in dice {if j != i {rest[n] = d; n += 1}}
		for from in 0 ..= 24 {
			to, ok := single(b, s, from, die)
			if !ok {continue}
			c := b^
			apply(&c, s, {from, to, die})
			if 1 + depth(&c, s, rest[:n]) < most {continue}
			append(out, Move{from, to, die})
			big = max(big, die)
		}
	}
	if most == 1 && len(dice) == 2 && dice[0] != dice[1] {
		for i := len(out) - 1; i >= 0; i -= 1 {if out[i].die != big {ordered_remove(out, i)}}
	}
}

MAX_TURNS :: 3000

// Every position that a roll can lead to, once each, with one way of getting there.
turns :: proc(b: ^Board, s: int, a, c: int, out: []Turn) -> int {
	count := 0
	try :: proc(b: ^Board, s: int, dice: []int, out: []Turn, count: ^int) {
		lo, hi := count^, count^
		out[hi] = {board = b^}
		hi += 1
		for die in dice {
			next_lo := hi
			for i in lo ..< next_lo {
				for from in 0 ..= 24 {
					to, ok := single(&out[i].board, s, from, die)
					if !ok {continue}
					t := out[i]
					apply(&t.board, s, {from, to, die})
					seen := false
					for j in next_lo ..< hi {if out[j].board == t.board {seen = true; break}}
					if seen || hi >= len(out) {continue}
					t.moves[t.n] = {from, to, die}
					t.n += 1
					out[hi] = t
					hi += 1
				}
			}
			if hi == next_lo {break}
			lo = next_lo
		}
		// keep only the last layer of this order
		n := count^
		for i in lo ..< hi {out[n] = out[i]; n += 1}
		count^ = n
	}
	if a == c {
		try(b, s, {a, a, a, a}, out, &count)
	} else {
		x, y := max(a, c), min(a, c)
		try(b, s, {x, y}, out, &count)
		first := count
		try(b, s, {y, x}, out, &count)
		a_n, b_n := out[0].n, out[first].n
		switch {
		case b_n > a_n: // the smaller first gets more of them played
			for i in first ..< count {out[i - first] = out[i]}
			count -= first
		case b_n < a_n || a_n < 2: // one die only: the larger
			count = first
		case:
			total := count
			count = first
			for i in first ..< total {
				seen := false
				for k in 0 ..< first {if out[k].board == out[i].board {seen = true; break}}
				if !seen {out[count] = out[i]; count += 1}
			}
		}
	}
	return count
}

// 0 while it goes on; 1 for a win, 2 for a gammon, 3 for a backgammon.
won :: proc(b: ^Board, s: int) -> int {
	if b[s][OFF] < MEN {return 0}
	if b[1 - s][OFF] > 0 {return 1}
	if b[1 - s][BAR] > 0 {return 3}
	for p in 1 ..= 6 {if b[1 - s][p] > 0 {return 3}}
	return 2
}

next :: proc(r: ^u64) -> u64 {
	r^ ~= r^ << 13
	r^ ~= r^ >> 7
	r^ ~= r^ << 17
	return r^ >> 11
}

die :: proc(r: ^u64) -> int {return int(next(r) % 6) + 1}
