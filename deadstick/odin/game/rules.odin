package game

import "core:math"

// Deadstick, after Al Ragsdale's listing (SoftSide, February 1980): glide the Space Shuttle to the
// runway with pitch and roll and no engine. The flight and guidance equations are the listing's,
// lines 201 to 242 and 605 to 631, in its own units and its own steps of five seconds (down to two
// near the ground), which the autopilot is tuned to.
//
// Read as the article says, not as printed: the autopilot costs a point each time it is used, not
// each step (line 637); taking back control leaves you the skill you had (lines 502 and 512); a call
// from the ground is counted once, not twice (lines 650 and 652), and again only if it goes unheeded
// for four steps.

Skill :: enum {
	Chimp, // the autopilot flies
	Rookie,
	Astropilot, // things go wrong
	Ace, // things go wrong, and nobody is there to help
}

Start :: enum {
	Reentry,
	Approach,
	Landing,
}

Ending :: enum {
	None,
	Down,
	Bail_Out,
}

Fault :: enum {
	None,
	Pitch,
	Roll,
	Turbulence,
	Silence,
}

Wreck :: enum {
	Crashed,
	Gear,
	Tires,
	Wing,
	Missed,
}

KD :: 57.2958
KNOTS_TO_NM :: 0.0001646 // nautical miles in a foot
KG :: 32.174

Flight :: struct {
	skill:  Skill,
	start:  Start,
	auto:   bool,
	v:      f32, // speed, feet a second
	h, hd:  f32, // height and its rate, feet
	a:      f32, // angle of attack, degrees
	r:      f32, // bank, degrees, right positive
	g:      f32, // flight path angle, degrees
	dr, br: f32, // to the runway: nautical miles along the ground, bearing in radians
	vi:     f32, // indicated airspeed, knots
	hc:     f32, // the sink rate asked for in the flare
	ac, rc, bc: f32, // what the guidance wants: attack, bank, bearing
	mi:     int,
	q:      f32,
	pull:   f32, // sideways, feet a second a second
	time:   f32,
	dt:     f32, // the last step
	fido, guido: int, // -1, 0, 1: pitch down or up; roll left or right. 2 for guido: level
	fido_for, guido_for: int, // steps it has stood
	fidos, guidos, autos: int, // calls, and uses of the autopilot
	fault:  Fault,
	fault_for: int,
	ending: Ending,
	rng:    u64,
}

rnd :: proc(f: ^Flight) -> f32 {
	f.rng ~= f.rng << 13
	f.rng ~= f.rng >> 7
	f.rng ~= f.rng << 17
	return f32(f.rng >> 40) / f32(1 << 24)
}

// Lines 1010 to 1031.
start :: proc(f: ^Flight, skill: Skill, at: Start, seed: u64) {
	f^ = {skill = skill, start = at, auto = skill == .Chimp, rng = seed | 1}
	for _ in 0 ..< 8 {rnd(f)}
	side :: proc(x: f32) -> f32 {return x < 0 ? -45 : 45}
	switch at {
	case .Reentry:
		f.dr = 340 + rnd(f) * 70
		f.br = 0.1 * (math.floor(rnd(f) * 5) - 2 + rnd(f))
		f.r = side(f.br)
		f.h = 150000 + rnd(f) * 30000
		f.hd = -rnd(f) * 200
		f.v = 10000
		f.a = 30
	case .Approach:
		f.dr = 40 + rnd(f) * 20
		f.br = -0.5 * rnd(f)
		m := 2.5 + rnd(f)
		f.v = 1000 * m
		f.a = 6 + 3 * m
		f.h = 80000 + rnd(f) * 20000
		f.hd = -100 - rnd(f) * 200
		f.r = side(f.br)
	case .Landing:
		f.dr = 6 + 4 * rnd(f)
		f.br = 0.1 - 0.2 * rnd(f)
		f.v = 1000 * (0.5 + 0.3 * rnd(f))
		f.h = 12000 + rnd(f) * 8000
		f.hd = -100 - rnd(f) * 200
		f.r = 15 - rnd(f) * 30
		f.a = 3 + 3 * rnd(f)
	}
	f.g = KD * f.hd / f.v
	f.q = 0.0012 * f.v * f.v * math.exp(-f.h / 23500)
	f.vi = math.sqrt(f.q * 295)
	f.dt = 5
	guide(f)
}

mach :: proc(f: ^Flight) -> f32 {return f.v / 1000}
dme :: proc(f: ^Flight) -> f32 {hk := f.h / 1000; return math.sqrt(f.dr * f.dr + 0.027 * hk * hk)}
bearing :: proc(f: ^Flight) -> f32 {return KD * f.br}
pitch :: proc(f: ^Flight) -> f32 {return f.g + f.a * math.cos(f.r / KD)}
flaring :: proc(f: ^Flight) -> bool {return f.h < 2000}
ahead :: proc(f: ^Flight) -> f32 {return f.dr * math.cos(f.br)}
aside :: proc(f: ^Flight) -> f32 {return f.dr * math.sin(f.br)}
over_runway :: proc(f: ^Flight) -> bool {return ahead(f) < 0 && ahead(f) > -5 && abs(aside(f)) < 1}

// ---- the pilot ----

// Up or down a notch: lines 503, 504 and, in the flare, 530 to 535.
nose :: proc(f: ^Flight, up: bool) {
	if flaring(f) {
		f.hc = up ? -0.08 * f.h + 5 : -0.1 * f.h
		return
	}
	if up {
		f.a += 1
		if f.a > 9 {f.a += 1}
	} else {
		f.a -= 1
		if f.a > 6 {f.a -= 1}
	}
	f.a = clamp(f.a, 0, 40)
}

bank :: proc(f: ^Flight, by: f32) {f.r = clamp(f.r + by, -75, 75)}

// Put the autopilot in charge, or take over from it.
switch_auto :: proc(f: ^Flight) -> bool {
	if f.skill == .Chimp || f.skill == .Ace {return false}
	f.auto = !f.auto
	if f.auto {f.autos += 1}
	return true
}

// "1" and "-": what the autopilot would do, once.
auto_pitch :: proc(f: ^Flight) {if f.skill != .Ace && !flaring(f) {f.a = f.ac; f.autos += 1}}
auto_roll :: proc(f: ^Flight) {if f.skill != .Ace {f.r = f.rc; f.autos += 1}}

// ---- the flight ----

step_time :: proc(f: ^Flight) -> f32 {return f.h < 3000 ? 2 + max(f.h, 0) / 1000 : 5}

turn :: proc(f: ^Flight) -> Ending {
	if f.ending != .None {return f.ending}
	fly(f)
	if f.ending != .None {return f.ending}
	if !f.auto && flaring(f) {
		// The listing gives the pilot 30 here and the autopilot 45, and nobody can land on 30.
		if f.hc == 0 {f.hc = f.hd}
		f.a = clamp((1200 + (45 / f.dt) * (f.hc - f.hd)) / f.q, 4, 16)
	}
	guide(f)
	if f.auto {
		f.a = f.ac
		f.r = f.rc
		f.fido, f.guido, f.fido_for, f.guido_for = 0, 0, 0, 0
	} else {advise(f)}
	trouble(f)
	if f.h <= -2 * f.hd {f.ending = .Down}
	return f.ending
}

@(private)
fly :: proc(f: ^Flight) {
	dt := step_time(f)
	f.dt = dt
	f.time += dt
	rr := f.r / KD
	cr, sr := math.cos(rr), math.sin(rr)
	m := f.v / 1000
	cl, cd: f32
	LOW :: proc(cl: f32) -> f32 {return 0.0555 + 0.2222 * cl * cl}
	HIGH :: proc(cl: f32) -> f32 {return 0.0889 + 0.868 * cl * cl}
	switch {
	case m <= 0.8:
		cl = 0.05 * f.a
		cd = LOW(cl)
	case m >= 1.2:
		cl = 0.02 * f.a
		cd = HIGH(cl)
	case:
		w1, w2 := 2.5 * (1.2 - m), 2.5 * (m - 0.8)
		cl = (w1 * 0.05 + w2 * 0.02) * f.a
		cd = w1 * LOW(cl) + w2 * HIGH(cl)
	}
	cl = min(cl, 1)
	f.q = 0.0012 * f.v * f.v * math.exp(-f.h / 23500)
	f.vi = math.sqrt(f.q * 295)
	lift := f.q * 2690 * cl
	f.pull = lift * sr / 5000
	drag := f.q * 2690 * cd
	if f.vi > 300 {drag += 3000 * (f.vi - 300)}
	drag = min(drag, 240000)
	f.hd += dt * KG * (lift * cr / 160870 - 1)
	f.h += dt * f.hd
	gr := f.hd / f.v
	f.g = KD * gr
	f.v = max(f.v + dt * (-KG * gr - drag / 5000), 100)
	if f.vi > 400 {
		f.ending = .Bail_Out
		return
	}
	// right over the runway the bearing means nothing, and the listing stopped with an error
	dr := max(f.dr, 0.3)
	f.br += dt * (KNOTS_TO_NM * f.v * math.sin(f.br) / dr - lift * sr / (5000 * f.v))
	if f.br > math.PI {f.br -= 2 * math.PI}
	if f.br < -math.PI {f.br += 2 * math.PI}
	f.dr -= dt * KNOTS_TO_NM * f.v * math.cos(f.br)
	if f.dr < 0 { // past it: the same place, seen from the other side
		f.dr = -f.dr
		f.br += f.br > 0 ? -math.PI : math.PI
	}
}

// Lines 605 to 631.
@(private)
guide :: proc(f: ^Flight) {
	m, hk, dm := mach(f), f.h / 1000, dme(f)
	switch {
	case m >= 3:
		f.ac = m > 8 ? 30 : 6 + 3 * m
		if m > 8 {f.bc = 0} else if f.mi != int(m) {
			f.mi = int(m)
			f.bc = dm < 4 * m * m ? -30 : 0
		}
	case hk >= 2:
		f.bc = 0
		hn := 2 * dm
		f.ac = clamp(4 + hn - hk, 3.5, 9)
		if m > 1 {f.ac += 6}
		f.ac = min(f.ac / math.cos(f.r / KD), 15)
		if hk > 20 && hk > hn + 10 {f.bc = -90}
	case:
		f.ac = clamp((1200 + (45 / f.dt) * (-0.1 * f.h - f.hd)) / f.q, 5, 16)
	}
	f.rc = clamp(2 * m * (bearing(f) - f.bc), -45, 45)
	if hk < 4 {f.rc = 0}
}

// Lines 640 to 665: what FIDO and GUIDO have to say.
@(private)
advise :: proc(f: ^Flight) {
	m, hk := mach(f), f.h / 1000
	re, ae: f32 = 20, 2
	if m < 1 {re, ae = 10, 1}
	if hk < 10 {ae = 0.5}
	was_f, was_g := f.fido, f.guido
	f.fido, f.guido = 0, 0
	if hk > 2 {
		if f.a - f.ac > ae || m < 1 && (f.vi < 150 || f.a > 15) {f.fido = -1}
		if f.ac - f.a > ae || f.vi > 350 {f.fido = 1}
	} else {
		// The listing speaks up at a fifth of the height, a step or two too late to save anybody, and
		// never mentions the speed that bursts the tires.
		if f.hd > -0.05 * f.h && f.vi < 210 {f.fido = -1}
		if f.hd < -0.1 * f.h - 5 || f.vi > 215 {f.fido = 1}
	}
	if f.r - f.rc > re {f.guido = -1}
	if f.rc - f.r > re {f.guido = 1}
	if abs(bearing(f) - f.bc) < 2 && abs(f.r) > 10 {f.guido = 2}
	count :: proc(now, was: int, stood, calls: ^int) {
		if now == 0 {stood^ = 0; return}
		stood^ = now == was ? stood^ + 1 : 0
		if stood^ % 4 == 0 {calls^ += 1}
	}
	count(f.fido, was_f, &f.fido_for, &f.fidos)
	count(f.guido, was_g, &f.guido_for, &f.guidos)
}

// Lines 700 to 751: a fault in one step of twenty-five, for some steps.
@(private)
trouble :: proc(f: ^Flight) {
	if f.skill < .Astropilot {return}
	if f.fault == .None {
		n := int(rnd(f) * 100)
		if n >= 4 {return}
		f.fault = Fault(n + 1)
		f.fault_for = 0
	}
	f.fault_for += 1
	jog := f.fault
	if jog == .Pitch || jog == .Turbulence {f.a = max(f.a + 0.5 - rnd(f), 0)}
	if jog == .Roll || jog == .Turbulence {bank(f, 10 - rnd(f) * 20)}
	if f.fault_for > 5 + int(rnd(f) * 5) {f.fault = .None}
}

// Can the pilot hear them?
heard :: proc(f: ^Flight) -> bool {return f.skill != .Ace && f.fault != .Silence}

// ---- on the ground: lines 911 to 944 ----

wrecks :: proc(f: ^Flight) -> (w: bit_set[Wreck]) {
	if f.hd < -20 {w += {.Crashed}} else if f.hd < -10 {w += {.Gear}}
	if f.vi > 220 {w += {.Tires}}
	if abs(f.r) > 10 {w += {.Wing}}
	if !over_runway(f) {w += {.Missed}}
	return
}

score :: proc(f: ^Flight) -> int {
	s := 100 - f.guidos - f.fidos - f.autos - 10 * int(f.start) + 10 * int(f.skill)
	if f.ending != .Down || wrecks(f) != {} {s -= 50}
	return s
}
