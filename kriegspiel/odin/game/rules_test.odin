#+build !js
package kriegspiel

import "core:log"
import "core:testing"
import "core:time"

check :: proc(t: ^testing.T, g: ^Game) {
	for w, c in g.who {if w >= 0 {testing.expect(t, g.p[w].at == c && is_hex(c % W, c / W) && g.hill[c] == 0)}}
	n := 0
	for p in g.p {n += p.at >= 0 ? 1 : 0}
	for w in g.who {n -= w >= 0 ? 1 : 0}
	testing.expect(t, n == 0)
}

@(test)
maps :: proc(t: ^testing.T) {
	a, b: Game
	hexes := 0
	for c in 0 ..< CELLS {hexes += is_hex(c % W, c / W) ? 1 : 0}
	testing.expect(t, hexes == 120)
	for n in 0 ..< 200 {
		setup(&a, n, n % 26, n % 2 == 1, 1)
		setup(&b, n, n % 26, n % 2 == 1, 2)
		check(t, &a)
		testing.expect(t, a.hill == b.hill && a.river == b.river)
		hills := 0
		for h in a.hill {hills += h > 0 ? 1 : 0}
		testing.expect(t, hills == n % 26)
		for c in 0 ..< CELLS {
			for d in 0 ..< 6 {if crosses(&a, c, d) {testing.expect(t, crosses(&a, next(c, d), (d + 3) % 6))}}
		}
	}
	for c in 0 ..< CELLS {
		if !is_hex(c % W, c / W) {continue}
		for d in 0 ..< 6 {if n := next(c, d); n >= 0 {testing.expect(t, distance(c, n) == 1 && next(n, (d + 3) % 6) == c)}}
	}
}

empty :: proc(g: ^Game) {
	setup(g, 0, 0, false, 1)
	for i in 0 ..< 2 * SIDE {if i % SIDE != 0 {lose(g, i)}}
	g.won = -1
	begin_turn(g)
	g.turn = 0
}

put :: proc(g: ^Game, i, x, y: int) {
	g.p[i].at = cell(x, y)
	g.who[cell(x, y)] = i8(i)
}

@(test)
marching :: proc(t: ^testing.T) {
	g: Game
	empty(&g)
	put(&g, 2, 7, 6) // a tank
	put(&g, 8, 1, 0) // infantry
	put(&g, 1, 7, 10) // the engineer
	r := reach(&g, 2)
	for c in 0 ..< CELLS {
		if is_hex(c % W, c / W) && c != g.p[2].at && g.who[c] < 0 {testing.expect(t, (r.left[c] >= 0) == (distance(c, g.p[2].at) <= 5))}
	}
	// a river costs two, mountains stop all but the engineer, and an enemy stops everybody
	g.river[cell(7, 6)] |= 1
	g.river[cell(8, 5)] |= 1 << 3
	testing.expect(t, reach(&g, 2).left[cell(8, 5)] == 3)
	g.hill[cell(7, 8)] = 2
	testing.expect(t, reach(&g, 2).left[cell(7, 8)] == -1 && reach(&g, 1).left[cell(7, 8)] == 0)
	move(&g, 1, cell(7, 8))
	testing.expect(t, g.hill[cell(7, 8)] == 1 && g.p[1].at == cell(7, 10))
	move(&g, 1, cell(7, 8))
	testing.expect(t, g.hill[cell(7, 8)] == 0 && g.p[1].at == cell(7, 8))
	put(&g, SIDE + 8, 4, 5)
	testing.expect(t, reach(&g, 2).left[cell(5, 6)] == 0)
	move(&g, 2, cell(5, 6))
	testing.expect(t, g.p[2].must && g.p[2].target == SIDE + 8)
	// into the capital
	put(&g, 3, 11, 12)
	c := g.p[SIDE].at
	testing.expect(t, reach(&g, 3).left[c] == 0)
	move(&g, 3, c)
	testing.expect(t, g.won == 0 && g.taken)
}

@(test)
odds :: proc(t: ^testing.T) {
	g: Game
	empty(&g)
	put(&g, 2, 5, 6) // tank
	put(&g, SIDE + 8, 6, 7) // infantry
	g.p[2].target = SIDE + 8
	f := fight_with(&g, SIDE + 8)
	testing.expect(t, f.attack == 3 && f.defense == 1 && ODDS[f.column] == "3-1")
	put(&g, SIDE + 2, 6, 5) // a tank beside it lends its weight
	f = fight_with(&g, SIDE + 8)
	testing.expect(t, f.defense == 3 && ODDS[f.column] == "1-1")
	put(&g, 8, 6, 3)
	g.p[8].target = SIDE + 2 // unless it is attacked itself
	f = fight_with(&g, SIDE + 8)
	testing.expect(t, f.defense == 1)
	f = fight_with(&g, SIDE + 2)
	testing.expect(t, f.attack == 1 && f.defense == 2 && ODDS[f.column] == "1-2")
	g.river[cell(5, 6)] = 0x3f
	f = fight_with(&g, SIDE + 8)
	testing.expect(t, f.river && f.defense == 2)
	for c in 0 ..= 12 {
		n := chances(c)
		testing.expect(t, n[0] + n[1] + n[2] + n[3] + n[4] == 6)
	}
}

battle :: proc(t: ^testing.T, a, b: Level, n: int, slow: ^time.Duration) -> (won, turns: int) {
	g: Game
	setup(&g, n, n * 7 % 26, n % 3 != 0, u64(n + 1) * 31)
	begin_turn(&g)
	for g.won < 0 && g.round < 200 {
		level := g.turn == 0 ? a : b
		begun := time.now()
		for {
			i, to, ok := advise(&g, level)
			if !ok {break}
			move(&g, i, to)
			if g.won >= 0 {break}
		}
		slow^ = max(slow^, time.since(begun))
		if g.won >= 0 {break}
		join_in(&g, level)
		for {
			foe := next_fight(&g)
			if foe < 0 {break}
			r := resolve(&g, foe)
			testing.expect(t, r.fight.n > 0)
		}
		check(t, &g)
		end_turn(&g)
	}
	return g.won, g.round
}

@(test)
generals :: proc(t: ^testing.T) {
	slow: time.Duration
	N :: 30
	pairs := [?][2]Level{{.Captain, .Cadet}, {.General, .Cadet}, {.General, .Captain}, {.General, .General}}
	for p in pairs {
		w := [3]int{}
		sum := 0
		for n in 0 ..< N {
			// each takes both corners
			swap := n % 2 == 1
			won, turns := battle(t, swap ? p[1] : p[0], swap ? p[0] : p[1], n, &slow)
			w[won < 0 ? 2 : (won == 1) != swap ? 1 : 0] += 1
			sum += turns
		}
		log.infof("%v beat %v %d, lost %d, no end %d; %d turns on average", p[0], p[1], w[0], w[1], w[2], sum / N)
	}
	log.infof("slowest turn %v", slow)
}
