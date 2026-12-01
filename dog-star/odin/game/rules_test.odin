#+build !js
package dogstar

import "core:strings"
import "core:testing"

// Runs commands with the guards kept away (the command count held low) and returns the last text.
run :: proc(g: ^Game, cmds: []string, hold_clock := true) -> string {
	last := ""
	for c in cmds {
		command(g, c)
		if hold_clock {g.tc = 1}
		out := take_output(g)
		last = strings.join(out, "\n", context.temp_allocator)
		for s in out {delete(s)}
		delete(out)
		if g.mode == .Over {break}
	}
	return last
}

fresh :: proc(g: ^Game) {
	new_game(g, 1)
	out := take_output(g)
	for s in out {delete(s)}
	delete(out)
}

@(test)
the_parser_matches_first_letters :: proc(t: ^testing.T) {
	c := parse("inventory")
	testing.expect_value(t, c.vb, V_INVEN)
	c = parse("get communicator")
	testing.expect_value(t, c.vb, V_GET)
	testing.expect_value(t, c.no, N_COMMUNICATOR)
	c = parse("north")
	testing.expect_value(t, c.vb, 0)
	testing.expect_value(t, c.no, 1)
	c = parse("n")
	testing.expect_value(t, c.no, 1)
	c = parse("show id")
	testing.expect_value(t, c.vb, V_SHOW)
	testing.expect_value(t, c.no, N_ID)
	c = parse("get frobozz")
	testing.expect_value(t, c.no, 0)
	testing.expect_value(t, c.noun, "FROBOZZ")
}

@(test)
the_game_starts_in_the_cockpit :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	new_game(&g, 1)
	out := take_output(&g)
	testing.expect(t, strings.has_prefix(out[0], "I'M IN THE COCKPIT"))
	testing.expect_value(t, out[len(out) - 1], "OBVIOUS DIRECTIONS ARE SOUTH.")
	for s in out {delete(s)}
	delete(out)
	testing.expect_value(t, run(&g, {"north"}), "I CAN'T GO THAT WAY!")
	testing.expect_value(t, run(&g, {"xyzzy"}), "I DON'T KNOW HOW TO DO THAT.")
	testing.expect_value(t, run(&g, {"drop blaster"}), "THERE'S NO ROOM HERE.")
}

@(test)
the_supply_depot_hides_its_things :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	r := run(&g, {"s", "d", "s", "e", "e", "n"})
	testing.expect(t, !strings.contains(r, "BLASTER"))
	testing.expect_value(t, run(&g, {"get blaster"}), "O.K.")
	testing.expect_value(t, run(&g, {"get ammunition"}), "MY BLASTER'S RELOADED.")
}

@(test)
leaving_the_guard_is_capture :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	run(&g, {"s", "d", "s", "e", "e", "s", "w", "e"})
	testing.expect_value(t, g.outcome, Outcome.Captured)
}

@(test)
a_wandering_guard_must_be_shot :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	run(&g, {"s", "d", "s", "e", "e", "n", "get blaster"})
	g.mode = .Guard
	r := run(&g, {"shoot guard"})
	testing.expect(t, strings.has_prefix(r, "ZZZAP! NO MORE GUARD."))
	testing.expect_value(t, g.bl, 3)
	g.mode = .Guard
	run(&g, {"look"})
	testing.expect_value(t, g.outcome, Outcome.Captured)
}

@(test)
guards_keep_out_of_the_ship :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	g.tc = 100
	g.gf = 1 // a guard every time, where one may come
	before_prompt(&g)
	testing.expect_value(t, g.mode, Mode.Normal)
	g.lc = 18
	before_prompt(&g)
	testing.expect_value(t, g.mode, Mode.Guard)
}

@(test)
opening_the_doors_on_deck_is_the_end :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	g.place[4] = -1 // the communicator
	g.lc = 4
	r := run(&g, {"say sesame"})
	testing.expect(t, strings.contains(r, "CROAK"))
	testing.expect_value(t, g.outcome, Outcome.Croaked)
}

@(test)
the_vault_wants_the_password_and_the_card :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	g.lc = 25
	run(&g, {"east"})
	testing.expect_value(t, g.mode, Mode.Vault_Who)
	run(&g, {"say security"})
	testing.expect_value(t, g.mode, Mode.Vault_Show)
	run(&g, {"show i.d."})
	testing.expect_value(t, g.outcome, Outcome.Captured) // not carrying it
}

@(test)
the_hamburger_goes_cold :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	g.lc = 15
	run(&g, {"get hamburger"}, false)
	testing.expect_value(t, g.md, g.tc + 50)
	g.lc = 35
	g.tc = g.md + 1
	testing.expect_value(t, run(&g, {"feed robot"}, false), M9)
}

@(test)
save_and_load_round_trip :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	run(&g, {"s", "d", "s", "e", "get fuel"})
	s := save_string(&g, context.temp_allocator)
	h: Game
	defer destroy(&h)
	fresh(&h)
	testing.expect(t, load_string(&h, s))
	testing.expect_value(t, h.lc, 5)
	testing.expect_value(t, h.place, g.place)
	testing.expect_value(t, h.cr, 1)
	testing.expect_value(t, h.hints[2], "")
}

@(test)
the_whole_mission_scores_215 :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	fresh(&g)
	to_ship :: []string{"w", "w", "n", "u"} // from the hallway at 6, back up into the ship
	run(&g, {"s", "d", "s", "e", "get fuel", "e", "n", "get blaster", "get tape", "s", "s", "w"})
	run(&g, {"shoot guard", "get communicator", "get keys", "get schematic", "n", "press button"})
	testing.expect(t, g.tb)
	run(&g, {"s", "e", "n"})
	run(&g, to_ship)
	testing.expect_value(t, g.lc, 1)
	run(&g, {"drop fuel", "drop schematic"})
	run(&g, {"d", "n", "n", "csave tape", "n", "shoot scientist", "get turbo", "get device", "get i.d.", "s", "s", "s", "u", "drop turbo", "drop device"})
	run(&g, {"d", "n", "n", "get plans", "s", "s", "u", "drop plans"})
	run(&g, {"d", "n", "e", "e", "say security", "show i.d.", "get crystals", "w", "w", "s", "u", "drop crystals", "drop i.d."})
	run(&g, {"d", "n", "w", "n", "d", "get gun", "u", "n", "e", "s", "u", "drop gun"})
	testing.expect_value(t, points(&g), 5 + 20 + 5 + 20 + 20 + 30 + 20)
	run(&g, {"d", "s", "e", "e", "s", "e", "get necklace", "e", "get cape", "w", "w", "d", "n", "get hamburger"})
	testing.expect_value(t, g.cr, 6)
	run(&g, {"s", "u", "n", "u", "d", "open door", "drop keys", "s", "get princess", "n", "w", "feed robot"})
	testing.expect_value(t, g.place[OB_ROBOT], 0)
	run(&g, {"n", "u", "s", "w", "w", "n"})
	run(&g, to_ship)
	run(&g, {"drop necklace", "drop cape", "drop princess"})
	run(&g, {"d", "s", "e", "e", "s", "d", "e", "u", "n", "n", "get map", "d", "d", "w", "u", "n"})
	run(&g, to_ship)
	run(&g, {"drop map"})
	testing.expect_value(t, points(&g), MAX_SCORE)
	run(&g, {"say sesame", "n"})
	r := run(&g, {"press button"})
	testing.expect_value(t, g.outcome, Outcome.Blasted_Off)
	testing.expect(t, strings.contains(r, "WE ARE HEROS."))
	testing.expect_value(t, g.score, MAX_SCORE)
}
