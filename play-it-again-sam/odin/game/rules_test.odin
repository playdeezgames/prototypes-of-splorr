#+build !js
package game

import "core:testing"

@(test)
a_perfect_ear_wins :: proc(t: ^testing.T) {
	for way in ([2]Way{.Sam, .Backwards}) {
		for level in 1 ..= 4 {
			g: Game
			start(&g, way, level, u64(level) * 99)
			presses := 0
			for !g.over {
				press(&g, wanted(&g))
				presses += 1
			}
			n := level * 8
			testing.expect(t, g.won && g.n == n)
			testing.expect_value(t, presses, n * (n + 1) / 2)
		}
	}
}

@(test)
backwards_is_backwards :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Backwards, 1, 3)
	g.tune = {}
	g.tune[0], g.tune[1], g.tune[2], g.n = 1, 2, 3, 3
	testing.expect_value(t, press(&g, 3), Result.Right)
	testing.expect_value(t, press(&g, 2), Result.Right)
	testing.expect_value(t, press(&g, 1), Result.Round)
	testing.expect_value(t, g.n, 4)
	testing.expect_value(t, press(&g, (wanted(&g) + 1) % 4), Result.Wrong)
	testing.expect(t, g.over && !g.won)
}

@(test)
a_duel :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Duel, 1, 3)
	testing.expect_value(t, press(&g, 2), Result.Added)
	testing.expect_value(t, g.player, 1)
	testing.expect_value(t, press(&g, 2), Result.Your_Note)
	testing.expect_value(t, press(&g, 0), Result.Added)
	testing.expect_value(t, g.player, 0)
	testing.expect_value(t, press(&g, 2), Result.Right)
	testing.expect_value(t, press(&g, 1), Result.Wrong)
	testing.expect(t, g.over && g.player == 0) // the one who slipped
}

@(test)
all_four_notes_come_up :: proc(t: ^testing.T) {
	seen: [4]int
	for s in 1 ..= 200 {
		g: Game
		start(&g, .Sam, 1, u64(s) * 7919)
		seen[g.tune[0]] += 1
	}
	for n in seen {testing.expect(t, n > 25)}
}
