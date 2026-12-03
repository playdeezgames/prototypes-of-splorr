package tank

// Tank (Search and Capture). After "Tank: Search and Capture" by James Garon (SoftSide, July
// 1979). From the listing, in the TRS-80's 32-character mode (so a column here is one of 32):
//   The field is walled (row 1 and row 15, columns 1 and 31) with a small barrier in front of each
//   tank (columns 6-7 of row 4, columns 25-26 of row 12). Black starts at column 2, row 2 facing
//   southeast and White at column 28, row 13 facing northwest. A tank is three characters by two
//   rows, drawn in eight headings (lines 100 to 170), and leaves its letter (B or W) behind on
//   every square it leaves.
//   Black turns with A and D and drives with S; White with J, L and K. The loop alternates the two
//   (the keys are read while held, through the keyboard matrix); a forward move is two columns
//   across or one row up or down (both on a diagonal), refused into a wall or barrier.
//   A number from 1 to 9 waits at a random square (moved to the middle if it falls on a barrier);
//   the tank that runs over it scores its value and another appears. Numbers dropped among the
//   tracks are hard to see. The clock runs from 100 down; most points wins.
// Readings: a number is scored by the tank that covers it; tanks may pass over each other, as in
// the listing.
// New here: a computer driver for White (a Recruit, who dawdles, or a Sergeant, who plans the
// shortest drive), touch controls.
// Pure rules: no platform imports.

COLS :: 32
ROWS :: 16
TIME :: 1000 // tenths of a "second" (line 600)

BLACK :: 0
WHITE :: 1

DX := [8]int{0, 2, 2, 2, 0, -2, -2, -2}
DY := [8]int{-1, -1, 0, 1, 1, 1, 0, -1}

// Lines 100 to 170: A(player, heading), top row then bottom row, as character codes.
SPRITES := [2][8][2][3]u8 {
	{
		{{32, 168, 32}, {170, 183, 191}},
		{{160, 180, 134}, {139, 158, 129}},
		{{168, 188, 32}, {170, 190, 131}},
		{{184, 173, 144}, {130, 135, 164}},
		{{168, 156, 188}, {130, 171, 131}},
		{{160, 158, 180}, {152, 139, 129}},
		{{32, 168, 188}, {130, 171, 190}},
		{{137, 184, 144}, {130, 173, 135}},
	},
	{
		{{32, 168, 32}, {170, 191, 191}},
		{{160, 180, 134}, {139, 159, 129}},
		{{168, 188, 32}, {170, 191, 131}},
		{{184, 189, 144}, {130, 135, 164}},
		{{168, 188, 188}, {130, 171, 131}},
		{{160, 190, 180}, {152, 139, 129}},
		{{32, 168, 188}, {130, 171, 191}},
		{{137, 184, 144}, {130, 175, 135}},
	},
}

Kind :: enum {
	Two_Players,
	Recruit,
	Sergeant,
}

Tank :: struct {
	x, y: int,
	dir:  int,
	score: int,
}

Keys :: struct {
	left, fwd, right: bool,
}

Game :: struct {
	kind:    Kind,
	t:       [2]Tank,
	trail:   [ROWS][COLS]u8, // 'B' or 'W' where a tank has been
	num_x, num_y, num_v: int,
	time:    int,
	slot:    int, // whose keys this pass reads (line 640)
	over:    bool,
	last_score: int, // player who scored last, or -1
	rng:     u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rnd :: proc(g: ^Game, n: int) -> int {
	return 1 + min(n - 1, int(next_random(g) * f32(n)))
}

init :: proc(g: ^Game, kind: Kind, seed: u64) {
	g^ = {}
	g.kind = kind
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.t[BLACK] = {x = 2, y = 2, dir = 3}
	g.t[WHITE] = {x = 28, y = 13, dir = 7}
	g.time = TIME
	g.last_score = -1
	place_number(g)
}

is_barrier :: proc(x, y: int) -> bool {
	return (y == 4 && (x == 6 || x == 7)) || (y == 12 && (x == 25 || x == 26))
}

// Whether a tank may stand with its top left at (x, y): inside the walls, off the barriers.
fits :: proc(x, y: int) -> bool {
	if x < 2 || x + 2 > 30 || y < 2 || y + 1 > 14 {return false}
	for yy in y ..= y + 1 {
		for xx in x ..= x + 2 {if is_barrier(xx, yy) {return false}}
	}
	return true
}

covers :: proc(tk: Tank, x, y: int) -> bool {
	return x >= tk.x && x <= tk.x + 2 && y >= tk.y && y <= tk.y + 1
}

// Lines 920 to 940.
place_number :: proc(g: ^Game) {
	g.num_v = rnd(g, 9)
	g.num_x = rnd(g, 29) + 1
	g.num_y = rnd(g, 13) + 1
	if is_barrier(g.num_x, g.num_y) {
		g.num_x = 16
		g.num_y = 8
	}
}

is_computer :: proc(g: ^Game, p: int) -> bool {
	return p == WHITE && g.kind != .Two_Players
}

// One pass of the loop (lines 620 to 780): one player's keys, both tanks redrawn.
tick :: proc(g: ^Game, keys: [2]Keys) {
	if g.over {return}
	p := g.slot
	g.slot = 1 - g.slot
	k := keys[p]
	if is_computer(g, p) {k = computer_keys(g)}
	tk := &g.t[p]
	switch {
	case k.fwd:
		nx, ny := tk.x + DX[tk.dir], tk.y + DY[tk.dir]
		if fits(nx, ny) {
			letter := p == BLACK ? u8('B') : u8('W')
			for yy in tk.y ..= tk.y + 1 {
				for xx in tk.x ..= tk.x + 2 {g.trail[yy][xx] = letter}
			}
			tk.x, tk.y = nx, ny
		}
	case k.left:
		tk.dir = (tk.dir + 7) % 8
	case k.right:
		tk.dir = (tk.dir + 1) % 8
	}
	// line 900: the number is gone if a tank stands on it
	g.last_score = -1
	for q in ([2]int{p, 1 - p}) {
		if covers(g.t[q], g.num_x, g.num_y) {
			g.t[q].score += g.num_v
			g.last_score = q
			place_number(g)
			break
		}
	}
	// line 635: the clock
	g.time -= 1
	if g.time <= 0 {g.over = true}
}

winner :: proc(g: ^Game) -> int {
	if g.t[BLACK].score > g.t[WHITE].score {return BLACK}
	if g.t[WHITE].score > g.t[BLACK].score {return WHITE}
	return -1
}

// ---- the computer (White) ----

// The fewest of White's own moves (turns and drives) from each standing to the number.
@(private)
dist: [8][ROWS][COLS]i16

@(private)
queue: [8 * ROWS * COLS][3]i16

// Breadth-first back from every standing that covers the number.
plan :: proc(g: ^Game) {
	for d in 0 ..< 8 {for y in 0 ..< ROWS {for x in 0 ..< COLS {dist[d][y][x] = -1}}}
	head, tail := 0, 0
	for d in 0 ..< 8 {
		for y in 0 ..< ROWS {
			for x in 0 ..< COLS {
				if !fits(x, y) || !covers(Tank{x = x, y = y}, g.num_x, g.num_y) {continue}
				dist[d][y][x] = 0
				queue[tail] = {i16(d), i16(y), i16(x)}
				tail += 1
			}
		}
	}
	for head < tail {
		d, y, x := int(queue[head][0]), int(queue[head][1]), int(queue[head][2])
		head += 1
		nd := dist[d][y][x] + 1
		// predecessors: turned into d from d-1 or d+1, or drove forward into (x, y)
		for pd in ([2]int{(d + 1) % 8, (d + 7) % 8}) {
			if dist[pd][y][x] == -1 {
				dist[pd][y][x] = nd
				queue[tail] = {i16(pd), i16(y), i16(x)}
				tail += 1
			}
		}
		px, py := x - DX[d], y - DY[d]
		if fits(px, py) && dist[d][py][px] == -1 {
			dist[d][py][px] = nd
			queue[tail] = {i16(d), i16(py), i16(px)}
			tail += 1
		}
	}
}

computer_keys :: proc(g: ^Game) -> Keys {
	if g.kind == .Recruit && next_random(g) < 0.45 {return {}}
	plan(g)
	tk := g.t[WHITE]
	best := Keys{}
	best_d := i16(dist[tk.dir][tk.y][tk.x])
	if best_d <= 0 {return {}}
	nx, ny := tk.x + DX[tk.dir], tk.y + DY[tk.dir]
	if fits(nx, ny) && dist[tk.dir][ny][nx] >= 0 && dist[tk.dir][ny][nx] < best_d {
		return {fwd = true}
	}
	if d := dist[(tk.dir + 7) % 8][tk.y][tk.x]; d >= 0 && d < best_d {best = {left = true}; best_d = d}
	if d := dist[(tk.dir + 1) % 8][tk.y][tk.x]; d >= 0 && d < best_d {best = {right = true}}
	return best
}
