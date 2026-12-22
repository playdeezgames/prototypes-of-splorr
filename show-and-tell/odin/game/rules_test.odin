#+build !js
package show_and_tell

import "core:fmt"
import "core:testing"

@(test)
the_sets_fit_and_do_not_repeat :: proc(t: ^testing.T) {
	for s in Set {
		for x, i in SETS[s] {
			testing.expect(t, len(x.q) > 0 && len(x.q) <= 38)
			testing.expect(t, len(x.a) > 0 && len(x.a) <= 20)
			for y in SETS[s][i + 1:] {
				testing.expect(t, x.a != y.a)
				testing.expect(t, x.q != y.q)
			}
		}
	}
}

@(test)
right_keeps_the_turn_and_wrong_passes_it :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Christmas, .Friend, 5)
	testing.expect(t, !pick(&g, 0)) // still showing
	hide(&g)
	p := g.player
	where_is :: proc(g: ^Game) -> int {
		for b, i in g.board {if b == g.q[g.turn] {return i}}
		return -1
	}
	pick(&g, where_is(&g))
	testing.expect(t, g.right)
	testing.expect_value(t, g.score[p], 1)
	carry_on(&g)
	testing.expect_value(t, g.player, p)
	testing.expect_value(t, g.turn, 1)
	pick(&g, (where_is(&g) + 1) % SQUARES)
	testing.expect(t, !g.right)
	carry_on(&g)
	testing.expect_value(t, g.player, 1 - p)
	testing.expect_value(t, g.turn, 2) // the missed one comes round again
}

// Two computers of one kind, to the end; returns how many picks were wrong.
@(private = "file")
play :: proc(t: ^testing.T, opp: Opponent, seed: u64) -> int {
	g: Game
	start(&g, .Farm, opp, seed)
	wrong := 0
	for _ in 0 ..< 5000 {
		switch g.phase {
		case .Showing:
			hide(&g)
		case .Asking:
			pick(&g, computer_pick(&g))
			if !g.right {wrong += 1}
		case .Telling:
			carry_on(&g)
		case .Between:
			new_round(&g)
		case .Over:
			testing.expect_value(t, g.score[0] + g.score[1], 27)
			return wrong
		}
	}
	testing.fail(t)
	return 0
}

@(test)
games_end_and_better_memories_miss_less :: proc(t: ^testing.T) {
	wrong: [Opponent]int
	for o in Opponent {
		if o == .Friend {continue}
		for s in 1 ..= 200 {wrong[o] += play(t, o, u64(s * 7919))}
	}
	fmt.println("wrong picks in 200 games", wrong)
	testing.expect(t, wrong[.Elephant] < wrong[.Steady] && wrong[.Steady] < wrong[.Scatterbrain])
}
