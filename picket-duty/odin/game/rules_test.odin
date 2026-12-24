#+build !js
package picket_duty

import "core:fmt"
import "core:testing"

Captain :: enum {
	Any_Order, // whatever is allowed
	Torpedoes, // fires them as soon as they reach
	Beams_Close, // closes in and burns
	Careful, // as Beams_Close, minding screens, power and damage
	Thinker, // tries every order out in its head a few times first
}

choose :: proc(g: ^Game, how: Captain) -> (o: Order, n: int, sys: System) {
	switch how {
	case .Thinker:
		best := -1
		for k in Order {
			if !can(g, k) {continue}
			s := System.Forward
			if k == .Repair {for x in System {if !g.you.ok[x] {s = x; break}}}
			sum := 0
			for i in 0 ..< 24 {
				h := g^
				h.rng = g.rng * 31 + u64(i) * 977 + 1
				give(&h, k, 1000, s)
				for _ in 0 ..< 400 {
					if h.state == .Won || h.state == .Lost {break}
					if h.state == .Yours {
						a, b, c := choose(&h, .Careful)
						give(&h, a, b, c)
					} else if h.state == .Theirs {answer(&h)} else {carry_on(&h)}
				}
				sum += h.points + (h.state == .Won ? 3000 : 0)
			}
			if sum > best {best, o, n, sys = sum, k, 1000, s}
		}
		return
	case .Any_Order:
		for {
			o = Order(rnd(g, 9) - 1)
			if can(g, o) {break}
		}
		n = 500
	case .Torpedoes:
		o = can(g, .Torpedo) ? .Torpedo : can(g, .Forward) ? .Forward : can(g, .Close) ? .Close : can(g, .Rear) ? .Rear : can(g, .Repair) ? .Repair : .Reactor
	case .Beams_Close, .Careful:
		if how == .Careful {
			if g.screens < 1500 && g.you.power > 1500 {return .Screens, 1000, .Forward}
			if g.range > 10 && g.screens > 2500 && g.you.power < 9000 {return .Reactor, 0, .Forward}
			for s in ([3]System{.Forward, .Thrusters, .Torpedo}) {if s != .Torpedo && !g.you.ok[s] && g.you.power > 1500 {if can(g, .Repair) {return .Repair, 0, s}}}
			if g.range >= 5 && g.range < 7 && can(g, .Torpedo) {return .Torpedo, 0, .Forward}
		}
		o = g.range > 1.5 && can(g, .Close) ? .Close : can(g, .Forward) ? .Forward : can(g, .Rear) ? .Rear : can(g, .Close) ? .Close : can(g, .Torpedo) ? .Torpedo : can(g, .Repair) ? .Repair : .Reactor
	}
	if o == .Repair {
		for s in System {if !g.you.ok[s] {sys = s; break}}
		if g.you.ok[sys] {o = .Stand_By}
	}
	return
}

watch :: proc(t: ^testing.T, st: Station, how: Captain, seed: u64) -> (g: Game, turns: int) {
	start(&g, st, seed)
	for turns < 2000 {
		switch g.state {
		case .Yours:
			o, n, sys := choose(&g, how)
			testing.expect(t, give(&g, o, n, sys), "an order that was allowed is refused")
			turns += 1
		case .Theirs:
			answer(&g)
		case .Between:
			carry_on(&g)
		case .Won, .Lost:
			return
		}
		testing.expect(t, g.you.lies >= 0 && g.you.lies <= 180 && g.it.lies >= 0 && g.it.lies <= 180)
		testing.expect(t, g.range > 0 && g.screens <= MAX_SCREENS && g.you.power >= 0)
	}
	testing.expect(t, false, "it never ends")
	return
}

@(test)
how_watches_go :: proc(t: ^testing.T) {
	for st in Station {
		win: [Captain]int
		for how in Captain {
			w, tn, sk, pt := 0, 0, 0, 0
			runs := how == .Thinker ? 100 : 1000
			for s in 0 ..< runs {
				g, k := watch(t, st, how, u64(s) * 7919 + 5)
				if g.state == .Won {w += 1}
				tn += k
				sk += g.sunk
				pt += g.points
			}
			win[how] = w * 1000 / runs
			fmt.printfln("%v %v: wins %d%%, %.1f raiders, %.1f orders, %d points", st, how, w * 100 / runs, f64(sk) / f64(runs), f64(tn) / f64(runs), pt / runs)
		}
		testing.expect(t, win[.Careful] > win[.Beams_Close] && win[.Careful] > win[.Torpedoes])
		testing.expect(t, st == .Quiet || win[.Any_Order] < 350, "no thought needed")
		testing.expect(t, win[.Thinker] > 400 && win[.Thinker] > win[.Careful])
	}
}

@(test)
weapons :: proc(t: ^testing.T) {
	testing.expect_value(t, beam(700, 1), 700)
	testing.expect_value(t, beam(700, 7), 100)
	testing.expect_value(t, beam(700, 0.5), 1050)
	testing.expect_value(t, bolt(1000, 6), 1000)
	testing.expect_value(t, bolt(1000, 8), 500)
	g: Game
	start(&g, .Quiet, 1)
	g.you.lies, g.range = 91, 2
	testing.expect(t, !can(&g, .Forward) && !can(&g, .Torpedo) && can(&g, .Rear))
	g.you.lies = 90
	testing.expect(t, can(&g, .Forward) && can(&g, .Torpedo) && !can(&g, .Rear))
	p, e := g.you.power, g.it.power
	testing.expect(t, give(&g, .Forward))
	testing.expect_value(t, g.you.power, p - 700)
	testing.expect_value(t, g.it.power, e - 350)
	testing.expect(t, g.state == .Theirs && !give(&g, .Forward))
}

@(test)
screens_and_reactor :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Quiet, 2)
	p, s := g.you.power, g.screens
	testing.expect(t, give(&g, .Screens, 9000))
	testing.expect_value(t, g.screens, MAX_SCREENS)
	testing.expect_value(t, g.you.power, p - 10 - (MAX_SCREENS - s))
	g.state = .Yours
	testing.expect(t, !can(&g, .Screens))
	p = g.you.power
	gain := reactor_gives(&g)
	testing.expect(t, give(&g, .Reactor) && g.quarter && g.you.power == p + gain && gain > 1400)
	hurt_you(&g, 1251) // a quarter of five thousand, and one more
	testing.expect_value(t, g.state, State.Lost)
}

@(test)
repairs :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Quiet, 3)
	testing.expect(t, !can(&g, .Repair))
	g.you.ok[.Drive] = false
	testing.expect(t, !give(&g, .Repair, 0, .Forward), "that one works")
	testing.expect(t, give(&g, .Repair, 0, .Drive) && g.you.ok[.Drive])
}
