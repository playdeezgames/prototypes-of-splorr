package catacombs

// Catacombs of the Phantoms, after Tom Plassman's program for the Atari (SoftSide, June 1981). Sixty rooms, fifteen to
// a level and four levels, joined by tunnels and a few stairs. Fight what is in a room before you open its chest, drink
// at the fountains to turn experience into strength, talk to phantoms who may help or harm, and get out by room 0 with
// your gold, or beat the giants who guard the Golden Goddess of Power and wish yourself home.
// New here: the map is always in one piece and has a fountain on every level, and worms do not spoil other stairs.

ROOMS :: 60
LEVEL :: 15
START :: 7
GODDESS_WORTH :: 2000

Foe :: enum {None, Goblin, Wolf, Orc, Bear, Ogre, Troll, Gargoyle, Demon, Giant}
Trap :: enum {None, Blade, Fire, Boulder, Gas}
Ghost :: enum {None, Tremor, Mirror, Thief, Vial, Slate}
End :: enum {None, Left, Wished, Dead}

Room :: struct {
	foe:      Foe,
	hp, ag:   int,
	vigor:    int,
	gold:     int, // in the chest
	trap:     Trap,
	bite:     int, // how bad the trap is
	ghost:    Ghost,
	fountain: bool,
	seen:     bool, // you have been here
}

Kind :: enum {
	None, Came, Hurt_Running, Escaped, Blows, Foe_First, Killed, Another_Giant, Goddess,
	Gold, Snapped, Dodged, Trapped, Drank, Dry, No_Thirst,
	Tremor, Mirror, Stabbed, Vial, Slate, Mirror_Fails, Mirror_Shows, Healing_At, No_Healing, Dug, Stoned, Dead,
}
// What just happened, for the page to put into words; a and b are its numbers.
Note :: struct {
	kind: Kind,
	a, b: int,
}

Game :: struct {
	room:     [ROOMS]Room,
	tunnel:   [ROOMS][ROOMS]bool,
	stair:    [ROOMS][ROOMS]bool,
	known:    [ROOMS][ROOMS]bool, // ways you have seen from one of their ends
	goddess:  int, // her room
	shown:    bool, // you know where she is
	giants:   int, // still alive there
	hers:     bool, // the goddess is yours
	at:       int,
	strength: int,
	agility:  int,
	exp:      int,
	gold:     int,
	worms:    int,
	mirror:   bool,
	vials:    int,
	slate:    int,
	// for as long as you stay in the room
	opened:   bool,
	looked:   bool,
	drinks:   int, // before the fountain runs dry
	drank:    bool,
	note:     [4]Note,
	notes:    int,
	slain:    int,
	turns:    int,
	end:      End,
	rng:      u64,
}

roll :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(max(n, 1)))
}
chance :: proc(g: ^Game, percent: int) -> bool {return roll(g, 100) < percent}
depth :: proc(room: int) -> int {return room / LEVEL + 1}

@(private)
say :: proc(g: ^Game, k: Kind, a := 0, b := 0) {
	if g.notes < len(g.note) {g.note[g.notes] = {k, a, b}; g.notes += 1}
}

@(private)
dig :: proc(g: ^Game) {
	// two rooms of a level are joined when they share one of their five marks
	mark: [ROOMS][5]int
	for &m in mark {for &v in m {v = roll(g, 50)}}
	g.tunnel = {}
	for a in 0 ..< ROOMS {
		for b in a + 1 ..< ROOMS {
			if depth(a) != depth(b) {continue}
			share := false
			for x in mark[a] {for y in mark[b] {share |= x == y}}
			g.tunnel[a][b], g.tunnel[b][a] = share, share
		}
	}
}

// How many rooms can be walked to from the start.
reach :: proc(g: ^Game) -> (n: int) {
	been: [ROOMS]bool
	todo: [ROOMS]int
	been[START] = true
	todo[0] = START
	n = 1
	for i := 0; i < n; i += 1 {
		for b in 0 ..< ROOMS {
			if !been[b] && (g.tunnel[todo[i]][b] || g.stair[todo[i]][b]) {been[b] = true; todo[n] = b; n += 1}
		}
	}
	return
}

arm :: proc(g: ^Game, i: int, foe: Foe, vigor: int) {
	r := &g.room[i]
	t := int(foe)
	r.foe, r.vigor = foe, vigor
	r.hp = vigor * t * depth(i) + t
	r.ag = abs(vigor - t) * depth(i)
	if foe == .Giant {r.ag += 21}
}

start :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed | 1, at = START, strength = 100, agility = 12, worms = 3}
	for _ in 0 ..< 8 {roll(g, 2)}
	for {
		dig(g)
		g.stair = {}
		mark: [ROOMS]int
		for &m in mark {m = roll(g, 60)}
		for a in 0 ..< ROOMS - LEVEL {
			for b in (a / LEVEL + 1) * LEVEL ..< (a / LEVEL + 2) * LEVEL {
				if mark[a] == mark[b] {g.stair[a][b] = true; g.stair[b][a] = true}
			}
		}
		if reach(g) == ROOMS {break}
	}
	g.goddess = 30 + roll(g, 30)
	g.giants = 1 + roll(g, 3)
	for &r, i in g.room {
		n := roll(g, 90)
		if n >= 10 && i != START {arm(g, i, Foe(n / 10), n % 10)}
		gold := 1 + roll(g, 46)
		if gold <= 30 {r.gold = gold * depth(i) * 2}
		n = roll(g, 50)
		if n >= 10 && n % 10 <= 5 {r.trap, r.bite = Trap(n / 10), n % 10}
		switch roll(g, 18) {
		case 0: r.ghost = .Tremor
		case 1: r.ghost = .Mirror
		case 2 ..= 4: r.ghost = .Thief
		case 5: r.ghost = .Vial
		case 6, 7: r.ghost = .Slate
		}
	}
	for l in 0 ..< 4 {
		// one fountain a level for certain, and sometimes another
		for _ in 0 ..< 1 + int(chance(g, 40)) {
			i := l * LEVEL + roll(g, LEVEL)
			if i != g.goddess {g.room[i].fountain = true; g.room[i].ghost = .None} else {g.room[l * LEVEL + (i + 1) % LEVEL].fountain = true}
		}
	}
	h := &g.room[g.goddess]
	h^ = {}
	arm(g, g.goddess, .Giant, 9)
	enter(g, START)
}

@(private)
enter :: proc(g: ^Game, to: int) {
	g.at = to
	g.opened, g.looked, g.drank = false, false, false
	g.drinks = 1 + roll(g, 3)
	g.room[to].seen = true
	if to == g.goddess {g.shown = true}
	look(g)
	say(g, .Came, to)
}
@(private)
look :: proc(g: ^Game) {
	for b in 0 ..< ROOMS {
		if g.tunnel[g.at][b] || g.stair[g.at][b] {g.known[g.at][b] = true; g.known[b][g.at] = true}
	}
}

here :: proc(g: ^Game) -> ^Room {return &g.room[g.at]}
open :: proc(g: ^Game, to: int) -> bool {return g.tunnel[g.at][to] || g.stair[g.at][to]}

@(private)
act :: proc(g: ^Game) -> bool {
	if g.end != .None {return false}
	g.notes = 0
	g.turns += 1
	return true
}
@(private)
ail :: proc(g: ^Game) {
	if g.strength > 0 {return}
	g.strength = 0
	g.end = .Dead
	say(g, .Dead)
}

move :: proc(g: ^Game, to: int) {
	if to < 0 || to >= ROOMS || !open(g, to) || !act(g) {return}
	r := here(g)
	if r.foe != .None {
		if chance(g, 50) {
			d := 1 + roll(g, r.hp / 3)
			g.strength -= d
			say(g, .Hurt_Running, int(r.foe), d)
			ail(g)
			if g.end != .None {return}
		} else {say(g, .Escaped, int(r.foe))}
	}
	enter(g, to)
}

// One exchange of blows. Whoever is nimbler gets the whole of their blow in, the other only part.
fight :: proc(g: ^Game) {
	r := here(g)
	if r.foe == .None || !act(g) {return}
	yours := roll(g, g.strength) + g.agility / 3
	its := roll(g, r.hp) + r.ag / 2
	if r.ag > g.agility {
		yours = roll(g, yours)
		say(g, .Foe_First, yours, its)
	} else {
		its = roll(g, its)
		say(g, .Blows, yours, its)
	}
	// a foe struck dead by the nimbler one does not strike back
	if r.ag <= g.agility && yours >= r.hp {its = 0; g.note[g.notes - 1].b = 0}
	r.hp -= yours
	g.strength -= its
	ail(g)
	if g.end != .None || r.hp > 0 {return}
	g.exp += int(r.foe) * 5 + r.vigor
	g.slain += 1
	say(g, .Killed, int(r.foe), int(r.foe) * 5 + r.vigor)
	r.foe, r.hp = .None, 0
	if g.at == g.goddess {
		g.giants -= 1
		if g.giants > 0 {arm(g, g.at, .Giant, 9); say(g, .Another_Giant)} else {g.hers = true; say(g, .Goddess)}
	}
}

chest :: proc(g: ^Game) -> bool {return here(g).foe == .None && here(g).gold > 0 && !g.opened}
take :: proc(g: ^Game) {
	if !chest(g) || !act(g) {return}
	r := here(g)
	if r.trap != .None {
		// the chances of getting clear, and what it costs in agility
		clear := [Trap]int{.None = 100, .Blade = 60, .Fire = 40, .Boulder = 45, .Gas = 25}
		slow := [Trap]int{.None = 0, .Blade = 0, .Fire = 1, .Boulder = 2, .Gas = 3}
		if chance(g, clear[r.trap]) {say(g, .Dodged, int(r.trap))} else {
			d := r.bite * depth(g.at) + int(r.trap)
			g.strength -= d
			g.agility = max(g.agility - slow[r.trap], 1)
			say(g, .Trapped, int(r.trap), d)
			ail(g)
		}
		r.trap = .None
		if g.end != .None {return}
	}
	got := min(roll(g, r.gold) + g.agility, r.gold)
	r.gold -= got
	g.gold += got
	g.opened = true
	say(g, .Gold, got)
	if r.gold > 0 {say(g, .Snapped)}
}

fountain :: proc(g: ^Game) -> bool {return here(g).fountain && here(g).foe == .None}
drink :: proc(g: ^Game) {
	if !fountain(g) || !act(g) {return}
	if g.exp < 1 {say(g, .No_Thirst); return}
	if g.drinks == 0 {here(g).fountain = false; say(g, .Dry); return}
	nimble, strong := 0, 0
	if !g.drank && g.exp > 5 {g.exp -= 5; nimble = 5}
	if g.exp <= 50 {strong = g.exp; g.exp = 0} else {
		strong = 50 + 15 * depth(g.at)
		g.exp -= 50
	}
	g.agility += nimble
	g.strength += strong
	g.drinks -= 1
	g.drank = true
	say(g, .Drank, strong, nimble)
}

phantom :: proc(g: ^Game) -> bool {return here(g).ghost != .None && here(g).foe == .None}
talk :: proc(g: ^Game) {
	if !phantom(g) || !act(g) {return}
	k := here(g).ghost
	here(g).ghost = .None
	switch k {
	case .None:
	case .Tremor:
		// every tunnel falls in and others open; never one that cuts the place in two
		for {dig(g); if reach(g) == ROOMS {break}}
		g.known = {}
		for a in 0 ..< ROOMS {for b in 0 ..< ROOMS {if g.stair[a][b] && (g.room[a].seen || g.room[b].seen) {g.known[a][b] = true}}}
		look(g)
		say(g, .Tremor)
	case .Mirror: g.mirror = true; say(g, .Mirror)
	case .Thief:
		d, c := roll(g, g.strength / 2), g.gold / 4
		g.strength -= d
		g.gold -= c
		g.agility = max(g.agility - 2, 1)
		say(g, .Stabbed, d, c)
		ail(g)
	case .Vial: g.vials += 1; say(g, .Vial)
	case .Slate: g.slate += 2; say(g, .Slate)
	}
}

look_in_mirror :: proc(g: ^Game) {
	if !g.mirror || g.looked || g.shown || !act(g) {return}
	g.looked = true
	if chance(g, 55) {say(g, .Mirror_Fails); return}
	g.shown = true
	say(g, .Mirror_Shows, g.goddess)
}

// The slate tells of the first fountain on this level.
read_slate :: proc(g: ^Game) {
	if g.slate < 1 || !act(g) {return}
	g.slate -= 1
	first := (depth(g.at) - 1) * LEVEL
	for i in first ..< first + LEVEL {if g.room[i].fountain {say(g, .Healing_At, i); return}}
	say(g, .No_Healing)
}

use_vial :: proc(g: ^Game) {
	if g.vials < 1 || here(g).foe != .Gargoyle || !act(g) {return}
	g.vials -= 1
	here(g).foe, here(g).hp = .None, 0
	g.slain += 1
	say(g, .Stoned)
}

can_dig :: proc(g: ^Game) -> bool {return g.worms > 0 && g.at + LEVEL < ROOMS && !g.stair[g.at][g.at + LEVEL]}
worm :: proc(g: ^Game) {
	if !can_dig(g) || !act(g) {return}
	g.worms -= 1
	to := g.at + LEVEL
	g.stair[g.at][to], g.stair[to][g.at] = true, true
	look(g)
	say(g, .Dug, to)
}

can_leave :: proc(g: ^Game) -> bool {return g.at == 0 || g.at == g.goddess && g.hers}
leave :: proc(g: ^Game) {
	if !can_leave(g) || !act(g) {return}
	g.end = g.at == 0 ? .Left : .Wished
}

score :: proc(g: ^Game) -> int {return g.end == .Dead ? 0 : g.gold + (g.hers ? GODDESS_WORTH : 0)}
