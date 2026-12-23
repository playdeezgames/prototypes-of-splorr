#+build !js
package solitaire

import "core:fmt"
import "core:testing"

@(test)
the_cross :: proc(t: ^testing.T) {
	jumps := 0
	for i in 0 ..< N {
		testing.expect(t, index(pos(i)) == i)
		for d in 0 ..< 4 {if _, ok := jump_from(i, d); ok {jumps += 1}}
	}
	testing.expect(t, jumps == 76 && pos(MIDDLE) == {3, 3})
	testing.expect(t, count(board_of(5)) == 32 && board_of(5) & bit(MIDDLE) == 0)
	testing.expect(t, index({0, 1}) == -1 && index({5, 5}) == -1)
}

@(test)
jumping :: proc(t: ^testing.T) {
	g: Game
	begin(&g, 5)
	testing.expect(t, set_mark(&g, index({1, 3})) && g.mark == index({1, 3}))
	bad, _ := jump_from(index({3, 1}), 0)
	testing.expect(t, !play(&g, bad))
	j, ok := jump_from(index({1, 3}), 1)
	testing.expect(t, ok && play(&g, j) && g.mark == MIDDLE && left(&g) == 31)
	testing.expect(t, !set_mark(&g, 0))
	k, _ := jump_from(index({2, 2}), 3) // over the hole where a peg was taken
	testing.expect(t, !play(&g, k))
	testing.expect(t, undo(&g) && g.mark == index({1, 3}) && g.board == board_of(5) && !undo(&g))
}

// Every board can be finished in the middle, and the marked peg can do it on those named.
@(test)
all_can_be_done :: proc(t: ^testing.T) {
	s := new(Solver)
	defer free(s)
	for st, i in STARTS {
		g: Game
		begin(&g, i)
		n := 0
		for !g.over {
			look(s, g.board, g.mark)
			for search(s, 1000) {}
			n += s.nodes
			if !s.found {break}
			play(&g, s.first)
		}
		testing.expectf(t, grade(&g) == 2, "%s", st.name)
		// which pegs can be the marked one
		can := 0
		for p in 0 ..< N {
			if board_of(i) & bit(p) == 0 || !can_reach_middle(p) {continue}
			look(s, board_of(i), p)
			for s.nodes < 700_000 && search(s, 10000) {}
			if s.found {can += 1}
			fmt.printfln("  mark %v: found %v after %d boards, still looking %v", pos(p), s.found, s.nodes, s.busy)
		}
		fmt.printfln("%s: %d pegs, solved in %d boards, %d pegs can be the marked one", st.name, count(board_of(i)), n, can)
		testing.expect(t, can > 0)
	}
}
