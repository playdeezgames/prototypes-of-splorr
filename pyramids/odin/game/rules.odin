package pyramids

// Pyramids. After Lewis E. Garrison's listing (SoftSide, September 1979, dated February 1979):
// the fifteen-peg triangle from gift shops and restaurants, the pegs drawn as pyramids. All
// fifteen stand at the start; you remove any one, then jump one pyramid over a neighbour into an
// empty space in a straight line, and the jumped one is removed. Carry on until no jumps are left;
// the object is to leave only one. Positions are numbered 1 to 15, top to bottom, left to right,
// as the listing labels them.
// Readings: the listing checked only that the space jumped into was empty and the one jumped
// over was there (lines 220 to 360); here the one jumping must be there too. The listing never
// said when the game was over; here it ends when no jump is left.
// New here: undo, a hint (a jump that can still lead to one left, when there is one), and the best
// result from each starting hole.
// Pure rules: no platform imports.

N :: 15
ROWS :: 5

Board :: bit_set[0 ..< N]

// The row and column of position p (0-based).
row_col :: proc(p: int) -> (r, c: int) {
	for r = 0; r < ROWS; r += 1 {
		if p < (r + 1) * (r + 2) / 2 {
			c = p - r * (r + 1) / 2
			return
		}
	}
	return ROWS - 1, 0
}

index :: proc(r, c: int) -> (int, bool) {
	if r < 0 || r >= ROWS || c < 0 || c > r {return 0, false}
	return r * (r + 1) / 2 + c, true
}

Jump :: struct {
	from, over, to: int,
}

DIRS := [6][2]int{{0, 1}, {0, -1}, {1, 0}, {-1, 0}, {1, 1}, {-1, -1}}

// Every jump on the triangle, 36 of them (18 lines, both ways).
all_jumps :: proc() -> (js: [36]Jump, n: int) {
	for p in 0 ..< N {
		r, c := row_col(p)
		for d in DIRS {
			o, ok1 := index(r + d[0], c + d[1])
			t, ok2 := index(r + 2 * d[0], c + 2 * d[1])
			if ok1 && ok2 {
				js[n] = {p, o, t}
				n += 1
			}
		}
	}
	return
}

legal :: proc(b: Board, j: Jump) -> bool {
	return j.from in b && j.over in b && j.to not_in b
}

find_jump :: proc(from, to: int) -> (Jump, bool) {
	js, n := all_jumps()
	for j in js[:n] {
		if j.from == from && j.to == to {return j, true}
	}
	return {}, false
}

any_jump :: proc(b: Board) -> bool {
	js, n := all_jumps()
	for j in js[:n] {
		if legal(b, j) {return true}
	}
	return false
}

apply :: proc(b: Board, j: Jump) -> Board {
	return (b - {j.from, j.over}) + {j.to}
}

full :: proc() -> Board {
	b: Board
	for p in 0 ..< N {b += {p}}
	return b
}

// The fewest pyramids that can be left from b (memoised over all 2^15 boards).
Solver :: struct {
	best: [1 << N]i8, // 0 = not worked out yet, else fewest + 1
}

fewest :: proc(s: ^Solver, b: Board) -> int {
	k := transmute(u16)b
	if s.best[k] != 0 {return int(s.best[k]) - 1}
	js, n := all_jumps()
	f := card(b)
	for j in js[:n] {
		if legal(b, j) {f = min(f, fewest(s, apply(b, j)))}
	}
	s.best[k] = i8(f + 1)
	return f
}

// A jump that keeps the best result still reachable.
hint :: proc(s: ^Solver, b: Board) -> (Jump, bool) {
	js, n := all_jumps()
	goal := fewest(s, b)
	for j in js[:n] {
		if legal(b, j) && fewest(s, apply(b, j)) == goal {return j, true}
	}
	return {}, false
}

RATINGS := [4]string{"ONE LEFT: A MASTER BUILDER!", "TWO LEFT: VERY CLOSE.", "THREE LEFT: NOT BAD AT ALL.", "KEEP AT IT: IT CAN BE DONE."}

rating :: proc(left: int) -> string {
	return RATINGS[clamp(left - 1, 0, 3)]
}

Game :: struct {
	board:   Board,
	start:   int, // the hole removed first, -1 before
	history: [N]Board,
	moves:   int,
	over:    bool,
}

init :: proc(g: ^Game) {
	g^ = {}
	g.board = full()
	g.start = -1
}

remove_first :: proc(g: ^Game, p: int) -> bool {
	if g.start >= 0 || p < 0 || p >= N {return false}
	g.start = p
	g.history[0] = g.board
	g.board -= {p}
	return true
}

Verdict :: enum {
	Done,
	Not_There, // nothing to jump with
	Bad_Jump, // not a jump, or the space or the one jumped over is wrong
}

move :: proc(g: ^Game, from, to: int) -> Verdict {
	if from < 0 || from >= N || from not_in g.board {return .Not_There}
	j, ok := find_jump(from, to)
	if !ok || !legal(g.board, j) {return .Bad_Jump}
	g.moves += 1
	g.history[g.moves] = g.board
	g.board = apply(g.board, j)
	g.over = !any_jump(g.board)
	return .Done
}

undo :: proc(g: ^Game) -> bool {
	if g.start < 0 {return false}
	if g.moves == 0 {
		g.board = full()
		g.start = -1
		g.over = false
		return true
	}
	g.board = g.history[g.moves]
	g.moves -= 1
	g.over = false
	return true
}

left :: proc(g: ^Game) -> int {
	return card(g.board)
}
