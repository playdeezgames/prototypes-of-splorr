#+build !js
package convoy

import "core:log"
import "core:testing"

// Steps to go to the harbor, by breadth first, going round submarines and, if careful, aircraft.
Costs :: [ROWS][COLS]int

// The way is thought out each morning, not at every step.
costs :: proc(g: ^Game, careful: bool) -> (cost: Costs) {
	for &r in cost {for &c in r {c = 1 << 20}}
	h := HARBOR[g.port]
	cost[h.y][h.x] = 0
	for changed := true; changed; {
		changed = false
		for y in 0 ..< ROWS {
			for back in 0 ..< COLS {
				x := COLS - 1 - back // the harbors are in the east
				p := [2]int{x, y}
				if !open(g, p) {continue}
				own := 10
				if careful {
					own += air_risk(g, p) / 10
					for b in g.boat[:g.boats] {if d := far(b, p); d < 4 {own += (4 - d) * 6}}
				}
				for dy in -1 ..= 1 {
					for dx in -1 ..= 1 {
						q := p + {dx, dy}
						if on_map(q) && cost[q.y][q.x] + own < cost[y][x] {
							cost[y][x] = cost[q.y][q.x] + own
							changed = true
						}
					}
				}
			}
		}
	}
	return
}

route :: proc(g: ^Game, cost: ^Costs) -> [2]int {
	best, at := 1 << 21, [2]int{}
	for dy in -1 ..= 1 {
		for dx in -1 ..= 1 {
			d := [2]int{dx, dy}
			if can_move(g, d) && cost[g.at.y + dy][g.at.x + dx] < best {best, at = cost[g.at.y + dy][g.at.x + dx], d}
		}
	}
	return at
}

// off: how far a shot goes wide, in the sky's units; slack: how many depth steps wrong.
play_voyage :: proc(t: ^testing.T, g: ^Game, off, slack: int, careful: bool) {
	if careful {fill(g)} else {for g.ships < SHIPS {load(g, Cargo(rnd(g, 8)))}}
	testing.expect(t, sail(g, g.fallen ? .Archangel : .Murmansk))
	least: f32 = 99
	cost: Costs
	day := 0
	for n := 0; g.phase != .Port; n += 1 {
		if !testing.expect(t, n < 200_000) {return}
		#partial switch g.phase {
		case .Sea:
			if day != g.day {cost, day = costs(g, careful), g.day}
			testing.expect(t, move(g, route(g, &cost)))
		case .Air:
			if g.air.shell <= 0 && g.air.reload <= 0 && g.air.at.x > 5 {
				shoot(g, ahead(&g.air) + {f32(rnd(g, off * 2 + 1) - off), f32(rnd(g, off * 2 + 1) - off)})
			}
			air_step(g, 1.0 / 30)
		case .Radar:
			r := &g.radar
			radar_move(g, {sgn(r.sub.x - r.you.x), sgn(r.sub.y - r.you.y)})
			least = 99
		case .Sonar:
			s := &g.sonar
			least = min(least, echo(s))
			if s.fuse <= 0 && echo(s) > least + 0.6 {
				set_depth(g, int(least + 0.5) + rnd(g, slack * 2 + 1) - slack)
				drop(g)
			}
			sonar_step(g, 1.0 / 30)
		case .Rerun:
			rerun(g, true)
		case .Repair:
			repair(g, careful || rnd(g, 2) == 0)
		case .Evening:
			if g.drilled || !(careful ? drill_air(g) : drill_sub(g)) {morning(g)}
		}
		testing.expect(t, g.ships >= 0 && g.points >= 0)
	}
}

@(test)
ways :: proc(t: ^testing.T) {
	for y in 0 ..< ROWS {testing.expect_value(t, len(LAND[y]), COLS)}
	testing.expect(t, LAND[2][35] == 'M' && LAND[2][41] == 'A')
	for b in BASES {testing.expect(t, LAND[b.y][b.x] == '#')}
	for v in 0 ..< 6 {
		g: Game
		start(&g, 6, 5)
		g.voyage = v
		for p in Port {
			h := g
			fill(&h)
			sail(&h, p)
			h.boats = 0
			n := 0
			cost := costs(&h, false)
			for h.phase == .Sea && n < 99 {
				h.moves = 9
				move(&h, route(&h, &cost))
				n += 1
			}
			log.infof("%v %d to %v: %d moves", season(&g), year(&g), p, n)
			testing.expect(t, n <= DUE[p] * 3)
		}
	}
}

@(test)
careers :: proc(t: ^testing.T) {
	last := 1 << 30
	for skill in 0 ..< 3 {
		for length in ([?]int{1, 6, 18}) {
			N :: 16
			sum: Tally
			ranks: [Rank]int
			points, fell, all, fights: int
			for s in 1 ..= N {
				g: Game
				start(&g, length, u64(s * 7))
				for g.phase != .Done {
					play_voyage(t, &g, 4 + skill * 6, 1 + skill, skill < 2)
					if g.phase != .Port {return}
					fights += g.log.subs + g.log.planes
					if g.log.delivered == 0 {all += 1}
					next_voyage(&g)
				}
				ranks[g.rank] += 1
				points += g.points
				if g.fallen {fell += 1}
				sum.sunk += g.total.sunk
				sum.sailed += g.total.sailed
				sum.delivered += g.total.delivered
				sum.back += g.total.back
				sum.subs += g.total.subs
				sum.planes += g.total.planes
			}
			v := N * length
			log.infof("skill %d, %d voyages: %d points, ranks %v, Murmansk fell in %d of %d, sunk %.1f and sent back %.1f of 15, subs %.2f, planes %.2f a voyage, convoys lost %d", skill, length, points / N, ranks, fell, N, f32(sum.sunk) / f32(v), f32(sum.back) / f32(v), f32(sum.subs) / f32(v), f32(sum.planes) / f32(v), all)
			testing.expect_value(t, sum.sailed, sum.delivered + sum.sunk + sum.back)
			if length == 18 {
				testing.expect(t, points / N < last)
				last = points / N
			}
		}
	}
}

@(test)
keeping :: proc(t: ^testing.T) {
	g, h: Game
	start(&g, 18, 99)
	play_voyage(t, &g, 3, 1, true)
	next_voyage(&g)
	s := save(&g)
	testing.expect(t, restore(&h, s))
	testing.expect(t, h.need == g.need && h.points == g.points && h.rng == g.rng && h.voyage == 1 && h.total == g.total)
	testing.expect(t, !restore(&h, "1 2 3") && !restore(&h, ""))
	fill(&h)
	testing.expect(t, h.ships == SHIPS && !load(&h, .Fuel) && unload(&h) && load(&h, .Timber))
}
