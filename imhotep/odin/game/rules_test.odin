#+build !js
package imhotep

import "core:log"
import "core:testing"

@(test)
orders_are_trimmed :: proc(t: ^testing.T) {
	g: Game
	start(&g, 12, 5)
	o := trim(&g, {workers = 400000, bread = 200, food = 200, tels = 9000})
	testing.expect_value(t, o, Orders{300000, 200, 130, 0})
	o = trim(&g, {workers = 200000, bread = 200, food = 100, tels = 9000})
	testing.expect_value(t, o, Orders{200000, 200, 100, 2500})
	testing.expect_value(t, used(o), 325)
}

@(test)
starving_the_people_ends_it :: proc(t: ^testing.T) {
	g: Game
	start(&g, 12, 5)
	rule(&g, {workers = 100000, bread = 100, food = 100})
	testing.expect_value(t, g.end, End.Starved)
	start(&g, 12, 5)
	rule(&g, {workers = 100000, bread = 100, food = 150})
	testing.expect_value(t, g.end, End.None)
	testing.expect_value(t, g.items[0], Item{.Starved, 50000})
}

@(test)
starved_workers_rebel_and_it_counts :: proc(t: ^testing.T) {
	g: Game
	start(&g, 12, 9)
	rule(&g, {workers = 200000, bread = 100, food = 100})
	testing.expect_value(t, g.errors, 2)
	testing.expect(t, g.items[0].kind == .Starved_Workers && g.items[1].kind == .Rebellion)
	for _ in 0 ..< 9 {
		if g.end != .None {break}
		g.grain = 1000
		rule(&g, {workers = 5000, bread = 2, food = needs(g.people)})
	}
	testing.expect_value(t, g.end, End.Exiled)
}

@(test)
nothing_goes_below_nothing :: proc(t: ^testing.T) {
	g: Game
	s: Game
	start(&s, 12, 77)
	for i in 0 ..< 3000 {
		start(&g, 12, u64(i + 1) * 7919)
		for g.end == .None {
			rule(&g, {die(&s, 400000), die(&s, 400), die(&s, 400), die(&s, 4000)})
			testing.expect(t, g.people > 0 && g.grain >= 0 && g.labor >= 0 && g.nitems < len(g.items))
		}
	}
}

// How often each way of ruling finishes the pyramid.
@(test)
a_steady_hand_can_do_it :: proc(t: ^testing.T) {
	won: [3]int
	how: [End]int
	N :: 4000
	years: int
	for i in 0 ..< N {
		for w in 0 ..< 3 {
			g: Game
			start(&g, w == 1 ? 15 : 12, u64(i + 1) * 104729)
			for g.end == .None {
				o := advise(&g)
				if w == 2 { // two thirds build, whatever the grain says
					o = {g.people * 2 / 3, needs(g.people * 2 / 3), needs(g.people / 3), 1500}
				}
				rule(&g, o)
			}
			if w == 0 {how[g.end] += 1}
			if g.end == .Built {won[w] += 1; if w == 0 {years += g.year}}
		}
	}
	log.infof("advice, 12 years %d%%, 15 years %d%%; two thirds %d%%; average year %d, %v", won[0] * 100 / N, won[1] * 100 / N, won[2] * 100 / N, years / max(won[0], 1), how)
	testing.expect(t, how[.Starved] < N / 50)
	testing.expect(t, won[0] > N / 5 && won[0] < N * 3 / 4)
	testing.expect(t, won[1] > won[0] && won[2] < won[0])
}
