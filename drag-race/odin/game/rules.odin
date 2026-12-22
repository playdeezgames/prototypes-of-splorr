package drag_race

// Drag Race. After "Drag Race" by Chris Freund (SoftSide, December 1979). From the listing: four
// gears; each step on the accelerator adds 4, 3.3, 2.5 or 2 to the tachometer and 1, .75, .5 or .3
// to the speed, each step off it takes some back (lines 210 to 280); shifting up, only with the
// accelerator let go, drops the tachometer to 10 (line 180); past 50 and a random 1 to 5 the engine
// blows (line 170); 60 steps and it is over (line 190). The tachometer shows T times 200 rpm and
// the speedometer S times 4 mph.
// New here: a second lane, with a driver in it, and distance, so there is a race to win.
// Pure rules: no platform imports.

STEPS :: 60
STEP_SECONDS :: 0.16

UP_T := [5]f32{0, 4, 3.3, 2.5, 2}
UP_S := [5]f32{0, 1, .75, .5, .3}
DOWN_T := [5]f32{0, 2, 1.5, 1.2, 1}
DOWN_S := [5]f32{0, .5, .4, .3, .2}

Car :: struct {
	gear:     int,
	s, t:     f32,
	step:     int,
	distance: f32,
	blown:    bool,
	blow_rpm: int,
	rng:      u64,
}

Driver :: enum {
	Alone, // the listing's game
	Rookie,
	Regular,
	Pro,
}

next_random :: proc(c: ^Car) -> f32 {
	x := c.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	c.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

reset :: proc(c: ^Car, seed: u64) {
	c^ = {gear = 1, t = 5, rng = seed | 1}
	for _ in 0 ..< 4 {next_random(c)}
}

done :: proc(c: ^Car) -> bool {return c.blown || c.step >= STEPS}
mph :: proc(c: ^Car) -> int {return int(c.s * 4 + 0.5)}
rpm :: proc(c: ^Car) -> int {return int(c.t * 200 + 0.5)}

// One pass of lines 130 to 200. shift is the gear asked for, or 0; it only takes with gas off.
advance :: proc(c: ^Car, gas: bool, shift: int) {
	if c.step >= STEPS {return}
	c.step += 1
	if c.blown { // it rolls on without an engine
		c.s = max(0, c.s - 1)
		c.distance += c.s
		return
	}
	g := c.gear
	if gas {
		c.t += UP_T[g]
		c.s += UP_S[g]
		if c.t > f32(50 + 1 + int(next_random(c) * 5)) {
			c.blown = true
			c.blow_rpm = rpm(c)
		}
	} else {
		c.s = max(0, c.s - DOWN_S[g])
		c.t = max(5, c.t - DOWN_T[g])
		if shift > g && shift <= 4 {
			c.gear = shift
			c.t = 10
		}
	}
	c.distance += c.s
}

// The driver in the other lane: when to let up and shift.
drive :: proc(c: ^Car, d: Driver) -> (gas: bool, shift: int) {
	limit: f32
	switch d {
	case .Alone:
		return false, 0
	case .Rookie:
		limit = 40
		if next_random(c) < 0.08 {return false, 0} // a foot that wanders
	case .Regular:
		limit = 46
		if next_random(c) < 0.03 {return false, 0}
	case .Pro:
		limit = 51
	}
	if c.t + UP_T[c.gear] > limit {
		if c.gear < 4 {return false, c.gear + 1}
		return false, 0
	}
	return true, 0
}

Verdict :: enum {
	Slow,
	Fair,
	Good, // over 130, the article says
	Pro, // over 135
}

verdict :: proc(c: ^Car) -> Verdict {
	v := c.s * 4
	return v > 135 ? .Pro : v > 130 ? .Good : v > 110 ? .Fair : .Slow
}

// 0 for you, 1 for the other lane, -1 for a dead heat: the car further down the strip.
winner :: proc(you, them: ^Car) -> int {
	if you.distance == them.distance {return -1}
	return you.distance > them.distance ? 0 : 1
}
