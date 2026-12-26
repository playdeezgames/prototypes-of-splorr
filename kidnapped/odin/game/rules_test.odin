#+build !js
package kidnapped

import "core:log"
import "core:strings"
import "core:testing"

WAY_OUT := [?]string {
	"N|N|GET BROOM|S|GET CHAIR|S|S|GET KEY|N|E|S|OPEN CABINET|GET FLASHLIGHT|GET TAPE|LIGHT FLASHLIGHT|N|N|DROP CHAIR|WAIT|CLIMB DOOR|TAPE WIRES|DOWN|PUSH BUTTON",
	"S|GET PILL|N|W|DROP PILL|GET PIRANHA|W|GET ROPE|E|E|S|DROP PIRANHA|E|TIE ROPE|CLIMB ROPE",
	"W|GET GLUE|GET STEP|E|S|E|E|GET COPPER|W|W|N|N|MAKE KEY|S|E|OPEN DOOR|GO DOOR|GLUE STEP|CLIMB STAIRS",
	"S|GET GUN|N|N|N|GET TANK|S|S|E|GET BALLOON|INFLATE BALLOON|W|W|W|GO WINDOW|W|GO WINDOW|GET DOLLAR|W|E|GO WINDOW|E|N|PAY DOLLAR|TIE BALLOON|S|W|GO LEDGE|JUMP",
	"E|S|PUSH BUTTON|N|W|W|N|GET YARN|S|S|GET NEEDLES|KNIT SUIT|N|E|E|N|GET KEY|S|W|OPEN DOOR|GO DOOR|DOWN",
	"N|PUSH BUTTON|S|S|READ BOOK|N|E|SWIM|N|GET UMBRELLA|OPEN UMBRELLA|S|E|JUMP",
	"E|E|N|GET SOLUTION|GET FLUID|DRINK FLUID|S|OPEN DOOR|GO DOOR|DRINK SOLUTION|DOWN",
	"GET CUP|GET WATER|W|POUR WATER|CLIMB PLANT|E|GET FLUTE|PLAY FLUTE|CLIMB ROPE|DOWN",
	"GET KEY|GET ROPE|E|READ BOOK|TIE ROPE|THROW ROPE|E|OPEN DOOR|GO DOOR",
}

@(test)
walkthrough :: proc(t: ^testing.T) {
	g: Game
	defer strings.builder_destroy(&g.out)
	start(&g)
	for f, n in WAY_OUT {
		testing.expectf(t, floor_of(g.at) == 9 - n, "floor %d expected, at %d: %s", 9 - n, g.at, strings.to_string(g.out))
		s := f
		for o in strings.split_iterator(&s, "|") {
			strings.builder_reset(&g.out)
			was := g.moves
			order(&g, o)
			testing.expectf(t, g.end != .Dead && g.moves > was, "%s in %d: %s", o, g.at, strings.to_string(g.out))
			free_all(context.temp_allocator)
		}
	}
	testing.expect(t, g.end == .Free)
	log.infof("out in %d moves", g.moves)
	h: Game
	defer strings.builder_destroy(&h.out)
	for f in WAY_OUT {_ = f}
	replay(&h, strings.join(WAY_OUT[:], "|", context.temp_allocator))
	testing.expect(t, h.end == .Free && h.moves == g.moves)
	free_all(context.temp_allocator)
}

Key :: struct {
	at, time: int,
	is:       bit_set[Flag;u32],
	loc:      [Item]int,
}

// On every floor, whatever is done with whatever lies there, there is a way down as long as you live. Things are put
// down only where that matters: anywhere else they can be picked up again.
@(test)
never_stuck :: proc(t: ^testing.T) {
	VERBS := [?]string{"N", "E", "S", "W", "U", "D", "GO DOOR", "GO WINDOW", "GO ROPE", "GO PLANT", "GO STAIRS", "OPEN DOOR", "OPEN CABINET", "OPEN UMBRELLA", "READ BOOK", "WAIT", "PUSH BUTTON", "JUMP", "SWIM", "TIE ROPE", "TIE BALLOON", "TAPE WIRES", "LIGHT FLASHLIGHT", "MAKE KEY", "GLUE STEP", "INFLATE BALLOON", "SHOOT GUN", "KNIT SUIT", "DRINK SOLUTION", "DRINK FLUID", "DRINK WATER", "POUR WATER", "PLAY FLUTE", "THROW ROPE", "GET WATER", "GET KEY", "GET FLASHLIGHT", "GET TAPE", "GET PIRANHA", "GET DOLLAR"}
	g: Game
	defer strings.builder_destroy(&g.out)
	start(&g)
	rooms: [OUT + 1]bool
	total, deaths := 0, 0
	for floor := 9; floor > 0; floor -= 1 {
		states: [dynamic]Game
		seen: map[Key]int
		back: [dynamic][dynamic]int
		wins: [dynamic]int
		next: Game
		add :: proc(states: ^[dynamic]Game, seen: ^map[Key]int, back: ^[dynamic][dynamic]int, g: Game, from: int) {
			k := Key{g.at, min(g.time, MIDNIGHT), g.is, g.loc}
			i, ok := seen[k]
			if !ok {
				i = len(states)
				seen[k] = i
				append(states, g)
				append(back, [dynamic]int{})
			}
			if from >= 0 {append(&back[i], from)}
		}
		add(&states, &seen, &back, g, -1)
		dead := make(map[int]bool)
		for i := 0; i < len(states); i += 1 {
			s := states[i]
			rooms[s.at] = true
			if s.end == .Dead {
				dead[i] = true
				deaths += 1
				continue
			}
			if s.end == .Free || floor_of(s.at) != floor {
				append(&wins, i)
				next = s
				continue
			}
			try :: proc(states: ^[dynamic]Game, seen: ^map[Key]int, back: ^[dynamic][dynamic]int, s: Game, g: ^Game, o: string, i: int) {
				h := s
				h.out = g.out
				order(&h, o)
				g.out = h.out
				strings.builder_reset(&g.out)
				add(states, seen, back, h, i)
			}
			for v in VERBS {try(&states, &seen, &back, s, &g, v, i)}
			for l, it in s.loc {
				w := THINGS[it].word
				if l == s.at {try(&states, &seen, &back, s, &g, strings.concatenate({"GET ", w}, context.temp_allocator), i)}
				if l == HAND && (it == .Chair && s.at == 9 || it == .Pill && s.at == 14 || it == .Piranha && (s.at == 16 || s.at == 14) || it == .Dollar && s.at == 32 || it == .Flashlight && s.at == 9 || it == .Tank && s.at == 29) {
					try(&states, &seen, &back, s, &g, strings.concatenate({"DROP ", w}, context.temp_allocator), i)
				}
			}
			free_all(context.temp_allocator)
		}
		good := make([]bool, len(states))
		for w in wins {good[w] = true}
		for n := 0; n < len(wins); n += 1 {
			for b in back[wins[n]] {if !good[b] {good[b] = true; append(&wins, b)}}
		}
		bad, late := 0, 0
		for s, i in states {
			if good[i] || dead[i] {continue}
			// the ninth floor has a clock: with no light at hand by midnight it is lost, as listed (and undo is always there)
			if floor == 9 && (.Lit not_in s.is || s.loc[.Flashlight] != HAND && s.loc[.Flashlight] != s.at) {
				late += 1
				continue
			}
			bad += 1
			if bad < 4 {testing.expectf(t, false, "stuck on %d in %d at %d, %v", floor, s.at, s.time, s.is)}
		}
		log.infof("floor %d: %d states, %d stuck, %d too late for a light", floor, len(states), bad, late)
		total += len(states)
		testing.expect(t, bad == 0 && len(states) > 20)
		next.out = g.out
		g = next
		for b in back {delete(b)}
		delete(back)
		delete(states)
		delete(seen)
		delete(wins)
		delete(good)
		delete(dead)
	}
	n := 0
	for r in rooms {n += r ? 1 : 0}
	log.infof("%d states, %d places, %d deaths", total, n, deaths)
	testing.expect(t, n == 65) // all but the ledge that breaks, and the street
}

// Dangers and refusals.
@(test)
dangers :: proc(t: ^testing.T) {
	g: Game
	defer strings.builder_destroy(&g.out)
	try :: proc(t: ^testing.T, g: ^Game, orders: string, end: End, said: string) {
		start(g)
		s := orders
		for o in strings.split_iterator(&s, "|") {order(g, o)}
		out := strings.to_string(g.out)
		testing.expectf(t, g.end == end && strings.contains(out, said), "%s: %v, %s", orders, g.end, out)
		free_all(context.temp_allocator)
	}
	try(t, &g, "S|GET KEY", .Going, "TOO SHORT")
	try(t, &g, "S|GO WINDOW", .Dead, "LEDGE BREAKS")
	try(t, &g, "WAIT|WAIT|WAIT|WAIT|N", .Dead, "IN THE DARK")
	try(t, &g, "E|N|PUSH BUTTON", .Going, "NOTHING HAPPENS")
	try(t, &g, "E|N|CLIMB DOOR", .Going, "SOMETHING TO STAND ON")
	try(t, &g, "N|GET CHAIR|S|E|N|DROP CHAIR|UP|TAPE WIRES", .Dead, "LIVE")
	try(t, &g, "W|N|READ CLOCK", .Going, "1:00 P.M.")
}
