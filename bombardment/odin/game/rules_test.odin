#+build !js
package bombardment

import "core:log"
import "core:testing"

// Three gunners: one aims ahead well, one roughly, and one never fires.
@(test)
gunners :: proc(t: ^testing.T) {
	for off in ([4]f32{6, 18, 32, 1000}) {
		rounds, score, used, most := 0, 0, 0, 0
		long: f32
		for s in 1 ..= 100 {
			g: Game
			start(&g, u64(s * 6571))
			rest: f32
			for g.phase != .Over && g.round < 60 {
				rest -= 1.0 / 60
				if rest <= 0 && g.phase == .Fight && off < 100 {
					rest = 0.35
					best: ^Missile
					for &m in g.missile {
						if !m.on || m.due > 0 || m.at.y > 350 {continue}
						p := m.at + m.v * 0.75
						aimed := false
						for b in g.blast {if b.on {d := b.at - p; if d.x * d.x + d.y * d.y < 900 {aimed = true}}}
						if !aimed && (best == nil || m.at.y < best.at.y) {best = &m}
					}
					if best != nil {
						used += int(.Fired in fire(&g, best.at + best.v * 0.75 + {(roll(&g) - 0.5) * 2 * off, (roll(&g) - 0.5) * 2 * off}))
					}
				}
				step(&g, 1.0 / 60)
			}
			rounds += g.round; score += g.score; long += g.t; most = max(most, g.round)
		}
		log.info("off by", off, "rounds", f32(rounds) / 100, "most", most, "score", score / 100, "seconds", long / 100, "shots a round", f32(used) / f32(rounds))
		if off > 100 {testing.expect(t, rounds < 1000)}
	}
}

@(test)
sums :: proc(t: ^testing.T) {
	g: Game
	start(&g, 3)
	g.missile = {}
	g.missile[0] = {on = true, at = {TARGET[SHIP], DECK + 4.1}, v = {0, -30}}
	e := step(&g, 0.1)
	testing.expect(t, .Ship_Hit in e && g.shots == 0 && .Round_Over in e)
	testing.expect_value(t, g.score, 400)
	testing.expect_value(t, value(&g), 1)
}
