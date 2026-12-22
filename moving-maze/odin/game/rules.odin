package game

// Moving Maze, after Paul Klinger's listing (SoftSide, January 1980): three bands of four rows,
// each row made of 16-character pieces and sliding round the screen, right and left by turns.
// Steer a dot from the top to the bottom without touching a wall; a bump starts the band again.
// The listing's machine code (lines 50 to 180) is only the sliding, done here a character at a time.
//
// The pieces come up at random. A row of nothing but closed ones could not be passed, so it is
// drawn again.

COLS :: 64
W :: 128 // graphics pixels
H :: 48
LAST_Y :: 44 // past this and you are out (line 950)
BANDS :: 3
STARTS := [BANDS]int{1, 16, 31} // lines 610 to 630
STEP_SECONDS :: 1.0 / 12 // four looks at the arrows to each slide and third of a second

Dir :: enum {
	None,
	Up,
	Down,
	Left,
	Right,
}

Event :: enum {
	None,
	Bump,
	Band, // into the next band
	Out,
}

Maze :: struct {
	level:   int, // 1 to 3
	first:   [BANDS][4][COLS]u8, // as built
	rows:    [BANDS][4][COLS]u8, // as it is now
	x, y:    int,
	band:    int, // the furthest start reached
	tick:    int,
	oopses:  int,
	done:    bool,
	rng:     u64,
}

next :: proc(m: ^Maze) -> u64 {
	m.rng ~= m.rng << 13
	m.rng ~= m.rng >> 7
	m.rng ~= m.rng << 17
	return m.rng >> 11
}

rnd :: proc(m: ^Maze, n: int) -> int {return int(next(m) % u64(n)) + 1}

// Lines 290 to 370, as runs of (how many, character).
piece :: proc(k: int) -> (p: [16]u8) {
	Run :: struct {
		n: int,
		c: u8,
	}
	runs: [16]Run
	switch k {
	case 1:
		runs = {0 = {5, 140}, 1 = {6, 128}, 2 = {5, 140}}
	case 2:
		runs = {0 = {1, 191}, 1 = {5, 128}, 2 = {4, 140}, 3 = {5, 128}, 4 = {1, 191}}
	case 3:
		runs = {0 = {1, 143}, 1 = {4, 131}, 2 = {6, 176}, 3 = {4, 131}, 4 = {1, 143}}
	case 4:
		runs = {0 = {1, 191}, 1 = {4, 128}, 2 = {1, 191}, 3 = {4, 128}, 4 = {1, 191}, 5 = {4, 128}, 6 = {1, 191}}
	case 5:
		runs = {0 = {1, 191}, 1 = {4, 176}, 2 = {6, 179}, 3 = {4, 131}, 4 = {1, 191}}
	case 6:
		runs = {0 = {1, 191}, 1 = {4, 176}, 2 = {1, 179}, 3 = {4, 131}, 4 = {1, 179}, 5 = {4, 176}, 6 = {1, 191}}
	case 7:
		return {188, 176, 128, 131, 143, 128, 176, 176, 176, 176, 128, 143, 131, 128, 176, 188}
	case 8:
		runs = {0 = {1, 191}, 1 = {4, 176}, 2 = {1, 188}, 3 = {1, 140}, 4 = {2, 143}, 5 = {1, 140}, 6 = {1, 188}, 7 = {4, 176}, 8 = {1, 191}}
	case:
		runs = {0 = {1, 191}, 1 = {6, 140}, 2 = {1, 143}, 3 = {1, 140}, 4 = {1, 188}, 5 = {5, 140}, 6 = {1, 191}}
	}
	at := 0
	for r in runs {
		for _ in 0 ..< r.n {
			p[at] = r.c
			at += 1
		}
	}
	return
}

// Lines 440 to 520: which pieces each band is made of, and which its last may be (0 = left empty).
Mix :: struct {
	n, from, last_n, last_from: int,
}
MIX := [3][BANDS]Mix {
	{{4, 0, 0, 0}, {4, 0, 3, 4}, {4, 0, 2, 7}},
	{{7, 0, 3, 4}, {7, 0, 2, 7}, {6, 1, 2, 7}},
	{{6, 2, 4, 5}, {6, 3, 2, 7}, {5, 4, 3, 4}},
}

start :: proc(m: ^Maze, level: int, seed: u64) {
	m^ = {level = clamp(level, 1, 3), rng = seed | 1}
	for _ in 0 ..< 8 {next(m)}
	for b in 0 ..< BANDS {
		mix := MIX[m.level - 1][b]
		for r in 0 ..< 4 {
			for {
				open := false
				for i in 0 ..< 4 {
					last := r == 3 && i == 3
					k := last ? (mix.last_n == 0 ? 0 : rnd(m, mix.last_n) + mix.last_from) : rnd(m, mix.n) + mix.from
					p: [16]u8
					if k == 0 {for j in 0 ..< 16 {p[j] = 128}} else {p = piece(k)}
					if last {p[15] = 128} // the string stops at 255 characters
					copy(m.first[b][r][i * 16:], p[:])
					open ||= k < 8 && !last
				}
				if open {break}
			}
		}
	}
	m.rows = m.first
	begin_band(m)
}

begin_band :: proc(m: ^Maze) {
	m.rows = m.first
	m.x = rnd(m, 80) + 20
	m.y = STARTS[m.band]
	m.tick = 0
}

// The screen row a band's row is on: 1 to 4, 6 to 9 and 11 to 14.
screen_row :: proc(band, r: int) -> int {return band * 5 + 1 + r}

wall :: proc(m: ^Maze, x, y: int) -> bool {
	if x < 0 || x >= W || y < 0 || y >= H {return false}
	row := y / 3 - 1
	if row < 0 || row >= 15 || row % 5 == 4 {return false}
	c := m.rows[row / 5][row % 5][x / 2] - 128
	return c & (1 << uint((y % 3) * 2 + x % 2)) != 0
}

slide :: proc(m: ^Maze) {
	for b in 0 ..< BANDS {
		for r in 0 ..< 4 {
			row := &m.rows[b][r]
			if r % 2 == 0 {
				end := row[COLS - 1]
				#reverse for _, i in row {if i > 0 {row[i] = row[i - 1]}}
				row[0] = end
			} else {
				end := row[0]
				for i in 0 ..< COLS - 1 {row[i] = row[i + 1]}
				row[COLS - 1] = end
			}
		}
	}
}

// One look at the arrows (lines 700 to 745), and every fourth one the maze slides.
advance :: proc(m: ^Maze, d: Dir) -> Event {
	if m.done {return .None}
	bumped := false
	#partial switch d {
	case .Up:
		m.y = max(1, m.y - 1)
	case .Down:
		m.y += 1
	case .Left:
		m.x = max(1, m.x - 1)
	case .Right:
		m.x = min(W - 1, m.x + 1)
	}
	if m.y > LAST_Y {
		m.done = true
		return .Out
	}
	bumped = wall(m, m.x, m.y)
	m.tick += 1
	if !bumped && m.tick % 4 == 0 {
		slide(m)
		bumped = wall(m, m.x, m.y)
	}
	if bumped {
		m.oopses += 1
		return .Bump
	}
	if m.band < BANDS - 1 && m.y >= STARTS[m.band + 1] - 1 {
		m.band += 1
		return .Band
	}
	return .None
}

// Line 1100.
points :: proc(m: ^Maze, seconds: f32) -> int {return max(0, int(34000 - seconds * 10 - f32(5 * m.oopses)) * m.level)}
