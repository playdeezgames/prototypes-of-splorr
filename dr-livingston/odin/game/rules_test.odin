#+build !js
package dr_livingston

import "core:fmt"
import "core:strings"
import "core:testing"

run :: proc(g: ^Game, orders: string) {
	rest := orders
	for o in strings.split_iterator(&rest, "|") {order(g, o)}
}

// Walks there by the shortest way, trying again where a trail is missing.
walk :: proc(g: ^Game, to: Place) -> bool {
	names := [Dir]string{.North = "N", .East = "E", .South = "S", .West = "W", .Up = "U", .Down = "D"}
	for _ in 0 ..< 200 {
		if g.at == to {return true}
		if g.end != .Going {return false}
		far: [Place]int
		for &f in far {f = 999}
		far[to] = 0
		for _ in Place {
			for p in Place {
				for d in Dir {
					q := SPOTS[p].dirs[d]
					if q == .Nowhere || shut(g, p, q) {continue}
					far[p] = min(far[p], far[q] + (d in SPOTS[p].maybe ? 3 : 1))
				}
			}
		}
		best, way := 999, Dir.North
		for d in Dir {
			q := SPOTS[g.at].dirs[d]
			if q == .Nowhere || shut(g, g.at, q) {continue}
			if c := far[q] + (d in SPOTS[g.at].maybe ? 2 : 0); c < best {best, way = c, d}
		}
		if best >= 900 {return false}
		order(g, names[way])
	}
	return false
}

shut :: proc(g: ^Game, p, q: Place) -> bool {
	if p == .Sands && q == .Far_Sands || p == .Far_Sands && q == .Sands {return true}
	return g.kind[.Leopard] != .Gone && (p == .Cave && q == .Cliff_Foot || p == .Cliff_Foot && q == .Cave)
}

// Everything, in an order that a player who knows the dream might choose.
everything :: proc(g: ^Game) -> string {
	run(g, "CLOSET|TAKE KNAPSACK|WEAR BOOTS|TAKE BOOK|BED|DRIFT|TAKE MOUSE")
	if !walk(g, .Cliff_Foot) {return "cliff"}
	run(g, "FREE MOUSE|U|TAKE DIAMOND|SWAMI|DROP KNAPSACK|DROP DIAMOND|SWAMI")
	if !walk(g, .Overgrown) {return "beans"}
	run(g, "TAKE BEANS")
	if !walk(g, .Village) {return "village"}
	run(g, "TRADE BEANS|TAKE RING")
	run(g, "S|TAKE NOTE|N")
	if !walk(g, .Sands) {return "sands"}
	run(g, "JUMP|JUMP|TAKE CANE")
	if g.place[.Doctor] == .Thicket {
		if !walk(g, .Thicket) {return "thicket"}
		run(g, "PRESUME")
	}
	if g.place[.Doctor] == .Marsh {
		if !walk(g, .Marsh) {return "marsh"}
		run(g, "PRESUME")
	}
	if !walk(g, .Behind_Hut) {return "nuts"}
	run(g, "TAKE GROUNDNUTS")
	if g.place[.Doctor] != .Pit || has(g, .Doctor) {
		// hands: ring, note, cane, doctor, nuts
		if !walk(g, .Post) {return "post"}
		run(g, "TRADE NUTS|TAKE CHAIN")
		if !walk(g, .Boat) {return "boat"}
		run(g, "DRIFT|DROP LIVINGSTON|DROP RING|DROP NOTE|DROP CHAIN|SWAMI")
	} else {
		if !walk(g, .Post) {return "post"}
		run(g, "TRADE NUTS|TAKE CHAIN")
		if !walk(g, .Corn_Field) {return "corn"}
		run(g, "TAKE CORN")
		if !walk(g, .Cave) {return "cave"}
		run(g, "SWAMI|DROP RING|DROP NOTE|DROP CHAIN|DROP CORN|SWAMI")
	}
	if g.kind[.Corn] == .Place && g.place[.Corn] != .Bedroom {
		if !walk(g, .Corn_Field) {return "corn"}
		run(g, "TAKE CORN")
	}
	if g.kind[.Doctor] == .Place && g.place[.Doctor] == .Pit {
		if !walk(g, .Pit) {return "pit"}
		run(g, "PRESUME")
	}
	if !walk(g, .Cavern) {return "cavern"}
	run(g, "TAKE DAGGER")
	if !walk(g, .Tree) {return "tree"}
	run(g, "CHARM VIPER|TAKE VIPER")
	if !walk(g, .Deep) {return "dog"}
	run(g, "FREE VIPER|TAKE SAPPHIRE")
	if has(g, .Doctor) {
		if !walk(g, .Boat) {return "boat 2"}
		run(g, "DRIFT|DROP LIVINGSTON")
	} else {
		if !walk(g, .Cave) {return "cave 2"}
		run(g, "SWAMI")
	}
	run(g, "DROP FLUTE|DROP DAGGER|DROP SAPPHIRE|DROP CORN")
	if !(g.kind[.Spear] == .Place) {return "no spear"}
	if g.place[.Spear] != .Bedroom {
		run(g, "SWAMI")
		if !walk(g, g.place[.Spear]) {return "spear"}
		run(g, "TAKE SPEAR")
		if !walk(g, .Cave) {return "cave 3"}
		run(g, "SWAMI|DROP SPEAR")
	}
	return ""
}

@(test)
the_whole_dream :: proc(t: ^testing.T) {
	won, least, most, sum, died := 0, 9999, 0, 0, 0
	for seed in 1 ..= 300 {
		g: Game
		defer destroy(&g)
		start(&g, u64(seed) * 7919)
		stuck := everything(&g)
		if g.end == .Dead {
			died += 1
			continue
		}
		testing.expectf(t, stuck == "" && g.end == .Home && score(&g) == ALL, "seed %d: %s at %v, %d points\n%s", seed, stuck, g.at, score(&g), strings.to_string(g.out))
		won += 1
		least, most, sum = min(least, g.turns), max(most, g.turns), sum + g.turns
		free_all(context.temp_allocator)
	}
	testing.expect(t, won > 270)
	fmt.println("home", won, "died", died, "turns", least, "to", most, "mean", sum / max(won, 1))
}

@(test)
points :: proc(t: ^testing.T) {
	n := 5 + 15 + 15 + 10 + 5 + 10 + 15
	for i in ITEMS {n += i.worth}
	testing.expect_value(t, n, ALL)
}

@(test)
the_bedroom :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	start(&g, 3)
	run(&g, "TAKE KNAPSACK|TAKE BOOTS")
	testing.expect(t, !g.booted && held(&g) == 0)
	run(&g, "TAKE BOOK|READ BOOK")
	testing.expect(t, !g.drift)
	run(&g, "BED|READ BOOK|DRIFT")
	testing.expect(t, g.drift && g.at == .Bedroom)
	run(&g, "OPEN CLOSET")
	testing.expect(t, !g.closet)
	run(&g, "UP|OPEN CLOSET|TAKE BOOTS|SWAMI")
	testing.expect(t, g.at == .Cave && g.booted && g.place[.Book] == .Bedroom && !has(&g, .Book))
	run(&g, "D")
	testing.expect(t, g.at == .Cave)
}

@(test)
tricks :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	start(&g, 5)
	g.booted = true
	g.kind[.Spear] = .Hands
	g.at = .Outskirts
	run(&g, "VILLAGE")
	testing.expect(t, g.at == .Outskirts)
	run(&g, "DROP SPEAR|VILLAGE")
	testing.expect(t, g.at == .Village)
	g.at = .Sands
	run(&g, "JUMP|LISTEN|JUMP")
	testing.expect(t, g.at == .Sands)
	run(&g, "JUMP")
	testing.expect(t, g.at == .Far_Sands)
	run(&g, "TAKE CANE")
	for _ in 0 ..< 16 {order(&g, "WAIT")}
	testing.expect(t, g.flute)
	g.at = .Tree
	run(&g, "TAKE VIPER")
	testing.expect(t, !has(&g, .Viper))
	run(&g, "PLAY FLUTE|TAKE SNAKE")
	testing.expect(t, has(&g, .Viper))
	// the doctor will not go by magic, but will by boat
	g.kind[.Doctor], g.place[.Doctor] = .Place, .Cave
	g.at = .Cave
	run(&g, "TAKE LIVINGSTON")
	testing.expect(t, !has(&g, .Doctor) && g.asked)
	run(&g, "I PRESUME")
	testing.expect(t, has(&g, .Doctor))
	run(&g, "SWAMI")
	testing.expect(t, g.at == .Bedroom && !has(&g, .Doctor) && g.place[.Doctor] == .Cave)
	run(&g, "SWAMI|TAKE LIVINGSTON")
	g.at = .Boat
	run(&g, "DRIFT|DROP LIVINGSTON")
	testing.expect(t, g.at == .Bedroom && g.place[.Doctor] == .Bedroom)
}

@(test)
patience_ends :: proc(t: ^testing.T) {
	g, h: Game
	defer destroy(&g)
	defer destroy(&h)
	start(&g, 11)
	g.booted = true
	g.at = .Tree
	for i in 1 ..= 8 {
		testing.expect(t, g.end == .Going)
		order(&g, "WAIT")
		_ = i
	}
	testing.expect(t, g.end == .Dead)
	// a game is its seed and its orders
	replay(&g, 77, "CLOSET|TAKE BOOTS|TAKE BOOK|BED|DRIFT|E|S|E|N|N|S|S")
	replay(&h, 77, "CLOSET|TAKE BOOTS|TAKE BOOK|BED|DRIFT|E|S|E|N|N|S|S")
	testing.expect(t, g.at == h.at && g.rng == h.rng && g.turns == 12)
}
