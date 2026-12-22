#+build !js
package picture_puzzles

import "core:testing"

@(test)
every_picture_is_whole :: proc(t: ^testing.T) {
	g: Game
	seed(&g, 5)
	for p in Puzzle {
		start(&g, p)
		lit := 0
		for row in g.art {
			for c in row {
				if p == .Letter {
					testing.expect(t, c >= 32 && c < 96)
				} else {
					testing.expect(t, c >= 128 && c <= 191)
				}
				if c != 32 && c != 128 {lit += 1}
			}
		}
		testing.expect(t, lit > 20)
		for s in LETTER {testing.expect_value(t, len(s), WIDTH)}
	}
}

@(test)
scrambled_then_solved_in_par :: proc(t: ^testing.T) {
	g: Game
	for s in 1 ..= 50 {
		seed(&g, u64(s) * 104729)
		start(&g, .Milk_Truck)
		testing.expect(t, !solved(&g))
		seen: [PIECES]bool
		for k in g.at {seen[k] = true}
		for v in seen {testing.expect(t, v)}
		for i in 0 ..< PIECES {
			for j in i + 1 ..< PIECES {
				if g.at[i] != i && g.at[j] == i {switch_pieces(&g, i, j)}
			}
		}
		testing.expect(t, solved(&g))
		testing.expect_value(t, g.moves, g.par)
	}
}

@(test)
twins_are_the_same_piece :: proc(t: ^testing.T) {
	g: Game
	seed(&g, 1)
	start(&g, .Diamond)
	for i in 0 ..< PIECES {g.at[i] = i}
	g.art[3] = g.art[7]
	switch_pieces(&g, 3, 7)
	testing.expect(t, solved(&g))
	switch_pieces(&g, 0, 1)
	testing.expect(t, !solved(&g))
}

@(test)
tangle_is_new_each_time :: proc(t: ^testing.T) {
	g: Game
	seed(&g, 77)
	start(&g, .Tangle)
	a := g.art
	start(&g, .Tangle)
	testing.expect(t, a != g.art)
}
