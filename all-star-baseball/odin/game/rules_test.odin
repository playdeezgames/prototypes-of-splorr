#+build !js
package baseball

import "core:log"
import "core:testing"
import "proto:trs80"

@(test)
the_field_is_drawn :: proc(t: ^testing.T) {
	g: Game
	init(&g, "VISITORS", "HOME", {false, false}, 1)
	testing.expect_value(t, trs80.peek(&g.scr, 606), u8(191))
	testing.expect(t, trs80.point(&g.scr, 69, 26))
	testing.expect_value(t, g.phase, Phase.Pitch_Wait)
	testing.expect_value(t, batting(&g), 0)
}

// Pitches a change-up and swings when the ball reaches row `at`.
swing_at :: proc(g: ^Game, at: int) {
	pitch(g, .Change_Up)
	for g.phase == .Pitch {
		if g.y == at && g.s == 0 {batter_key(g, .Hit)}
		tick(g, 0)
	}
}

@(test)
a_well_timed_swing_meets_the_ball :: proc(t: ^testing.T) {
	g: Game
	init(&g, "V", "H", {false, false}, 2)
	swing_at(&g, 26)
	testing.expect_value(t, g.phase, Phase.Hit_Flight)
	testing.expect_value(t, g.at_bats[1], 1)
}

@(test)
a_late_swing_strikes_out :: proc(t: ^testing.T) {
	g: Game
	init(&g, "V", "H", {false, false}, 2)
	swing_at(&g, 30)
	testing.expect_value(t, g.phase, Phase.Result)
	testing.expect_value(t, g.outs, 1)
	testing.expect_value(t, g.msg[2], "STRUCK OUT !")
}

@(test)
a_bunt_always_meets_it :: proc(t: ^testing.T) {
	g: Game
	init(&g, "V", "H", {false, false}, 3)
	pitch(&g, .Fastball)
	batter_key(&g, .Bunt)
	for g.phase == .Pitch {tick(&g, 0)}
	testing.expect_value(t, g.phase, Phase.Bunt)
	for g.phase == .Bunt {tick(&g, 0)}
	testing.expect_value(t, g.phase, Phase.Result)
}

@(test)
runners_go_round :: proc(t: ^testing.T) {
	g: Game
	init(&g, "V", "H", {false, false}, 4)
	g.on1, g.on3 = true, true
	g.ht = 2
	advance(&g)
	testing.expect_value(t, g.r, 1)
	testing.expect(t, g.on2 && g.on3 && !g.on1)
	g.ht = 4
	advance(&g)
	testing.expect_value(t, g.r, 4)
	testing.expect(t, !g.on1 && !g.on2 && !g.on3)
}

@(test)
three_outs_end_the_half :: proc(t: ^testing.T) {
	g: Game
	init(&g, "V", "H", {false, false}, 5)
	for _ in 0 ..< 3 {
		swing_at(&g, 31)
		next(&g)
	}
	testing.expect_value(t, g.phase, Phase.Half_Over)
	next(&g)
	testing.expect_value(t, g.half, 2)
	testing.expect_value(t, batting(&g), 1)
}

@(test)
the_computers_play_nine :: proc(t: ^testing.T) {
	for seed in u64(1) ..< 9 {
		g: Game
		init(&g, "V", "H", {true, true}, seed * 2 + 1)
		n := 0
		for g.phase != .Over && n < 200000 {
			n += 1
			switch g.phase {
			case .Pitch_Wait:
				pitch(&g, cpu_pitch(&g))
			case .Result, .Half_Over:
				next(&g)
			case .Pitch, .Hit_Flight, .Fly, .Ground, .Bunt:
				tick(&g, 0)
			case .Over:
			}
		}
		testing.expect_value(t, g.phase, Phase.Over)
		v, h := total(&g, 0), total(&g, 1)
		testing.expect(t, v != h)
		testing.expect(t, g.half >= 17)
		hits := 0
		for i in 1 ..= g.half {hits += g.hits[i]}
		log.infof("seed %d: %d-%d after %d halves, %d hits", seed, v, h, g.half, hits)
		testing.expect(t, hits > 3)
	}
}
