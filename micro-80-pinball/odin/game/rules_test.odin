#+build !js
package micro_80_pinball

import "core:fmt"
import "core:math/linalg"
import "core:testing"

// A player: flips when the ball comes down onto a flipper, `late` seconds off at worst.
play :: proc(g: ^Game, late: f32, longest: f32) -> (time: f32, ok: bool) {
	up: [2]f32
	pullt := f32(0)
	for g.end == .Going && time < longest {
		if g.waiting {
			pull(g, true)
			pullt += 1.0 / 60
			if pullt > 0.3 + roll(g) * 0.9 {pull(g, false); pullt = 0}
		}
		for s in 0 ..< 2 {
			up[s] -= 1.0 / 60
			h := hinge(s)
			d := (g.p.x - h.x) * (s == 0 ? 1 : -1)
			if late < 9 && up[s] < -0.15 && d > 14 && d < flipper(g) + 4 && g.p.y > 396 + (roll(g) - 0.5) * late * 300 && g.p.y < 446 && g.v.y > -20 {up[s] = 0.18}
			flip(g, s, up[s] > 0)
		}
		step(g, 1.0 / 60)
		time += 1.0 / 60
		if !(g.p.x > LEFT - 1 && g.p.x < LANE + 1 && g.p.y > TOP - 1 && g.p.y < FLOOR + 30) || !(linalg.length(g.v) <= FASTEST * 2.5) {return time, false}
	}
	return time, true
}

@(test)
classic :: proc(t: ^testing.T) {table_test(t, .Classic)}
@(test)
random_targets :: proc(t: ^testing.T) {table_test(t, .Random)}
@(test)
wipeout_rows :: proc(t: ^testing.T) {table_test(t, .Wipeout)}
@(test)
on_safari :: proc(t: ^testing.T) {table_test(t, .Safari)}

table_test :: proc(t: ^testing.T, table: Table) {
	N :: 12
	{
		for hard in ([2]bool{false, true}) {
			for late in ([3]f32{99, 0.12, 0.03}) {
				score, ended, wins, photos, rate: int
				time: f32
				low, high := max(int), 0
				for seed in 1 ..= N {
					g: Game
					start(&g, table, hard, u64(seed) * 7919)
					tt, ok := play(&g, late, 600)
					testing.expectf(t, ok, "%v %v seed %d: ball at %v going %v", table, hard, seed, g.p, g.v)
					time += tt
					score += g.score
					low, high = min(low, g.score), max(high, g.score)
					rate += rating(&g)
					photos += g.photos
					if g.end != .Going {ended += 1}
					wins += g.cleared
				}
				fmt.printfln("%v %s late %.2f: %.0f s, score %d (%d to %d), ended %d of %d, walls %d, photos %.1f, rating %.1f", table, hard ? "hard" : "easy", late, time / N, score / N, low, high, ended, N, wins, f32(photos) / N, f32(rate) / N)
				testing.expect(t, ended >= N - 2) // a very good player can go on past the end of this test
			}
		}
	}
}

@(test)
plunger :: proc(t: ^testing.T) {
	// even the weakest pull gets the ball into play, on every table
	for table in Table {
		for hard in ([2]bool{false, true}) {
			for hold in ([3]int{1, 30, 90}) {
				g: Game
				start(&g, table, hard, 5)
				pull(&g, true)
				for _ in 0 ..< hold {step(&g, 1.0 / 60)}
				pull(&g, false)
				for i := 0; i < 240 && g.in_lane; i += 1 {step(&g, 1.0 / 60)}
				testing.expectf(t, !g.in_lane && g.ball == 1, "%v %v %d", table, hard, hold)
			}
		}
	}
}

@(test)
flipper_throws :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Classic, false, 5)
	clear(&g.bumps)
	g.waiting, g.in_lane = false, false
	g.p = {hinge(0).x + 38, 428}
	for _ in 0 ..< 20 {step(&g, 1.0 / 60); if g.p.y > 428 {break}}
	flip(&g, 0, true)
	best := g.p.y
	for _ in 0 ..< 90 {step(&g, 1.0 / 60); best = min(best, g.p.y)}
	testing.expectf(t, best < 150, "only up to %v", best)
}

@(test)
wearing_away :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Wipeout, false, 5)
	g.bricks = false
	g.bricks[2] = {0 = true, 1 = true, 2 = true, 3 ..= 11 = false}
	g.waiting, g.in_lane = false, false
	lo, hi := brick_at(&g, 2, 1)
	g.p, g.v = {(lo.x + hi.x) / 2, hi.y + 12}, {0, -300}
	for _ in 0 ..< 10 {step(&g, 1.0 / 60)}
	testing.expect(t, g.cleared == 1 && g.end == .Going && g.score == 150 + 1000 && g.bricks[3][11])
}
