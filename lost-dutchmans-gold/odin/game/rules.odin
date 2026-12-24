package lost_dutchmans_gold

// Lost Dutchman's Gold. After "Lost Dutchman's Gold" by Teri Li (Rider Fantasy Creations; SoftSide, July 1980):
// one or two words at a time, from a miner's shack to a lost mine and back to the saloon with four treasures.
// From the listing: the map and what is hidden where (data.odin), words known by three letters, five things in
// the hands and five in the saddlebags, the mule that follows carrots but not indoors or into the dark, the lantern's
// 50 turns and its one filling, the chamber that may cave in (one turn in nine), and the way out under the shack.
// Changed: all of the text is new. Four claim jumpers in the canyon stand in for the listing's caricature of Apache
// people, and now really bar the way until they are given the whiskey. The snake lies in the tunnel, light or no
// light, so that the pistol has a use; in the dark it rattles once before it bites. The maze, from which the
// listing has no way out at all, lets go of you after a few steps. The story ends when the fourth treasure is in the
// saloon, without asking for SCORE. Nothing is lost for good by riding: the mule only refuses.
// Every order can be taken back: a game is its seed and its orders, and is played again from them.

import "core:fmt"
import "core:strings"

HANDS :: 5
BAGFUL :: 5
OIL :: 50
CAVE_IN :: 9 // one turn in

End :: enum u8 {
	Going,
	Rich,
	Dead,
}

Where :: enum u8 {
	Gone,
	Place,
	Hands,
	Bags,
}

Game :: struct {
	at:                    Place,
	kind:                  [Thing]Where,
	place:                 [Thing]Place,
	hid:                   [Thing]bool,
	led:                   bool, // the mule is with you
	slung:                 bool, // the bags are on the mule
	lit:                   bool,
	oil:                   int,
	filled:                bool,
	door, trap:            bool, // unlocked
	caved:                 bool,
	rattled:               bool,
	heard:                 bool, // the jumpers, from the pass
	steps:                 int, // in the maze
	turns:                 int,
	end:                   End,
	out:                   strings.Builder, // lines; "!" starts a warning, "*" good news
	rng:                   u64,
}

roll :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 20) % u64(n))
}

say :: proc(g: ^Game, s: string) {
	strings.write_string(&g.out, s)
	strings.write_byte(&g.out, '\n')
}

sayf :: proc(g: ^Game, f: string, args: ..any) {
	fmt.sbprintf(&g.out, f, ..args)
	strings.write_byte(&g.out, '\n')
}

start :: proc(g: ^Game, seed: u64) {
	out := g.out
	strings.builder_reset(&out)
	g^ = Game{out = out, rng = seed | 1, at = .Shack, oil = OIL}
	for _ in 0 ..< 5 {roll(g, 2)}
	for t in Thing {
		g.kind[t] = .Place
		g.place[t] = ITEMS[t].place
		g.hid[t] = ITEMS[t].hid != .Open
	}
	g.kind[.None] = .Gone
	g.kind[.Pistol], g.kind[.Carrots] = .Bags, .Bags
	describe(g)
}

destroy :: proc(g: ^Game) {strings.builder_destroy(&g.out)}

// Plays a game again from its orders, parted by "|".
replay :: proc(g: ^Game, seed: u64, orders: string) {
	start(g, seed)
	rest := orders
	for o in strings.split_iterator(&rest, "|") {
		strings.builder_reset(&g.out)
		order(g, o)
	}
}

// ---- what is where ----

has :: proc(g: ^Game, t: Thing) -> bool {return g.kind[t] == .Hands}

bags_near :: proc(g: ^Game) -> bool {return has(g, .Bags) || here(g, .Bags) || g.slung && g.led}

here :: proc(g: ^Game, t: Thing) -> bool {
	if t == .Mule && g.led {return true}
	if t == .Bags && g.slung {return here(g, .Mule)}
	return g.kind[t] == .Place && g.place[t] == g.at && !g.hid[t]
}

near :: proc(g: ^Game, t: Thing) -> bool {
	if t == .None {return false}
	return has(g, t) || here(g, t) || g.kind[t] == .Bags && (bags_near(g) || here(g, .Bags))
}

count :: proc(g: ^Game, w: Where) -> int {
	n := 0
	for t in Thing {if g.kind[t] == w {n += 1}}
	return n
}

dark :: proc(g: ^Game) -> bool {
	if g.at < .Tunnel {return false}
	return !(g.lit && (has(g, .Lantern) || here(g, .Lantern)))
}

stored :: proc(g: ^Game) -> int {
	n := 0
	for t in TREASURES {if g.kind[t] == .Place && g.place[t] == .Saloon && !g.hid[t] {n += 1}}
	return n
}

name :: proc(g: ^Game, t: Thing) -> string {
	if t == .Lantern && g.lit {return "A LANTERN, BURNING"}
	return ITEMS[t].name
}

// The way in this direction, and whether anything in it shows.
leads :: proc(g: ^Game, d: Dir) -> Place {
	return SPOTS[g.at].dirs[d]
}

describe :: proc(g: ^Game) {
	if dark(g) {
		say(g, "!IT IS TOO DARK TO SEE.")
		if g.at == .Tunnel && here(g, .Snake) {
			say(g, "!SOMETHING CLOSE BY RATTLES.")
		}
		return
	}
	sayf(g, "YOU ARE %s", SPOTS[g.at].text)
	if g.at == .Iron_Door {say(g, g.door ? "THE DOOR IS UNLOCKED." : "THE DOOR IS LOCKED.")}
	if g.at == .Chamber && g.caved {say(g, "THE IRON DOOR IS BURIED UNDER ROCK.")}
	if g.at == .Trap_Door {say(g, g.trap ? "IT IS UNLOCKED." : "IT IS LOCKED.")}
	if g.at == .Shack && g.trap {say(g, "THERE IS AN OPEN TRAP DOOR IN THE FLOOR.")}
	b := strings.builder_make(context.temp_allocator)
	for t in Thing {
		if t == .None || !here(g, t) || t == .Mule && g.led || t == .Bags && g.slung {continue}
		if strings.builder_len(b) > 0 {strings.write_string(&b, ", ")}
		strings.write_string(&b, name(g, t))
		if t == .Mule && g.slung {strings.write_string(&b, " WITH THE SADDLEBAGS")}
	}
	if strings.builder_len(b) > 0 {sayf(g, "YOU SEE %s.", strings.to_string(b))}
	if g.led {say(g, g.slung ? "THE MULE IS WITH YOU, WITH THE SADDLEBAGS." : "THE MULE IS WITH YOU.")}
	if g.at == .Defile && here_in(g, .Jumpers, .Canyon) {say(g, "!THERE ARE VOICES UP AHEAD, TO THE NORTH.")}
}

here_in :: proc(g: ^Game, t: Thing, p: Place) -> bool {return g.kind[t] == .Place && g.place[t] == p}

// ---- words ----

Verb :: enum u8 {
	None,
	Go,
	Climb,
	Jump,
	Look,
	Listen,
	Take,
	Drop,
	Put,
	Inventory,
	Dig,
	Lead,
	Ride,
	Give,
	Shoot,
	Unlock,
	Light,
	Douse,
	Fill,
	Drink,
	Eat,
	Follow,
	Break,
	Wait,
	Score,
	Help,
}

WORDS := [?]struct {
	word: string,
	verb: Verb,
}{{"GO", .Go}, {"ENTER", .Go}, {"RUN", .Go}, {"WALK", .Go}, {"CLIMB", .Climb}, {"JUMP", .Jump}, {"LOOK", .Look}, {"EXAMINE", .Look}, {"READ", .Look}, {"SEARCH", .Look}, {"MOVE", .Look}, {"X", .Look}, {"L", .Look}, {"LISTEN", .Listen}, {"TAKE", .Take}, {"GET", .Take}, {"PICK", .Take}, {"CATCH", .Lead}, {"DROP", .Drop}, {"LEAVE", .Drop}, {"PUT", .Put}, {"LOAD", .Put}, {"PACK", .Put}, {"INVENTORY", .Inventory}, {"I", .Inventory}, {"DIG", .Dig}, {"LEAD", .Lead}, {"RIDE", .Ride}, {"GIVE", .Give}, {"FEED", .Give}, {"OFFER", .Give}, {"SHOOT", .Shoot}, {"KILL", .Shoot}, {"UNLOCK", .Unlock}, {"OPEN", .Unlock}, {"LIGHT", .Light}, {"UNLIGHT", .Douse}, {"DOUSE", .Douse}, {"FILL", .Fill}, {"POUR", .Fill}, {"DRINK", .Drink}, {"EAT", .Eat}, {"FOLLOW", .Follow}, {"BREAK", .Break}, {"HIT", .Break}, {"PUSH", .Break}, {"BURN", .Break}, {"WAIT", .Wait}, {"Z", .Wait}, {"SCORE", .Score}, {"HELP", .Help}, {"HINT", .Help}}

// Three letters are enough for a word, as in the listing.
same :: proc(typed, word: string) -> bool {
	if typed == word {return true}
	return len(typed) >= 3 && len(word) >= 3 && typed[:3] == word[:3]
}

direction :: proc(w: string) -> (Dir, bool) {
	names := [Dir]string{.North = "NORTH", .East = "EAST", .South = "SOUTH", .West = "WEST"}
	for d in Dir {if w == names[d][:1] || same(w, names[d]) {return d, true}}
	return .North, false
}

thing :: proc(g: ^Game, w: string) -> Thing {
	found := Thing.None
	for exact in ([2]bool{true, false}) {
		for t in Thing {
			if t == .None {continue}
			hit := exact ? w == ITEMS[t].word : same(w, ITEMS[t].word)
			for a in ITEMS[t].also {hit |= exact ? w == a : same(w, a)}
			if !hit {continue}
			if near(g, t) {return t}
			if found == .None {found = t}
		}
	}
	return found
}

order :: proc(g: ^Game, line: string) {
	if g.end != .Going {return}
	words: [8]string
	n := 0
	rest := strings.to_upper(line, context.temp_allocator)
	for w in strings.fields_iterator(&rest) {
		if w == "THE" || w == "A" || w == "TO" || w == "IN" || w == "AT" || w == "ON" || w == "UP" && n == 1 && words[0] == "PICK" {continue}
		if n < 8 {words[n] = w; n += 1}
	}
	if n == 0 {return}
	verb := Verb.None
	d, is_dir := direction(words[0])
	noun := n > 1 ? words[1] : ""
	for w in WORDS {if words[0] == w.word {verb = w.verb; break}}
	if verb == .None && is_dir {
		verb, noun = .Go, words[0]
	}
	if verb == .None {for w in WORDS {if same(words[0], w.word) {verb = w.verb; break}}}
	if verb == .None {
		// a way or a thing by itself
		for w in SPOTS[g.at].ways {if same(words[0], w.word) {verb, noun = .Go, words[0]}}
		if verb == .None && thing(g, words[0]) != .None {verb, noun = .Look, words[0]}
	}
	if verb == .None {
		sayf(g, "\"%s\" MEANS NOTHING TO YOU.", words[0])
		return
	}
	if verb == .Go || verb == .Climb {d, is_dir = direction(noun)}
	if verb == .Help {
		say(g, dark(g) ? "A LIGHT WOULD HELP." : SPOTS[g.at].hint)
		return
	}
	if verb == .Score {
		sayf(g, "%d OF 4 TREASURES ARE IN THE SALOON, AFTER %d TURNS.", stored(g), g.turns)
		return
	}
	g.turns += 1
	was := g.at
	was_dark := dark(g)
	do_it(g, verb, noun, d, is_dir, n > 2 ? words[2] : "")
	if g.end == .Going {after(g, was, was_dark)}
}

after :: proc(g: ^Game, was: Place, was_dark: bool) {
	if g.lit {
		g.oil -= 1
		if g.oil == 0 {
			g.lit = false
			say(g, "!THE LANTERN GOES OUT. IT IS DRY.")
		} else if g.oil == 10 {say(g, "!THE LANTERN BURNS LOW.")}
	}
	if g.at == .Tunnel && was == .Tunnel && was_dark && dark(g) && here(g, .Snake) {
		die(g, "THE RATTLING STOPS, WHICH IS WORSE. THE SNAKE BITES.")
		return
	}
	if g.at == .Chamber && !g.caved && roll(g, CAVE_IN) == 0 {
		g.caved = true
		say(g, "!THE TIMBERS GIVE WAY. ROCK COMES DOWN AND BURIES THE IRON DOOR. YOU WILL HAVE TO FIND ANOTHER WAY OUT.")
	}
	if stored(g) == 4 {
		g.end = .Rich
		sayf(g, "*FOUR TREASURES ON THE BAR OF A SALOON WITH NOBODY IN IT. YOU BUY YOURSELF A DRINK. IT TOOK %d TURNS.", g.turns)
	}
}

die :: proc(g: ^Game, how: string) {
	sayf(g, "!%s YOU ARE DEAD.", how)
	g.end = .Dead
}

enter :: proc(g: ^Game, to: Place) {
	if g.led && (to == .Shack || to == .Saloon || to >= .Tunnel) {
		g.led = false
		g.place[.Mule] = g.at
		say(g, "THE MULE WILL NOT GO IN THERE. IT WAITS HERE.")
	}
	g.at = to
	describe(g)
}

go :: proc(g: ^Game, to: Place) {
	if g.at == .Tunnel && to == .Iron_Door && here(g, .Snake) {
		say(g, dark(g) ? "!NOT IN THE DARK, WITH THAT RATTLING." : "!NOT PAST THAT SNAKE.")
		return
	}
	if g.at == .Iron_Door && to == .Chamber && !g.door {
		say(g, "THE IRON DOOR IS LOCKED.")
		return
	}
	if g.caved && (g.at == .Chamber && to == .Iron_Door || g.at == .Iron_Door && to == .Chamber) {
		say(g, "THE DOOR IS BURIED UNDER ROCK.")
		return
	}
	if g.at == .Trap_Door && to == .Shack && !g.trap {
		say(g, "THE TRAP DOOR IS LOCKED.")
		return
	}
	if g.at == .Pit && to == .Shaft {
		say(g, "HAND UNDER HAND, AND THE LAST TEN FEET ALL AT ONCE. YOU WILL NOT GET UP AGAIN THAT WAY.")
	}
	if g.at == .Maze {
		g.steps += 1
		if g.steps > 2 && roll(g, 3) == 0 || g.steps > 6 {
			g.steps = 0
			enter(g, .Chamber)
			return
		}
	}
	enter(g, to)
}

do_it :: proc(g: ^Game, verb: Verb, noun: string, d: Dir, is_dir: bool, second: string) {
	t := noun == "" ? Thing.None : thing(g, noun)
	blind := dark(g)
	need :: proc(g: ^Game, t: Thing, noun: string) -> bool {
		if noun == "" {
			say(g, "WHAT, THOUGH?")
			return false
		}
		if t == .None || !near(g, t) {
			sayf(g, "THERE IS NO %s HERE.", noun)
			return false
		}
		return true
	}
	switch verb {
	case .None, .Help, .Score:
	case .Go, .Climb:
		if is_dir {
			if to := leads(g, d); to != .Nowhere {go(g, to)} else {say(g, "YOU CANNOT GO THAT WAY.")}
			return
		}
		if g.at == .Shack && g.trap && (same(noun, "TRAPDOOR") || noun == "DOWN") {
			enter(g, .Trap_Door)
			return
		}
		if g.at == .Pit && (noun == "" && verb == .Climb || noun == "DOWN") {
			go(g, .Shaft)
			return
		}
		if g.at == .Shaft && verb == .Climb {
			say(g, "TOO SLIPPERY.")
			return
		}
		if g.at == .Trap_Door && noun == "" {
			go(g, g.trap ? .Shack : .Ladder)
			return
		}
		if g.at == .Ladder && verb == .Climb {
			go(g, .Trap_Door)
			return
		}
		for w in SPOTS[g.at].ways {
			if noun != "" && same(noun, w.word) {
				go(g, w.to)
				return
			}
		}
		if noun == "" {say(g, "WHICH WAY?")} else if t == .Mule {do_it(g, .Ride, noun, d, false, "")} else {sayf(g, "YOU CANNOT GO TO %s FROM HERE.", noun)}
	case .Jump:
		if g.at == .Pit {die(g, "IT IS A HUNDRED FEET DOWN, AND THE LAST OF THEM IS ROCK.")} else {say(g, "YOU JUMP. NOTHING ELSE DOES.")}
	case .Look:
		if noun == "" {
			describe(g)
			return
		}
		if blind {
			say(g, "IT IS TOO DARK TO SEE.")
			return
		}
		if t == .None || !near(g, t) {
			for w in SPOTS[g.at].ways {
				if same(noun, w.word) {
					say(g, "NOTHING OUT OF THE ORDINARY. YOU COULD GO THERE.")
					return
				}
			}
			need(g, t, noun)
			return
		}
		if t == .Lantern {
			sayf(g, "%s OIL FOR %d MORE TURNS.", g.lit ? "IT IS BURNING." : "IT IS OUT.", g.oil)
		} else if t == .Bags {
			sayf(g, "%s", ITEMS[t].look)
			contents(g)
		} else {say(g, ITEMS[t].look)}
		for u in Thing {
			if g.hid[u] && ITEMS[u].hid == .Under && ITEMS[u].by == t && g.place[u] == ITEMS[u].place {
				g.hid[u] = false
				g.place[u] = g.at
				sayf(g, "*THERE IS SOMETHING THERE: %s.", ITEMS[u].name)
			}
		}
	case .Listen:
		#partial switch g.at {
		case .Defile:
			say(g, here_in(g, .Jumpers, .Canyon) ? "MEN'S VOICES, TO THE NORTH. ONE OF THEM IS THIRSTY AND SAYS SO." : "WIND.")
		case .Chamber:
			say(g, "WOOD, COMPLAINING.")
		case .Tunnel:
			say(g, here(g, .Snake) ? "A DRY RATTLE." : "WATER, SOMEWHERE BELOW.")
		case .Saloon:
			say(g, "NO PIANO.")
		case:
			say(g, g.at >= .Tunnel ? "WATER, SOMEWHERE BELOW." : "WIND.")
		}
	case .Take:
		if same(noun, "ALL") || same(noun, "EVERYTHING") {
			say(g, "ONE THING AT A TIME.")
			return
		}
		if blind && !(t != .None && has(g, t)) {
			say(g, "YOU FEEL ABOUT IN THE DARK AND FIND NOTHING.")
			return
		}
		if !need(g, t, noun) {return}
		if t == .Mule {
			do_it(g, .Lead, noun, d, false, "")
			return
		}
		if has(g, t) {
			say(g, "YOU HAVE IT ALREADY.")
			return
		}
		if t == .Jumpers || t == .Snake {
			say(g, "YOU THINK BETTER OF IT.")
			return
		}
		if !ITEMS[t].take {
			say(g, "IT STAYS WHERE IT IS.")
			return
		}
		if count(g, .Hands) >= HANDS {
			say(g, "YOUR HANDS ARE FULL. SOMETHING COULD GO IN THE SADDLEBAGS.")
			return
		}
		if t == .Bags {g.slung = false}
		g.kind[t] = .Hands
		say(g, "TAKEN.")
		for u in Thing {
			if g.hid[u] && ITEMS[u].hid == .Under && ITEMS[u].by == t && g.place[u] == g.at {
				g.hid[u] = false
				sayf(g, "*THERE WAS SOMETHING THERE: %s.", ITEMS[u].name)
			}
		}
	case .Drop:
		if t == .Mule && g.led {
			g.led = false
			g.place[.Mule] = g.at
			say(g, "YOU LET GO OF THE MULE. IT STAYS WHERE IT IS, AS IT WOULD HAVE ANYWAY.")
			return
		}
		if !need(g, t, noun) {return}
		if !has(g, t) {
			say(g, "YOU ARE NOT HOLDING THAT.")
			return
		}
		g.kind[t], g.place[t] = .Place, g.at
		say(g, "DROPPED.")
	case .Put:
		if !need(g, t, noun) {return}
		if t == .Bags || t == .Mule {
			if !here(g, .Mule) {
				say(g, "THE SADDLEBAGS GO ON A MULE, AND THERE IS NONE HERE.")
			} else if g.slung {
				say(g, "THE MULE HAS THEM ALREADY.")
			} else if !near(g, .Bags) {
				say(g, "THE SADDLEBAGS ARE NOT HERE.")
			} else {
				g.slung = true
				g.kind[.Bags] = .Place
				g.place[.Bags] = g.at
				say(g, "THE MULE TAKES THE SADDLEBAGS WITH A SIGH.")
			}
			return
		}
		if !has(g, t) {
			say(g, "YOU ARE NOT HOLDING THAT.")
			return
		}
		if t == .Shovel || t == .Rifle {
			say(g, "IT IS TOO LONG FOR THE SADDLEBAGS.")
			return
		}
		if !bags_near(g) {
			say(g, "THE SADDLEBAGS ARE NOT HERE.")
			return
		}
		if count(g, .Bags) >= BAGFUL {
			say(g, "THE SADDLEBAGS ARE FULL.")
			return
		}
		if t == .Lantern && g.lit {
			say(g, "NOT WHILE IT BURNS.")
			return
		}
		g.kind[t] = .Bags
		say(g, "INTO THE SADDLEBAGS.")
	case .Inventory:
		b := strings.builder_make(context.temp_allocator)
		for u in Thing {
			if !has(g, u) {continue}
			if strings.builder_len(b) > 0 {strings.write_string(&b, ", ")}
			strings.write_string(&b, name(g, u))
		}
		sayf(g, "YOU ARE HOLDING %s.", strings.builder_len(b) > 0 ? strings.to_string(b) : "NOTHING")
		if bags_near(g) {contents(g)}
	case .Dig:
		if !has(g, .Shovel) {
			say(g, "WITH YOUR HANDS? A SHOVEL WOULD BE BETTER.")
			return
		}
		if blind {
			say(g, "YOU CANNOT SEE WHAT YOU WOULD BE DIGGING.")
			return
		}
		if g.at == .Canyon && here(g, .Jumpers) {
			say(g, "NOT WITH THEM WATCHING.")
			return
		}
		for u in Thing {
			if g.hid[u] && ITEMS[u].hid == .Buried && ITEMS[u].place == g.at {
				g.hid[u] = false
				sayf(g, "*THE SHOVEL STRIKES SOMETHING. %s!", ITEMS[u].name)
				return
			}
		}
		say(g, g.at == .Saloon || g.at == .Shack ? "THROUGH THE FLOORBOARDS? NO." : "A HOLE. NOTHING IN IT BUT MORE HOLE.")
	case .Lead:
		if noun != "" && t != .Mule {
			say(g, "ONLY THE MULE CAN BE LED.")
			return
		}
		if !here(g, .Mule) {
			say(g, "THE MULE IS NOT HERE.")
			return
		}
		if g.led {
			say(g, "IT IS FOLLOWING YOU ALREADY.")
			return
		}
		if !has(g, .Carrots) {
			say(g, "IT LOOKS AT YOUR EMPTY HAND, THEN AT THE HORIZON. IT WANTS CARROTS.")
			return
		}
		g.led = true
		say(g, "THE MULE SEES THE CARROTS AND DISCOVERS THAT IT WAS GOING YOUR WAY.")
	case .Ride:
		say(g, here(g, .Mule) ? "THE MULE SITS DOWN UNTIL YOU GET OFF." : "ON WHAT?")
	case .Give:
		if !need(g, t, noun) {return}
		if !has(g, t) {
			say(g, "YOU ARE NOT HOLDING THAT.")
			return
		}
		if here(g, .Jumpers) {
			if t == .Whiskey {
				g.kind[.Whiskey] = .Gone
				g.kind[.Jumpers] = .Gone
				say(g, "*THEY PASS THE BOTTLES ROUND. BY THE SECOND ROUND THE GOLD IS IN MEXICO, AND THEY SET OFF TO FIND IT.")
			} else {say(g, "THEY LOOK AT IT AND SHAKE THEIR HEADS. IT IS NOT A DRINK.")}
			return
		}
		if here(g, .Mule) {
			say(g, t == .Carrots ? "ONE CARROT. IT WILL REMEMBER YOU KINDLY, AND THERE ARE MORE." : "THE MULE IS NOT INTERESTED.")
			return
		}
		say(g, "THERE IS NOBODY TO GIVE IT TO.")
	case .Shoot:
		if !has(g, .Pistol) && !(has(g, .Rifle) && (has(g, .Bullets) || g.kind[.Bullets] == .Bags && bags_near(g))) {
			say(g, has(g, .Rifle) ? "THE RIFLE IS EMPTY." : "WITH WHAT?")
			return
		}
		if t == .Snake && here(g, .Snake) {
			if blind {
				say(g, "THE FLASH SHOWS YOU HOW CLOSE IT IS. YOU MISSED.")
				return
			}
			g.kind[.Snake] = .Gone
			say(g, "*THE SHOT RINGS THROUGH THE WHOLE MOUNTAIN. THE SNAKE POURS ITSELF INTO A CRACK AND IS GONE.")
		} else if t == .Jumpers && here(g, .Jumpers) {
			die(g, "ONE OF YOU AND FOUR OF THEM. THE SUM IS SOON DONE.")
		} else if t == .Mule && here(g, .Mule) {
			say(g, "YOU COULD NOT. IT KNOWS THAT.")
		} else {say(g, "A LOUD NOISE, AND NOTHING THE BETTER FOR IT.")}
	case .Unlock:
		if t == .Bags && near(g, .Bags) || same(noun, "SACK") || same(noun, "CRATES") {
			do_it(g, .Look, noun, d, false, "")
			return
		}
		if g.at != .Iron_Door && g.at != .Trap_Door {
			say(g, g.at == .Chamber && g.caved ? "IT IS BURIED." : "THERE IS NOTHING LOCKED HERE.")
			return
		}
		open := g.at == .Iron_Door ? &g.door : &g.trap
		if open^ {
			say(g, "IT IS UNLOCKED ALREADY.")
		} else if !has(g, .Keys) {
			say(g, "IT IS LOCKED, AND YOU ARE NOT HOLDING A KEY.")
		} else {
			open^ = true
			say(g, "*THE KEY TURNS. IT IS UNLOCKED.")
		}
	case .Light:
		if noun != "" && t != .Lantern && t != .Matches {
			say(g, "BETTER NOT.")
			return
		}
		if !has(g, .Lantern) {
			say(g, "YOU ARE NOT HOLDING A LANTERN.")
		} else if g.lit {
			say(g, "IT IS BURNING ALREADY.")
		} else if !has(g, .Matches) {
			say(g, "YOU ARE NOT HOLDING A MATCH.")
		} else if g.oil <= 0 {
			say(g, "IT IS DRY.")
		} else {
			g.lit = true
			say(g, "THE LANTERN BURNS.")
			if g.at >= .Tunnel {describe(g)}
		}
	case .Douse:
		say(g, g.lit && near(g, .Lantern) ? "YOU TURN THE LANTERN DOWN UNTIL IT IS OUT." : "NOTHING IS BURNING.")
		if near(g, .Lantern) {g.lit = false}
	case .Fill:
		if !has(g, .Lantern) || !has(g, .Jar) {
			say(g, "YOU WOULD NEED THE LANTERN AND SOMETHING TO FILL IT WITH, BOTH IN HAND.")
			return
		}
		g.oil += OIL
		g.kind[.Jar] = .Gone
		sayf(g, "EVERY DROP. THE LANTERN IS GOOD FOR %d TURNS.", g.oil)
	case .Drink:
		if t == .Jar && near(g, .Jar) {
			die(g, "IT WAS KEROSENE. IT SAID SO, IN ITS WAY.")
		} else if t == .Whiskey && near(g, .Whiskey) {
			say(g, "IT DOES NOTHING FOR YOUR COUGH. YOU PUT THE CORK BACK WHILE YOU CAN STILL FIND IT.")
			if g.lit {g.oil = max(g.oil - 10, 1)}
		} else {say(g, "THERE IS NOTHING HERE TO DRINK.")}
	case .Eat:
		say(g, t == .Carrots && near(g, .Carrots) ? "NOT BAD. YOU LEAVE SOME FOR THE MULE." : "YOU ARE NOT THAT HUNGRY YET.")
	case .Follow:
		if g.at == .Foothills || g.at == .Canyon {
			if !has(g, .Map) {
				say(g, "FOLLOW WHAT? THERE IS NOTHING TO GO BY.")
			} else if here(g, .Jumpers) {
				say(g, "!THE FOUR MEN GET UP AND STAND IN FRONT OF THE BOULDERS. \"NICE MAP,\" SAYS ONE.")
			} else {go(g, g.at == .Foothills ? .Needle : .Mine_Mouth)}
			return
		}
		say(g, has(g, .Map) ? "THE MAP HAS NOTHING TO SAY ABOUT THIS PLACE." : "FOLLOW WHAT?")
	case .Break:
		say(g, "THAT WOULD NOT HELP, THOUGH IT MIGHT FEEL GOOD.")
	case .Wait:
		say(g, "TIME PASSES. IT HAS PRACTICE HERE.")
	}
}

contents :: proc(g: ^Game) {
	b := strings.builder_make(context.temp_allocator)
	for u in Thing {
		if g.kind[u] != .Bags {continue}
		if strings.builder_len(b) > 0 {strings.write_string(&b, ", ")}
		strings.write_string(&b, name(g, u))
	}
	sayf(g, "IN THE SADDLEBAGS: %s.", strings.builder_len(b) > 0 ? strings.to_string(b) : "NOTHING")
}
