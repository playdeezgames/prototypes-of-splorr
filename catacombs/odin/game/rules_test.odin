#+build !js
package catacombs

import "core:log"
import "core:testing"

// The next step of the shortest way to a room that will do.
way :: proc(g: ^Game, will: proc(g: ^Game, i: int) -> bool) -> int {
	from: [ROOMS]int
	for &f in from {f = -1}
	todo: [ROOMS]int
	todo[0], from[g.at] = g.at, g.at
	n := 1
	for i := 0; i < n; i += 1 {
		a := todo[i]
		if a != g.at && will(g, a) {
			for from[a] != g.at {a = from[a]}
			return a
		}
		for b in 0 ..< ROOMS {if from[b] < 0 && (g.tunnel[a][b] || g.stair[a][b]) {from[b] = a; todo[n] = b; n += 1}}
	}
	return -1
}

// Fights what it can beat, drinks when it knows of a fountain, and goes home rich or after the goddess when strong.
@(test)
delves :: proc(t: ^testing.T) {
	for nerve in 0 ..< 4 {
		end: [End]int
		gold, deep, slain, turns, strong := 0, 0, 0, 0, 0
		N := 500
		for s in 1 ..= N {
			g: Game
			start(&g, u64(s * 7919))
			top := 1
			peak := 100
			for g.end == .None && g.turns < 1500 {
				top = max(top, depth(g.at)); peak = max(peak, g.strength)
				r := here(&g)
				brave := g.strength * (4 + nerve) / 10
				if can_leave(&g) && g.hers {leave(&g); continue}
				if r.foe == .Giant && g.strength > 330 {fight(&g); continue}
				if r.foe != .None && r.foe != .Giant && r.hp < brave && r.ag <= g.agility + 8 {fight(&g); continue}
				if r.foe == .Gargoyle && g.vials > 0 {use_vial(&g); continue}
				if chest(&g) && g.strength > 25 {take(&g); continue}
				if fountain(&g) && g.exp > 5 && g.drinks > 0 {drink(&g); continue}
				if phantom(&g) && g.strength > 100 {talk(&g); continue}
				look_in_mirror(&g)
				to := -1
				if g.strength > 330 && g.shown {to = way(&g, proc(g: ^Game, i: int) -> bool {return i == g.goddess})}
				if to < 0 && g.exp > 40 {to = way(&g, proc(g: ^Game, i: int) -> bool {return g.room[i].seen && g.room[i].fountain})}
				if to < 0 && g.strength > 60 {to = way(&g, proc(g: ^Game, i: int) -> bool {return !g.room[i].seen})}
				if to < 0 {
					if can_leave(&g) {leave(&g); continue}
					to = way(&g, proc(g: ^Game, i: int) -> bool {return i == 0})
				}
				move(&g, to)
			}
			testing.expect(t, g.end != .None && reach(&g) == ROOMS)
			end[g.end] += 1
			gold += score(&g); deep += top; slain += g.slain; turns += g.turns; strong += peak
		}
		log.info("nerve", nerve, end, "score", gold / N, "deepest", f32(deep) / f32(N), "slain", f32(slain) / f32(N), "turns", turns / N, "peak strength", strong / N)
	}
}

@(test)
making_it :: proc(t: ^testing.T) {
	ways, steps, fountains, foes := 0, 0, 0, 0
	for s in 1 ..= 300 {
		g: Game
		start(&g, u64(s * 104729))
		testing.expect(t, reach(&g) == ROOMS && g.goddess >= 30 && g.room[START].foe == .None)
		for l in 0 ..< 4 {
			n := 0
			for i in l * LEVEL ..< (l + 1) * LEVEL {n += int(g.room[i].fountain)}
			testing.expect(t, n >= 1)
			fountains += n
		}
		for a in 0 ..< ROOMS {
			foes += int(g.room[a].foe != .None)
			for b in 0 ..< ROOMS {ways += int(g.tunnel[a][b]); steps += int(g.stair[a][b]); testing.expect(t, !g.tunnel[a][b] || depth(a) == depth(b))}
		}
	}
	log.info("tunnels a room", f32(ways) / 18000, "stairs", f32(steps) / 600, "fountains", f32(fountains) / 300, "foes", f32(foes) / 300)
}

@(test)
fountain_and_worm :: proc(t: ^testing.T) {
	g: Game
	start(&g, 9)
	here(&g).fountain, here(&g).ghost = true, .None
	g.exp, g.drinks = 105, 2
	drink(&g)
	testing.expect(t, g.agility == 17 && g.strength == 165 && g.exp == 50)
	drink(&g)
	testing.expect(t, g.agility == 17 && g.strength == 215 && g.exp == 0)
	g.exp = 1
	drink(&g)
	testing.expect(t, !fountain(&g))
	g.stair[START][START + LEVEL], g.stair[START + LEVEL][START] = false, false
	worm(&g)
	testing.expect(t, g.worms == 2 && open(&g, START + LEVEL) && !can_dig(&g))
	leave(&g)
	testing.expect(t, g.end == .None)
}
