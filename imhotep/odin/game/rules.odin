package imhotep

// Imhotep: a pyramid of 23 courses for Pharaoh Zoser, in twelve years. After "Imhotep" by Terry Clark
// (SoftSide, October 1980; the Apple version by Michael Antonovich).
// From the listing: 300,000 people, 330 storehouses of grain and 2,500 tels of land at the start; one storehouse feeds
// 1,000 people or sows 100 tels, and a tel gives a tenth, two tenths or three tenths of a storehouse; 90,000 fed workers
// lay a course; grain beyond what the people need brings that many more to live here; starving more than 45 in 100 of
// them ends it, and so do more than seven mistakes; starved workers rebel, and content ones now and then; the collapses,
// plagues, raids, tribute, merchants, campaigns, bride, rebel priest, priests of Amen and overseers.
// Changed: every tel needs 40 people who are not on the work force, where the listing let anyone sow any amount. Part of
// a course is kept for the next year. The dead stay dead (in the listing the starved lived on, and a collapse doubled
// the population), and the priests really take what they claim, if less of it. Plagues, raids and collapses are milder.
// Fifteen years can be had in place of twelve.

COURSES :: 23
LABOR :: 90000 // fed workers for a course
FEEDS :: 1000 // people, by a storehouse
SOWS :: 100 // tels, by a storehouse
HANDS :: 40 // people for a tel
EXILE :: 7 // more mistakes than this
OVERSEERS := [13]string{"MENE-PTAH", "RA-ANX-TETA", "ATUM-ATON", "SETEP-EN-RE", "RAMOSE", "MERI-ATUM", "KA-RES", "MAATTUM", "MERI-TEHU", "TOTHMES", "RE-MES-SES", "PTAHMES", "MERIPASHTU"}

Orders :: struct {
	workers: int,
	bread:   int, // storehouses for the work force
	food:    int, // storehouses for everyone else
	tels:    int, // to be sown
}

Kind :: enum {
	Starved_Workers, Starved, Rebellion, Collapse, Harvest, Gift, Claim, Plague, Tribute, Campaign, Hyksos, Raiders,
	Merchants, Bride, Priest, Growth, Built, Low_Flood, High_Flood, Behind,
}
Item :: struct {kind: Kind, n: int}

End :: enum {None, Built, Late, Starved, Exiled}

Game :: struct {
	seed:     u64,
	years:    int, // that Zoser allows
	year:     int, // that are over
	people:   int,
	grain:    int,
	land:     int,
	labor:    int, // done on the pyramid, in fed workers
	errors:   int,
	overseer: int,
	items:    [16]Item, // what the last year brought
	nitems:   int,
	end:      End,
}

rnd :: proc(g: ^Game) -> f32 {
	g.seed ~= g.seed << 13
	g.seed ~= g.seed >> 7
	g.seed ~= g.seed << 17
	return f32(g.seed >> 40) / f32(1 << 24)
}

// 1 to n, as RND(N) is.
die :: proc(g: ^Game, n: int) -> int {return 1 + min(int(rnd(g) * f32(n)), n - 1)}

start :: proc(g: ^Game, years: int, seed: u64) {
	g^ = {seed = seed == 0 ? 23 : seed, years = years, people = 300000, grain = 330, land = 2500}
	for _ in 0 ..< 4 {_ = rnd(g)}
	g.overseer = die(g, len(OVERSEERS)) - 1
}

courses :: proc(g: ^Game) -> int {return min(g.labor / LABOR, COURSES)}
needs :: proc(people: int) -> int {return (people + FEEDS - 1) / FEEDS} // storehouses
seed_for :: proc(tels: int) -> int {return (tels + SOWS - 1) / SOWS}
used :: proc(o: Orders) -> int {return o.bread + o.food + seed_for(o.tels)}
most_tels :: proc(g: ^Game, workers: int) -> int {return min(g.land, (g.people - workers) / HANDS)}

// Orders that could not be carried out, cut down to what can be; the work force is served first and the fields last.
trim :: proc(g: ^Game, o: Orders) -> (r: Orders) {
	r = o
	r.workers = clamp(r.workers, 0, g.people)
	r.bread = clamp(r.bread, 0, g.grain)
	r.food = clamp(r.food, 0, g.grain - r.bread)
	r.tels = clamp(r.tels, 0, min(most_tels(g, r.workers), (g.grain - r.bread - r.food) * SOWS))
	return
}

// The overseer's plan: sow what the flood left if there is seed and are hands, feed everyone, and build with the rest.
// In a famine it keeps those who go hungry below the number that Zoser would kill you for.
advise :: proc(g: ^Game) -> (o: Orders) {
	mouths := needs(g.people)
	o.tels = min(g.land, g.people / HANDS, max(g.grain - mouths, min(g.grain / 12, 25)) * SOWS)
	left := g.grain - seed_for(o.tels)
	if left >= mouths + 1 {
		o.workers = (g.people - o.tels * HANDS) / 1000 * 1000
		o.bread = needs(o.workers)
		o.food = min(needs(g.people - o.workers), left - o.bread)
		return trim(g, o)
	}
	hungry := g.people - max(left - 1, 0) * FEEDS
	others := min(max(hungry * 5 / 2, o.tels * HANDS), g.people)
	if hungry * 5 > g.people * 2 {others = min(max(left - 1, 0) * FEEDS * 5 / 3, g.people)} // then some of the work force starves
	o.workers = (g.people - others) / 1000 * 1000
	if hungry * 5 <= g.people * 2 {o.bread = min(needs(o.workers), left)}
	o.food = left - o.bread
	return trim(g, o)
}

@(private)
note :: proc(g: ^Game, k: Kind, n: int = 0) {
	if g.nitems < len(g.items) {g.items[g.nitems] = {k, n}; g.nitems += 1}
}

@(private)
rebel :: proc(g: ^Game, workers, fed: ^int) {
	if workers^ == 0 {return}
	n := min(die(g, 100) * 100, workers^)
	workers^ -= n
	fed^ = min(fed^, workers^)
	g.overseer = (g.overseer + 1) % len(OVERSEERS)
	note(g, .Rebellion, n)
}

rule :: proc(g: ^Game, orders: Orders) {
	if g.end != .None {return}
	o := trim(g, orders)
	g.nitems = 0
	was := courses(g)
	workers := o.workers
	others := g.people - workers
	g.grain -= used(o)
	fed := min(o.bread * FEEDS, workers)
	eats := min(o.food * FEEDS, others)
	grown := max(o.food * FEEDS - others, 0) + die(g, 1000)

	if starved := others - eats; starved > 0 {
		note(g, .Starved, starved)
		if f32(starved) > f32(others) * 0.45 {
			g.end = .Starved
			return
		}
		others = eats
	}
	if fed < workers {
		note(g, .Starved_Workers, workers - fed)
		g.errors += 2
		workers = fed
		rebel(g, &workers, &fed)
	} else if die(g, 40) < 4 {
		rebel(g, &workers, &fed)
	} else if die(g, 50) < 5 && was > 4 {
		n := die(g, 2) + 1
		g.labor -= n * LABOR
		workers -= workers / 4
		fed = min(fed, workers)
		note(g, .Collapse, n)
	}

	k := die(g, 3)
	g.grain += o.tels * k / 10
	note(g, .Harvest, k)
	g.year += 1
	g.labor += fed
	if courses(g) > g.year * 2 {g.errors -= 1}
	share := int(f32(g.grain) * rnd(g) / 10)
	if g.errors < 0 {
		g.grain += share
		if share > 1 {note(g, .Gift, share)}
	} else {
		share = min(share + g.errors * 2, g.grain)
		g.grain -= share
		if share > 1 {note(g, .Claim, share)}
	}
	people := others + workers
	g.land = die(g, 40) * 100

	switch q := die(g, 30); {
	case q < 8:
		n := min(die(g, 40) * die(g, 40) * die(g, 40), people / 8)
		people -= n
		note(g, .Plague, n)
	case q > 22:
		n := die(g, 50)
		g.grain += n
		note(g, .Tribute, n)
	case q > 12 && q < 18:
		n := die(g, 50) * 10
		g.land += n
		note(g, .Campaign, n)
	case:
		switch w := die(g, 300); {
		case w < 19, w > 165 && w < 210:
			n := int(rnd(g) * f32(people) / 6)
			people -= n
			note(g, w < 19 ? .Hyksos : .Raiders, n)
		case w > 282:
			n := min(int(rnd(g) * f32(workers) / 4), people)
			people -= n
			note(g, .Priest, n)
		case w > 75 && w < 130:
			n := die(g, 50) + 20
			g.grain += n
			note(g, .Merchants, n)
		case w > 255 && w < 260:
			n := die(g, 100)
			g.grain += n
			note(g, .Bride, n)
		}
	}
	g.people = people + grown
	note(g, .Growth, grown)
	note(g, .Built, courses(g) - was)
	if courses(g) >= COURSES {
		g.end = .Built
		return
	}
	if g.errors > EXILE {
		g.end = .Exiled
		return
	}
	if g.year >= g.years {
		g.end = .Late
		return
	}
	if g.land < 1000 {note(g, .Low_Flood)}
	if g.land > 3700 {note(g, .High_Flood)}
	if g.year > g.years / 2 && courses(g) * g.years < COURSES * g.year {note(g, .Behind)}
}
