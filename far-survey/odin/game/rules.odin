package far_survey

// Far Survey. After "Star Trek III.4" by Lance Micklus (SoftSide, May 1980; his version of November 1979).
// A survey ship charts 192 regions of space (8 by 8 by 3), looks for five living worlds, deals with twenty
// raiders, and reports home by day 300.
// From the listing: what lies where (the DATA of lines 30340 to 30540), the pulsar and the noise round it (lines
// 1140 to 1260), the jump's cost and time (lines 5800 to 5940), beams, torpedoes and return fire (lines 4320 to
// 4660 and 6400 to 6700), damage and repair (lines 3960 to 4240), what each turn costs (line 2480), storms,
// docking, and the score (lines 2700 to 2820).
// Readings: looking at the charts, the ship's condition and changing the alert take no turn. A jump into a
// danger you have charted is refused. A star swallows a torpedo; hitting a base or a planet ends your command,
// as printed. The repair order of the listing runs by accident for eleven rounds; here it is six and takes a day.
// The alert turns part of every hit aside, a quarter at yellow and half at red; the article promises it, but in
// the listing it only spares the ship's systems. The ship stops in front of what is in its way, so nothing is rammed.
// New here: a short survey of 50 regions. Names and world are new.
// Pure rules: no platform imports.

import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"

MAX :: 192
FULL_POWER :: 4000
TORPEDOES :: 3

Size :: enum {
	Short,
	Full, // as printed
}
SIDE := [Size]int{.Short = 5, .Full = 8}
DEEP := [Size]int{.Short = 2, .Full = 3}
DAYS := [Size]f64{.Short = 70, .Full = 300}
RAIDERS := [Size]int{.Short = 7, .Full = 20}
WORLDS := [Size]int{.Short = 2, .Full = 5}

Kind :: enum {
	Plain,
	Living, // a living world, not yet visited
	Visited, // a living world, surveyed
	Home,
	Black_Hole,
	Blue_Giant,
	Pulsar,
}

Region :: struct {
	raiders, bases, stars, planets: int, // planets counts the living one
	kind:                           Kind,
	noise:                          bool, // next to the pulsar: the long scan cannot read it
	seen:                           bool,
	been:                           bool, // only going there tells whether a planet is a living world
}

Thing :: enum {
	Empty,
	Raider,
	Base,
	Star,
	Planet,
	World, // living
}

System :: enum {
	Reports, // whether you are told what is broken
	Science, // tells planets apart, reads the raiders' power
	Computer, // the chart
	Long_Scan,
	Short_Scan,
	Engines,
	Jump,
	Beams,
	Torpedoes,
}

What :: enum {
	Entered,
	Scanned,
	Docked, // at a base: x, y
	Orbit,
	Surveyed,
	Blocked,
	Edge, // of the charted space; n: power lost
	Raider_Hit, // x, y, n
	Raider_Missed,
	Raider_Gone,
	You_Hit, // x, y: who; n
	You_Missed,
	Broken, // sys
	Mended,
	Torpedo_Star,
	Torpedo_Past,
	Storm,
	Red_Alert,
	Come_Home,
	Nothing_In_Sight,
	Lost,
}

Event :: struct {
	what:       What,
	x, y, n:    int,
	sys:        System,
}

End :: enum {
	Going,
	Reported, // home again
	No_Power,
	In_Battle,
	Black_Hole,
	Blue_Giant,
	Pulsar,
	Dismissed, // you hit a base or a planet
}

Game :: struct {
	size:      Size,
	end:       End,
	regions:   [MAX]Region,
	at:        int, // region
	x, y:      int, // place in it
	here:      [8][8]Thing, // [y][x]
	force:     [8][8]int, // a raider's power
	alert:     int, // 1 green, 2 yellow, 3 red
	power:     int,
	torpedoes: int,
	day:       f64,
	broken:    [System]int, // 0 works, else rounds of repair
	sunk:      int,
	warned:    bool,
	log:       [dynamic; 40]Event,
	rng:       u64,
}

next :: proc(g: ^Game) -> f64 {
	g.rng += 0x9E3779B97F4A7C15
	z := g.rng
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	z ~= z >> 31
	return f64(z >> 11) / f64(1 << 53)
}

rnd :: proc(g: ^Game, n: int) -> int {return int(next(g) * f64(max(n, 1))) + 1}

say :: proc(g: ^Game, what: What, x := 0, y := 0, n := 0, sys := System.Reports) {
	append(&g.log, Event{what, x, y, n, sys})
}

// ---- where things are ----

index :: proc(size: Size, x, y, z: int) -> int {
	s := SIDE[size]
	if x < 0 || y < 0 || z < 0 || x >= s || y >= s || z >= DEEP[size] {return -1}
	return (z * s + y) * s + x
}

place :: proc(size: Size, i: int) -> (x, y, z: int) {
	s := SIDE[size]
	return i % s, i / s % s, i / (s * s)
}

regions :: proc(size: Size) -> int {return SIDE[size] * SIDE[size] * DEEP[size]}

home :: proc(size: Size) -> int {return regions(size) - 1}

void :: proc(r: Region) -> bool {
	return r.kind == .Plain && r.raiders + r.bases + r.stars + r.planets == 0
}

Cast :: struct {
	raiders, bases, stars, planets: int,
	kind:                           Kind,
}

// raiders, bases, stars, planets. The full list is the listing's DATA.
LURKERS := [?]Cast{{3, 0, 1, 1, .Plain}, {3, 1, 1, 1, .Plain}, {3, 0, 1, 0, .Plain}, {2, 0, 1, 2, .Plain}, {2, 0, 2, 0, .Plain}, {2, 0, 0, 0, .Plain}, {1, 0, 0, 0, .Plain}, {1, 0, 1, 1, .Plain}, {1, 0, 2, 1, .Plain}, {1, 0, 3, 2, .Plain}, {1, 0, 2, 2, .Plain}}
OTHERS := [?]Cast {
	{0, 1, 1, 1, .Living}, {0, 0, 1, 1, .Living}, {0, 0, 1, 1, .Living}, {0, 0, 1, 1, .Living}, {0, 0, 1, 1, .Living},
	{0, 1, 1, 1, .Plain}, {0, 1, 1, 1, .Plain}, {0, 1, 2, 1, .Plain}, {0, 1, 1, 2, .Plain}, {0, 1, 1, 2, .Plain},
	{0, 0, 0, 0, .Blue_Giant}, {0, 0, 0, 0, .Blue_Giant}, {0, 0, 0, 0, .Black_Hole}, {0, 0, 0, 0, .Black_Hole},
	{0, 0, 1, 2, .Plain}, {0, 0, 1, 2, .Plain}, {0, 0, 2, 1, .Plain}, {0, 0, 2, 1, .Plain}, {0, 0, 3, 1, .Plain}, {0, 0, 3, 1, .Plain}, {0, 0, 3, 2, .Plain}, {0, 0, 3, 2, .Plain}, {0, 0, 2, 2, .Plain}, {0, 0, 2, 2, .Plain},
	{0, 0, 1, 2, .Plain}, {0, 0, 1, 2, .Plain}, {0, 0, 2, 1, .Plain}, {0, 0, 2, 1, .Plain}, {0, 0, 3, 1, .Plain}, {0, 0, 3, 1, .Plain}, {0, 0, 3, 2, .Plain}, {0, 0, 3, 2, .Plain}, {0, 0, 2, 2, .Plain}, {0, 0, 2, 2, .Plain},
}
SHORT := [?]Cast {
	{3, 0, 1, 1, .Plain}, {2, 0, 1, 2, .Plain}, {1, 0, 2, 1, .Plain}, {1, 0, 0, 0, .Plain},
	{0, 1, 1, 1, .Living}, {0, 0, 1, 1, .Living}, {0, 1, 1, 2, .Plain}, {0, 0, 0, 0, .Blue_Giant}, {0, 0, 0, 0, .Black_Hole},
	{0, 0, 1, 2, .Plain}, {0, 0, 2, 1, .Plain}, {0, 0, 3, 1, .Plain}, {0, 0, 2, 2, .Plain}, {0, 0, 1, 1, .Plain},
}

begin :: proc(g: ^Game, size: Size, seed: u64) {
	g^ = {size = size, rng = seed, alert = 1, power = FULL_POWER, torpedoes = TORPEDOES, x = 3, y = 3}
	n, h := regions(size), home(size)
	taken: [MAX]bool
	taken[h] = true
	g.regions[h] = {bases = 1, kind = .Home}
	put :: proc(g: ^Game, taken: ^[MAX]bool, n: int, c: Cast) {
		for {
			p := rnd(g, n) - 1
			if taken[p] {continue}
			taken[p] = true
			g.regions[p] = {raiders = c.raiders, bases = c.bases, stars = c.stars, planets = c.planets, kind = c.kind}
			return
		}
	}
	if size == .Short {
		for c in SHORT {put(g, &taken, n, c)}
	} else {
		for c in LURKERS {put(g, &taken, n, c)}
		// the pulsar: never near home, and only raiders are found in the noise round it
		p := rnd(g, 150) - 1
		for taken[p] {p = rnd(g, 150) - 1}
		taken[p] = true
		g.regions[p] = {kind = .Pulsar}
		x, y, z := place(size, p)
		for d in 0 ..< 27 {
			q := index(size, x + d % 3 - 1, y + d / 3 % 3 - 1, z + d / 9 - 1)
			if q >= 0 && q != p && q != h {
				g.regions[q].noise = true
				taken[q] = true
			}
		}
		for c in OTHERS {put(g, &taken, n, c)}
	}
	g.at = h
	enter(g)
}

// ---- the region the ship is in ----

inside :: proc(x, y: int) -> bool {return x >= 0 && y >= 0 && x < 8 && y < 8}

enter :: proc(g: ^Game) {
	r := &g.regions[g.at]
	#partial switch r.kind {
	case .Black_Hole:
		g.end = .Black_Hole
	case .Blue_Giant:
		g.end = .Blue_Giant
	case .Pulsar:
		g.end = .Pulsar
	}
	if g.end != .Going {
		say(g, .Lost)
		return
	}
	r.seen, r.been = true, true
	g.here, g.force = {}, {}
	// nothing is ever next to anything else
	put :: proc(g: ^Game, t: Thing, force := 0) {
		look: for {
			x, y := rnd(g, 8) - 1, rnd(g, 8) - 1
			for j in y - 1 ..= y + 1 {
				for i in x - 1 ..= x + 1 {if inside(i, j) && (g.here[j][i] != .Empty || i == g.x && j == g.y) {continue look}}
			}
			g.here[y][x], g.force[y][x] = t, force
			return
		}
	}
	living := r.kind == .Living || r.kind == .Visited
	for _ in 0 ..< r.raiders {put(g, .Raider, rnd(g, 1500) + 250)}
	for _ in 0 ..< r.bases {put(g, .Base)}
	for _ in 0 ..< r.stars {put(g, .Star)}
	for _ in 0 ..< r.planets - (living ? 1 : 0) {put(g, .Planet)}
	if living {put(g, .World)}
	say(g, .Entered)
}

works :: proc(g: ^Game, s: System) -> bool {return g.broken[s] == 0}

// The places a shot from a to b goes through, up to the edge if on is set. Stops at the first thing it meets.
trace :: proc(g: ^Game, ax, ay, bx, by: int, on: bool) -> (x, y, steps: int, met: bool) {
	dx, dy := f64(bx - ax), f64(by - ay)
	long := max(abs(dx), abs(dy))
	if long == 0 {return ax, ay, 0, false}
	fx, fy := f64(ax), f64(ay)
	x, y = ax, ay
	for {
		fx += dx / long
		fy += dy / long
		i, j := int(math.floor(fx + 0.5)), int(math.floor(fy + 0.5))
		if !inside(i, j) {return x, y, steps, false}
		x, y = i, j
		steps += 1
		if g.here[y][x] != .Empty || x == g.x && y == g.y {return x, y, steps, true}
		if !on && x == bx && y == by {return x, y, steps, false}
	}
}

sees :: proc(g: ^Game, x, y: int) -> bool {
	i, j, _, met := trace(g, g.x, g.y, x, y, false)
	return met && i == x && j == y
}

// How much of a shot is left after so many steps: four times what was paid, less four tenths a step.
arrives :: proc(q, steps: int) -> int {return int(f64(q) * 4 * math.pow(0.6, f64(steps)))}

far :: proc(g: ^Game, x, y: int) -> int {return max(abs(x - g.x), abs(y - g.y))}

raiders_here :: proc(g: ^Game) -> int {return g.regions[g.at].raiders}

// ---- orders: each returns whether it was carried out ----

open :: proc(g: ^Game) -> bool {
	if g.end != .Going {return false}
	clear(&g.log)
	return true
}

// Charts the regions round the ship.
scan :: proc(g: ^Game) -> bool {
	if !open(g) || !works(g, .Long_Scan) {return false}
	x, y, z := place(g.size, g.at)
	n := 0
	for d in 0 ..< 27 {
		q := index(g.size, x + d % 3 - 1, y + d / 3 % 3 - 1, z + d / 9 - 1)
		if q >= 0 && !g.regions[q].noise && !g.regions[q].seen {
			g.regions[q].seen = true
			n += 1
		}
	}
	say(g, .Scanned, 0, 0, n)
	turn(g)
	return true
}

jump_cost :: proc(g: ^Game, to, speed: int) -> (power: int, days: f64) {
	ax, ay, az := place(g.size, g.at)
	bx, by, bz := place(g.size, to)
	d := f64((ax - bx) * (ax - bx) + (ay - by) * (ay - by) + (az - bz) * (az - bz))
	return int(math.sqrt(d) * f64(speed * speed * speed)), 2 * d / f64(speed)
}

deadly :: proc(r: Region) -> bool {return r.kind == .Black_Hole || r.kind == .Blue_Giant || r.kind == .Pulsar}

can_jump :: proc(g: ^Game, to, speed: int) -> bool {
	if g.end != .Going || !works(g, .Jump) || to == g.at || to < 0 || to >= regions(g.size) || speed < 1 || speed > 8 {return false}
	if g.regions[to].seen && deadly(g.regions[to]) {return false}
	p, _ := jump_cost(g, to, speed)
	return g.power - 100 > p
}

jump :: proc(g: ^Game, to, speed: int) -> bool {
	if !can_jump(g, to, speed) || !open(g) {return false}
	p, d := jump_cost(g, to, speed)
	g.power -= p
	g.day += d
	mend(g, int(d / 2))
	g.at = to
	enter(g)
	if g.end == .Going {turn(g)}
	return true
}

// Goes in a straight line to a place in the region, docking or going into orbit if something is there.
fly :: proc(g: ^Game, x, y: int) -> bool {
	if !inside(x, y) || x == g.x && y == g.y || !works(g, .Engines) || !open(g) {return false}
	i, j, steps, met := trace(g, g.x, g.y, x, y, false)
	if met {
		if steps == 1 && g.here[j][i] == .Raider || steps == 1 && (i != x || j != y) {
			say(g, .Blocked, i, j)
			return false
		}
		// stop one short of it
		if steps > 1 {
			dx, dy := f64(x - g.x), f64(y - g.y)
			long := max(abs(dx), abs(dy))
			k := f64(steps - 1)
			g.x, g.y = int(math.floor(f64(g.x) + dx / long * k + 0.5)), int(math.floor(f64(g.y) + dy / long * k + 0.5))
		}
		if i == x && j == y {arrive(g, i, j)} else {say(g, .Blocked, i, j)}
	} else {g.x, g.y = x, y}
	turn(g)
	return true
}

arrive :: proc(g: ^Game, x, y: int) {
	#partial switch g.here[y][x] {
	case .Base:
		g.power, g.torpedoes = FULL_POWER, TORPEDOES
		g.day += 1
		say(g, .Docked, x, y)
		mend(g, 6)
	case .World:
		r := &g.regions[g.at]
		say(g, r.kind == .Living ? .Surveyed : .Orbit, x, y)
		r.kind = .Visited
	case .Planet, .Star:
		say(g, .Orbit, x, y)
	case .Raider:
		say(g, .Blocked, x, y)
	}
}

// One step with the arrows, across the edge into the next region if need be.
step :: proc(g: ^Game, dx, dy: int) -> bool {
	if inside(g.x + dx, g.y + dy) {return fly(g, g.x + dx, g.y + dy)}
	if !works(g, .Engines) || !open(g) {return false}
	x, y, z := place(g.size, g.at)
	to := index(g.size, x + dx, y + dy, z)
	if to < 0 {
		// the listing leaves you any part of your power at all
		n := rnd(g, g.power / 4)
		g.power -= n
		say(g, .Edge, 0, 0, n)
		turn(g)
		return true
	}
	if g.regions[to].seen && deadly(g.regions[to]) {return false}
	g.at = to
	g.x, g.y = (g.x + dx + 8) % 8, (g.y + dy + 8) % 8
	enter(g)
	if g.end == .Going {turn(g)}
	return true
}

// Fires at every raider in sight, paying q for each.
beams :: proc(g: ^Game, q: int) -> bool {
	if q <= 0 || g.power - 100 <= q || !works(g, .Beams) || !open(g) {return false}
	aims: [dynamic; 8][2]int
	for y in 0 ..< 8 {for x in 0 ..< 8 {if g.here[y][x] == .Raider && sees(g, x, y) {append(&aims, [2]int{x, y})}}}
	if len(aims) == 0 {
		say(g, .Nothing_In_Sight)
		return false
	}
	for a in aims {
		if g.power - 100 <= q {break}
		g.power -= q
		if rnd(g, 7) == 1 {
			say(g, .Raider_Missed, a.x, a.y)
			continue
		}
		h := arrives(q, far(g, a.x, a.y))
		say(g, .Raider_Hit, a.x, a.y, h)
		g.force[a.y][a.x] -= h
		if g.force[a.y][a.x] <= 25 {gone(g, a.x, a.y)}
	}
	turn(g)
	return true
}

gone :: proc(g: ^Game, x, y: int) {
	g.here[y][x], g.force[y][x] = .Empty, 0
	g.regions[g.at].raiders -= 1
	g.sunk += 1
	say(g, .Raider_Gone, x, y)
}

// Straight on until it hits something. Raiders see it coming: half of them move a step first.
torpedo :: proc(g: ^Game, x, y: int) -> bool {
	if !inside(x, y) || x == g.x && y == g.y || g.torpedoes == 0 || !works(g, .Torpedoes) || !open(g) {return false}
	g.torpedoes -= 1
	ox, oy := g.x, g.y
	for f in raiders_list(g) {if rnd(g, 2) == 1 {shift(g, f.x, f.y, rnd(g, 3) - 2, rnd(g, 3) - 2)}}
	i, j, _, met := trace(g, ox, oy, x, y, true)
	if !met {
		say(g, .Torpedo_Past, i, j)
	} else {
		#partial switch g.here[j][i] {
		case .Raider:
			gone(g, i, j)
		case .Star:
			say(g, .Torpedo_Star, i, j)
		case:
			g.end = .Dismissed
			say(g, .Lost, i, j)
			return true
		}
	}
	turn(g)
	return true
}

set_alert :: proc(g: ^Game, n: int) {
	if g.end == .Going {g.alert = clamp(n, 1, 3)}
}

repair :: proc(g: ^Game) -> bool {
	any := false
	for b in g.broken {if b > 0 {any = true}}
	if !any || !open(g) {return false}
	g.day += 0.8
	mend(g, 6)
	turn(g)
	return true
}

rest :: proc(g: ^Game) -> bool {
	if !open(g) {return false}
	turn(g)
	return true
}

can_report :: proc(g: ^Game) -> bool {
	if g.end != .Going || g.at != home(g.size) {return false}
	for j in g.y - 1 ..= g.y + 1 {for i in g.x - 1 ..= g.x + 1 {if inside(i, j) && g.here[j][i] == .Base {return true}}}
	return false
}

report :: proc(g: ^Game) -> bool {
	if !can_report(g) {return false}
	clear(&g.log)
	g.end = .Reported
	return true
}

// ---- the rest of the turn ----

mend :: proc(g: ^Game, rounds: int) {
	for s in System {
		if g.broken[s] == 0 {continue}
		for _ in 0 ..< rounds {g.broken[s] = max(g.broken[s] - rnd(g, 5), 0)}
		if g.broken[s] == 0 {say(g, .Mended, 0, 0, 0, s)}
	}
}

// Two things at green, one at yellow, one at red; less and less badly.
harm :: proc(g: ^Game) {
	for k in 1 ..= max(3 - g.alert, 1) {
		s := System(rnd(g, len(System)) - 1)
		if g.broken[s] > 0 {continue}
		g.broken[s] = rnd(g, 25) * k
		say(g, .Broken, 0, 0, 0, s)
	}
}

raiders_list :: proc(g: ^Game) -> (list: [dynamic; 8][2]int) {
	for y in 0 ..< 8 {for x in 0 ..< 8 {if g.here[y][x] == .Raider {append(&list, [2]int{x, y})}}}
	return
}

shift :: proc(g: ^Game, x, y, dx, dy: int) -> (i, j: int) {
	i, j = x + dx, y + dy
	if !inside(i, j) || g.here[j][i] != .Empty || i == g.x && j == g.y {return x, y}
	g.here[j][i], g.force[j][i] = .Raider, g.force[y][x]
	g.here[y][x], g.force[y][x] = .Empty, 0
	return
}

turn :: proc(g: ^Game) {
	if raiders_here(g) > 0 {
		if g.alert == 2 {
			g.alert = 3
			say(g, .Red_Alert)
		}
		for r in raiders_list(g) {
			x, y := r.x, r.y
			if rnd(g, 2) == 1 {x, y = shift(g, x, y, math.sign(g.x - x) * (rnd(g, 2) - 1), math.sign(g.y - y) * (rnd(g, 2) - 1))}
			if !sees(g, x, y) {continue}
			q := rnd(g, g.force[y][x] * 7 / 10)
			if q <= 100 {continue}
			g.force[y][x] -= q
			if rnd(g, 5) == 1 {
				say(g, .You_Missed, x, y)
				continue
			}
			h := arrives(q, far(g, x, y)) * (5 - g.alert) / 4
			say(g, .You_Hit, x, y, h)
			g.power -= h
			for k := h - g.alert * 75; k > 0; k -= g.alert * 75 {harm(g)}
			if g.power <= 0 {
				g.power = 0
				g.end = .In_Battle
				say(g, .Lost)
				return
			}
		}
	}
	if rnd(g, 100) == 1 {
		say(g, .Storm)
		harm(g)
	}
	g.day += 0.2
	g.power -= g.alert * g.alert * 10
	mend(g, 1)
	if g.power <= 0 {
		g.power = 0
		g.end = .No_Power
		say(g, .Lost)
		return
	}
	if !g.warned && g.day >= DAYS[g.size] * 0.9 {
		g.warned = true
		say(g, .Come_Home)
	}
}

// ---- the score ----

seen :: proc(g: ^Game) -> (n: int) {
	for r in g.regions[:regions(g.size)] {if r.seen {n += 1}}
	return
}

surveyed :: proc(g: ^Game) -> (n: int) {
	for r in g.regions[:regions(g.size)] {if r.kind == .Visited {n += 1}}
	return
}

late :: proc(g: ^Game) -> int {return max(int(math.ceil(g.day - DAYS[g.size])), 0)}

// 100 is everything: 192 regions, 5 worlds at 20 and 20 raiders at 10 on the full survey, as printed.
rating :: proc(g: ^Game) -> int {
	most := regions(g.size) + 20 * WORLDS[g.size] + 10 * RAIDERS[g.size]
	return (seen(g) + 20 * surveyed(g) + 10 * g.sunk - 10 * late(g)) * 100 / most
}

// 5 best. The listing's steps: 425, 350, 290, 190 and 0 of 491.
rank :: proc(g: ^Game) -> int {
	r := rating(g)
	return r >= 86 ? 5 : r >= 71 ? 4 : r >= 59 ? 3 : r >= 38 ? 2 : r >= 0 ? 1 : 0
}

// ---- keeping a survey for later: numbers with spaces between ----

save :: proc(g: ^Game, allocator := context.allocator) -> string {
	b := strings.builder_make(allocator)
	put :: proc(b: ^strings.Builder, v: int) {fmt.sbprintf(b, "%d ", v)}
	for v in ([?]int{1, int(g.size), g.at, g.x, g.y, g.alert, g.power, g.torpedoes, int(math.round(g.day * 10)), g.sunk, int(g.warned), int(g.rng >> 1)}) {put(&b, v)}
	for v in g.broken {put(&b, v)}
	for r in g.regions[:regions(g.size)] {put(&b, r.raiders + 10 * r.bases + 100 * r.stars + 1000 * r.planets + 10000 * int(r.kind) + 100000 * int(r.noise) + 200000 * int(r.seen) + 400000 * int(r.been))}
	for y in 0 ..< 8 {for x in 0 ..< 8 {put(&b, int(g.here[y][x]) + 10 * g.force[y][x])}}
	return strings.to_string(b)
}

load :: proc(g: ^Game, s: string) -> bool {
	v: [dynamic; 320]int
	rest_of := s
	for f in strings.split_iterator(&rest_of, " ") {
		if f == "" {continue}
		n, ok := strconv.parse_int(f, 10)
		if !ok || len(v) == cap(v) {return false}
		append(&v, n)
	}
	if len(v) < 21 || v[0] != 1 || v[1] < 0 || v[1] > 1 {return false}
	size := Size(v[1])
	n := regions(size)
	if len(v) != 21 + n + 64 || v[2] < 0 || v[2] >= n || !inside(v[3], v[4]) {return false}
	g^ = {size = size, at = v[2], x = v[3], y = v[4], alert = clamp(v[5], 1, 3), power = v[6], torpedoes = v[7], day = f64(v[8]) / 10, sunk = v[9], warned = v[10] != 0, rng = u64(v[11]) << 1}
	for s_ in System {g.broken[s_] = v[12 + int(s_)]}
	for i in 0 ..< n {
		k := v[21 + i]
		if k < 0 || k / 10000 % 10 >= len(Kind) {return false}
		g.regions[i] = {raiders = k % 10, bases = k / 10 % 10, stars = k / 100 % 10, planets = k / 1000 % 10, kind = Kind(k / 10000 % 10), noise = k / 100000 % 2 == 1, seen = k / 200000 % 2 == 1, been = k / 400000 == 1}
	}
	for i in 0 ..< 64 {
		k := v[21 + n + i]
		if k < 0 || k % 10 >= len(Thing) {return false}
		g.here[i / 8][i % 8], g.force[i / 8][i % 8] = Thing(k % 10), k / 10
	}
	return true
}
