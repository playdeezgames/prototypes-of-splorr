#+build !js
package game

import "core:fmt"
import "core:testing"
import "core:time"

@(test)
four_in_any_direction :: proc(t: ^testing.T) {
	Case :: struct {
		moves: []int,
		won:   int,
	}
	for k in ([]Case {
			{{0, 1, 0, 1, 0, 1, 0}, 0}, // up
			{{0, 0, 1, 1, 2, 2, 3}, 0}, // across
			{{8, 5, 8, 5, 7, 5, 7, 5}, 1},
			{{5, 6, 6, 7, 7, 8, 7, 8, 8, 0, 8}, 0}, // aslant, to the last column
			{{3, 2, 2, 1, 1, 0, 1, 0, 0, 8, 0}, 0},
			{{0, 1, 2, 3, 4, 5, 6, 7}, -1},
			{{0, 0, 0, 0, 0, 0, 1}, -1}, // up one column and into the next is no line
		}) {
		g: Game
		start_match(&g, 1)
		for m in k.moves {testing.expect(t, drop(&g, m))}
		testing.expectf(t, g.won == k.won, "%v: %d", k.moves, g.won)
		testing.expect(t, g.over == (k.won >= 0))
	}
}

@(test)
full_columns_and_ties :: proc(t: ^testing.T) {
	g: Game
	start_match(&g, 1)
	for _ in 0 ..< 6 {testing.expect(t, drop(&g, 0))}
	testing.expect(t, !drop(&g, 0) && !drop(&g, 9) && g.count == 6)
	ties := 0
	for seed in 1 ..= 60 {
		start_match(&g, u64(seed) * 7919)
		for !g.over {
			// neither side completes a line if it can help it
			mask := g.men[0] | g.men[1]
			c := next(&g, COLS)
			for k in 0 ..< COLS {
				d := (c + k) % COLS
				if can_drop(&g, d) && lines(g.men[g.turn] | bit(d, height(mask, d))) == 0 {c = d; break}
			}
			if !drop(&g, c) {for d in 0 ..< COLS {if drop(&g, d) {break}}}
		}
		if g.won < 0 {
			ties += 1
			testing.expect(t, g.count == 54 && g.score == {})
		}
	}
	testing.expect(t, ties > 0)
	next_game(&g)
	testing.expect(t, g.turn == 1 && g.count == 0)
}

play :: proc(a, b: Level, games: int) -> (wins: [2]int, slowest: time.Duration) {
	g: Game
	start_match(&g, 99)
	for _ in 0 ..< games {
		for !g.over {
			t0 := time.now()
			c := think(&g, g.turn == 0 ? a : b)
			slowest = max(slowest, time.since(t0))
			assert(drop(&g, c))
		}
		next_game(&g)
	}
	return g.score, slowest
}

@(test)
learner_and_club :: proc(t: ^testing.T) {
	w, _ := play(.Learner, .Club, 100)
	fmt.println("Learner, Club:", w)
	testing.expect(t, w[1] > 75 && w[0] > 0)
}

@(test)
club_and_master :: proc(t: ^testing.T) {
	w, slow := play(.Club, .Master, 24)
	fmt.println("Club, Master:", w, slow)
	testing.expect(t, w[1] > w[0] * 3)
}
