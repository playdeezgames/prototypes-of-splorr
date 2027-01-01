#+build !js
package assault

import "core:log"
import "core:testing"

// How good a line-up looks: the sums of the battle it would bring, less a little for every move.
worth :: proc(g: ^Game, moves: int) -> (v: f32) {
	for c in 0 ..< 4 {
		l, lost, e := outcome(g.level, strength(g, c), facing(g, c))
		v += f32(l) * 4 + f32(e) * 0.5 - f32(min(lost, count(g, c))) * 6
		if l < 0 && g.line[c] + l <= -DEEP {v -= 200}
		if count(g, c) == 0 {v -= 60}
	}
	return v - f32(moves) * 1.5
}

// A careful player: takes the best move, or pair of moves, as long as there is one.
plan :: proc(g: ^Game) -> (moves: int) {
	for moves < 12 {
		best := worth(g, 0)
		pick: [3]int
		found := false
		try :: proc(g: ^Game, d: Div, a, b: int, by: int) {g.at[a][d] -= by; g.at[b][d] += by}
		for d in Div {for a in 0 ..< 5 {for b in 0 ..< 5 {
			if !can_move(g, d, a, b) {continue}
			try(g, d, a, b, 1)
			if v := worth(g, 1); v > best {best, pick, found = v, {int(d), a, b}, true}
			for e in Div {for x in 0 ..< 5 {for y in 0 ..< 5 {
				if !can_move(g, e, x, y) {continue}
				try(g, e, x, y, 1)
				if v := worth(g, 2); v > best {best, pick, found = v, {int(d), a, b}, true}
				try(g, e, x, y, -1)
			}}}
			try(g, d, a, b, -1)
		}}}
		if !found {return}
		moves += 1
		if move(g, Div(pick[0]), pick[1], pick[2]) != .None {return}
	}
	return
}

@(test)
campaigns :: proc(t: ^testing.T) {
	for level in Level {
		for planned in ([2]bool{false, true}) {
			ends: [Ending]int
			turns, moves, points: int
			for s in 1 ..= 300 {
				g: Game
				start(&g, level, u64(s * 7919))
				testing.expect_value(t, army(&g), 16)
				for g.ending == .None && g.turn < 60 { // a commander who moves nothing can stand still for ever
					if planned {moves += plan(&g)}
					battle(&g)
					for c in 0 ..< 5 {testing.expect(t, count(&g, c) <= FULL)}
				}
				if planned {testing.expect(t, g.ending != .None)}
				ends[g.ending] += 1
				turns += g.turn
				points += score(&g)
			}
			log.info(level, planned ? "planned" : "left alone", ends, "turns", turns / 300, "moves", moves / 300, "score", points / 300)
		}
	}
}

@(test)
sums :: proc(t: ^testing.T) {
	g := Game{enemy = ENEMY}
	for c in 0 ..< 4 {g.at[c][.Infantry] = 4}
	testing.expect_value(t, facing(&g, 0), 34)
	l, n, e := outcome(.Recruit, 32, 34)
	testing.expect(t, l == -1 && n == 0 && e == 0)
	l, n, e = outcome(.Recruit, 40, 34)
	testing.expect(t, l == 1 && n == 0 && e == 16)
	l, n, e = outcome(.Recruit, 8, 25)
	testing.expect(t, l == -1 && n == 2)
	l, n, e = outcome(.Veteran, 8, 25)
	testing.expect(t, l == -2 && n == 2)
}
