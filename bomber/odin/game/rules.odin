package game

// Bomber, after Chris Freund's listing (SoftSide, January 1980): a plane crosses a canyon full of
// debris, one bomb a run. The bomb falls faster and faster; each block it breaks halves its
// sideways speed and slows its fall, so it bores down until it stops. What is above then drops.
// Three misses, or runs without a bomb, and it is over.
//
// The listing never notices a cleared canyon. Here a clear one leads to the next, with a miss
// given back and a faster plane.

COLS :: 64
ROWS :: 16
TOP :: 4 // the first row of debris
DEPTH :: 10
STACKS :: 19 // debris stands in pairs of characters, a gap between
MISSES :: 3
STEPS_A_SECOND :: 14.0

Event :: enum {
	None,
	Block, // one broken
	Landed, // the bomb has stopped after breaking something
	Miss, // the run is over with nothing hit
}

Game :: struct {
	canyon:  int, // 0 to 3
	cleared: int,
	rock:    [ROWS][COLS]bool,
	debris:  [DEPTH][STACKS + 1]bool, // [row][1 to 19]
	total:   int,
	x, s:    f32, // the plane, in characters
	h:       int, // its row, 1 to 3
	left:    bool,
	bombs:   bool, // one has been dropped this run
	falling: bool,
	bx, by:  f32, // the bomb, in graphics pixels
	bs, g:   f32,
	run:     int, // blocks broken this run
	hits:    int,
	misses:  int,
	best_run: int,
	over:    bool,
	ended:   bool, // this run is finished with
	rng:     u64,
}

next :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return f32(g.rng >> 40) / f32(1 << 24)
}

@(private)
fill :: proc(g: ^Game, pos, n: int) {
	for i in 0 ..< n {
		p := pos + i
		if p / COLS < ROWS {g.rock[p / COLS][p % COLS] = true}
	}
}

// Lines 110 to 140 and 500 to 620.
load :: proc(g: ^Game, canyon: int) {
	g.canyon = canyon % 4
	g.rock = {}
	g.debris = {}
	fill(g, 896, 63)
	fill(g, 960, 63)
	switch g.canyon {
	case 0:
		for i in 0 ..< 9 {fill(g, i * 64 + 384, 6 + i * 3)}
		for i in 0 ..< 2 {fill(g, 817 + i * 64 + (2 - i) * 3, 9 + i * 3)}
		for p := 442; p <= 762; p += 64 {fill(g, p, 5)}
	case 1:
		for n, i in ([10]int{21, 18, 15, 12, 9, 9, 9, 15, 15, 15}) {fill(g, 256 + i * 64, n)}
		fill(g, 738, 2)
		fill(g, 802, 8)
		fill(g, 866, 8)
		for n, i in ([5]int{20, 17, 14, 11, 8}) {fill(g, 299 + i * 67, n)}
		for p := 631; p <= 887; p += 64 {fill(g, p, 8)}
	case 2:
		for n, i in ([8]int{9, 9, 12, 12, 15, 15, 15, 15}) {fill(g, 384 + i * 64, n)}
		for p := 567; p <= 887; p += 64 {fill(g, p, 8)}
		fill(g, 506, 5)
		for n, i in ([5]int{20, 17, 11, 5, 2}) {fill(g, 278 + i * 67, n)}
		for p := 610; p <= 866; p += 64 {fill(g, p, 2)}
	case 3:
		for n, i in ([10]int{9, 9, 9, 9, 9, 9, 6, 6, 3, 3}) {fill(g, 256 + i * 64, n)}
		for v in ([7][2]int{{5, 781}, {11, 842}, {8, 735}, {14, 796}, {38, 857}, {14, 753}, {17, 814}}) {fill(g, v[1], v[0])}
		for p := 506; p <= 698; p += 64 {fill(g, p, 5)}
		for i in 1 ..= 3 {fill(g, i * 67 + 238, (4 - i) * 3 + 5)}
	}
	g.total = 0
	for r in 0 ..< DEPTH {
		for k in 1 ..= STACKS {
			if g.rock[TOP + r][1 + 3 * k] {continue}
			g.debris[r][k] = true
			g.total += 1
		}
	}
	for settle(g) {}
}

start :: proc(g: ^Game, canyon: int, seed: u64) {
	g^ = {rng = seed | 1}
	for _ in 0 ..< 8 {next(g)}
	load(g, canyon)
	g.h = 1
	g.left = true // the first run is turned round to go right
	new_run(g)
}

new_run :: proc(g: ^Game) {
	g.left = !g.left
	g.h = int(next(g) * 3) + 1
	g.s = (next(g) + 0.5) * (1 + 0.15 * f32(min(g.cleared, 8)))
	g.x = g.left ? 60 : 0
	g.bombs = false
	g.falling = false
	g.ended = false
	g.run = 0
}

left_over :: proc(g: ^Game) -> int {
	n := 0
	for r in 0 ..< DEPTH {for k in 1 ..= STACKS {if g.debris[r][k] {n += 1}}}
	return n
}

// Debris with nothing under it drops a row. True while anything moved.
settle :: proc(g: ^Game) -> bool {
	moved := false
	for r := DEPTH - 2; r >= 0; r -= 1 {
		for k in 1 ..= STACKS {
			if g.debris[r][k] && !g.debris[r + 1][k] && !g.rock[TOP + r + 1][1 + 3 * k] {
				g.debris[r][k] = false
				g.debris[r + 1][k] = true
				moved = true
			}
		}
	}
	return moved
}

drop :: proc(g: ^Game) -> bool {
	if g.bombs || g.ended || g.over {return false}
	g.bombs = true
	g.falling = true
	g.bx = g.x * 2 + 4
	g.by = f32(g.h * 3 + 2)
	g.bs = 2 * (g.left ? -g.s : g.s)
	g.g = 0
	return true
}

@(private)
miss :: proc(g: ^Game) -> Event {
	g.misses += 1
	g.ended = true
	g.over = g.misses >= MISSES
	return .Miss
}

@(private)
land :: proc(g: ^Game) -> Event {
	g.falling = false
	if g.run == 0 {return miss(g)}
	g.best_run = max(g.best_run, g.run)
	g.ended = true
	return .Landed
}

// One turn of the listing's loop. Once `ended`, let the debris settle, then call `after`.
advance :: proc(g: ^Game) -> Event {
	if g.ended || g.over {return .None}
	g.x += g.left ? -g.s : g.s
	if !g.falling {
		if !g.bombs && (g.x > 60 || g.x < 0) {return miss(g)}
		return .None
	}
	// lines 280 to 380
	g.bx += g.bs
	g.g += 0.2
	if g.g <= 0 {return land(g)}
	g.by += g.g
	if g.bx < 0 || g.bx > 127 || g.by >= ROWS * 3 {
		if g.run == 0 {
			g.falling = false
			return miss(g)
		}
		return land(g)
	}
	r, c := int(g.by / 3), int(g.bx / 2)
	if g.rock[r][c] {return land(g)}
	k := (c - 1) / 3
	if r >= TOP && r < TOP + DEPTH && k >= 1 && k <= STACKS && (c - 1) % 3 < 2 && g.debris[r - TOP][k] {
		g.debris[r - TOP][k] = false
		g.run += 1
		g.hits += 1
		g.bs /= 2
		g.g -= 1
		return .Block
	}
	return .None
}

// The next run; true if the canyon was clear and it is over the next one.
after :: proc(g: ^Game) -> (cleared: bool) {
	if g.over {return false}
	if left_over(g) == 0 {
		cleared = true
		g.cleared += 1
		g.misses = max(0, g.misses - 1)
		load(g, g.canyon + 1)
	}
	new_run(g)
	return
}
