package picture_puzzles

// Picture Puzzles. After "Picture Puzzles" by Arnold Gross (SoftSide, November 1979). From the
// listing: a picture 24 characters wide and 8 tall is cut into 16 strips of 12, lettered A to H
// down the left and I to P down the right (lines 100, 690 and 700); they are scrambled (lines 490
// to 520), and each move switches the pieces at two letters (lines 300 to 440). Done when every
// piece is home (line 710).
// Reading: pieces that look the same count as the same piece.
// New here: two more pictures and Tangle, a random one drawn afresh every time.
// Pure rules: no platform imports.

PIECES :: 16
WIDTH :: 12

Puzzle :: enum {
	Letter,
	Diamond,
	Jigsaw_Man,
	Milk_Truck,
	Abstract,
	Sailboat,
	Castle,
	Tangle,
}

Game :: struct {
	puzzle: Puzzle,
	art:    [PIECES][WIDTH]u8, // the characters of each piece
	at:     [PIECES]int, // the piece shown at each place
	moves:  int,
	par:    int, // moves that would have done it
	rng:    u64,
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

seed :: proc(g: ^Game, s: u64) {
	g.rng = s | 1
	for _ in 0 ..< 4 {next_random(g)}
}

start :: proc(g: ^Game, p: Puzzle) {
	g.puzzle = p
	g.moves = 0
	switch p {
	case .Letter:
		for s, i in LETTER {
			for k in 0 ..< WIDTH {g.art[i][k] = s[k]}
		}
	case .Diamond:
		load(g, DIAMOND)
	case .Jigsaw_Man:
		load(g, JIGSAW_MAN)
	case .Milk_Truck:
		load(g, MILK_TRUCK)
	case .Abstract:
		load(g, ABSTRACT)
	case .Sailboat:
		load(g, SAILBOAT)
	case .Castle:
		load(g, CASTLE)
	case .Tangle:
		tangle(g)
	}
	scramble(g)
}

@(private)
load :: proc(g: ^Game, data: [PIECES][WIDTH]u8) {
	for row, i in data {
		for v, k in row {g.art[i][k] = v + 100}
	}
}

// Lines one pixel wide between points two apart, a little under half of them drawn.
@(private)
tangle :: proc(g: ^Game) {
	for i in 0 ..< PIECES {
		for k in 0 ..< WIDTH {g.art[i][k] = 128}
	}
	set :: proc(g: ^Game, x, y: int) {
		piece := y / 3 + (x >= 24 ? 8 : 0)
		g.art[piece][(x % 24) / 2] |= u8(1) << uint((y % 3) * 2 + x % 2)
	}
	for y := 0; y < 24; y += 2 {
		for x := 0; x < 48; x += 2 {
			if x + 2 < 48 && rand_int(g, 100) < 45 {
				for d in 0 ..= 2 {set(g, x + d, y)}
			}
			if y + 2 < 24 && rand_int(g, 100) < 45 {
				for d in 0 ..= 2 {set(g, x, y + d)}
			}
		}
	}
}

scramble :: proc(g: ^Game) {
	for {
		for i in 0 ..< PIECES {g.at[i] = i}
		for i := PIECES - 1; i > 0; i -= 1 {
			j := rand_int(g, i + 1)
			g.at[i], g.at[j] = g.at[j], g.at[i]
		}
		if !solved(g) {break}
	}
	// a cycle of n pieces takes n - 1 switches
	g.par = PIECES
	seen: [PIECES]bool
	for i in 0 ..< PIECES {
		if seen[i] {continue}
		g.par -= 1
		for k := i; !seen[k]; k = g.at[k] {seen[k] = true}
	}
}

home :: proc(g: ^Game, place: int) -> bool {
	return g.art[g.at[place]] == g.art[place]
}

solved :: proc(g: ^Game) -> bool {
	for i in 0 ..< PIECES {
		if !home(g, i) {return false}
	}
	return true
}

// Switches the pieces at two places; the listing counts it even for one place twice.
switch_pieces :: proc(g: ^Game, a, b: int) {
	g.at[a], g.at[b] = g.at[b], g.at[a]
	g.moves += 1
}
