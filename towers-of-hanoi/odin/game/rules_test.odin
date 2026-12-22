#+build !js
package towers_of_hanoi

import "core:testing"

@(test)
the_three_refusals :: proc(t: ^testing.T) {
	p: Puzzle
	start(&p, 3)
	testing.expect_value(t, move(&p, 2, 1), Refusal.Below)
	testing.expect_value(t, move(&p, 4, 1), Refusal.Illegal)
	testing.expect_value(t, move(&p, 1, 0), Refusal.Illegal)
	testing.expect_value(t, move(&p, 1, 1), Refusal.None)
	testing.expect_value(t, move(&p, 2, 1), Refusal.Larger)
	testing.expect_value(t, p.moves, 1)
	testing.expect(t, undo(&p))
	testing.expect_value(t, p.moves, 0)
	testing.expect_value(t, top(&p, 0), 1)
	testing.expect(t, !undo(&p))
}

@(test)
the_solver_takes_the_fewest :: proc(t: ^testing.T) {
	for n in 1 ..= MAX {
		p: Puzzle
		start(&p, n)
		for !solved(&p) {
			m, ok := next_move(&p)
			testing.expect(t, ok)
			if move(&p, m.disk, m.to) != .None {testing.fail(t); return}
		}
		testing.expect_value(t, p.moves, fewest(n))
	}
	testing.expect_value(t, fewest(7), 127)
}

@(test)
the_solver_starts_anywhere :: proc(t: ^testing.T) {
	// every one of the 3^5 positions of five disks
	for code in 0 ..< 243 {
		p: Puzzle
		start(&p, 5)
		c := code
		for d in 1 ..= 5 {p.at[d] = c % 3; c /= 3}
		for _ in 0 ..< 31 {
			if solved(&p) {break}
			m, _ := next_move(&p)
			if move(&p, m.disk, m.to) != .None {testing.fail(t); return}
		}
		testing.expect(t, solved(&p))
	}
}
