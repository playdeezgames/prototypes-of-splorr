#+build !js
package bats

import "core:log"
import "core:testing"

@(test)
runs :: proc(t: ^testing.T) {
	for deep in 1 ..= 2 {
		cave, score, moves, jumps := 0, 0, 0, 0
		N := 30
		for s in 1 ..= N {
			g: Game
			start(&g, u64(s * 7919))
			for !g.over && g.cave < 30 {
				testing.expect(t, !g.fence[g.y][g.x] && left(&g) == swarm(g.cave))
				for !g.down && !g.clear {
					best, bx, by := 0, 0, 0
					for dy in -1 ..= 1 {for dx in -1 ..= 1 {
						v := judge(&g, dx, dy, deep)
						if v > 0 {v = v * 10 + roll(&g, 5)}
						if v > best {best, bx, by = v, dx, dy}
					}}
					before := left(&g)
					turn(&g, bx, by, best == 0)
					testing.expect(t, left(&g) <= before)
					moves += 1; jumps += int(best == 0)
					if g.moves > 3000 {testing.expect(t, false, "a cave that never ends"); return}
				}
				if !g.over {next(&g)}
			}
			cave += g.cave; score += g.score
		}
		log.info("looks ahead", deep, "cave", f32(cave) / f32(N), "score", score / N, "moves a run", moves / N, "jumps", f32(jumps) / f32(N))
	}
}

@(test)
bats_and_fences :: proc(t: ^testing.T) {
	g: Game
	g.lives, g.cave, g.rng = 3, 1, 5
	g.x, g.y = 10, 6
	g.fence[6][8] = true
	g.bat[0] = {on = true, x = 7, y = 6} // through a fence
	g.bat[1] = {on = true, x = 10, y = 1}
	g.bat[2] = {on = true, x = 11, y = 1} // the same place as the one before it
	e := turn(&g, 0, 0)
	testing.expect(t, .Zapped_Bat in e && .Bumped_Bat in e && g.killed == 2 && left(&g) == 1)
	g.fence[6][11] = true
	e = turn(&g, 1, 0)
	testing.expect(t, .Fence in e && g.down && g.lives == 2)
}
