#+build !js
package volcano

import "core:testing"

@(test)
story :: proc(t: ^testing.T) {
	WIDE :: 62
	g: Game
	start(&g)
	ways := [8]int{5, 2, 4, 4, 3, 3, 4, 2} // lines 660, 740, 810, 895, 955, 1015, 1070, 1120
	for s, i in SCENES {
		testing.expect(t, s.n == ways[i] && len(s.choices) == s.n)
		for l in s.text {testing.expectf(t, len(l) <= WIDE, "%s", l)}
		for c in s.choices[:s.n] {
			testing.expect(t, c.label != "" && len(c.label) <= 30)
			for l in c.reply {testing.expectf(t, len(l) <= WIDE, "%s", l)}
		}
		for k in 0 ..< s.n {
			if k == s.right {continue}
			testing.expect(t, choose(&g, k) && g.phase == .Wrong && !go_on(&g) && back(&g))
		}
		testing.expect(t, !choose(&g, s.n) && choose(&g, s.right) && !back(&g) && go_on(&g))
	}
	for f in FACTS {for l in f {testing.expectf(t, len(l) <= WIDE, "%s", l)}}
	testing.expect_value(t, g.phase, Phase.Saved)
	testing.expect_value(t, g.wrong, 27 - 8)
}
