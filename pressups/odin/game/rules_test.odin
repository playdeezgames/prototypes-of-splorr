#+build !js
package pressups

import "core:log"
import "core:testing"
import "core:time"

@(test)
board :: proc(t: ^testing.T) {
	n: [3]int
	for s in 0 ..< ALL {n[owner(s) + 1] += 1}
	testing.expect_value(t, n, [3]int{29, 10, 10})
	g: Game
	start(&g, 1)
	testing.expect(t, !play(&g, 1)) // not a scoring square to begin with
	testing.expect(t, play(&g, 8))
	testing.expect(t, !play(&g, 8) && !play(&g, 10))
	testing.expect(t, play(&g, 1)) // the computer may be made to score for you
	testing.expect_value(t, g.score, [2]int{1, 0})
	testing.expect(t, play(&g, 0) && play(&g, 7))
	testing.expect_value(t, g.score, [2]int{1, 1})
}

match :: proc(t: ^testing.T, a, b: Level, games: int) -> (won: [2][3]int, slow: f64) {
	for i in 0 ..< games {
		g: Game
		start(&g, u64(i + 1) * 77, 0)
		side := i % 2 // the side a plays; side 0 always begins
		for !g.over {
			t0 := time.tick_now()
			m := best_move(&g, g.turn == side ? a : b)
			slow = max(slow, time.duration_milliseconds(time.tick_since(t0)))
			if !testing.expect(t, play(&g, m)) {return}
		}
		w := winner(&g)
		won[side][w < 0 ? 2 : w == side ? 0 : 1] += 1
	}
	return
}

@(test)
levels :: proc(t: ^testing.T) {
	a, _ := match(t, .Sharp, .Listing, 200)
	log.infof("Sharp against Listing, won lost tied: first %v, second %v", a[0], a[1])
	b, slow := match(t, .Master, .Sharp, 40)
	log.infof("Master against Sharp: first %v, second %v, slowest %.0f ms", b[0], b[1], slow)
	c, _ := match(t, .Master, .Master, 20)
	log.infof("Master against itself: %v %v", c[0], c[1])
	d, _ := match(t, .Listing, .Listing, 200)
	log.infof("Listing against itself: %v %v", d[0], d[1])
	testing.expect(t, a[0][0] + a[1][0] > 110)
	testing.expect(t, b[0][0] + b[1][0] > 24)
}
