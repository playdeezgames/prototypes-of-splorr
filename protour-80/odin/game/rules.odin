package protour_80

// ProTour 80: nine holes of golf, made up anew for every round. After "ProTour 80" and its Atari twin "Masters Golf",
// both by David Bohlke (SoftSide, August 1980).
// From the listings: one to four players; the tee at the left, and par 3, 4 and 5 by the same chances and lengths;
// four woods, nine irons and a wedge with their distances; directions from 10 (north) to 49; an erratic shot after
// leaving the fairway or finding the sand; stroke and distance off the screen; a shot within five feet of the cup drops;
// putting over a green seen from the side, different for every player, where only the distance is given; and from the
// Atari, the lowest score on the last hole tees off first and the longest putt goes first.
// Changed: a swing meter sets power and straightness, or chance does as printed. Fairways bend, there are one to three
// traps, a putt that is nearly spent drops as it passes the cup, and a ball is picked up after twelve strokes.
// Distances on the course are in yards, y downward; on the green they are in feet.

import "core:math"
import "core:math/linalg"

V :: [2]f32

HOLES :: 9
MAX_PLAYERS :: 4
GREEN_FT :: 127
IN_THE_CUP :: 5.0 // feet: a shot this close drops
SLOPE :: 2.0 // feet of roll for each foot climbed
DROP :: 4.0 // a putt with no more roll than this left falls in as it passes
PICK_UP :: 12 // strokes, and then the ball is picked up

CLUBS :: 14
// woods 1 to 4, irons 1 to 9, the wedge
CARRY := [CLUBS]f32{260, 240, 220, 200, 200, 186, 172, 159, 145, 131, 117, 104, 90, 70}
WEDGE :: 13

Lie :: enum {Tee, Fairway, Rough, Sand, Green}
Mode :: enum {Meter, Printed} // swing it yourself, or let chance vary the shot as the listing did

Trap :: struct {p: V, r: V}

Hole :: struct {
	par:     int,
	yards:   int,
	size:    V, // the ground that is in play
	path:    [3]V, // tee, bend, green
	width:   f32, // of the fairway, from its middle to its edge
	fair_in: f32, // the fairway starts this far from the tee
	green:   V, // its middle
	round:   V, // its two radii
	pin:     V,
	cup:     int, // feet from the left edge of the green
	traps:   [3]Trap,
	ntraps:  int,
}

Phase :: enum {Shot, Flight, Putt, Rolling, Card, Over}
Event :: enum {Hit, Land, Sand, Rough, Out, On, Ace, Putt, Cup, Lip, Pickup}

Meter :: struct {
	stage: enum {Idle, Power, Impact},
	pos:   f32, // 0 at the ball, 1 at a full swing
	back:  bool, // on its way down
	power: f32,
}

Game :: struct {
	seed:    u64,
	mode:    Mode,
	players: int,
	hole:    int, // from 0
	h:       Hole,
	phase:   Phase,
	order:   [MAX_PLAYERS]int, // who plays when
	turn:    int, // an index into order
	ball:    V,
	from:    V, // where the shot was struck
	to:      V,
	t:       f32, // through the flight, 0 to 1
	out:     bool, // the shot in the air will be lost
	lie:     Lie,
	aim:     f32, // radians, 0 east, y downward
	club:    int,
	strokes: int,
	meter:   Meter,
	on:      [MAX_PLAYERS]V, // where each ball lies on the green
	shots:   [MAX_PLAYERS]int, // strokes before the putting
	card:    [MAX_PLAYERS][HOLES]int,
	pars:    [HOLES]int,
	rise:    [GREEN_FT + 1]f32, // the green from the side, in feet
	at:      f32, // the ball on the green, feet from the left
	go:      f32, // the roll that is left
	dir:     f32,
	putt:    int, // the roll that is chosen
	putts:   int,
	events:  bit_set[Event],
	last:    f32, // yards of the last shot
}

rnd :: proc(g: ^Game) -> f32 {
	g.seed ~= g.seed << 13
	g.seed ~= g.seed >> 7
	g.seed ~= g.seed << 17
	return f32(g.seed >> 40) / f32(1 << 24)
}

between :: proc(g: ^Game, a, b: f32) -> f32 {return a + (b - a) * rnd(g)}

start :: proc(g: ^Game, players: int, mode: Mode, seed: u64) {
	g^ = {seed = seed == 0 ? 80 : seed, players = clamp(players, 1, MAX_PLAYERS), mode = mode}
	for i in 0 ..< 4 {_ = rnd(g); g.order[i] = i}
	tee_up(g)
}

make_hole :: proc(g: ^Game) -> (h: Hole) {
	x := rnd(g)
	yards := between(g, 260, 460)
	h.par = 4
	if x < 1.0 / 6 {h.par, yards = 3, between(g, 150, 240)}
	if x > 5.0 / 6 {h.par, yards = 5, between(g, 490, 590)}
	h.yards = int(yards)
	yards = f32(h.yards)
	// the ground keeps the shape of the screen, whatever the length of the hole
	w := yards + 90
	h.size = {w, w * 0.54}
	low := rnd(g) < 0.5
	tee := V{24, h.size.y * between(g, 0.62, 0.84)}
	h.round = {21, 17}
	reach := yards
	// the green is as far from the tee as the card says; the bend makes the way there longer
	gy := h.size.y * between(g, 0.24, 0.56)
	dy := gy - tee.y
	gx := tee.x + math.sqrt(reach * reach - dy * dy)
	h.green = {min(gx, w - 34), gy}
	bend := V{math.lerp(tee.x, h.green.x, between(g, 0.45, 0.62)), 0}
	line := math.lerp(tee.y, gy, (bend.x - tee.x) / (h.green.x - tee.x))
	off := h.par == 3 ? 0 : between(g, 0.05, 0.17) * h.size.y * (rnd(g) < 0.5 ? -1 : 1)
	bend.y = clamp(line + off, 40, h.size.y - 40)
	h.path = {tee, bend, h.green}
	h.width = h.par == 3 ? 14 : between(g, 17, 23)
	h.fair_in = h.par == 3 ? yards * 0.6 : 90
	h.cup = 34 + int(rnd(g) * 60)
	h.pin = h.green + {(f32(h.cup) - GREEN_FT / 2.0) / 3, between(g, -5, 5)}
	h.ntraps = 1 + int(rnd(g) * 3)
	for i in 0 ..< h.ntraps {
		t := &h.traps[i]
		t.r = {between(g, 8, 13), between(g, 6, 10)}
		side: f32 = (i % 2 == 0) == (rnd(g) < 0.8) ? 1 : -1
		if i < 2 {
			t.p = h.green + {between(g, -20, 14), side * (h.round.y + t.r.y + 2)}
		} else {
			t.p = bend + {between(g, -20, 20), side * (h.width + 2)}
		}
	}
	if low { // half the holes climb the screen, half come down it
		for &p in h.path {p.y = h.size.y - p.y}
		for &t in h.traps {t.p.y = h.size.y - t.p.y}
		h.green.y = h.size.y - h.green.y
		h.pin.y = h.size.y - h.pin.y
	}
	return
}

tee_up :: proc(g: ^Game) {
	g.h = make_hole(g)
	g.pars[g.hole] = g.h.par
	g.turn = 0
	next_player(g)
}

who :: proc(g: ^Game) -> int {return g.order[g.turn]}

next_player :: proc(g: ^Game) {
	g.phase = .Shot
	g.ball = g.h.path[0]
	g.lie = .Tee
	g.strokes = 0
	g.last = 0
	address(g)
}

// Face the flag. The club is the player's to change: the driver on the tee, and after that the last one used.
address :: proc(g: ^Game) {
	d := g.h.pin - g.ball
	g.aim = math.atan2(d.y, d.x)
	if g.lie == .Tee {g.club = 0}
	g.meter = {}
}

to_pin :: proc(g: ^Game) -> f32 {return linalg.distance(g.ball, g.h.pin)}

oval :: proc(p, c, r: V) -> bool {
	d := (p - c) / r
	return linalg.dot(d, d) <= 1
}

seg :: proc(p, a, b: V) -> (dist, along: f32) {
	ab := b - a
	t := clamp(linalg.dot(p - a, ab) / linalg.dot(ab, ab), 0, 1)
	return linalg.distance(p, a + ab * t), t * linalg.length(ab)
}

lie_at :: proc(h: ^Hole, p: V) -> Lie {
	if oval(p, h.green, h.round) {return .Green}
	for t in h.traps[:h.ntraps] {if oval(p, t.p, t.r) {return .Sand}}
	d, a := seg(p, h.path[0], h.path[1])
	if d <= h.width && a >= h.fair_in {return .Fairway}
	d, a = seg(p, h.path[1], h.path[2])
	if d <= h.width && a + linalg.distance(h.path[0], h.path[1]) >= h.fair_in {return .Fairway}
	return .Rough
}

inside :: proc(h: ^Hole, p: V) -> bool {return p.x >= 0 && p.y >= 0 && p.x <= h.size.x && p.y <= h.size.y}

// The listing's directions: 10 north, 20 east, 30 south, 40 west.
direction :: proc(aim: f32) -> f32 {
	d := 20 + aim / (math.PI / 2) * 10
	for d < 10 {d += 40}
	for d >= 50 {d -= 40}
	return d
}

turn_aim :: proc(g: ^Game, by: f32) {
	if g.phase == .Shot && g.meter.stage == .Idle {g.aim += by}
}

aim_at :: proc(g: ^Game, p: V) {
	if g.phase != .Shot || g.meter.stage != .Idle || linalg.distance(p, g.ball) < 4 {return}
	d := p - g.ball
	g.aim = math.atan2(d.y, d.x)
}

pick :: proc(g: ^Game, club: int) {
	if g.phase == .Shot && g.meter.stage == .Idle {g.club = clamp(club, 0, CLUBS - 1)}
}

// How much of its distance a club keeps from where the ball lies.
from_lie :: proc(club: int, lie: Lie) -> f32 {
	#partial switch lie {
	case .Rough: return club < 4 ? 0.75 : 0.9
	case .Sand: return club < 4 ? 0.4 : club == WEDGE ? 0.9 : 0.7
	}
	return 1
}

// The meter runs quicker when the lie is bad.
pace :: proc(lie: Lie) -> f32 {
	#partial switch lie {
	case .Rough: return 1.25
	case .Sand: return 1.45
	}
	return 1
}

// The one button: start the swing, set the power, meet the ball.
press :: proc(g: ^Game) {
	if g.phase != .Shot {return}
	if g.mode == .Printed {
		// a little of chance in every shot, and more of it from a bad lie
		turn := between(g, -0.05, 0.05)
		power := g.club == WEDGE ? between(g, 0.43, 1) : between(g, 0.96, 1.04)
		strike(g, power, turn)
		return
	}
	m := &g.meter
	switch m.stage {
	case .Idle:
		m^ = {stage = .Power}
	case .Power:
		m.power = max(m.pos, 0.05)
		m.stage = .Impact
		m.back = true
	case .Impact:
		strike(g, m.power, clamp(m.pos * 0.9, -0.2, 0.4))
	}
}

// power is a part of the club's distance; turn is radians, positive to the right of the aim.
strike :: proc(g: ^Game, power, turn: f32) {
	p, a := power * from_lie(g.club, g.lie), g.aim + turn
	if g.lie == .Rough || g.lie == .Sand {
		k: f32 = g.lie == .Sand ? 1.5 : 1
		a += between(g, -0.09, 0.09) * k
		p *= between(g, 1 - 0.13 * k, 1 + 0.07 * k)
	} else {
		a += between(g, -0.008, 0.008)
		p *= between(g, 0.985, 1.015)
	}
	d := CARRY[g.club] * p
	g.from = g.ball
	g.to = g.ball + V{math.cos(a), math.sin(a)} * d
	g.last = d
	g.t = 0
	g.strokes += 1
	g.out = !inside(&g.h, g.to)
	g.meter = {}
	g.phase = .Flight
	g.events += {.Hit}
}

step :: proc(g: ^Game, dt: f32) {
	#partial switch g.phase {
	case .Shot:
		m := &g.meter
		if m.stage == .Idle {return}
		v := dt * 0.85 * pace(g.lie)
		if !m.back {
			m.pos += v
			if m.pos >= 1.05 {m.pos, m.back = 1.05, true}
		} else {
			m.pos -= v
			if m.stage == .Power && m.pos <= 0 {m^ = {}} // let go: no stroke
			if m.stage == .Impact && m.pos <= -0.2 {press(g)}
		}
	case .Flight:
		g.t += dt / (0.7 + g.last / 260)
		g.ball = linalg.lerp(g.from, g.to, min(g.t, 1))
		if g.t >= 1 {land(g)}
	case .Rolling:
		roll(g, dt)
	}
}

land :: proc(g: ^Game) {
	if g.out { // a stroke, and back where it came from
		g.strokes += 1
		g.ball = g.from
		g.events += {.Out}
		resume(g)
		return
	}
	g.ball = g.to
	g.lie = lie_at(&g.h, g.ball)
	g.events += {.Land}
	if to_pin(g) * 3 <= IN_THE_CUP {
		g.events += {.Ace}
		done_tee(g, true)
		return
	}
	#partial switch g.lie {
	case .Green:
		g.events += {.On}
		done_tee(g, false)
		return
	case .Sand: g.events += {.Sand}
	case .Rough: g.events += {.Rough}
	}
	resume(g)
}

resume :: proc(g: ^Game) {
	if g.strokes >= PICK_UP {
		g.strokes = PICK_UP
		g.events += {.Pickup}
		done_tee(g, true)
		return
	}
	g.phase = .Shot
	address(g)
}

// This player has reached the green, or needs no putt. When all have, the longest putt goes first.
done_tee :: proc(g: ^Game, holed: bool) {
	w := who(g)
	g.on[w] = holed ? g.h.pin : g.ball
	g.shots[w] = g.strokes
	g.card[w][g.hole] = holed ? g.strokes : 0
	if g.turn + 1 < g.players {
		g.turn += 1
		next_player(g)
		return
	}
	far :: proc(g: ^Game, w: int) -> f32 {return linalg.distance(g.on[w], g.h.pin)}
	for i in 1 ..< g.players {
		for j := i; j > 0 && far(g, g.order[j]) > far(g, g.order[j - 1]); j -= 1 {
			g.order[j], g.order[j - 1] = g.order[j - 1], g.order[j]
		}
	}
	g.turn = -1
	next_putter(g)
}

next_putter :: proc(g: ^Game) {
	for g.turn + 1 < g.players {
		g.turn += 1
		if g.card[who(g)][g.hole] == 0 {
			lay_green(g)
			return
		}
	}
	g.phase = .Card
}

// The green as this player sees it: every one comes to the cup from a different side.
lay_green :: proc(g: ^Game) {
	y, s: f32 = 0, 0
	left := 0
	for i in 0 ..= GREEN_FT {
		if left == 0 {
			left = 12 + int(rnd(g) * 18)
			s = between(g, 0.12, 0.5) * (rnd(g) < 0.5 ? -1 : 1)
			if y > 7 {s = -abs(s)}
			if y < -7 {s = abs(s)}
		}
		left -= 1
		g.rise[i] = y
		y += s
	}
	for _ in 0 ..< 3 { // smooth the corners
		old := g.rise
		for i in 2 ..= GREEN_FT - 2 {g.rise[i] = (old[i - 2] + old[i - 1] + old[i] + old[i + 1] + old[i + 2]) / 5}
	}
	w := who(g)
	d := linalg.distance(g.on[w], g.h.pin) * 3
	cup := f32(g.h.cup)
	side: f32 = g.on[w].x < g.h.pin.x ? -1 : 1
	if cup + side * d < 3 || cup + side * d > GREEN_FT - 3 {side = -side}
	g.at = clamp(cup + side * d, 3, GREEN_FT - 3)
	g.strokes = g.shots[w]
	g.putts = 0
	g.phase = .Putt
	g.putt = int(math.round(abs(cup - g.at)))
}

height :: proc(g: ^Game, x: f32) -> f32 {
	i := clamp(int(x), 0, GREEN_FT - 1)
	return math.lerp(g.rise[i], g.rise[i + 1], clamp(x - f32(i), 0, 1))
}

to_cup :: proc(g: ^Game) -> f32 {return abs(f32(g.h.cup) - g.at)}

set_putt :: proc(g: ^Game, feet: int) {if g.phase == .Putt {g.putt = clamp(feet, 1, 160)}}

stroke_putt :: proc(g: ^Game) {
	if g.phase != .Putt {return}
	g.strokes += 1
	g.putts += 1
	g.dir = f32(g.h.cup) < g.at ? -1 : 1
	g.go = f32(g.putt) * between(g, 0.98, 1.02)
	g.phase = .Rolling
	g.events += {.Putt}
}

// A foot of level green costs a foot of roll. Uphill costs more, downhill less.
roll :: proc(g: ^Game, dt: f32) {
	left := (8 + min(g.go, 60) * 0.9) * dt
	cup := f32(g.h.cup)
	for left > 0 && g.go > 0 {
		d := min(left, 0.25)
		left -= d
		was := g.at
		g.at += g.dir * d
		climb := height(g, g.at) - height(g, was)
		g.go -= max(d + climb * SLOPE, d * 0.15)
		if (was - cup) * (g.at - cup) <= 0 {
			if g.go <= DROP {
				g.at, g.go = cup, 0
				holed(g, {.Cup})
				return
			}
			g.events += {.Lip}
		}
		if g.at < 3 || g.at > GREEN_FT - 3 {
			g.at = clamp(g.at, 3, GREEN_FT - 3)
			g.go = 0
		}
	}
	if g.go > 0 {return}
	if to_cup(g) <= 1 {
		g.at = cup
		holed(g, {.Cup})
	} else if g.strokes >= PICK_UP {
		holed(g, {.Pickup})
	} else {
		g.phase = .Putt
		g.putt = max(int(math.round(to_cup(g))), 1)
	}
}

holed :: proc(g: ^Game, e: bit_set[Event]) {
	g.events += e
	g.card[who(g)][g.hole] = min(g.strokes, PICK_UP)
	next_putter(g)
}

// On from the scorecard: the lowest score on the last hole has the honor.
go_on :: proc(g: ^Game) {
	if g.phase != .Card {return}
	if g.hole + 1 >= HOLES {
		g.phase = .Over
		return
	}
	for i in 1 ..< g.players {
		for j := i; j > 0; j -= 1 {
			a, b := g.order[j - 1], g.order[j]
			sa, sb := g.card[a][g.hole], g.card[b][g.hole]
			if sb < sa || sb == sa && b < a {g.order[j - 1], g.order[j] = b, a}
		}
	}
	g.hole += 1
	tee_up(g)
}

total :: proc(g: ^Game, w: int) -> (n: int) {for s in g.card[w] {n += s}; return}

// Strokes over par, on the holes this player has finished.
over :: proc(g: ^Game, w: int) -> (n: int) {
	for s, i in g.card[w] {if s > 0 {n += s - g.pars[i]}}
	return
}

called :: proc(strokes, par: int) -> string {
	if strokes == 1 {return "HOLE IN ONE"}
	switch strokes - par {
	case -3: return "ALBATROSS"
	case -2: return "EAGLE"
	case -1: return "BIRDIE"
	case 0: return "PAR"
	case 1: return "BOGEY"
	case 2: return "DOUBLE BOGEY"
	}
	return strokes < par ? "UNHEARD OF" : "NEVER MIND"
}
