package balloon

// Atlantic Balloon Crossing. After "Atlantic Balloon Crossing" ("Balloon Race", version 3.3) by
// Dean Powell (SoftSide, June 1979), a simulation of the Double Eagle II's flight from Presque
// Isle, Maine, to near Paris in August 1978. From the listing, for one to three balloons (the
// Eagle II, the Zanussi and the Silver Fox), each starting at (22,22) with 8,640 pounds and
// 140,000 to 160,000 cubic feet of helium at 100 feet:
//   Turns are twelve hours, night then day, each balloon flying its own turn with its own weather
//   (lines 300 to 340): a base wind, a wind for each hour, and for each band of altitude a
//   direction and a wind. The turn is half-hour steps (line 511), each of ten three-minute
//   substeps in which a key may be pressed (B drops 100 pounds of ballast, G valves 1,000 cubic
//   feet of gas, R tries the radio, which answers one time in five).
//   Each step: a leak, if any, takes its gas; the helium's temperature is 280 + RND(9) + clouds
//   times the sun for the hour, less 3 degrees a thousand feet; pressure is 30(1-.000015 ALT)
//   inches; volume is gas/12 x temperature/pressure, capped at 160,000 (and a full balloon may
//   spring a leak); lift is .07 x volume x (1-.000015 ALT), and the rise in feet a minute is
//   (lift - weight - ice)/(weight + ice) x 250. The wind (line 540) blows harder north and the
//   direction (line 541) turns from northeast to southeast as you go east and north. Far north,
//   below freezing, ice builds up and melts again when it warms. Above 28,500 feet the vent opens
//   (10,000 cubic feet a step) and a full balloon above 30,000 rips.
//   Touching down (lines 20000 to 22300): under 30 feet a minute is perfect, under 60 a bit
//   rough, under 100 a shaking, more is a crash; on land, or in the drink (lost at sea one time
//   in five, otherwise a passing boat). The end shows each balloon's time, miles and distance to
//   Paris; the winner lands nearest Paris.
// Readings: ice and the step clock are kept per balloon (the listing shares them); ballast can
// be dropped and gas valved one press at a time, taking effect on the next step's rise, as in the
// listing; flying off the map's east edge counts as over land, off any other edge as over sea.
// New here: computer balloonists, a trail on the map, the winner named.
// Pure rules: no platform imports.

import "core:math"

NAMES := [3]string{"EAGLE II", "ZANUSSI", "SILVER FOX"}
START_X :: 22.0
START_Y :: 22.0
PARIS_X :: 104.0
PARIS_Y :: 22.0
START_WEIGHT :: 8640.0
BASE_WEIGHT :: 2400.0
MAX_VOLUME :: 160000.0
MIN_START_VOLUME :: 140000
MAX_START_VOLUME :: 160000
STEPS_PER_TURN :: 24
SUBSTEPS :: 10
TRAIL :: 640

Phase :: enum {
	Briefing, // the turn's radio report (line 545)
	Flying,
	Turn_Over, // line 106
	Landed, // lines 20000 to 22300
	Over, // line 50000
}

Touchdown :: enum {
	None,
	Perfect,
	Rough,
	Shaken,
	Broke_Leg,
	Sprained_Ankle,
	Dragged,
}

Where :: enum {
	Aloft,
	Land,
	Boat,
	Lost,
}

Event :: enum {
	Leak,
	Too_High,
	Rip,
	Ballast_Gone,
	No_Radio,
	Radio,
}

Balloon :: struct {
	computer: bool,
	x, y:     f64,
	v:        f64, // the helium, cubic feet at the ground
	b:        f64, // weight with ballast
	al:       f64,
	rp:       f64, // leak a step
	ic:       f64, // ice, pounds
	td:       f64, // miles
	tt:       f64, // hours, when down
	h:        int, // the hour the next turn starts: 0 night, 12 day
	g9:       int,
	down:     bool,
	touchdown: Touchdown,
	ended:    Where,
	trail:    [TRAIL][2]f32,
	trail_n:  int,
	ballast_used, gas_used: int,
}

Game :: struct {
	bl:       [3]Balloon,
	n:        int,
	u:        int,
	d5, da, h1: int,
	s:        [25]f64, // the sun by hour (line 80)
	// this turn's weather (lines 300 to 340)
	w:        f64,
	wt:       [24]f64,
	dd:       [31]f64,
	wa:       [31]f64,
	// the step in hand
	hh:       f64, // H: half hours into the turn
	hr:       int,
	xc, mf:   f64,
	m:        int,
	cl, ct, p, cv, l, ar, cw, d: f64,
	substep:  int, // 0: the next advance begins a step
	storm:    bool,
	show_positions: bool, // the morning's chart of every balloon (line 115)
	events:   bit_set[Event],
	phase:    Phase,
	// the computer's plan for this step
	target:   f64,
	rng:      u64,
}

next_random :: proc(g: ^Game) -> f64 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f64(x >> 11) / f64(1 << 53)
}

// The TRS-80's RND(n): 1 to n.
rnd :: proc(g: ^Game, n: int) -> f64 {
	return f64(1 + min(n - 1, int(next_random(g) * f64(n))))
}

init :: proc(g: ^Game, n: int, computer: []bool, volume: []int, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.n = clamp(n, 1, 3)
	for i in 0 ..< g.n {
		bl := &g.bl[i]
		bl.x = START_X
		bl.y = START_Y
		bl.b = START_WEIGHT
		bl.al = 100
		bl.v = f64(clamp(volume[i], MIN_START_VOLUME, MAX_START_VOLUME))
		bl.computer = computer[i]
		add_trail(bl)
	}
	// line 80
	z := 100.0
	for t in 0 ..= 5 {g.s[t] = z; z -= 20}
	z = 0
	for t in 10 ..= 21 {g.s[t] = z; z += 10}
	for t in 22 ..= 24 {z -= 10; g.s[t] = z}
	g.u = -1
	next_turn(g)
}

add_trail :: proc(bl: ^Balloon) {
	if bl.trail_n < TRAIL {
		bl.trail[bl.trail_n] = {f32(bl.x), f32(bl.y)}
		bl.trail_n += 1
	}
}

cur :: proc(g: ^Game) -> ^Balloon {
	return &g.bl[g.u]
}

all_down :: proc(g: ^Game) -> bool {
	for i in 0 ..< g.n {if !g.bl[i].down {return false}}
	return true
}

// Lines 115 to 500: the next balloon's turn, its weather, and its briefing.
next_turn :: proc(g: ^Game) {
	g.show_positions = false
	for {
		g.u += 1
		if g.u >= g.n {
			g.u = 0
			g.d5 += 1
			g.da = g.d5 / 2
			g.h1 += 1
			if g.h1 == 2 {g.h1 = 0} else {g.show_positions = true}
		}
		if all_down(g) {
			g.phase = .Over
			return
		}
		if !cur(g).down {break}
	}
	bl := cur(g)
	g.hr = bl.h
	weather(g)
	g.hh = 0
	g.substep = 0
	g.xc = 0
	g.m = 0
	g.events = {}
	g.storm = false
	g.cl = 1
	// the readings the briefing shows
	g.cw, g.d = wind(g, bl.al)
	g.phase = .Briefing
}

weather :: proc(g: ^Game) {
	g.w = rnd(g, 5) + 2
	for t in 0 ..= 5 {g.wt[t] = rnd(g, 5) + 3}
	for t in 6 ..= 11 {g.wt[t] = rnd(g, 5)}
	for t in 12 ..= 17 {g.wt[t] = rnd(g, 5) + 3}
	for t in 18 ..= 23 {g.wt[t] = rnd(g, 7) + 4}
	d1 := rnd(g, 9) - 6
	for a in 0 ..= 4 {g.dd[a] = d1}
	d1 = rnd(g, 5)
	for a in 5 ..= 9 {g.dd[a] = d1}
	d1 = rnd(g, 5) + 8
	for a in 10 ..= 14 {g.dd[a] = d1}
	d1 = rnd(g, 5) + 13
	for a in 15 ..= 19 {g.dd[a] = d1}
	d1 = rnd(g, 9) + 19
	for a in 20 ..= 30 {g.dd[a] = d1}
	w1 := rnd(g, 15) - 8
	for a in 0 ..= 4 {g.wa[a] = w1}
	w1 = rnd(g, 5) + 5
	for a in 5 ..= 9 {g.wa[a] = w1}
	w1 = rnd(g, 6) + 8
	for a in 10 ..= 14 {g.wa[a] = w1}
	w1 = rnd(g, 7) + 9
	for a in 15 ..= 19 {g.wa[a] = w1}
	w1 = rnd(g, 5) + 13
	for a in 20 ..= 30 {g.wa[a] = w1}
}

// Lines 540 and 541: wind speed (mph) and direction (degrees, + north of east) at an altitude.
wind :: proc(g: ^Game, al: f64) -> (cw, d: f64) {
	bl := cur(g)
	a := clamp(int(al / 1000), 0, 30)
	cw = g.w + 20 - bl.y + g.wt[clamp(g.hr, 0, 23)] + g.wa[a]
	d = g.dd[a] + 53 - bl.x + 18 - bl.y
	return
}

// Line 9990.
heading_should_be :: proc(g: ^Game) -> f64 {
	bl := cur(g)
	return math.floor((64 - bl.x) / 1.4 - 22 + bl.y)
}

begin_flight :: proc(g: ^Game) {
	if g.phase == .Briefing {g.phase = .Flying}
}

// One three-minute substep; the first of a step runs lines 511 to 7006, the last 7960 to 7991.
advance :: proc(g: ^Game) {
	if g.phase != .Flying {return}
	if g.substep == 0 {
		begin_step(g)
		if g.phase != .Flying {return}
	}
	bl := cur(g)
	// line 7008
	g.xc += g.mf
	g.m += 3
	bl.al += g.ar * 3
	g.substep += 1
	if bl.al <= 0 || g.substep >= SUBSTEPS {
		end_step(g)
	}
}

begin_step :: proc(g: ^Game) {
	bl := cur(g)
	g.events -= {.Leak, .Too_High, .Rip, .Ballast_Gone, .No_Radio, .Radio}
	g.cl = 1 - next_random(g) * 0.3
	g.hh += 0.5
	if g.hh > 12 {
		// line 105: the turn is over
		g.hh = 0
		bl.h = g.h1 == 1 ? 0 : 12
		g.phase = .Turn_Over
		return
	}
	bl.v = max(0, bl.v - bl.rp)
	g.ct = 280 + rnd(g, 9) + g.cl * g.s[clamp(g.hr, 0, 24)] - 3 * bl.al / 1000
	g.p = 30 * (1 - 0.000015 * bl.al)
	g.cv = bl.v / 12 * g.ct / g.p
	if g.cv > MAX_VOLUME {
		g.cv = MAX_VOLUME
		if next_random(g) > 0.9 {
			g.events += {.Leak}
			bl.rp += rnd(g, 300)
		}
	}
	g.l = 0.07 * g.cv * (1 - 0.015 * bl.al / 1000)
	g.ar = (g.l - bl.b - bl.ic) / (bl.b + bl.ic) * 250
	g.cw, g.d = wind(g, bl.al)
	// line 560
	j := math.cos(g.d * 0.0174533) * g.cw
	bl.x += j / 70
	g.mf = g.cw / 20
	bl.td += g.cw / 2
	// lines 570 and 571
	if bl.y < 15 && g.ct < 273 {bl.ic += 273 - g.ct}
	if bl.ic > 0 && g.ct > 273 {
		bl.ic = bl.ic - g.ct + 273
		if bl.ic < 0 {bl.ic = 0}
	}
	// line 656 (the listing's .014533)
	k := math.sin(g.d * 0.014533) * g.cw
	bl.y -= k / 120
	add_trail(bl)
	g.storm = next_random(g) > 0.7
	if bl.computer {plan(g)}
	if bl.al <= 0 {
		touch_down(g)
	}
}

end_step :: proc(g: ^Game) {
	bl := cur(g)
	g.substep = 0
	if bl.al <= 0 {
		bl.al = 0
		touch_down(g)
		return
	}
	bl.g9 += 1
	if bl.g9 > 1 {
		bl.g9 = 0
		g.xc = 0
		g.m = 0
		g.hr += 1
	}
	if bl.al > 28500 {
		bl.v = max(0, bl.v - 10000)
		g.events += {.Too_High}
		if bl.al > 30000 && g.cv == MAX_VOLUME {
			g.events += {.Rip}
			bl.rp = 1000
		}
	}
}

// Line 7940: B.
drop_ballast :: proc(g: ^Game) {
	if g.phase != .Flying {return}
	bl := cur(g)
	bl.b -= 100
	bl.ballast_used += 1
	if bl.b < BASE_WEIGHT {
		bl.b = BASE_WEIGHT
		g.events += {.Ballast_Gone}
	}
}

// Line 7940: G.
valve_gas :: proc(g: ^Game) {
	if g.phase != .Flying {return}
	bl := cur(g)
	bl.v = max(0, bl.v - 1000)
	bl.gas_used += 1
}

// Line 7940: R. True if the radio answers.
try_radio :: proc(g: ^Game) -> bool {
	if g.phase != .Flying {return false}
	if next_random(g) > 0.8 {
		g.events += {.Radio}
		return true
	}
	g.events += {.No_Radio}
	return false
}

on_land :: proc(x, y: f64) -> bool {
	ix := int(math.floor(x))
	iy := int(math.floor(y))
	if ix >= MAP_W {return true}
	if ix < 0 || iy < 0 || iy >= MAP_H {return false}
	return MAP[iy][ix] == '#'
}

// Lines 20000 to 22300.
touch_down :: proc(g: ^Game) {
	bl := cur(g)
	impact := -g.ar
	switch {
	case impact < 30:
		bl.touchdown = .Perfect
	case impact < 60:
		bl.touchdown = .Rough
	case impact < 100:
		bl.touchdown = .Shaken
	case next_random(g) > 0.8:
		bl.touchdown = .Broke_Leg
	case next_random(g) > 0.7:
		bl.touchdown = .Sprained_Ankle
	case:
		bl.touchdown = .Dragged
	}
	if on_land(bl.x, bl.y) {
		bl.ended = .Land
	} else if next_random(g) > 0.8 {
		bl.ended = .Lost
	} else {
		bl.ended = .Boat
	}
	bl.tt = f64(g.da * 24 + g.hr) + f64(g.m) / 60
	bl.al = 0
	bl.down = true
	bl.g9 = 0
	g.xc = 0
	g.m = 0
	g.hh = 0
	g.substep = 0
	g.phase = .Landed
}

// Line 50100.
to_paris :: proc(bl: ^Balloon) -> f64 {
	dx := bl.x - PARIS_X
	dy := bl.y - PARIS_Y
	return math.sqrt(dx * dx + dy * dy) * 30
}

// The order they finish in: landed on land nearest Paris first, then picked up at sea, then lost.
standings :: proc(g: ^Game) -> (order: [3]int) {
	for i in 0 ..< 3 {order[i] = i}
	key :: proc(bl: ^Balloon) -> f64 {
		rank := 0.0
		switch bl.ended {
		case .Land, .Aloft:
			rank = 0
		case .Boat:
			rank = 1e6
		case .Lost:
			rank = 2e6
		}
		return rank + to_paris(bl)
	}
	for i in 1 ..< g.n {
		for j := i; j > 0 && key(&g.bl[order[j - 1]]) > key(&g.bl[order[j]]); j -= 1 {
			order[j - 1], order[j] = order[j], order[j - 1]
		}
	}
	return
}

// ---- the computer balloonist ----

// The rise the next step would have with the weight and gas now aboard, the sun as it is, and
// whether the balloon would be full (when valving changes nothing until it is not).
predicted_rise :: proc(g: ^Game, b, v: f64) -> (rise: f64, full: bool) {
	bl := cur(g)
	hr_next := clamp(g.hr + (bl.g9 == 1 ? 1 : 0), 0, 24)
	ct := 285 + 0.85 * g.s[hr_next] - 3 * bl.al / 1000
	p := 30 * (1 - 0.000015 * bl.al)
	cv := v / 12 * ct / p
	full = cv >= MAX_VOLUME
	cv = min(cv, MAX_VOLUME)
	l := 0.07 * cv * (1 - 0.015 * bl.al / 1000)
	return (l - b - bl.ic) / (b + bl.ic) * 250, full
}

landing_now :: proc(g: ^Game) -> bool {
	bl := cur(g)
	if bl.x >= PARIS_X - 3 && on_land(bl.x, bl.y) {return true}
	if bl.x >= 96 && on_land(bl.x, bl.y) && bl.b <= BASE_WEIGHT + 400 {return true}
	return false
}

// Picks this step's altitude: the band whose wind runs nearest the heading the radio advises,
// leaning toward the faster winds; a careful landing once over France.
plan :: proc(g: ^Game) {
	bl := cur(g)
	if landing_now(g) {
		g.target = 0
		return
	}
	want := heading_should_be(g)
	// near the end, aim at Paris itself (a mile east is 1/35 of x, a mile north 1/60 of y)
	if bl.x > 80 {
		want = math.atan2((bl.y - PARIS_Y) * 60, (PARIS_X - bl.x) * 35) / 0.0174533
	}
	best := 8000.0
	best_s: f64 = -1e9
	for a := 5; a <= 22; a += 1 {
		al := f64(a) * 1000 + 500
		cw, d := wind(g, al)
		s: f64 = -abs(d - want) + 0.3 * cw - 0.6 * abs(al - bl.al) / 1000
		if bl.y < 16 && a >= 12 {s -= 10} // up north and high is where the ice is
		if s > best_s {best_s = s; best = al}
	}
	g.target = best
}

// One keypress's worth of flying, called once a substep for a computer balloon. It holds a band
// round the planned altitude, spends ballast only to stop a sink and gas only when it helps.
computer_act :: proc(g: ^Game) {
	if g.phase != .Flying || g.substep == 0 {return}
	bl := cur(g)
	if g.substep < 3 {return} // a moment to see how it rises
	r, full := predicted_rise(g, bl.b, bl.v)
	if g.target == 0 {
		want := bl.al > 1500 ? -45.0 : -18.0
		if r < want - 10 && bl.b > BASE_WEIGHT {
			drop_ballast(g)
		} else if r > want + 15 && bl.v > 20000 {
			valve_gas(g)
		}
		return
	}
	lo := max(4000, g.target - 3000)
	hi := min(24000, g.target + 3000)
	want := 0.0
	if bl.al < lo {want = 40} else if bl.al > hi {want = -30}
	if r < want - 10 && bl.b > BASE_WEIGHT {
		drop_ballast(g)
	} else if r > want + 30 && (!full || bl.al > 25000) && bl.v > 60000 {
		valve_gas(g)
	}
}
