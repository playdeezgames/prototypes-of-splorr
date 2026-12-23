#+build !js
package game

import "core:fmt"
import "core:testing"

men :: proc(b: ^Board, s: int) -> (n: int) {
	for p in 0 ..= 25 {
		n += int(b[s][p])
		if b[s][p] < 0 {return -1}
	}
	return
}

@(test)
the_opening :: proc(t: ^testing.T) {
	b := setup()
	testing.expect_value(t, pips(&b, 0), 167)
	testing.expect_value(t, pips(&b, 1), 167)
	for p in 1 ..= 24 {testing.expect(t, b[0][p] == 0 || b[1][25 - p] == 0)}
	out := make([]Turn, MAX_TURNS)
	defer delete(out)
	// the positions a first roll can reach, counted by hand
	testing.expect_value(t, turns(&b, 0, 3, 1, out), 16)
	testing.expect_value(t, turns(&b, 0, 6, 5, out), 7)
}

@(test)
forced_moves :: proc(t: ^testing.T) {
	out := make([]Turn, MAX_TURNS)
	defer delete(out)
	list: [dynamic; 64]Move
	// one man, and only one die can be played: it must be the larger
	b: Board
	b[0][1] = 1
	b[0][OFF] = 14
	b[1][25 - 12] = 2 // where 6 and 5 both end
	b[1][OFF] = 13
	legal(&b, 0, {6, 5}, &list)
	testing.expect(t, len(list) == 1 && list[0].die == 6)
	n := turns(&b, 0, 5, 6, out)
	testing.expect(t, n == 1 && out[0].board[0][7] == 1)
	// from the bar first, and shut out if every point is made
	b = setup()
	b[0][1] = 1
	b[0][BAR] = 1
	legal(&b, 0, {6, 2}, &list)
	for m in list {testing.expect(t, m.from == BAR && m.die == 2)}
	testing.expect_value(t, len(list), 1)
	// bearing off with a larger die only from the hindmost
	b = {}
	b[0][21], b[0][23], b[0][OFF] = 1, 1, 13
	b[1][OFF], b[1][1] = 14, 1
	legal(&b, 0, {6}, &list)
	testing.expect(t, len(list) == 1 && list[0].from == 21 && list[0].to == OFF)
}

// The page moves a man at a time and the computer a turn at a time: they must agree.
@(test)
both_ways_agree :: proc(t: ^testing.T) {
	out := make([]Turn, MAX_TURNS)
	ends := make([dynamic]Board)
	defer delete(out)
	defer delete(ends)
	walk :: proc(b: ^Board, s: int, dice: []int, ends: ^[dynamic]Board) {
		list: [dynamic; 64]Move
		legal(b, s, dice, &list)
		if len(list) == 0 {
			for &e in ends {if e == b^ {return}}
			append(ends, b^)
			return
		}
		for m in list {
			c := b^
			apply(&c, s, m)
			rest: [4]int
			n := 0
			used := false
			for d in dice {if d == m.die && !used {used = true} else {rest[n] = d; n += 1}}
			walk(&c, s, rest[:n], ends)
		}
	}
	rng: u64 = 77
	for _ in 0 ..< 12 {
		b := setup()
		s := 0
		for ply in 0 ..< 60 {
			x, y := die(&rng), die(&rng)
			n := turns(&b, s, x, y, out)
			testing.expect(t, n < MAX_TURNS)
			if x != y {
				clear(&ends)
				walk(&b, s, {x, y}, &ends)
				testing.expectf(t, len(ends) == n, "ply %d roll %d %d: %d by hand, %d by turn", ply, x, y, len(ends), n)
				for i in 0 ..< n {
					ok := false
					for &e in ends {if e == out[i].board {ok = true; break}}
					testing.expect(t, ok)
				}
			}
			b = out[next(&rng) % u64(n)].board
			testing.expect(t, men(&b, 0) == MEN && men(&b, 1) == MEN)
			if won(&b, s) > 0 {break}
			s = 1 - s
		}
	}
}

match :: proc(p: [2]Level, games: int, seed: u64) -> (wins, points: [2]int, rolls: int) {
	out := make([]Turn, MAX_TURNS)
	defer delete(out)
	rng := seed
	for g in 0 ..< games {
		b := setup()
		s := g % 2
		for {
			x, y := die(&rng), die(&rng)
			b = choose(&b, s, x, y, p[s], &rng, out).board
			rolls += 1
			if k := won(&b, s); k > 0 {wins[s] += 1; points[s] += k; break}
			s = 1 - s
		}
	}
	return
}

@(test)
each_level_beats_the_last :: proc(t: ^testing.T) {
	N :: 400
	a, ap, r1 := match({.Learner, .Adams}, N, 31337)
	b, bp, r2 := match({.Adams, .Sharp}, N, 4242)
	fmt.printfln("Learner %d Adams %d (points %v), %d rolls a game", a[0], a[1], ap, r1 / N)
	fmt.printfln("Adams %d Sharp %d (points %v), %d rolls a game", b[0], b[1], bp, r2 / N)
	testing.expect(t, a[1] > N * 55 / 100)
	testing.expect(t, b[1] > N * 58 / 100)
}
