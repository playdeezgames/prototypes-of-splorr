#+build !js
package numbagels

import "core:fmt"
import "core:testing"

@(test)
numbers :: proc(t: ^testing.T) {
	want := [Size]int{.Three = 648, .Four = 4536, .Five = 27216}
	for s in Size {
		g := Game{size = s}
		testing.expect_value(t, left(&g), want[s])
		for i in 0 ..< 500 {
			start(&g, s, false, u64(i))
			testing.expect(t, lawful(s, g.secret))
		}
	}
	testing.expect(t, !lawful(.Five, {0, 1, 2, 3, 4}))
	testing.expect(t, !lawful(.Five, {1, 1, 2, 3, 4}))
	testing.expect(t, lawful(.Three, {1, 2, 0, 0, 0}))
}

@(test)
clues :: proc(t: ^testing.T) {
	testing.expect_value(t, compare(.Five, {1, 2, 3, 4, 5}, {1, 2, 3, 4, 5}), Clue{5, 0})
	testing.expect_value(t, compare(.Five, {1, 2, 3, 4, 5}, {2, 1, 3, 9, 8}), Clue{1, 2})
	testing.expect_value(t, compare(.Five, {1, 2, 3, 4, 5}, {6, 7, 8, 9, 0}), Clue{0, 0})
	testing.expect_value(t, compare(.Three, {1, 2, 0, 0, 0}, {3, 0, 1, 0, 0}), Clue{0, 2})
	testing.expect(t, !possible(.Five, {4, 1}) && possible(.Five, {3, 2}) && !possible(.Three, {2, 2}))
}

@(test)
endings :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Five, false, 7)
	testing.expect(t, !guess(&g, {0, 1, 2, 3, 4}) && len(g.turns) == 0, "a refused guess costs nothing")
	wrong := Code{1, 2, 3, 4, 5}
	if wrong == g.secret {wrong = {5, 4, 3, 2, 1}}
	for _ in 0 ..< 24 {testing.expect(t, guess(&g, wrong))}
	testing.expect(t, g.end == .Out_Of_Turns && counts(&g) == 24 && !guess(&g, wrong))
	start(&g, .Four, false, 8)
	testing.expect(t, guess(&g, g.secret) && g.end == .Found && counts(&g) == 1)
	start(&g, .Four, false, 9)
	give_up(&g)
	testing.expect(t, g.end == .Given_Up && counts(&g) == 16)
}

@(test)
the_computer_guesses :: proc(t: ^testing.T) {
	for s in Size {
		total, worst := 0, 0
		n := s == .Five ? 60 : 200
		for i in 0 ..< n {
			g, h: Game
			start(&h, s, false, u64(i) + 1000)
			start(&g, s, true, u64(i))
			for g.end == .Going {answer(&g, compare(s, h.secret, g.next))}
			testing.expect_value(t, g.end, End.Found)
			total += len(g.turns)
			worst = max(worst, len(g.turns))
		}
		testing.expect(t, worst < TURNS[s])
		fmt.printfln("%v: average %.2f, worst %d", s, f64(total) / f64(n), worst)
	}
	g: Game
	start(&g, .Three, true, 3)
	for g.end == .Going {answer(&g, {0, 0})}
	testing.expect_value(t, g.end, End.Muddled)
}
