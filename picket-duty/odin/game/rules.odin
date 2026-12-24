package picket_duty

// Picket Duty. After "Encounter in the Near Tholian Sector" by Barry L. Adams (SoftSide, May 1980). A picket
// ship meets raiders one at a time. Everything it does is paid from one store of power, and so is everything
// they do.
// From the listing: the nine orders and what they cost (lines 130 to 200), how beams and torpedoes weaken with
// range (lines 140 to 165), what a hit breaks (lines 225 to 330), how a raider thinks (lines 79 to 125), and
// raiders that blow themselves up when they are done for (line 370).
// Readings: the listing keeps one bearing for both ships and swings it by about 140 degrees after every move.
// Here each ship has its own: where the other one lies, from 0 (ahead) to 180 (astern), and both wander a
// little. An order you cannot pay for is refused, where the listing ends the game. Closing in turns your bow on the raider; veering off turns your stern. The date the listing asks for
// decides the strength of both sides; here you choose one of three stations. Between raiders the crew
// mends the ship and brings the screens back to 3,500, which the listing never does. Names and world are new.
// Pure rules: no platform imports.

ARC :: 90 // forward weapons reach this far off the bow, the rear beam the rest
LANCE_ARC :: 110
MAX_SCREENS :: 5000
REFIT :: 3500 // screens at the start, and at least this for each new raider
CONTACT_LOST :: 100.0

Station :: enum {
	Quiet,
	Patrol,
	Siege,
}
STRENGTH := [Station]int{.Quiet = 1900, .Patrol = 2600, .Siege = 3300}
RAIDERS := [Station]int{.Quiet = 2, .Patrol = 3, .Siege = 5}

System :: enum {
	Forward,
	Rear,
	Torpedo, // a raider's lance
	Thrusters,
	Drive,
}

Order :: enum {
	Forward,
	Rear,
	Torpedo,
	Close,
	Veer,
	Stand_By,
	Screens,
	Reactor,
	Repair,
}
COST := [Order]int {
	.Forward = 700, .Rear = 350, .Torpedo = 1000, .Close = 150, .Veer = 350, .Stand_By = 10, .Screens = 10, .Reactor = 0, .Repair = 650,
}

Ship :: struct {
	ok:    [System]bool,
	power: int,
	lies:  int, // where the other ship lies: 0 ahead, 180 astern
}

ALL_WELL :: [System]bool{.Forward = true, .Rear = true, .Torpedo = true, .Thrusters = true, .Drive = true}

State :: enum {
	Yours,
	Theirs,
	Between, // a raider is gone, the next has not come
	Won,
	Lost,
}

What :: enum {
	Hit_Raider, // n: how hard
	Missed_Raider,
	Hit_You,
	Missed_You,
	Kickback_You,
	Kickback_Raider,
	Broke_Yours, // sys
	Broke_Theirs,
	Closed,
	Veered,
	Stood_By,
	Screens_Up,
	Reactor_Ran,
	Repaired,
	Raider_Closed,
	Raider_Veered,
	Raider_Waits,
	Raider_Destroyed,
	Raider_Blew_Up, // n: what it did to you
	Raider_Escaped,
	You_Destroyed,
}

Event :: struct {
	what:   What,
	n:      int,
	sys:    System,
	weapon: System,
}

Game :: struct {
	station: Station,
	state:   State,
	you, it: Ship,
	screens: int,
	range:   f64, // in thousands of kilometers
	raider:  int, // 1 for the first
	born:    int, // the power this raider came with
	sunk:    int,
	points:  int,
	quarter: bool, // the reactor is running: hits count four times against the screens
	log:     [dynamic; 24]Event,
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

rnd :: proc(g: ^Game, n: int) -> int {return int(next(g) * f64(max(n, 1))) + 1}

say :: proc(g: ^Game, what: What, n := 0, sys := System.Forward, weapon := System.Forward) {
	append(&g.log, Event{what, n, sys, weapon})
}

start :: proc(g: ^Game, station: Station, seed: u64) {
	g^ = {station = station, rng = seed}
	a := STRENGTH[station]
	g.you.ok = ALL_WELL
	g.you.power = a * RAIDERS[station] + a / 2 + rnd(g, 1000)
	g.screens = REFIT
	raider_comes(g)
}

raider_comes :: proc(g: ^Game) {
	clear(&g.log)
	g.raider += 1
	g.you.ok = ALL_WELL
	g.screens = max(g.screens, REFIT)
	g.it.ok = ALL_WELL
	g.it.power = STRENGTH[g.station] + rnd(g, 1000 + STRENGTH[g.station] / 2)
	g.born = g.it.power
	g.range = 8 + 12 * next(g)
	g.you.lies = rnd(g, 180)
	g.it.lies = rnd(g, 90)
	g.state = .Yours
}

// How hard a beam of strength q hits: twice as hard at no range at all, fading beyond a thousand kilometers.
beam :: proc(q: int, r: f64) -> int {
	if r > 1 {return int(f64(q) / r)}
	return int(f64(q) * (2 - r))
}

bolt :: proc(q: int, r: f64) -> int {
	if r > 6.8 {return int(f64(q) * 4 / r)}
	return q
}

// What an order would do to the raider now, 0 if it cannot reach.
would_hit :: proc(g: ^Game, o: Order) -> int {
	#partial switch o {
	case .Forward:
		return g.you.lies <= ARC ? beam(700, g.range) : 0
	case .Rear:
		return g.you.lies > ARC ? beam(350, g.range) : 0
	case .Torpedo:
		return g.you.lies <= ARC ? bolt(1000, g.range) : 0
	}
	return 0
}

can :: proc(g: ^Game, o: Order) -> bool {
	if g.state != .Yours || g.you.power < COST[o] {return false}
	#partial switch o {
	case .Forward:
		return g.you.ok[.Forward] && g.you.lies <= ARC
	case .Rear:
		return g.you.ok[.Rear] && g.you.lies > ARC
	case .Torpedo:
		return g.you.ok[.Torpedo] && g.you.lies <= ARC
	case .Close:
		return g.you.ok[.Thrusters]
	case .Veer:
		return g.you.ok[.Thrusters] || g.you.ok[.Drive]
	case .Screens:
		return g.screens < MAX_SCREENS && g.you.power > 10
	case .Repair:
		for ok in g.you.ok {if !ok {return true}}
		return false
	}
	return true
}

reactor_gives :: proc(g: ^Game) -> int {return max(1575 * (100000 - g.you.power) / 100000, 0)}

// The screens as a hit finds them.
screens_now :: proc(g: ^Game) -> int {return g.quarter ? g.screens / 4 : g.screens}

breaks :: proc(g: ^Game, s: ^Ship, hit: int, yours: bool) {
	d := rnd(g, hit)
	what := yours ? What.Broke_Yours : What.Broke_Theirs
	out :: proc(g: ^Game, s: ^Ship, sys: System, what: What) {
		s.ok[sys] = false
		say(g, what, 0, sys)
	}
	switch {
	case d < 300:
	case d >= 900 && s.ok[.Torpedo] && (s.ok[.Forward] || s.ok[.Rear]):
		for sys in ([3]System{.Forward, .Rear, .Torpedo}) {if s.ok[sys] {out(g, s, sys, what)}}
	case d >= 800 && s.ok[.Drive]:
		out(g, s, .Drive, what)
	case d >= 700 && s.ok[.Torpedo]:
		out(g, s, .Torpedo, what)
	case d >= 500 && s.ok[.Thrusters] && rnd(g, 3) > 1:
		out(g, s, .Thrusters, what)
	case d >= 400 && s.ok[.Forward]:
		out(g, s, .Forward, what)
	case d >= 400 && s.ok[.Rear]:
		out(g, s, .Rear, what)
	}
}

hurt_you :: proc(g: ^Game, hit: int) {
	if g.quarter {
		if hit > g.screens / 4 {g.screens = -1} else {g.screens -= hit}
	} else {g.screens -= hit}
	if g.screens < 0 {
		g.state = .Lost
		say(g, .You_Destroyed)
		return
	}
	breaks(g, &g.you, hit, true)
}

sunk :: proc(g: ^Game, what: What, n := 0) {
	say(g, what, n)
	g.sunk += 1
	g.points += g.born / 10
	next_or_won(g)
}

next_or_won :: proc(g: ^Game) {
	if g.raider >= RAIDERS[g.station] {
		g.state = g.sunk > 0 ? .Won : .Lost
		if g.state == .Won {g.points += (g.you.power + g.screens) / 10}
	} else {g.state = .Between}
}

hurt_it :: proc(g: ^Game, hit: int) {
	g.it.power -= hit
	if g.it.power <= 0 {
		sunk(g, .Raider_Destroyed)
		return
	}
	breaks(g, &g.it, hit, false)
}

swing :: proc(g: ^Game, a: ^int, by: int) {
	a^ = abs(a^ + rnd(g, 2 * by + 1) - by - 1)
	if a^ > 180 {a^ = 360 - a^}
}

// Both ships move on a little after each order.
drift :: proc(g: ^Game) {
	t := 0.0
	for s in ([2]^Ship{&g.you, &g.it}) {t += (s.ok[.Thrusters] ? 0.5 : 0) + (s.ok[.Drive] ? 0.025 : 0)}
	g.range = max(abs(g.range + t * (next(g) - 0.5)), 0.05)
	swing(g, &g.you.lies, 25)
	swing(g, &g.it.lies, 25)
}

// n: how much power for the screens. sys: what to repair.
give :: proc(g: ^Game, o: Order, n := 0, sys := System.Forward) -> bool {
	if !can(g, o) || o == .Repair && g.you.ok[sys] {return false}
	clear(&g.log)
	g.quarter = false
	cost := COST[o]
	switch o {
	case .Forward, .Rear:
		w := o == .Forward ? System.Forward : .Rear
		h := would_hit(g, o)
		say(g, .Hit_Raider, h, w, w)
		hurt_it(g, h)
	case .Torpedo:
		h := would_hit(g, o)
		say(g, .Hit_Raider, h, .Torpedo, .Torpedo)
		if g.range < 5 {
			k := rnd(g, 1000) + 200
			say(g, .Kickback_You, k)
			hurt_you(g, k)
		}
		if g.state == .Lost {return true}
		hurt_it(g, h)
	case .Close:
		g.range /= 2
		g.you.lies = rnd(g, 20) - 1
		say(g, .Closed)
	case .Veer:
		g.range *= 1 + (g.you.ok[.Drive] ? 1 : 0) + (g.you.ok[.Thrusters] ? 0.05 : 0)
		g.you.lies = 180 - rnd(g, 20)
		say(g, .Veered)
	case .Stand_By:
		say(g, .Stood_By)
	case .Screens:
		k := clamp(n, 0, min(MAX_SCREENS - g.screens, g.you.power - 10))
		if k <= 0 {return false}
		g.screens += k
		cost += k
		say(g, .Screens_Up, k)
	case .Reactor:
		k := reactor_gives(g)
		g.you.power += k
		g.quarter = true
		say(g, .Reactor_Ran, k)
	case .Repair:
		g.you.ok[sys] = true
		say(g, .Repaired, 0, sys)
	}
	g.you.power -= cost
	if g.state == .Won {g.points -= cost / 10}
	if g.state != .Yours {return true}
	if g.range > CONTACT_LOST {
		say(g, .Raider_Escaped)
		next_or_won(g)
		return true
	}
	drift(g)
	g.state = .Theirs
	return true
}

// The raider's turn.
answer :: proc(g: ^Game) {
	if g.state != .Theirs {return}
	clear(&g.log)
	it := &g.it
	beams := it.ok[.Forward] || it.ok[.Rear]
	moves := it.ok[.Thrusters] || it.ok[.Drive]
	spent := 0
	reach := next(g) * f64(STRENGTH[g.station]) / 1000
	facing := it.lies <= ARC ? it.ok[.Forward] : it.ok[.Rear]
	lance := it.ok[.Torpedo] && it.lies <= LANCE_ARC && it.power > 1100
	switch {
	case it.power < 500 || !beams && !it.ok[.Torpedo] && !moves:
		// done for, and takes what it can along
		h := beam(it.power, g.range)
		g.state = .Yours
		say(g, .Raider_Blew_Up, h)
		hurt_you(g, h)
		if g.state != .Lost {
			g.sunk += 1
			g.points += g.born / 10
			next_or_won(g)
		}
		return
	case g.range >= reach + 10 && it.ok[.Thrusters]:
		it_closes(g)
		spent = 150
	case lance && g.range > 5:
		spent = 1000
		shoot(g, .Torpedo, bolt(1425, g.range))
	case facing && g.range <= reach / 2 + 1:
		spent = 500
		shoot(g, it.lies <= ARC ? .Forward : .Rear, beam(780, g.range))
	case beams && it.ok[.Thrusters] && g.range > 0.6:
		it_closes(g)
		spent = 150
	case lance:
		spent = 1000
		shoot(g, .Torpedo, bolt(1425, g.range))
		if g.state != .Lost {
			k := rnd(g, 1425) + 200
			say(g, .Kickback_Raider, k)
			g.state = .Theirs
			hurt_it(g, k)
			if g.state != .Theirs {return}
		}
	case !beams && moves:
		g.range *= 1 + (it.ok[.Drive] ? 1 : 0) + (it.ok[.Thrusters] ? 0.05 : 0)
		spent = 350
		say(g, .Raider_Veered)
	case:
		spent = 10
		say(g, .Raider_Waits)
	}
	g.quarter = false
	if g.state == .Lost {return}
	it.power -= spent
	if g.range > CONTACT_LOST {
		say(g, .Raider_Escaped)
		next_or_won(g)
		return
	}
	drift(g)
	g.state = .Yours
}

it_closes :: proc(g: ^Game) {
	g.range /= 2
	g.it.lies = rnd(g, 20) - 1
	say(g, .Raider_Closed)
}

shoot :: proc(g: ^Game, w: System, h: int) {
	say(g, .Hit_You, h, w, w)
	hurt_you(g, h)
}

carry_on :: proc(g: ^Game) {
	if g.state == .Between {raider_comes(g)}
}
