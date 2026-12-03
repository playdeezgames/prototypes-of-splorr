#+build !js
package fivealike

import "core:testing"

@(test)
the_listings_checks :: proc(t: ^testing.T) {
	testing.expect_value(t, value({3, 3, 3, 2, 2}, .Full_House), 25)
	testing.expect_value(t, value({3, 3, 3, 3, 3}, .Full_House), 0) // five alike is not a full house here
	testing.expect_value(t, value({3, 3, 3, 2, 5}, .Three_Kind), 16)
	testing.expect_value(t, value({3, 3, 2, 2, 5}, .Three_Kind), 0)
	testing.expect_value(t, value({4, 4, 4, 4, 1}, .Four_Kind), 17)
	testing.expect_value(t, value({1, 2, 3, 4, 6}, .Small_Straight), 30)
	testing.expect_value(t, value({1, 2, 3, 4, 6}, .Large_Straight), 0)
	testing.expect_value(t, value({6, 2, 3, 4, 5}, .Large_Straight), 40)
	testing.expect_value(t, value({5, 5, 5, 5, 5}, .Five_Alike), 50)
	testing.expect_value(t, value({5, 5, 1, 5, 2}, .Fives), 15)
	testing.expect_value(t, value({1, 2, 3, 4, 6}, .Chance), 16)
}

names := []string{"A", "B"}
humans := []bool{false, false}

@(test)
a_zero_is_scratched_and_a_box_scores_once :: proc(t: ^testing.T) {
	g: Game
	init(&g, names, humans, 1)
	g.dice = {1, 1, 2, 3, 4}
	testing.expect_value(t, score(&g, .Sixes), Verdict.Scratched)
	testing.expect_value(t, g.p[0].box[.Sixes], SCRATCH)
	testing.expect_value(t, g.cur, 1)
	g.dice = {6, 6, 6, 2, 2}
	testing.expect_value(t, score(&g, .Three_Kind), Verdict.Scored)
	g.dice = {1, 1, 1, 1, 1}
	g.cur = 1
	testing.expect_value(t, score(&g, .Three_Kind), Verdict.Already)
	testing.expect_value(t, g.p[1].box[.Three_Kind], 22)
}

@(test)
three_rolls_a_turn :: proc(t: ^testing.T) {
	g: Game
	init(&g, names, humans, 2)
	testing.expect(t, reroll(&g))
	testing.expect(t, reroll(&g))
	testing.expect(t, !reroll(&g))
	g.held = {true, true, false, false, false}
	keep := g.dice
	init(&g, names, humans, 2)
	keep = g.dice
	g.held = {true, true, false, false, false}
	reroll(&g)
	testing.expect_value(t, g.dice[0], keep[0])
	testing.expect_value(t, g.dice[1], keep[1])
}

@(test)
a_second_five_alike_scores_again_and_plays_again :: proc(t: ^testing.T) {
	g: Game
	init(&g, names, humans, 3)
	g.dice = {4, 4, 4, 4, 4}
	score(&g, .Five_Alike)
	g.cur = 0
	g.dice = {4, 4, 4, 4, 4}
	turns := g.turns
	testing.expect_value(t, score(&g, .Five_Alike), Verdict.Extra_Turn)
	testing.expect_value(t, g.p[0].box[.Five_Alike], 100)
	testing.expect_value(t, g.p[0].box[.Fours], 20)
	testing.expect_value(t, g.turns, turns)
	testing.expect_value(t, g.cur, 0)
	testing.expect_value(t, g.roll, 1)
	g.dice = {1, 2, 3, 4, 5}
	testing.expect_value(t, score(&g, .Five_Alike), Verdict.Refused)
}

@(test)
a_five_alike_that_fills_the_card_ends_the_turn :: proc(t: ^testing.T) {
	g: Game
	init(&g, names, humans, 4)
	for b in Box {g.p[0].box[b] = 1}
	g.p[0].box[.Five_Alike] = 50
	g.p[0].box[.Twos] = 0
	g.dice = {2, 2, 2, 2, 2}
	testing.expect_value(t, score(&g, .Five_Alike), Verdict.Scored)
	testing.expect_value(t, g.cur, 1)
}

@(test)
the_bonus :: proc(t: ^testing.T) {
	pl: Player
	pl.box[.Sixes] = 18
	pl.box[.Fives] = 15
	pl.box[.Fours] = 12
	pl.box[.Threes] = 9
	pl.box[.Twos] = 6
	pl.box[.Aces] = 3
	testing.expect_value(t, total(&pl), 63 + BONUS)
	pl.box[.Aces] = SCRATCH
	testing.expect_value(t, total(&pl), 60)
}

play_out :: proc(seed: u64) -> int {
	g: Game
	init(&g, {"C"}, {true}, seed)
	for !g.over {
		hold, again, box := computer_choice(&g)
		if again {
			g.held = hold
			reroll(&g)
		} else {
			if score(&g, box) == .Already {
				for b in Box {if open(&g.p[0], b) {score(&g, b); break}}
			}
		}
	}
	return total(&g.p[0])
}

@(test)
the_computer_plays_respectably :: proc(t: ^testing.T) {
	sum := 0
	for seed in u64(1) ..< 11 {sum += play_out(seed * 2 + 1)}
	avg := sum / 10
	// random play averages well under 100; a fair player reaches 180 or more
	testing.expectf(t, avg >= 170, "average %d", avg)
}
