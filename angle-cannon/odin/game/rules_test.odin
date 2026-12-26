#+build !js
package angle_cannon

import "core:log"
import "core:testing"

@(test)
geometry :: proc(t: ^testing.T) {
	// up from (x, 38) to (x + 37, 1) and down to the wall, as line 230 draws it
	for x in 5 ..= 40 {
		over := x + FLOOR - CEILING
		testing.expect_value(t, CEILING + WALL - over, int(lands(f32(x))))
	}
	// every place a target can be can be hit
	for y in 2 ..= 36 {
		x := 43 - f32(y + 1)
		testing.expect(t, x > LEFT && x < RIGHT)
	}
}

// Aims a little off by some squares.
play :: proc(level: Level, seed: u64, off: int, spray := false) -> Game {
	g: Game
	start(&g, level, seed)
	time, wait: f32
	aim := f32(rnd(&g, off * 2 + 1) - off)
	for !g.over && time < 400 {
		time += 1.0 / 60
		wait -= 1.0 / 60
		if e := step(&g, 1.0 / 60); e == .Landed {aim = f32(rnd(&g, off * 2 + 1) - off)}
		at := false
		for y in g.target {if abs(lands(g.x) - f32(y + 1) - aim) < 0.3 {at = true}}
		if wait <= 0 && (at || spray) && fire(&g) {wait = 0.25}
	}
	return g
}

@(test)
games :: proc(t: ^testing.T) {
	for l in Level {
		sum: [4][3]int
		for s in 1 ..= 50 {
			for off, i in ([3]int{0, 2, 4}) {
				g := play(l, u64(s), off)
				testing.expect(t, g.over)
				sum[i] += {g.hits, g.misses, g.passes}
			}
			g := play(l, u64(s), 0, true)
			sum[3] += {g.hits, g.misses, g.passes}
		}
		log.infof("%v: hits, misses and passes: true %v, two off %v, four off %v, spraying %v", l, sum[0] / 50, sum[1] / 50, sum[2] / 50, sum[3] / 50)
		testing.expect(t, sum[0][0] > sum[1][0] && sum[1][0] > sum[3][0])
	}
}
