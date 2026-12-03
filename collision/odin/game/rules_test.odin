#+build !js
package collision

import "core:testing"
import "proto:trs80"

@(test)
the_road_streams_up :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, .Normal, .Light, .Long, 3)
	begin_run(&g)
	off := g.r - 960
	tick(&g)
	// the road printed on the bottom line has scrolled to line 14
	testing.expect_value(t, g.scr.c[14][off], u8(RAIL_L))
	testing.expect_value(t, g.scr.c[14][off + 27], u8(RAIL_R))
	testing.expect_value(t, g.scr.c[14][off + 10] == trs80.BLANK || g.scr.c[14][off + 10] == CAR_L || g.scr.c[14][off + 10] == CAR_R, true)
}

@(test)
the_road_bends_within_its_limits :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, .Normal, .Light, .Many, 5)
	begin_run(&g)
	for _ in 0 ..< 400 {
		g.a = (g.r - 960) + 10 // keep the car in the lane
		g.scr.c[1] = {}
		if tick(&g) {break}
		testing.expect(t, g.r >= 960 && g.r <= 995)
	}
}

@(test)
a_rail_under_the_car_crashes_it :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, .Normal, .Light, .Long, 7)
	begin_run(&g)
	for _ in 0 ..< 20 {tick(&g)}
	if g.phase == .Driving {
		// put the car over the left rail's line two rows down, which scrolls under it next
		g.a = (g.r - 960) + 1
		g.scr.c[2][g.a] = RAIL_L
		g.scr.c[2][g.a + 1] = RAIL_L
		testing.expect(t, tick(&g))
	}
	testing.expect_value(t, g.phase, Phase.Crashed)
	testing.expect_value(t, g.score[0][0], g.ct + g.cp * 5)
}

@(test)
cars_count_when_they_come_level :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, .Normal, .Light, .Long, 9)
	begin_run(&g)
	trs80.cls(&g.scr)
	g.scr.c[1][40] = CAR_L
	g.scr.c[1][41] = CAR_R
	g.a = 5
	testing.expect(t, !tick(&g))
	testing.expect_value(t, g.cp, 1)
}

@(test)
five_runs_each_then_over :: proc(t: ^testing.T) {
	g: Game
	init(&g, 2, .Fast, .Heavy, .Many, 11)
	for g.phase != .Over {
		next(&g)
		for g.phase == .Driving {tick(&g)}
	}
	testing.expect_value(t, g.run, RUNS)
	testing.expect(t, total(&g, 0) > 0 && total(&g, 1) > 0)
}
