#+build !js
package six_ships

import "core:testing"

count_cells :: proc(b: ^Board) -> int {
	n := 0
	for x in 0 ..< N {for y in 0 ..< N {if b.ship[x][y] != .None {n += 1}}}
	return n
}

@(test)
fleets_fit :: proc(t: ^testing.T) {
	g: Game
	for seed in u64(1) ..< 100 {
		init(&g, seed)
		random_fleet(&g, 0)
		testing.expect_value(t, count_cells(&g.board[0]), 19)
		testing.expect_value(t, count_cells(&g.board[1]), 19)
		for s in ORDER {testing.expect(t, placed(&g, 1, s))}
	}
}

@(test)
placing_follows_the_listing :: proc(t: ^testing.T) {
	g: Game
	init(&g, 3)
	testing.expect(t, place(&g, 0, .Cruiser, 0, 0, true))
	testing.expect(t, !place(&g, 0, .Battleship, 7, 1, true)) // off the right
	testing.expect(t, !place(&g, 0, .Battleship, 2, 0, false)) // crosses the cruiser
	testing.expect(t, place(&g, 0, .Battleship, 9, 6, false))
	testing.expect(t, !place(&g, 0, .Sub1, 0, 8, false)) // off the bottom
}

@(test)
shots_hit_sink_and_win :: proc(t: ^testing.T) {
	g: Game
	init(&g, 5)
	clear_fleet(&g, 1)
	place(&g, 1, .Destroyer1, 0, 0, true)
	r, _ := shoot(&g, 5, 5)
	testing.expect_value(t, r, Result.Miss)
	testing.expect_value(t, g.turn, 1)
	g.turn = 0
	r, _ = shoot(&g, 5, 5)
	testing.expect_value(t, r, Result.Again)
	testing.expect_value(t, g.turn, 0)
	r, _ = shoot(&g, 0, 0)
	testing.expect_value(t, r, Result.Hit)
	// pretend the rest of the fleet is gone
	g.board[1].sunk_count = SHIPS - 1
	g.turn = 0
	s: Ship
	r, s = shoot(&g, 1, 0)
	testing.expect_value(t, r, Result.Sunk)
	testing.expect_value(t, s, Ship.Destroyer1)
	testing.expect(t, g.over)
	testing.expect_value(t, g.winner, 0)
}

@(test)
the_trs80_walks_from_a_hit :: proc(t: ^testing.T) {
	g: Game
	init(&g, 9)
	clear_fleet(&g, 0)
	place(&g, 0, .Battleship, 3, 5, true) // (3..6, 5)
	fire(&g, 0, 4, 5)
	x, y := computer_target(&g)
	testing.expect_value(t, [2]int{x, y}, [2]int{4, 4}) // up first
	fire(&g, 0, x, y)
	x, y = computer_target(&g)
	testing.expect_value(t, [2]int{x, y}, [2]int{5, 5}) // up failed on the miss: right
	fire(&g, 0, x, y)
	x, y = computer_target(&g)
	testing.expect_value(t, [2]int{x, y}, [2]int{6, 5}) // past its hits
	fire(&g, 0, x, y)
	x, y = computer_target(&g)
	testing.expect_value(t, [2]int{x, y}, [2]int{7, 5})
	fire(&g, 0, x, y) // a miss: right is done
	x, y = computer_target(&g)
	testing.expect_value(t, [2]int{x, y}, [2]int{4, 6}) // down
}

@(test)
sinking_shows_letters :: proc(t: ^testing.T) {
	g: Game
	init(&g, 2)
	clear_fleet(&g, 0)
	place(&g, 0, .Destroyer2, 0, 0, false)
	fire(&g, 0, 0, 0)
	r, s := fire(&g, 0, 0, 1)
	testing.expect_value(t, r, Result.Sunk)
	testing.expect_value(t, s, Ship.Destroyer2)
	testing.expect_value(t, g.know[0][0], Know.Sunk)
	// with nothing but a sunk ship known, the shot is a random empty cell
	x, y := computer_target(&g)
	testing.expect(t, blank(&g, x, y))
}
