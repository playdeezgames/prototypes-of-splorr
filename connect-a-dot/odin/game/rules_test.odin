#+build !js
package connect_a_dot

import "core:log"
import "core:testing"
import "core:time"

@(test)
board :: proc(t: ^testing.T) {
	testing.expect(t, total(9) == 1313) // the listing's own count, line 2255
	testing.expect(t, worth(0, 5) == 1 && worth(8, 8) == 64)
	g: Game
	start(&g, 4, 1, 0)
	for l in ([3]Line{{1, 0}, {0, 1}, {1, 2}}) {_, ok := draw(&g, l); testing.expect(t, ok)}
	testing.expect(t, g.turn == 1 && sides(&g, 0, 0) == 3)
	_, again := draw(&g, {1, 0})
	_, dot := draw(&g, {2, 2})
	_, out := draw(&g, {9, 8})
	testing.expect(t, !again && !dot && !out && g.turn == 1)
	n, ok := draw(&g, {2, 1})
	testing.expect(t, ok && n == 1 && g.turn == 1 && g.score == {0, 1} && g.owner[0][0] == 2)
}

@(test)
one_line_two_boxes :: proc(t: ^testing.T) {
	g: Game
	start(&g, 4, 1, 0)
	for b in ([2][2]int{{2, 2}, {3, 2}}) {for l in around(b[0], b[1]) {if l != {6, 5} {g.drawn[l.y][l.x] = true}}}
	n, _ := draw(&g, {6, 5})
	testing.expect(t, n == 2 && g.score[0] == 4 + 6 && g.turn == 0 && g.left == 14)
}

// Two rows of three or more: the hard player leaves two boxes of the first to have all of the second.
@(test)
leaves_two :: proc(t: ^testing.T) {
	g: Game
	start(&g, 4, 1, 0)
	// four corridors, each a row of four; the first is opened at its left end
	for y := 0; y <= 8; y += 2 {for x := 1; x < 8; x += 2 {g.drawn[y][x] = true}}
	g.drawn[1][0] = true
	r: Rows
	find_rows(&g, &r)
	testing.expectf(t, r.n == 4, "%d rows", r.n)
	for _ in 0 ..< 2 {
		l := best_line(&g, .Hard)
		n, _ := draw(&g, l)
		testing.expect(t, n == 1)
	}
	l := best_line(&g, .Hard)
	testing.expectf(t, l == {8, 1}, "%v", l)
	testing.expect(t, best_line(&g, .Middling) == {6, 1})
}

@(test)
levels :: proc(t: ^testing.T) {
	slow: time.Duration
	match :: proc(t: ^testing.T, a, b: Level, n, size: int, slow: ^time.Duration) -> int {
		won := 0
		for i in 0 ..< n {
			g: Game
			start(&g, size, u64(i + 1), i % 2)
			for k := 0; g.left > 0; k += 1 {
				testing.expect(t, k < 180)
				t0 := time.tick_now()
				l := best_line(&g, g.turn == 0 ? a : b)
				slow^ = max(slow^, time.tick_since(t0))
				_, ok := draw(&g, l)
				testing.expect(t, ok)
				if !ok {return 0}
			}
			testing.expect(t, g.score[0] + g.score[1] == total(size))
			won += g.score[0] > g.score[1] ? 1 : 0
		}
		log.infof("%d boxes a side: %v beat %v %d of %d", size, a, b, won, n)
		return won
	}
	for s in SIZES {
		testing.expect(t, match(t, .Middling, .Easy, 40, s, &slow) >= 30)
		testing.expect(t, match(t, .Hard, .Middling, 40, s, &slow) >= 26)
	}
	log.infof("slowest move %v", slow)
}
