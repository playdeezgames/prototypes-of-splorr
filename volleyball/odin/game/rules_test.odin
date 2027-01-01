#+build !js
package volleyball

import "core:log"
import "core:testing"

@(test)
matches :: proc(t: ^testing.T) {
	for pair in ([?][2]int{{1, 1}, {2, 2}, {3, 3}, {1, 2}, {2, 3}, {1, 3}}) {
		wins: [2]int
		rallies, hits, ticks, longest := 0, 0, 0, 0
		how: [Event]int
		N := 60
		for s in 1 ..= N {
			g: Game
			start(&g, u64(s * 7919), pair, 15)
			for n := 0; g.phase != .Over; n += 1 {
				was := g.rally
				e := tick(&g, 0.15)
				ticks += 1
				for ev in e {how[ev] += 1}
				if .Point in e || .Side_Out in e {rallies += 1; hits += was; longest = max(longest, was)}
				for i in 0 ..< 4 {testing.expect(t, g.x[i] >= LOW[i] - 0.01 && g.x[i] <= HIGH[i] + 0.01)}
				testing.expect(t, g.phase != .Rally || g.by > -80 && g.by < 120 && g.bx > -40 && g.bx < 320)
				if n > 400000 {testing.expect(t, false, "never ends"); return}
			}
			wins[g.winner] += 1
			testing.expect(t, g.score[g.winner] >= 15 && g.score[g.winner] >= g.score[1 - g.winner] + 2)
		}
		log.info(pair, "wins", wins, "hits a rally", f32(hits) / f32(rallies), "longest", longest, "rallies a match", rallies / N, "minutes", f32(ticks) * 0.15 / RATE / 60 / f32(N), how)
	}
}

@(test)
rules :: proc(t: ^testing.T) {
	g: Game
	start(&g, 5, {0, 0}, 21)
	g.serving = 0
	ready(&g)
	g.x[3] = 275; g.x[2] = 145
	// nobody near: the serve lands, and the server scores
	serve(&g, 0.4)
	e: Events
	for g.phase == .Rally {e = tick(&g, 0.1)}
	testing.expect(t, .Point in e && g.score == {1, 0} && g.serving == 0)
	// the other side wins the rally: no point, but the serve
	for g.phase == .Dead {tick(&g, 0.1)}
	g.phase = .Rally; g.bx, g.by, g.vx, g.vy = 20, 60, 0, 0
	g.x[0] = 80
	for g.phase == .Rally {e = tick(&g, 0.1)}
	testing.expect(t, .Side_Out in e && g.score == {1, 0} && g.serving == 1)
	// hit out by the left past the right end: the left loses it
	ready(&g)
	g.serving = 1; g.phase = .Rally; g.last = 0; g.bx, g.by, g.vx, g.vy = 260, 60, 20, 0
	for g.phase == .Rally {e = tick(&g, 0.1)}
	testing.expect(t, .Out in e && g.score == {1, 1})
	// the fourth hit in a row is a fault
	ready(&g)
	g.phase = .Rally; g.last, g.hits = 0, 3
	g.x[0] = 50; g.bx, g.by, g.vx, g.vy = 50, 100, 0, 2
	for g.phase == .Rally && (.Clean not_in e) {e = tick(&g, 0.1)}
	testing.expect(t, .Four in e && g.phase == .Dead)
	// every serve strength clears the net and stays in
	for k in 0 ..= 10 {for side in 0 ..< 2 {
		g.serving = side; ready(&g); serve(&g, f32(k) / 10)
		x, _ := landing(&g)
		testing.expectf(t, (x > NET) == (side == 0) && x > 4 && x < 276, "serve %d lands at %f", k, x)
	}}
	// further ahead goes further
	testing.expect(t, swing(-7, 0.5) < swing(0, 0.5) && swing(0, 0.5) < swing(7, 0.5))
}
