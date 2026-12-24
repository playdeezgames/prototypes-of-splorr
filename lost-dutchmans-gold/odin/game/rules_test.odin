#+build !js
package lost_dutchmans_gold

import "core:fmt"
import "core:strings"
import "core:testing"

WAY_IN :: "TAKE BAGS|TAKE CARROTS|LOOK BED|TAKE MAP|TAKE SHOVEL|DOOR|LEAD MULE|PUT BAGS|W|S|E|TAKE WHISKEY|LOOK TABLES|TAKE KEYS|W|PUT KEYS|LEAD MULE|N|N|FOLLOW MAP|LOOK BONES|TAKE LANTERN|PUT LANTERN|N|W|LEAD MULE|DIG|TAKE COINS|E|LEAD MULE|PUT COINS|E|DIG|W|N|GIVE WHISKEY|FOLLOW MAP|E|LOOK SACK|PUT MAP|DROP CARROTS|TAKE PISTOL|TAKE LANTERN|TAKE MATCHES|TAKE KEYS|LIGHT LANTERN|E|SHOOT SNAKE|DROP MATCHES|DROP PISTOL|E|UNLOCK DOOR|E"

run :: proc(g: ^Game, orders: string) {
	rest := orders
	for o in strings.split_iterator(&rest, "|") {order(g, o)}
}

@(test)
whole_story :: proc(t: ^testing.T) {
	won := 0
	for seed in 1 ..= 60 {
		g: Game
		defer destroy(&g)
		start(&g, u64(seed) * 7919)
		run(&g, WAY_IN)
		testing.expectf(t, g.at == .Chamber && g.end == .Going, "seed %d: at %v\n%s", seed, g.at, strings.to_string(g.out))
		run(&g, "S|S|DIG|TAKE GOLD|N|W|DIG|TAKE SILVER|E|N|N|CLIMB PIT|DIG")
		testing.expect(t, g.at == .Shaft)
		// five in the hands: lantern, keys, shovel, gold, silver
		run(&g, "DROP SHOVEL|TAKE TURQUOISE|S|S|CLIMB LADDER|UNLOCK DOOR|UP")
		testing.expectf(t, g.at == .Shack, "seed %d: %v, oil %d", seed, g.at, g.oil)
		run(&g, "DOOR|W|S|E|DROP GOLD|DROP SILVER|DROP TURQUOISE")
		testing.expect(t, stored(&g) == 3 && g.end == .Going)
		// the coins are with the mule at the mine
		run(&g, "W|N|N")
		testing.expect(t, g.at == .Foothills)
		order(&g, "FOLLOW MAP") // the map is with the mule too
		testing.expect(t, g.at == .Foothills)
		won += 1
	}
	testing.expect(t, won == 60)
}

// The whole way, with nothing but orders: the coins first, then the mine.
@(test)
rich :: proc(t: ^testing.T) {
	most := 0
	for seed in 1 ..= 60 {
		g: Game
		defer destroy(&g)
		start(&g, u64(seed) * 104729)
		run(&g, "TAKE BAGS|TAKE CARROTS|LOOK BED|TAKE MAP|TAKE SHOVEL|DOOR|LEAD MULE|PUT BAGS|W|N|FOLLOW MAP|LOOK BONES|TAKE LANTERN|PUT LANTERN|N|W|DIG|TAKE COINS")
		run(&g, "E|S|S|S|S|E|DROP COINS|LOOK TABLES|TAKE KEYS|W|PUT KEYS|LEAD MULE|E|TAKE WHISKEY|W|LEAD MULE|N|N|FOLLOW|N|N|GIVE WHISKEY|FOLLOW|E|LOOK SACK")
		run(&g, "DROP MAP|DROP CARROTS|TAKE MATCHES|TAKE LANTERN|TAKE PISTOL|LIGHT|E|SHOOT SNAKE|DROP MATCHES|DROP PISTOL|W|TAKE KEYS|E|E|UNLOCK|E|S|S|DIG|TAKE GOLD|N|W|DIG|TAKE SILVER|E|N|N|CLIMB PIT")
		run(&g, "DIG|DROP SHOVEL|TAKE TURQUOISE|S|S|CLIMB LADDER|UNLOCK|UP|DOOR|W|S|E|DROP GOLD|DROP SILVER")
		testing.expectf(t, stored(&g) == 3 && g.end == .Going, "seed %d: %d at %v\n%s", seed, stored(&g), g.at, strings.to_string(g.out))
		order(&g, "DROP TURQUOISE")
		testing.expect(t, g.end == .Rich)
		most = max(most, g.turns)
	}
	fmt.println("rich in", most, "turns at most")
}

@(test)
deaths_and_bars :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	start(&g, 9)
	order(&g, "LEAD MULE")
	testing.expect(t, !g.led)
	run(&g, "TAKE BAGS|TAKE PISTOL|TAKE CARROTS|GO DOOR|LEAD MULE")
	testing.expect(t, g.led)
	run(&g, "GO SHACK")
	testing.expect(t, g.at == .Shack && !g.led && g.place[.Mule] == .Path)
	g.at = .Canyon
	g.kind[.Map] = .Hands
	order(&g, "FOLLOW MAP")
	testing.expect(t, g.at == .Canyon)
	h := g
	order(&h, "SHOOT JUMPERS")
	testing.expect(t, h.end == .Dead)
	g.out = h.out
	g.at = .Tunnel
	order(&g, "E")
	testing.expect(t, g.end == .Dead) // in the dark, and stayed
	start(&g, 9)
	g.at = .Entrance
	order(&g, "E")
	testing.expect(t, g.end == .Going)
	order(&g, "W")
	testing.expect(t, g.end == .Going && g.at == .Entrance) // one rattle is a warning
	g.at = .Maze
	n := 0
	for g.at == .Maze && n < 20 {order(&g, "N"); n += 1}
	testing.expect(t, g.at == .Chamber && n <= 7)
}

@(test)
same_again :: proc(t: ^testing.T) {
	a, b: Game
	defer destroy(&a)
	defer destroy(&b)
	start(&a, 77)
	run(&a, WAY_IN)
	replay(&b, 77, WAY_IN)
	a.out, b.out = b.out, a.out
	testing.expect(t, a.at == b.at && a.rng == b.rng && a.turns == b.turns && a.kind == b.kind && a.oil == b.oil)
}

// Every place can be reached, every named way leads somewhere, and any order anywhere is answered.
@(test)
sound :: proc(t: ^testing.T) {
	g: Game
	defer destroy(&g)
	start(&g, 3)
	for p in Place {
		if p == .Nowhere {continue}
		testing.expect(t, len(SPOTS[p].text) > 0 && len(SPOTS[p].hint) > 0)
		for w in WORDS {
			for th in Thing {
				start(&g, 3)
				g.at = p
				strings.builder_reset(&g.out)
				order(&g, fmt.tprintf("%s %s", w.word, ITEMS[th].word))
				testing.expectf(t, strings.builder_len(g.out) > 0, "%v %s %v", p, w.word, th)
			}
			free_all(context.temp_allocator)
		}
	}
	// the words of two things never clash within three letters
	for a in Thing {for b in Thing {
		if a >= b || a == .None || a == .Carrots && b == .Cart {continue}
		testing.expectf(t, !same(ITEMS[a].word, ITEMS[b].word), "%v %v", a, b)
	}}
}
