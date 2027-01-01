#+build !js
package spacelander

import "core:log"
import "core:testing"

// A careful pilot: across at height, then down over the middle of the pad.
fly :: proc(g: ^Game, want: int) {
	p := g.pads[want]
	mid := (p.a + p.b) / 2
	dx := mid - g.x
	if dx > WIDE / 2 {dx -= WIDE}
	if dx < -WIDE / 2 {dx += WIDE}
	v := down(g)
	over := abs(dx) < 1.2
	g.push = {}
	h := clamp(dx * 0.05, -0.8, 0.8)
	if g.h < h - 0.06 {g.push[2] = true} else if g.h > h + 0.06 {g.push[0] = true}
	top: f32 = over ? p.y : 24
	fall := clamp((top - g.y) * 0.04, -0.4, 1.4)
	if over {fall = max(fall, 0.45)}
	if v > fall {g.push[1] = true}
}

pilot :: proc(g: ^Game, want: int) -> Events {
	all: Events
	for _ in 0 ..< 200000 {
		if g.phase == .Fly {fly(g, want)} else {g.push = {}}
		e := tick(g, 0.25)
		all += e
		if .Landed in e || .Crashed in e || g.phase == .Over {return all}
	}
	return all
}

@(test)
pads :: proc(t: ^testing.T) {
	cost: [5]f32
	crashes := 0
	N := 120
	for s in 0 ..< N {
		for want in 0 ..< 5 {
			g: Game
			start(&g, u64(s * 7919 + 3), s == 0)
			for i in 1 ..< len(g.ground) {testing.expect(t, g.ground[i].x >= g.ground[i - 1].x)}
			for p in g.pads {testing.expect(t, p.b - p.a > 6.9 && p.y < 80 && p.y > 40)}
			e := pilot(&g, want)
			if .Landed in e {
				testing.expect(t, g.last == want && g.score == g.pads[want].pays)
				for c, k in PAYS {if c == g.pads[want].pays && c > 0 {cost[k] += FULL - g.fuel}}
			} else {crashes += 1}
		}
	}
	log.info("crashes", crashes, "of", N * 5, "fuel for 100, 300, 200, 900:", cost / f32(N))
	testing.expect(t, crashes == 0)
}

@(test)
games :: proc(t: ^testing.T) {
	// refuel when low, otherwise go for the 900: how long does a good game last?
	for sets in ([2]bool{false, true}) {
	most, sum, secs: f32 = 0, 0, 0
	N := 30
	for s in 0 ..< N {
		g: Game
		start(&g, u64(s * 104729 + 1), false)
		ticks := 0
		for g.phase != .Over {
			want := 0
			for p, i in g.pads {if p.pays == (g.fuel < 800 && tank(&g) > g.fuel ? 0 : 900) {want = i}}
			if sets && g.pads[want].pays > 0 {for p, i in g.pads {if p.pays > 0 && !g.lit[i] {want = i}}}
			if g.phase == .Fly {fly(&g, want)} else {g.push = {}}
			tick(&g, 0.25)
			ticks += 1
			if ticks > 2000000 {testing.expect(t, false, "never ends"); return}
		}
		most = max(most, f32(g.score)); sum += f32(g.score); secs += f32(ticks) / 4 / RATE
		testing.expect(t, g.fuel == 0)
	}
	log.info("for the sets", sets, "a careful pilot scores", sum / f32(N), "best", most, "in minutes", secs / f32(N) / 60)
	}
}

@(test)
rules :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, true)
	testing.expect(t, g.pads[0].pays == 0 && g.pads[4].pays == 900)
	// doing nothing falls and wrecks the ship
	e: Events
	for (.Crashed not_in e) {e = tick(&g, 0.25)}
	testing.expect(t, g.fuel == FULL - CRASH && g.phase == .Wreck)
	for g.phase == .Wreck {tick(&g, 0.25)}
	testing.expect(t, g.phase == .Ready && g.y == START_Y)
	// a hard landing on a pad is a crash, a soft one is not
	p := g.pads[1]
	put :: proc(g: ^Game, x, y, v: f32) {g.phase = .Fly; g.x, g.y, g.h, g.up, g.pull = x, y, 0, 0, v; g.push = {}}
	put(&g, (p.a + p.b) / 2, p.y - 0.1, 0.8)
	testing.expect(t, .Crashed in tick(&g, 0.25))
	put(&g, (p.a + p.b) / 2, p.y - 0.1, 0.6)
	testing.expect(t, .Landed in tick(&g, 0.25) && g.score == 100)
	// one leg off is a crash
	put(&g, p.a + 0.5, p.y - 0.1, 0.6)
	e = {}
	for e == {} {e = tick(&g, 0.25)}
	testing.expect(t, .Crashed in e)
	// the four pads together pay a bonus, once
	was := g.score
	for i in 2 ..< 5 {
		q := g.pads[i]
		put(&g, (q.a + q.b) / 2, q.y - 0.1, 0.5)
		e = tick(&g, 0.25)
		testing.expect(t, (.Set in e) == (i == 4))
	}
	testing.expect(t, g.score == was + 300 + 200 + 900 + SET && g.lit == {})
	// the fuel pad gives 150 less each time, and never takes fuel away
	g.fuel = 100
	f := g.pads[0]
	put(&g, (f.a + f.b) / 2, f.y - 0.1, 0.5)
	testing.expect(t, .Fuel in tick(&g, 0.25) && g.fuel == 1350)
	g.fuel = 1300
	put(&g, (f.a + f.b) / 2, f.y - 0.1, 0.5)
	tick(&g, 0.25)
	testing.expect(t, g.fuel == 1300 && g.refuels == 2)
}
