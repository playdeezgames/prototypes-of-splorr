#+build !js
package golf

import "core:log"
import "core:math"
import "core:testing"

// How far every spot is from the cup by the way round the walls.
CELL :: 2
GW :: 64
GH :: 48
Way :: [GH][GW]int

way :: proc(h: ^Hole) -> (d: Way) {
	open: [GH][GW]bool
	for y in 0 ..< GH {
		for x in 0 ..< GW {
			p := [2]f32{f32(x) + 0.5, f32(y) + 0.5} * CELL
			d[y][x] = 999
			open[y][x] = true
			for w in h.wall {
				e := w.b - w.a
				n := p - (w.a + e * clamp(dot(p - w.a, e) / dot(e, e), 0, 1))
				if dot(n, n) < 5 {open[y][x] = false}
			}
		}
	}
	todo: [dynamic; GW * GH][2]int
	c := [2]int{int(h.cup.x) / CELL, int(h.cup.y) / CELL}
	d[c.y][c.x] = 0
	append(&todo, c)
	for i := 0; i < len(todo); i += 1 {
		q := todo[i]
		for s in ([4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) {
			n := q + s
			if n.x < 0 || n.y < 0 || n.x >= GW || n.y >= GH || !open[n.y][n.x] || d[n.y][n.x] < 999 {continue}
			d[n.y][n.x] = d[q.y][q.x] + 1
			append(&todo, n)
		}
	}
	return
}

at :: proc(d: ^Way, p: [2]f32) -> int {
	best := 999
	for y in -1 ..= 1 {
		for x in -1 ..= 1 {
			i, j := int(p.x) / CELL + x, int(p.y) / CELL + y
			if i >= 0 && j >= 0 && i < GW && j < GH {best = min(best, d[j][i])}
		}
	}
	return best
}

// Tries `looks` strokes in the head, plays the best with an unsteady hand (degrees).
round :: proc(t: ^testing.T, seed: int, looks: int, hand: f32, card: ^[HOLES]int, aces: ^[HOLES]int) {
	g: Game
	start(&g, 1, u64(seed * 7919))
	for g.phase != .Done {
		d := way(&g.hole)
		testing.expectf(t, at(&d, g.ball) < 999, "hole %d: no way from %v", g.n + 1, g.ball)
		for g.phase == .Aim {
			best, angle, power := max(int), f32(0), 1
			for _ in 0 ..< looks {
				a, p := f32(rnd(&g, 720)) * math.PI / 360, 1 + rnd(&g, 9)
				e, cup := foresee(&g.hole, g.ball, a, p)
				v := cup ? -1 : at(&d, e)
				if v < best {best, angle, power = v, a, p}
			}
			angle += (f32(rnd(&g, 201)) - 100) / 100 * hand * math.PI / 180
			hit(&g, angle, power)
			for g.phase == .Roll {step(&g, 1.0 / 60)}
			testing.expectf(t, at(&d, g.ball) < 999, "hole %d: the ball got out to %v", g.n + 1, g.ball)
			if at(&d, g.ball) == 999 {return}
		}
		card[g.n] += g.card[0][g.n]
		if g.card[0][g.n] == 1 {aces[g.n] += 1}
		next(&g)
	}
}

@(test)
rounds :: proc(t: ^testing.T) {
	N :: 12
	for k in ([3][2]int{{40, 4}, {250, 2}, {1500, 0}}) {
		card, aces: [HOLES]int
		for s in 1 ..= N {round(t, s, k[0], f32(k[1]), &card, &aces)}
		sum := 0
		for c in card {sum += c}
		log.infof("%d looks, hand %d: %.1f strokes a round (par 24), by hole %v / %d, in one %v", k[0], k[1], f32(sum) / N, card, N, aces)
	}
}
