#+build !js
package numbers

import "core:log"
import "core:testing"

@(test)
boards :: proc(t: ^testing.T) {
	for colors in 1 ..= 3 {
		times: [4]int
		for s in 1 ..= 200 {
			g: Game
			start(&g, colors, s % 2 == 0, u64(s * 7919))
			testing.expect_value(t, g.goal, colors * 50 + 50)
			for c in 0 ..< N * N {
				times[g.times[c]] += 1
				testing.expect(t, g.digit[c] >= 1 && g.digit[c] <= 9)
				if s % 2 == 0 {testing.expect(t, g.digit[c] == g.digit[80 - c] && g.times[c] == g.times[80 - c])}
			}
		}
		log.info("colors", colors, "squares once, twice, three times", times[1:])
	}
}

@(test)
levels :: proc(t: ^testing.T) {
	for a in 1 ..= 5 {
		for b in 1 ..< a {
			won: [3]int
			moves, longest: int
			for s in 1 ..= 300 {
				g: Game
				start(&g, s % 3 + 1, s % 2 == 0, u64(s * 104729))
				for !g.over {
					if !testing.expect(t, move(&g, think(&g, g.turn == 0 ? a : b))) {return}
					if !testing.expect(t, g.moves < 1000) {return}
				}
				won[g.winner + 1] += 1
				moves += g.moves
				longest = max(longest, g.moves)
			}
			log.info("level", a, "against", b, "won", won[1], "lost", won[2], "tied", won[0], "moves", moves / 300, "longest", longest)
		}
	}
}
