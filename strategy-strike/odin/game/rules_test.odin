#+build !js
package strike

import "core:log"
import "core:testing"

count :: proc(g: ^Game) -> (n: [2][Kind]int) {
	for p in g.at {if p.kind != .None {n[p.side][p.kind] += 1}}
	return
}

@(test)
fights :: proc(t: ^testing.T) {
	testing.expect_value(t, outcome(.Spy, .Marshal), 1)
	testing.expect_value(t, outcome(.Marshal, .Spy), 1)
	testing.expect_value(t, outcome(.Spy, .General), -1)
	testing.expect_value(t, outcome(.Miner, .Bomb), 1)
	testing.expect_value(t, outcome(.Marshal, .Bomb), -1)
	testing.expect_value(t, outcome(.Scout, .Flag), 1)
	testing.expect_value(t, outcome(.Major, .Major), 0)
	testing.expect_value(t, outcome(.Captain, .Sergeant), 1)
	army := ARMY
	for s in 1 ..= 200 {
		g: Game
		start(&g, u64(s * 104729))
		n := count(&g)
		testing.expect(t, n[0] == army && n[1] == army)
		testing.expect(t, !stuck(&g, 0) && !stuck(&g, 1))
		for c in 40 ..< 60 {testing.expect(t, g.at[c].kind == .None)}
		testing.expect(t, !swap(&g, 0, 99) && swap(&g, 60, 99))
	}
}

match :: proc(t: ^testing.T, a, b: Level, games: int) {
	won: [3]int
	turns, longest: int
	army := ARMY
	why: [Why]int
	for s in 0 ..< games {
		g: Game
		start(&g, u64(s * 7919 + 3))
		g.turn = s % 2
		for !g.over {
			from, to := think(&g, g.turn == 0 ? a : b)
			if !testing.expect(t, move(&g, from, to)) {return}
		}
		n := count(&g)
		for side in 0 ..< 2 {for k in Kind {testing.expect(t, n[side][k] + g.lost[side][k] == army[k])}}
		won[g.winner + 1] += 1
		why[g.why] += 1
		turns += g.turns
		longest = max(longest, g.turns)
	}
	log.info(a, "against", b, ": won", won[1], "lost", won[2], "drawn", won[0], "turns", turns / games, "longest", longest, why)
}

@(test)
levels :: proc(t: ^testing.T) {
	match(t, .Captain, .Private, 60)
	match(t, .Marshal, .Captain, 60)
	match(t, .Marshal, .Private, 60)
	match(t, .Marshal, .Marshal, 40)
	match(t, .Private, .Private, 40)
}
