#+build !js
package dominoes

import "core:log"
import "core:testing"

bones :: proc(g: ^Game) -> int {return g.count[0] + g.count[1] + g.left + g.length[0] + g.length[1] + int(g.set)}

match :: proc(t: ^testing.T, kind: Kind, a, b: Level, seed: u64) -> (g: Game, ok: bool) {
	start(&g, kind, seed)
	for turns := 0; g.won < 0; turns += 1 {
		if !testing.expect(t, turns < 20000) {return g, false}
		if !testing.expect_value(t, bones(&g), 28) {return g, false}
		if g.over {deal(&g); continue}
		if can_play(&g, g.turn) {
			testing.expect(t, !can_draw(&g) && !can_pass(&g))
			i, e := think(&g, g.turn == 0 ? a : b)
			if !testing.expect(t, play(&g, i, e)) {return g, false}
			for side in 0 ..< 2 {
				last := g.first[side]
				for o in g.chain[side][:g.length[side]] {testing.expect_value(t, o[0], last); last = o[1]}
				testing.expect_value(t, g.ends[side], last)
			}
		} else if can_draw(&g) {draw(&g)} else {testing.expect(t, pass(&g))}
	}
	return g, true
}

@(test)
levels :: proc(t: ^testing.T) {
	for kind in Kind {
		for p in ([3][2]Level{{.Kirsch, .Beginner}, {.Old_Hand, .Beginner}, {.Old_Hand, .Kirsch}}) {
			won: [2]int
			hands := 0
			for s in 1 ..= 1000 {
				g, ok := match(t, kind, p[0], p[1], u64(s * 7919))
				if !ok {return}
				won[g.won] += 1
				hands += g.hands
				if kind != .Block {testing.expect(t, g.kind != .Draw || g.left >= FROZEN)}
			}
			testing.expect(t, won[0] > won[1])
			log.info(kind, p[0], "against", p[1], "won", won, "hands a match", f32(hands) / 1000)
		}
	}
}

@(test)
scoring :: proc(t: ^testing.T) {
	// Bergen: 2-2 set, 2-5 on the right, then 5-2: both ends twos, and one of them the double
	g := Game{kind = .Bergen, won = -1, rng = 1, left = 10}
	g.hand[0][0], g.hand[0][1], g.hand[0][2] = {2, 2}, {2, 5}, {1, 1}
	g.hand[1][0], g.hand[1][1] = {4, 5}, {3, 3}
	g.count = {3, 2}
	play(&g, 0, 0)
	g.turn = 0
	play(&g, 0, 1)
	testing.expect_value(t, g.ends, [2]int{2, 5})
	testing.expect_value(t, g.heads, 0)
	g.turn = 0
	g.hand[0][0] = {5, 2}
	play(&g, 0, 1)
	testing.expect_value(t, g.heads, 3)
	testing.expect_value(t, g.score[0], 4) // and one for going out
	// Block: nobody can go; the lower hand scores the difference
	b := Game{kind = .Block, won = -1, set = true, ends = {0, 0}}
	b.hand[0][0], b.hand[1][0] = {1, 2}, {6, 5}
	b.count = {1, 1}
	testing.expect(t, pass(&b) && pass(&b))
	testing.expect(t, b.over && b.blocked)
	testing.expect_value(t, b.score, [2]int{8, 0})
}

// Random play, all three games: no bone may lie on another or off the felt (44 to 296).
@(test)
table :: proc(t: ^testing.T) {
	most, low, high := 0, 1000, 0
	for s in 1 ..= 6000 {
		g: Game
		start(&g, Kind(s % 3), u64(s * 104729))
		side := s / 3 % 3 // a third of them favor one end, for the longest arms
		for !g.over {
			if can_play(&g, g.turn) {
				i, e := think(&g, .Beginner)
				if side < 2 && fits(&g, g.hand[g.turn][i], side) {e = side}
				play(&g, i, e)
			} else if can_draw(&g) {draw(&g)} else {pass(&g)}
		}
		laid: [28]Laid
		n := layout(&g, &laid)
		testing.expect_value(t, n, g.length[0] + g.length[1] + 1)
		most = max(most, n)
		for a, i in laid[:n] {
			aw, ah := a.lying ? 2 * Q : Q, a.lying ? Q : 2 * Q
			low, high = min(low, a.y), max(high, a.y + ah)
			if !testing.expect(t, a.x >= 0 && a.x + aw <= WIDE && a.y >= 44 && a.y + ah <= 296) {return}
			for b in laid[:i] {
				bw, bh := b.lying ? 2 * Q : Q, b.lying ? Q : 2 * Q
				if !testing.expect(t, a.x >= b.x + bw || b.x >= a.x + aw || a.y >= b.y + bh || b.y >= a.y + ah) {return}
			}
		}
	}
	log.info("longest chain", most, "from", low, "to", high)
}
