#+build !js
package game

import "core:fmt"
import "core:testing"

@(test)
every_exit_leads_somewhere :: proc(t: ^testing.T) {
	for r in 2 ..= ROOMS {
		testing.expect(t, len(WORDS[r].name) > 0 && len(WORDS[r].name) <= 18 && len(WORDS[r].text) > 0)
		if M[r][0] == -2 {continue}
		for dir in Dir {
			c := M[r][int(dir)] % 100
			testing.expectf(t, c >= 1 && c <= ROOMS, "room %d %v", r, dir)
		}
	}
}

@(test)
a_dead_end_lets_you_back :: proc(t: ^testing.T) {
	g: Game
	start(&g, .First, 1)
	g.room = 3
	move(&g, .Up)
	testing.expect_value(t, g.room, DEAD_END)
	s := move(&g, .Up) // blocked: told so, and still there
	testing.expect(t, s.n == 1 && s.seen[0] == 2)
	testing.expect_value(t, g.room, DEAD_END)
	move(&g, .Down)
	testing.expect_value(t, g.room, 3)
}

// The straight way in: gates, portal, gap, tunnel, mud, pit, bones, shaft, fourth level, ledge, records.
@(test)
in_ten_moves :: proc(t: ^testing.T) {
	g: Game
	start(&g, .First, 1)
	s: Step
	for dir in ([10]Dir{.Forward, .Left, .Forward, .Forward, .Down, .Left, .Forward, .Right, .Up, .Right}) {s = move(&g, dir)}
	testing.expect_value(t, g.room, NEAR_RECORDS)
	testing.expect(t, s.found)
	take(&g, true)
	testing.expect(t, holding(&g))
}

// Every room a move could end in, by trying it many times over.
Reach :: [ROOMS + 1][Dir]bit_set[0 ..= ROOMS]

reach :: proc(like: ^Game) -> (r: Reach) {
	for room in 2 ..= ROOMS {
		if M[room][0] == -2 {continue}
		for dir in Dir {
			for k in 0 ..< 60 {
				g := like^
				g.rng = u64(k * 7919 + 13)
				for _ in 0 ..< 5 {next(&g)}
				g.room = room
				g.won = false
				move(&g, dir)
				r[room][dir] += {g.room}
			}
		}
	}
	return
}

// The move that could be the first of the fewest to the goal.
choose :: proc(r: ^Reach, room, goal: int) -> (best: Dir, ok: bool) {
	far :: 999
	dist: [ROOMS + 1]int
	for &v in dist {v = far}
	dist[goal] = 0
	for _ in 0 ..< ROOMS {
		for a in 2 ..= ROOMS {
			for dir in Dir {for b in r[a][dir] {if b != DEAD_END && b != a {dist[a] = min(dist[a], dist[b] + 1)}}}
		}
	}
	low := far
	for dir in Dir {for b in r[room][dir] {if b != DEAD_END && b != room && dist[b] < low {low = dist[b]; best = dir; ok = true}}}
	return
}

@(test)
both_descents_can_be_won :: proc(t: ^testing.T) {
	for descent in Descent {
		// what can be reached: empty-handed, with it in hand, and with it after the ambush
		maps: [3]Reach
		for i in 0 ..< 3 {
			like: Game
			start(&like, descent, 1)
			if i > 0 {like.contract = 0}
			like.alerted = i == 2
			maps[i] = reach(&like)
		}
		total, most, ambushes := 0, 0, 0
		N :: 200
		for seed in 1 ..= N {
			g: Game
			start(&g, descent, u64(seed) * 6700417)
			for g.moves < 2000 && !g.won {
				dir := Dir(int(max(Dir)) - int(g.came)) // out of a dead end
				if g.room != DEAD_END {
					ok: bool
					dir, ok = choose(&maps[!holding(&g) ? 0 : g.alerted ? 2 : 1], g.room, holding(&g) ? GATES : g.contract)
					testing.expectf(t, ok, "%v: stuck in room %d", descent, g.room)
					if !ok {return}
				}
				s := move(&g, dir)
				if s.ambush {ambushes += 1}
				if s.found {take(&g, true)}
			}
			testing.expect(t, g.won)
			total += g.moves
			most = max(most, g.moves)
		}
		fmt.printfln("%v: out in %.1f moves on average knowing the way, %d at most; ambushed %d of %d", descent, f32(total) / N, most, ambushes, N)
	}
}
