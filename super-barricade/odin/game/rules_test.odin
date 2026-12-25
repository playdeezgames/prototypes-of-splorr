#+build !js
package super_barricade

import "core:fmt"
import "core:testing"

@(test)
walls_and_corners :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Easy, 1)
	tick(&g)
	testing.expect(t, g.ticks == 0) // nobody has turned yet
	steer(&g, 0, 0)
	for _ in 0 ..< 2 {tick(&g)}
	testing.expect(t, g.crashed == -1 && g.y[0] == 1)
	tick(&g)
	testing.expect(t, g.crashed == 0 && g.score == {0, 1})
	round(&g)
	testing.expect(t, g.first == 1 && g.score == {0, 1} && !g.going)
	// straight back is ignored
	steer(&g, 0, 2)
	tick(&g)
	steer(&g, 0, 6)
	tick(&g)
	testing.expect(t, g.crashed == -1 && g.x[0] == 8)
}

@(test)
diagonals_are_not_solid :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Easy, 1)
	// a diagonal wall falling to the right
	for i in 0 ..< 6 {g.cells[10 + i][20 + i] = 2}
	g.x[0], g.y[0] = 22, 13 // under it
	g.dir[0], g.want[0] = 2, 2
	steer(&g, 0, 1) // up and to the right, between (22, 12) and (23, 13)
	tick(&g)
	testing.expect(t, g.crashed == -1 && g.x[0] == 23 && g.y[0] == 12)
	// a straight move into it crashes
	g.x[0], g.y[0] = 21, 12
	g.dir[0], g.want[0] = 1, 2
	tick(&g)
	testing.expect(t, g.crashed == 0)
}

// Each level should beat the one below it.
@(test)
levels :: proc(t: ^testing.T) {
	for pair in ([2][2]Level{{.Easy, .Fair}, {.Fair, .Hard}}) {
		wins, ticks := [2]int{}, 0
		for seed in 1 ..= 20 {
			g: Game
			start(&g, .Easy, u64(seed) * 7919)
			if seed % 2 == 0 {round(&g)}
			g.going = true
			for g.crashed < 0 {
				g.level = pair[0]
				g.want[0] = think(&g, 0)
				g.level = pair[1]
				tick(&g, true)
			}
			wins[1 - g.crashed] += 1
			ticks += g.ticks
		}
		fmt.println(pair, wins, "mean ticks", ticks / 20)
		testing.expect(t, wins[1] >= 15)
	}
}
