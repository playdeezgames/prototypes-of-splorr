package hearts

// Changing Hearts, after Stan Ockers (SoftSide, February 1981). Nine hearts; picking a light one turns it and its
// group over: a corner turns four, an edge three, the center a cross. From dark around light to light around dark.

Board :: distinct u16 // a bit is a dark heart; 0 to 8, row by row

ALL :: Board(511)
START :: ALL ~ (1 << 4)
GOAL :: Board(1 << 4)
NEVER :: 99

GROUP := [9]Board{
	1 << 0 | 1 << 1 | 1 << 3 | 1 << 4,
	1 << 0 | 1 << 1 | 1 << 2,
	1 << 1 | 1 << 2 | 1 << 4 | 1 << 5,
	1 << 0 | 1 << 3 | 1 << 6,
	1 << 1 | 1 << 3 | 1 << 4 | 1 << 5 | 1 << 7,
	1 << 2 | 1 << 5 | 1 << 8,
	1 << 3 | 1 << 4 | 1 << 6 | 1 << 7,
	1 << 6 | 1 << 7 | 1 << 8,
	1 << 4 | 1 << 5 | 1 << 7 | 1 << 8,
}

Level :: enum u8 {Easy, Middle, Listing}
RANGE := [Level][2]int{.Easy = {3, 5}, .Middle = {6, 8}, .Listing = {11, 11}}

Game :: struct {
	level:  Level,
	board:  Board,
	begun:  Board,
	turns:  int,
	helped: bool,
	past:   [dynamic; 256]Board,
	rng:    u64,
}

far: [512]int // the fewest picks to the goal

measure :: proc() {
	for &f in far {f = NEVER}
	far[GOAL] = 0
	for changed := true; changed; {
		changed = false
		for s in 0 ..< 512 {
			for i in 0 ..< 9 {
				if !light(Board(s), i) {continue}
				if n := far[Board(s) ~ GROUP[i]] + 1; n < far[s] {far[s], changed = n, true}
			}
		}
	}
}

light :: proc(b: Board, i: int) -> bool {return b & (1 << uint(i)) == 0}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, level: Level, seed: u64) {
	if far[0] == 0 {measure()}
	g^ = {level = level, rng = seed | 1}
	g.board = START
	for level != .Listing {
		g.board = Board(rnd(g, 512))
		if f := far[g.board]; f >= RANGE[level][0] && f <= RANGE[level][1] {break}
	}
	g.begun = g.board
}

won :: proc(g: ^Game) -> bool {return g.board == GOAL}
lost :: proc(g: ^Game) -> bool {return g.board == ALL}

pick :: proc(g: ^Game, i: int) -> bool {
	if won(g) || lost(g) || i < 0 || i > 8 || !light(g.board, i) {return false}
	if len(g.past) < cap(g.past) {append(&g.past, g.board)}
	g.board ~= GROUP[i]
	g.turns += 1
	return true
}

// Back to the pattern begun with. As in the listing it costs a turn; taking one pick back does too.
again :: proc(g: ^Game) {
	if g.board == g.begun {return}
	clear(&g.past)
	g.board = g.begun
	g.turns += 1
}

undo :: proc(g: ^Game) -> bool {
	if len(g.past) == 0 || won(g) {return false}
	g.board = pop(&g.past)
	g.turns += 1
	return true
}

hint :: proc(g: ^Game) -> int {
	g.helped = true
	for i in 0 ..< 9 {if light(g.board, i) && far[g.board ~ GROUP[i]] == far[g.board] - 1 {return i}}
	return -1
}
