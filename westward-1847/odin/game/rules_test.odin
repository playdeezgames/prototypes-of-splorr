#+build !js
package westward

import "core:testing"

new_game :: proc(seed: u64) -> Game {
	g: Game
	init(&g, seed)
	set_marksman(&g, 3)
	buy(&g, 250, 150, 20, 80, 100) // $100 left, 1000 bullets
	return g
}

@(test)
buying_follows_the_listing :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1)
	defer destroy(&g)
	set_marksman(&g, 9)
	testing.expect_value(t, g.s, 5)
	testing.expect_value(t, buy(&g, 199, 0, 0, 0, 0), "NOT ENOUGH")
	testing.expect_value(t, buy(&g, 301, 0, 0, 0, 0), "TOO MUCH")
	testing.expect(t, buy(&g, 300, 200, 100, 100, 100) != "")
	testing.expect_value(t, buy(&g, 250, 150, 20, 80, 100), "")
	testing.expect_value(t, g.a[BULLETS], 1000)
	testing.expect_value(t, g.a[CASH], 100)
	testing.expect_value(t, g.t, 1)
	testing.expect_value(t, date(&g), "MARCH 29")
	testing.expect_value(t, g.need, Need.Action)
	testing.expect(t, !fort_here(&g))
}

@(test)
forts_come_every_other_turn :: proc(t: ^testing.T) {
	g := new_game(4)
	defer destroy(&g)
	testing.expect(t, !fort_here(&g))
	action(&g, 3) // no fort yet: read as going on
	testing.expect_value(t, g.need, Need.Eat)
	testing.expect_value(t, eat(&g, 2), "")
	for g.need == .Ack || g.need == .Tactics || g.need == .Shoot {
		switch g.need {
		case .Ack:
			ack(&g)
		case .Tactics:
			tactics(&g, 3)
		case .Shoot:
			shot(&g, g.word, 30, false)
		case .Marksman, .Buy, .Action, .Fort, .Eat, .Funeral, .Kin, .Over:
		}
	}
	if g.need == .Action {
		testing.expect(t, fort_here(&g))
		cash := g.a[CASH]
		action(&g, 3)
		testing.expect_value(t, g.need, Need.Fort)
		testing.expect(t, fort_buy(&g, cash + 1) != "")
		food := g.a[FOOD]
		testing.expect_value(t, fort_buy(&g, 30), "")
		testing.expect_value(t, g.a[FOOD], food + 20)
		bullets := g.a[BULLETS]
		fort_buy(&g, 2)
		testing.expect_value(t, g.a[BULLETS], bullets + 66)
		fort_buy(&g, 0)
		fort_buy(&g, 0)
		testing.expect_value(t, g.a[CASH], cash - 32)
		testing.expect_value(t, g.need, Need.Eat)
	}
}

@(test)
eating_costs_food_and_moves_the_wagon :: proc(t: ^testing.T) {
	g := new_game(8)
	defer destroy(&g)
	action(&g, 2)
	food := g.a[FOOD]
	testing.expect_value(t, eat(&g, 3), "")
	used := food - g.a[FOOD]
	testing.expect(t, used >= 21 && used <= 30)
	testing.expect(t, g.m >= 200 - 10 + 1 - 50 && g.m <= 200 + 10) // a mishap may take some back
	g2 := new_game(8)
	defer destroy(&g2)
	g2.a[FOOD] = 16
	action(&g2, 2)
	testing.expect_value(t, eat(&g2, 3), "*** YOU CAN'T EAT THAT WELL ***")
	testing.expect_value(t, g2.need, Need.Eat)
}

@(test)
starving_and_the_blizzard :: proc(t: ^testing.T) {
	g := new_game(2)
	defer destroy(&g)
	g.a[FOOD] = 14
	action(&g, 2)
	testing.expect(t, g.died)
	g2 := new_game(2)
	defer destroy(&g2)
	g2.t = 20
	g2.need = .Ack
	g2.after_ack = .Turn
	ack(&g2)
	testing.expect(t, g2.died)
	ack(&g2)
	testing.expect_value(t, g2.need, Need.Funeral)
	funeral(&g2, true)
	kin(&g2, true)
	testing.expect_value(t, g2.need, Need.Over)
}

@(test)
hunting_needs_bullets_and_a_shot :: proc(t: ^testing.T) {
	g := new_game(3)
	defer destroy(&g)
	g.a[BULLETS] = 40
	action(&g, 1)
	testing.expect_value(t, g.need, Need.Action)
	g.a[BULLETS] = 500
	m := g.m
	action(&g, 1)
	testing.expect_value(t, g.need, Need.Shoot)
	testing.expect_value(t, g.m, m - 15)
	testing.expect_value(t, shot_limit(&g), 150)
	food := g.a[FOOD]
	shot(&g, "WRONG", 20, false)
	testing.expect_value(t, g.a[FOOD], food) // a missed word never feeds anyone
	testing.expect_value(t, g.need, Need.Ack)
}

@(test)
riders_are_likeliest_near_400 :: proc(t: ^testing.T) {
	testing.expect(t, riders_chance(400) > riders_chance(100))
	testing.expect(t, riders_chance(400) > riders_chance(900))
	testing.expect(t, abs(riders_chance(400) - 52) < 0.01)
}

@(test)
a_whole_trip_ends :: proc(t: ^testing.T) {
	arrived, died := 0, 0
	for seed in u64(1) ..< 300 {
		g := new_game(seed)
		for steps := 0; g.need != .Over && steps < 400; steps += 1 {
			switch g.need {
			case .Action:
				action(&g, g.a[FOOD] < 60 && g.a[BULLETS] > 40 ? 1 : (fort_here(&g) && g.a[CASH] > 0 ? 3 : 2))
			case .Fort:
				fort_buy(&g, g.fort_item == FOOD ? g.a[CASH] / 2 : (g.fort_item == MISC ? g.a[CASH] : 0))
			case .Eat:
				if eat(&g, 2) != "" {eat(&g, 1)}
				if g.need == .Eat {g.a[FOOD] = 100}
			case .Shoot:
				shot(&g, g.word, 40, false)
			case .Tactics:
				tactics(&g, 4)
			case .Ack:
				ack(&g)
			case .Funeral:
				funeral(&g, false)
			case .Kin:
				kin(&g, false)
			case .Marksman, .Buy, .Over:
			}
		}
		testing.expect_value(t, g.need, Need.Over)
		if g.arrived {arrived += 1}
		if g.died {died += 1}
		destroy(&g)
	}
	testing.expect(t, arrived > 0)
	testing.expect(t, died > 0)
	testing.expect_value(t, arrived + died, 299)
}
