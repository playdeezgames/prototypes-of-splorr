#+build !js
package sailplane_derby

import "core:log"
import "core:math"
import "core:math/linalg"
import "core:testing"

@(test)
glide_is_the_printed_one :: proc(t: ^testing.T) {
	best: f32 = 0
	at: f32 = 0
	for s: f32 = 40; s <= 120; s += 10 {
		r := s * 88 / sink(s)
		if r > best {best, at = r, s}
	}
	testing.expect_value(t, at, 50)
	testing.expect(t, abs(best - 35) < 0.1)
	testing.expect(t, sink(120) > sink(80) * 2)
}

@(test)
tasks_fit :: proc(t: ^testing.T) {
	for l in Length {for s in 1 ..= 200 {
		d := make_day(.Moderate, .Light, l, u64(s) * 104729)
		testing.expect(t, abs(d.task - ROUND[l]) <= ROUND[l] * 0.061)
		for p in d.turns {testing.expect(t, p.x >= 5 && p.x <= WORLD - 5 && p.y >= 5 && p.y <= WORLD - 5)}
	}}
}

@(test)
speed_and_height_trade :: proc(t: ^testing.T) {
	g: Game
	launch(&g, make_day(.Weak, .Light, .Short, 3), 0)
	for &c in g.clouds {c.life = 0.001; c.p = {-90, -90}}
	h := g.h
	faster(&g, 40)
	for _ in 0 ..< 20 {tick(&g, 1.0 / 3600)}
	testing.expect_value(t, g.speed, 100)
	testing.expect(t, h - g.h > 200, "a dive")
	h = g.h
	faster(&g, -50)
	for _ in 0 ..< 25 {tick(&g, 1.0 / 3600)}
	testing.expect(t, g.speed == 50 && g.h > h, "and a zoom")
}

@(test)
a_full_turn_is_two_minutes :: proc(t: ^testing.T) {
	g: Game
	launch(&g, make_day(.Weak, .Light, .Short, 3), 0)
	steer(&g, 300)
	testing.expect_value(t, g.turn, 90)
	h := g.head
	step(&g, 120.0 / 3600)
	testing.expect(t, abs(off(g.head - h)) < 1)
}

@(test)
starts_and_relaunches :: proc(t: ^testing.T) {
	g: Game
	launch(&g, make_day(.Moderate, .Light, .Middle, 5), 1)
	step(&g, 0.01)
	restart(&g)
	testing.expect(t, .Start in g.events && g.watch == 0)
	g.h = 4000
	g.events = {}
	restart(&g)
	testing.expect(t, .Not_Start in g.events)
	g.h = 1
	step(&g, 0.02)
	testing.expect_value(t, g.end, End.Landed)
	relaunch(&g)
	testing.expect(t, g.end == .Flying && g.h == LAUNCH && g.again)
	relaunch(&g)
	testing.expect(t, .Not_Relaunch in g.events)
}

@(test)
finish_must_be_low :: proc(t: ^testing.T) {
	g: Game
	launch(&g, make_day(.Moderate, .Light, .Short, 5), 1)
	g.p = g.day.turns[0]
	tick(&g, 0.0001)
	testing.expect_value(t, g.leg, 1)
	g.p = g.day.turns[1]
	tick(&g, 0.0001)
	testing.expect_value(t, g.leg, 2)
	g.p, g.h = HOME, 5000
	tick(&g, 0.0001)
	testing.expect(t, .High in g.events && g.end == .Flying)
	g.h = 1000
	tick(&g, 0.0001)
	testing.expect_value(t, g.end, End.Finished)
	testing.expect(t, average(&g) > 0 && made(&g) == g.day.task)
}

// A pilot who sees clouds, not what is under them; feels only the vario; and centers by the worst heading.
Bot :: struct {
	goal:   int, // the cloud, or -1
	tried:  [CLOUDS]f32, // not again before this time
	circle: bool,
	since:  f32,
	low:    f32,
	best:   f32,
	mean:   f32,
}

fly :: proc(g: ^Game, longest: f32) {
	b := Bot{goal = -1}
	head_for :: proc(g: ^Game, p: V) {
		// allow for the wind
		to := linalg.normalize0(p - g.p) * g.speed - V{wind(&g.day), 0}
		g.turn = clamp(off(bearing({}, to) - g.head) * 3, -60, 60)
	}
	dt: f32 = 2.0 / 3600
	for g.end == .Flying && g.flown < longest {
		step(g, dt)
		home := target(g)
		want := base(g) - 300
		if b.circle {
			g.want = 50
			b.since += dt
			// widen while the lift is better than the circle's average, tighten while it is worse
			b.best = max(b.best, g.vario)
			b.mean += (g.vario - b.mean) * 0.03
			g.turn = g.vario > b.mean + 0.3 ? 60 : 90
			if b.since > 0.034 {
				if b.low < 0 && b.best < 0.8 {b.circle = false; b.tried[max(b.goal, 0)] = g.clock + 1; b.goal = -1}
				b.since, b.low, b.best = 0, g.h, b.best * 0.7
			}
			b.low = min(b.low, g.vario)
			if g.h > want || g.leg == 2 && g.h > needed(g, home, 60) + 900 {b.circle = false; b.goal = -1}
			continue
		}
		if g.leg == 2 && g.h > needed(g, home, 60) + 500 {
			g.want = g.h > needed(g, home, 90) + 700 ? 90 : 60
			head_for(g, home)
			continue
		}
		if g.vario > 2.2 && g.h < want {
			b.circle, b.since, b.low, b.best = true, 0, 99, g.vario
			b.mean = g.vario
			g.turn = 90
			continue
		}
		if g.h > want * 0.65 {
			b.goal = -1
			g.want = g.air < -120 ? 80 : 65
			head_for(g, home)
			continue
		}
		if b.goal >= 0 {
			c := &g.clouds[b.goal]
			if linalg.distance(c.p, g.p) < 0.3 || grown(c, g.clock) < 0.3 {b.tried[b.goal] = g.clock + 1; b.goal = -1}
		}
		if b.goal < 0 {
			near: f32 = 1e9
			for &c, i in g.clouds {
				if grown(&c, g.clock) < 0.6 || b.tried[i] > g.clock {continue}
				d := linalg.distance(c.p, g.p)
				d += 0.6 * (linalg.distance(c.p, home) - linalg.distance(g.p, home))
				if d < near {near, b.goal = d, i}
			}
		}
		g.want = 55
		if b.goal >= 0 {head_for(g, g.clouds[b.goal].p)} else {head_for(g, home)}
	}
}

@(test)
days_can_be_flown :: proc(t: ^testing.T) {
	home := 0
	for sky in Sky {for l in Length {
		n, sum, best, went, fl: f32
		TRIES :: 30
		for s in 1 ..= TRIES {
			g: Game
			launch(&g, make_day(sky, .Fresh, l, u64(s) * 7919), 1)
			fly(&g, 9)
			testing.expect(t, g.end != .Flying && !math.is_nan(g.h) && g.h >= 0)
			went += made(&g) / g.day.task / 30
			fl += g.flown / 30
			if g.end == .Finished {n += 1; sum += average(&g); best = max(best, average(&g))}
		}
		home += int(n)
		log.infof("%v %v: %v of %v home, average %.0f mph, best %.0f; %.0f%% of the way, %.1f h aloft", sky, l, n, TRIES, sum / max(n, 1), best, went * 100, fl)
	}}
	testing.expect(t, home > 100)
}

@(test)
lift_is_there :: proc(t: ^testing.T) {
	// circling in the middle of the first thermal takes a glider to the cloud, and into it
	for sky in Sky {
		g: Game
		launch(&g, make_day(sky, .Light, .Short, 21), 2)
		c := g.clouds[0]
		g.p = c.p + {0.26, 0}
		g.head, g.speed, g.want, g.turn = 180, 50, 50, 90
		from := g.h
		for _ in 0 ..< 1500 {if !g.in_cloud {step(&g, 1.0 / 3600)}}
		log.infof("%v: %.0f to %.0f feet in %.0f minutes, base %.0f", sky, from, g.h, g.flown * 60, base(&g))
		testing.expect(t, g.in_cloud)
	}
}
