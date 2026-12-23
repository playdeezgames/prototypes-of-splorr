package game

// Line-Four, after Robert Speaks's listing (SoftSide, March 1980): drop men into nine columns, six
// high, and get four in a line, up, across or aslant. Who goes first changes every game; the men and
// the score stay with the players. The listing is for two people; three computer players are added.
//
// Each side is a bitboard, seven bits a column with the top one always empty: 63 bits in all.

import "core:math/bits"

COLS :: 9
ROWS :: 6

Level :: enum {
	Learner,
	Club,
	Master,
}

Game :: struct {
	men:   [2]u64,
	count: int,
	turn:  int, // 0 or 1
	first: int, // who began
	won:   int, // -1, or the winner
	over:  bool,
	line:  u64, // the four, or more, that won
	last:  int, // the bit of the last man played, or -1
	score: [2]int,
	rng:   u64,
}

next :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 20) % u64(n))
}

start_match :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed | 1}
	for _ in 0 ..< 6 {next(g, 2)}
	clear_board(g)
}

@(private)
clear_board :: proc(g: ^Game) {
	g.men = {}
	g.count = 0
	g.turn = g.first
	g.won, g.last = -1, -1
	g.over = false
	g.line = 0
}

// Lines 820 to 890.
next_game :: proc(g: ^Game) {
	g.first = 1 - g.first
	clear_board(g)
}

bit :: proc(c, r: int) -> u64 {return u64(1) << uint(c * 7 + r)} // r 0 is the bottom

height :: proc(men: u64, c: int) -> int {return int(bits.count_ones((men >> uint(c * 7)) & 0x3f))}

can_drop :: proc(g: ^Game, c: int) -> bool {
	return !g.over && c >= 0 && c < COLS && height(g.men[0] | g.men[1], c) < ROWS
}

// Every man that is part of a line of four.
lines :: proc(p: u64) -> (all: u64) {
	for s in ([4]uint{1, 7, 6, 8}) {
		m := p & (p >> s)
		m &= m >> (2 * s)
		all |= m | m << s | m << (2 * s) | m << (3 * s)
	}
	return
}

drop :: proc(g: ^Game, c: int) -> bool {
	if !can_drop(g, c) {return false}
	r := height(g.men[0] | g.men[1], c)
	g.last = c * 7 + r
	g.men[g.turn] |= bit(c, r)
	g.count += 1
	g.line = lines(g.men[g.turn])
	switch {
	case g.line != 0:
		g.over = true
		g.won = g.turn
		g.score[g.turn] += 1
	case g.count == COLS * ROWS:
		g.over = true
	case:
		g.turn = 1 - g.turn
	}
	return true
}

// ---- the computer players ----

BOARD: u64 : 0x3f | 0x3f << 7 | 0x3f << 14 | 0x3f << 21 | 0x3f << 28 | 0x3f << 35 | 0x3f << 42 | 0x3f << 49 | 0x3f << 56
BOTTOM: u64 : 1 | 1 << 7 | 1 << 14 | 1 << 21 | 1 << 28 | 1 << 35 | 1 << 42 | 1 << 49 | 1 << 56
WIN :: 10000
ORDER := [COLS]int{4, 3, 5, 2, 6, 1, 7, 0, 8}

// Empty places that would make a line of four for p.
holes :: proc(p, mask: u64) -> u64 {
	r := (p << 1) & (p << 2) & (p << 3)
	for s in ([3]uint{7, 6, 8}) {
		q := (p << s) & (p << (2 * s))
		r |= q & (p << (3 * s))
		r |= q & (p >> s)
		q = (p >> s) & (p >> (2 * s))
		r |= q & (p << s)
		r |= q & (p >> (3 * s))
	}
	return r & (BOARD ~ mask)
}

Search :: struct {
	nodes, cap: int,
}

@(private)
search :: proc(s: ^Search, me, foe: u64, depth, alpha0, beta: int) -> int {
	s.nodes += 1
	mask := me | foe
	open := (mask + BOTTOM) & BOARD
	if open == 0 {return 0}
	mine := holes(me, mask)
	if mine & open != 0 {return WIN + depth}
	theirs := holes(foe, mask)
	forced := theirs & open
	if forced != 0 {
		if forced & (forced - 1) != 0 {return -WIN - depth + 1}
		open = forced
	}
	if depth <= 0 || s.nodes > s.cap {return int(bits.count_ones(mine)) * 8 - int(bits.count_ones(theirs)) * 8}
	alpha := alpha0
	best := -2 * WIN
	for c in ORDER {
		m := open & (u64(0x3f) << uint(c * 7))
		if m == 0 {continue}
		v := -search(s, foe, me | m, depth - 1, -beta, -alpha)
		best = max(best, v)
		alpha = max(alpha, v)
		if alpha >= beta {break}
	}
	return best
}

@(private)
look :: proc(g: ^Game, depth, cap: int) -> int {
	me, foe := g.men[g.turn], g.men[1 - g.turn]
	mask := me | foe
	choice := -1
	s := Search{cap = cap}
	for d := min(depth, 2); d <= depth; d += 1 {
		pick, top, ties := -1, -16 * WIN, 0
		for c in ORDER {
			if !can_drop(g, c) {continue}
			m := bit(c, height(mask, c))
			v := lines(me | m) != 0 ? 2 * WIN : -search(&s, foe, me | m, d - 1, -2 * WIN, 2 - top / 8)
			// all else equal, the middle is worth a little more
			v = v * 8 + 4 - abs(c - 4)
			if v > top {
				top, pick, ties = v, c, 1
			} else if v == top {
				ties += 1
				if next(g, ties) == 0 {pick = c}
			}
		}
		if s.nodes > s.cap && choice >= 0 {break}
		choice = pick
		if abs(top) > WIN * 7 {break} // won or lost: no deeper look will change it
	}
	return choice
}

think :: proc(g: ^Game, level: Level) -> int {
	switch level {
	case .Learner:
		// sees a win, mostly sees yours, and otherwise plays anywhere near the middle
		me, foe := g.men[g.turn], g.men[1 - g.turn]
		mask := me | foe
		open := (mask + BOTTOM) & BOARD
		for want, i in ([2]u64{holes(me, mask) & open, holes(foe, mask) & open}) {
			if want != 0 && (i == 0 || next(g, 4) > 0) {return int(bits.count_trailing_zeros(want)) / 7}
		}
		for _ in 0 ..< 40 {
			c := (next(g, COLS) + next(g, COLS)) / 2
			if can_drop(g, c) {return c}
		}
	case .Club:
		return look(g, 3, 1 << 30)
	case .Master:
		return look(g, 14, 400_000)
	}
	return look(g, 1, 1 << 30)
}
