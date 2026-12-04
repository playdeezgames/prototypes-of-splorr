package treasuredungeon

// Treasure Dungeon 2. After David E. White's listing and tutorial (SoftSide, September 1979):
// explore a dungeon of 75 sections seen from above, one at a time. N, E, S and W move, D redraws,
// Q reports your status (and lets you rest when weakened, or quit at the entrance). Walls are
// solid, doors (listen, open: half the time; a false door never opens), open doors (which may
// swing shut behind you), passages, clear space or traps (which look like walls). Search a solid
// wall and you may find a secret door. Monsters: run (a parting blow, maybe dropped treasure) or
// fight, blow for blow, attack against defence. Defeat all thirteen; under 100 dungeon hours is
// good. The dungeon is all data (dungeon.odin), so any other dungeon in the same form would run.
// Kept from the listing: every chance and number in lines 500 to 7490.
// Readings: the walls are named NORTH, EAST, SOUTH and WEST (the listing printed the command
// letter); running away goes back the way you came, or else through a random way out (the listing
// could leave you facing a wall); a monster in the room you run into is met at once (the listing
// waited for your next move); the game ends as soon as the last monster falls (the listing waited
// for Q); a wound taken while running can kill (the listing only checked in a fight).
// New here: a map of the sections you have seen, drawn by the page.
// Pure rules: no platform imports.

import "core:fmt"

NR :: 75
NM :: 13
NT :: 13

Ptr :: struct {
	to:  int,
	key: u8,
}

Room_Data :: struct {
	desc:    string,
	ptr:     [4]Ptr,
	monster: int,
}

Monster_Data :: struct {
	desc:                      string,
	attack, defense, treasure: int,
}

Treasure_Data :: struct {
	desc:  string,
	value: int,
}

DIR_NAMES := [4]string{"NORTH", "EAST", "SOUTH", "WEST"}

State :: enum {
	Intro,
	Command,
	Search, // DO YOU WISH TO SEARCH IT ?
	Door, // LISTEN (L), OPEN (O), OR RETURN (R) ?
	Enter, // THE DOOR IS OPEN. DO YOU WISH TO ENTER ?
	Monster, // RUN (R) OR FIGHT (F) ?
	Rest, // HOW MANY HOURS WILL YOU REST ?
	Quit_Ask, // YOU ARE BACK AT THE ENTRANCE. DO YOU WISH TO QUIT?
	Dead,
	Won,
	Quit,
}

LINES :: 12
LINE_LEN :: 64

Game :: struct {
	ptr:         [NR + 1][4]Ptr,
	rm:          [NR + 1]int, // the monster in each room
	ma, md, mt:  [NM + 1]int,
	tv:          [NT + 1]int,
	pa, pd, pt:  int,
	mk:          int, // monsters defeated
	tm:          int, // minutes
	ir, pr:      int,
	dir:         int, // the direction being dealt with (1 to 4), the listing's I
	key:         u8, // the key of that wall when the command was given, the listing's K$
	im:          int, // the monster faced
	state:       State,
	seen:        [NR + 1]bool,
	log:         [LINES][LINE_LEN]u8,
	log_len:     [LINES]int,
	lines:       int,
	rng:         u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

// RND(n): 1 to n.
rnd :: proc(g: ^Game, n: int) -> int {
	if n < 1 {return 1}
	return 1 + min(n - 1, int(next_random(g) * f32(n)))
}

clear_log :: proc(g: ^Game) {g.lines = 0}

say :: proc(g: ^Game, format: string, args: ..any) {
	if g.lines >= LINES {
		for i in 1 ..< LINES {
			g.log[i - 1] = g.log[i]
			g.log_len[i - 1] = g.log_len[i]
		}
		g.lines = LINES - 1
	}
	s := fmt.bprintf(g.log[g.lines][:], format, ..args)
	g.log_len[g.lines] = len(s)
	g.lines += 1
}

line :: proc(g: ^Game, i: int) -> string {
	return string(g.log[i][:g.log_len[i]])
}

// Lines 100 to 270.
init :: proc(g: ^Game, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	for r in 1 ..= NR {
		g.ptr[r] = ROOMS[r - 1].ptr
		g.rm[r] = ROOMS[r - 1].monster
	}
	for m in 1 ..= NM {
		g.ma[m] = MONSTERS[m - 1].attack
		g.md[m] = MONSTERS[m - 1].defense
		g.mt[m] = MONSTERS[m - 1].treasure
	}
	for t in 1 ..= NT {g.tv[t] = TREASURES[t - 1].value}
	g.pa, g.pd = 10, 10
	g.ir, g.pr = 1, 1
	g.seen[1] = true
	g.state = .Intro
}

desc :: proc(r: int) -> string {return ROOMS[r - 1].desc}

begin :: proc(g: ^Game) {
	if g.state != .Intro {return}
	arrive(g)
}

// Lines 500 to 690: the command prompt, after the room is drawn and any monster met.
arrive :: proc(g: ^Game) {
	clear_log(g)
	g.seen[g.ir] = true
	g.state = .Command
	if g.rm[g.ir] != 0 {meet_monster(g)}
}

// A key, in whatever state the game is in.
press :: proc(g: ^Game, ch: u8) {
	c := ch
	if c >= 'a' && c <= 'z' {c -= 32}
	#partial switch g.state {
	case .Intro:
		begin(g)
	case .Command:
		switch c {
		case 'N': walk(g, 1)
		case 'E': walk(g, 2)
		case 'S': walk(g, 3)
		case 'W': walk(g, 4)
		case 'D': clear_log(g)
		case 'Q': status(g)
		}
	case .Search:
		if c == 'Y' {
			search(g)
		} else if c == 'N' {
			clear_log(g)
			g.state = .Command
		}
	case .Door:
		switch c {
		case 'L': listen(g)
		case 'O': open_door(g)
		case 'R':
			clear_log(g)
			g.state = .Command
		}
	case .Enter:
		if c == 'Y' {
			move(g)
		} else if c == 'N' {
			clear_log(g)
			g.state = .Command
		}
	case .Monster:
		if c == 'R' {run_away(g)}
		if c == 'F' {fight(g)}
	case .Rest:
		if c >= '0' && c <= '9' {rest(g, int(c - '0'))}
	case .Quit_Ask:
		if c == 'Y' {
			say(g, "COME BACK AGAIN.")
			g.state = .Quit
		} else if c == 'N' {
			clear_log(g)
			g.state = .Command
		}
	}
}

// Lines 700 to 800.
walk :: proc(g: ^Game, i: int) {
	clear_log(g)
	g.dir = i
	g.key = g.ptr[g.ir][i - 1].key
	switch g.key {
	case 'O':
		opened_door(g)
	case 'W', 'S':
		say(g, "YOU ARE AT THE %s WALL.", DIR_NAMES[i - 1])
		say(g, "DO YOU WISH TO SEARCH IT ?")
		g.state = .Search
	case 'D', 'F':
		at_door(g)
	case 'P', 'C':
		move(g)
	case 'T':
		say(g, "YOU FALL THRU A TRAP !")
		move(g)
	}
}

// Lines 2045 to 2080: a secret door is found two times in three.
search :: proc(g: ^Game) {
	g.tm += 5
	if g.key != 'S' || rnd(g, 3) == 2 {
		say(g, "YOU FIND NOTHING.")
		g.state = .Command
		return
	}
	say(g, "YOU FIND A SECRET DOOR")
	at_door(g)
}

// Lines 3000 to 3080.
at_door :: proc(g: ^Game) {
	if g.ptr[g.ir][g.dir - 1].key == 'O' {
		opened_door(g)
		return
	}
	say(g, "YOU ARE AT THE %s DOOR", DIR_NAMES[g.dir - 1])
	say(g, "LISTEN (L), OPEN (O), OR RETURN (R) ?")
	g.state = .Door
}

// Lines 3100 to 3190.
listen :: proc(g: ^Game) {
	g.tm += 2
	ix := g.ptr[g.ir][g.dir - 1].to
	occupied := ix >= 1 && ix <= NR && g.rm[ix] != 0
	if occupied ? rnd(g, 3) >= 2 : rnd(g, 10) > 1 {
		say(g, "YOU HEAR NOTHING")
	} else {
		switch rnd(g, 4) {
		case 1: say(g, "THERE IS A STRANGE SOUND")
		case 2: say(g, "A MUFFLED SCREAM IS HEARD ...")
		case 3: say(g, "A CLANKING")
		case 4: say(g, "SOMETHING IS BEING DRAGGED")
		}
	}
	say(g, "LISTEN (L), OPEN (O), OR RETURN (R) ?")
}

// Lines 3200 to 3240: half the time; a false door never.
open_door :: proc(g: ^Game) {
	g.tm += 3
	p := &g.ptr[g.ir][g.dir - 1]
	if rnd(g, 2) == 2 || p.key == 'F' {
		say(g, "THE DOOR DOES NOT OPEN")
		say(g, "LISTEN (L), OPEN (O), OR RETURN (R) ?")
		return
	}
	say(g, "THE DOOR OPENS")
	if p.key == 'D' {
		p.key = 'O'
		ix := p.to
		j := (g.dir + 1) % 4 // the opposite side, 0-based
		if ix >= 1 && ix <= NR && g.ptr[ix][j].to == g.ir && g.ptr[ix][j].key == 'D' {g.ptr[ix][j].key = 'O'}
	}
	opened_door(g)
}

// Lines 3500 to 3550.
opened_door :: proc(g: ^Game) {
	ix := g.ptr[g.ir][g.dir - 1].to
	if ix >= 1 && ix <= NR && g.rm[ix] != 0 && rnd(g, 2) == 2 {say(g, "THERE IS A MONSTER THERE !")}
	say(g, "THE DOOR IS OPEN.  DO YOU WISH TO ENTER ?")
	g.state = .Enter
}

// Lines 4000 to 4090.
move :: proc(g: ^Game) {
	g.tm += 5
	i := g.dir
	ix := g.ptr[g.ir][i - 1].to
	if ix < 1 || ix > NR {
		say(g, "CAN NOT GO IN THAT DIRECTION")
		g.state = .Command
		return
	}
	// an open door may swing shut behind you
	if g.key == 'O' && rnd(g, 6) > 3 {
		g.ptr[g.ir][i - 1].key = 'D'
		j := (i + 1) % 4
		if g.ptr[ix][j].to == g.ir {g.ptr[ix][j].key = 'D'}
	}
	g.pr = g.ir
	g.ir = ix
	arrive(g)
}

// Lines 1000 to 1190.
status :: proc(g: ^Game) {
	clear_log(g)
	ih := g.tm / 60
	say(g, "YOU HAVE BEEN GONE FOR %d HOURS AND %d MINUTES.", ih, g.tm - 60 * ih)
	say(g, "YOU FEEL %s, AND ARE %s WOUNDED.", strength(g.pa), wounds(g.pd))
	say(g, "YOU HAVE DEFEATED %d MONSTER(S).", g.mk)
	say(g, "YOU HAVE TREASURE WORTH %d GOLD PIECES.", g.pt)
	if g.pa + g.pd <= 16 {
		say(g, "YOU MAY REST TO RECOVER STRENGTH")
		say(g, "HOW MANY HOURS WILL YOU REST ? (0 TO 9)")
		g.state = .Rest
		return
	}
	after_status(g)
}

strength :: proc(pa: int) -> string {
	if pa <= 3 {return "WEAK"}
	if pa <= 6 {return "WEARY"}
	return "STRONG"
}

wounds :: proc(pd: int) -> string {
	if pd <= 3 {return "SEVERELY"}
	if pd <= 6 {return "MODERATELY"}
	if pd <= 8 {return "SLIGHTLY"}
	return "NOT"
}

rest :: proc(g: ^Game, h: int) {
	if h >= 1 {
		say(g, "YOU REST FOR %d HOURS.", h)
		g.tm += 60 * h
		g.pa = min(g.pa + rnd(g, h), 10)
		g.pd = min(g.pd + rnd(g, h), 10)
	}
	after_status(g)
}

after_status :: proc(g: ^Game) {
	if g.ir == 1 {
		say(g, "YOU ARE BACK AT THE ENTRANCE.")
		say(g, "DO YOU WISH TO QUIT? (Y OR N)")
		g.state = .Quit_Ask
		return
	}
	g.state = .Command
}

// Lines 7000 to 7080.
meet_monster :: proc(g: ^Game) {
	g.im = g.rm[g.ir]
	if g.md[g.im] <= 0 {
		g.rm[g.ir] = 0
		return
	}
	say(g, "%s", MONSTERS[g.im - 1].desc)
	say(g, g.ma[g.im] > g.pd ? "IT LOOKS PRETTY DANGEROUS." : "YOU MIGHT BE ABLE TO HANDLE THIS.")
	say(g, "RUN (R) OR FIGHT (F) ?")
	g.state = .Monster
}

// Lines 7100 to 7190.
run_away :: proc(g: ^Game) {
	g.tm += 2
	clear_log(g)
	if rnd(g, g.ma[g.im]) > g.pd {
		say(g, "THE MONSTER WOUNDS YOU")
		g.pd -= 1
		if g.pd <= 0 {
			say(g, "YOU ARE KILLED !")
			g.state = .Dead
			return
		}
	} else {
		say(g, "YOU ESCAPE UNHARMED.")
	}
	i := 0
	for j in 1 ..= 4 {
		if g.ptr[g.ir][j - 1].to == g.pr && g.pr != g.ir {i = j}
	}
	if i == 0 {
		ways: [4]int
		n := 0
		for j in 1 ..= 4 {
			to := g.ptr[g.ir][j - 1].to
			if to >= 1 && to <= NR {ways[n] = j; n += 1}
		}
		if n == 0 {
			say(g, "THERE IS NOWHERE TO RUN !")
			say(g, "RUN (R) OR FIGHT (F) ?")
			return
		}
		i = ways[rnd(g, n) - 1]
	}
	if rnd(g, 6) < 3 && g.pt != 0 {
		lt := g.pt * rnd(g, 5) / 10
		g.pt -= lt
		say(g, "YOU DROP TREASURE WORTH %d GP", lt)
		if t := g.mt[g.im]; t >= 1 {g.tv[t] += lt}
	}
	g.dir = i
	g.key = g.ptr[g.ir][i - 1].key
	from := g.lines
	saved: [LINES][LINE_LEN]u8 = g.log
	saved_len := g.log_len
	move(g)
	// keep what was said while running above the new room's lines
	new_lines := g.lines
	new_log := g.log
	new_len := g.log_len
	g.log = saved
	g.log_len = saved_len
	g.lines = from
	for k in 0 ..< new_lines {say(g, "%s", string(new_log[k][:new_len[k]]))}
}

// Lines 7200 to 7300.
fight :: proc(g: ^Game) {
	g.tm += 1
	clear_log(g)
	im := g.im
	say(g, "THE MONSTER STRIKES AT YOU ....")
	mp := max(g.ma[im] - g.pd, 2)
	px := rnd(g, mp) - 1
	if px > 0 {
		say(g, "THE MONSTER HITS YOU")
		g.pa -= px
		g.pd -= px
	} else {
		say(g, "THE MONSTER MISSES")
	}
	if g.pd <= 0 {
		say(g, "YOU ARE KILLED !")
		g.state = .Dead
		return
	}
	say(g, "YOU STRIKE AT THE MONSTER ....")
	pm := max(g.pa - g.md[im], 2)
	mx := rnd(g, pm) - 1
	if mx > 0 {
		say(g, "YOU WOUND THE MONSTER")
		g.ma[im] -= mx
		g.md[im] -= mx
	} else {
		say(g, "A MISS...")
	}
	if g.md[im] <= 0 {
		treasure(g)
		return
	}
	if g.pd <= 3 {say(g, "YOU ARE SEVERELY WOUNDED.  BETTER RUN !")}
	say(g, "RUN (R) OR FIGHT (F) ?")
}

// Lines 7400 to 7490.
treasure :: proc(g: ^Game) {
	im := g.im
	g.rm[g.ir] = 0
	g.mk += 1
	say(g, "THE MONSTER IS DEFEATED !")
	if g.mt[im] == 0 {
		say(g, "YOU FIND NO TREASURE")
	} else {
		say(g, "THERE IS A TREASURE !")
		it := g.mt[im]
		say(g, "%s", TREASURES[it - 1].desc)
		g.pt += g.tv[it]
		say(g, "IT IS WORTH %d GOLD PIECES.", g.tv[it])
		g.mt[im] = 0
	}
	if g.mk >= NM {
		say(g, "YOU HAVE DEFEATED ALL THE MONSTERS.")
		say(g, "THE GAME IS NOW COMPLETED")
		g.state = .Won
		return
	}
	g.state = .Command
}

hours :: proc(g: ^Game) -> int {return g.tm / 60}
