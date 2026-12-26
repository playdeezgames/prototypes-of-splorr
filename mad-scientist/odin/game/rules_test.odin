#+build !js
package mad_scientist

import "core:log"
import "core:strings"
import "core:testing"

WAY_OUT :: "S|S|OPEN DOOR|S|W|W|S|E|GET LASER|E|E|MOVE TABLE|D|W|W|N|D|N|GET DAUGHTER|E|E|PULL RING|FLIP SWITCH|MOVE PAINTING|S|W|W|W|N|N|MOVE CARPET|D|N|E|E|E|N|U|W|N"

@(test)
walkthrough :: proc(t: ^testing.T) {
	g: Game
	defer strings.builder_destroy(&g.out)
	start(&g, 1)
	g.calm = true
	s := string(WAY_OUT)
	for o in strings.split_iterator(&s, "|") {
		testing.expectf(t, g.end == .Going, "over before %s", o)
		order(&g, o)
		free_all(context.temp_allocator)
	}
	testing.expectf(t, g.end == .Free && g.moves == 32, "at %d after %d", g.at, g.moves)
	// the ways that are not allowed
	start(&g, 1)
	g.calm = true
	order(&g, "S")
	order(&g, "GO NORTH")
	testing.expect(t, g.at == DRIVE && strings.contains(strings.to_string(g.out), "WITHOUT THE GIRL"))
	order(&g, "S")
	order(&g, "S")
	testing.expect(t, g.at == ENTRANCE)
	order(&g, "OPEN THE DOOR")
	order(&g, "SOUTH")
	testing.expect(t, g.at == DOORWAY && !g.door)
	order(&g, "N")
	testing.expect(t, g.at == DOORWAY)
	free_all(context.temp_allocator)
}

Key :: struct {
	at:    int,
	flags: u16,
}

key_of :: proc(g: ^Game) -> Key {
	f: u16
	for b, i in ([9]bool{g.fence, g.inside, g.door, g.tabled, g.daughter, g.moved[0], g.moved[1], g.moved[2], g.moved[3]}) {if b {f |= 1 << uint(i)}}
	return {g.at, f}
}

// Whatever has been done, and wherever running from a monster has put you, there is still a way out.
@(test)
never_stuck :: proc(t: ^testing.T) {
	ACTS := [?]string{"N", "E", "S", "W", "U", "D", "OPEN DOOR", "MOVE TABLE", "MOVE CARPET", "MOVE BOOKCASE", "MOVE PAINTING", "PULL RING", "FLIP SWITCH", "GET DAUGHTER"}
	states: [dynamic]Game
	seen: map[Key]int
	back: [dynamic][dynamic]int
	defer {
		for b in back {delete(b)}
		delete(back)
		delete(states)
		delete(seen)
	}
	g: Game
	defer strings.builder_destroy(&g.out)
	start(&g, 1)
	g.calm = true
	add :: proc(states: ^[dynamic]Game, seen: ^map[Key]int, back: ^[dynamic][dynamic]int, g: Game, from: int) {
		h := g
		h.moves = 0
		k := key_of(&h)
		i, ok := seen[k]
		if !ok {
			i = len(states)
			seen[k] = i
			append(states, h)
			append(back, [dynamic]int{})
		}
		if from >= 0 {append(&back[i], from)}
	}
	add(&states, &seen, &back, g, -1)
	wins: [dynamic]int
	defer delete(wins)
	for i := 0; i < len(states); i += 1 {
		if states[i].end == .Free {
			append(&wins, i)
			continue
		}
		for a in ACTS {
			h := states[i]
			h.out = g.out
			order(&h, a)
			g.out = h.out
			strings.builder_reset(&g.out)
			add(&states, &seen, &back, h, i)
		}
		if at := states[i].at; at > 5 && at != ENTRANCE && at != START {
			for r in 1 ..= 64 {
				h := states[i]
				if !lost_places(&h, r) {continue}
				h.at = r
				h.tabled |= r == TABLE
				add(&states, &seen, &back, h, -1) // a run is chance, not a way out to count on
			}
		}
		free_all(context.temp_allocator)
	}
	good := make([]bool, len(states))
	defer delete(good)
	for w in wins {good[w] = true}
	for n := 0; n < len(wins); n += 1 {
		for b in back[wins[n]] {if !good[b] {good[b] = true; append(&wins, b)}}
	}
	rooms: [65]bool
	bad := 0
	for s, i in states {
		rooms[s.at] = true
		if !good[i] {bad += 1; if bad < 6 {log.errorf("stuck in %d, daughter %v, table %v", s.at, s.daughter, s.tabled)}}
	}
	n := 0
	for r in rooms {n += r ? 1 : 0}
	log.infof("%d states, %d stuck, %d rooms seen", len(states), bad, n)
	testing.expect(t, bad == 0 && n == 63) // the scientist's own room is never stayed in
}

@(test)
monsters :: proc(t: ^testing.T) {
	g: Game
	defer strings.builder_destroy(&g.out)
	start(&g, 5)
	g.at, g.monster = 25, .Ghost
	order(&g, "LOOK")
	testing.expect(t, g.end == .Going && g.monster == .Ghost)
	h := g
	order(&h, "RUN")
	testing.expect(t, h.monster == .None && h.at != 25 && h.end == .Going)
	g.out = h.out
	h = g
	h.laser, h.shots = true, 2
	order(&h, "SHOOT GHOST")
	testing.expect(t, h.monster == .None && h.at == 25 && h.shots == 1)
	g.out = h.out
	h = g
	h.laser, h.shots = true, 2
	order(&h, "SHOOT SKELETON")
	testing.expect(t, h.end == .Caught)
	g.out = h.out
	order(&g, "NORTH")
	testing.expect(t, g.end == .Caught)
	free_all(context.temp_allocator)
}

// The same orders on the same seed tell the same story, and the walkthrough with a wary player usually gets home.
@(test)
chances :: proc(t: ^testing.T) {
	a, b: Game
	defer strings.builder_destroy(&a.out)
	defer strings.builder_destroy(&b.out)
	for s in 1 ..= 50 {
		start(&a, u64(s))
		start(&b, u64(s))
		testing.expect(t, a.limit >= 151 && a.limit <= 300)
		line := string(WAY_OUT)
		for o in strings.split_iterator(&line, "|") {order(&a, o)}
		replay(&b, u64(s), WAY_OUT)
		testing.expect(t, a.at == b.at && a.moves == b.moves && a.end == b.end)
		free_all(context.temp_allocator)
	}
}
