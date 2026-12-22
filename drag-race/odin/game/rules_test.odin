#+build !js
package drag_race

import "core:fmt"
import "core:testing"

@(test)
gears_and_tachometer :: proc(t: ^testing.T) {
	c: Car
	reset(&c, 1)
	advance(&c, true, 0)
	testing.expect_value(t, c.t, 9)
	testing.expect_value(t, c.s, 1)
	advance(&c, true, 2) // shifting while accelerating does nothing
	testing.expect_value(t, c.gear, 1)
	advance(&c, false, 2)
	testing.expect_value(t, c.gear, 2)
	testing.expect_value(t, c.t, 10)
	advance(&c, false, 1) // no downshifting
	testing.expect_value(t, c.gear, 2)
	advance(&c, true, 0)
	testing.expect_value(t, c.t, f32(8.5 + 3.3))
}

@(test)
holding_it_down_blows_the_engine :: proc(t: ^testing.T) {
	for seed in 1 ..= 50 {
		c: Car
		reset(&c, u64(seed * 7919))
		for !done(&c) {advance(&c, true, 0)}
		testing.expect(t, c.blown)
		testing.expect(t, c.blow_rpm > 10200 && c.blow_rpm <= 11800)
		testing.expect(t, c.step <= 13)
	}
}

@(test)
the_drivers_are_in_order :: proc(t: ^testing.T) {
	sum: [Driver]f32
	dist: [Driver]f32
	for d in Driver {
		if d == .Alone {continue}
		for seed in 1 ..= 300 {
			c: Car
			reset(&c, u64(seed * 104729))
			for !done(&c) {
				gas, shift := drive(&c, d)
				advance(&c, gas, shift)
			}
			testing.expect(t, !c.blown)
			testing.expect_value(t, c.step, STEPS)
			sum[d] += c.s * 4 / 300
			dist[d] += c.distance / 300
		}
	}
	fmt.println("average mph", sum, "distance", dist)
	testing.expect(t, dist[.Rookie] < dist[.Regular] && dist[.Regular] < dist[.Pro])
	testing.expect(t, sum[.Pro] > 125)
}

@(test)
over_130_can_be_reached :: proc(t: ^testing.T) {
	// the best plan of tachometer limits, with luck on the engine's side
	best: f32
	for l1 in 40 ..= 55 do for l2 in 40 ..= 55 do for l3 in 40 ..= 55 {
		c: Car
		reset(&c, u64(l1 * 1000003 + l2 * 1009 + l3))
		lim := [5]f32{0, f32(l1), f32(l2), f32(l3), 55}
		for !done(&c) {
			if c.t + UP_T[c.gear] > lim[c.gear] {advance(&c, false, c.gear < 4 ? c.gear + 1 : 0)} else {advance(&c, true, 0)}
		}
		if !c.blown {best = max(best, c.s * 4)}
	}
	fmt.println("best found", best)
	testing.expect(t, best > 130)
}
