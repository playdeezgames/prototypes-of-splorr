#+build !js
package score4

import "core:log"
import "core:testing"

@(test)
grid :: proc(t: ^testing.T) {
	k: [16]bool
	testing.expect_value(t, total(&k), 0)
	for c in 0 ..< 4 {k[c] = true}
	testing.expect_value(t, total(&k), 1)
	for &c in k {c = true}
	testing.expect_value(t, total(&k), FULL)
}

// A player with a perfect finger that stops on any free place, and one that slips to the next bounce at times.
@(test)
rounds :: proc(t: ^testing.T) {
	for slip in ([4]int{0, 10, 25, 50}) {
		for wait in 0 ..< 2 { // 1: passes the upper rows by while the row below has room
			sum, full, top: int
			for s in 1 ..= 2000 {
				g: Game
				start(&g, u64(s * 7919))
				for g.phase != .Over {
					testing.expect(t, drop(&g))
					for g.phase == .Bounce {
						testing.expect(t, g.at >= 0 && g.at < 16)
						want := !g.kept[g.at]
						if want && wait == 1 && g.at < 12 && g.bounces < 6 {
							free := false
							for c in (g.at / 4 + 1) * 4 ..< 16 {if !g.kept[c] {free = true}}
							want = !free
						}
						if want {
							if random(&g, 100) < slip {bounce(&g)}
							if g.phase == .Bounce {stop(&g)}
						} else {bounce(&g)}
					}
				}
				n := g.score + bonus(&g)
				testing.expect(t, n <= 19 && g.shots >= 0)
				sum += n
				top = max(top, n)
				if g.score == FULL {full += 1}
			}
			log.info("slips", slip, "% waits", wait, "average x10", sum / 200, "full grids in 100", full / 20, "best", top)
		}
	}
}
