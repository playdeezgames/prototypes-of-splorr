package moonlanding

// Moonlanding: bring the Eagle down on a landing spot. After "Moonlanding" by Herb Sandy; the second mission is after
// "Earth-Port II" by Phillip Case (both SoftSide, October 1980).
// From Moonlanding: a random moon with a landing spot 15 to 100 wide; thrust 1 to 7, which holds the ship up at 3 and
// also drives the side thrusters; the start, the speeds, a limit of ten across and down on the spot; and the rating.
// From Earth-Port II: no gravity, only the speed you have; six ranks that set it and the oxygen; the far view of the
// mountains with the port in a cleft, then the close view of the bay; the landing speeds; the points.
// Changed: both run smoothly, where the originals moved once or twice a second. The fuel burns five times as fast, or it
// would never run out. The moon keeps below the top of the view, and only the bay will do to land in at the port.

import "core:math"

V :: [2]f32
Mission :: enum {Moon, Port}
End :: enum {None, Landed, Fast, Missed, No_Air}
// Fast: on the spot, but too fast. Missed: down somewhere else.

// ---- the moon, in the Apple's pixels ----
MOON_W :: 280
MOON_H :: 160
SIZES := [5]int{100, 60, 40, 25, 15}
BEAT :: 2.6 // moves of the listing in a second
GRAVITY :: 3.0 / 7
PUSH :: 1.0 / 7 // for each step of thrust
SIDE :: 0.8 / 3.5
FUEL :: 20000.0
FOOT :: 6 // from the middle of the ship to the ground
SOFT :: 1.0 // shown as ten

// ---- the port, in the TRS-80's blocks ----
TICK :: 3.0
RANKS := [6]string{"PRIVATE", "CORPORAL", "CAPTAIN", "MAJOR", "COLONEL", "GENERAL"}
SLOW :: V{3, 5}

Game :: struct {
	seed:    u64,
	mission: Mission,
	p:       V,
	v:       V, // y downward
	side:    f32, // the side thrusters: -1 pushes left
	lift:    f32, // the port only: -1 pushes up
	end:     End,
	t:       f32,
	// the moon
	size:    int, // of the landing spot
	spot:    V, // its middle
	ground:  [MOON_W]f32,
	thrust:  int, // 1 to 7
	fuel:    f32,
	// the port
	rank:    int, // from 1
	near:    bool, // the close view
	switched: bool, // the view has just changed
	air:     f32,
}

rnd :: proc(g: ^Game) -> f32 {
	g.seed ~= g.seed << 13
	g.seed ~= g.seed >> 7
	g.seed ~= g.seed << 17
	return f32(g.seed >> 40) / f32(1 << 24)
}

start_moon :: proc(g: ^Game, size: int, seed: u64) {
	g^ = {seed = seed == 0 ? 11 : seed, mission = .Moon, size = clamp(size, 15, 100), thrust = 1, fuel = FUEL}
	for _ in 0 ..< 4 {_ = rnd(g)}
	half := f32(g.size) / 2
	lo, hi := max(half + 2, 34), min(MOON_W - 3 - half, 246)
	g.spot = {math.floor(lo + (hi - lo) * rnd(g)), 159 - math.floor(rnd(g) * 30)}
	a, b := int(g.spot.x - half), int(g.spot.x + half)
	for i in a ..= b {g.ground[i] = g.spot.y}
	roll :: proc(g: ^Game, y: f32) -> f32 {return clamp(y + (rnd(g) > 0.6 ? 1.3 : -1.3), 50, 159)}
	for i := a - 1; i >= 0; i -= 1 {g.ground[i] = roll(g, g.ground[i + 1])}
	for i in b + 1 ..< MOON_W {g.ground[i] = roll(g, g.ground[i - 1])}
	g.p, g.v = {20, 20}, {10, 4}
}

start_port :: proc(g: ^Game, rank: int) {
	g^ = {mission = .Port, rank = clamp(rank, 1, 6)}
	r := f32(g.rank)
	g.p, g.v, g.air = {5, 3}, {r * 2, r}, 30 + (60 - r * 10)
}

set_thrust :: proc(g: ^Game, n: int) {if g.mission == .Moon && g.end == .None && g.fuel > 0 {g.thrust = clamp(n, 1, 7)}}

height :: proc(g: ^Game) -> f32 {return max(g.ground[clamp(int(g.p.x), 0, MOON_W - 1)] - FOOT - g.p.y, 0)}

on_spot :: proc(g: ^Game) -> bool {return abs(g.p.x - g.spot.x) < f32(g.size) / 2 - 3}

step :: proc(g: ^Game, dt: f32) {
	left := min(dt, 0.1)
	for left > 0 && g.end == .None {
		d := min(left, 1.0 / 120)
		left -= d
		g.t += d
		if g.mission == .Moon {step_moon(g, d * BEAT)} else {step_port(g, d * TICK)}
	}
}

@(private)
step_moon :: proc(g: ^Game, d: f32) {
	th := f32(g.thrust)
	g.v.x += g.side * th * SIDE * d
	g.v.y += (GRAVITY - th * PUSH) * d
	g.p += g.v * d
	if g.p.y < 11 {g.p.y = 11; g.v.y = max(g.v.y, 0)}
	if g.p.x < 21 {g.p.x = 21; g.v.x = max(g.v.x, 0)}
	if g.p.x > 259 {g.p.x = 259; g.v.x = min(g.v.x, 0)}
	g.fuel -= 50 * (th - 1) * d
	if g.fuel <= 0 {g.fuel, g.thrust = 0, 1}
	top: f32 = 1000
	for i in int(g.p.x) - 4 ..= int(g.p.x) + 4 {top = min(top, g.ground[clamp(i, 0, MOON_W - 1)])}
	if g.p.y + FOOT < top {return}
	if !on_spot(g) {
		g.end = .Missed
	} else if g.v.y >= SOFT || abs(g.v.x) >= SOFT {
		g.end = .Fast
	} else {
		g.end = .Landed
		g.p.y = g.spot.y - FOOT
	}
}

wall :: proc(g: ^Game, x, y: int) -> bool {
	if x < 0 || y < 0 || x >= PORT_W || y >= PORT_H {return true}
	return (g.near ? NEAR[y] : FAR[y])[x] == '#'
}

@(private)
step_port :: proc(g: ^Game, d: f32) {
	g.air -= d
	if g.air <= 0 {
		g.air, g.end = 0, .No_Air
		return
	}
	g.v += V{g.side, g.lift} * d
	was := g.p.y
	g.p += g.v * (g.near ? 1 : 0.5) * d
	hi: f32 = g.near ? 122 : 124
	if g.p.x < 3 {g.p.x = 3; g.v.x = max(g.v.x, 0)}
	if g.p.x > hi {g.p.x = hi; g.v.x = min(g.v.x, 0)}
	if g.p.y < 2 {g.p.y = 2; g.v.y = max(g.v.y, 0)}
	x, y := int(g.p.x), int(g.p.y)
	if !g.near {
		if x > 70 && x < 77 && y > 23 && y < 26 { // the port is in view
			g.near, g.switched = true, true
			g.p = {52, 4}
			return
		}
		if wall(g, x, y) {g.end = .Missed}
		return
	}
	hit := wall(g, x, y) || wall(g, x + 1, y) || wall(g, x + 2, y) || wall(g, x + 1, y - 1)
	if !hit {return}
	if y == 32 && int(was) == 31 && !wall(g, x, 31) && !wall(g, x + 2, 31) && x > 52 && x < 65 { // the floor of the bay
		g.p.y = 31.5
		g.end = abs(g.v.x) < SLOW.x && abs(g.v.y) < SLOW.y ? .Landed : .Fast
		return
	}
	g.end = .Missed
}

// The rating of a pilot, or the points of a rank.
score :: proc(g: ^Game) -> int {
	if g.end != .Landed {return 0}
	if g.mission == .Moon {return int(g.fuel / 500 * (10 - max(g.v.y, 0)) * (f32(101 - g.size) / 20 + 1))}
	return int(g.air * 15 * f32(g.rank) / 2)
}
