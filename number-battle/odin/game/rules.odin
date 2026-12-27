package numbers

// Number Battle, after David Bohlke's program for the Atari (SoftSide, March 1981).
// Nine by nine squares of numbers. Each side steps up, down, left or right and takes the number it lands on;
// taken squares are worth nothing but may be crossed. First past the target wins.

N :: 9
HOME := [2]int{5 * N + 5, 3 * N + 3} // the player, the computer: lines 100-132
STEP := [4]int{-N, 1, N, -1} // the listing's order: up, right, down, left

Game :: struct {
	digit:  [N * N]int,
	times:  [N * N]int, // the color: once, twice or three times
	taken:  [N * N]bool,
	at:     [2]int,
	score:  [2]int,
	turn:   int,
	moves:  int,
	goal:   int,
	over:   bool,
	winner: int, // -1 a tie
	rng:    u64,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, colors: int, even: bool, seed: u64) {
	g^ = {rng = seed | 1, winner = -1, goal = 50 + 50 * colors}
	for _ in 0 ..< 8 {random(g, 2)}
	for c in 0 ..< N * N {
		m := N * N - 1 - c
		if even && m < c {g.digit[c], g.times[c] = g.digit[m], g.times[m]; continue}
		g.digit[c] = random(g, 9) + 1
		g.times[c] = colors >= 2 && random(g, 10) < 3 ? 2 : colors == 3 && random(g, 10) < 3 ? 3 : 1
	}
	g.at = HOME
	for c in g.at {g.taken[c] = true}
	g.turn = random(g, 2)
}

worth :: proc(g: ^Game, c: int) -> int {return g.taken[c] ? 0 : g.digit[c] * g.times[c]}

next :: proc(c, d: int) -> (int, bool) {
	if d == 1 && c % N == N - 1 || d == 3 && c % N == 0 {return 0, false}
	t := c + STEP[d]
	return t, t >= 0 && t < N * N
}

can :: proc(g: ^Game, side, d: int) -> (int, bool) {
	t, ok := next(g.at[side], d)
	return t, ok && t != g.at[1 - side]
}

move :: proc(g: ^Game, d: int) -> bool {
	if g.over {return false}
	s := g.turn
	t, ok := can(g, s, d)
	if !ok {return false}
	g.score[s] += worth(g, t)
	g.taken[t] = true
	g.at[s] = t
	g.moves += 1
	g.turn = 1 - s
	if g.score[s] >= g.goal {g.over, g.winner = true, s; return true}
	left := 0
	for c in 0 ..< N * N {left += worth(g, c)}
	if left == 0 {g.over, g.winner = true, g.score[0] == g.score[1] ? -1 : g.score[0] > g.score[1] ? 0 : 1}
	return true
}

// The listing's computer: the best sum of as many steps as its level, one to five, with no thought for the other
// side, and a win when it can have one. New: with nothing in sight it walks to the nearest number.
think :: proc(g: ^Game, level: int) -> int {
	s := g.turn
	best, pick := 0, -1
	for d in 0 ..< 4 {
		t, ok := can(g, s, d)
		if !ok {continue}
		v := worth(g, t)
		if g.score[s] + v >= g.goal {return d}
		path: [5]int
		path[0] = t
		v += ahead(g, s, &path, 1, level)
		if v > best {best, pick = v, d}
	}
	if pick >= 0 {return pick}
	far: [N * N]int
	queue: [N * N]int
	for &f in far {f = -1}
	tail := 0
	for c in 0 ..< N * N {if worth(g, c) > 0 {far[c] = 0; queue[tail] = c; tail += 1}}
	for head := 0; head < tail; head += 1 {
		for d in 0 ..< 4 {
			t, ok := next(queue[head], d)
			if ok && far[t] < 0 && t != g.at[1 - s] {far[t] = far[queue[head]] + 1; queue[tail] = t; tail += 1}
		}
	}
	near := 1000
	for d in 0 ..< 4 {if t, ok := can(g, s, d); ok && far[t] >= 0 && far[t] < near {near, pick = far[t], d}}
	if pick < 0 {for d in 0 ..< 4 {if _, ok := can(g, s, d); ok {return d}}}
	return pick
}

ahead :: proc(g: ^Game, s: int, path: ^[5]int, n, level: int) -> (best: int) {
	if n >= level {return 0}
	for d in 0 ..< 4 {
		t, ok := next(path[n - 1], d)
		if !ok || t == g.at[1 - s] || t == g.at[s] {continue}
		again := false
		for c in path[:n] {if c == t {again = true}}
		if again {continue}
		path[n] = t
		best = max(best, worth(g, t) + ahead(g, s, path, n + 1, level))
	}
	return
}
