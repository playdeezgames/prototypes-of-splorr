#+build !js
package miner

import "core:log"
import "core:testing"

// Goes for the nearest prospect by what it costs to dig there, and home with `load` ounces or more.
route :: proc(g: ^Game, home: bool, path: ^[dynamic; 512][2]int) -> int {
	// Dijkstra by plain relaxing: the board is small
	BIG :: 1 << 20
	cost: [H][W + 1]int
	from: [H][W + 1][2]int
	for &r in cost {for &c in r {c = BIG}}
	if in_car(g) && g.car < 0 {return BIG}
	cost[g.at.y][g.at.x] = 0
	for changed := true; changed; {
		changed = false
		for y in 0 ..< H {
			for x in 0 ..= W {
				if cost[y][x] == BIG {continue}
				if x < W && g.cell[y][x] == .Prospect {continue}
				for d in ([4][2]int{{-1, 0}, {1, 0}, {0, 1}, {0, -1}}) {
					n := [2]int{x, y} + d
					if n.x < 0 || n.x > W || n.y < 0 || n.y >= H {continue}
					c := cost[y][x] + 1
					if n.x == W {
						if n.y >= g.drowned {continue}
					} else {
						if x == W && d.x == 0 {continue}
						#partial switch g.cell[n.y][n.x] {
						case .Rock, .Water:
							continue
						case .Earth:
							c += 6
						case .Prospect:
							if home {continue}
						}
					}
					if c < cost[n.y][n.x] {cost[n.y][n.x], from[n.y][n.x], changed = c, {x, y}, true}
				}
			}
		}
	}
	best := BIG
	goal: [2]int
	for y in 0 ..< H {
		for x in 0 ..= W {
			ok := home ? x == W && y < g.drowned : x < W && g.cell[y][x] == .Prospect
			if ok && cost[y][x] < best {best, goal = cost[y][x], {x, y}}
		}
	}
	if best >= BIG {return BIG}
	clear(path)
	for goal != g.at {
		f := from[goal.y][goal.x]
		append(path, goal - f)
		goal = f
	}
	return best
}

dig :: proc(g: ^Game, load: int) -> int {
	hurt := 0
	path: [dynamic; 512][2]int
	for n := 0; !g.over && n < 3000; n += 1 {
		home := g.gold >= load || g.left == 0 && g.gold > 0
		d: [2]int
		if g.at.y == SURFACE {
			d = g.gold > 0 ? {-1, 0} : {1, 0}
			if in_car(g) {d = g.gold > 0 ? {-1, 0} : {0, 1}}
			if g.left == 0 && g.gold == 0 {break}
		} else if in_car(g) && (home || g.car < 0) {
			d = {0, home ? -1 : 1}
		} else {
			if len(path) == 0 {
				if trapped(g) {hurt = 1}
				if route(g, home, &path) >= 1 << 20 {
					if home || trapped(g) || route(g, true, &path) >= 1 << 20 {break}
					if g.gold == 0 {break}
				}
				if len(path) == 0 {break}
			}
			d = pop(&path)
		}
		#partial switch move(g, d) {
		case .Walk, .Dig, .Lift:
		case:
			clear(&path)
		}
	}
	return hurt
}

@(test)
claims :: proc(t: ^testing.T) {
	for l in Level {
		for load in ([3]int{1, 3, 6}) {
			won, stuck, broke, steps := 0, 0, 0, 0
			for s in 1 ..= 40 {
				g: Game
				start(&g, l, u64(s * 104729))
				h := dig(&g, load)
				testing.expect(t, g.won == (g.money >= GOAL))
				if g.won {won += 1; steps += g.steps} else if h > 0 {stuck += 1} else if g.money <= 0 {broke += 1}
			}
			log.infof("%v home with %d oz: won %d of 40, trapped %d, broke %d, %d steps a win", l, load, won, stuck, broke, steps / max(won, 1))
		}
	}
}

@(test)
water_and_lift :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Listing, 5)
	g.cell = {}
	testing.expect_value(t, move(&g, {0, 1}), Event.Blocked)
	for !in_car(&g) {move(&g, {1, 0})}
	testing.expect_value(t, move(&g, {0, 1}), Event.Lift)
	testing.expect_value(t, move(&g, {-1, 0}), Event.Blocked)
	for _ in 0 ..< 3 {move(&g, {0, 1})}
	testing.expect_value(t, g.car, 2)
	testing.expect_value(t, move(&g, {-1, 0}), Event.Dig)
	testing.expect_value(t, g.money, MONEY - DIG)
	// a wet tunnel reaches the shaft above: the car is hauled up, and the way to it is to dig higher
	h := g
	h.cell[1][W - 1] = .Open
	flood(&h, {W - 2, 1})
	testing.expect_value(t, h.drowned, 1)
	testing.expect_value(t, h.car, 0)
	testing.expect(t, !trapped(&h))
	h.cell[0] = .Rock
	testing.expect(t, trapped(&h))
	flood(&g, {W - 2, 6})
	testing.expect(t, !trapped(&g))
	testing.expect_value(t, move(&g, {1, 0}), Event.Lift)
	testing.expect_value(t, move(&g, {0, -1}), Event.Lift)
}
