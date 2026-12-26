#+build !js
package speedello

import "core:log"
import "core:testing"
import "core:time"

// The count of positions after each number of moves is known for this game.
@(test)
known_counts :: proc(t: ^testing.T) {
	walk :: proc(me, you: u64, depth: int, passed: bool) -> int {
		if depth == 0 {return 1}
		m := moves(me, you)
		if m == 0 {
			if passed {return 1}
			return walk(you, me, depth - 1, true)
		}
		n := 0
		for sq in 0 ..< 64 {
			b := u64(1) << uint(sq)
			if m & b == 0 {continue}
			f := flips(me, you, b)
			n += walk(you &~ f, me | f | b, depth - 1, false)
		}
		return n
	}
	g: Game
	start(&g, 1, 1)
	for want, d in ([9]int{1, 4, 12, 56, 244, 1396, 8200, 55092, 390216}) {
		n := walk(g.side[1], g.side[0], d, false)
		testing.expectf(t, n == want, "%d moves: %d, not %d", d, n, want)
	}
}

@(test)
one_move :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, 0)
	testing.expect(t, count(moves(g.side[0], g.side[1])) == 4)
	_, ok := play(&g, 0)
	testing.expect(t, !ok && g.turn == 0)
	f, ok2 := play(&g, 3 * 8 + 5)
	testing.expect(t, ok2 && count(f) == 1 && g.turn == 1 && count(g.side[0]) == 4 && count(g.side[1]) == 1)
	testing.expect(t, value(0) == 9 && value(63) == 9 && value(9) == 1 && value(58) == 8 && value(32) == 6)
	for c in ([4]int{0, 7, 56, 63}) {testing.expect(t, CORNERS & (u64(1) << uint(c)) != 0)}
	testing.expect(t, count(BESIDE) == 12 && BESIDE & CORNERS == 0)
}

@(test)
levels :: proc(t: ^testing.T) {
	slow: time.Duration
	match :: proc(t: ^testing.T, a, b: Level, n: int, slow: ^time.Duration) -> int {
		won, drawn := 0, 0
		for i in 0 ..< n {
			g: Game
			start(&g, u64(i + 1), i % 2)
			// two moves by chance, so that no two games are alike
			for _ in 0 ..< 2 {
				m := moves(g.side[g.turn], g.side[1 - g.turn])
				for {
					sq := rnd(&g, 64)
					if m & (u64(1) << uint(sq)) != 0 {
						play(&g, sq)
						break
					}
				}
			}
			for k := 0; !g.over; k += 1 {
				testing.expect(t, k < 64)
				t0 := time.tick_now()
				sq := best_move(&g, g.turn == 0 ? a : b)
				slow^ = max(slow^, time.tick_since(t0))
				_, ok := play(&g, sq)
				testing.expect(t, ok)
				testing.expect(t, g.side[0] & g.side[1] == 0)
			}
			d := count(g.side[0]) - count(g.side[1])
			won += d > 0 ? 1 : 0
			drawn += d == 0 ? 1 : 0
		}
		log.infof("%v beat %v %d times, drew %d, of %d", a, b, won, drawn, n)
		return won
	}
	testing.expect(t, match(t, .Sharp, .Listing, 60, &slow) > 42)
	testing.expect(t, match(t, .Master, .Sharp, 40, &slow) > 26)
	testing.expect(t, match(t, .Master, .Listing, 40, &slow) > 32)
	log.infof("slowest move %v", slow)
}
