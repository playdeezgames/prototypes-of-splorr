#+build !js
package tank

import "core:testing"

@(test)
the_start_is_the_listings :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	testing.expect(t, fits(g.t[BLACK].x, g.t[BLACK].y))
	testing.expect(t, fits(g.t[WHITE].x, g.t[WHITE].y))
	testing.expect_value(t, g.t[BLACK].dir, 3)
	testing.expect_value(t, g.t[WHITE].dir, 7)
	testing.expect_value(t, g.time, TIME)
}

@(test)
walls_and_barriers_stop_a_tank :: proc(t: ^testing.T) {
	// the listing's forbidden squares: north from P=328 (row 5, column 4) runs into the barrier
	testing.expect(t, fits(4, 5))
	testing.expect(t, !fits(4, 4))
	testing.expect(t, !fits(2, 1))
	testing.expect(t, !fits(30, 5))
	g: Game
	init(&g, .Two_Players, 1)
	g.t[BLACK].dir = 0 // north, against the top wall
	g.num_x, g.num_y = 20, 8
	keys: [2]Keys
	keys[BLACK].fwd = true
	tick(&g, keys)
	testing.expect_value(t, g.t[BLACK].y, 2)
}

@(test)
driving_leaves_tracks_and_scores :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	g.t[BLACK].dir = 2 // east
	g.num_x, g.num_y, g.num_v = 7, 3, 6
	keys: [2]Keys
	keys[BLACK].fwd = true
	tick(&g, keys) // black's pass: to column 4
	testing.expect_value(t, g.t[BLACK].x, 4)
	testing.expect_value(t, g.trail[2][2], u8('B'))
	testing.expect_value(t, g.t[BLACK].score, 0)
	tick(&g, keys) // white's pass
	tick(&g, keys) // black to column 6, covering (7,3)
	testing.expect_value(t, g.t[BLACK].score, 6)
	testing.expect_value(t, g.last_score, BLACK)
}

@(test)
the_clock_ends_it :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 2)
	keys: [2]Keys
	for _ in 0 ..< TIME {tick(&g, keys)}
	testing.expect(t, g.over)
}

@(test)
the_sergeant_collects :: proc(t: ^testing.T) {
	for kind in Kind.Recruit ..= Kind.Sergeant {
		g: Game
		init(&g, kind, 7)
		keys: [2]Keys
		for !g.over {tick(&g, keys)}
		testing.expectf(t, g.t[WHITE].score > 20, "%v scored only %d", kind, g.t[WHITE].score)
	}
}
