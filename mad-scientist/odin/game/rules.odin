package mad_scientist

// Mad Scientist, after the adventure by Thomas Hamlin III (SoftSide, November 1980): get the mad scientist's daughter
// out of his house before one of his potions blows it off the map.
// Pure rules. Everything said goes to `out`, a line at a time: "!" before a line is danger, "*" is news.

import "core:fmt"
import "core:strings"

SHOTS :: 5

Monster :: enum u8 {None, Ghost, Skeleton}
End :: enum u8 {Going, Free, Caught, Blown}

Game :: struct {
	out:      strings.Builder,
	at:       int,
	moves:    int,
	limit:    int, // the house goes up after this many
	fence:    bool, // the current is on
	inside:   bool, // the gate has clicked shut
	door:     bool, // the front door has been opened
	tabled:   bool, // you have been on the table, which opens the way to the daughter
	daughter: bool,
	laser:    bool,
	shots:    int,
	moved:    [4]bool, // HIDES
	monster:  Monster,
	end:      End,
	calm:     bool, // for tests: nothing by chance
	rng:      u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

say :: proc(g: ^Game, s: string) {
	strings.write_string(&g.out, s)
	strings.write_byte(&g.out, '\n')
}

start :: proc(g: ^Game, seed: u64) {
	out := g.out
	strings.builder_reset(&out)
	g^ = {out = out, at = START, fence = true, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
	g.limit = 151 + rnd(g, 150)
	describe(g)
}

way :: proc(g: ^Game, d: Dir) -> int {
	for h, i in HIDES {if h.at == g.at && h.dir == d && g.moved[i] {return h.to}}
	if g.at == ENTRANCE && d == .South && g.door {return DOORWAY}
	if g.at == STAIR_TOP && d == .Down && g.tabled {return 27}
	return ROOMS[g.at].ways[d]
}

MONSTER := [Monster]string{.None = "", .Ghost = "GHOST", .Skeleton = "SKELETON"}

describe :: proc(g: ^Game) {
	if g.monster != .None {
		say(g, fmt.tprintf("!A %s HAS JUST POPPED OUT IN FRONT OF YOU. WHAT ARE YOU GOING TO DO?", MONSTER[g.monster]))
		return
	}
	say(g, ROOMS[g.at].text)
	switch g.at {
	case LAB:
		if !g.laser {say(g, "*THERE IS A LASER GUN ON THE BENCH IN FRONT OF YOU.")}
	case SWITCH:
		readout(g)
	case BEDROOM:
		if !g.daughter {say(g, "*THE DAUGHTER IS HERE!")}
	case ENTRANCE:
		say(g, g.door ? "THE DOOR IS OPEN, TO THE SOUTH." : "THE DOOR, TO THE SOUTH, IS SHUT.")
	}
	for h, i in HIDES {if h.at == g.at && g.moved[i] {say(g, fmt.tprintf("THE %s HAS BEEN MOVED: THERE IS A WAY %s.", h.word, NAMES[h.dir]))}}
	if g.at == STAIR_TOP && !g.tabled {say(g, "SOMEBODY HAS BARRED THEM. PERHAPS THE MASTER OF THE HOUSE MUST THINK YOU ARE SAFELY PUT AWAY.")}
}

readout :: proc(g: ^Game) {say(g, g.fence ? "THE READOUT SAYS 'FENCE ON'." : "THE READOUT SAYS 'FENCE OFF'.")}

NAMES := [Dir]string{.North = "NORTH", .East = "EAST", .South = "SOUTH", .West = "WEST", .Up = "UP", .Down = "DOWN"}

arrive :: proc(g: ^Game, to: int) {
	g.at = to
	describe(g)
	switch to {
	case DRIVE:
		if !g.inside {
			g.inside = true
			say(g, "!THE GATE CLICKS SHUT BEHIND YOU, AND THE FENCE BEGINS TO HUM. IT IS ELECTRIFIED!")
		}
	case DOORWAY:
	case SCIENTIST:
		say(g, "")
		g.at = TABLE
		g.tabled = true
		describe(g)
	case OUT:
		g.end = .Free
	}
}

go :: proc(g: ^Game, d: Dir) {
	g.moves += 1
	if g.moves > g.limit && !g.calm {
		say(g, "!TOO SLOW! THE MAD SCIENTIST'S HAND SLIPS WITH ONE OF HIS POTIONS, AND THE WHOLE HOUSE GOES UP.")
		g.end = .Blown
		return
	}
	to := way(g, d)
	switch to {
	case 0:
		say(g, "YOU CANNOT GO THAT WAY.")
	case FENCE:
		switch {
		case g.at == DRIVE && !g.daughter:
			say(g, "YOU CANNOT LEAVE WITHOUT THE GIRL! GO BACK!")
		case g.at == DRIVE && !g.fence:
			arrive(g, OUT)
			return
		case g.at == DRIVE:
			say(g, "!THE FENCE IS STILL ON! THERE MUST BE A SWITCH FOR IT SOMEWHERE.")
		case g.fence:
			say(g, "YOU DO NOT WANT TO GO THAT WAY. THERE IS AN ELECTRIFIED FENCE.")
		case:
			say(g, "THE FENCE IS TOO HIGH TO CLIMB, EVEN WITH THE CURRENT OFF.")
		}
	case SHUT:
		say(g, "THE DOOR IS SHUT.")
	case LOCKED:
		say(g, "THE DOOR IS LOCKED!")
	case GATE:
		say(g, "DO NOT BE CHICKEN! THE GATE IS TO THE SOUTH.")
	case MADNESS:
		say(g, "YOU ARE OUT OF YOUR MIND!")
	case:
		if !g.calm && rnd(g, 30) == 0 {
			g.monster = rnd(g, 2) == 0 ? .Ghost : .Skeleton
			describe(g)
			break
		}
		if g.at == GOO && !g.calm && rnd(g, 10) < 7 {
			say(g, "YOUR FEET GO ROUND AND ROUND. YOU STAY WHERE YOU ARE.")
			break
		}
		slam := to == DOORWAY && g.at == ENTRANCE
		arrive(g, to)
		if slam {
			g.door = false
			say(g, "!THE DOOR SLAMS SHUT BEHIND YOU!")
		}
	}
	if g.calm {return}
	switch g.limit - g.moves {
	case 50:
		say(g, "!SOMEWHERE BELOW, SOMETHING BEGINS TO BUBBLE.")
	case 25:
		say(g, "!THE BUBBLING HAS TURNED INTO A RUMBLE, AND THE WALLS SHAKE. HURRY!")
	case 8:
		say(g, "!THE HOUSE IS GOING TO BLOW! GET OUT!")
	}
}

lost_places :: proc(g: ^Game, r: int) -> bool {
	switch r {
	case g.at, 2 ..= 5, OUT, BEDROOM, LAB, SWITCH, START, SCIENTIST:
		return false
	}
	return true
}

face :: proc(g: ^Game, verb, noun: string) {
	m := g.monster
	switch verb {
	case "RUN":
		g.monster = .None
		if g.at >= 2 && g.at <= 5 || g.at == ENTRANCE || g.at == START {
			say(g, fmt.tprintf("*GOOD WORK! YOU RUN IN CIRCLES UNTIL THE %s GIVES UP.", MONSTER[m]))
			describe(g)
			return
		}
		say(g, fmt.tprintf("*GOOD WORK! YOU OUTRUN THE %s. UNFORTUNATELY YOU ARE LOST NOW.", MONSTER[m]))
		r := 1 + rnd(g, 64)
		for !lost_places(g, r) {r = 1 + rnd(g, 64)}
		if r == TABLE {g.tabled = true}
		arrive(g, r)
		return
	case "SHOOT":
		if !g.laser {
			say(g, "WITH WHAT?")
		} else if g.shots == 0 {
			say(g, "THE LASER ONLY CLICKS. IT IS EMPTY.")
		} else if noun == MONSTER[m] || noun == "" {
			g.shots -= 1
			g.monster = .None
			say(g, m == .Ghost ? "*ZZZZZAP! THE GHOST GOES UP IN A CLOUD OF STEAM." : "*ZZZORCH! THE SKELETON FALLS INTO A PILE OF ASHES.")
			say(g, fmt.tprintf("SHOTS LEFT: %d.", g.shots))
			describe(g)
			return
		} else {say(g, "YOU MISS, AIMING AT WHAT IS NOT THERE.")}
	}
	say(g, fmt.tprintf("!THE %s HAS GOT YOU!", MONSTER[m]))
	g.end = .Caught
}

split :: proc(line: string) -> (verb, noun: string) {
	s := strings.trim_space(line)
	i := strings.index_byte(s, ' ')
	if i < 0 {return s, ""}
	verb, noun = s[:i], strings.trim_space(s[i + 1:])
	if strings.has_prefix(noun, "THE ") {noun = noun[4:]}
	return
}

direction :: proc(w: string) -> (Dir, bool) {
	for n, d in NAMES {if w == n || len(w) == 1 && w[0] == n[0] {return d, true}}
	return .North, false
}

is_here :: proc(g: ^Game, noun: string) -> bool {
	s := ROOMS[g.at].words
	for w in strings.split_iterator(&s, ",") {if w == noun {return true}}
	return false
}

order :: proc(g: ^Game, line: string) {
	if g.end != .Going {return}
	verb, noun := split(line)
	switch verb {
	case "TAKE", "GRAB", "RESCUE":
		verb = "GET"
	case "PUSH", "SLIDE", "LIFT":
		verb = "MOVE"
	case "FIRE", "ZAP", "KILL":
		verb = "SHOOT"
	case "THROW", "TURN":
		verb = "FLIP"
	case "L", "EXAMINE":
		verb = "LOOK"
	case "WALK":
		verb = "GO"
	case "FLEE":
		verb = "RUN"
	}
	if noun == "GIRL" || noun == "WOMAN" {noun = "DAUGHTER"}
	if noun == "GUN" {noun = "LASER"}
	switch verb {
	case "HELP":
		say(g, "GO SOMEWHERE (NORTH, OR N), MOVE, GET, OPEN, PULL OR FLIP SOMETHING, LOOK, SHOOT, RUN. MANY WAYS IN THIS HOUSE ARE HIDDEN BEHIND THE FURNITURE. ONLY GOING FROM ROOM TO ROOM TAKES TIME.")
		return
	case "LOOK":
		if noun != "" && g.monster == .None {
			look(g, noun)
		} else {describe(g)}
		return
	}
	if g.monster != .None {
		face(g, verb, noun)
		return
	}
	if d, ok := direction(verb); ok && noun == "" {
		go(g, d)
		return
	}
	switch verb {
	case "GO":
		if d, ok := direction(noun); ok {go(g, d)} else {say(g, "GO WHERE? NORTH, EAST, SOUTH, WEST, UP OR DOWN.")}
	case "MOVE":
		for h, i in HIDES {
			if h.at == g.at && h.word == noun {
				if g.moved[i] {
					say(g, "YOU HAVE ALREADY DONE THAT.")
				} else {
					g.moved[i] = true
					say(g, fmt.tprintf("*THE %s MOVES. IT WAS HIDING A SECRET PASSAGE: THERE IS A WAY %s!", noun, NAMES[h.dir]))
				}
				return
			}
		}
		say(g, noun == "" ? "MOVE WHAT?" : is_here(g, noun) ? "IT WAS NOT HIDING ANYTHING." : "THERE IS NONE HERE THAT YOU CAN MOVE.")
	case "GET":
		switch {
		case noun == "DAUGHTER" && g.at == BEDROOM && !g.daughter:
			g.daughter = true
			say(g, "*\"ABOUT TIME,\" SAYS THE DAUGHTER. \"FATHER HAS SOMETHING ON THE BOIL. LET'S GO!\"")
		case noun == "DAUGHTER" && g.daughter:
			say(g, "SHE IS RIGHT BEHIND YOU.")
		case noun == "LASER" && g.laser:
			say(g, "YOU HAVE IT ALREADY.")
		case noun == "LASER" && g.at == LAB:
			g.laser, g.shots = true, SHOTS
			say(g, fmt.tprintf("*YOU HAVE THE LASER. IT IS GOOD FOR %d SHOTS.", SHOTS))
		case noun == "MAP" && g.at == MAP_ROOM:
			say(g, "NEVER MIND. IT IS A ROAD MAP OF TRANSYLVANIA.")
		case noun == "":
			say(g, "GET WHAT?")
		case is_here(g, noun):
			say(g, "YOU WOULD RATHER NOT CARRY THAT ABOUT.")
		case:
			say(g, "YOU DO NOT SEE THAT HERE.")
		}
	case "OPEN", "UNLOCK":
		switch {
		case g.at == ENTRANCE && !g.door:
			g.door = true
			say(g, "*THE DOOR CREAKS OPEN.")
		case g.at == ENTRANCE:
			say(g, "IT IS OPEN.")
		case g.at == DOORWAY:
			say(g, "THE DOOR WILL NOT OPEN! YOU MUST FIND ANOTHER WAY OUT.")
		case:
			say(g, "THERE IS NOTHING HERE TO OPEN.")
		}
	case "PULL":
		switch {
		case g.at == RING && (noun == "RING" || noun == ""):
			say(g, "!A TRAP DOOR OPENS UNDER YOUR FEET, AND YOU FALL DOWN A CHUTE!")
			arrive(g, SWITCH)
		case noun == "RING":
			say(g, "WHAT RING?")
		case:
			order(g, fmt.tprintf("MOVE %s", noun))
		}
	case "FLIP":
		if g.at != SWITCH {
			say(g, "WHAT SWITCH?")
			return
		}
		g.fence = !g.fence
		say(g, g.fence ? "CLICK. THE READOUT SAYS 'FENCE ON'." : "*CLICK. THE READOUT SAYS 'FENCE OFF'.")
	case "SHOOT":
		switch {
		case !g.laser:
			say(g, "YOU HAVE NOTHING TO SHOOT WITH.")
		case g.shots == 0:
			say(g, "THE LASER ONLY CLICKS. IT IS EMPTY.")
		case noun == "":
			say(g, "SHOOT WHAT?")
		case:
			g.shots -= 1
			say(g, fmt.tprintf("ZZZZZATTT! VERY PRETTY. SHOTS LEFT: %d.", g.shots))
		}
	case "RUN":
		say(g, "WHAT IS THERE TO RUN FROM?")
	case "SCORE":
		say(g, fmt.tprintf("YOU HAVE GONE %d MOVES SO FAR.", g.moves))
	case:
		say(g, "YOU DO NOT KNOW HOW TO DO THAT. TRY HELP.")
	}
}

look :: proc(g: ^Game, noun: string) {
	for h, i in HIDES {
		if h.at == g.at && h.word == noun && !g.moved[i] {
			say(g, "THERE IS A DRAFT ROUND THE EDGES OF IT.")
			return
		}
	}
	switch {
	case noun == "RING" && g.at == RING:
		say(g, "A STOUT RING, WORN BRIGHT BY PULLING.")
	case noun == "SWITCH" && g.at == SWITCH:
		readout(g)
	case noun == "LASER" && g.laser:
		say(g, fmt.tprintf("SHOTS LEFT: %d.", g.shots))
	case noun == "DAUGHTER" && (g.daughter || g.at == BEDROOM):
		say(g, "SHE LOOKS AT HER WATCH.")
	case is_here(g, noun):
		say(g, "JUST WHAT YOU WOULD EXPECT IN A PLACE LIKE THIS.")
	case:
		say(g, "YOU DO NOT SEE THAT HERE.")
	}
}

// Orders split by "|", from the start, saying nothing.
replay :: proc(g: ^Game, seed: u64, orders: string) {
	start(g, seed)
	s := orders
	for o in strings.split_iterator(&s, "|") {
		if o != "" {order(g, o)}
		strings.builder_reset(&g.out)
	}
}
