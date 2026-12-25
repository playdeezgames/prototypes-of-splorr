#+build !js
package escape

import "core:log"
import "core:math"
import "core:testing"

@(test)
every_maze_has_one_way_through :: proc(t: ^testing.T) {
	g: Game
	for level in 1 ..= LEVELS {
		sum := 0
		for i in 0 ..< 300 {
			start(&g, level, u64(i + 1) * 7919)
			testing.expect_value(t, g.ncuts, g.w * g.h - 1)
			d := distances(&g)
			for y in 0 ..< g.h {for x in 0 ..< g.w {
				testing.expect(t, d[y][x] >= 0)
				for e in g.open[y][x] {testing.expect(t, inside(&g, x + DX[e], y + DY[e]) && back(e) in g.open[y + DY[e]][x + DX[e]])}
			}}
			sum += g.shortest
		}
		log.infof("level %d: %d by %d, %d steps on average", level, g.w, g.h, sum / 300)
	}
}

walk_out :: proc(g: ^Game) {
	d := distances(g)
	for !g.out {
		if is_exit(g, g.x, g.y, .East) {g.dir = .East} else {
			for e in g.open[g.y][g.x] {if d[g.y + DY[e]][g.x + DX[e]] < d[g.y][g.x] {g.dir = e}}
		}
		if !forward(g) {break}
	}
}

@(test)
the_shortest_way_is_a_hundred :: proc(t: ^testing.T) {
	g: Game
	for i in 0 ..< 200 {
		start(&g, i % 10 + 1, u64(i + 1) * 31)
		walk_out(&g)
		testing.expect(t, g.out)
		testing.expect_value(t, g.steps, g.shortest)
		testing.expect_value(t, score(&g), 100)
	}
	start(&g, 3, 8)
	look(&g)
	look(&g)
	walk_out(&g)
	testing.expect_value(t, score(&g), 80)
}

@(test)
walls_stop_you :: proc(t: ^testing.T) {
	g: Game
	start(&g, 5, 99)
	turn(&g, 2)
	testing.expect_value(t, g.dir, Dir.West)
	testing.expect(t, !forward(&g))
	testing.expect_value(t, g.steps, 0)
}

// Straight ahead, the eye must meet a wall just where the feet would.
@(test)
the_eye_agrees_with_the_feet :: proc(t: ^testing.T) {
	g: Game
	for i in 0 ..< 300 {
		start(&g, i % 10 + 1, u64(i + 1) * 577)
		g.x, g.y, g.dir = rnd(&g, g.w), rnd(&g, g.h), Dir(rnd(&g, 4))
		s := cast_ray(&g, f32(g.x) + 0.5, f32(g.y) + 0.5, f32(DX[g.dir]), f32(DY[g.dir]))
		n := 0
		for forward(&g) && !g.out {n += 1}
		testing.expect_value(t, int(math.round(s.dist - 0.5)), n)
		testing.expect_value(t, s.exit, g.out)
	}
}
