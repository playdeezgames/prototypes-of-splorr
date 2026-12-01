#+build !js
package lettercrunch

import "core:testing"

blank :: proc(g: ^Game) {
	for r in 0 ..< ROWS + 2 {
		for c in 0 ..< COLS + 2 {g.grid[r][c] = SPACE}
	}
}

@(test)
the_grid_holds_eighty_by_the_listing :: proc(t: ^testing.T) {
	g: Game
	for seed in u64(1) ..< 30 {
		new_game(&g, seed, .Two_Players)
		n, stars := 0, 0
		for r in 1 ..= ROWS {
			for c in 1 ..= COLS {
				ch := g.grid[r][c]
				if ch == SPACE {continue}
				n += 1
				if ch == STAR {stars += 1}
				if ch == PLUS {testing.expect(t, c >= 3)}
				testing.expect(t, ch == PLUS || ch == STAR || (ch >= 'A' && ch <= 'F'))
			}
		}
		testing.expect_value(t, n, FILLED)
		testing.expect(t, stars <= MAX_STARS)
	}
}

@(test)
letters_crunch_their_neighbours :: proc(t: ^testing.T) {
	g: Game
	new_game(&g, 1, .Two_Players)
	blank(&g)
	g.grid[5][2] = 'D'
	g.grid[5][3] = 'A'
	g.grid[6][2] = PLUS
	g.grid[6][3] = STAR
	cr, ok := plan(&g.grid, 5)
	testing.expect(t, ok)
	testing.expect_value(t, cr.n, 4)
	testing.expect_value(t, cr.score, 1 + 1 + 5 - 5)
	g.grid[4][4] = 'E'
	g.grid[4][5] = 'B'
	g.grid[3][4] = 'C'
	cr, _ = plan(&g.grid, 4)
	testing.expect_value(t, cr.score, 3) // E, B, C; above-right is a space
}

@(test)
spaces_are_skipped_and_symbols_stand_alone :: proc(t: ^testing.T) {
	g: Game
	new_game(&g, 1, .Two_Players)
	blank(&g)
	g.grid[2][4] = PLUS
	g.grid[3][4] = 'F'
	cr, _ := plan(&g.grid, 2)
	testing.expect_value(t, cr.score, 5)
	testing.expect_value(t, cr.n, 1)
	g.grid[1][4] = 'C' // above F
	cr, _ = plan(&g.grid, 3) // F takes above (the plus) and below
	testing.expect_value(t, cr.score, 1 + 5)
}

@(test)
an_empty_row_is_a_free_retry :: proc(t: ^testing.T) {
	g: Game
	new_game(&g, 1, .Two_Players)
	blank(&g)
	g.grid[1][1] = 'A'
	p := g.player
	testing.expect(t, !crunch(&g, 9))
	testing.expect_value(t, g.player, p)
	testing.expect(t, crunch(&g, 1))
	testing.expect_value(t, g.player, 1 - p)
	testing.expect_value(t, g.score[p], 1)
}

@(test)
twenty_turns_end_the_game :: proc(t: ^testing.T) {
	g: Game
	new_game(&g, 4, .Brain)
	for !g.over {
		r := g.player == 1 ? computer_move(&g) : brain_move(&g)
		testing.expect(t, crunch(&g, r))
	}
	testing.expect_value(t, g.turn, TURNS)
}

@(test)
the_brain_takes_the_richest_row :: proc(t: ^testing.T) {
	g: Game
	new_game(&g, 1, .Brain)
	blank(&g)
	g.grid[3][1] = 'A'
	g.grid[7][5] = PLUS
	testing.expect_value(t, brain_move(&g), 7)
}

@(test)
the_bug_wont_set_you_up :: proc(t: ^testing.T) {
	// Row 6 is an A in front of a plus: taking it hands the plus over. Row 8 is two A's.
	for seed in u64(1) ..< 20 {
		g: Game
		new_game(&g, seed, .Bug)
		blank(&g)
		g.grid[6][1] = 'A'
		g.grid[6][4] = PLUS
		g.grid[8][1] = 'A'
		g.grid[8][2] = 'A'
		testing.expect_value(t, bug_move(&g), 8)
	}
}
