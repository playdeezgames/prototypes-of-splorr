package angle_cannon

// Angle Cannon, after the program by David Bohlke (SoftSide, January 1981). A gun slides to and fro and always fires
// up at 45 degrees: the shot comes off the ceiling and down to the wall, so where the gun stands decides how high
// it lands. On the listing's 80 by 40 squares. Pure rules.

LEFT, RIGHT :: 4, 41 // the gun turns past 5 and 40
CEILING :: 1
FLOOR :: 38
WALL :: 79
MISSES :: 62 // the blue bar runs from 8 to 70
PASSES :: 19 // the green bar grows by two each time the gun turns
SHOT :: 0.22 // the gun waits while a shot is in the air
Level :: enum u8 {Learner, Listing, Quick}
SPEED := [Level]f32{.Learner = 7, .Listing = 11, .Quick = 18} // squares a second

Game :: struct {
	level:  Level,
	x, dir: f32,
	target: [2]int, // the top of each, three squares high
	hits:   int,
	misses: int,
	passes: int,
	flight: f32, // what is left of a shot
	shot_x: f32,
	struck: int, // the target the last shot hit, -1 none
	over:   bool,
	rng:    u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

start :: proc(g: ^Game, level: Level, seed: u64) {
	g^ = {level = level, x = 10, dir = 1, struck = -1, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
	place(g)
}

// Lines 920 and 922, but never one on top of the other.
place :: proc(g: ^Game) {
	g.target[0] = rnd(g, 35) + 2
	for {
		g.target[1] = rnd(g, 35) + 2
		if abs(g.target[0] - g.target[1]) > 4 {return}
	}
}

// How high up the wall a shot from x lands, counted down from the top.
lands :: proc(x: f32) -> f32 {return 43 - x}

fire :: proc(g: ^Game) -> bool {
	if g.over || g.flight > 0 {return false}
	g.flight, g.shot_x, g.struck = SHOT, g.x, -1
	for y, i in g.target {
		if abs(lands(g.x) - f32(y + 1)) <= 1.5 {g.struck = i}
	}
	if g.struck >= 0 {g.hits += 1} else {g.misses += 1}
	return true
}

Event :: enum u8 {None, Turned, Landed, Over}

step :: proc(g: ^Game, dt: f32) -> Event {
	if g.over {return .None}
	if g.flight > 0 {
		g.flight -= dt
		if g.flight > 0 {return .None}
		g.flight = 0
		if g.struck >= 0 {place(g)}
		if g.misses >= MISSES {g.over = true; return .Over}
		return .Landed
	}
	g.x += g.dir * SPEED[g.level] * dt
	if g.x > LEFT && g.x < RIGHT {return .None}
	g.x = clamp(g.x, LEFT, RIGHT)
	g.dir = -g.dir
	g.passes += 1
	if g.passes == PASSES {g.over = true; return .Over}
	return .Turned
}

// Hits out of a hundred shots.
proficiency :: proc(g: ^Game) -> int {return g.hits == 0 ? 0 : g.hits * 100 / (g.hits + g.misses)}
