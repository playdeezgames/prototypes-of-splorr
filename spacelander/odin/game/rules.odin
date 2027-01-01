package spacelander

// Spacelander, after Jack and Bob Wiener's program for the Atari (SoftSide, July 1981). Push the ship up, left or
// right against the planet's pull and set both legs on a pad: four pay points, the fifth fills the tank. Forces, fuel,
// pads and the landing speed are the listing's, in its units and ticks. New here: one unbroken world with a view that
// closes in near a pad (the listing drew each pad as a scene of its own), planets dealt at random besides its own one,
// a fuel
// pad that gives less every time, so that a game comes to an end, and a bonus for landing on all four others.

WIDE :: 160
CEILING :: -34
START_Y :: -28 // of the feet
LEG :: 1.5 // from the middle to a leg
TALL :: 5
FULL :: 1500
LESS :: 150
CRASH :: 300
SOFT :: 0.75
PULL :: 0.02
RATE :: 16 // ticks a second

SET :: 2500 // for all four, then they start over

Event :: enum {Landed, Fuel, Set, Crashed, Dry, Low, Over}
Events :: bit_set[Event]
Phase :: enum {Ready, Fly, Down, Wreck, Over}
Pad :: struct {a, b, y: f32, pays: int} // pays 0 is the fuel
Spot :: struct {x, y: f32}

// The listing's pads, each with the hills about it, in strips 32 wide.
STRIP :: 32
SHAPES := [5][7]Spot {
	{{0, 60}, {6, 40}, {9, 56}, {12.5, 69}, {19.5, 69}, {25, 60}, {30, 52}}, // fuel
	{{0, 50}, {4, 40}, {9, 50}, {13.5, 56}, {20.5, 56}, {27, 51}, {31, 55}}, // 100
	{{0, 56}, {11, 50}, {19, 66}, {21.5, 74}, {28.5, 74}, {30, 64}, {31, 56}}, // 300
	{{0, 54}, {5, 38}, {10, 48}, {12.5, 50}, {19.5, 50}, {26, 40}, {31, 52}}, // 200
	{{0, 53}, {10, 47}, {14, 64}, {15.5, 73}, {22.5, 73}, {24, 64}, {27, 49}}, // 900
}
PAYS := [5]int{0, 100, 300, 200, 900}

Game :: struct {
	phase:  Phase,
	ground: [5 * 7]Spot,
	pads:   [5]Pad,
	x, y:   f32, // the middle, and the feet
	h:      f32, // across, a tick
	up, pull: f32, // the listing's two halves of the speed down
	push:   [3]bool, // left, up, right
	fuel:   f32,
	score:  int,
	refuels: int,
	landed: [5]int,
	crashes: int,
	lit:    [5]bool, // the paying pads landed on since the last set
	last:   int, // the pad just landed on
	wait:   f32,
	dry:    bool,
	rng:    u64,
}

rnd :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return f32((g.rng >> 11) % 100000) / 100000
}

start :: proc(g: ^Game, seed: u64, own: bool) {
	g^ = {rng = seed | 1, fuel = FULL}
	for _ in 0 ..< 8 {rnd(g)}
	order := [5]int{0, 1, 2, 3, 4}
	if !own {for i := 4; i > 0; i -= 1 {j := int(rnd(g) * f32(i + 1)); order[i], order[j] = order[j], order[i]}}
	for s, i in order {
		at := f32(i * STRIP)
		dx, dy: f32 = 0, 0
		if !own {dx, dy = rnd(g) * 3 - 1.5, rnd(g) * 8 - 5}
		for p, k in SHAPES[s] {
			q := p
			if !own {
				if k > 0 {q.x = clamp(q.x + dx, 0.5, 31.5)}
				q.y += dy
				if k == 1 || k == 5 {q.y += rnd(g) * 6 - 3}
			}
			g.ground[i * 7 + k] = {at + q.x, q.y}
		}
		a, b := g.ground[i * 7 + 3], g.ground[i * 7 + 4]
		g.pads[i] = {a.x, b.x, a.y, PAYS[s]}
	}
	again(g)
}

again :: proc(g: ^Game) {
	g.x, g.y = WIDE / 2, START_Y
	g.h, g.up, g.pull = 0, 0, 0
	g.phase = .Ready
	g.wait = 16
}

round_x :: proc(x: f32) -> f32 {
	r := x
	for r < 0 {r += WIDE}
	for r >= WIDE {r -= WIDE}
	return r
}

// The height of the ground at x; y grows downward.
ground :: proc(g: ^Game, at: f32) -> f32 {
	x := round_x(at)
	n := len(g.ground)
	for i in 0 ..< n {
		a := g.ground[i]
		b := i + 1 < n ? g.ground[i + 1] : Spot{g.ground[0].x + WIDE, g.ground[0].y}
		if x >= a.x && x <= b.x {return b.x - a.x < 0.001 ? min(a.y, b.y) : a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)}
	}
	return g.ground[0].y
}

down :: proc(g: ^Game) -> f32 {return g.up + g.pull}

tank :: proc(g: ^Game) -> f32 {return f32(max(FULL - LESS * (g.refuels + 1), 0))} // what the next refuelling gives

crash :: proc(g: ^Game) -> (e: Events) {
	e = {.Crashed}
	g.crashes += 1
	g.fuel = max(g.fuel - CRASH, 0)
	g.phase = .Wreck
	g.wait = 26
	return
}

// dt in ticks, small
tick :: proc(g: ^Game, dt: f32) -> (e: Events) {
	switch g.phase {
	case .Over:
	case .Ready:
		g.wait -= dt
		if g.wait <= 0 || g.push != {} {g.phase = .Fly}
	case .Down, .Wreck:
		g.wait -= dt
		if g.wait <= 0 {if g.fuel <= 0 {g.phase = .Over; e += {.Over}} else {again(g)}}
	case .Fly:
		had := g.fuel
		if g.fuel > 0 {
			if g.push[0] != g.push[2] {
				g.h = clamp(g.h + (g.push[2] ? f32(0.05) : -0.05) * dt, -2, 2)
				g.fuel -= dt
			}
			if g.push[1] {
				// the engine bites harder on the way down than on the way up
				g.up -= (down(g) < 0 ? f32(0.03) : 0.06) * dt
				g.fuel -= 2 * dt
			}
			g.fuel = max(g.fuel, 0)
			if g.fuel == 0 {e += {.Dry}} else if had >= 300 && g.fuel < 300 {e += {.Low}}
		}
		g.pull += PULL * dt
		was := g.y
		g.x = round_x(g.x + g.h * dt)
		g.y += down(g) * dt
		if g.y < CEILING {g.y = CEILING; g.up, g.pull = 0, 0}
		// both legs over one pad?
		for p, i in g.pads {
			if g.x - LEG < p.a || g.x + LEG > p.b {continue}
			if g.y < p.y {return}
			g.y = p.y
			if down(g) >= SOFT || was > p.y + 1 {e += crash(g); return}
			g.last = i
			g.landed[i] += 1
			g.phase = .Down
			g.wait = 30
			g.score += p.pays
			e += {.Landed}
			if p.pays > 0 {
				g.lit[i] = true
				n := 0
				for l in g.lit {n += int(l)}
				if n == 4 {g.score += SET; g.lit = {}; e += {.Set}}
			}
			if p.pays == 0 {g.fuel = max(g.fuel, tank(g)); g.refuels += 1; e += {.Fuel}}
			return
		}
		for k in -3 ..= 3 {
			if g.y >= ground(g, g.x + f32(k) * LEG / 3) {e += crash(g); return}
		}
	}
	return
}
