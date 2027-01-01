#+build !js
package orienteering

import "core:log"
import "core:testing"

// A plain runner: straight for the marker from where it thinks it is, fast and then slow, looks about, and prays.
run :: proc(g: ^Game, fast: int) -> bool {
	miss := 0
	for _ in 0 ..< 400 {
		if g.over {return true}
		if !g.known {pray(g)}
		goal := -1
		near: f32 = 1e9
		for c, i in g.control[:g.control_n] {
			if c.listed && !c.got && (g.mode != .Course || i == g.next) && dist(c.at, g.mark) < near {goal, near = i, dist(c.at, g.mark)}
		}
		if goal < 0 {return true}
		if near < 30 || miss % 7 > 0 {
			miss += 1
			if miss > 20 {pray(g); miss = 0; continue}
			g.bearing, g.speed = (miss * 103) % 360, 1
			g.plan = f32(50 + miss * 6)
		} else {
			g.bearing, g.plan = measure(g, g.control[goal].at)
			g.speed = near > 220 ? fast : 1
			if near > 220 {g.plan -= 150}
		}
		set_off(g)
		for _ in 0 ..< 200 {
			e := stride(g)
			if e == .Control {miss = 0}
			if e == .Fix && miss > 0 {miss = 0}
			if e != .None && e != .Crossed {break}
			if e == .Crossed {set_off(g)}
		}
	}
	return g.over
}

@(test)
maps :: proc(t: ^testing.T) {
	g := new(Game)
	defer free(g)
	few, lines := 99, 0
	for n in 1 ..= 120 {
		for m in Mode {
			start(g, m, n, 1)
			testing.expect_value(t, g.listed, m == .Course ? LENGTH : m == .Score ? 10 : 1)
			testing.expect(t, g.par > 60 && g.par < 5000)
			testing.expect(t, inside(g.at))
			few = min(few, g.spot_n)
			for c in g.control[:g.control_n] {testing.expect(t, ground_at(g, c.at) != .Pond && inside(c.at, 80))}
		}
		lines += g.line_n
	}
	log.info("fewest spots", few, "lines a map", f32(lines) / 120)
	h := new(Game)
	defer free(h)
	start(g, .Course, 7, 1); start(h, .Course, 7, 99)
	testing.expect(t, g.control == h.control && g.par == h.par) // the same number is the same map
}

@(test)
runs :: proc(t: ^testing.T) {
	g := new(Game)
	defer free(g)
	for m in Mode {
		for fast in 1 ..= 5 {
			done, prayers, got, beat := 0, 0, 0, 0
			ratio, tired: f32
			for n in 1 ..= 60 {
				start(g, m, n, u64(n * 77 + fast))
				done += int(run(g, fast))
				prayers += g.prayers
				got += g.score
				ratio += g.time / g.par
				beat += int(g.time < g.par)
				tired += g.tired
			}
			log.info(m, "speed", fast, "done", done, "prayers", f32(prayers) / 60, "time/par", ratio / 60, "beat par", beat, "points", got / 60, "tired", tired / 60)
			testing.expect(t, done >= 58)
		}
	}
}

@(test)
starts_at_the_triangle :: proc(t: ^testing.T) {
	g := new(Game)
	defer free(g)
	for n in 1 ..= 40 {
		for m in ([2]Mode{.Course, .Score}) {
			start(g, m, n, 1)
			testing.expect(t, g.at == g.start && g.mark == g.at)
			for c in g.control[:g.listed] {testing.expect(t, dist(c.at, g.start) > 70)}
		}
	}
}
