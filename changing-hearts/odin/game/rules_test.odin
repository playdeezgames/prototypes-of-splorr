#+build !js
package hearts

import "core:log"
import "core:testing"

@(test)
eleven :: proc(t: ^testing.T) {
	measure()
	testing.expect_value(t, far[START], 11)
	testing.expect_value(t, far[ALL], NEVER)
	n: [16]int
	never := 0
	for f in far {if f == NEVER {never += 1} else {n[f] += 1}}
	log.info("patterns by distance", n, "hopeless", never)
	testing.expect_value(t, never, 1)
}

@(test)
played :: proc(t: ^testing.T) {
	for l in Level {
		for s in 1 ..= 50 {
			g: Game
			start(&g, l, u64(s * 7919))
			f := far[g.board]
			testing.expect(t, f >= RANGE[l][0] && f <= RANGE[l][1])
			for !won(&g) {if !testing.expect(t, pick(&g, hint(&g))) {return}}
			testing.expect_value(t, g.turns, f)
			testing.expect(t, !undo(&g) && !pick(&g, 0))
		}
	}
	g: Game
	start(&g, .Listing, 1)
	testing.expect(t, !pick(&g, 0), "a dark heart cannot be picked")
	testing.expect(t, pick(&g, 4))
	testing.expect_value(t, g.board, Board(1 | 4 | 16 | 64 | 256))
	testing.expect(t, undo(&g) && g.board == START && g.turns == 2)
	testing.expect(t, pick(&g, 4))
	again(&g)
	testing.expect(t, g.board == START && g.turns == 4)
}
