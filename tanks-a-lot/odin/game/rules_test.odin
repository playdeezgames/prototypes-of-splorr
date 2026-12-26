#+build !js
package tanks

import "core:log"
import "core:testing"

match :: proc(a, b: Driver, seed: int) -> (hits: [2]int, time: f32) {
	g: Game
	start(&g, .Friend, u64(seed * 7919))
	for !g.over && g.time < 1200 {
		if g.rest > 0 {step(&g, {}, 1.0 / 60); continue}
		in_ := [2]Input{think(&g, 0, a, 1.0 / 60), think(&g, 1, b, 1.0 / 60)}
		step(&g, in_, 1.0 / 60)
	}
	return {g.tank[0].hits, g.tank[1].hits}, g.time
}

@(test)
drivers :: proc(t: ^testing.T) {
	for p in ([5][2]Driver{{.Recruit, .Sergeant}, {.Sergeant, .Recruit}, {.Sergeant, .Captain}, {.Captain, .Sergeant}, {.Captain, .Captain}}) {
		won: [2]int
		hits: [2]int
		time: f32
		for s in 1 ..= 30 {
			h, sec := match(p[0], p[1], s)
			testing.expect(t, h[0] == HITS || h[1] == HITS, "a match must end")
			won[h[0] == HITS ? 0 : 1] += 1
			hits += h
			time += sec
		}
		log.infof("%v against %v: matches %v, hits %v, %.0f seconds each", p[0], p[1], won, hits, time / 30)
		if p[0] < p[1] {testing.expect(t, won[1] > won[0])}
	}
}

@(test)
driving :: proc(t: ^testing.T) {
	for r in MAZE {testing.expect_value(t, len(r), W)}
	g: Game
	start(&g, .Friend, 1)
	// a turn left faces the wall, so nothing moves
	step(&g, {{left = true}, {}}, 0.01)
	testing.expect_value(t, g.tank[0].dir, 0)
	for _ in 0 ..< 60 {step(&g, {{forward = true}, {}}, 0.01)}
	testing.expect_value(t, g.tank[0].at, HOME[0])
	// along the top, and a shot down the right side
	g.tank[0].dir = 1
	for _ in 0 ..< 500 {step(&g, {{forward = true}, {}}, 0.01)}
	testing.expect_value(t, g.tank[0].at, [2]int{19, 1})
	step(&g, {{right = true}, {}}, 0.01)
	e: Events
	for _ in 0 ..< 100 {e += step(&g, {{fire = true}, {}}, 0.01)}
	testing.expect(t, .Hit in e && g.tank[0].hits == 1 && g.struck == 1)
	for g.rest > 0 {step(&g, {}, 0.01)}
	testing.expect_value(t, g.tank[0].at, HOME[0])
}
