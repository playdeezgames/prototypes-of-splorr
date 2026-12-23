package game

// Parachute, after Norman McAllister's listing (SoftSide, February 1980): jump from a passing plane,
// fall forward with it, pull the ripcord, and let the wind carry you to the flag. The screen is the
// listing's 64 by 16; a jumper's place is a column and a row, moved on by the plane's step.
//
// Club is the listing. Two classes are added: Gusty (two layers of wind, up to twice as strong) and
// Canopy (the steering that the article speaks of and the listing lacks). A meet is ten jumps, as the
// listing only ever ends by pulling too late, which ends the meet here as well.

STEPS_A_SECOND :: 12.0
JUMPS :: 10
FIRST_X :: 5 // lines 165 and 166
LAST_X :: 47
PULL_BY :: 8 // line 305: below this row it is too late
LAND_ROW :: 12 // line 406
TOO_LATE_ROW :: 14 // line 208

Class :: enum {
	Club,
	Gusty,
	Canopy,
}

Stage :: enum {
	Aboard,
	Falling,
	Open,
}

Event :: enum {
	None,
	Round_Again, // the plane has gone by
	Landed,
	Too_Late,
}

Game :: struct {
	class:   Class,
	stage:   Stage,
	x:       int, // the plane
	col, row: int, // the jumper
	wait:    int,
	wind:    [LAND_ROW + 1]int, // columns a row, at each height
	steer:   int, // -1, 0, 1: Canopy only
	target:  int, // the left of the target's eight columns; the flag is three further on
	jump:    int, // 1 to JUMPS
	points:  int,
	last:    int, // for the last jump
	over:    bool,
	rng:     u64,
}

next :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 20) % u64(n))
}

start :: proc(g: ^Game, class: Class, seed: u64) {
	g^ = {class = class, rng = seed | 1}
	for _ in 0 ..< 6 {next(g, 2)}
	new_jump(g)
}

// Lines 5000 to 5080.
new_jump :: proc(g: ^Game) {
	g.stage = .Aboard
	g.x = 0
	g.col, g.row = 0, 0
	g.steer = 0
	g.jump += 1
	g.target = 16 + next(g, g.class == .Gusty ? 25 : 30) // a gust could put the far ones out of reach
	w := next(g, 3) - 1
	switch g.class {
	case .Club:
	case .Gusty, .Canopy:
		w = next(g, 5) - 2
	}
	for r in 0 ..= LAND_ROW {
		if g.class == .Gusty && r == 7 {w = next(g, 5) - 2}
		if g.class == .Canopy && r > 0 && r % 3 == 0 {w = next(g, 5) - 2}
		g.wind[r] = w
	}
}

can_jump :: proc(g: ^Game) -> bool {return g.stage == .Aboard && g.x >= FIRST_X && g.x <= LAST_X && !g.over}
can_pull :: proc(g: ^Game) -> bool {return g.stage == .Falling && g.row >= 1 && g.row <= PULL_BY && !g.over}

jump :: proc(g: ^Game) -> bool {
	if !can_jump(g) {return false}
	g.stage = .Falling
	g.col, g.row, g.wait = g.x - 5, 0, 1
	return true
}

pull :: proc(g: ^Game) -> bool {
	if !can_pull(g) {return false}
	g.stage = .Open
	g.wait = 3
	return true
}

flag :: proc(g: ^Game) -> int {return g.target + 3}

// One step of the plane.
advance :: proc(g: ^Game) -> Event {
	if g.over {return .None}
	g.x += 1
	g.wait += 1
	switch g.stage {
	case .Aboard:
		if g.x > 55 {
			g.x = 0
			return .Round_Again
		}
	case .Falling:
		if g.wait < 2 {break}
		g.wait = 0
		g.row += 1
		g.col += 1
		if g.row > TOO_LATE_ROW - 1 {
			g.over = true
			g.last = 0
			return .Too_Late
		}
	case .Open:
		if g.wait < 4 {break}
		g.wait = 0
		g.col = clamp(g.col + g.wind[g.row] + (g.class == .Canopy ? g.steer * 2 : 0), 0, 58)
		g.row += 1
		if g.row >= LAND_ROW {
			g.last = score(g)
			g.points += g.last
			if g.jump == JUMPS {g.over = true}
			return .Landed
		}
	}
	return .None
}

// The jumper's feet are two columns on from the left of the picture (line 3020).
feet :: proc(g: ^Game) -> int {return g.col + 2}

// Lines 3010 to 3400.
score :: proc(g: ^Game) -> int {
	j, t := feet(g), flag(g)
	switch {
	case t == j || t == j + 1:
		return 25
	case t < j:
		return j > t + 4 ? 1 : 10
	}
	return j + 1 < t - 4 ? 1 : 10
}
