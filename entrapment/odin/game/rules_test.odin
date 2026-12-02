#+build !js
package entrapment

import "core:testing"

@(test)
the_board_is_the_listings :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	testing.expect(t, is_lit(&g, 0, 20))
	testing.expect(t, is_lit(&g, 1, 20))
	testing.expect(t, is_lit(&g, 126, 20))
	testing.expect(t, is_lit(&g, 127, 20))
	testing.expect(t, is_lit(&g, 50, TOP))
	testing.expect(t, is_lit(&g, 50, 47))
	testing.expect(t, !is_lit(&g, 2, 20))
	testing.expect_value(t, g.p[0].x, 10)
	testing.expect_value(t, g.p[1].y, 40)
}

@(test)
players_sit_until_they_steer :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	for _ in 0 ..< 100 {tick(&g)}
	testing.expect_value(t, g.outcome, Outcome.Playing)
	testing.expect_value(t, g.p[0].x, 10)
	steer(&g, 0, .Right)
	tick(&g)
	testing.expect_value(t, g.p[0].x, 11)
	testing.expect(t, is_lit(&g, 11, 10))
}

@(test)
the_border_loses :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	steer(&g, 0, .Up)
	for _ in 0 ..< 10 {tick(&g)}
	testing.expect_value(t, g.outcome, Outcome.Right_Wins)
	testing.expect_value(t, g.wins[1], 1)
	testing.expect_value(t, g.p[0].y, TOP + 1)
}

@(test)
reversing_into_your_own_line_loses :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	steer(&g, 1, .Left)
	tick(&g)
	tick(&g)
	steer(&g, 1, .Right)
	tick(&g)
	testing.expect_value(t, g.outcome, Outcome.Left_Wins)
}

@(test)
meeting_head_on_is_a_draw :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1)
	g.p[1].x, g.p[1].y = 14, 10
	g.lit[40][120] = 0
	g.lit[10][14] = 3
	steer(&g, 0, .Right)
	steer(&g, 1, .Left)
	tick(&g) // 11 and 13
	tick(&g) // both want 12
	testing.expect_value(t, g.outcome, Outcome.Draw)
	testing.expect_value(t, g.draws, 1)
}

@(test)
the_house_rule_ends_sitting :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 1, true)
	steer(&g, 1, .Left)
	for _ in 0 ..< HALFWAY - 1 {tick(&g)}
	testing.expect_value(t, g.outcome, Outcome.Playing)
	tick(&g)
	testing.expect_value(t, g.outcome, Outcome.Right_Wins)
	testing.expect_value(t, g.sat_out, 0)
}

play_out :: proc(g: ^Game, left_turns: bool) -> int {
	steer(g, 0, .Right)
	n := 0
	for g.outcome == .Playing && n < 6000 {
		if left_turns {
			// a careful left player: turns when blocked
			me := g.p[0]
			if is_lit(g, me.x + DX[me.dir], me.y + DY[me.dir]) {
				for d in Dir.Up ..= Dir.Right {
					if d != OPPOSITE[me.dir] && !is_lit(g, me.x + DX[d], me.y + DY[d]) {steer(g, 0, d); break}
				}
			}
		}
		tick(g)
		n += 1
	}
	return n
}

@(test)
the_computers_survive_a_while :: proc(t: ^testing.T) {
	for kind in Kind.Rookie ..= Kind.Ace {
		g: Game
		total := 0
		for seed in u64(1) ..< 20 {
			init(&g, kind, seed)
			total += play_out(&g, true)
		}
		testing.expectf(t, total / 19 > 60, "%v lasted only %d steps", kind, total / 19)
	}
}

@(test)
ace_beats_rookie_against_the_same_player :: proc(t: ^testing.T) {
	won: [Kind]int
	for kind in Kind.Rookie ..= Kind.Ace {
		g: Game
		for seed in u64(1) ..< 41 {
			init(&g, kind, seed)
			play_out(&g, true)
			if g.outcome == .Right_Wins {won[kind] += 1}
		}
	}
	testing.expectf(t, won[.Ace] > won[.Rookie], "ace %d, rookie %d", won[.Ace], won[.Rookie])
}
