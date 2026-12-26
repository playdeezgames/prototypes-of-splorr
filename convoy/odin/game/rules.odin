package convoy

// Convoy, after the program by William Morris and John Cope (SoftSide, January 1981): Arctic convoys from Britain to
// Russia, 1941 and 1942. Load ships by what is needed, sail the map, fight aircraft and submarines, and do it again
// until the career is over. Pure rules; the three fights are in fights.odin.

COLS, ROWS :: 47, 11
SHIPS :: 15
CAREER :: 18

Cargo :: enum u8 {Fuel, Ammo, Tanks, Planes, Ore, Food, Grain, Timber}
CARGO := [Cargo]string{.Fuel = "FUEL", .Ammo = "AMMO", .Tanks = "TANKS", .Planes = "PLANES", .Ore = "ORE", .Food = "FOOD", .Grain = "GRAIN", .Timber = "TIMBER"}
Rank :: enum u8 {Lieutenant, Lt_Commander, Commander, Captain, Commodore}
RANK := [Rank]string{.Lieutenant = "LIEUTENANT", .Lt_Commander = "LT. COMMANDER", .Commander = "COMMANDER", .Captain = "CAPTAIN", .Commodore = "COMMODORE"}
Season :: enum u8 {Fall, Winter, Spring, Summer}
SEASON := [Season]string{.Fall = "FALL", .Winter = "WINTER", .Spring = "SPRING", .Summer = "SUMMER"}
Port :: enum u8 {Murmansk, Archangel}
PORT := [Port]string{.Murmansk = "MURMANSK", .Archangel = "ARCHANGEL"}

Phase :: enum u8 {
	Loading, // choosing cargoes, then a port
	Sea, // three moves a day
	Air, // a plane is crossing
	Radar, // closing on a submarine
	Sonar, // over it
	Rerun, // a torpedo has struck; another escort may try
	Repair, // a ship is damaged: slow down for it?
	Evening, // nothing more today: drill or sail on
	Port, // the voyage is over, one way or another
	Done, // so is the career
}

News :: enum u8 {
	None,
	Plane_Down,
	Bombs_Missed,
	Ship_Sunk, // these five name a cargo
	Ship_Damaged,
	Turned_Back,
	Limped_On,
	Lost_Behind,
	Repaired,
	Sub_Sunk,
	Sub_Escaped,
	Torpedo_Missed,
	Drill_Good,
	Drill_Bad,
	Quiet_Day,
}

Item :: struct {
	what:  News,
	cargo: Cargo,
}

Tally :: struct {
	sailed, sunk, damaged, back, subs, planes, delivered, points: int,
}

Game :: struct {
	// kept from voyage to voyage
	length:  int, // voyages in the career
	voyage:  int, // from 0
	points:  int, // the listing's "experience"
	rank:    Rank,
	need:    [Cargo]int,
	fallen:  bool, // Murmansk
	total:   Tally,
	rng:     u64,
	// this voyage
	phase:   Phase,
	ship:    [SHIPS]Cargo, // the first are the best protected
	ships:   int,
	escorts: int,
	port:    Port,
	at:      [2]int,
	day:     int,
	moves:   int, // left today
	slow:    bool,
	boat:    [4][2]int, // submarines, as last reported
	boats:   int,
	hunter:  int, // the one that attacks
	hurt:    int, // the damaged ship
	drilled: bool,
	log:     Tally,
	news:    [8]Item, // since the morning
	n_news:  int,
	before:  Rank,
	drill:   bool,
	planes:  int, // still to come today
	sub_due: bool,
	runs:    int, // escorts that may still try
	air:     Air,
	radar:   Radar,
	sonar:   Sonar,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

tell :: proc(g: ^Game, what: News, cargo := Cargo.Fuel) {
	if g.n_news == len(g.news) {
		copy(g.news[:], g.news[1:])
		g.n_news -= 1
	}
	g.news[g.n_news] = {what, cargo}
	g.n_news += 1
}

gain :: proc(g: ^Game, n: int) {
	was := g.points
	g.points = max(g.points + n, 0)
	g.log.points += g.points - was
}

start :: proc(g: ^Game, length: int, seed: u64) {
	g^ = {length = length, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
	for &n in g.need {n = 800 + rnd(g, 199)}
	begin(g)
}

begin :: proc(g: ^Game) {
	g.phase, g.ships, g.log, g.n_news, g.slow, g.drilled = .Loading, 0, {}, 0, false, false
	g.escorts = min(1 + int(g.rank), 4)
	g.before = g.rank
}

// Six seasons for a career, from the fall of 1941.
season_no :: proc(g: ^Game) -> int {return g.voyage * 6 / max(g.length, 6)}
season :: proc(g: ^Game) -> Season {return Season(season_no(g) % 4)}
year :: proc(g: ^Game) -> int {return season_no(g) < 2 ? 1941 : 1942}

// Line 3070: more than two needs above this, and Murmansk falls. It comes down voyage by voyage.
limit :: proc(g: ^Game) -> int {return 999 - g.voyage * 50}

critical :: proc(g: ^Game) -> (n: int) {
	for v in g.need {if v > limit(g) {n += 1}}
	return
}

// ---- loading ----

PER_SHIP :: 40

// What would still be needed if everything loaded arrived.
left_after :: proc(g: ^Game, c: Cargo) -> int {
	n := g.need[c]
	for s in g.ship[:g.ships] {if s == c {n -= PER_SHIP}}
	return max(n, 0)
}

load :: proc(g: ^Game, c: Cargo) -> bool {
	if g.phase != .Loading || g.ships == SHIPS || left_after(g, c) == 0 {return false}
	g.ship[g.ships] = c
	g.ships += 1
	return true
}

unload :: proc(g: ^Game) -> bool {
	if g.phase != .Loading || g.ships == 0 {return false}
	g.ships -= 1
	return true
}

// The rest by the greatest need.
fill :: proc(g: ^Game) {
	for g.ships < SHIPS {
		best := Cargo.Fuel
		for c in Cargo {if left_after(g, c) > left_after(g, best) {best = c}}
		if !load(g, best) {return}
	}
}

START :: [2]int{7, 9}
HARBOR := [Port][2]int{.Murmansk = {35, 2}, .Archangel = {41, 2}}
DUE := [Port]int{.Murmansk = 10, .Archangel = 12} // days

sail :: proc(g: ^Game, port: Port) -> bool {
	if g.phase != .Loading || g.ships == 0 || port == .Murmansk && g.fallen {return false}
	g.phase, g.port, g.at, g.day, g.moves = .Sea, port, START, 1, 3
	g.log.sailed = g.ships
	// 500 and 790: for the size of the convoy, and for putting what matters where it is safe
	bonus := g.ships * 10 + g.escorts * 20
	for s, i in g.ship[:g.ships] {bonus += g.need[s] * (8 - int(s)) * (SHIPS - i) / 10000}
	gain(g, bonus)
	g.boats = min(3 + g.voyage * 2 / max(g.length, 6), 4)
	for i in 0 ..< g.boats {
		for {
			p := [2]int{10 + rnd(g, 24), rnd(g, 8)}
			if open(g, p) && far(p, START) > 6 {g.boat[i] = p; break}
		}
	}
	return true
}

// ---- the map ----

LAND := [ROWS]string {
	"...............................................",
	"...............................................",
	".............................######M#####A#####",
	"..####....................#####################",
	".######..................######################",
	"..###...................#######################",
	".....................##########################",
	"..................#############################",
	"..................#############################",
	"........####......#############################",
	"........######....#############################",
}
BASES := [?][2]int{{19, 7}, {24, 5}, {27, 3}, {32, 2}}

ice :: proc(s: Season, p: [2]int) -> bool {
	x, y := p.x, p.y
	switch s {
	case .Fall, .Spring:
		return y == 0 && (x >= 8 && x <= 16 || x >= 28 && x <= 36)
	case .Winter:
		return y == 0 || y == 1 && (x <= 22 || x >= 42) || y == 2 && x <= 17 || y == 3 && x >= 6 && x <= 10
	case .Summer:
	}
	return false
}

on_map :: proc(p: [2]int) -> bool {return p.x >= 0 && p.y >= 0 && p.x < COLS && p.y < ROWS}
// Water that ships can use.
open :: proc(g: ^Game, p: [2]int) -> bool {return on_map(p) && LAND[p.y][p.x] == '.' && !ice(season(g), p)}
far :: proc(a, b: [2]int) -> int {return max(abs(a.x - b.x), abs(a.y - b.y))}

can_move :: proc(g: ^Game, d: [2]int) -> bool {
	p := g.at + d
	return g.phase == .Sea && d != {} && (open(g, p) || p == HARBOR[g.port])
}

// One step; {0, 0} waits a turn.
move :: proc(g: ^Game, d: [2]int) -> bool {
	if g.phase != .Sea || d != {} && !can_move(g, d) {return false}
	g.at += d
	if g.at == HARBOR[g.port] {
		arrive(g)
		return true
	}
	g.moves -= 1
	if g.moves == 0 {night(g)}
	return true
}

// In a hundred: how likely aircraft are to find a convoy here.
air_risk :: proc(g: ^Game, p: [2]int) -> int {
	d := 99
	for b in BASES {d = min(d, far(b, p))}
	n := d <= 2 ? 50 : d <= 4 ? 35 : d <= 7 ? 20 : d <= 10 ? 8 : 0
	return season(g) == .Winter ? n * 6 / 10 : season(g) == .Summer ? n * 12 / 10 : n
}

night :: proc(g: ^Game) {
	g.n_news, g.drill, g.drilled = 0, false, false
	if g.slow && rnd(g, 2) == 0 {
		g.slow = false
		tell(g, .Repaired)
	}
	// the submarines: toward the convoy when they are near it
	g.sub_due = false
	for i in 0 ..< g.boats {
		b := &g.boat[i]
		close := far(b^, g.at) <= 6 && rnd(g, 10) < 6
		for _ in 0 ..< (close ? 2 : 1) {
			d := close ? [2]int{sgn(g.at.x - b.x), sgn(g.at.y - b.y)} : [2]int{rnd(g, 3) - 1, rnd(g, 3) - 1}
			if q := b^ + d; open(g, q) && q != g.at {b^ = q}
		}
		if far(b^, g.at) <= 1 && rnd(g, 10) < 7 && !g.sub_due {g.sub_due, g.hunter = true, i}
	}
	if rnd(g, 100) < air_risk(g, g.at) {
		g.planes = 1 + rnd(g, clamp(g.ships / (3 * g.escorts), 1, 4))
		air_begin(g)
	} else {next_threat(g)}
}

sgn :: proc(n: int) -> int {return n > 0 ? 1 : n < 0 ? -1 : 0}

// After the aircraft the submarine, and after that the evening.
next_threat :: proc(g: ^Game) {
	switch {
	case g.ships == 0:
		arrive(g)
	case g.planes > 0:
		air_begin(g)
	case g.sub_due:
		g.sub_due = false
		g.runs = g.escorts
		radar_begin(g)
	case:
		if g.n_news == 0 {tell(g, .Quiet_Day)}
		g.phase = .Evening
	}
}

// One drill an evening.
drill_air :: proc(g: ^Game) -> bool {
	if g.phase != .Evening || g.drilled {return false}
	g.drill, g.drilled, g.planes = true, true, 1
	air_begin(g)
	return true
}

drill_sub :: proc(g: ^Game) -> bool {
	if g.phase != .Evening || g.drilled {return false}
	g.drill, g.drilled = true, true
	radar_begin(g)
	return true
}

morning :: proc(g: ^Game) -> bool {
	if g.phase != .Evening {return false}
	g.phase, g.drill, g.n_news = .Sea, false, 0
	g.day += 1
	g.moves = g.slow ? 2 : 3
	return true
}

// ---- what can happen to a ship ----

// Three in the middle, six around them, six outside.
weight :: proc(i: int) -> int {return i < 3 ? 1 : i < 9 ? 2 : 4}

victim :: proc(g: ^Game) -> int {
	sum := 0
	for i in 0 ..< g.ships {sum += weight(i)}
	n := rnd(g, sum)
	for i in 0 ..< g.ships {
		n -= weight(i)
		if n < 0 {return i}
	}
	return 0
}

remove :: proc(g: ^Game, i: int) {
	copy(g.ship[i:g.ships - 1], g.ship[i + 1:g.ships])
	g.ships -= 1
}

sink :: proc(g: ^Game, i: int, what := News.Ship_Sunk) {
	tell(g, what, g.ship[i])
	remove(g, i)
	g.log.sunk += 1
	gain(g, -100)
}

// Fuel and ammunition never stand a hit; the others mostly do, but not if the convoy is already nursing one.
bomb :: proc(g: ^Game) {
	i := victim(g)
	if g.ship[i] <= .Ammo || g.slow || rnd(g, 4) == 0 {
		sink(g, i)
		next_threat(g)
		return
	}
	g.log.damaged += 1
	gain(g, -15)
	tell(g, .Ship_Damaged, g.ship[i])
	g.hurt, g.phase = i, .Repair
}

// Slow down for the damaged ship, or leave it to its fate.
repair :: proc(g: ^Game, wait: bool) -> bool {
	if g.phase != .Repair {return false}
	if wait {g.slow = true} else {
		switch rnd(g, 4) {
		case 0, 1:
			tell(g, .Turned_Back, g.ship[g.hurt])
			remove(g, g.hurt)
			g.log.back += 1
		case 2:
			sink(g, g.hurt, .Lost_Behind)
		case 3:
			tell(g, .Limped_On, g.ship[g.hurt])
			gain(g, 20)
		}
	}
	next_threat(g)
	return true
}

// ---- the end of a voyage ----

arrive :: proc(g: ^Game) {
	g.phase = .Port
	if g.ships > 0 {
		gain(g, -max(g.day - DUE[g.port], 0) * 250)
		if g.port == .Archangel && !g.fallen {gain(g, 300)}
		// 4020: a cargo is worth what it is needed
		for s in g.ship[:g.ships] {
			gain(g, g.need[s] * 100 / limit(g))
			g.need[s] = max(g.need[s] - PER_SHIP, 0)
		}
		g.log.delivered = g.ships
	}
	unmet := 0
	for n in g.need {unmet += n * n / 10000}
	gain(g, -unmet)
	g.total.sailed += g.log.sailed
	g.total.sunk += g.log.sunk
	g.total.back += g.log.back
	g.total.damaged += g.log.damaged
	g.total.subs += g.log.subs
	g.total.planes += g.log.planes
	g.total.delivered += g.log.delivered
	// 6000: up at every step, down only when well below it
	step := rank_step(g)
	up := Rank(min(g.points / step, 4))
	if up > g.rank {g.rank = up} else if g.rank > .Lieutenant && g.points < int(g.rank) * step - step / 5 {g.rank = Rank(int(g.rank) - 1)}
}

rank_step :: proc(g: ^Game) -> int {return g.length == CAREER ? 10000 : 600 * g.length + 200}

// On to the next voyage; the needs have grown meanwhile. Reports whether Murmansk fell just now.
next_voyage :: proc(g: ^Game) -> (fell: bool) {
	if g.phase != .Port {return false}
	g.voyage += 1
	if g.voyage >= g.length {
		g.phase = .Done
		return false
	}
	for &n in g.need {n = min(n + 1 + rnd(g, 50), 999)}
	if !g.fallen && critical(g) > 2 {g.fallen, fell = true, true}
	begin(g)
	return
}
