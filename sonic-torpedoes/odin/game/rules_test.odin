#+build !js
package game

import "core:fmt"
import "core:testing"

// Would a torpedo fired now hit?
sure :: proc(g: ^Game) -> bool {
	h := g^
	if !fire(&h) {return false}
	for h.q > 0 && !h.over {
		#partial switch advance(&h) {
		case .Hit:
			return true
		case .Passed:
			return false
		}
	}
	return false
}

@(test)
a_perfect_shot_and_a_blind_one :: proc(t: ^testing.T) {
	for class in Class {
		best, worst, blind := 0, 99, 0
		for seed in 1 ..= 100 {
			g: Game
			start(&g, class, u64(seed) * 7919)
			for !g.over {
				if can_fire(&g) && sure(&g) {fire(&g)}
				advance(&g)
			}
			best, worst = max(best, g.hits), min(worst, g.hits)
			testing.expect(t, g.hits + g.shots == SHOTS)
			start(&g, class, u64(seed) * 7919)
			for !g.over {
				if can_fire(&g) && next(&g, 20) == 0 {fire(&g)}
				advance(&g)
			}
			blind += g.hits
		}
		fmt.printfln("%v: perfect %d to %d, blind %.1f", class, worst, best, f32(blind) / 100)
		testing.expect(t, best == SHOTS && worst >= 14 && blind < 900)
	}
}

@(test)
the_last_torpedo_counts :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Patrol, 5)
	g.shots = 1
	for !sure(&g) {advance(&g)}
	fire(&g)
	testing.expect(t, g.shots == 0 && !g.over)
	last: Event
	for !g.over {last = advance(&g)}
	testing.expect(t, g.hits == 1 && last == .No_Shots)
	testing.expect(t, rating(7) == "GRANNY" && rating(8) == "FAIR" && rating(20) == "ACE SHOT")
}
