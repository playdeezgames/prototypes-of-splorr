#+build !js
package supersub

import "core:testing"

@(test)
levels_set_the_torpedoes :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	for l in Level {
		new_game(&g, 3, l)
		testing.expect_value(t, g.torpedoes, TORPEDOES[l])
	}
	testing.expect_value(t, len(g.mines), MINES)
}

@(test)
mines_lie_where_the_listing_puts_them :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	for seed in u64(1) ..< 40 {
		new_game(&g, seed, .Easy)
		scatter_mines(&g)
		for m in g.mines {
			testing.expect(t, m.x >= 13 && m.x <= 121 && m.y >= 4 && m.y <= 40)
		}
	}
}

@(test)
ships_never_repeat_and_cross_at_their_depth :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 9, .Easy)
	last := g.last
	for _ in 0 ..< 30 {
		testing.expect(t, g.ship.z >= 4 && g.ship.z <= 35)
		g.ship.active = false
		next_ship(&g)
		testing.expect(t, g.last != last)
		last = g.last
	}
}

@(test)
no_moving_while_the_torpedo_runs :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Easy)
	clear(&g.mines)
	g.ship.active = false
	g.ship.z = 0
	g.move = 1
	tick(&g)
	testing.expect_value(t, g.sub, 57)
	fire(&g)
	testing.expect_value(t, g.torpedoes, 19)
	testing.expect(t, !can_fire(&g))
	tick(&g)
	testing.expect_value(t, g.sub, 57)
}

@(test)
a_mine_stops_the_torpedo :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Easy)
	clear(&g.mines)
	g.ship.active = false
	append(&g.mines, Point{scope_x(&g), 30})
	fire(&g)
	for _ in 0 ..< 20 {step_torpedo(&g)}
	testing.expect(t, !g.torpedo.active)
	testing.expect(t, .Mine_Hit in g.events)
	testing.expect_value(t, g.hit_at, Point{scope_x(&g), 30})
}

@(test)
the_kill_zone_is_counted_from_the_stern :: proc(t: ^testing.T) {
	s := Ship{active = true, kind = .Tanker, ltr = false, x = 50, z = 20} // stern at 63
	testing.expect(t, in_kill_zone(.Easy, s, 50))
	testing.expect(t, !in_kill_zone(.Hard, s, 50))
	testing.expect(t, in_kill_zone(.Hard, s, 58))
	testing.expect(t, !in_kill_zone(.Expert, s, 63))
	testing.expect(t, in_kill_zone(.Expert, s, 62))
	testing.expect(t, !in_kill_zone(.Expert, s, 59))
	r := Ship{active = true, kind = .Tanker, ltr = true, x = 50, z = 20} // stern at 50
	testing.expect(t, in_kill_zone(.Very_Hard, r, 54))
	testing.expect(t, !in_kill_zone(.Very_Hard, r, 55))
}

@(test)
a_hit_in_the_zone_sinks_the_ship :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Easy)
	clear(&g.mines)
	g.ship = Ship{active = true, kind = .Cruiser, ltr = false, x = scope_x(&g) - 3, z = 30}
	fire(&g)
	for _ in 0 ..< 20 {step_torpedo(&g)}
	testing.expect(t, .Sunk in g.events)
	testing.expect_value(t, g.sunk, 1)
	testing.expect_value(t, len(g.mines), MINES) // a fresh ocean
}

@(test)
a_hit_outside_the_zone_only_costs_the_torpedo :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Expert)
	clear(&g.mines)
	// the bow over the periscope, the stern nine cells away
	g.ship = Ship{active = true, kind = .Cruiser, ltr = false, x = scope_x(&g), z = 30}
	fire(&g)
	for _ in 0 ..< 20 {step_torpedo(&g)}
	testing.expect(t, .Glance in g.events)
	testing.expect_value(t, g.sunk, 0)
	testing.expect(t, g.ship.active)
}

@(test)
the_depth_charge_finds_a_sub_that_stays_put :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Easy)
	clear(&g.mines)
	g.ship = Ship{active = true, kind = .PT_Boat, ltr = false, x = 100, z = 30}
	for _ in 0 ..< 400 {
		tick(&g)
		if g.over {break}
	}
	testing.expect(t, g.over)
	testing.expect(t, g.destroyed)
}

@(test)
a_moving_sub_dodges_the_charge :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Easy)
	clear(&g.mines)
	g.ship = Ship{active = true, kind = .Tanker, ltr = false, x = 100, z = 10}
	dropped := false
	for _ in 0 ..< 600 {
		tick(&g)
		if .Charge_Dropped in g.events {dropped = true; g.events -= {.Charge_Dropped}; g.move = -1}
		if !g.ship.active {break}
	}
	testing.expect(t, dropped)
	testing.expect(t, !g.destroyed)
}

@(test)
out_of_torpedoes_ends_with_the_bonus :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 5, .Hard)
	g.torpedoes = 0
	g.sunk = 7
	g.ship.active = false
	next_ship(&g)
	testing.expect(t, g.over)
	testing.expect_value(t, g.score, 15)
	testing.expect_value(t, rating(15), "NOT BAD. COULD BE BETTER, BUT NOT BAD. BETTER LUCK NEXT TIME!!")
	testing.expect_value(t, rating(19)[:11], "GREAT WORK ")
}

@(test)
decks_sit_toward_the_bow :: proc(t: ^testing.T) {
	s := Ship{active = true, kind = .Cruiser, ltr = false, x = 20, z = 10}
	testing.expect(t, ship_occupies(s, 22, 9) && ship_occupies(s, 24, 8) && !ship_occupies(s, 28, 9))
	r := Ship{active = true, kind = .Cruiser, ltr = true, x = 20, z = 10}
	testing.expect(t, ship_occupies(r, 27, 9) && ship_occupies(r, 25, 8) && !ship_occupies(r, 21, 9))
}
