#+build !js
package divide_and_conquer

import "core:log"
import "core:testing"

// Goes under whatever is overdue, else what is nearest, and gets out of the way of what comes up.
@(test)
waves :: proc(t: ^testing.T) {
	for level in 0 ..< 3 {
		for quick in ([2]bool{false, true}) {
			for hand in ([2]f32{0.3, 0.1}) {
				wave, score, won, landed, long := 0, 0, 0, 0, f32(0)
				N := 20
				for s in 1 ..= N {
					g: Game
					start(&g, level, quick, u64(s * 7919))
					move, think: f32
					for g.t < 2400 && !g.over {
						think -= 1.0 / 60
						if think <= 0 {
							think = hand
							best, goal := f32(1e9), g.x
							for b in g.bunny {
								if !b.on || b.at.y < SHIP_Y + 30 || b.at.y > TOP + LOOP - 4 {continue}
								cost := abs(b.at.x - g.x) + b.at.y * 0.3 - f32(b.kind) * 70 - (b.kind <= g.stage ? 120 : 0)
								if cost < best {best = cost; goal = b.goal}
							}
							// stand where nothing comes up within the next second and a half
							clear :: proc(g: ^Game, x: f32) -> f32 {
								bad := f32(0)
								for b in g.bunny {
									if b.on && b.at.y > SHIP_Y - R[b.kind] - 8 && b.at.y < SHIP_Y + R[b.kind] + speed(g) * 1.5 && abs(b.at.x - x) < R[b.kind] + 14 {bad += 1}
								}
								return bad
							}
							spot := goal
							worst := f32(1e9)
							for i in 0 ..= 40 {
								x := 14 + f32(i) * (W - 28) / 40
								cost := clear(&g, x) * 2000 + abs(x - goal) + abs(x - g.x) * 0.3
								if cost < worst {worst = cost; spot = x}
							}
							move = clamp((spot - g.x) / 20, -1, 1)
						}
						e := step(&g, move, true, 1.0 / 60)
						if .Landed in e {landed += g.landed}
						testing.expect(t, count(&g) <= 128)
					}
					wave += g.wave; score += g.score; long += g.t; won += int(g.won)
				}
				log.info("level", level, quick ? "quick" : "single", "hand", hand, "wave", f32(wave) / f32(N), "score", score / N, "won", won, "of", N, "landed", f32(landed) / f32(N), "seconds", long / f32(N))
			}
		}
	}
}

@(test)
dividing :: proc(t: ^testing.T) {
	g: Game
	start(&g, 0, true, 3)
	hits := 0
	for count(&g) > 0 {
		for &b in g.bunny {if b.on {split(&g, &b); hits += 1; testing.expect(t, b.goal >= 0 && b.goal <= W); break}}
	}
	testing.expect_value(t, hits, 4 * 15)
	testing.expect_value(t, g.score, 4 * (10 + 2 * 25 + 4 * 50 + 8 * 100))
	// what is late lands
	start(&g, 0, true, 3)
	g.score = 5000
	g.passes = deadline(&g)
	e := step(&g, 0, false, 1.0 / 60)
	testing.expect(t, .Landed in e && g.landed == 4 && g.score == 1000)
}
