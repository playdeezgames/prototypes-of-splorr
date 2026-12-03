package collision

// Collision. After "Collision" by David Bohlke (SoftSide, July 1979), "a driving reaction game".
// From the listing: the road is printed on the bottom line and every pass of the loop scrolls
// the screen up a line, so it streams up past your car on the top line: four rail characters, a
// lane twenty wide, four more. It bends: it drifts one column a pass, turning back after
// RND(10) + the curve setting passes (long curves 50, gentle 30, many 10). One pass in CN an
// oncoming car appears in the lane (light traffic 13, medium 9, heavy 5). B steers left and N
// right by a step of 2 to 4 columns dealt for each run. The car crashes when the row under it
// has a lit pixel at its left or right edge (line 505's POINTs). A run scores its passes plus five
// for each car; five runs each for up to five players, totalled on a scoreboard.
// Readings: a car counts when it has come level with yours (the listing counts it when it
// appears, crash or not); the arrows steer while held, as the issue's Take A Part offers.
// New here: a best score kept for each speed, traffic and road.
// Pure rules: no platform imports.

import "proto:trs80"

MAX_PLAYERS :: 5
RUNS :: 5

RAIL_L :: 153
RAIL_R :: 166
CAR_L :: 155 // the oncoming car, RC$
CAR_R :: 167

Speed :: enum {
	Slow,
	Normal,
	Fast,
}
Traffic :: enum {
	Light,
	Medium,
	Heavy,
}
Curves :: enum {
	Long,
	Gentle,
	Many,
}

TRAFFIC_CN := [Traffic]int {
	.Light  = 13,
	.Medium = 9,
	.Heavy  = 5,
}
CURVE_CR := [Curves]int {
	.Long   = 50,
	.Gentle = 30,
	.Many   = 10,
}

Phase :: enum {
	Ready, // "PRESS ENTER FOR YOUR TURN"
	Driving,
	Crashed,
	Scoreboard,
	Over,
}

Game :: struct {
	scr:      trs80.Screen,
	players:  int,
	speed:    Speed,
	traffic:  Traffic,
	curves:   Curves,
	score:    [MAX_PLAYERS][RUNS]int,
	run:      int, // GA - 1
	player:   int, // Z - 1
	phase:    Phase,
	// the run in hand (line 240)
	r:        int, // road address on the bottom line, 960 to 995
	a:        int, // car column, 5 to 60
	am:       int, // steering step
	r1, r2, r3: int,
	ct, cp:   int,
	steer:    int, // -1, 0 or +1 waiting for the next pass
	rng:      u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

// RND(n): 1 to n.
rnd :: proc(g: ^Game, n: int) -> int {
	return 1 + min(n - 1, int(next_random(g) * f32(n)))
}

init :: proc(g: ^Game, players: int, speed: Speed, traffic: Traffic, curves: Curves, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.players = clamp(players, 1, MAX_PLAYERS)
	g.speed = speed
	g.traffic = traffic
	g.curves = curves
	g.phase = .Ready
}

// Line 240: a fresh road and car for the player in hand.
begin_run :: proc(g: ^Game) {
	trs80.cls(&g.scr)
	g.r = 960 + rnd(g, 20)
	g.a = 20
	g.am = rnd(g, 3) + 1
	g.r1 = 30
	g.r2 = 0
	g.r3 = 1
	g.ct = 0
	g.cp = 0
	g.steer = 0
	g.phase = .Driving
}

road_string :: proc() -> string {
	b: [28]u8
	for i in 0 ..< 4 {b[i] = RAIL_L}
	for i in 4 ..< 24 {b[i] = trs80.BLANK}
	for i in 24 ..< 28 {b[i] = RAIL_R}
	return trs80.chrs(..b[:])
}

// One pass of lines 500 to 599. Returns true if the car crashed.
tick :: proc(g: ^Game, left_held := false, right_held := false) -> bool {
	if g.phase != .Driving {return false}
	s := &g.scr
	// cars in the row under yours are about to come level: count them as passed (a reading)
	under := 0
	for c in 0 ..< trs80.COLS {if s.c[1][c] == CAR_L {under += 1}}
	// line 500: the road on the bottom line, the screen scrolls
	trs80.print_at(s, g.r, road_string(), true)
	if rnd(g, TRAFFIC_CN[g.traffic]) == 1 {
		trs80.print_at(s, g.r + rnd(g, 18) - 61, trs80.chrs(CAR_L, CAR_R), false, 1)
	}
	// the cars that were under you have scrolled level with you and on past: passed
	g.cp += under
	// line 505: the car and its check
	trs80.print_at(s, g.a, trs80.chrs(RAIL_L, RAIL_R), false, 2)
	if trs80.point(s, g.a * 2, 3) || trs80.point(s, g.a * 2 + 3, 3) {
		crash(g)
		return true
	}
	// lines 510 and 515: the bend
	g.r2 += 1
	if g.r2 > g.r1 {
		g.r1 = rnd(g, 10) + CURVE_CR[g.curves]
		g.r2 = 0
		g.r3 = -g.r3
	}
	g.r += g.r3
	if g.r > 995 {g.r = 995} else if g.r < 960 {g.r = 960}
	// lines 520 and 530: steering
	d := g.steer
	if left_held {d = -1} else if right_held {d = 1}
	g.a += d * g.am
	g.steer = 0
	g.a = clamp(g.a, 5, 60)
	g.ct += 1
	return false
}

// A key press (B or N): one step on the next pass.
press :: proc(g: ^Game, dir: int) {
	if g.phase == .Driving {g.steer = dir}
}

crash :: proc(g: ^Game) {
	// line 600: the wreck
	m1 := g.a * 2 + 2
	for n in 2 ..= 6 + rnd(g, 5) {
		for m in m1 ..= m1 + n * 4 {
			if rnd(g, 4) > 2 || m < 0 || m > 127 {continue}
			trs80.set(&g.scr, m, n, 3)
		}
		m1 -= rnd(g, 4)
	}
	g.score[g.player][g.run] = g.ct + g.cp * 5
	g.phase = .Crashed
}

// Lines 310 to 380: on to the next player, the scoreboard after each round, the end after five.
next :: proc(g: ^Game) {
	switch g.phase {
	case .Crashed:
		g.player += 1
		if g.player >= g.players {
			g.player = 0
			g.phase = .Scoreboard
		} else {
			g.phase = .Ready
		}
	case .Scoreboard:
		g.run += 1
		g.phase = g.run >= RUNS ? .Over : .Ready
	case .Ready:
		begin_run(g)
	case .Driving, .Over:
	}
}

total :: proc(g: ^Game, p: int) -> int {
	t := 0
	for r in 0 ..< RUNS {t += g.score[p][r]}
	return t
}

score_now :: proc(g: ^Game) -> int {
	return g.ct + g.cp * 5
}
