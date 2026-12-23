package solitaire

// Solitaire. After "Solitaire" by James Garon (SoftSide, April 1980): thirty-three holes in a cross, a peg
// in every one but the middle. Jump a peg over its neighbour, up, down or across, into an empty hole, and
// the one jumped over is taken out. Thirty-one jumps leave one peg, which is perfect; better is to leave it
// in the middle; best is to mark a peg at the start and finish with that one, alone, in the middle.
// New here: five smaller boards that can all be finished in the middle, undo, hints, and word that no jump
// is left (the listing never said).
// Pure rules: no platform imports.

N :: 33
MIDDLE :: 16

Board :: u64

Pos :: [2]int // row, column on the 7 by 7 grid the cross is cut from

on_board :: proc(p: Pos) -> bool {
	r, c := p[0], p[1]
	return r >= 0 && r < 7 && c >= 0 && c < 7 && (r >= 2 && r <= 4 || c >= 2 && c <= 4)
}

// Holes are numbered along the rows from the top.
index :: proc(p: Pos) -> int {
	if !on_board(p) {return -1}
	r, c := p[0], p[1]
	switch {
	case r < 2:
		return r * 3 + c - 2
	case r < 5:
		return 6 + (r - 2) * 7 + c
	}
	return 27 + (r - 5) * 3 + c - 2
}

pos :: proc(i: int) -> Pos {
	switch {
	case i < 6:
		return {i / 3, i % 3 + 2}
	case i < 27:
		return {(i - 6) / 7 + 2, (i - 6) % 7}
	}
	return {(i - 27) / 3 + 5, (i - 27) % 3 + 2}
}

bit :: proc(i: int) -> Board {return 1 << u64(i)}

count :: proc(b: Board) -> int {
	n, x := 0, b
	for x != 0 {x &= x - 1; n += 1}
	return n
}

Jump :: struct {
	from, over, to: int,
}

DIRS := [4]Pos{{-1, 0}, {1, 0}, {0, -1}, {0, 1}} // up, down, left, right

jump_from :: proc(from, dir: int) -> (j: Jump, ok: bool) {
	p := pos(from)
	d := DIRS[dir]
	j = {from, index(p + d), index(p + d * 2)}
	return j, j.over >= 0 && j.to >= 0
}

legal :: proc(b: Board, j: Jump) -> bool {
	return j.over >= 0 && j.to >= 0 && b & bit(j.from) != 0 && b & bit(j.over) != 0 && b & bit(j.to) == 0
}

apply :: proc(b: Board, j: Jump) -> Board {return b ~ (bit(j.from) | bit(j.over) | bit(j.to))}

any_jump :: proc(b: Board) -> bool {
	for i in 0 ..< N {
		for d in 0 ..< 4 {
			if j, ok := jump_from(i, d); ok && legal(b, j) {return true}
		}
	}
	return false
}

Start :: struct {
	name: string,
	rows: [7]string,
}

STARTS := [6]Start {
	{"PLUS", {"  ...  ", "  .o.  ", "...o...", ".ooooo.", "...o...", "  .o.  ", "  ...  "}},
	{"CROSS", {"  ...  ", "  .o.  ", "..ooo..", "...o...", "...o...", "  ...  ", "  ...  "}},
	{"FIREPLACE", {"  ooo  ", "  ooo  ", "..ooo..", "..o.o..", ".......", "  ...  ", "  ...  "}},
	{"PYRAMID", {"  ...  ", "  .o.  ", "..ooo..", ".ooooo.", "ooooooo", "  ...  ", "  ...  "}},
	{"DIAMOND", {"  .o.  ", "  ooo  ", ".ooooo.", "ooo.ooo", ".ooooo.", "  ooo  ", "  .o.  "}},
	{"FULL BOARD", {"  ooo  ", "  ooo  ", "ooooooo", "ooo.ooo", "ooooooo", "  ooo  ", "  ooo  "}}, // the listing's
}

board_of :: proc(s: int) -> (b: Board) {
	for row, r in STARTS[s].rows {
		for i in 0 ..< len(row) {
			if row[i] == 'o' {b |= bit(index({r, i}))}
		}
	}
	return
}

// Can this peg ever stand in the middle? A peg moves two holes at a time.
can_reach_middle :: proc(i: int) -> bool {
	p := pos(i)
	return p[0] % 2 == 1 && p[1] % 2 == 1
}

Game :: struct {
	start: int,
	board: Board,
	mark:  int, // where the marked peg is; -1 none, -2 it has been taken
	past:  [N]Board,
	marks: [N]int,
	jumps: int,
	over:  bool,
}

begin :: proc(g: ^Game, start: int) {
	g^ = {start = start, board = board_of(start), mark = -1}
}

set_mark :: proc(g: ^Game, i: int) -> bool {
	if g.jumps > 0 || g.board & bit(i) == 0 {return false}
	g.mark = g.mark == i ? -1 : i
	return true
}

play :: proc(g: ^Game, j: Jump) -> bool {
	if g.over || !legal(g.board, j) {return false}
	g.past[g.jumps], g.marks[g.jumps] = g.board, g.mark
	g.jumps += 1
	g.board = apply(g.board, j)
	if g.mark == j.from {g.mark = j.to} else if g.mark == j.over {g.mark = -2}
	g.over = !any_jump(g.board)
	return true
}

undo :: proc(g: ^Game) -> bool {
	if g.jumps == 0 {return false}
	g.jumps -= 1
	g.board, g.mark = g.past[g.jumps], g.marks[g.jumps]
	g.over = false
	return true
}

left :: proc(g: ^Game) -> int {return count(g.board)}

// 0 still going or more than one left; 1 one left; 2 in the middle; 3 the marked one in the middle.
grade :: proc(g: ^Game) -> int {
	if left(g) != 1 {return 0}
	if g.board != bit(MIDDLE) {return 1}
	return g.mark == MIDDLE ? 3 : 2
}

// ---- hints ----

// Looks for a way to finish in the middle, a slice at a time, remembering boards that cannot.
DEAD :: 1 << 20

Solver :: struct {
	dead:  [DEAD]u64, // the board and the mark that failed, 0 none
	stack: [N]Level,
	depth: int,
	busy:  bool,
	found: bool,
	nodes: int,
	first: Jump,
}

Level :: struct {
	board: Board,
	mark:  int,
	at:    int, // the next jump to try, 0 to 131
}

look :: proc(s: ^Solver, b: Board, mark: int) {
	s.depth = 0
	s.stack[0] = {b, mark, 0}
	s.busy, s.found, s.nodes = true, false, 0
}

@(private)
key_of :: proc(b: Board, mark: int) -> u64 {return b | u64(mark + 3) << 40}

@(private)
slot :: proc(k: u64) -> int {return int((k * 0x9E3779B97F4A7C15) >> 44)}

// Works through up to `budget` boards. False when it has finished, with s.found and s.first set.
search :: proc(s: ^Solver, budget: int) -> bool {
	if !s.busy {return false}
	for _ in 0 ..< budget {
		l := &s.stack[s.depth]
		if l.board == bit(MIDDLE) && (l.mark == -1 || l.mark == MIDDLE) {
			s.busy, s.found = false, true
			f := s.stack[0]
			s.first, _ = jump_from(((f.at - 1) * 25 % 132) / 4, ((f.at - 1) * 25 % 132) % 4)
			return false
		}
		moved := false
		for l.at < 132 {
			k := l.at * 25 % 132 // a scattered order gets there far sooner than row by row
			l.at += 1
			j, ok := jump_from(k / 4, k % 4)
			if !ok || !legal(l.board, j) || l.mark >= 0 && j.over == l.mark {continue}
			b, m := apply(l.board, j), l.mark == j.from ? j.to : l.mark
			kk := key_of(b, m)
			if s.dead[slot(kk)] == kk {continue}
			s.depth += 1
			s.stack[s.depth] = {b, m, 0}
			moved = true
			break
		}
		if moved {
			s.nodes += 1
			continue
		}
		kk := key_of(l.board, l.mark)
		s.dead[slot(kk)] = kk
		if s.depth == 0 {
			s.busy = false
			return false
		}
		s.depth -= 1
	}
	return true
}
