#+build !js
package balloon

import "core:log"
import "core:testing"

fly :: proc(g: ^Game, limit := 200000) -> int {
	n := 0
	for g.phase != .Over && n < limit {
		switch g.phase {
		case .Briefing:
			begin_flight(g)
		case .Flying:
			if cur(g).computer {computer_act(g)}
			advance(g)
		case .Turn_Over, .Landed:
			next_turn(g)
		case .Over:
		}
		n += 1
	}
	return n
}

@(test)
the_sun_table_is_line_80s :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, {true}, {150000}, 1)
	testing.expect_value(t, g.s[0], 100.0)
	testing.expect_value(t, g.s[5], 0.0)
	testing.expect_value(t, g.s[8], 0.0)
	testing.expect_value(t, g.s[11], 10.0)
	testing.expect_value(t, g.s[21], 110.0)
	testing.expect_value(t, g.s[22], 110.0)
	testing.expect_value(t, g.s[24], 90.0)
}

@(test)
the_start_is_maine_and_paris_is_land :: proc(t: ^testing.T) {
	testing.expect(t, on_land(START_X, START_Y))
	testing.expect(t, on_land(PARIS_X, PARIS_Y))
	testing.expect(t, !on_land(60, 22)) // mid-Atlantic
}

@(test)
turns_alternate_night_and_day :: proc(t: ^testing.T) {
	g: Game
	init(&g, 2, {false, false}, {150000, 150000}, 3)
	testing.expect_value(t, g.u, 0)
	testing.expect_value(t, g.hr, 0)
	testing.expect(t, !g.show_positions)
	hours: [6]int
	pos: [6]bool
	for i in 0 ..< 6 {
		hours[i] = g.hr
		pos[i] = g.show_positions
		// hold each balloon up with ballast so nobody lands
		begin_flight(&g)
		for g.phase == .Flying {
			if g.substep == 1 && g.ar < 20 {
				for _ in 0 ..< 3 {drop_ballast(&g)}
			}
			advance(&g)
		}
		if g.phase == .Over {break}
		next_turn(&g)
	}
	// balloon 1 night, balloon 2 night, then both day, then both night
	testing.expect_value(t, hours[0], 0)
	testing.expect_value(t, hours[1], 0)
	testing.expect_value(t, hours[2], 12)
	testing.expect_value(t, hours[3], 12)
	testing.expect_value(t, hours[4], 0)
	testing.expect(t, pos[2]) // the morning chart
	testing.expect(t, !pos[4])
}

@(test)
ballast_stops_at_the_gondola :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, {false}, {150000}, 5)
	begin_flight(&g)
	for _ in 0 ..< 70 {drop_ballast(&g)}
	testing.expect_value(t, cur(&g).b, BASE_WEIGHT)
	testing.expect(t, .Ballast_Gone in g.events)
}

@(test)
doing_nothing_comes_down_the_first_night :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1, {false}, {150000}, 7)
	fly(&g)
	bl := &g.bl[0]
	testing.expect(t, bl.down)
	testing.expectf(t, bl.tt < 13, "aloft %v hours", bl.tt)
}

@(test)
the_computer_crosses :: proc(t: ^testing.T) {
	crossed := 0
	near := 0
	for seed in u64(1) ..< 21 {
		g: Game
		init(&g, 1, {true}, {150000}, seed * 2 + 1)
		fly(&g)
		bl := &g.bl[0]
		log.infof("seed %d: %v at (%.1f,%.1f) %.0f mi from Paris after %.0f h, %.0f mi flown, %v, ballast %d gas %d",
			seed, bl.ended, bl.x, bl.y, to_paris(bl), bl.tt, bl.td, bl.touchdown, bl.ballast_used, bl.gas_used)
		if bl.x > 90 {crossed += 1}
		if bl.ended == .Land && to_paris(bl) < 400 {near += 1}
	}
	testing.expectf(t, crossed >= 14, "crossed %d of 20", crossed)
	testing.expectf(t, near >= 8, "near Paris %d of 20", near)
}
