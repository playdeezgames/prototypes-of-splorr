package dr_livingston

// Dr. Livingston, in search of. After "Dr. Livingston, In Search Of..." by Carl and Karen Russell and Ralph and Becky
// Fullerton (SoftSide, September 1980): one or two words at a time, from a bedroom into a dream of Africa and home
// again with the doctor and whatever else can be carried.
// From the listing: the map (data.odin), the trails that are there one visit and gone the next, what each thing is
// worth at home and what each trick earns (215 in all, and up to 35 more for being quick), five things to carry, the
// word in the book and the word on the note, the mouse and the leopard, the cane whittled to a flute in 17 turns, the
// viper and the dog, the two trades, the leap of thirty feet, and the only right way to greet the doctor.
// Changed: all of the text is new. The listing's Africans throw spears, wear bones and boil explorers; these keep a
// library, a goldsmith and a shop, and ask that spears be left at the gate. The spear falls from the sky. Without boots
// the dream sends you back to bed instead of killing you. The magic word leaves the doctor at the cave instead of
// losing him anywhere on the map. There is no second life, as every order can be taken back: a game is its seed and
// its orders, and is played again from them. LOOK, INVENTORY, SCORE and HELP cost no turn.

import "core:fmt"
import "core:strings"

HANDS :: 5
ALL :: 215
WHITTLE :: 17
WARN :: 5
PATIENCE :: 8

End :: enum u8 {
	Going,
	Home,
	Dead,
}

Where :: enum u8 {
	Gone,
	Place,
	Hands,
}

Game :: struct {
	at:       Place,
	kind:     [Thing]Where,
	place:    [Thing]Place,
	abed:     bool,
	closet:   bool,
	booted:   bool,
	charmed:  bool,
	paid:     bool, // the trader, for the chain
	greeted:  bool, // the doctor has been taken, once
	asked:    bool, // and waits for the words
	dared:    bool, // at the quicksand
	flute:    bool,
	whittled: int,
	spear:    bool, // has fallen
	drift:    bool, // known words
	swami:    bool,
	lingered: int, // turns near something that bites
	earned:   int,
	turns:    int,
	end:      End,
	out:      strings.Builder, // lines; "!" starts a warning, "*" good news
	rng:      u64,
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
	g^ = Game{out = out, rng = seed | 1, at = .Bedroom}
	for _ in 0 ..< 5 {roll(g, 2)}
	for t in Thing {
		g.place[t] = ITEMS[t].place
		g.kind[t] = g.place[t] == .Nowhere ? .Gone : .Place
	}
	// the leopard lies between the foot of the cliff and the cave, and is at both
	g.kind[.Leopard], g.place[.Leopard] = .Place, .Cliff_Foot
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

here :: proc(g: ^Game, t: Thing) -> bool {
	if g.kind[t] != .Place {return false}
	if t == .Leopard {return g.at == .Cliff_Foot || g.at == .Cave}
	if (t == .Knapsack || t == .Boots) && !g.closet && g.at == .Bedroom {return false}
	return g.place[t] == g.at
}

near :: proc(g: ^Game, t: Thing) -> bool {return t != .None && (has(g, t) || here(g, t))}

held :: proc(g: ^Game) -> int {
	n := 0
	for t in Thing {if has(g, t) {n += 1}}
	return n
}

score :: proc(g: ^Game) -> int {
	n := g.earned
	for t in Thing {if g.kind[t] == .Place && g.place[t] == .Bedroom {n += ITEMS[t].worth}}
	return n
}

// What the turns are worth, once everything is done.
haste :: proc(turns: int) -> int {
	switch {
	case turns < 130:
		return 35
	case turns < 160:
		return 25
	case turns < 190:
		return 15
	}
	return 0
}

rank :: proc(turns: int) -> string {
	switch {
	case turns < 130:
		return "A MASTER EXPLORER"
	case turns < 160:
		return "A SKILLED EXPLORER"
	case turns < 190:
		return "A TALENTED EXPLORER"
	}
	return "AN EXPLORER"
}

name :: proc(g: ^Game, t: Thing) -> string {
	if t == .Cane && g.flute {return "A CHARMING LITTLE FLUTE"}
	if t == .Viper && g.charmed {return "A DROWSY VIPER"}
	return ITEMS[t].name
}

word_of :: proc(g: ^Game, t: Thing) -> string {return t == .Cane && g.flute ? "FLUTE" : ITEMS[t].word}

describe :: proc(g: ^Game) {
	if g.at == .Bedroom && g.abed {
		say(g, "YOU ARE IN BED, WARM TO THE CHIN. THE NIGHTSTAND IS IN REACH AND THE CLOSET IS NOT.")
	} else {
		say(g, SPOTS[g.at].text)
		if g.at == .Bedroom {say(g, g.closet ? "THE CLOSET IS OPEN." : "THE CLOSET IS SHUT.")}
	}
	b := strings.builder_make(context.temp_allocator)
	for t in Thing {
		if t == .None || !here(g, t) {continue}
		if strings.builder_len(b) > 0 {strings.write_string(&b, ", ")}
		strings.write_string(&b, name(g, t))
	}
	if strings.builder_len(b) > 0 {sayf(g, "YOU SEE %s.", strings.to_string(b))}
	if g.at == .Village && g.kind[.Beans] != .Gone {say(g, "A GOLDSMITH LOOKS UP FROM A TINY ANVIL AND YAWNS.")}
}

// ---- words ----

Verb :: enum u8 {
	None,
	Go,
	Look,
	Listen,
	Take,
	Drop,
	Inventory,
	Open,
	Close,
	Read,
	Give,
	Throw,
	Charm,
	Jump,
	Drift,
	Swami,
	Presume,
	Row,
	Whittle,
	Eat,
	Kill,
	Wait,
	Score,
	Help,
}

WORDS := [?]struct {
	word: string,
	verb: Verb,
}{{"GO", .Go}, {"ENTER", .Go}, {"WALK", .Go}, {"RUN", .Go}, {"CLIMB", .Go}, {"EXIT", .Go}, {"LEAVE", .Go}, {"LIE", .Go}, {"LOOK", .Look}, {"EXAMINE", .Look}, {"X", .Look}, {"L", .Look}, {"LISTEN", .Listen}, {"TAKE", .Take}, {"GET", .Take}, {"PICK", .Take}, {"CATCH", .Take}, {"WEAR", .Take}, {"DROP", .Drop}, {"FREE", .Drop}, {"RELEASE", .Drop}, {"PUT", .Drop}, {"INVENTORY", .Inventory}, {"I", .Inventory}, {"OPEN", .Open}, {"CLOSE", .Close}, {"SHUT", .Close}, {"READ", .Read}, {"GIVE", .Give}, {"TRADE", .Give}, {"OFFER", .Give}, {"FEED", .Give}, {"THROW", .Throw}, {"CHARM", .Charm}, {"PLAY", .Charm}, {"JUMP", .Jump}, {"LEAP", .Jump}, {"DRIFT", .Drift}, {"SLEEP", .Drift}, {"SWAMI", .Swami}, {"PRESUME", .Presume}, {"GREET", .Presume}, {"ROW", .Row}, {"WHITTLE", .Whittle}, {"CARVE", .Whittle}, {"EAT", .Eat}, {"KILL", .Kill}, {"HIT", .Kill}, {"STAB", .Kill}, {"WAIT", .Wait}, {"Z", .Wait}, {"SCORE", .Score}, {"HELP", .Help}, {"HINT", .Help}}

// Four letters are enough for a word.
same :: proc(typed, word: string) -> bool {
	if typed == word {return true}
	return len(typed) >= 4 && len(word) >= 4 && typed[:4] == word[:4]
}

direction :: proc(w: string) -> (Dir, bool) {
	names := [Dir]string{.North = "NORTH", .East = "EAST", .South = "SOUTH", .West = "WEST", .Up = "UP", .Down = "DOWN"}
	for d in Dir {if w == names[d][:1] || same(w, names[d]) {return d, true}}
	return .North, false
}

thing :: proc(g: ^Game, w: string) -> Thing {
	found := Thing.None
	for t in Thing {
		if t == .None {continue}
		hit := same(w, ITEMS[t].word)
		for a in ITEMS[t].also {hit |= same(w, a)}
		if !hit {continue}
		if near(g, t) {return t}
		if found == .None {found = t}
	}
	return found
}

order :: proc(g: ^Game, line: string) {
	if g.end != .Going {return}
	words: [8]string
	n := 0
	rest := strings.to_upper(line, context.temp_allocator)
	for w in strings.fields_iterator(&rest) {
		if w == "THE" || w == "A" || w == "TO" || w == "IN" || w == "AT" || w == "ON" || w == "MY" || w == "UP" && n == 1 && words[0] == "PICK" {continue}
		if n < 8 {words[n] = w; n += 1}
	}
	if n == 0 {return}
	if n > 1 && words[0] == "I" {
		words[0], words[1] = words[1], ""
		n -= 1
	}
	verb := Verb.None
	noun := n > 1 ? words[1] : ""
	for w in WORDS {if words[0] == w.word {verb = w.verb; break}}
	if verb == .None {for w in SPOTS[g.at].ways {if words[0] == w.word {verb, noun = .Go, words[0]}}}
	if verb == .None {for w in WORDS {if same(words[0], w.word) {verb = w.verb; break}}}
	if _, is_dir := direction(words[0]); verb == .None && is_dir {verb, noun = .Go, words[0]}
	if verb == .None {
		// a way, a sign or a thing by itself
		for w in SPOTS[g.at].ways {if same(words[0], w.word) {verb, noun = .Go, words[0]}}
		if verb == .None && (words[0] == "SIGN" || thing(g, words[0]) != .None) {verb, noun = .Look, words[0]}
	}
	#partial switch verb {
	case .None:
		sayf(g, "\"%s\" MEANS NOTHING TO YOU.", words[0])
		return
	case .Help:
		say(g, SPOTS[g.at].hint)
		return
	case .Score:
		sayf(g, "%d POINTS OF %d, AFTER %d TURNS.", score(g), ALL, g.turns)
		return
	case .Look:
		look(g, noun)
		return
	case .Inventory:
		b := strings.builder_make(context.temp_allocator)
		for u in Thing {
			if !has(g, u) {continue}
			if strings.builder_len(b) > 0 {strings.write_string(&b, ", ")}
			strings.write_string(&b, name(g, u))
		}
		sayf(g, "YOU HAVE %s.%s", strings.builder_len(b) > 0 ? strings.to_string(b) : "NOTHING", g.booted ? " YOU ARE WEARING THE BOOTS." : "")
		return
	}
	g.turns += 1
	was, dared := g.at, g.dared
	do_it(g, verb, noun)
	if dared {g.dared = false}
	if g.end == .Going {after(g, was)}
}

danger :: proc(g: ^Game) -> Thing {
	#partial switch g.at {
	case .Tree:
		if here(g, .Viper) && !g.charmed {return .Viper}
	case .Deep:
		if here(g, .Dog) {return .Dog}
	case .Marsh:
		if here(g, .Alligator) {return .Alligator}
	}
	return .None
}

after :: proc(g: ^Game, was: Place) {
	if !g.spear && g.turns > 20 && g.at > .Shore && g.at != .Tree && g.at != .Hut && g.at != .Village && g.at != .Ujiji {
		g.spear = true
		g.kind[.Spear], g.place[.Spear] = .Place, g.at
		say(g, "A LONG SPEAR FALLS OUT OF THE SKY AND STANDS IN THE GROUND BESIDE YOU. IT IS THAT KIND OF DREAM.")
	}
	if has(g, .Cane) && !g.flute {
		g.whittled += 1
		if g.whittled >= WHITTLE {
			g.flute = true
			g.earned += 5
			say(g, "*YOU HAVE WHITTLED AS YOU WALKED, AND THE SUGAR CANE IS NOW A CHARMING LITTLE FLUTE.")
		}
	}
	if t := danger(g); t != .None {
		g.lingered = was == g.at ? g.lingered + 1 : 1
		if g.lingered >= PATIENCE {
			#partial switch t {
			case .Viper:
				say(g, "!THE VIPER HAS HAD ENOUGH OF YOUR COMPANY, AND BITES.")
			case .Dog:
				say(g, "!THE WILD DOG STOPS GROWLING, WHICH IS WORSE. IT SPRINGS.")
			case:
				say(g, "!THE REEDS PART. THE ALLIGATOR HAS WAITED A LONG TIME FOR SUPPER.")
			}
			say(g, "!ANOTHER EXPLORER WAKES UP SHOUTING, AND THE DREAM IS OVER.")
			g.end = .Dead
			return
		} else if g.lingered >= WARN {sayf(g, "!%s IS LOSING PATIENCE. BETTER LEAVE, AND SOON.", t == .Viper ? "THE VIPER" : t == .Dog ? "THE WILD DOG" : "THE ALLIGATOR")}
	} else {
		g.lingered = 0
		if g.at == .Cavern && !g.swami && was == .Cavern && roll(g, 3) == 0 {
			g.swami = true
			say(g, "*A VOICE ECHOES FROM SOMEWHERE NEAR THE MOUTH OF THE CAVE: \"S W A M I . . .\"")
		}
	}
	if score(g) >= ALL {
		g.end = .Home
		sayf(g, "*THE CLOCK SAYS THAT YOU HAVE BEEN ASLEEP FOR TEN MINUTES. THE DOCTOR ASKS WHETHER THERE IS TEA. EVERYTHING IS HOME, IN %d TURNS: %d POINTS OF %d.", g.turns, ALL + haste(g.turns), ALL + 35)
	}
}

look :: proc(g: ^Game, noun: string) {
	if noun == "" {
		describe(g)
		return
	}
	if noun == "SIGN" {
		if s := SPOTS[g.at].sign; s != "" {sayf(g, "IT SAYS: %s", s)} else {say(g, "THERE IS NO SIGN HERE, OF ANYTHING.")}
		return
	}
	for w in SPOTS[g.at].ways {
		if same(noun, w.word) {
			say(g, same(noun, "CLOSET") ? g.closet ? "IT IS OPEN." : "IT IS SHUT. YOU COULD OPEN IT." : "YOU COULD GO THERE.")
			return
		}
	}
	t := thing(g, noun)
	if !near(g, t) {
		sayf(g, "THERE IS NO %s HERE.", noun)
		return
	}
	switch {
	case t == .Cane && g.flute:
		say(g, "IT PLAYS THREE NOTES, AND ALL OF THEM ARE SOOTHING.")
	case t == .Viper && g.charmed:
		say(g, "IT IS HUMMING. IT WOULD LET YOU PICK IT UP.")
	case t == .Chain && !g.paid:
		say(g, "SOLID SILVER, AND NOT FREE. THE TRADER HAS NOT HAD LUNCH.")
	case:
		say(g, ITEMS[t].look)
	}
}

earn :: proc(g: ^Game, n: int, s: string) {
	g.earned += n
	sayf(g, "*%s", s)
}

enter :: proc(g: ^Game, to: Place) {
	g.at = to
	g.asked = false
	describe(g)
}

go :: proc(g: ^Game, d: Dir) {
	if g.at == .Bedroom {
		if g.abed && d == .Up {
			g.abed = false
			describe(g)
		} else {say(g, "THE HALLWAY LEADS TO THE KITCHEN, AND THERE ARE NO EXPLORERS IN THE KITCHEN.")}
		return
	}
	to := SPOTS[g.at].dirs[d]
	if to == .Nowhere {
		say(g, "YOU CANNOT GO THAT WAY.")
		return
	}
	if here(g, .Leopard) && (to == .Cave || to == .Cliff_Foot) {
		say(g, "!A LEOPARD LIES ACROSS THE PATH, AND DOES NOT SHARE IT.")
		return
	}
	if g.at == .Sands && to == .Far_Sands || g.at == .Far_Sands && to == .Sands {
		say(g, "!THAT WAY IS QUICKSAND.")
		return
	}
	if (to == .Village || to == .Ujiji) && has(g, .Spear) {
		say(g, "SOMEBODY AT THE GATE POINTS TO YOUR SPEAR, AND THEN TO THE GROUND OUTSIDE. YOU ARE WELCOME. IT IS NOT.")
		return
	}
	if d in SPOTS[g.at].maybe {
		#partial switch g.at {
		case .Cavern:
			if roll(g, 4) != 0 {
				say(g, "YOU WALK FOR A WHILE AND COME BACK TO WHERE YOU WERE. THE WALLS SHINE, RATHER SMUGLY.")
				return
			}
		case .Deep:
			if roll(g, 2) == 0 {to = .Jungle}
		case .Plains:
			if roll(g, 5) >= 2 {
				say(g, "YOU WALK EAST UNTIL THE VILLAGE IS BEHIND YOU. SOMEBODY HAS MOVED IT.")
				to = .Signs
			}
		case .Trail:
			if roll(g, 2) == 0 {to = .Nowhere}
		case:
			if roll(g, 8) >= 3 {to = .Nowhere}
		}
		if to == .Nowhere {
			say(g, "THERE IS NO WAY THROUGH THERE, FOR NOW.")
			return
		}
	}
	if to == g.at {say(g, "YOU GO ON, AND IT GOES ON TOO.")}
	enter(g, to)
}

do_it :: proc(g: ^Game, verb: Verb, noun: string) {
	t := noun == "" ? Thing.None : thing(g, noun)
	need :: proc(g: ^Game, t: Thing, noun: string, hold := false) -> bool {
		if noun == "" {
			say(g, "WHAT, THOUGH?")
			return false
		}
		if !near(g, t) {
			sayf(g, "THERE IS NO %s HERE.", noun)
			return false
		}
		if hold && !has(g, t) {
			say(g, "YOU WOULD HAVE TO BE HOLDING IT.")
			return false
		}
		return true
	}
	switch verb {
	case .None, .Help, .Score, .Look, .Inventory:
	case .Go:
		if d, ok := direction(noun); ok {
			go(g, d)
			return
		}
		if g.at == .Bedroom && noun == "BED" {
			say(g, g.abed ? "YOU ARE IN IT." : "YOU GET INTO BED AND PULL THE COVERS UP.")
			g.abed = true
			return
		}
		if g.at == .Bedroom && (same(noun, "CLOSET") || g.abed && noun == "") {
			g.abed = false
			do_it(g, .Open, "CLOSET")
			return
		}
		if (g.at == .Hut || g.at == .Boat) && (noun == "" || same(noun, "OUT") || noun == "HUT" || same(noun, "BOAT")) {
			go(g, g.at == .Hut ? .North : .East)
			return
		}
		for w in SPOTS[g.at].ways {
			if noun == "" || !same(noun, w.word) {continue}
			for d in Dir {
				if SPOTS[g.at].dirs[d] == w.to {
					go(g, d)
					return
				}
			}
		}
		if noun == "" {say(g, "WHICH WAY?")} else {sayf(g, "YOU CANNOT GO TO %s FROM HERE.", noun)}
	case .Listen:
		#partial switch g.at {
		case .Cavern:
			say(g, "*SOMEBODY IS WHISPERING, NEAR THE MOUTH OF THE CAVE: \"S W A M I . . .\"")
			g.swami = true
		case .Ujiji, .Pit:
			say(g, near(g, .Doctor) || g.kind[.Doctor] == .Place && g.place[.Doctor] == .Pit ? "\"ABIDE WITH ME\", ALL FIVE VERSES." : "THE HYMN WAS ONLY THE WIND IN THE PIT, AFTER ALL.")
		case .Bedroom:
			say(g, "A CLOCK, AND NOTHING FROM AFRICA.")
		case:
			say(g, "INSECTS, IN GREAT NUMBERS.")
		}
	case .Take:
		if noun == "UP" && g.abed {
			go(g, .Up)
			return
		}
		if same(noun, "PRESUME") {
			do_it(g, .Presume, "")
			return
		}
		if !need(g, t, noun) {return}
		if g.abed && t != .Book {
			say(g, "FROM BED?")
			return
		}
		if has(g, t) {
			say(g, "YOU HAVE IT ALREADY.")
			return
		}
		if t == .Boots {
			if g.booted {return}
			g.booted = true
			g.earned += 5
			g.kind[.Boots] = .Gone
			// the doctor has been somewhere all along, but only now does it matter where
			g.kind[.Doctor], g.place[.Doctor] = .Place, .Pit
			if roll(g, 8) < 3 {g.place[.Doctor] = roll(g, 2) == 0 ? .Thicket : .Marsh}
			say(g, "*YOU PUT THEM ON. THEY FIT, AND THEY ARE NOT COMING OFF.")
			return
		}
		#partial switch t {
		case .Leopard, .Alligator, .Dog:
			say(g, "YOU THINK BETTER OF IT.")
			return
		case .Viper:
			if !g.charmed {
				say(g, "NOT IN THE MOOD IT IS IN.")
				return
			}
		case .Mouse:
			if !has(g, .Knapsack) {
				say(g, "IT RUNS UP ONE SLEEVE AND DOWN THE OTHER. YOU NEED SOMETHING TO PUT IT IN.")
				return
			}
		case .Chain:
			if !g.paid {
				say(g, "THE TRADER COUGHS. NOTHING HERE IS FREE.")
				return
			}
		case .Doctor:
			if !g.greeted {
				g.asked = true
				say(g, "HE LIFTS HIS HAT AND ONE EYEBROW. \"DR. LIVINGSTON,\" YOU BEGIN, AND HE WAITS FOR THE REST. THERE IS A FORM OF WORDS.")
				return
			}
		}
		if held(g) >= HANDS {
			say(g, "FIVE THINGS IS ALL YOU CAN CARRY.")
			return
		}
		g.kind[t] = .Hands
		say(g, t == .Mouse ? "THE MOUSE VANISHES INTO THE FOLDS OF THE KNAPSACK." : t == .Doctor ? "HE FALLS IN BEHIND YOU." : "TAKEN.")
	case .Presume:
		if !here(g, .Doctor) {
			say(g, "YOU PRESUME TOO MUCH.")
			return
		}
		if held(g) >= HANDS {
			say(g, "\"QUITE,\" HE SAYS, \"BUT YOU HAVE YOUR HANDS FULL.\" FIVE THINGS IS ALL YOU CAN MANAGE.")
			return
		}
		g.greeted = true
		g.kind[.Doctor] = .Hands
		say(g, "*\"DR. LIVINGSTON, I PRESUME?\" \"AT LAST,\" HE SAYS, AND FALLS IN BEHIND YOU.")
	case .Drop:
		if same(noun, "BOOTS") && g.booted {
			say(g, "THEY ARE ON FOR GOOD.")
			return
		}
		if !need(g, t, noun, true) {return}
		g.kind[t], g.place[t] = .Place, g.at
		#partial switch t {
		case .Mouse:
			if here(g, .Leopard) {
				g.kind[.Mouse], g.kind[.Leopard] = .Gone, .Gone
				earn(g, 15, "OUT JUMPS THE MOUSE. THE LEOPARD GOES STRAIGHT UP IN THE AIR AND COMES DOWN RUNNING. NEITHER IS SEEN AGAIN.")
			} else {
				g.place[.Mouse] = .Boat
				say(g, "THE MOUSE HOPS OUT AND SCAMPERS OFF TOWARD THE LAKE.")
			}
			return
		case .Knapsack:
			if has(g, .Mouse) {
				g.kind[.Mouse], g.place[.Mouse] = .Place, .Boat
				say(g, "THE MOUSE TAKES ITS CHANCE AND SCAMPERS OFF TOWARD THE LAKE.")
			}
		case .Viper:
			if here(g, .Dog) {
				g.kind[.Viper], g.kind[.Dog] = .Gone, .Gone
				g.kind[.Sapphire], g.place[.Sapphire] = .Place, .Deep
				earn(g, 15, "THE VIPER WAKES UP CROSS. SO DOES THE DOG. THEY LEAVE TOGETHER, AT SPEED, STILL DISCUSSING IT. SOMETHING BLUE SHINES WHERE THE DOG LAY.")
			} else {
				g.place[.Viper] = .Tree
				say(g, "THE VIPER POURS ITSELF AWAY, HOME TO ITS TREE.")
			}
			return
		}
		worth := ITEMS[t].worth
		if g.at == .Bedroom && worth > 0 {
			sayf(g, "*%s IS HOME: %d POINTS.", name(g, t), worth)
		} else {say(g, "DROPPED.")}
	case .Open:
		if same(noun, "CLOSET") && g.at == .Bedroom {
			if g.abed {
				say(g, "FROM BED?")
				return
			}
			g.closet = true
			describe(g)
			return
		}
		if t == .Book {
			do_it(g, .Read, noun)
			return
		}
		if need(g, t, noun) {say(g, "THERE IS NOTHING TO OPEN.")}
	case .Close:
		if same(noun, "CLOSET") && g.at == .Bedroom && !g.abed {
			g.closet = false
			say(g, "SHUT.")
		} else {say(g, "BETTER LEAVE IT.")}
	case .Read:
		if noun == "SIGN" || noun == "" && SPOTS[g.at].sign != "" {
			look(g, "SIGN")
			return
		}
		if !need(g, t, noun, true) {return}
		#partial switch t {
		case .Book:
			if !g.abed {
				say(g, "IT IS THE KIND OF BOOK THAT IS READ IN BED.")
				return
			}
			g.drift = true
			say(g, "*IT FALLS OPEN WHERE SOMEBODY HAS UNDERLINED A SENTENCE: \"...PUT OUT THE LAMP, LAY BACK, AND LET HIMSELF DRIFT.\"")
		case .Note:
			g.swami = true
			say(g, "*ONE WORD, IN PENCIL: \"SWAMI\". UNDER IT IS A DRAWING OF A CAVE AT ONE END OF AN ARROW, AND A BED AT THE OTHER. THE ARROW HAS TWO POINTS.")
		case:
			say(g, "THERE IS NOTHING WRITTEN ON IT.")
		}
	case .Drift:
		if g.at != .Bedroom && g.at != .Boat {
			say(g, "NOT HERE. THERE IS NOTHING TO DRIFT ON.")
			return
		}
		if g.at == .Boat {
			g.kind[.Book], g.place[.Book] = .Place, .Bedroom
			g.abed = false
			say(g, "THE BOAT TURNS SLOWLY. THE SKY BECOMES A CEILING.")
			enter(g, .Bedroom)
			return
		}
		if !g.abed || !has(g, .Book) {
			say(g, g.abed ? "YOU LIE THERE THINKING ABOUT THE GAS BILL. SOMETHING TO READ WOULD HELP." : "STANDING UP?")
			return
		}
		if !g.booted {
			say(g, "!YOU DRIFT... AND YOUR BARE FEET TOUCH COLD WATER. YOU ARE WIDE AWAKE AGAIN. NOBODY EXPLORES BAREFOOT.")
			return
		}
		g.abed = false
		g.kind[.Book], g.place[.Book] = .Place, .Bedroom
		g.drift = true
		say(g, "THE BOOK SLIPS OUT OF YOUR HAND. THE BED ROCKS A LITTLE, AND THEN A LITTLE MORE.")
		enter(g, .Boat)
	case .Swami:
		if g.at != .Bedroom && g.at != .Cave {
			say(g, "THE WORD HANGS IN THE AIR, AND THEN DOES NOT.")
			return
		}
		if !g.booted {
			say(g, "!STONES UNDER YOUR BARE FEET, FOR A MOMENT, AND THEN CARPET. NOBODY EXPLORES BAREFOOT.")
			return
		}
		g.swami = true
		if g.at == .Bedroom {
			if has(g, .Book) {g.kind[.Book] = .Place}
			g.place[.Book] = .Bedroom
			g.abed = false
			say(g, "THE WALLS FOLD UP LIKE A MAP.")
			enter(g, .Cave)
			return
		}
		if has(g, .Doctor) {
			g.kind[.Doctor], g.place[.Doctor] = .Place, .Cave
			say(g, "!\"I DO NOT HOLD WITH MAGIC WORDS,\" SAYS THE DOCTOR, AND STAYS WHERE HE IS.")
		}
		say(g, "THE CAVE FOLDS UP LIKE A MAP.")
		enter(g, .Bedroom)
	case .Give:
		if !need(g, t, noun, true) {return}
		switch {
		case g.at == .Village && t == .Beans:
			g.kind[.Beans] = .Gone
			g.kind[.Ring], g.place[.Ring] = .Place, .Village
			earn(g, 15, "THE GOLDSMITH SMELLS THE SACK, KISSES IT, AND PUTS A GOLD RING DOWN IN FRONT OF YOU. THE KETTLE IS ON ALREADY.")
		case g.at == .Post && t == .Nuts:
			g.kind[.Nuts] = .Gone
			g.paid = true
			earn(g, 10, "\"LUNCH!\" SAYS THE TRADER, AND WAVES AT THE SHELF. IT IS EMPTY, BUT FOR A SILVER CHAIN.")
		case g.at == .Village:
			say(g, "THE GOLDSMITH LOOKS AT IT, YAWNS, AND SHAKES HER HEAD.")
		case g.at == .Post:
			say(g, "THE TRADER BITES IT, AND GIVES IT BACK.")
		case danger(g) != .None:
			say(g, "IT IS NOT INTERESTED IN ANYTHING BUT YOU.")
		case:
			say(g, "NOBODY HERE WANTS IT.")
		}
	case .Throw:
		if !need(g, t, noun, true) {return}
		if t != .Spear {
			say(g, "YOU MIGHT WANT THAT LATER.")
			return
		}
		g.kind[.Spear], g.place[.Spear] = .Place, g.at == .Tree ? .Trail : g.at
		if g.at == .Boat {
			g.place[.Spear] = .Shore
			say(g, "IT SAILS OVER THE WATER AND STICKS IN THE BEACH.")
		} else if here(g, .Alligator) && roll(g, 2) == 0 {
			g.kind[.Alligator] = .Gone
			say(g, "*IT SAILS THROUGH THE AIR AND LANDS IN THE MUD. WAIT. THAT IS NOT MUD. THE ALLIGATOR LEAVES FOR FLORIDA, MUCH OFFENDED.")
		} else {say(g, "IT SAILS THROUGH THE AIR AND STICKS IN THE GROUND.")}
	case .Charm:
		if !has(g, .Cane) || !g.flute {
			say(g, "YOU HAVE YOUR LOOKS, BUT NO MUSIC.")
			return
		}
		if here(g, .Viper) && !g.charmed {
			g.charmed = true
			earn(g, 10, "THREE NOTES, AND THE VIPER SWAYS. SIX, AND ITS EYES CLOSE.")
		} else {say(g, here(g, .Leopard) ? "THE LEOPARD PUTS ITS PAWS OVER ITS EARS AND STAYS." : "A SHORT RECITAL. THE INSECTS JOIN IN.")}
	case .Jump:
		if g.at != .Sands && g.at != .Far_Sands {
			say(g, "YOU JUMP. NOTHING ELSE DOES.")
			return
		}
		if !g.dared {
			g.dared = true
			say(g, "IT IS THIRTY FEET ACROSS. DO YOU REALLY EXPECT TO JUMP THAT? SAY SO AGAIN IF YOU DO.")
			return
		}
		g.dared = false
		say(g, "*YOU TAKE A RUN AT IT. YOU GO UP, AND STAY UP, AND HAVE TIME TO ADMIRE THE VIEW. IT IS YOUR DREAM, AFTER ALL.")
		enter(g, g.at == .Sands ? .Far_Sands : .Sands)
	case .Row:
		if g.at == .Boat {go(g, .East)} else if g.at == .Shore {go(g, .West)} else {say(g, "ROW WHAT?")}
	case .Whittle:
		say(g, !has(g, .Cane) ? "YOU HAVE NOTHING TO WHITTLE." : g.flute ? "IT IS PERFECT AS IT IS." : "YOU WHITTLE A LITTLE. IT COMES ALONG.")
	case .Eat:
		if need(g, t, noun, true) {say(g, t == .Corn || t == .Nuts || t == .Beans || t == .Cane ? "ONE TASTE. IT WILL BE WORTH MORE WHOLE." : "NO.")}
	case .Kill:
		say(g, "IT IS NOT THAT KIND OF DREAM.")
	case .Wait:
		say(g, "TIME PASSES, OR SEEMS TO.")
	}
}
