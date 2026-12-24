#+build !js
package far_survey

import "core:fmt"
import "core:testing"

@(test)
what_lies_where :: proc(t: ^testing.T) {
	for size in Size {
		for s in 0 ..< 200 {
			g: Game
			begin(&g, size, u64(s) * 101 + 1)
			r, w, b, p := 0, 0, 0, 0
			for x, i in g.regions[:regions(size)] {
				r += x.raiders
				b += x.bases
				if x.kind == .Living {w += 1}
				if x.kind == .Pulsar {p += 1}
				if x.noise {testing.expect(t, x.kind == .Plain && (x.raiders > 0 || void(x)), "only raiders lurk in the noise")}
				testing.expect(t, i == home(size) || !x.seen)
			}
			testing.expect_value(t, r, RAIDERS[size])
			testing.expect_value(t, w, WORLDS[size])
			testing.expect_value(t, p, size == .Full ? 1 : 0)
			testing.expect_value(t, b, size == .Full ? 8 : 3)
			testing.expect(t, g.at == home(size) && g.regions[g.at].seen && can_report(&g) == near_base(&g))
		}
	}
}

near_base :: proc(g: ^Game) -> bool {
	for y in 0 ..< 8 {for x in 0 ..< 8 {if g.here[y][x] == .Base && far(g, x, y) <= 1 {return true}}}
	return false
}

find :: proc(g: ^Game, what: Thing) -> (x, y: int, ok: bool) {
	for j in 0 ..< 8 {for i in 0 ..< 8 {if g.here[j][i] == what {return i, j, true}}}
	return
}

// Flies up to something and next to it, round what is in the way.
visit :: proc(g: ^Game, what: Thing) -> bool {
	for _ in 0 ..< 30 {
		if g.end != .Going {return false}
		x, y, ok := find(g, what)
		if !ok {return false}
		if !fly(g, x, y) {
			if !works(g, .Engines) {repair(g); continue}
			fly(g, rnd(g, 8) - 1, rnd(g, 8) - 1)
			continue
		}
		for e in g.log {if e.what == .Docked || e.what == .Surveyed || e.what == .Orbit {return true}}
	}
	return false
}

fight :: proc(g: ^Game, red: bool) {
	for k := 0; raiders_here(g) > 0 && g.end == .Going && k < 60; k += 1 {
		set_alert(g, red ? 3 : 1)
		if g.power < 1300 && works(g, .Jump) {break}
		sight := false
		x, y, near := 0, 0, 99
		for r in raiders_list(g) {if sees(g, r.x, r.y) && far(g, r.x, r.y) < near {x, y, near, sight = r.x, r.y, far(g, r.x, r.y), true}}
		switch {
		case !sight:
			if !step(g, rnd(g, 3) - 2, g.y < 4 ? 1 : -1) {rest(g)}
		case g.torpedoes > 0 && works(g, .Torpedoes) && near > 2:
			torpedo(g, x, y)
		case works(g, .Beams):
			if !beams(g, near < 3 ? 250 : near < 5 ? 400 : 600) && !beams(g, 150) {rest(g)}
		case:
			if !repair(g) {rest(g)}
		}
	}
	set_alert(g, 1)
}

to_base :: proc(g: ^Game, speed: int) -> bool {
	best, cost := -1, 999.0
	for r, i in g.regions[:regions(g.size)] {
		if !r.seen || r.bases == 0 || r.raiders > 0 {continue}
		_, d := jump_cost(g, i, speed)
		if d < cost {best, cost = i, d}
	}
	if best < 0 {return false}
	if best != g.at {
		if !works(g, .Jump) {repair(g); return false}
		s := speed
		for s > 1 && !can_jump(g, best, s) {s -= 1}
		if !jump(g, best, s) {return false}
	}
	return visit(g, .Base)
}

// A captain with a plan: chart, survey, fight, refuel, go home.
survey :: proc(size: Size, seed: u64, fights, red: bool, speed: int) -> (g: Game, orders: int) {
	begin(&g, size, seed)
	for k := 0; k < 3000 && g.end == .Going; k += 1 {
		orders = k
		if fights || raiders_here(&g) > 0 && !works(&g, .Jump) {fight(&g, red)}
		if g.end != .Going {break}
		if !works(&g, .Jump) || !works(&g, .Long_Scan) {repair(&g); continue}
		if g.power < (fights ? 2200 : 1500) {if !to_base(&g, 3) {rest(&g)}; continue}
		_, back := jump_cost(&g, home(size), 4)
		if g.day + back + 8 > DAYS[size] {break}
		if g.regions[g.at].kind == .Living {visit(&g, .World); continue}
		// chart where most is unknown for the days it takes
		aim, worth := -1, 0.0
		for r, i in g.regions[:regions(size)] {
			if i == g.at || !r.seen || deadly(r) {continue}
			_, d := jump_cost(&g, i, speed)
			x, y, z := place(size, i)
			n := 0.0
			for m in 0 ..< 27 {
				q := index(size, x + m % 3 - 1, y + m / 3 % 3 - 1, z + m / 9 - 1)
				if q >= 0 && !g.regions[q].seen && !g.regions[q].noise {n += 1}
			}
			if r.planets > 0 && !r.been {n += 4}
			if r.kind == .Living && r.been {n += 20}
			if r.raiders > 0 {n = fights && g.power > 3000 ? n + f64(10 * r.raiders) : 0}
			if n / (d + 2) > worth {aim, worth = i, n / (d + 2)}
		}
		if g.log = {}; unknown_near(&g) && scan(&g) {continue}
		if aim < 0 {break}
		if !jump(&g, aim, speed) {rest(&g)}
	}
	if g.end == .Going {
		set_alert(&g, 1)
		for k := 0; k < 80 && g.end == .Going && g.at != home(size); k += 1 {
			if !works(&g, .Jump) {repair(&g); continue}
			s := 4
			for s > 1 && !can_jump(&g, home(size), s) {s -= 1}
			if !jump(&g, home(size), s) {to_base(&g, 2)}
		}
		if visit(&g, .Base) {report(&g)}
	}
	return
}

unknown_near :: proc(g: ^Game) -> bool {
	x, y, z := place(g.size, g.at)
	for d in 0 ..< 27 {
		q := index(g.size, x + d % 3 - 1, y + d / 3 % 3 - 1, z + d / 9 - 1)
		if q >= 0 && !g.regions[q].noise && !g.regions[q].seen {return true}
	}
	return false
}

@(test)
how_surveys_go :: proc(t: ^testing.T) {
	RUNS :: 200
	hows := [3]string{"charts only", "fights at green", "fights at red"}
	for size in Size {
		got: [3]int
		for how in 0 ..< 3 {
			ends: [End]int
			sum, sn, wr, sk, od := 0, 0, 0, 0, 0
			dy := 0.0
			for s in 0 ..< RUNS {
				g, k := survey(size, u64(s) * 7919 + 3, how > 0, how == 2, 3)
				ends[g.end] += 1
				if g.end == .Reported {sum += rating(&g)}
				sn += seen(&g); wr += surveyed(&g); sk += g.sunk; od += k; dy += g.day
			}
			got[how] = sum / RUNS
			fmt.printfln("%v %s: rating %d, seen %d, worlds %.1f, raiders %.1f, day %.0f, %d orders, ends %v", size, hows[how], sum / RUNS, sn / RUNS, f64(wr) / RUNS, f64(sk) / RUNS, dy / RUNS, od / RUNS, ends)
			testing.expect(t, ends[.Going] == 0, "a survey that never ends")
		}
		testing.expect(t, got[2] > got[0])
	}
}

@(test)
keeping_it :: proc(t: ^testing.T) {
	for size in Size {
		g, h: Game
		begin(&g, size, 77)
		scan(&g)
		step(&g, -1, 0)
		g.broken[.Jump] = 12
		s := save(&g, context.temp_allocator)
		testing.expect(t, len(s) < 4000)
		testing.expect(t, load(&h, s))
		testing.expect_value(t, save(&h, context.temp_allocator), s)
		testing.expect(t, h.regions == g.regions && h.here == g.here && h.force == g.force && h.broken == g.broken)
		testing.expect(t, !load(&h, s[:len(s) - 9]) && !load(&h, "") && !load(&h, "1 1 x"))
	}
}

@(test)
orders :: proc(t: ^testing.T) {
	g: Game
	begin(&g, .Full, 5)
	p, d := jump_cost(&g, home(.Full) - 3, 3)
	testing.expect_value(t, p, 81)
	testing.expect_value(t, d, 6)
	testing.expect_value(t, arrives(100, 1), 240)
	// a planet in the line of fire ends the command, a star does not
	g.here, g.force = {}, {}
	g.x, g.y = 0, 0
	g.here[0][5] = .Star
	testing.expect(t, torpedo(&g, 1, 0) && g.end == .Going && g.torpedoes == 2)
	g.here[0][2] = .Planet
	testing.expect(t, torpedo(&g, 7, 0) && g.end == .Dismissed)
	begin(&g, .Full, 6)
	g.regions[0] = {kind = .Black_Hole, seen = true}
	testing.expect(t, !can_jump(&g, 0, 2), "a danger on the chart")
	g.regions[0].seen = false
	testing.expect(t, jump(&g, 0, 2) && g.end == .Black_Hole)
	begin(&g, .Full, 7)
	g.power = 5
	rest(&g)
	testing.expect_value(t, g.end, End.No_Power)
}
