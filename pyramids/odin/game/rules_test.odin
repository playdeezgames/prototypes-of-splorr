#+build !js
package pyramids

import "core:testing"

@(test)
the_triangle_has_36_jumps :: proc(t: ^testing.T) {
	_, n := all_jumps()
	testing.expect_value(t, n, 36)
	// 1 jumps over 2 into 4 and over 3 into 6 (0-based 0, 1, 3 and 0, 2, 5)
	_, ok := find_jump(0, 3)
	testing.expect(t, ok)
	_, ok = find_jump(0, 5)
	testing.expect(t, ok)
	_, ok = find_jump(0, 4)
	testing.expect(t, !ok)
}

@(test)
a_jump_needs_all_three :: proc(t: ^testing.T) {
	g: Game
	init(&g)
	testing.expect(t, remove_first(&g, 0))
	testing.expect_value(t, move(&g, 4, 0), Verdict.Bad_Jump) // 5 into 1 is not a line
	testing.expect_value(t, move(&g, 3, 0), Verdict.Done) // 4 over 2 into 1
	testing.expect_value(t, left(&g), 13)
	testing.expect_value(t, move(&g, 3, 0), Verdict.Not_There) // 4 is empty now
	testing.expect(t, undo(&g))
	testing.expect_value(t, left(&g), 14)
	testing.expect(t, undo(&g))
	testing.expect_value(t, g.start, -1)
}

@(test)
every_start_can_leave_one :: proc(t: ^testing.T) {
	s := new(Solver)
	defer free(s)
	for p in 0 ..< N {
		testing.expect_value(t, fewest(s, full() - {p}), 1)
	}
}

@(test)
hints_lead_to_one :: proc(t: ^testing.T) {
	s := new(Solver)
	defer free(s)
	g: Game
	init(&g)
	remove_first(&g, 4)
	for !g.over {
		j, ok := hint(s, g.board)
		testing.expect(t, ok)
		testing.expect_value(t, move(&g, j.from, j.to), Verdict.Done)
	}
	testing.expect_value(t, left(&g), 1)
	testing.expect_value(t, rating(1), RATINGS[0])
}
