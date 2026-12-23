package icbm

// ICBM. After "I.C.B.M." by Rod Fitzgerald (SoftSide, April 1980; his version of December 2, 1979). You are
// at the radar of a base. A missile comes in from one corner of the map; you steer yours by compass bearing
// and angle of climb, a radar scan at a time, and have to bring it within a mile and a half.
// From the listing: where the missile starts (line 1020), its fall and its wobble (lines 1400 to 1420), the
// flight of yours and the edges of the map (lines 1340 to 1370 and 3000 to 3540), the percentages (lines
// 1450 to 1470), the one detonation in five that fails (lines 1490 to 1510).
// Reading: the listing looks at the distance only at the end of each scan, by when two missiles closing at
// eight miles a scan have often flown through each other. Here the nearest they came during the scan counts.
// New here: watches of ten missiles with points; Towns, where the missile is meant for somewhere else and
// has to be headed off; Weavers, faster, that change their mind; and giving a missile up to launch another.
// Pure rules: no platform imports.

import "core:math"

EAST :: 90.0 // the map, miles from the base
NORTH :: 86.0
CLOSE :: 1.5
WATCH :: 10
TOWNS :: 3

Class :: enum {
	Base, // as printed
	Towns,
	Weavers,
}

Vec :: [3]f64 // miles east or west, miles north or south, miles up

State :: enum {
	Ready, // seen, nothing launched yet
	Flying,
	Hit, // destroyed
	Dud, // reached, but still coming
	Lost, // it landed
	Done, // ten stopped
}

Game :: struct {
	class:   Class,
	state:   State,
	east:    bool, // which corner of the map
	north:   bool,
	foe:     Vec,
	speed:   f64,
	aim:     int, // -1 the base, else a town
	towns:   [TOWNS][2]f64,
	turns:   int, // scans until it changes its mind, 0 never
	sam:     Vec,
	up:      bool, // yours is in the air
	bearing: int, // 0 to 359, north is 0, as on a compass
	climb:   int, // -90 to 90
	near:    f64, // nearest they came in the last scan
	scans:   int,
	used:    int, // missiles launched at this one
	stopped: int,
	points:  int,
	gained:  int,
	rng:     u64,
}

next :: proc(g: ^Game) -> f64 {
	g.rng += 0x9E3779B97F4A7C15
	z := g.rng
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	z ~= z >> 31
	return f64(z >> 11) / f64(1 << 53)
}

rnd :: proc(g: ^Game, n: int) -> f64 {return f64(int(next(g) * f64(n)) + 1)}

start :: proc(g: ^Game, class: Class, seed: u64) {
	g^ = {class = class, rng = seed}
	incoming(g)
}

incoming :: proc(g: ^Game) {
	g.state = .Ready
	g.east, g.north = next(g) < 0.5, next(g) < 0.5
	g.foe.x = rnd(g, 19) + 70 + next(g)
	g.foe.y = rnd(g, 19) + 66 + next(g)
	g.foe.z = math.sqrt(g.foe.x * g.foe.x + g.foe.y * g.foe.y) + rnd(g, 41) - 21
	g.speed = next(g) + 3
	g.aim, g.turns = -1, 0
	g.sam, g.up, g.used, g.scans, g.gained, g.near = {}, false, 0, 0, 0, 0
	g.bearing = (g.east ? 45 : 315)
	if !g.north {g.bearing = 180 - g.bearing}
	g.bearing = (g.bearing + 360) % 360
	g.climb = 30
	if g.class != .Base {
		// one town along each edge and one inland
		g.towns = {{20 + next(g) * 25, 3 + next(g) * 8}, {3 + next(g) * 8, 20 + next(g) * 25}, {24 + next(g) * 14, 24 + next(g) * 14}}
		g.aim = int(next(g) * TOWNS)
	}
	if g.class == .Weavers {
		g.speed *= 1.1
		g.turns = 8 + int(next(g) * 10)
	}
}

goal :: proc(g: ^Game) -> [2]f64 {return g.aim < 0 ? {} : g.towns[g.aim]}

range_of :: proc(v: Vec) -> f64 {return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)}

apart :: proc(g: ^Game) -> f64 {return range_of(g.foe - g.sam)}

// Your position as a percentage of the missile's: north or south, east or west, up. All alike means
// that yours is on the line from the base to the missile.
percent :: proc(g: ^Game) -> (p: [3]int) {
	for i in 0 ..< 3 {p[i] = g.foe[i] <= 0 ? 999 : min(int(g.sam[i] / g.foe[i] * 100 + 0.5), 999)}
	return
}

steer :: proc(g: ^Game, turn, climb: int) {
	if g.state != .Ready && g.state != .Flying {return}
	g.bearing = (g.bearing + turn + 360) % 360
	g.climb = clamp(g.climb + climb, -90, 90)
}

launch :: proc(g: ^Game) -> bool {
	if g.up || g.state != .Ready && g.state != .Flying {return false}
	g.up = true
	g.used += 1
	g.sam = {0.01, 0.01, 0}
	g.state = .Flying
	return true
}

give_up :: proc(g: ^Game) -> bool {
	if !g.up || g.state != .Flying {return false}
	g.up = false
	g.sam = {}
	return true
}

// The way yours is heading, on the map's own corner (so away from the missile's corner is negative).
heading :: proc(g: ^Game) -> Vec {
	b, c := math.to_radians(f64(g.bearing)), math.to_radians(f64(g.climb))
	v := Vec{math.sin(b) * math.cos(c), math.cos(b) * math.cos(c), math.sin(c)}
	if !g.east {v.x = -v.x}
	if !g.north {v.y = -v.y}
	return v
}

sam_speed :: proc(g: ^Game) -> f64 {return g.speed * 1.25}

scan :: proc(g: ^Game) {
	if g.state != .Flying && !(g.state == .Ready && g.class != .Base) {return}
	g.state = .Flying
	g.scans += 1
	was, sam_was := g.foe, g.sam
	if g.up {
		g.sam += heading(g) * sam_speed(g)
		g.sam = {clamp(g.sam.x, 0.01, EAST), clamp(g.sam.y, 0.01, NORTH), max(g.sam.z, 1)}
	}
	if g.turns > 0 {
		g.turns -= 1
		if g.turns == 0 {g.aim = (g.aim + 1 + int(next(g) * (TOWNS - 1))) % TOWNS}
	}
	at := goal(g)
	dx, dy := g.foe.x - at.x, g.foe.y - at.y
	ground := math.sqrt(dx * dx + dy * dy)
	landed := range_of({dx, dy, g.foe.z}) <= g.speed
	if landed {
		g.foe = {at.x, at.y, 0}
	} else {
		fall := math.atan2(g.foe.z, ground)
		along := g.speed * math.cos(fall)
		wobble := ground * ground / 10000 // it flies straighter as it nears
		wobble = math.sqrt(wobble) / 100
		g.foe.x += -along * dx / ground + rnd(g, 20) * wobble
		g.foe.y += -along * dy / ground + rnd(g, 20) * wobble
		g.foe.z -= g.speed * math.sin(fall)
	}
	if g.up {
		// the nearest they came, both flying straight through the scan
		d0, d1 := was - sam_was, g.foe - g.sam
		v := d1 - d0
		vv := v.x * v.x + v.y * v.y + v.z * v.z
		k := vv == 0 ? 0 : clamp(-(d0.x * v.x + d0.y * v.y + d0.z * v.z) / vv, 0, 1)
		g.near = range_of(d0 + v * k)
		if g.near <= CLOSE {
			g.foe, g.sam = was + (g.foe - was) * k, sam_was + (g.sam - sam_was) * k
			g.up = false
			if rnd(g, 10) > 2 {
				g.state = .Hit
				g.stopped += 1
				// the farther from the ground it is met, the better
				g.gained = int(range_of({g.foe.x - at.x, g.foe.y - at.y, g.foe.z}) + 0.5)
				g.points += g.gained
			} else {
				g.state = .Dud
			}
			return
		}
	}
	if landed {g.state = .Lost}
}

// After a hit or a dud has been looked at.
carry_on :: proc(g: ^Game) {
	#partial switch g.state {
	case .Dud:
		g.state = .Flying
		g.sam = {}
	case .Hit:
		if g.stopped == WATCH {g.state = .Done} else {incoming(g)}
	}
}
