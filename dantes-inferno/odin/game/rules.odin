package game

// Dante's Inferno, after Gerard Bernor's "CompuNovel" (SoftSide, January 1980): find your contract
// with the Devil in forty-five rooms of hell and carry it out through the gates. The map is the
// listing's DATA; the words for the rooms are new, in words.odin.
//
// An exit is a room, or one of the listing's codes (lines 2290 to 2560):
//   -2         back where you were
//   100 + r    room r, or r + 1 with the contract in hand
//   200 + r    room r, or r + 1 with it in hand after the ambush
//   500 + r    exit r, whatever that may be
// A room whose BACK is -2 does not hold you: it throws you on, by its chances, to one of the others.
//
// Read as meant, not as printed: line 1940 sets P where P1 is meant (P is only ever 0 or 1, and is
// added to room numbers); room 9 has a chance in a hundred of leading to a room 0.

ROOMS :: 45
GATES :: 5
DEAD_END :: 1
PORTAL :: 16
NEAR_RECORDS :: 44
FAR_RECORDS :: 45
PATIENCE :: 15

Dir :: enum {
	Back,
	Left,
	Up,
	Down,
	Right,
	Forward,
}

// Back, left, up, down, right, forward, as the DATA has them.
M := [ROOMS + 1][6]int {
	0  = {},
	1  = {},
	2  = {-2, 101, -2, 0, 0, 0},
	3  = {33, 2, 1, 10, 106, 4},
	4  = {3, 30, 2, 11, 2, 1},
	5  = {8, 8, 15, 10, 8, 16},
	6  = {16, 3, 2, 10, 2, 2},
	7  = {-2, 101, -2, 0, 0, 0},
	8  = {18, 18, 15, 10, 18, 9},
	9  = {-2, 33, 5, 1, 0, -2},
	10 = {-2, 101, -2, 0, 0, 0},
	11 = {1, 13, 4, 2, 1, 2},
	12 = {36, 2, 1, 2, 1, 2},
	13 = {2, 37, 2, 1, 11, 14},
	14 = {13, 1, 19, 2, 31, 31},
	15 = {-2, 101, -2, 0, 0, 0},
	16 = {5, 33, 2, 10, 1, 106},
	17 = {-2, 101, -2, 0, 0, 0},
	18 = {-2, 101, 8, 0, 0, 0},
	19 = {224, 2, 2, 14, 1, 42},
	20 = {226, 29, 2, 2, 25, 2},
	21 = {1, 226, 2, 2, 38, 25},
	22 = {-2, 33, 13, 50, 29, 30},
	23 = {2, 1, 2, 31, 44, 2},
	24 = {-2, 101, 19, 0, 0, 0},
	25 = {21, 20, 2, 2, 1, 27},
	26 = {-2, 65, -2, 50, 11, 14},
	27 = {25, 40, 2, 2, 21, 20},
	28 = {-2, 60, 221, 50, 14, 19},
	29 = {2, 43, 15, 13, 1, 1},
	30 = {34, 34, 2, 1, 4, 2},
	31 = {14, 14, 23, 2, 1, 45},
	32 = {-2, 101, 516, 0, 0, 0},
	33 = {2, 1, 2, 1, 116, 3},
	34 = {1, 35, 2, 1, 30, 30},
	35 = {2, 1, 2, 37, 34, 36},
	36 = {35, 2, 1, 37, 34, 12},
	37 = {2, 1, 35, 2, 13, 2},
	38 = {2, 21, 2, 116, 1, 2},
	39 = {41, 40, 2, 32, 21, 26},
	40 = {40, 40, 2, 2, 27, 41},
	41 = {40, 36, 2, 10, 40, 39},
	42 = {28, 28, 28, 28, 28, 28},
	43 = {2, 1, 2, 10, 29, 2},
	44 = {2, 23, 2, 10, 2, 2},
	45 = {31, 1, 2, 10, 2, 2},
}

Descent :: enum {
	First, // the contract is near, and there is an ambush at the portal
	Return, // it is further in, and the hunt is on from the section of the cursed
}

Game :: struct {
	descent:  Descent,
	room:     int,
	contract: int, // the room it is in, 0 when it is in hand
	alerted:  bool, // P: they have snatched it once
	hunt:     int, // P1
	moves:    int,
	declined: int, // M6
	from:     int, // N0 and A0: how you came to a dead end
	came:     Dir,
	won:      bool,
	rng:      u64,
}

// What a move did, in order.
Step :: struct {
	seen:   [12]int, // the rooms gone through, the last being where you are
	n:      int,
	ambush: bool,
	found:  bool, // the contract is here for the taking
}

next :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return f32(g.rng >> 40) / f32(1 << 24)
}

start :: proc(g: ^Game, descent: Descent, seed: u64) {
	g^ = {descent = descent, room = GATES, rng = seed | 1}
	g.contract = descent == .First ? NEAR_RECORDS : FAR_RECORDS
	g.declined = -5
	for _ in 0 ..< 8 {next(g)}
}

holding :: proc(g: ^Game) -> bool {return g.contract == 0}

exit :: proc(g: ^Game, room: int, dir: Dir) -> int {
	if room != DEAD_END {return M[room][int(dir)]}
	back := Dir(int(max(Dir)) - int(g.came)) // the exits are numbered in opposite pairs
	return dir == back ? g.from : 2
}

@(private)
decode :: proc(g: ^Game, code, was: int) -> int {
	i := code
	if i >= 500 {i -= 500}
	switch {
	case i == -2 || i == 0:
		return was
	case i >= 200:
		return i - 200 + (holding(g) && g.alerted ? 1 : 0)
	case i >= 100:
		return i - 100 + (holding(g) ? 1 : 0)
	}
	return i
}

move :: proc(g: ^Game, dir: Dir) -> (s: Step) {
	if g.won {return}
	g.moves += 1
	was := g.room
	code := exit(g, was, dir)
	if was != DEAD_END {
		g.from = was
		g.came = dir
	}
	last := 0
	for {
		g.room = decode(g, code, was)
		if last != 2 && s.n < len(s.seen) {
			s.seen[s.n] = g.room
			s.n += 1
		}
		last = g.room
		if g.room == DEAD_END || M[g.room][0] != -2 {break}
		row := M[g.room]
		code = row[int(Dir.Forward)]
		if f32(row[int(Dir.Down)]) > 100 * next(g) {code = row[int(Dir.Right)]}
		if f32(row[int(Dir.Left)]) > 100 * next(g) {code = row[int(Dir.Up)]}
	}
	s.found = g.room == g.contract && g.moves >= g.declined + 5
	s.ambush = hunted(g)
	g.won = holding(g) && g.room == GATES
	return
}

take :: proc(g: ^Game, yes: bool) {
	if g.room != g.contract {return}
	if yes {g.contract = 0} else {g.declined = g.moves}
}

// Lines 1890 to 2120. A tunnel's blind end (room 12) is out of their sight.
@(private)
hunted :: proc(g: ^Game) -> bool {
	if g.room == 12 || g.alerted || !holding(g) {return false}
	if g.descent == .First && g.room == PORTAL {g.hunt = 160}
	if g.hunt > 0 {g.hunt += 1}
	if g.descent == .Return && g.room == 41 {
		g.hunt += 1
	} else if g.room == 3 {
		g.hunt += 1
	}
	if g.hunt < PATIENCE {return false}
	g.alerted = true
	g.contract = FAR_RECORDS
	return true
}
