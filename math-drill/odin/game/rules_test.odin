#+build !js
package mathdrill

import "core:fmt"
import "core:testing"

answer_now :: proc(d: ^Drill) {
	s := fmt.tprintf("%d", d.card.answer)
	for i in 0 ..< len(s) {type_digit(d, s[i])}
}

@(test)
cards_stay_in_the_listing_ranges :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 7, .Mixed, 1, {5, 5})
	for _ in 0 ..< 2000 {
		c := make_card(&d, d.op)
		switch c.op {
		case .Add:
			testing.expect(t, c.a >= 1 && c.a <= 99 && c.answer == c.a + c.b)
		case .Subtract:
			testing.expect(t, c.answer >= 0 && c.a <= 99)
		case .Multiply:
			testing.expect(t, c.a <= 12 && c.b <= 12)
		case .Divide:
			testing.expect(t, c.b % c.a == 0 && c.answer <= 12)
		case .Mixed:
			testing.fail(t)
		}
	}
}

@(test)
digits_are_judged_when_the_answer_is_complete :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 3, .Multiply, 1, {5, 5})
	d.card = {.Multiply, 9, 9, 81}
	type_digit(&d, '8')
	testing.expect_value(t, d.phase, Phase.Asking)
	type_digit(&d, '1')
	testing.expect_value(t, d.phase, Phase.Right)
	testing.expect_value(t, d.p[0].right, 1)
	next(&d)
	d.card = {.Multiply, 2, 3, 6}
	type_digit(&d, '7')
	testing.expect_value(t, d.phase, Phase.Wrong)
	testing.expect_value(t, d.p[0].streak, 0)
}

@(test)
a_slow_digit_is_too_long :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 3, .Add, 1, {2, 2})
	update(&d, 1.5)
	testing.expect_value(t, d.phase, Phase.Asking)
	update(&d, 0.6)
	testing.expect_value(t, d.phase, Phase.Too_Long)
	testing.expect_value(t, d.p[0].tried, 1)
}

@(test)
twenty_five_right_ends_the_drill :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 3, .Divide, 1, {5, 5})
	for d.phase != .Over {
		answer_now(&d)
		next(&d)
	}
	testing.expect_value(t, d.p[0].right, TARGET)
	testing.expect_value(t, percent(d.p[0]), 100)
	testing.expect(t, !d.gave_up)
	testing.expect_value(t, d.p[0].best_streak, TARGET)
}

@(test)
fifty_cards_without_twenty_five_is_study_more :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 3, .Add, 1, {5, 5})
	for d.phase != .Over {
		update(&d, 10)
		next(&d)
	}
	testing.expect_value(t, d.p[0].tried, GIVE_UP)
	testing.expect(t, d.gave_up)
}

@(test)
speed_and_streak_earn_points :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 3, .Add, 1, {10, 10})
	d.card = {.Add, 1, 1, 2}
	type_digit(&d, '2') // instant: 10 + 10
	testing.expect_value(t, d.gained, 20)
	next(&d)
	d.card = {.Add, 1, 2, 3}
	update(&d, 5)
	type_digit(&d, '3') // half the time: 10 + 5 + streak 2
	testing.expect_value(t, d.gained, 17)
}

@(test)
two_players_alternate_and_two_gets_a_last_card :: proc(t: ^testing.T) {
	d: Drill
	new_drill(&d, 3, .Multiply, 2, {3, 8})
	testing.expect_value(t, d.clock, f32(3))
	answer_now(&d)
	next(&d)
	testing.expect_value(t, d.turn, 1)
	testing.expect_value(t, d.clock, f32(8))
	d.p[0].right = TARGET - 1
	d.p[1].right = TARGET - 1
	update(&d, 20) // two misses
	next(&d)
	answer_now(&d) // one reaches 25
	next(&d)
	testing.expect(t, d.last_turn)
	testing.expect_value(t, d.turn, 1)
	answer_now(&d)
	next(&d)
	testing.expect_value(t, d.phase, Phase.Over)
	testing.expect_value(t, d.p[1].right, TARGET)
}
