package lettercrunch

// Letter Crunch. After "Letter Crunch" by David Bohlke (SoftSide, May 1979), the game the bugs in
// your TRS-80 play with its memory. From the listing: a grid of nine rows and ten columns holds 80
// characters at random places (the other ten are spaces): the letters A to F, plusses (never in
// the first two columns) and at most five asterisks. Two players take ten turns each, the first
// chosen at random. A turn names a row; the first character in it (spaces skipped) is crunched,
// and a letter crunches neighbours too: A only itself, B the one below, C the one above, D the one
// to its right, below and below-right, E the one to its right, above and above-right, F the one
// above and the one below. A letter is a point and so is every character crunched with it; a plus
// is five more and an asterisk five less; a space is nothing. A plus or asterisk named directly is
// worth five or minus five alone. An empty row costs nothing and the player picks again. Most
// points after twenty turns wins.
// The computer (TRS-80's brain) is the listing's: it values every row's crunch the same way and
// takes the best, breaking ties toward the first or the last row at random.
// New here: a second computer, the Bug, which also counts the best crunch it would leave you.
// Pure rules: no platform imports.

ROWS :: 9
COLS :: 10
FILLED :: 80
MAX_STARS :: 5
TURNS :: 20

SPACE :: ' '
PLUS :: '+'
STAR :: '*'

// The grid has a blank border (rows 0 and 10, column 11) as the listing's DIM A(10,11) does.
Grid :: [ROWS + 2][COLS + 2]u8

Kind :: enum {
	Two_Players,
	Brain, // the listing's computer
	Bug, // looks one turn ahead
}

Point :: struct {
	r, c: int,
}

Game :: struct {
	kind:    Kind,
	grid:    Grid,
	names:   [2]string,
	score:   [2]int,
	turn:    int, // 0 ..< TURNS
	player:  int, // 0 or 1 to move
	over:    bool,
	// the last crunch, for the page
	last:    [4]Point,
	last_n:  int,
	last_s:  int,
	last_row: int,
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

rand_int :: proc(g: ^Game, n: int) -> int {
	return min(n - 1, int(next_random(g) * f32(n)))
}

new_game :: proc(g: ^Game, seed: u64, kind: Kind) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.kind = kind
	fill(g)
	g.player = rand_int(g, 2)
	g.last_row = -1
}

// Lines 905-940.
fill :: proc(g: ^Game) {
	for r in 0 ..< ROWS + 2 {
		for c in 0 ..< COLS + 2 {g.grid[r][c] = SPACE}
	}
	stars := 0
	placed := 0
	for placed < FILLED {
		r := rand_int(g, ROWS) + 1
		c := rand_int(g, COLS) + 1
		if g.grid[r][c] != SPACE {continue}
		x := u8(rand_int(g, 8)) + 'A' // A to H: G is a plus, H an asterisk
		if x == 'G' {
			if c < 3 {continue}
			x = PLUS
		} else if x == 'H' {
			if stars >= MAX_STARS {continue}
			stars += 1
			x = STAR
		}
		g.grid[r][c] = x
		placed += 1
	}
}

// The first character in row r, or column 0 if the row is empty.
first_in_row :: proc(grid: ^Grid, r: int) -> int {
	for c in 1 ..= COLS {
		if grid[r][c] != SPACE {return c}
	}
	return 0
}

row_empty :: proc(grid: ^Grid, r: int) -> bool {return first_in_row(grid, r) == 0}

// The cells a letter crunches with it (lines 810-866), from its own place.
NEIGHBOURS := [6][]Point {
	{}, // A
	{{1, 0}}, // B: below
	{{-1, 0}}, // C: above
	{{0, 1}, {1, 0}, {1, 1}}, // D: right, below, below-right
	{{0, 1}, {-1, 1}, {-1, 0}}, // E: right, above-right, above
	{{1, 0}, {-1, 0}}, // F: below, above
}

cell_value :: proc(ch: u8) -> int {
	switch ch {
	case PLUS:
		return 5
	case STAR:
		return -5
	case SPACE:
		return 0
	}
	return 1
}

Crunch :: struct {
	cells: [4]Point,
	n:     int,
	score: int,
}

// What crunching row r would take and score, without changing anything.
plan :: proc(grid: ^Grid, r: int) -> (cr: Crunch, ok: bool) {
	c := first_in_row(grid, r)
	if c == 0 {return {}, false}
	ch := grid[r][c]
	cr.cells[0] = {r, c}
	cr.n = 1
	if ch == PLUS || ch == STAR {
		cr.score = cell_value(ch)
		return cr, true
	}
	cr.score = 1
	for d in NEIGHBOURS[ch - 'A'] {
		p := Point{r + d.r, c + d.c}
		cr.cells[cr.n] = p
		cr.n += 1
		cr.score += cell_value(grid[p.r][p.c])
	}
	return cr, true
}

apply :: proc(grid: ^Grid, cr: Crunch) {
	for i in 0 ..< cr.n {
		p := cr.cells[i]
		grid[p.r][p.c] = SPACE
	}
}

// Crunches row r (1-9) for the player to move. False for an empty row (pick again).
crunch :: proc(g: ^Game, r: int) -> bool {
	if g.over || r < 1 || r > ROWS {return false}
	cr, ok := plan(&g.grid, r)
	if !ok {return false}
	apply(&g.grid, cr)
	g.score[g.player] += cr.score
	g.last = cr.cells
	g.last_n = cr.n
	g.last_s = cr.score
	g.last_row = r
	g.turn += 1
	if g.turn >= TURNS {
		g.over = true
	} else {
		g.player = 1 - g.player
	}
	return true
}

// The listing's TRS-80's brain (lines 500-630): the best row by its value, ties to the first row
// or the last at random.
brain_move :: proc(g: ^Game) -> int {
	late := rand_int(g, 2) == 1
	best := -1
	bv := -1000
	for r in 1 ..= ROWS {
		cr, ok := plan(&g.grid, r)
		if !ok {continue}
		if cr.score > bv || (late && cr.score == bv) {
			best = r
			bv = cr.score
		}
	}
	return best
}

// The Bug: its crunch less the best one it leaves for the other player (on the last turn, just
// the crunch).
bug_move :: proc(g: ^Game) -> int {
	best := -1
	bv := -1000
	last_turn := g.turn == TURNS - 1
	for r in 1 ..= ROWS {
		cr, ok := plan(&g.grid, r)
		if !ok {continue}
		v := cr.score * 10
		if !last_turn {
			t := g.grid
			apply(&t, cr)
			reply := -1000
			for r2 in 1 ..= ROWS {
				if c2, ok2 := plan(&t, r2); ok2 && c2.score > reply {reply = c2.score}
			}
			if reply > -1000 {v -= reply * 10}
		}
		v += rand_int(g, 3) // a little variety between equal rows
		if v > bv {
			best = r
			bv = v
		}
	}
	return best
}

is_computer_turn :: proc(g: ^Game) -> bool {
	return !g.over && g.kind != .Two_Players && g.player == 1
}

computer_move :: proc(g: ^Game) -> int {
	if g.kind == .Bug {return bug_move(g)}
	return brain_move(g)
}

any_moves :: proc(g: ^Game) -> bool {
	for r in 1 ..= ROWS {if !row_empty(&g.grid, r) {return true}}
	return false
}
