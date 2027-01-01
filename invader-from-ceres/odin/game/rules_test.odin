#+build !js
package invader_from_ceres

import "core:log"
import "core:testing"

// A player with slow hands: dodges what comes near, goes after the lowest flier, else under the ranks.
@(test)
waves :: proc(t: ^testing.T) {
	for level in 0 ..< 3 {
		for quick in ([2]bool{false, true}) {
			wave, score, back, long := 0, 0, 0, f32(0)
			for s in 1 ..= 60 {
				g: Game
				start(&g, level, u64(s * 7919))
				move: f32
				think: f32
				for g.t < 900 && !g.over {
					think -= 1.0 / 60
					if think <= 0 {
						think = quick ? 0.08 : 0.28
						goal, low := f32(W / 2), f32(0)
						for f in g.flier {if f.on && f.at.y > low && f.at.y < FLOOR - 40 {low = f.at.y; goal = f.at.x + f.drift * (FLOOR - f.at.y) / 620}}
						if low == 0 {pick: for r := ROWS - 1; r >= 0; r -= 1 {for c in 0 ..< COLS {if g.alive[r][c] {goal = place(&g, r, c).x; break pick}}}}
						move = clamp((goal - g.x) / 14, -1, 1)
						for b in g.spit {if b.on && b.at.y > 270 && abs(b.at.x + b.v.x * 0.3 - g.x) < 22 {move = b.at.x > g.x ? -1 : 1}}
						for f in g.flier {if f.on && f.at.y > FLOOR - 70 && abs(f.at.x - g.x) < 34 {move = f.at.x > g.x ? -1 : 1}}
					}
					e := step(&g, move, true, 1.0 / 60)
					back += int(.Back in e)
				}
				wave += g.wave; score += g.score; long += g.t
				testing.expect(t, g.x >= 16 && g.x <= W - 16)
			}
			log.info("level", level, quick ? "quick" : "slow", "wave", f32(wave) / 60, "score", score / 60, "seconds", long / 60, "got past", f32(back) / 60)
			testing.expect(t, quick || long / 60 < 600)
		}
	}
}

@(test)
reinforcements :: proc(t: ^testing.T) {
	g: Game
	start(&g, 0, 5)
	g.alive = {}
	g.alive[0][0] = true
	g.x = W - 16
	g.flier[0] = {on = true, row = 1, col = 1, at = {60, FLOOR + 19}, t = 1}
	g.rest = 99
	e := step(&g, 0, false, 1.0 / 30)
	testing.expect(t, .Back in e && count(&g) == 3) // the one in place, the flier and one more
	testing.expect_value(t, worth(&g, 0, true), 20 * worth(&g, 1, false))
}
