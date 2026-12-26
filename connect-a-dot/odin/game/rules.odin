package connect_a_dot

// Connect-a-Dot, after the program by Duane Barts (SoftSide, December 1980): dots and boxes, where the boxes are worth
// more and more toward the bottom right. Pure rules. The computer player is ours; the listing is for two people.

MAX :: 9 // boxes a side on the listing's board of ten by ten dots
SIZES := [3]int{4, 6, 9}
Level :: enum u8 {Easy, Middling, Hard}

// Lines sit on a grid of 2n+1 by 2n+1 where dots have both numbers even, and boxes both odd.
Line :: struct {
	x, y: int,
}
NONE :: Line{-1, -1}

Game :: struct {
	n:     int, // boxes a side
	drawn: [2 * MAX + 1][2 * MAX + 1]bool, // [y][x]
	owner: [MAX][MAX]int, // 0 nobody, 1, 2
	score: [2]int,
	turn:  int,
	left:  int, // boxes
	rng:   u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

start :: proc(g: ^Game, n: int, seed: u64, first: int) {
	g^ = {n = n, turn = first, left = n * n, rng = seed * 0x9E3779B97F4A7C15 | 1}
	for _ in 0 ..< 4 {rnd(g, 2)}
}

// Its column times its row, counted from 0, but never less than 1.
worth :: proc(x, y: int) -> int {return max(x * y, 1)}

total :: proc(n: int) -> int {
	s := 0
	for y in 0 ..< n {for x in 0 ..< n {s += worth(x, y)}}
	return s
}

is_line :: proc(g: ^Game, l: Line) -> bool {
	m := 2 * g.n
	return l.x >= 0 && l.y >= 0 && l.x <= m && l.y <= m && (l.x + l.y) % 2 == 1
}

can_draw :: proc(g: ^Game, l: Line) -> bool {return is_line(g, l) && !g.drawn[l.y][l.x]}

sides :: proc(g: ^Game, x, y: int) -> int {
	n := 0
	for l in around(x, y) {n += g.drawn[l.y][l.x] ? 1 : 0}
	return n
}

around :: proc(x, y: int) -> [4]Line {return {{2 * x + 1, 2 * y}, {2 * x + 2, 2 * y + 1}, {2 * x + 1, 2 * y + 2}, {2 * x, 2 * y + 1}}}

// The boxes on both sides of a line; ok is false for one off the board.
beside :: proc(g: ^Game, l: Line) -> (b: [2][2]int, ok: [2]bool) {
	if l.y % 2 == 0 {
		b = {{l.x / 2, l.y / 2 - 1}, {l.x / 2, l.y / 2}}
	} else {
		b = {{l.x / 2 - 1, l.y / 2}, {l.x / 2, l.y / 2}}
	}
	for c, i in b {ok[i] = c[0] >= 0 && c[1] >= 0 && c[0] < g.n && c[1] < g.n}
	return
}

// How many boxes it closed; the turn passes only if none.
draw :: proc(g: ^Game, l: Line) -> (closed: int, ok: bool) {
	if !can_draw(g, l) {return 0, false}
	g.drawn[l.y][l.x] = true
	bs, on := beside(g, l)
	for b, i in bs {
		if on[i] && sides(g, b[0], b[1]) == 4 {
			g.owner[b[1]][b[0]] = g.turn + 1
			g.score[g.turn] += worth(b[0], b[1])
			g.left -= 1
			closed += 1
		}
	}
	if closed == 0 {g.turn = 1 - g.turn}
	return closed, true
}
