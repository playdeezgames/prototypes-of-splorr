#+build !js
package moonlanding

import "core:log"
import "core:math"
import "core:testing"

// A careful pilot: over the spot first, then down.
fly_moon :: proc(g: ^Game) {
	dx := g.spot.x - g.p.x
	high := abs(dx) > max(f32(g.size) / 2 - 5, 2) || abs(g.v.x) > 0.8
	want := high ? clamp(dx * 0.08, -7, 7) : clamp(dx * 0.08, -0.4, 0.4)
	th := 1
	if high {
		if g.v.y > clamp((26 - g.p.y) * 0.1, -2, 2) {th = 7 if g.v.y > 1.5 else 4}
	} else {
		slow := clamp(height(g) * 0.09, 0.45, 5)
		if g.v.y > slow {th = 6} else if g.v.y > slow - 0.15 {th = 3}
	}
	set_thrust(g, th)
	e := want - g.v.x
	g.side = abs(e) < 0.12 ? 0 : e > 0 ? 1 : -1
}

@(test)
every_moon_can_be_landed_on :: proc(t: ^testing.T) {
	for size in SIZES {
		won, sum := 0, 0
		ends: [End]int
		time: f32
		for i in 0 ..< 300 {
			g: Game
			start_moon(&g, size, u64(i + 1) * 7919)
			for g.end == .None && g.t < 200 {
				fly_moon(&g)
				step(&g, 1.0 / 30)
			}
			ends[g.end] += 1
			if g.end == .Landed {won += 1; sum += score(&g); time += g.t}
		}
		log.infof("spot %d: %d of 300 down, rating %d, %f seconds, %v", size, won, sum / max(won, 1), time / f32(max(won, 1)), ends)
		testing.expect(t, won > 290)
	}
}

@(test)
moons_are_sound :: proc(t: ^testing.T) {
	g: Game
	for i in 0 ..< 500 {
		start_moon(&g, SIZES[i % 5], u64(i + 1) * 31)
		for y in g.ground {testing.expect(t, y >= 50 && y <= 159)}
		testing.expect(t, g.spot.x > 25 && g.spot.x < 255)
	}
	// three holds it up
	v := g.v.y
	set_thrust(&g, 3)
	step(&g, 0.1)
	testing.expect(t, abs(g.v.y - v) < 0.001)
	// and falling is a crash
	set_thrust(&g, 1)
	for g.end == .None {step(&g, 0.1)}
	testing.expect(t, g.end == .Missed || g.end == .Fast)
	testing.expect_value(t, score(&g), 0)
}

// As fast as it dares: at each moment the most speed that can still be lost before the mark.
fly_port :: proc(g: ^Game) {
	k: f32 = g.near ? 1 : 0.5
	mark := V{58.5, 31.5}
	if !g.near {
		off := abs(g.p.x - 73.8)
		mark = {73.8, g.p.x < 56 ? 5 : off > 2.4 ? 15 : 26}
	}
	push: V
	for i in 0 ..< 2 {
		gap := mark[i] - g.p[i]
		want := math.sqrt(2 * abs(gap) / k * 0.75) * (gap < 0 ? -1 : 1)
		if i == 1 && mark.y > 25 {want += g.near ? 2 : 2}
		e := want - g.v[i]
		push[i] = abs(e) < 0.15 ? 0 : e > 0 ? 1 : -1
	}
	if !g.near && g.p.x < 50 && g.p.y > 6 && g.v.x > 5 {push.x = -1} // over the first peak
	g.side, g.lift = push.x, push.y
}

@(test)
every_rank_can_reach_the_bay :: proc(t: ^testing.T) {
	for rank in 1 ..= 6 {
		g: Game
		start_port(&g, rank)
		seen := false
		for g.end == .None {
			fly_port(&g)
			step(&g, 1.0 / 30)
			if g.near {seen = true}
		}
		log.infof("rank %d: %v, near %v, air %f, at %v speed %v, %d points", rank, g.end, seen, g.air, g.p, g.v, score(&g))
		testing.expect_value(t, g.end, End.Landed)
	}
}

@(test)
the_air_runs_out_and_mountains_are_hard :: proc(t: ^testing.T) {
	g: Game
	start_port(&g, 1)
	for g.end == .None {step(&g, 0.1)}
	testing.expect_value(t, g.end, End.Missed)
	start_port(&g, 1)
	g.v = 0
	for g.end == .None {step(&g, 0.1)}
	testing.expect_value(t, g.end, End.No_Air)
}
