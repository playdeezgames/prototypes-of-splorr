#+build !js
package isolate

import "core:testing"

@(test)
the_board_starts_as_printed :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1)
	testing.expect_value(t, g.t[2][7], Cell.Human)
	testing.expect_value(t, g.t[3][0], Cell.Computer)
	testing.expect_value(t, free_around(&g, g.at[HUMAN]), 5)
	testing.expect_value(t, key_offset(1), Pos{-1, -1})
	testing.expect_value(t, key_offset(6), Pos{0, 1})
	testing.expect_value(t, key_offset(8), Pos{1, 0})
}

@(test)
moves_and_destruction :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1)
	testing.expect(t, !move(&g, HUMAN, {2, 5})) // two away
	testing.expect(t, !move(&g, HUMAN, {2, 8})) // off the board
	testing.expect(t, move(&g, HUMAN, {2, 6}))
	testing.expect_value(t, g.t[2][7], Cell.Free) // the square left can be used again
	testing.expect(t, destroy(&g, {2, 7}))
	testing.expect(t, !destroy(&g, {2, 7}))
	testing.expect(t, !destroy(&g, {3, 0})) // not under a piece
	testing.expect(t, !move(&g, HUMAN, {2, 7})) // gone
}

@(test)
nowhere_to_go :: proc(t: ^testing.T) {
	g: Game
	init(&g, 1)
	for p in ([]Pos{{1, 6}, {1, 7}, {2, 6}, {3, 6}}) {destroy(&g, p)}
	testing.expect(t, can_move(&g, HUMAN))
	destroy(&g, {3, 7})
	testing.expect(t, !can_move(&g, HUMAN))
	_, ok := listing_target(&g)
	testing.expect(t, !ok)
}

@(test)
the_listing_takes_the_roomiest_square :: proc(t: ^testing.T) {
	g: Game
	init(&g, 9)
	for _ in 0 ..< 50 {
		p := listing_move(&g)
		testing.expect_value(t, p[1], 1) // off the edge, where there are 7 round it
		q, ok := listing_target(&g)
		d := q - g.at[HUMAN]
		testing.expect(t, ok && abs(d[0]) <= 1 && abs(d[1]) <= 1)
	}
}

@(test)
the_sharp_one_finishes_a_trapped_human :: proc(t: ^testing.T) {
	g: Game
	init(&g, 3)
	for p in ([]Pos{{1, 6}, {1, 7}, {2, 6}, {3, 6}}) {destroy(&g, p)}
	to, target := sharp_turn(&g)
	testing.expect_value(t, target, Pos{3, 7})
	testing.expect_value(t, g.at[COMPUTER], Pos{3, 0}) // looking changes nothing
	testing.expect(t, move(&g, COMPUTER, to))
}

@(test)
games_always_end :: proc(t: ^testing.T) {
	// the sharp computer against the listing's choices played from the human's side
	sharp := 0
	for seed in 1 ..= 100 {
		g: Game
		init(&g, u64(seed) * 7919)
		turns := 0
		for {
			turns += 1
			testing.expect(t, turns < 60)
			if turns >= 60 {break}
			if !can_move(&g, HUMAN) {sharp += 1; break}
			for {
				k := rand_int(&g, 9) + 1
				if move(&g, HUMAN, g.at[HUMAN] + key_offset(k)) {break}
			}
			for {
				if destroy(&g, {rand_int(&g, ROWS), rand_int(&g, COLS)}) {break}
			}
			if !can_move(&g, COMPUTER) {break}
			to, target := sharp_turn(&g)
			move(&g, COMPUTER, to)
			testing.expect(t, destroy(&g, target))
		}
	}
	testing.expect(t, sharp > 85)
}
