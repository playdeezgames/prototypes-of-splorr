#+build !js
package everest

import "core:testing"

@(private = "file")
setup :: proc(food := 400, o2 := 40, sherpas := 5) -> Expedition {
	e: Expedition
	start(&e, food, o2, sherpas, 12345)
	return e
}

// A night with no avalanche, whatever the dice say.
@(private = "file")
quiet_night :: proc(e: ^Expedition) -> Night {
	saved := e^
	for s in 1 ..= 200 {
		e^ = saved
		e.rng = u64(s) * 1000003 | 1
		n := night(e)
		if n.avalanche == 0 {return n}
	}
	return {}
}

@(test)
the_bill_and_the_start :: proc(t: ^testing.T) {
	e := setup()
	testing.expect_value(t, e.money, 400 * 50 + 40 * 500 + 40000)
	testing.expect_value(t, e.camp[1], Stock{400, 40, 15})
	testing.expect_value(t, e.day, 1)
}

@(test)
orders_and_refusals :: proc(t: ^testing.T) {
	e := setup()
	testing.expect_value(t, order(&e, .Food, 1, 3, 1), Refusal.Too_Far_Loaded)
	testing.expect_value(t, order(&e, .Climb, 1, 3, 1), Refusal.Too_Far)
	testing.expect_value(t, order(&e, .Climb, 1, 1, 1), Refusal.Unclear)
	testing.expect_value(t, order(&e, .Climb, 6, 7, 1), Refusal.No_Such_Camp)
	testing.expect_value(t, order(&e, .Climb, 1, 2, 16), Refusal.Too_Few_Men)
	testing.expect_value(t, order(&e, .Oxygen, 1, 2, 11), Refusal.Too_Little_O2)
	testing.expect_value(t, order(&e, .Food, 1, 2, 4), Refusal.None)
	testing.expect_value(t, order(&e, .Oxygen, 1, 2, 2), Refusal.None)
	testing.expect_value(t, e.camp[1], Stock{320, 32, 9})
	testing.expect_value(t, e.moving[2], Stock{80, 8, 6})
	// nobody works twice in a day
	testing.expect_value(t, order(&e, .Climb, 2, 3, 1), Refusal.Too_Few_Men)
	quiet_night(&e)
	testing.expect_value(t, e.camp[2], Stock{80 - 12, 8, 6})
	testing.expect_value(t, e.camp[1], Stock{320 - 18, 32, 9})
	testing.expect_value(t, e.day, 2)
	testing.expect_value(t, e.money, bill(400, 40) + 5 * 50)
}

@(test)
down_two_unloaded :: proc(t: ^testing.T) {
	e := setup()
	e.camp[4] = {0, 0, 2}
	testing.expect_value(t, order(&e, .Climb, 4, 2, 2), Refusal.None)
	testing.expect_value(t, e.moving[2].men, 2)
}

@(test)
two_hungry_nights_kill :: proc(t: ^testing.T) {
	e := setup()
	e.camp[3] = {1, 0, 2}
	n := quiet_night(&e)
	testing.expect(t, n.hungry[3] && !n.starved[3])
	testing.expect_value(t, e.killed, 0)
	n = quiet_night(&e)
	testing.expect(t, n.starved[3])
	testing.expect_value(t, e.camp[3].men, 1)
	testing.expect(t, e.mourning)
	testing.expect(t, !working_day(&e))
	e.camp[3].food = 20
	n = quiet_night(&e)
	testing.expect(t, !n.starved[3] && !e.hungry[3] && !e.mourning)
}

@(test)
two_airless_nights_kill :: proc(t: ^testing.T) {
	e := setup()
	e.camp[6] = {100, 1, 2}
	n := quiet_night(&e)
	testing.expect(t, n.breathless)
	testing.expect_value(t, e.camp[6].o2, 0)
	n = quiet_night(&e)
	testing.expect(t, n.suffocated)
	testing.expect_value(t, e.camp[6].men, 1)
	testing.expect_value(t, e.killed, 1)
}

@(test)
avalanches_come_and_take_a_camp :: proc(t: ^testing.T) {
	hits := 0
	for s in 1 ..= 2000 {
		e: Expedition
		start(&e, 400, 40, 5, u64(s) * 7919)
		n := night(&e)
		if n.avalanche > 0 {
			hits += 1
			testing.expect_value(t, e.camp[n.avalanche], Stock{})
			if n.avalanche == 1 {
				testing.expect_value(t, e.killed, 15)
				testing.expect_value(t, e.ending, Ending.No_Personnel)
			}
		}
	}
	testing.expect(t, hits > 140 && hits < 260)
}

@(test)
the_assault_needs_two_with_two :: proc(t: ^testing.T) {
	e := setup()
	e.camp[6] = {3, 3, 1}
	lack, ok := assault(&e)
	testing.expect(t, !ok && lack.men && !lack.o2 && !lack.food)
	e.camp[6] = {4, 3, 2}
	lack, ok = assault(&e)
	testing.expect(t, !ok && lack.o2 && !lack.men && !lack.food)
	e.camp[6] = {4, 4, 2}
	_, ok = assault(&e)
	testing.expect(t, ok)
	testing.expect_value(t, e.ending, Ending.Summit)
}

@(test)
the_monsoon_ends_the_season :: proc(t: ^testing.T) {
	e := setup(2000, 40, 0)
	for e.ending == .None && e.day <= 31 {quiet_night(&e)}
	testing.expect_value(t, e.ending, Ending.Monsoon)
	testing.expect_value(t, e.day, 31)
}

@(test)
no_oxygen_no_expedition :: proc(t: ^testing.T) {
	e := setup(400, 0, 0)
	quiet_night(&e)
	testing.expect_value(t, e.ending, Ending.No_Oxygen)
}

// Everybody goes up together with as much as they can carry; from Camp 5 only a summit party of
// four goes on, one with food and three with oxygen.
@(test)
the_summit_can_be_reached :: proc(t: ^testing.T) {
	summits := 0
	for s in 1 ..= 300 {
		e: Expedition
		start(&e, 600, 60, 0, u64(s) * 104729)
		for e.ending == .None {
			if working_day(&e) {
				if _, ok := assault(&e); ok {break}
				if most(&e, .Food, 5) >= 1 && e.camp[5].men >= 4 && e.camp[5].o2 >= 12 {
					order(&e, .Food, 5, 6, 1)
					order(&e, .Oxygen, 5, 6, 3)
				}
				for c := 4; c >= 1; c -= 1 {
					air := min(most(&e, .Oxygen, c), (e.camp[c].men + 1) / 2)
					if air > 0 {order(&e, .Oxygen, c, c + 1, air)}
					food := most(&e, .Food, c)
					if food > 0 {order(&e, .Food, c, c + 1, food)}
					if e.camp[c].men > 0 {order(&e, .Climb, c, c + 1, e.camp[c].men)}
				}
			}
			night(&e)
		}
		if e.ending == .Summit {summits += 1}
	}
	testing.expectf(t, summits > 60 && summits < 300, "%d of 300 made it", summits)
}
