package dogstar

// Dog Star Adventure. After "Dog Star Adventure" by Lance Micklus (SoftSide, May 1979; Dog Star,
// copyright 1979 Lance Micklus, Winooski, Vermont). A port of the listing's adventure: its rooms,
// objects, words, puzzles, guards and messages, kept as printed (see data.odin).
// From the listing: two-word commands, the verb matched by its first letters (so INVENTORY is
// INVEN) and the noun likewise; a direction alone moves. Six things can be carried. A guard may
// walk in once 25 commands have passed (one chance in 50 a command, one in 20 after 300, one in
// 10 once the security desk has been seen) anywhere but the ship, the planning room, the vault,
// the elevator and the pipes: the next command must be SHOOT GUARD, with a loaded blaster, or I am
// captured. Leaving the planning room with the guard, or the laboratory with the scientist, still
// there means capture too. The vault asks who goes there (SAY SECURITY) and then for the I.D.
// (SHOW I.D., carrying it). The hamburger goes cold 50 commands after it is picked up. The score
// counts what is left in the passenger compartment; blasting off from the cockpit needs the fuel
// and the turboencabulator stowed there, the tractor beam off and the flight deck doors open (and
// opening them while on the flight deck is the end).
// Readings: the listing never counts a hamburger eaten, or a tape used up, off the six things
// carried; here they are. Its FEED never reaches the princess's thank-you or the "doesn't eat
// hamburger" reply (the robot is checked first); here FEED PRINCESS is thanked (and the hamburger
// eaten) and other things don't eat hamburger. Its tape and disk SAVE and LOAD keep one game in
// the browser instead.
// New here: one-letter directions (N, E, S, W, U, D), I or INV for INVEN, L for LOOK, TAKE for
// GET and ID for I.D.
// Pure rules: no platform imports.

import "core:fmt"
import "core:strconv"
import "core:strings"

Mode :: enum {
	Normal,
	Guard, // a guard just walked in: one command
	Vault_Who, // "WHO GOES THERE"
	Vault_Show, // the identification terminal
	Over,
}

Outcome :: enum {
	None,
	Captured,
	Croaked, // the flight deck doors opened under me
	Blasted_Off,
	Quit,
}

IO :: enum {
	None,
	Save,
	Load,
}

Game :: struct {
	lc:      int, // where I am
	place:   [OBJECTS + 1]int, // OB(I,1): a room, 0 nowhere, -1 carried
	hints:   [ROOMS + 1]string,
	cr:      int, // things carried
	tc:      int, // commands so far
	bl:      int, // blaster charges
	gf:      int, // a guard one time in gf
	md:      int, // when the hamburger goes cold
	tb:      bool, // tractor beam off
	dr:      bool, // flight deck doors open
	cm:      bool, // the communicator has spoken
	dj:      bool, // the jail cell door is unlocked
	mode:    Mode,
	outcome: Outcome,
	score:   int, // set at the end
	io:      IO, // a SAVE or LOAD for the page to carry out
	out:     [dynamic]string,
	rng:     u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

// RND(n): 1 ..= n
rnd :: proc(g: ^Game, n: int) -> int {
	return min(n, int(next_random(g) * f32(n)) + 1)
}

say :: proc(g: ^Game, s: string) {
	append(&g.out, strings.clone(s))
}

sayf :: proc(g: ^Game, f: string, args: ..any) {
	append(&g.out, fmt.aprintf(f, ..args))
}

// Takes the text produced since the last call; the caller owns the strings.
take_output :: proc(g: ^Game) -> []string {
	r := g.out[:]
	g.out = {}
	return r
}

new_game :: proc(g: ^Game, seed: u64) {
	out := g.out
	g^ = {}
	g.out = out
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.lc = 2
	g.bl = 4
	g.gf = 50
	for i in 1 ..= OBJECTS {g.place[i] = OBJECT[i].place}
	g.hints = HINTS
	describe(g)
	before_prompt(g)
}

destroy :: proc(g: ^Game) {
	for s in g.out {delete(s)}
	delete(g.out)
	g.out = nil
}

// ---- the parser (lines 20350-20800) ----

Command :: struct {
	vb, no:  int,
	noun:    string, // NO$(0): the noun as typed
}

ALIASES := [?][2]string{{"N", "NORTH"}, {"E", "EAST"}, {"S", "SOUTH"}, {"W", "WEST"}, {"U", "UP"}, {"D", "DOWN"}, {"I", "INVEN"}, {"INV", "INVEN"}, {"L", "LOOK"}, {"TAKE", "GET"}, {"ID", "I.D."}}

alias :: proc(w: string) -> string {
	for a in ALIASES {if w == a[0] {return a[1]}}
	return w
}

match :: proc(word: string, vocab: []string) -> int {
	for v, i in vocab {
		if i == 0 || v == "" {continue}
		if len(word) >= len(v) && word[:len(v)] == v {return i}
	}
	return 0
}

parse :: proc(line: string) -> Command {
	cm := strings.to_upper(strings.trim_space(line), context.temp_allocator)
	c: Command
	if len(cm) == 0 {return c}
	sp := strings.index_byte(cm, ' ')
	first := sp < 0 ? cm : cm[:sp]
	rest := sp < 0 ? "" : strings.trim_space(cm[sp + 1:])
	first = alias(first)
	c.vb = match(first, VERBS[:])
	if c.vb == 0 {
		c.noun = first
	} else {
		c.noun = rest
		if rest == "" {return c}
	}
	nsp := strings.index_byte(c.noun, ' ')
	nw := alias(nsp < 0 ? c.noun : c.noun[:nsp])
	c.no = match(nw, NOUNS[:])
	if c.no == 0 {c.no = match(alias(c.noun), NOUNS[:])}
	return c
}

// ---- the world ----

// GOSUB 21450: where the object with noun x is (-99 if no object has that noun).
place_of :: proc(g: ^Game, noun: int) -> int {
	for i in 1 ..= OBJECTS {
		if OBJECT[i].noun == noun {return g.place[i]}
	}
	return -99
}

object_of :: proc(noun: int) -> int {
	for i in 1 ..= OBJECTS {
		if OBJECT[i].noun == noun {return i}
	}
	return 0
}

carrying :: proc(g: ^Game, noun: int) -> bool {return place_of(g, noun) == -1}

// Lines 10300-11000.
describe :: proc(g: ^Game) {
	say(g, ROOM[g.lc].text)
	if g.lc == 35 {g.gf = 10}
	if g.lc != 7 {
		first := true
		line := strings.builder_make(context.temp_allocator)
		for i in 1 ..= OBJECTS {
			if g.place[i] != g.lc {continue}
			if first {
				say(g, "")
				say(g, "AROUND ME I SEE:")
				first = false
			}
			name := OBJECT[i].name
			if strings.builder_len(line) > 0 && strings.builder_len(line) + 5 + len(name) > 64 {
				say(g, strings.to_string(line))
				strings.builder_reset(&line)
			}
			if strings.builder_len(line) > 0 {strings.write_string(&line, "     ")}
			strings.write_string(&line, name)
		}
		if strings.builder_len(line) > 0 {say(g, strings.to_string(line))}
	}
	say(g, "")
	dirs := strings.builder_make(context.temp_allocator)
	strings.write_string(&dirs, "OBVIOUS DIRECTIONS ARE ")
	k := false
	for i in 0 ..< 6 {
		if ROOM[g.lc].exits[i] == 0 {continue}
		if k {strings.write_string(&dirs, ", ")}
		strings.write_string(&dirs, NOUNS[i + 1])
		k = true
	}
	if !k {strings.write_string(&dirs, "UNKNOWN")}
	strings.write_string(&dirs, ".")
	say(g, strings.to_string(dirs))
}

points :: proc(g: ^Game) -> int {
	j := 0
	for i in 1 ..= OBJECTS {
		if g.place[i] == 1 {j += OBJECT[i].points}
	}
	return j
}

score_line :: proc(g: ^Game) {
	j := points(g)
	sayf(g, "OUT OF A MAXIMUM OF %d POINTS, YOU HAVE %d POINTS.", MAX_SCORE, j)
	if j == 0 {say(g, "WE'RE NOT DOING TOO GOOD.")}
}

captured :: proc(g: ^Game, help := true) {
	say(g, "")
	if help {say(g, "H E L P ! ! !"); say(g, "")}
	say(g, "ROCHE SOLDIERS ARE EVERYWHERE. I'VE BEEN CAPTURED.")
	say(g, "I'M NOW A PRISONER. WOE IS ME...")
	end(g, .Captured)
}

end :: proc(g: ^Game, o: Outcome) {
	g.mode = .Over
	g.outcome = o
	g.score = points(g)
}

// Lines 2125-2475: a guard may walk in; the hamburger may go cold.
before_prompt :: proc(g: ^Game) {
	if g.mode != .Normal {return}
	guard_check(g)
	if g.mode == .Normal {hamburger_check(g)}
}

guard_check :: proc(g: ^Game) {
	if g.tc < 25 || rnd(g, g.gf) != 1 {return}
	if g.tc == 300 {g.gf = 20} // as in the listing: only when the guard roll comes up on 300
	lc := g.lc
	if lc < 3 || lc == 9 || lc == 26 || lc == 36 || lc == 37 {return}
	if lc > 26 && lc < 31 {return}
	say(g, "")
	say(g, "HOLY SMOKES. AN ARMED GUARD JUST WALKED IN.")
	g.mode = .Guard
}

hamburger_check :: proc(g: ^Game) {
	if g.md == g.tc && carrying(g, N_HAMBURGER) {
		say(g, "YOUR MCDONALD'S HAMBURGER IS COLD.")
	}
}

// One line typed by the player.
command :: proc(g: ^Game, line: string) {
	c := parse(line)
	switch g.mode {
	case .Over:
		return
	case .Guard:
		g.mode = .Normal
		if c.vb != V_SHOOT || c.no != N_GUARD || !carrying(g, N_BLASTER) {
			captured(g)
			return
		}
		if g.bl == 0 {
			say(g, "I'M OUT OF AMMUNITION.")
			captured(g, false)
			return
		}
		say(g, "ZZZAP! NO MORE GUARD.")
		g.bl -= 1
		if g.bl == 0 {say(g, "I'M OUT OF AMMUNITION.")}
		hamburger_check(g)
		return
	case .Vault_Who:
		if c.vb != V_SAY || c.no != N_SECURITY {
			captured(g)
			return
		}
		say(g, N1)
		g.mode = .Vault_Show
		return
	case .Vault_Show:
		if !carrying(g, N_ID) || c.vb != V_SHOW || c.no != N_ID {
			captured(g)
			return
		}
		g.mode = .Normal
		describe(g)
		before_prompt(g)
		return
	case .Normal:
	}
	g.tc += 1
	act(g, c)
	before_prompt(g)
}

dont_know :: proc(g: ^Game) {say(g, "I DON'T KNOW HOW TO DO THAT.")}
nothing :: proc(g: ^Game) {say(g, "NOTHING HAPPENED.")}

act :: proc(g: ^Game, c: Command) {
	vb, no := c.vb, c.no
	if vb == 0 && no == 0 {dont_know(g); return}
	if vb <= V_GO && no <= 7 {
		go(g, no)
		return
	}
	switch vb {
	case V_LOOK:
		describe(g)
	case V_GET:
		get(g, c)
	case V_INVEN:
		say(g, "I'M CARRYING:")
		k := false
		for i in 1 ..= OBJECTS {
			if g.place[i] == -1 {say(g, OBJECT[i].name); k = true}
		}
		if !k {say(g, "NOTHING")}
	case V_SCORE:
		score_line(g)
	case V_DROP:
		drop(g, c)
	case V_HELP:
		if g.hints[g.lc] == "" {say(g, "HOW AM I SUPPOSED TO KNOW WHAT TO DO?")} else {say(g, g.hints[g.lc])}
	case V_SAVE:
		g.io = .Save // the page keeps the game (save_string) and says O.K.
	case V_LOAD:
		g.io = .Load // the page restores it (load_string)
	case V_QUIT:
		say(g, "WE HAVE FAILED OUR MISSION.")
		say(g, "THE FORCES OF PRINCESS LEYA WILL BE CONQUERED.")
		end(g, .Quit)
	case V_PRESS:
		press(g, no)
	case V_SHOOT:
		if no == 0 {dont_know(g); return}
		shoot(g, no)
	case V_SAY:
		say_word(g, c)
	case V_READ:
		read(g, no)
	case V_EAT:
		eat(g, c)
	case V_CSAVE:
		if no != N_TAPE || g.lc != 16 {dont_know(g); return}
		if !carrying(g, N_TAPE) {say(g, M1); return}
		g.place[OB_TAPE] = 0
		g.place[OB_PLANS] = 16
		g.cr -= 1
		say(g, M2)
	case V_SHOW:
		if no == 0 && c.noun == "" {dont_know(g); return}
		say(g, c.noun)
	case V_OPEN:
		if no != N_DOOR || g.lc != 31 {dont_know(g); return}
		if !carrying(g, N_KEYS) {say(g, M3); return}
		g.hints[31] = ""
		g.dj = true
		say(g, M4)
	case V_FEED:
		if no == 0 {dont_know(g); return}
		feed(g, c)
	case V_HIT:
		hit(g, no)
	case V_KILL:
		say(g, "I'M NOT STRONG ENOUGH TO KILL ANYTHING.")
	case:
		dont_know(g)
	}
}

// Lines 2825-3100.
go :: proc(g: ^Game, no: int) {
	if no == 0 || no > 6 {dont_know(g); return}
	dest := ROOM[g.lc].exits[no - 1]
	if dest == 0 {say(g, "I CAN'T GO THAT WAY!"); return}
	if g.dr && dest > 2 && dest < 6 {
		say(g, "I CAN'T GO THAT WAY.  FLIGHT DECK DOORS ARE OPEN.")
		say(g, "NO AIR!!!")
		return
	}
	if no == 3 && g.lc == 31 && !g.dj {say(g, M0); return}
	if g.lc == 35 && dest == 36 && g.place[OB_ROBOT] != 0 {say(g, "THE ROBOT WON'T LET ME THROUGH."); return}
	if g.lc == 17 && g.place[OB_SCIENTIST] == 17 {captured(g); return}
	if g.lc == 9 && g.place[OB_GUARD] == 9 {captured(g); return}
	if g.lc == 9 || g.lc == 17 {g.hints[g.lc] = ""}
	g.lc = dest
	if g.lc == 34 {g.hints[34] = ""}
	if g.lc == 26 {
		say(g, "A VOICE BOOMS OUT, \"WHO GOES THERE\"")
		g.mode = .Vault_Who
		return
	}
	describe(g)
}

get :: proc(g: ^Game, c: Command) {
	no := c.no
	if no == 0 {sayf(g, "I DON'T KNOW WHAT A \"%s\" IS.", c.noun); return}
	if g.cr > 5 {say(g, "I CAN'T CARRY ANY MORE."); say(g, "HINT: DROP SOMETHING."); return}
	i := object_of(no)
	if i == 0 {dont_know(g); return}
	if g.place[i] == -1 {say(g, "I'M ALREADY CARRYING IT."); return}
	if g.place[i] != g.lc {say(g, "I DON'T SEE IT."); return}
	if no == N_AMMUNITION {
		if !carrying(g, N_BLASTER) {say(g, "I DON'T HAVE A BLASTER TO PUT IT IN."); return}
		g.bl = 4
		g.place[i] = 0
		say(g, "MY BLASTER'S RELOADED.")
		return
	}
	if no == N_GUARD || no == N_SCIENTIST || no == N_ROBOT {say(g, "HE LOOKS PRETTY MEAN TO ME."); return}
	g.cr += 1
	g.place[i] = -1
	say(g, "O.K.")
	if no == N_COMMUNICATOR && !g.cm {
		say(g, "A VOICE SAYS: \"SESAME\".")
		g.cm = true
	}
	if no == N_HAMBURGER && g.md == 0 {g.md = g.tc + 50}
	if no == N_FUEL {g.hints[2] = ""}
	if no == N_BLASTER {g.hints[7] = ""}
}

drop :: proc(g: ^Game, c: Command) {
	no := c.no
	if no == 0 {sayf(g, "I DON'T KNOW WHAT A \"%s\" IS.", c.noun); return}
	if g.lc == 2 {say(g, "THERE'S NO ROOM HERE."); return}
	ic := 0
	for i in 1 ..= OBJECTS {if g.place[i] == g.lc {ic += 1}}
	if ic > 12 {say(g, "THERE NOT ENOUGH ROOM. GET RID OF SOMETHING."); return}
	i := object_of(no)
	if i == 0 {dont_know(g); return}
	if g.place[i] != -1 {say(g, "I'M NOT CARRYING IT."); return}
	g.cr -= 1
	g.place[i] = g.lc
	say(g, "O.K.")
}

// Lines 5250-5500.
press :: proc(g: ^Game, no: int) {
	if no != N_BUTTON {dont_know(g); return}
	if g.lc != 2 && g.lc != 11 {say(g, "WHAT BUTTON."); return}
	if g.lc == 11 {
		g.tb = !g.tb
		say(g, g.tb ? N2 : N3)
		return
	}
	if place_of(g, N_FUEL) != 1 || place_of(g, N_TURBO) != 1 {nothing(g); return}
	if !g.tb {say(g, N3); nothing(g); return}
	if !g.dr {say(g, N4); nothing(g); return}
	// blast off
	say(g, "")
	score_line(g)
	j := points(g)
	if j == 0 {
		say(g, "WE HAVE FAILED OUR MISSION.")
		say(g, "THE FORCES OF PRINCESS LEYA WILL BE CONQUERED.")
	} else if j == MAX_SCORE {
		say(g, "WE ARE HEROS.")
		say(g, "THE FORCES OF PRINCESS LEYA WILL CONQUER THE EVIL ROCHE SOLDIERS, AND FREEDOM WILL PREVAIL THROUGHOUT THE GALAXY.")
	} else {
		say(g, "WE HAVE HELPED THE FORCES OF PRINCESS LEYA DEFEND THE GALAXY. LONG LIVE THE FORCES OF FREEDOM!")
	}
	end(g, .Blasted_Off)
}

// Lines 5725-5950.
shoot :: proc(g: ^Game, no: int) {
	if g.bl == 0 {say(g, "BUT I DON'T HAVE ANY AMMUNITION LEFT."); return}
	if !carrying(g, N_BLASTER) {say(g, "BUT I'M NOT CARRYING A BLASTER."); return}
	y := place_of(g, no)
	if y == -1 {say(g, "I CAN'T. I'M HOLDING IT."); return}
	if no == N_ROBOT {
		say(g, "ZZZAP!")
		g.bl -= 1
		return
	}
	if y != g.lc {say(g, "I DON'T SEE IT."); return}
	i := object_of(no)
	if i == 0 {dont_know(g); return}
	g.place[i] = 0
	sayf(g, "ZZZAP!!!  THE %s VAPORIZED.", NOUNS[no])
	g.bl -= 1
	if g.bl == 0 {say(g, "I'M OUT OF AMMUNITION.")}
}

// Lines 6025-6200.
say_word :: proc(g: ^Game, c: Command) {
	if c.no == 0 {say(g, "SAY WHAT?"); return}
	if !carrying(g, N_COMMUNICATOR) || c.no != N_SESAME {
		sayf(g, "O.K.  %s", NOUNS[c.no])
		return
	}
	if g.dr {nothing(g); return}
	g.dr = true
	say(g, "A VOICE COMES OVER THE P.A. SYSTEM AND SAYS:")
	say(g, "OPENNING FLIGHT DECK DOORS")
	if g.lc > 2 && g.lc < 6 {
		say(g, "")
		say(g, "YIPS!!! THERE'S NO AIR!!!  CROAK...")
		end(g, .Croaked)
	}
}

// Lines 6275-6675.
read :: proc(g: ^Game, no: int) {
	switch no {
	case N_GRAFFITI:
		if g.lc != 13 {say(g, "I DON'T SEE ANY."); return}
		say(g, "")
		say(g, "IT SAYS ON THE WALL,")
		say(g, ">> YOUR MOTHER'S GOT A BIG NOSE <<")
		say(g, ">> KILROY MADE IT HERE, TOO <<")
		say(g, ">> SAY SECURITY <<")
	case N_MAP:
		y := place_of(g, N_MAP)
		if y == -1 {say(g, "SORRY. I'M NOT A CARTOGRAPHER."); return}
		if y == g.lc {say(g, "TRY GET MAP."); return}
		say(g, "IT'S NOT HERE.")
	case N_TAG, N_SIGN:
		y := place_of(g, no)
		if y != g.lc && y != -1 {say(g, "IT'S NOT HERE."); return}
		say(g, no == N_TAG ? "IT SAYS: >> NEEDS TURBO <<" : "IT SAYS: >> OUT OF ORDER <<")
	case:
		dont_know(g)
	}
}

eat :: proc(g: ^Game, c: Command) {
	if c.no == 0 {sayf(g, "WHAT'S A %s?", c.noun); return}
	if c.no != N_HAMBURGER {say(g, "DON'T BE REDICULOUS."); return}
	if !carrying(g, N_HAMBURGER) {say(g, "I'M NOT HOLDING IT."); return}
	g.place[object_of(N_HAMBURGER)] = 0
	g.cr -= 1
	say(g, "CHUMP - CHUMP.  HUMMM, GOOD.")
}

// Lines 7275-7525.
feed :: proc(g: ^Game, c: Command) {
	no := c.no
	if no == N_PRINCESS {
		if place_of(g, N_PRINCESS) != g.lc && place_of(g, N_PRINCESS) != -1 {say(g, "I DON'T SEE IT."); return}
		if !carrying(g, N_HAMBURGER) {say(g, M6); return}
		g.place[object_of(N_HAMBURGER)] = 0
		g.cr -= 1
		say(g, M7)
		return
	}
	if no != N_ROBOT {
		if no >= 11 && no != N_SESAME && no != N_GRAFFITI && no != N_SECURITY && no != N_DOOR {
			sayf(g, "%s%s", NOUNS[no], M8)
		} else {
			say(g, "THAT'S STUPID!")
		}
		return
	}
	if g.lc != 35 || g.place[OB_ROBOT] != 35 {say(g, M5); return}
	if !carrying(g, N_HAMBURGER) {say(g, M6); return}
	if g.tc > g.md {say(g, M9); return}
	say(g, N0)
	g.hints[35] = ""
	g.place[OB_ROBOT] = 0
	g.place[object_of(N_HAMBURGER)] = 0
	g.cr -= 1
}

// Lines 7700-7900.
hit :: proc(g: ^Game, no: int) {
	if no == 0 {dont_know(g); return}
	y := place_of(g, no)
	if y == -1 {say(g, "I'M CARRYING IT. THAT'S IMPOSSIBLE."); return}
	if y == g.lc {
		if no == N_GUARD || no == N_SCIENTIST || no == N_ROBOT {say(g, "I'D RATHER NOT. HE MIGHT HIT ME BACK!"); return}
		if no == N_PRINCESS {say(g, "THAT'S NOT NICE!"); return}
		nothing(g)
		return
	}
	if no < 11 || no == N_SESAME || no == N_GRAFFITI || no == N_SECURITY {dont_know(g); return}
	say(g, "I CAN'T HIT SOMETHING I CAN'T SEE.")
}

// ---- saving (the listing's SAVE and LOAD, kept as one string) ----

save_string :: proc(g: ^Game, allocator := context.allocator) -> string {
	sb := strings.builder_make(allocator)
	fmt.sbprintf(&sb, "1;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d", g.lc, g.cr, g.tc, g.bl, g.gf, g.md, int(g.tb), int(g.dr), int(g.cm), int(g.dj))
	for i in 1 ..= OBJECTS {fmt.sbprintf(&sb, ";%d", g.place[i])}
	strings.write_byte(&sb, ';')
	for i in 1 ..= ROOMS {strings.write_byte(&sb, g.hints[i] == "" ? '0' : '1')}
	return strings.to_string(sb)
}

load_string :: proc(g: ^Game, s: string) -> bool {
	parts := strings.split(s, ";", context.temp_allocator)
	if len(parts) != 11 + OBJECTS + 1 || parts[0] != "1" {return false}
	v: [11 + OBJECTS]int
	for i in 0 ..< 10 + OBJECTS {
		n, ok := strconv.parse_int(parts[i + 1])
		if !ok {return false}
		v[i] = n
	}
	flags := parts[11 + OBJECTS]
	if len(flags) != ROOMS {return false}
	g.lc, g.cr, g.tc, g.bl, g.gf, g.md = v[0], v[1], v[2], v[3], v[4], v[5]
	g.tb, g.dr, g.cm, g.dj = v[6] != 0, v[7] != 0, v[8] != 0, v[9] != 0
	for i in 1 ..= OBJECTS {g.place[i] = v[9 + i]}
	for i in 1 ..= ROOMS {g.hints[i] = flags[i - 1] == '1' ? HINTS[i] : ""}
	g.mode = .Normal
	g.outcome = .None
	describe(g)
	return true
}
