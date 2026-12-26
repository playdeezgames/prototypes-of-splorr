#+build !js
package ring_road

import "core:log"
import "core:testing"

on_road :: proc(c: Car) -> bool {
	dx, dy := abs(c.x - CX), abs(c.y - CY)
	return dx == c.ring + 6 && dy <= c.ring + 1 || dy == c.ring + 1 && dx <= c.ring + 6
}

@(test)
rings :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1)
	n := 0
	for r in g.mines {for m in r {n += int(m)}}
	testing.expect(t, n == RACK)
	// alone on each ring, a car comes round to where it was
	for ring in 1 ..= RINGS {
		c := Car{x = 12, y = CY + ring + 1, dir = .Right, ring = ring}
		for i in 1 ..= 200 {
			move(&c, 3)
			testing.expect(t, on_road(c))
			if c.x == 12 && c.y == CY + ring + 1 {
				testing.expect(t, i == 4 * (2 * ring + 7))
				break
			}
			testing.expect(t, i < 200)
		}
	}
}

@(test)
turning :: proc(t: ^testing.T) {
	c := Car{x = 10, y = 12, dir = .Right, ring = 5}
	testing.expect(t, in_gap(c) && outward(c, .Up) == -1 && outward(c, .Down) == 1 && outward(c, .Left) == 0)
	testing.expect(t, !shift(&c, 1) && shift(&c, -1) && c.y == 11 && c.ring == 4)
	c.x = 12
	testing.expect(t, !in_gap(c))
	d := Car{x = 0, y = 5, dir = .Down, ring = 5}
	testing.expect(t, in_gap(d) && outward(d, .Right) == -1)
	d.dir = .Up
	testing.expect(t, !in_gap(d))
}

// If nothing is done, the two meet on the outer ring.
@(test)
head_on :: proc(t: ^testing.T) {
	g: Game
	start(&g, 3)
	for _ in 0 ..< 200 {
		tick(&g)
		if g.crashed {break}
	}
	testing.expect(t, g.crashed && g.cars == 2 && g.score > 20 && g.left < RACK)
	go_on(&g)
	testing.expect(t, !g.crashed && g.left < RACK && g.rack == 1)
}

Plan :: struct {
	worth: int,
	turn:  int,
	fast:  bool,
}

// Looks some gaps ahead at every way to turn, at both speeds.
look :: proc(g: Game, depth: int) -> Plan {
	best := Plan{worth = -1 << 30}
	for z in ([3]int{0, -1, 1}) {for fast in ([2]bool{false, true}) {
		if z != 0 && (g.you.ring + z < 1 || g.you.ring + z > RINGS) {continue}
		h := g
		h.fast, h.turn = fast, z
		sum := 0
		for i in 0 ..< 80 {
			tick(&h)
			sum += h.got
			h.turn = h.turned ? 0 : h.turn
			if h.crashed {
				sum -= 1000 - i
				break
			}
			if h.cleared {
				sum += 500
				break
			}
			// the next place where there is a choice
			if (h.half % 2 == 0 || h.fast) && in_gap(h.you) && i > 0 {
				if depth > 0 {sum += look(h, depth - 1).worth}
				break
			}
		}
		if sum > best.worth {best = {sum, z, fast}}
	}}
	return best
}

@(test)
driver :: proc(t: ^testing.T) {
	racks, score, most := 0, 0, 0
	N :: 6
	for s in 0 ..< N {
		g: Game
		start(&g, u64(s + 1) * 7919)
		for i := 0; i < 12000 && !over(&g) && g.rack < 6; i += 1 {
			if g.crashed || g.cleared {go_on(&g)}
			if in_gap(g.you) {
				p := look(g, 3)
				g.turn, g.fast = p.turn, p.fast
			} else {g.turn = 0}
			tick(&g)
			testing.expect(t, on_road(g.you) && on_road(g.them[0]))
			n := 0
			for r in g.mines {for m in r {n += m > 0 ? 1 : 0}}
			testing.expect(t, n == g.left)
		}
		racks += g.rack - 1
		most = max(most, g.rack - 1)
		score += g.score
		log.infof("driver %d: %d racks, %d points, %d cars left", s, g.rack - 1, g.score, g.cars)
	}
	testing.expect(t, racks >= N)
}
