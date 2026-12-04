package engineer

// Engineer. After David Bohlke's listing (SoftSide, September 1979): build a trestle that joins
// the two blocks at the top of the screen, a beam a day. A blinking guide drops onto the work and
// is moved left, right or down until it meets something; there the beam starts, and it is set up
// (a post), up and to the right, or to the right. The right end must be supported, except for a
// post. A bridge inspector walks the work after each beam, turning round each time; no beam may
// start above his feet. When something stands at every fifth column across the top, the bridge is
// done, and the score is the days it took.
// Everything is on the TRS-80's 128 by 48 graphics grid, and the listing's tests are POINTs on it,
// kept here: the canyon's walls (lines 160 to 210), the guide's drop and moves (240 to 430), the
// beam (510 to 630), the inspector's walk (790 to 920) and the check for the finished bridge (960
// to 990).
// Readings: a beam that breaks the rule comes down exactly as it went up (the listing retraced
// ten steps, which could also clear older work); the guide stops at the screen's edges (the
// listing would have failed there).
// New here: up to four players building in turn, each on their own canyon, and the fewest days on
// record. If the inspector boxes you in, you may give up, as the article says.
// Pure rules: no platform imports.

GW :: 128
GH :: 48
MAX_PLAYERS :: 4

Kind :: enum u8 {
	Empty,
	Rock, // the blocks, the canyon walls and the floor
	Beam,
	Inspector,
}

Dir :: enum {
	Post = 1, // up, a shorter beam
	Rising = 2, // up and to the right
	Flat = 3, // to the right
}

Phase :: enum {
	Guide, // moving the guide
	Choose, // the guide has met something: which way?
	Inspecting,
	Done,
	Given_Up,
}

Game :: struct {
	px:          [GH][GW]Kind,
	m, n:        int, // the guide (two pixels, m and m+1)
	ix, iy:      int, // the inspector's feet (lines 1030 to 1060)
	walking_right: bool, // the listing's W
	steps:       int, // the inspector's steps left this inspection
	day:         int,
	phase:       Phase,
	rng:         u64,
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

point :: proc(g: ^Game, x, y: int) -> bool {
	if x < 0 || x >= GW || y < 0 || y >= GH {return true}
	return g.px[y][x] != .Empty
}

put :: proc(g: ^Game, x, y: int, k: Kind) {
	if x < 0 || x >= GW || y < 0 || y >= GH {return}
	g.px[y][x] = k
}

init :: proc(g: ^Game, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	// line 140: the blocks, STRING$(4,191) at 128 and 188
	for y in 6 ..= 8 {
		for x in 0 ..= 7 {put(g, x, y, .Rock)}
		for x in 120 ..= 127 {put(g, x, y, .Rock)}
	}
	// line 160: the floor
	for x in 8 ..= 127 {put(g, x, 43, .Rock)}
	// lines 170 to 210: the walls narrow as they go down
	y, d, x := 8, 114, 6
	for {
		for k in 0 ..= 3 {
			put(g, x + k, y, .Rock)
			put(g, x + d - k, y, .Rock)
		}
		y += 1
		if rnd(g, 9) > 2 {
			x += 1
			d -= 2
		}
		if y == 43 {break}
	}
	// line 220: the inspector
	g.ix = 45 + rnd(g, 30)
	g.iy = 42
	inspector(g, true)
	new_guide(g)
}

// Lines 1030 to 1060: the inspector's seven pixels.
INSPECTOR := [7][2]int{{0, 0}, {1, -1}, {2, 0}, {1, -3}, {0, -2}, {1, -2}, {2, -2}}

inspector :: proc(g: ^Game, on: bool) {
	for p in INSPECTOR {put(g, g.ix + p[0], g.iy + p[1], on ? .Inspector : .Empty)}
}

// Lines 240 to 290: the guide drops onto the work, then rises ten.
new_guide :: proc(g: ^Game) {
	g.m = rnd(g, 50) + 40
	g.n = 0
	for !point(g, g.m, g.n + 1) {g.n += 1}
	g.n = max(g.n - 10, 0)
	g.phase = .Guide
}

Move :: enum {
	Left,
	Right,
	Down,
}

// Lines 330 to 430. Meeting something sets the beam's start (true).
move_guide :: proc(g: ^Game, mv: Move) -> bool {
	if g.phase != .Guide {return false}
	switch mv {
	case .Right:
		if g.m + 3 >= GW {return false}
		if point(g, g.m + 2, g.n) {g.phase = .Choose; return true}
		g.m += 2
	case .Left:
		if g.m - 2 < 0 {return false}
		if point(g, g.m - 1, g.n) {g.phase = .Choose; return true}
		g.m -= 2
	case .Down:
		if point(g, g.m, g.n + 1) {g.phase = .Choose; return true}
		g.n += 1
	}
	return false
}

// Line 450: a beam must start at or below the inspector's feet.
below_inspector :: proc(g: ^Game) -> bool {
	return g.n >= g.iy
}

Beam_Verdict :: enum {
	Set,
	Above_Inspector, // a new guide is dropped
	Unsupported, // the beam comes down; the day is spent
	Not_Now,
}

// Lines 450 to 760.
set_beam :: proc(g: ^Game, d: Dir) -> Beam_Verdict {
	if g.phase != .Choose {return .Not_Now}
	if !below_inspector(g) {
		new_guide(g)
		return .Above_Inspector
	}
	g.day += 1
	before := g.px
	m, n := g.m, g.n
	ok := false
	i := 1
	for i <= 10 {
		if m > 122 || n < 4 || m < 2 {break}
		put(g, m, n, .Beam); put(g, m + 1, n, .Beam); put(g, m + 2, n, .Beam)
		if point(g, m + 3, n) {ok = true; break}
		switch d {
		case .Post:
			i += rnd(g, 2)
			n -= 1
		case .Rising:
			m += 2
			n -= 1
		case .Flat:
			m += 2
		}
		i += 1
	}
	if !ok {ok = point(g, m + 2, n - 1) || d == .Post}
	if !ok {
		g.px = before
		new_guide(g)
		return .Unsupported
	}
	start_inspection(g)
	return .Set
}

// Line 800 and 810: he turns round, and walks RND(40)+10 steps.
start_inspection :: proc(g: ^Game) {
	g.walking_right = !g.walking_right
	g.steps = rnd(g, 40) + 10
	g.phase = .Inspecting
}

// Lines 820 to 920: one step of the walk. False when the inspection is over.
inspect_step :: proc(g: ^Game) -> bool {
	if g.phase != .Inspecting {return false}
	inspector(g, false)
	x, y := g.ix, g.iy
	if !g.walking_right {
		if !point(g, x - 2, y + 1) && !point(g, x, y + 1) && !point(g, x + 2, y + 1) {
			y += 1
		} else if !point(g, x - 1, y) {
			x -= 1
		} else if !point(g, x, y - 1) {
			y -= 1
		}
	} else {
		if !point(g, x, y + 1) && !point(g, x + 3, y + 1) {
			y += 1
		} else if !point(g, x + 3, y) {
			x += 1
		} else if !point(g, x, y - 1) {
			y -= 1
		}
	}
	g.ix, g.iy = x, y
	inspector(g, true)
	g.steps -= 1
	if g.steps <= 0 || y < 6 || x < 8 || x > 122 {
		if finished(g) {
			g.phase = .Done
		} else {
			new_guide(g)
		}
		return false
	}
	return true
}

// Lines 960 to 990: something at every fifth column from 15 to 115, rows 4 to 8.
finished :: proc(g: ^Game) -> bool {
	for i := 15; i <= 115; i += 5 {
		any := false
		for j in 4 ..= 8 {
			if point(g, i, j) {any = true}
		}
		if !any {return false}
	}
	return true
}

give_up :: proc(g: ^Game) {
	if g.phase != .Done {g.phase = .Given_Up}
}
