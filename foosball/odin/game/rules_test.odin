#+build !js
package foosball

import "core:fmt"
import "core:testing"

@(test)
men_come_round :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, 0, 15, .Fair, 4)
	g.at[0] = 11
	_, a := on_man(&g, 0, 12.5)
	_, b := on_man(&g, 0, 1)
	_, c := on_man(&g, 0, 5)
	_, d := on_man(&g, 0, 37)
	testing.expect(t, a && b && !c && d)
	move(&g, 0, 2)
	testing.expect(t, g.at[0] == 1)
	move(&g, 0, -3)
	testing.expect(t, g.at[0] == 10)
	pull(&g, 0, 20, 100)
	o, hit := on_man(&g, 0, 20)
	testing.expect(t, hit && abs(o - 1.5) < 0.01)
}

@(test)
kicks_and_goals :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, 0, 2, .Fair, 4)
	serve(&g)
	g.x, g.y, g.dx, g.slant = 23.5, 20, -1, 0
	// yellow's rod at 22.5 is out of the way, orange's at 16.5 is not
	pull(&g, 1, 26, 100)
	pull(&g, 0, 19, 100) // the ball takes him below the middle
	for _ in 0 ..< 200 {if g.touches == 0 {step(&g, 0.01)}}
	testing.expect(t, g.touches == 1 && g.dx == 1 && g.slant > 0.5 && abs(g.x - 17.4) < 0.3)
	// nobody in the way
	g.x, g.y, g.dx, g.slant = 3, 20, -1, 0
	for _ in 0 ..< 60 {step(&g, 0.01)}
	testing.expect(t, g.score == {0, 1} && !g.playing && g.dx == 1 && .Goal in g.events)
	serve(&g)
	g.x = 0.1
	g.dx = -1
	step(&g, 0.05)
	testing.expect(t, won(&g) == 1)
	serve(&g)
	testing.expect(t, !g.playing)
}

@(test)
the_ball_is_foreseen :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, 0, 15, .Fair, 4)
	serve(&g)
	g.at = {0, 0}
	g.men = -1 // no men at all
	g.x, g.y, g.dx, g.slant = 2, 30, 1, 0.9
	y := ahead(&g, 36)
	for g.x < 36 {step(&g, 0.002)}
	testing.expectf(t, abs(g.y - y) < 0.2, "%f %f", g.y, y)
}

@(test)
levels :: proc(t: ^testing.T) {
	for men in 1 ..= 3 {
		for pair in ([2][2]Level{{.Easy, .Fair}, {.Fair, .Hard}}) {
			wins: [2]int
			touches, goals, time := 0, 0, f32(0)
			for seed in 1 ..= 20 {
				g: Game
				start(&g, men, 1, 15, .Fair, u64(seed) * 7919)
				for won(&g) < 0 && time < 90000 {
					serve(&g)
					g.level = pair[0]
					think(&g, 0, 1.0 / 60)
					g.level = pair[1]
					n := g.touches
					step(&g, 1.0 / 60, true)
					touches += max(g.touches - n, 0)
					time += 1.0 / 60
				}
				if w := won(&g); w >= 0 {wins[w] += 1}
				goals += g.score[0] + g.score[1]
			}
			fmt.println("men", men, pair, wins, "touches a goal", touches / max(goals, 1), "seconds a goal", time / f32(max(goals, 1)))
			testing.expect(t, wins[1] >= 14)
		}
	}
}
