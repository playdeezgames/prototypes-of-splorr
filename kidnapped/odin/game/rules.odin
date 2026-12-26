package kidnapped

// Kidnapped!, after the adventure by Peter Kirsch (SoftSide, December 1980): from the ninth floor to the street.
// Every floor is a puzzle of its own, solved with what lies on it. There is no chance in it: the same orders always
// tell the same story. Everything said goes to `out`, a line at a time: "!" before a line is danger, "*" is news.

import "core:fmt"
import "core:strings"

HAND :: -1
MIDNIGHT :: 24 // half hours after noon, one an order; only the ninth floor keeps time

End :: enum u8 {Going, Free, Dead}
Flag :: enum u8 {
	Cabinet, Found_Light, Found_Tape, Lit, Taped,
	Fish_Asleep, Dog_Gone, Rope_Out,
	Door7, Stairs,
	Full, Tied, Robbed,
	Fire_Out, Suit, Door5,
	Pool, Swimmer, Open,
	Hyde, Steel,
	Water, Grown, Risen,
	Loose, Walker, Staked, Across, Front,
}

Game :: struct {
	out:   strings.Builder,
	at:    int,
	moves: int,
	time:  int,
	loc:   [Item]int, // HAND, a room, or 0: gone, or not found yet
	is:    bit_set[Flag;u32],
	end:   End,
}

say :: proc(g: ^Game, s: string) {
	strings.write_string(&g.out, s)
	strings.write_byte(&g.out, '\n')
}

start :: proc(g: ^Game) {
	out := g.out
	strings.builder_reset(&out)
	g^ = {out = out, at = 1}
	for t, i in THINGS {g.loc[i] = t.home}
	describe(g)
}

has :: proc(g: ^Game, i: Item) -> bool {return g.loc[i] == HAND}
near :: proc(g: ^Game, i: Item) -> bool {return g.loc[i] == HAND || g.loc[i] == g.at}
off :: proc(g: ^Game) -> bool {return g.time >= MIDNIGHT}
dark :: proc(g: ^Game) -> bool {return floor_of(g.at) == 9 && off(g) && !(.Lit in g.is && near(g, .Flashlight))}

name_of :: proc(g: ^Game, i: Item) -> string {
	#partial switch i {
	case .Flashlight:
		if .Lit in g.is {return "A LIT FLASHLIGHT"}
	case .Balloon:
		if .Tied in g.is {return "A LARGE BALLOON ON A STRING, PULLING UPWARD"}
		if .Full in g.is {return "A LARGE BALLOON FULL OF HELIUM"}
	case .Umbrella:
		if .Open in g.is {return "A NANNY'S BIG UMBRELLA, OPEN"}
	case .Cup:
		if .Water in g.is {return "A CUP OF WATER"}
	}
	return THINGS[i].name
}

NAMES := [Dir]string{.North = "NORTH", .East = "EAST", .South = "SOUTH", .West = "WEST", .Up = "UP", .Down = "DOWN"}

// Where a direction leads now; 0 for nowhere, -1 for a way that something stands in.
way :: proc(g: ^Game, d: Dir) -> int {
	to := ROOMS[g.at].ways[d]
	if g.at == 16 && d == .East && .Dog_Gone not_in g.is {return -1}
	if g.at == 41 && d == .North && .Fire_Out not_in g.is {return -1}
	return to
}

describe :: proc(g: ^Game) {
	if dark(g) {
		say(g, "!THE POWER IS OFF, AND IT IS TOO DARK TO SEE YOUR OWN HAND.")
		return
	}
	say(g, ROOMS[g.at].text)
	switch g.at {
	case 7:
		if g.loc[.Cabinet_Key] == 0 {say(g, "*A KEY LIES OUT ON THE LEDGE.")}
	case 10:
		if .Cabinet in g.is {
			l, t := .Found_Light not_in g.is, .Found_Tape not_in g.is
			say(g, l && t ? "*IT IS OPEN. THERE ARE A FLASHLIGHT AND ELECTRICAL TAPE IN IT." : l ? "*IT IS OPEN. THERE IS A FLASHLIGHT IN IT." : t ? "*IT IS OPEN. THERE IS ELECTRICAL TAPE IN IT." : "IT IS OPEN AND EMPTY.")
		} else {say(g, "IT IS SHUT.")}
	case 11:
		say(g, .Taped in g.is ? "THE TWO WIRES ARE TAPED TOGETHER." : off(g) ? "THE ENDS OF TWO WIRES HANG LOOSE. THEY ARE DEAD NOW." : "!THE ENDS OF TWO WIRES HANG LOOSE, SPITTING SPARKS.")
	case 14:
		say(g, g.loc[.Piranha] == 14 || .Fish_Asleep not_in g.is ? (.Fish_Asleep in g.is ? "THE PIRANHA IN IT ARE ASLEEP." : "!IT IS FULL OF PIRANHA.") : "THE REST OF THE PIRANHA SNORE IN BUBBLES.")
	case 16:
		say(g, .Dog_Gone in g.is ? "WHAT IS LEFT OF A DOBERMAN AND A VERY FAT DEAD PIRANHA LIE BY THE WAY EAST." : "!THERE IS A WAY EAST, BUT A SNARLING DOBERMAN STANDS IN IT.")
	case 17:
		if .Rope_Out in g.is {say(g, "*THE ROPE IS TIED TO THE DESK AND HANGS OUT OF THE WINDOW.")}
	case 24:
		say(g, .Door7 in g.is ? "THE DOOR IS OPEN." : "THE DOOR IS LOCKED.")
	case 25:
		say(g, .Stairs in g.is ? "THE STEP YOU GLUED IN LOOKS NEARLY SOUND." : "!THEY ARE ROTTEN, AND ONE STEP IS MISSING.")
	case 35:
		say(g, .Robbed in g.is ? "THE KIDNAPPER HAS BOTH HANDS UP." : "!THE KIDNAPPER SITS WITH HIS BACK TO YOU, COUNTING HIS RANSOM IN DOLLARS. HE HAS NOT SEEN YOU YET.")
	case 41:
		say(g, .Fire_Out in g.is ? "THE WAY NORTH IS BLACK AND DRIPPING." : "!THERE IS A WAY NORTH, BUT A FIRE RAGES IN IT.")
	case 42:
		if .Fire_Out in g.is {say(g, "YOUR WET CLOTHES LIE IN A HEAP, SHRUNK TO DOLL SIZE.")}
	case 43:
		say(g, .Door5 in g.is ? "THE DOOR IS OPEN." : "THE DOOR IS LOCKED.")
	case 48:
		say(g, .Pool in g.is ? "THE POOL BETWEEN YOU AND THE EAST SIDE IS FULL OF WATER." : "!A DEEP POOL CUTS THE ROOM IN HALF, FROM WALL TO WALL. IT IS EMPTY.")
	case 55:
		say(g, .Steel in g.is ? "THE DOOR HANGS FROM ONE HINGE." : "IT IS STUCK FAST.")
	case 56:
		say(g, "THE LABELS SAY: SOLUTION, 'ANTIDOTE'. FLUID, SOMETHING NOBODY COULD READ.")
	case 58:
		say(g, "!A DROOLING ALLIGATOR BLOCKS THE WAY EAST, WITH WHAT REMAINS OF THE KIDNAPPER IN ITS MOUTH. PAST IT YOU SEE A STAIRCASE.")
	case 59:
		say(g, .Grown in g.is ? "*A HUGE PLANT GROWS UP THROUGH IT." : "A SMALL POTTED PLANT DROOPS UNDER IT.")
	case 61:
		say(g, .Risen in g.is ? "*THE END OF A ROPE STANDS IN THE TRAP DOOR, SWAYING A LITTLE." : "THROUGH IT YOU SEE A LONG ROPE LYING COILED IN A BASKET, ON THE FLOOR BELOW.")
	case 64:
		if .Across in g.is {say(g, "*THE ROPE IS STRETCHED ACROSS THE QUICKSAND, FROM STAKE TO HOOK.")} else if .Staked in g.is {say(g, "THE ROPE IS TIED TO THE STAKE. ITS HOOK END IS IN YOUR HANDS.")}
	case 65:
		say(g, .Front in g.is ? "*IT IS OPEN!" : "IT IS LOCKED. THE ROPE GOES BACK WEST ACROSS THE QUICKSAND.")
	}
	for l, i in g.loc {if l == g.at {say(g, fmt.tprintf("*THERE IS %s HERE.", name_of(g, i)))}}
}

die :: proc(g: ^Game, why: string) {
	say(g, fmt.tprintf("!%s", why))
	g.end = .Dead
}

go_to :: proc(g: ^Game, to: int) {
	g.at = to
	if to == 37 && .Suit not_in g.is {
		say(g, "!YOU STAND THERE IN YOUR UNDERWEAR. THE WHOLE TYPING POOL LOOKS UP. YOU BLUSH AND RUN OUT AGAIN.")
		g.at = 41
	}
	describe(g)
}

descend :: proc(g: ^Game, to: int, how: string) {
	if .Hyde in g.is {
		die(g, fmt.tprintf("%s BUT YOU NEVER TOOK THE ANTIDOTE, AND THE FLUID IS POISON.", how))
		return
	}
	say(g, fmt.tprintf("*%s", how))
	g.at = to
	if to == OUT {
		say(g, "*OUT! YOU HAVE MADE IT.")
		g.end = .Free
		return
	}
	for &l in g.loc {if l == HAND {l = 0}}
	say(g, fmt.tprintf("*FLOOR %d. WHAT YOU CARRIED IS LEFT ABOVE; WHAT YOU NEED IS HERE.", floor_of(to)))
	describe(g)
}

split :: proc(line: string) -> (verb, noun: string) {
	s := strings.trim_space(line)
	i := strings.index_byte(s, ' ')
	if i < 0 {return s, ""}
	verb, noun = s[:i], strings.trim_space(s[i + 1:])
	if j := strings.last_index_byte(noun, ' '); j >= 0 {noun = noun[j + 1:]}
	return
}

direction :: proc(w: string) -> (Dir, bool) {
	for n, d in NAMES {if w == n || len(w) == 1 && w[0] == n[0] {return d, true}}
	return .North, false
}

fixed :: proc(g: ^Game, noun: string) -> bool {
	s := ROOMS[g.at].words
	for w in strings.split_iterator(&s, ",") {if w == noun {return true}}
	return false
}

// The thing of that name in your hands, or else in the room.
find :: proc(g: ^Game, noun: string) -> (Item, bool) {
	for l, i in g.loc {if l == HAND && THINGS[i].word == noun {return i, true}}
	for l, i in g.loc {if l == g.at && THINGS[i].word == noun {return i, true}}
	return .Note, false
}

order :: proc(g: ^Game, line: string) {
	if g.end != .Going {return}
	verb, noun := split(line)
	switch verb {
	case "TAKE", "GRAB":
		verb = "GET"
	case "PUT", "GIVE", "PAY", "INSERT":
		verb = "DROP"
	case "ENTER", "CLIMB", "USE", "WALK":
		verb = "GO"
	case "CHECK", "WATCH":
		verb = "READ"
	case "PRESS":
		verb = "PUSH"
	case "FIX", "MEND":
		verb = "GLUE"
	case "FILL":
		verb = noun == "BALLOON" ? "INFLATE" : "GET"
		if noun == "CUP" {noun = "WATER"}
	case "FIRE":
		verb = "SHOOT"
	case "L", "EXAMINE", "X":
		verb = "LOOK"
	case "INVENTORY":
		verb = "I"
	case "FORCE", "UNLOCK":
		verb = "OPEN"
	}
	switch noun {
	case "LIGHT", "TORCH", "LAMP":
		noun = "FLASHLIGHT"
	case "FISH", "PIRANHAS":
		noun = "PIRANHA"
	case "DOG":
		noun = "DOBERMAN"
	case "STAIR", "STAIRCASE", "STAIRWAY":
		noun = "STAIRS"
	case "MONEY", "DOLLARS", "RANSOM":
		noun = "DOLLAR"
	case "WIRE":
		noun = "WIRES"
	case "SHEET":
		noun = "COPPER"
	case "HELIUM":
		noun = "TANK"
	case "CLOTHES", "SWEATER":
		noun = "SUIT"
	case "ANTIDOTE":
		noun = "SOLUTION"
	case "WALL":
		noun = "GRAFFITI"
	case "SAND":
		noun = "QUICKSAND"
	}
	switch verb {
	case "HELP":
		say(g, "GO SOMEWHERE (NORTH, OR N; GO WINDOW), GET, DROP, OPEN, READ, PUSH, TIE, TAPE, LIGHT, MAKE, GLUE, INFLATE, SHOOT, KNIT, DRINK, POUR, PLAY OR THROW SOMETHING; SWIM, JUMP, WAIT, LOOK.")
		say(g, "EACH FLOOR IS SOLVED WITH WHAT IS ON IT. NOTHING GOES DOWN WITH YOU.")
		return
	case "I":
		inventory(g)
		return
	case "LOOK":
		if noun == "" || dark(g) {describe(g)} else {look(g, noun)}
		return
	}
	if dark(g) && verb != "LIGHT" && verb != "WAIT" {
		die(g, "YOU FEEL YOUR WAY IN THE DARK, AND FIND THE ONE THING YOU SHOULD NOT HAVE.")
		return
	}
	before, floor := g.time, floor_of(g.at)
	if act(g, verb, noun) {
		g.moves += 1
		if floor == 9 {g.time += verb == "WAIT" ? 6 : 1}
	}
	if g.end == .Going && floor == 9 && floor_of(g.at) == 9 {
		if before < MIDNIGHT && g.time >= MIDNIGHT {
			say(g, "!MIDNIGHT. ALL OVER THE FLOOR THE POWER GOES OFF.")
			if dark(g) {describe(g)}
		} else if before < 20 && g.time >= 20 {say(g, "!SOMEWHERE A CLOCK STRIKES TEN.")}
	}
}

inventory :: proc(g: ^Game) {
	n := 0
	for l, i in g.loc {
		if l != HAND {continue}
		if n == 0 {say(g, "YOU ARE CARRYING:")}
		say(g, fmt.tprintf("  %s", name_of(g, i)))
		n += 1
	}
	if n == 0 {say(g, "YOU ARE CARRYING NOTHING.")}
}

clock :: proc(g: ^Game) -> string {
	if off(g) {return "PAST MIDNIGHT"}
	h := g.time / 2
	return fmt.tprintf("%d:%s P.M.", h == 0 ? 12 : h, g.time % 2 == 0 ? "00" : "30")
}

// True if it took a move.
act :: proc(g: ^Game, verb, noun: string) -> bool {
	if d, ok := direction(verb); ok && noun == "" {return go(g, d)}
	switch verb {
	case "GO":
		if d, ok := direction(noun); ok {return go(g, d)}
		return go_into(g, noun)
	case "GET":
		return get(g, noun)
	case "DROP":
		return drop(g, noun)
	case "OPEN":
		return open(g, noun)
	case "READ":
		return read(g, noun)
	case "WAIT":
		say(g, floor_of(g.at) == 9 ? "THREE HOURS GO BY." : "TIME GOES BY.")
	case "PUSH":
		if !fixed(g, "BUTTON") {
			say(g, "THERE IS NO BUTTON HERE.")
			return false
		}
		switch {
		case g.at == 9 && .Taped in g.is:
			descend(g, 13, "THE ELEVATOR FINDS ITS CURRENT, SHUDDERS AND GOES DOWN ONE FLOOR.")
		case g.at == 42 && .Fire_Out not_in g.is:
			g.is += {.Fire_Out}
			g.is -= {.Suit}
			say(g, "*SPRINKLERS! THE FIRE IS OUT. BUT YOU ARE SOAKED, AND YOUR CLOTHES SHRINK UNTIL YOU HAVE TO CUT YOURSELF OUT OF THEM. YOU ARE DOWN TO YOUR UNDERWEAR.")
		case g.at == 46 && .Pool not_in g.is:
			g.is += {.Pool}
			say(g, "*CLICK. SOMEWHERE A GREAT DEAL OF WATER BEGINS TO RUN.")
		case:
			say(g, "NOTHING HAPPENS.")
		}
	case "JUMP":
		jump(g)
	case "SWIM":
		switch {
		case g.at != 48 && g.at != 49:
			say(g, "NOT HERE.")
			return false
		case .Pool not_in g.is:
			say(g, "IN AN EMPTY POOL? IT IS A LONG WAY DOWN TO THE TILES.")
			return false
		case .Swimmer not_in g.is:
			die(g, "NOBODY EVER TAUGHT YOU TO SWIM. YOU FIND OUT WHY THEY SHOULD HAVE.")
		case:
			say(g, "*ONE ARM, THEN THE OTHER, JUST AS THE BOOK SAID.")
			go_to(g, g.at == 48 ? 49 : 48)
		}
	case "TAPE", "TIE":
		return tie(g, verb, noun)
	case "LIGHT":
		if !has(g, .Flashlight) || noun != "FLASHLIGHT" && noun != "" {
			say(g, "YOU HAVE NOTHING LIKE THAT TO LIGHT.")
			return false
		}
		if .Lit in g.is {
			say(g, "IT IS LIT.")
			return false
		}
		g.is += {.Lit}
		say(g, "*THE FLASHLIGHT WORKS.")
		if off(g) {describe(g)}
	case "MAKE":
		if g.at != 19 || noun != "KEY" && noun != "" {
			say(g, "YOU CANNOT MAKE THAT HERE.")
			return false
		}
		if !has(g, .Copper) {
			say(g, "THE MACHINE WANTS METAL TO CUT IT FROM.")
			return false
		}
		if g.loc[.Crude_Key] != 0 {
			say(g, "YOU HAVE MADE ONE.")
			return false
		}
		g.loc[.Crude_Key] = HAND
		say(g, "*THE MACHINE SCREECHES THROUGH THE COPPER AND SPITS OUT A CRUDE KEY. YOU PICK IT UP.")
	case "GLUE":
		if g.at != 25 || .Stairs in g.is {
			say(g, "NOTHING HERE WANTS GLUE.")
			return false
		}
		if !near(g, .Glue) || !near(g, .Step) {
			say(g, near(g, .Glue) ? "THERE IS NO STEP HERE TO GLUE IN." : "WITH WHAT?")
			return false
		}
		g.is += {.Stairs}
		g.loc[.Step] = 0
		say(g, "*THE STEP IS IN ITS PLACE, AND STAYS THERE.")
	case "INFLATE":
		if !near(g, .Balloon) || .Full in g.is {
			say(g, .Full in g.is && near(g, .Balloon) ? "IT IS FULL." : "THERE IS NOTHING HERE TO INFLATE.")
			return false
		}
		if !near(g, .Tank) {
			say(g, "YOU BLOW UNTIL YOU SEE STARS. IT HARDLY SHOWS.")
			return true
		}
		g.is += {.Full}
		say(g, "*THE HELIUM HISSES, AND THE BALLOON GROWS BIGGER THAN YOU ARE.")
	case "SHOOT":
		if !has(g, .Gun) {
			say(g, "WITH WHAT?")
			return false
		}
		if g.at == 35 {
			die(g, "BANG! THE GUN IS LOADED WITH BLANKS. HIS IS NOT.")
		} else {say(g, "CLICK. IT MISFIRES. PERHAPS IT IS ONLY FOR SHOW.")}
	case "KNIT":
		if !has(g, .Yarn) || !has(g, .Needles) {
			say(g, "FOR THAT YOU NEED YARN AND NEEDLES.")
			return false
		}
		if .Fire_Out not_in g.is || .Suit in g.is {
			say(g, .Suit in g.is ? "ONE SUIT IS ENOUGH." : "YOU ARE DRESSED WELL ENOUGH ALREADY.")
			return false
		}
		g.is += {.Suit}
		say(g, "*KNIT ONE, PURL TWO... YOU HAVE KNITTED A FINE WOOLLEN SUIT, AND ARE WEARING IT.")
	case "DRINK":
		return drink(g, noun)
	case "POUR":
		if .Water not_in g.is || !has(g, .Cup) || noun != "WATER" && noun != "CUP" && noun != "" && noun != "PLANT" {
			say(g, "YOU HAVE NOTHING LIKE THAT TO POUR.")
			return false
		}
		g.is -= {.Water}
		if g.at == 59 && .Grown not_in g.is {
			g.is += {.Grown}
			say(g, "*THE PLANT SHAKES ITSELF, AND GROWS. IT GROWS UP THROUGH THE TRAP DOOR.")
		} else {say(g, "NOW THE FLOOR IS WET.")}
	case "PLAY":
		return play(g, noun)
	case "THROW":
		if noun != "ROPE" && noun != "HOOK" || g.at != 64 {
			say(g, "THAT WOULD NOT HELP.")
			return false
		}
		switch {
		case .Across in g.is:
			say(g, "IT IS ACROSS ALREADY.")
			return false
		case .Staked in g.is:
			g.is += {.Across}
			say(g, "*THE HOOK ON THE ROPE CATCHES THE HOOK ON THE WALL. YOU PULL THE ROPE TIGHT.")
		case has(g, .Long_Rope):
			say(g, "IT WOULD ALL FLY ACROSS. TIE YOUR END TO SOMETHING FIRST.")
			return false
		case:
			say(g, "WHAT ROPE?")
			return false
		}
	case "":
		return false
	case:
		say(g, "YOU DO NOT KNOW HOW TO DO THAT. TRY HELP.")
		return false
	}
	return true
}

go :: proc(g: ^Game, d: Dir) -> bool {
	switch to := way(g, d); to {
	case 0:
		// the ways that are not halls
		switch {
		case d == .Down && (g.at == 25 || g.at == 44 || g.at == 62):
			return go_into(g, "STAIRS")
		case d == .Down && g.at == 57:
			return go_into(g, "SLIDE")
		case d == .Up && g.at == 9:
			return go_into(g, "DOOR")
		case d == .Up && g.at == 59 || d == .Down && g.at == 60:
			return go_into(g, "PLANT")
		case d == .Down && (g.at == 17 && .Rope_Out in g.is || g.at == 61):
			return go_into(g, "ROPE")
		case d == .East && g.at == 64 && .Across not_in g.is:
			say(g, "THAT WAY IS QUICKSAND.")
			return false
		case d == .East && g.at == 64 || d == .West && g.at == 65:
			return go_into(g, "ROPE")
		case d == .East && g.at == 58:
			say(g, "!THE ALLIGATOR OPENS ITS MOUTH A LITTLE WIDER.")
			return false
		case d == .East && g.at == 48 || d == .West && g.at == 49:
			say(g, "THE POOL IS IN THE WAY.")
			return false
		}
		say(g, "YOU CANNOT GO THAT WAY.")
		return false
	case -1:
		say(g, g.at == 16 ? "!THE DOBERMAN HAS OTHER IDEAS." : "!THE FIRE IS IN THE WAY.")
		return false
	case:
		go_to(g, to)
	}
	return true
}

go_into :: proc(g: ^Game, noun: string) -> bool {
	switch noun {
	case "DOOR":
		switch g.at {
		case 9:
			if g.loc[.Chair] != 9 {
				say(g, has(g, .Chair) ? "IT IS TOO HIGH. THE CHAIR WOULD HELP, IF IT WERE NOT IN YOUR ARMS." : "IT IS TOO HIGH. YOU NEED SOMETHING TO STAND ON.")
				return false
			}
			say(g, "YOU STEP ON THE CHAIR, AND JUST MANAGE TO REACH THE TRAP DOOR.")
			go_to(g, 11)
			return true
		case 24, 43, 65:
			f: Flag = g.at == 24 ? .Door7 : g.at == 43 ? .Door5 : .Front
			if f not_in g.is {
				say(g, "THE DOOR IS LOCKED.")
				return false
			}
			if g.at == 65 {descend(g, OUT, "YOU PUSH THE FRONT DOOR OPEN.")} else {go_to(g, g.at + 1)}
			return true
		case 44:
			go_to(g, 43)
			return true
		case 55:
			if .Steel not_in g.is {
				say(g, "IT IS STUCK FAST. YOU ARE NOT STRONG ENOUGH TO OPEN IT.")
				return false
			}
			go_to(g, 57)
			return true
		case 30:
			say(g, "THE DOOR IS LOCKED.")
			return false
		case 59:
			return go_into(g, "PLANT")
		case 61:
			return go_into(g, "ROPE")
		}
	case "CHAIR":
		if g.at == 9 {return go_into(g, "DOOR")}
	case "WINDOW", "LEDGE":
		switch g.at {
		case 7:
			die(g, "THE LEDGE BREAKS. IT WAS NEVER MEANT FOR MORE THAN A KEY.")
			return true
		case 33:
			go_to(g, 34)
			return true
		case 34:
			go_to(g, 33)
			return true
		case 35:
			go_to(g, 36)
			return true
		case 36:
			go_to(g, 35)
			return true
		case 17:
			if .Rope_Out in g.is {return go_into(g, "ROPE")}
			say(g, "IT IS EIGHT FLOORS DOWN. YOU WOULD NEED SOMETHING TO HOLD ON TO.")
			return false
		case 51:
			say(g, "THERE IS NOTHING TO STAND ON OUT THERE. YOU COULD ONLY JUMP.")
			return false
		}
	case "STAIRS":
		switch g.at {
		case 25:
			if .Stairs not_in g.is {
				die(g, "YOU FORGET THE MISSING STEP, AND MISS ALL THE OTHERS TOO.")
			} else {descend(g, 26, "THE GLUE HOLDS. YOU ARE DOWN THE STAIRS.")}
			return true
		case 44:
			descend(g, 45, "YOU TAKE THE STAIRS DOWN, IN WOOL.")
			return true
		case 62:
			descend(g, 63, "YOU TAKE THE STAIRS DOWN, TWO AT A TIME.")
			return true
		case 58:
			die(g, "THE ALLIGATOR IS STILL HUNGRY.")
			return true
		}
	case "SLIDE":
		if g.at == 57 {
			descend(g, 58, "WHEE! YOU GO DOWN THE SLIDE, THROUGH THE HOLE IN THE FLOOR.")
			return true
		}
	case "PLANT":
		if g.at == 59 && .Grown not_in g.is {
			say(g, "IT IS A SMALL PLANT. IT WOULD NOT BEAR A CAT.")
			return false
		}
		if g.at == 59 || g.at == 60 {
			go_to(g, 119 - g.at)
			return true
		}
	case "ROPE", "QUICKSAND":
		switch g.at {
		case 17:
			if .Rope_Out in g.is {
				descend(g, 18, "HAND UNDER HAND YOU GO DOWN THE ROPE, AND IN AT THE WINDOW BELOW.")
				return true
			}
		case 61:
			if .Risen in g.is {
				say(g, "YOU SLIDE DOWN THE ROPE, PAST THE ALLIGATOR'S TAIL.")
				go_to(g, 62)
				return true
			}
			say(g, "YOU CANNOT REACH IT FROM HERE.")
			return false
		case 64:
			if noun == "QUICKSAND" && .Across not_in g.is {
				die(g, "IT IS QUICK, AND YOU ARE SLOW.")
				return true
			}
			if .Across not_in g.is {
				say(g, "GO WHERE ON IT? IT LEADS NOWHERE YET.")
				return false
			}
			if .Walker not_in g.is {
				die(g, "YOU DO NOT KNOW HOW TO WALK A TIGHTROPE. THE QUICKSAND SAYS GLUP.")
				return true
			}
			say(g, "*EYES AHEAD, ARMS WIDE, ONE FOOT BEFORE THE OTHER... ACROSS!")
			go_to(g, 65)
			return true
		case 65:
			go_to(g, 64)
			return true
		}
	case "DOBERMAN":
		if g.at == 16 && .Dog_Gone not_in g.is {
			die(g, "THE DOBERMAN HAS NOT BEEN FED TODAY. IT IS NOW.")
			return true
		}
	case "ALLIGATOR":
		if g.at == 58 {
			die(g, "THE ALLIGATOR IS STILL HUNGRY.")
			return true
		}
	case "FIRE":
		if g.at == 41 && .Fire_Out not_in g.is {
			die(g, "YOU GO UP LIKE PAPER.")
			return true
		}
	case "POOL":
		return act(g, "SWIM", "")
	case "ELEVATOR":
		if g.at == 8 {return go(g, .North)}
	case "":
		say(g, "GO WHERE?")
		return false
	}
	say(g, "YOU CANNOT GO THERE.")
	return false
}

take :: proc(g: ^Game, i: Item, s: string) -> bool {
	g.loc[i] = HAND
	say(g, s)
	return true
}

get :: proc(g: ^Game, noun: string) -> bool {
	switch {
	case noun == "":
		say(g, "GET WHAT?")
		return false
	case g.at == 7 && noun == "KEY" && g.loc[.Cabinet_Key] == 0:
		if !has(g, .Broom) {
			say(g, "YOU LEAN OUT, BUT YOUR ARM IS TOO SHORT TO REACH IT.")
			return true
		}
		return take(g, .Cabinet_Key, "*YOU SWEEP THE KEY IN WITH THE BROOM.")
	case g.at == 10 && (noun == "FLASHLIGHT" && .Found_Light not_in g.is || noun == "TAPE" && .Found_Tape not_in g.is) && !(noun == "FLASHLIGHT" ? near(g, .Flashlight) : near(g, .Tape)):
		if .Cabinet not_in g.is {
			say(g, "THE CABINET IS SHUT.")
			return false
		}
		g.is += {noun == "TAPE" ? .Found_Tape : .Found_Light}
		return take(g, noun == "TAPE" ? .Tape : .Flashlight, "*TAKEN, OUT OF THE CABINET.")
	case g.at == 14 && noun == "PIRANHA" && g.loc[.Piranha] == 0 && .Fish_Asleep not_in g.is:
		die(g, "YOU PUT YOUR HAND IN THE AQUARIUM. ONLY FOR A SECOND. IT WAS ENOUGH.")
		return true
	case g.at == 35 && noun == "DOLLAR" && .Robbed not_in g.is:
		if !has(g, .Gun) {
			die(g, "YOU GET TOO CLOSE. HE TURNS ROUND, AND HIS HANDS ARE ROUND YOUR NECK.")
			return true
		}
		g.is += {.Robbed}
		return take(g, .Dollar, "*HE SEES THE GUN AND FREEZES. YOU HELP YOURSELF TO ONE DOLLAR.")
	case g.at == 32 && noun == "STRING" && g.loc[.String] == 0:
		say(g, "THE MACHINE WANTS TO BE PAID.")
		return false
	case noun == "KIDNAPPER" && g.at == 35:
		die(g, "HE IS BIGGER THAN YOU, AND FASTER.")
		return true
	case (noun == "DOBERMAN" && g.at == 16 && .Dog_Gone not_in g.is) || (noun == "ALLIGATOR" && g.at == 58):
		return go_into(g, noun)
	case noun == "WATER":
		if g.at != 58 {
			say(g, g.at == 48 || g.at == 49 ? "THERE IS MORE THAN YOU COULD CARRY." : "THERE IS NONE HERE.")
			return false
		}
		if !has(g, .Cup) || .Water in g.is {
			say(g, .Water in g.is ? "THE CUP IS FULL." : "IT RUNS THROUGH YOUR FINGERS.")
			return false
		}
		g.is += {.Water}
		say(g, "*GLUG, SAYS THE COOLER. THE CUP IS FULL.")
		return true
	case noun == "KEY" && g.at == 63 && g.loc[.Piano_Key] == 0:
		return take(g, .Piano_Key, "*WELL, PIANOS DO HAVE KEYS. ONE OF THESE COMES OFF IN YOUR HAND.")
	case noun == "ROPE" && (g.at == 17 && .Rope_Out in g.is || g.at == 64 && .Staked in g.is):
		say(g, "IT IS TIED FAST, AND BETTER SO.")
		return false
	case noun == "JAR":
		say(g, "WHICH ONE? SOLUTION OR FLUID?")
		return false
	}
	// what lies here comes before what is in your hands
	for l, i in g.loc {
		if l == g.at && THINGS[i].word == noun {
			g.loc[i] = HAND
			say(g, fmt.tprintf("YOU HAVE %s.", name_of(g, i)))
			return true
		}
	}
	if _, ok := find(g, noun); ok {
		say(g, "YOU HAVE IT.")
	} else if fixed(g, noun) {
		say(g, "BE REASONABLE. THAT IS IMPOSSIBLE.")
	} else {say(g, "THERE IS NONE HERE.")}
	return false
}

drop :: proc(g: ^Game, noun: string) -> bool {
	if noun == "WATER" {return act(g, "POUR", "WATER")}
	i, ok := find(g, noun)
	if !ok || !has(g, i) {
		say(g, noun == "" ? "DROP WHAT?" : "YOU ARE NOT CARRYING THAT.")
		return false
	}
	g.loc[i] = g.at
	switch {
	case i == .Pill && g.at == 14:
		g.loc[.Pill] = 0
		g.is += {.Fish_Asleep}
		g.loc[.Piranha] = 14
		say(g, "*YOU DROP THE PILL INTO THE AQUARIUM. ONE BY ONE THE PIRANHA NOD OFF.")
	case i == .Piranha && g.at == 16 && .Dog_Gone not_in g.is:
		g.loc[.Piranha] = 0
		g.is += {.Dog_Gone}
		say(g, "*THE PIRANHA WAKES UP, SEES THE DOBERMAN, AND EATS ALL OF IT. THEN IT DIES OF OVEREATING. THE WAY EAST IS FREE.")
	case i == .Dollar && g.at == 32:
		g.loc[.Dollar] = 0
		g.loc[.String] = HAND
		say(g, "*THE MACHINE SWALLOWS THE DOLLAR AND HANDS YOU A LONG STRING.")
	case:
		say(g, g.at == 9 && i == .Chair ? "THE CHAIR STANDS UNDER THE TRAP DOOR." : "DROPPED.")
	}
	return true
}

open :: proc(g: ^Game, noun: string) -> bool {
	if noun == "UMBRELLA" {
		if !has(g, .Umbrella) || .Open in g.is {
			say(g, .Open in g.is ? "IT IS OPEN." : "WHAT UMBRELLA?")
			return false
		}
		g.is += {.Open}
		say(g, "*IT OPENS WITH A SNAP, AND TUGS AT YOUR ARM.")
		return true
	}
	if noun == "CABINET" || noun == "" && g.at == 10 {
		if g.at != 10 || .Cabinet in g.is {
			say(g, g.at == 10 ? "IT IS OPEN." : "WHAT CABINET?")
			return false
		}
		if !has(g, .Cabinet_Key) {
			say(g, "IT IS LOCKED, AND YOU HAVE NO KEY.")
			return false
		}
		g.is += {.Cabinet}
		say(g, "*THE KEY FITS. THERE ARE A FLASHLIGHT AND ELECTRICAL TAPE IN THE CABINET.")
		return true
	}
	if noun != "DOOR" && noun != "" || !fixed(g, "DOOR") {
		say(g, "YOU CANNOT OPEN THAT.")
		return false
	}
	switch g.at {
	case 55:
		if .Steel in g.is {
			say(g, "IT IS AS OPEN AS IT WILL EVER BE.")
			return false
		}
		if .Hyde not_in g.is {
			say(g, "IT IS STUCK FAST. YOU ARE NOT STRONG ENOUGH TO OPEN IT.")
			return true
		}
		g.is += {.Steel}
		say(g, "*YOU TEAR THE DOOR OPEN WITH ONE HAND, AND GRIN.")
		return true
	case 24, 43, 65:
		f: Flag = g.at == 24 ? .Door7 : g.at == 43 ? .Door5 : .Front
		key: Item = g.at == 24 ? .Crude_Key : g.at == 43 ? .Small_Key : .Piano_Key
		if f in g.is {
			say(g, "IT IS OPEN.")
			return false
		}
		if !has(g, key) {
			say(g, "YOU NEED A KEY.")
			return false
		}
		g.is += {f}
		say(g, g.at == 65 ? "*THE PIANO KEY TURNS IN THE LOCK, ON A HIGH C. THE DOOR IS OPEN!" : "*THE KEY TURNS. THE DOOR IS OPEN.")
		return true
	case 9, 59, 61:
		return go_into(g, "DOOR")
	case 44:
		say(g, "IT IS OPEN.")
		return false
	}
	say(g, "YOU NEED A KEY.")
	return false
}

read :: proc(g: ^Game, noun: string) -> bool {
	switch noun {
	case "GRAFFITI":
		if g.at == 6 {
			say(g, "IT SAYS: WATCH OUT FOR LIVE ONES.")
			return true
		}
		if g.at == 53 {
			say(g, "IT SAYS: DO YOU HAVE A SPLIT PERSONALITY? SO DO I. CURE IT BEFORE YOU LEAVE, OR IT WILL CURE YOU.")
			return true
		}
	case "TV", "SET":
		if g.at == 5 {
			say(g, off(g) ? "THE SCREEN IS DEAD." : "A BULLETIN: 'THE POWER ON THE NINTH FLOOR WILL BE SHUT OFF AT MIDNIGHT.'")
			return true
		}
	case "CLOCK":
		if g.at == 5 {
			say(g, fmt.tprintf("IT IS %s.", clock(g)))
			return true
		}
	case "SIGN":
		if g.at == 32 {
			say(g, "IT SAYS: STRING, $1.00.")
			return true
		}
	}
	i, ok := find(g, noun)
	if !ok {
		say(g, "THERE IS NOTHING LIKE THAT HERE TO READ.")
		return false
	}
	#partial switch i {
	case .Note:
		say(g, "IT SAYS: 'IMPORTANT PROGRAM ON TV.'")
	case .Book:
		g.is += {.Swimmer}
		say(g, "*'HOW TO SWIM.' YOU READ IT FROM COVER TO COVER, MOVING YOUR ARMS.")
	case .Booklet:
		g.is += {.Walker}
		say(g, "*'HOW TO WALK A TIGHTROPE.' IT IS A SMALL BOOK. THERE IS NOT MUCH TO IT, IT SAYS, IF YOU DO NOT LOOK DOWN.")
	case .Solution:
		say(g, "THE LABEL SAYS: ANTIDOTE.")
	case .Fluid:
		say(g, "THE LABEL CANNOT BE READ.")
	case:
		look(g, noun)
		return false
	}
	return true
}

tie :: proc(g: ^Game, verb, noun: string) -> bool {
	if g.at == 11 && (noun == "WIRES" || noun == "" || noun == "TAPE") {
		switch {
		case .Taped in g.is:
			say(g, "THEY ARE TAPED.")
			return false
		case !off(g):
			die(g, "BZZZT! THE WIRES WERE LIVE. YOU ARE NOT.")
		case !has(g, .Tape):
			say(g, "YOU TWIST THEM TOGETHER, BUT THEY FALL APART AGAIN.")
		case:
			g.is += {.Taped}
			say(g, "*THE WIRES ARE TAPED TOGETHER.")
		}
		return true
	}
	if noun == "BALLOON" || noun == "STRING" {
		if has(g, .Balloon) && has(g, .String) && .Full in g.is {
			g.is += {.Tied}
			g.loc[.String] = 0
			say(g, "*THE STRING IS TIED TO THE BALLOON. YOU WIND THE OTHER END ROUND YOUR WRIST. YOUR HEELS LEAVE THE FLOOR.")
			return true
		}
		say(g, .Tied in g.is ? "IT IS TIED." : .Full not_in g.is ? "A LIMP BALLOON IS NOT WORTH A STRING." : "YOU NEED BOTH THE BALLOON AND A STRING IN YOUR HANDS.")
		return false
	}
	if noun == "ROPE" || noun == "" || noun == "DESK" || noun == "STAKE" {
		if g.at == 17 && has(g, .Rope) {
			g.is += {.Rope_Out}
			g.loc[.Rope] = 0
			say(g, "*YOU TIE THE ROPE TO THE DESK AND THROW THE REST OUT OF THE WINDOW.")
			return true
		}
		if g.at == 64 && has(g, .Long_Rope) {
			g.is += {.Staked}
			g.loc[.Long_Rope] = 0
			say(g, "*ONE END IS TIED TO THE STAKE. THE END WITH THE HOOK IS IN YOUR HANDS.")
			return true
		}
	}
	say(g, verb == "TAPE" ? "TAPING THAT WOULD NOT HELP." : "THERE IS NOTHING TO TIE THAT TO, OR NOTHING TO TIE.")
	return false
}

drink :: proc(g: ^Game, noun: string) -> bool {
	switch {
	case noun == "SOLUTION" && has(g, .Solution):
		if .Hyde in g.is {
			g.is -= {.Hyde}
			say(g, "*THE HAIR DROPS FROM THE BACKS OF YOUR HANDS. YOU ARE YOURSELF AGAIN.")
		} else {say(g, "IT TASTES OF LEMON AND OF NOTHING ELSE.")}
		return true
	case noun == "FLUID" && has(g, .Fluid):
		if .Hyde in g.is {
			say(g, "YOU HAVE HAD ENOUGH OF THAT.")
			return false
		}
		g.is += {.Hyde}
		say(g, "!YOUR HANDS GROW HAIR, YOUR BACK BENDS, YOUR TEETH DO SOMETHING THEY SHOULD NOT. YOU ARE VERY STRONG!")
		return true
	case noun == "WATER" && .Water in g.is:
		g.is -= {.Water}
		say(g, "THAT WAS GOOD. NOW THE CUP IS EMPTY.")
		return true
	case noun == "JAR":
		say(g, "WHICH ONE? SOLUTION OR FLUID?")
	case:
		say(g, "YOU HAVE NOTHING LIKE THAT TO DRINK.")
	}
	return false
}

play :: proc(g: ^Game, noun: string) -> bool {
	switch {
	case noun == "FLUTE" && has(g, .Flute) || noun == "" && has(g, .Flute):
		if g.at == 61 && .Risen not_in g.is {
			g.is += {.Risen}
			say(g, "*DOWN IN ITS BASKET THE ROPE LIFTS ITS HEAD, AND RISES UP TO YOU LIKE A SNAKE.")
		} else {say(g, "A PRETTY TUNE.")}
		return true
	case noun == "PIANO" && g.at == 63:
		g.is += {.Loose}
		say(g, g.loc[.Piano_Key] == 0 ? "YOU PLAY BADLY. ONE OF THE KEYS IS LOOSE." : "YOU PLAY BADLY, AND WITH ONE KEY TOO FEW.")
		return true
	}
	say(g, "YOU HAVE NOTHING LIKE THAT TO PLAY.")
	return false
}

jump :: proc(g: ^Game) {
	switch g.at {
	case 34, 36:
		if has(g, .Balloon) && .Tied in g.is {
			descend(g, 43, "THE BALLOON CARRIES YOU GENTLY DOWN ONE FLOOR, AND IN AT A WINDOW.")
			return
		}
		die(g, "YOU LAND LIKE A PANCAKE.")
	case 51:
		if has(g, .Umbrella) && .Open in g.is {
			descend(g, 52, "YOU FLOAT DOWN ONE FLOOR UNDER THE UMBRELLA, WITH YOUR FEET TURNED OUT.")
			return
		}
		die(g, has(g, .Umbrella) ? "THE UMBRELLA WAS NOT OPEN. YOU LAND LIKE A PANCAKE." : "YOU LAND LIKE A PANCAKE.")
	case 7, 17, 33:
		die(g, "OUT OF THE WINDOW YOU GO, AND LAND LIKE A PANCAKE.")
	case 60, 61:
		die(g, "DOWN THROUGH THE TRAP DOOR. YOU LAND LIKE A PANCAKE.")
	case 64:
		die(g, "YOU JUMP HALFWAY ACROSS THE QUICKSAND, WHICH IS NOT ENOUGH.")
	case:
		say(g, "YOU JUMP. NOTHING HAPPENS.")
	}
}

look :: proc(g: ^Game, noun: string) {
	if i, ok := find(g, noun); ok {
		#partial switch i {
		case .Gun:
			say(g, "IT LOOKS FRIGHTENING. THE BULLETS LOOK LIKE CARDBOARD.")
		case .Note, .Book, .Booklet:
			say(g, "THERE IS WRITING IN IT.")
		case .Copper:
			say(g, "YOU COULD CUT ANYTHING FLAT OUT OF THIS, WITH THE RIGHT MACHINE.")
		case .Long_Rope:
			say(g, "IT HAS A HOOK AT ONE END.")
		case .Tank:
			say(g, "HELIUM, FOR PARTIES. HEAVY, FOR SOMETHING SO LIGHT.")
		case:
			say(g, fmt.tprintf("%s. NOTHING MORE TO SEE.", name_of(g, i)))
		}
		return
	}
	switch {
	case noun == "GRAFFITI" || noun == "SIGN" || noun == "TV" || noun == "CLOCK":
		say(g, fixed(g, noun) ? "YOU COULD READ IT." : "THERE IS NONE HERE.")
	case noun == "PLANT" && g.at == 59:
		say(g, .Grown in g.is ? "IT WOULD BEAR AN ELEPHANT NOW." : "NOBODY HAS WATERED IT FOR WEEKS.")
	case noun == "PIANO" && g.at == 63:
		g.is += {.Loose}
		say(g, g.loc[.Piano_Key] == 0 ? "BLACK KEYS, WHITE KEYS. ONE OF THEM IS LOOSE." : "BLACK KEYS, WHITE KEYS, AND A GAP.")
	case noun == "AQUARIUM" && g.at == 14:
		say(g, .Fish_Asleep in g.is ? "THEY SLEEP LIKE BABIES, WITH TEETH." : "THE PIRANHA LOOK BACK. THEY WOULD EAT ANYTHING YOU DROPPED IN.")
	case noun == "MACHINE" && g.at == 19:
		say(g, "IT CUTS KEYS OUT OF SHEET METAL. BRING YOUR OWN METAL.")
	case noun == "BUTTON" && fixed(g, noun):
		say(g, g.at == 9 && .Taped not_in g.is ? "IT IS NOT LIT. THE ELEVATOR HAS NO CURRENT." : "ONE WAY TO FIND OUT WHAT IT DOES.")
	case noun == "DOBERMAN" && g.at == 16:
		say(g, .Dog_Gone in g.is ? "NOT MUCH OF IT." : "IT LOOKS AT YOU AS IF YOU WERE LATE FOR DINNER.")
	case noun == "KIDNAPPER" && g.at == 35:
		say(g, .Robbed in g.is ? "HE WILL REMEMBER YOU." : "HE IS BIG. HE COULD NOT BE TAKEN WITH BARE HANDS.")
	case fixed(g, noun):
		say(g, "NOTHING MORE TO SEE.")
	case:
		say(g, "YOU DO NOT SEE THAT HERE.")
	}
}

// Orders split by "|", from the start, saying nothing.
replay :: proc(g: ^Game, orders: string) {
	start(g)
	s := orders
	for o in strings.split_iterator(&s, "|") {
		if o != "" {order(g, o)}
		strings.builder_reset(&g.out)
	}
}

// Names for what is here but is neither a fixture nor lying about, for the page's buttons.
also :: proc(g: ^Game) -> string {
	switch g.at {
	case 7:
		return g.loc[.Cabinet_Key] == 0 ? "KEY" : ""
	case 10:
		if .Cabinet not_in g.is {return ""}
		l, t := .Found_Light not_in g.is, .Found_Tape not_in g.is
		return l && t ? "FLASHLIGHT,TAPE" : l ? "FLASHLIGHT" : t ? "TAPE" : ""
	case 14:
		return .Fish_Asleep in g.is ? "" : "PIRANHA"
	case 16:
		return .Dog_Gone in g.is ? "" : "DOBERMAN"
	case 17:
		return .Rope_Out in g.is ? "ROPE" : ""
	case 19:
		return g.loc[.Crude_Key] == 0 ? "KEY" : ""
	case 32:
		return g.loc[.String] == 0 ? "STRING" : ""
	case 35:
		return "KIDNAPPER,DOLLAR"
	case 41:
		return .Fire_Out in g.is ? "" : "FIRE"
	case 58:
		return .Water in g.is ? "" : "WATER"
	case 61:
		return "ROPE"
	case 63:
		return .Loose in g.is && g.loc[.Piano_Key] == 0 ? "KEY" : ""
	case 64:
		return .Staked in g.is ? "ROPE" : ""
	case 65:
		return "ROPE"
	}
	return ""
}

// Whether a direction can be seen to lead somewhere, by a hall or by what has been made of the place.
leads :: proc(g: ^Game, d: Dir) -> bool {
	if dark(g) {return false}
	if way(g, d) > 0 {return true}
	#partial switch d {
	case .Down:
		return g.at == 25 && .Stairs in g.is || g.at == 44 || g.at == 62 || g.at == 57 || g.at == 60 || g.at == 17 && .Rope_Out in g.is || g.at == 61 && .Risen in g.is
	case .Up:
		return g.at == 9 && g.loc[.Chair] == 9 || g.at == 59 && .Grown in g.is
	case .East:
		return g.at == 64 && .Across in g.is
	case .West:
		return g.at == 65
	}
	return false
}
