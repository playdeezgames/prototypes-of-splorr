#+build !js
package nim

import "core:testing"

@(test)
deals_are_the_listings :: proc(t: ^testing.T) {
	g: Game
	for seed in u64(1) ..< 200 {
		init(&g, .Babbage, 3, false, 0, seed)
		for i in 0 ..< 3 {
			testing.expect(t, g.piles[i] >= LOW && g.piles[i] <= HIGH)
			for j in i + 1 ..< 3 {testing.expect(t, g.piles[i] != g.piles[j])}
		}
		testing.expect(t, nim_sum(&g) >= 2)
	}
}

@(test)
the_machine_zeroes_the_sum :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Babbage, 3, false, 1, 7)
	g.piles = {5, 7, 6, 0, 0}
	p, c := computer_move(&g)
	take(&g, p, c)
	testing.expect_value(t, nim_sum(&g), 0)
}

@(test)
last_coin_wins_or_loses :: proc(t: ^testing.T) {
	g: Game
	init(&g, .Two_Players, 3, false, 0, 3)
	g.piles = {0, 2, 0, 0, 0}
	testing.expect(t, !take(&g, 1, 3))
	take(&g, 1, 2)
	testing.expect(t, g.over)
	testing.expect_value(t, g.winner, 0)
	init(&g, .Two_Players, 3, true, 0, 3)
	g.piles = {0, 2, 0, 0, 0}
	take(&g, 1, 2)
	testing.expect_value(t, g.winner, 1)
}

play :: proc(g: ^Game, human_perfect: bool) {
	for !g.over {
		if g.turn == 1 {
			p, c := computer_move(g)
			take(g, p, c)
		} else if human_perfect {
			p, c, ok := best_move(g)
			if !ok {p, c = random_move(g)}
			take(g, p, c)
		} else {
			p, c := random_move(g)
			take(g, p, c)
		}
	}
}

@(test)
babbage_wins_against_chance_and_loses_to_perfect_play :: proc(t: ^testing.T) {
	for misere in ([]bool{false, true}) {
		for piles in 3 ..= 5 {
			g: Game
			won := 0
			for seed in u64(1) ..< 60 {
				init(&g, .Babbage, piles, misere, 0, seed)
				play(&g, true)
				testing.expectf(t, g.winner == 0, "perfect first mover lost (misere %v, %d piles)", misere, piles)
				init(&g, .Babbage, piles, misere, 0, seed)
				play(&g, false)
				if g.winner == 1 {won += 1}
			}
			testing.expectf(t, won > 50, "babbage won only %d of 59", won)
		}
	}
}

@(test)
pilfer_slips :: proc(t: ^testing.T) {
	g: Game
	b, p := 0, 0
	for seed in u64(1) ..< 200 {
		init(&g, .Babbage, 3, false, 1, seed)
		play(&g, false)
		if g.winner == 1 {b += 1}
		init(&g, .Pilfer, 3, false, 1, seed)
		play(&g, false)
		if g.winner == 1 {p += 1}
	}
	testing.expectf(t, p < b, "pilfer %d, babbage %d", p, b)
}
