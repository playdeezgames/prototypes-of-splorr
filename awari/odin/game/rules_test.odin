#+build !js
package awari

import "core:testing"

@(test)
thirty_six_beans_to_start :: proc(t: ^testing.T) {
	b := new_board()
	n := 0
	for v in b {n += v}
	testing.expect_value(t, n, 36)
	testing.expect_value(t, b[HOME_SOUTH], 0)
}

@(test)
a_last_bean_home_goes_again :: proc(t: ^testing.T) {
	b := new_board()
	r := sow(&b, 3, HOME_SOUTH) // 3 beans: 4, 5, home
	testing.expect(t, r.again)
	testing.expect_value(t, b[HOME_SOUTH], 1)
	testing.expect_value(t, b[4], 4)
}

@(test)
homes_are_skipped_unless_last :: proc(t: ^testing.T) {
	b: Board
	b[5] = 3 // 5 -> skips home 6 -> 7, 8, 9
	r := sow(&b, 5, HOME_SOUTH)
	testing.expect_value(t, b[HOME_SOUTH], 0)
	testing.expect_value(t, b[7], 1)
	testing.expect_value(t, b[9], 1)
	testing.expect_value(t, r.last, 9)
	// a last bean may fall in the other side's home
	c: Board
	c[11] = 2
	c[0] = 1
	r = sow(&c, 11, HOME_SOUTH)
	testing.expect_value(t, c[HOME_NORTH], 1)
	testing.expect_value(t, r.last, 13)
}

@(test)
an_empty_hole_captures_opposite :: proc(t: ^testing.T) {
	b: Board
	b[1] = 1
	b[2] = 0
	b[10] = 4 // opposite of 2 is 12-2 = 10
	r := sow(&b, 1, HOME_SOUTH)
	testing.expect_value(t, r.captured, 5)
	testing.expect_value(t, b[HOME_SOUTH], 5)
	testing.expect_value(t, b[2], 0)
	testing.expect_value(t, b[10], 0)
	// nothing opposite: no capture
	c: Board
	c[1] = 1
	r = sow(&c, 1, HOME_SOUTH)
	testing.expect_value(t, r.captured, 0)
	testing.expect_value(t, c[2], 1)
}

@(test)
the_loser_of_the_last_move_loses_his_beans :: proc(t: ^testing.T) {
	b: Board
	b[HOME_SOUTH] = 20
	b[HOME_NORTH] = 12
	b[8] = 4
	k := settle(&b, .South)
	testing.expect_value(t, k, 4)
	testing.expect_value(t, b[HOME_NORTH], 8)
}

@(test)
a_round_ends_and_is_tallied :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	init(&g, .Two_Players)
	g.board = {}
	g.board[5] = 1
	g.board[HOME_SOUTH] = 10
	g.board[9] = 2
	g.board[HOME_NORTH] = 5
	testing.expect(t, play(&g, 5)) // 5 -> home 6 (last), side empty
	testing.expect(t, g.over)
	testing.expect_value(t, g.board[HOME_SOUTH], 11)
	testing.expect_value(t, g.board[HOME_NORTH], 3)
	testing.expect_value(t, g.wins, 1)
}

@(test)
the_record_is_base_six :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	init(&g, .Two_Players)
	play(&g, 0) // 0 -> 1,2,3: North to move
	play(&g, 2)
	testing.expect_value(t, g.record, i64(2))
	testing.expect_value(t, g.moves, 2)
}

@(test)
the_medicine_man_takes_a_free_turn :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	init(&g, .Medicine_Man)
	g.board[12] = 1
	testing.expect_value(t, medicine_man_move(&g), 5)
	g.board[12] = 0
	g.board[11] = 2
	testing.expect_value(t, medicine_man_move(&g), 4)
}

@(test)
the_medicine_man_learns_from_a_loss :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	init(&g, .Medicine_Man)
	n := len(g.memory)
	testing.expect_value(t, n, len(START_MEMORY))
	g.board = {}
	g.board[5] = 1
	g.board[HOME_SOUTH] = 10
	g.board[9] = 1
	g.record = 777
	play(&g, 5)
	testing.expect(t, g.learned)
	testing.expect_value(t, len(g.memory), n + 1)
	testing.expect_value(t, g.memory[n], i64(777 * 6 + 5))
}

@(test)
memory_steers_away_from_a_lost_opening :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	init(&g, .Medicine_Man)
	play(&g, 0) // South opens with hole 1
	free_choice := medicine_man_move(&g)
	// remember a lost game that opened 0 then free_choice
	clear(&g.memory)
	append(&g.memory, i64(free_choice) * pow6(6))
	steered := medicine_man_move(&g)
	testing.expect(t, steered != free_choice || g.board[7 + steered] > 0)
	testing.expect(t, legal(g.board, .North, steered))
}

@(test)
the_elder_beats_the_medicine_man_more_often_than_not :: proc(t: ^testing.T) {
	// The Elder plays South against the listing's computer.
	wins := 0
	for first in 0 ..< 6 {
		g: Game
		init(&g, .Medicine_Man)
		play(&g, first)
		for !g.over {
			pit: int
			if g.turn == .South {
				g.kind = .Elder
				pit = elder_move(&g)
				g.kind = .Medicine_Man
			} else {
				pit = medicine_man_move(&g)
			}
			testing.expect(t, play(&g, pit))
		}
		if g.wins == 1 {wins += 1}
		destroy(&g)
	}
	testing.expect(t, wins >= 4)
}
