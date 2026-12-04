#+build !js
package engineer

import "core:testing"

@(test)
the_canyon_and_the_guide :: proc(t: ^testing.T) {
	g: Game
	init(&g, 5)
	testing.expect(t, point(&g, 0, 6) && point(&g, 127, 8)) // the blocks
	testing.expect(t, point(&g, 60, 43)) // the floor
	testing.expect(t, point(&g, 6, 8) && point(&g, 120, 8)) // the walls' tops
	testing.expect(t, !point(&g, 60, 20))
	testing.expect_value(t, g.phase, Phase.Guide)
	testing.expect(t, g.m >= 41 && g.m <= 90)
	// the guide drops: walk it down until it meets something
	for !move_guide(&g, .Down) {}
	testing.expect_value(t, g.phase, Phase.Choose)
	testing.expect(t, point(&g, g.m, g.n + 1))
}

@(test)
a_beam_needs_its_right_end_held :: proc(t: ^testing.T) {
	g: Game
	init(&g, 9)
	// a rising beam from the floor in open air can't be held up at its right end
	g.phase = .Choose
	g.m, g.n = 60, 42
	g.iy = 42
	g.ix = 100
	before := g.px
	testing.expect_value(t, set_beam(&g, .Rising), Beam_Verdict.Unsupported)
	testing.expect(t, g.px == before)
	testing.expect_value(t, g.day, 1)
	// a post always stands
	g.phase = .Choose
	g.m, g.n = 60, 42
	testing.expect_value(t, set_beam(&g, .Post), Beam_Verdict.Set)
	testing.expect(t, point(&g, 60, 42) && point(&g, 62, 41))
	testing.expect_value(t, g.phase, Phase.Inspecting)
}

@(test)
no_beam_above_his_feet :: proc(t: ^testing.T) {
	g: Game
	init(&g, 3)
	g.phase = .Choose
	g.n = g.iy - 1
	testing.expect_value(t, set_beam(&g, .Flat), Beam_Verdict.Above_Inspector)
	testing.expect_value(t, g.day, 0)
	testing.expect_value(t, g.phase, Phase.Guide)
}

@(test)
the_inspector_walks_and_the_bridge_finishes :: proc(t: ^testing.T) {
	g: Game
	init(&g, 11)
	start_inspection(&g)
	for inspect_step(&g) {
		testing.expect(t, g.ix >= 2 && g.ix <= 125 && g.iy <= 43)
	}
	testing.expect_value(t, g.phase, Phase.Guide)
	for x in 8 ..= 119 {put(&g, x, 7, .Beam)}
	testing.expect(t, finished(&g))
	start_inspection(&g)
	g.steps = 1
	inspect_step(&g)
	testing.expect_value(t, g.phase, Phase.Done)
}
