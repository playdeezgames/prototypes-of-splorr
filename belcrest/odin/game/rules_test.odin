#+build !js
package belcrest

import "core:log"
import "core:math"
import "core:testing"

// Turns to where the pirate will be, closes in, fires when lined up; a slower eye sees it late.
bot :: proc(g: ^Game, still: bool, slop: f32) -> (i: Input) {
	d := toward(g.at, g.pirate)
	a := lead(d, g.pv - g.v, TORPEDO)
	want := math.atan2(a.y, a.x)
	off := math.mod(want - g.angle, 2 * math.PI)
	if off > math.PI {off -= 2 * math.PI} else if off < -math.PI {off += 2 * math.PI}
	i.right, i.left = off > 0.05, off < -0.05
	i.fire = abs(off) < slop && length(d) < 70
	i.thrust = !still && abs(off) < 0.5 && length(d) > 40 && length(g.v) < 45
	return
}

@(test)
duels :: proc(t: ^testing.T) {
	last := 1000
	for l in Level {
		sum: [3][2]int
		won := 0
		for s in 1 ..= 60 {
			for kind in 0 ..< 3 {
				g: Game
				start(&g, l, u64(s * 31))
				in_: Input
				n := 0
				for !g.over {
					if n % 12 == 0 && kind < 2 {in_ = bot(&g, kind == 1, 0.25)} // five looks a second
					n += 1
					step(&g, in_, 1.0 / 60)
					testing.expect(t, g.at.x >= 0 && g.at.x <= W && g.at.y >= 0 && g.at.y <= H)
				}
				sum[kind] += g.score
				if kind == 0 && g.score[0] > g.score[1] {won += 1}
			}
		}
		log.infof("%v: moving %v (won %d of 60), sitting still %v, doing nothing %v", l, sum[0] / 60, won, sum[1] / 60, sum[2] / 60)
		testing.expect(t, won <= last && sum[0][1] < 2 * sum[0][0] && sum[2][1] > 0)
		last = won
	}
}

@(test)
shots :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Listing, 3)
	g.pirate, g.pv, g.think = {150, 80}, {}, 100
	e: Events
	for _ in 0 ..< 60 {e += step(&g, {fire = true}, 1.0 / 60)}
	testing.expect(t, .Fired in e && .Hit in e && g.score[0] == 1)
	testing.expect_value(t, toward({5, 5}, {275, 150}), [2]f32{-10, -10})
}
