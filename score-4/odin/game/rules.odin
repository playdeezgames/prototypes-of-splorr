package score4

// Score 4, after Stephen Milliken's program for the TRS-80 (SoftSide, March 1981).
// A square drops into a four by four grid and bounces about. Stop it on an empty place to keep the place.

N :: 4
SHOTS :: 19
BOUNCES :: 20
FULL :: 16 // ten lines, the corners for 3 and the middle for 3

Phase :: enum {Wait, Bounce, Over}
End :: enum {None, Kept, Taken, Gone}

Game :: struct {
	kept:    [N * N]bool,
	at:      int,
	bounces: int,
	shots:   int,
	score:   int,
	gained:  int,
	phase:   Phase,
	last:    End,
	rng:     u64,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed | 1, shots = SHOTS}
	for _ in 0 ..< 8 {random(g, 2)}
}

drop :: proc(g: ^Game) -> bool {
	if g.phase != .Wait {return false}
	g.shots -= 1
	g.at, g.bounces, g.phase, g.last = random(g, N), 0, .Bounce, .None
	return true
}

// Left, right, down, or once more on the same place, whatever fits: lines 170-230.
bounce :: proc(g: ^Game) {
	if g.phase != .Bounce {return}
	g.bounces += 1
	if g.bounces > BOUNCES {settle(g, .Gone); return}
	for {
		switch random(g, 4) {
		case 0:
			if g.at % N == 0 {continue}
			g.at -= 1
		case 1:
		case 2:
			if g.at % N == N - 1 {continue}
			g.at += 1
		case 3:
			if g.at + N >= N * N {continue}
			g.at += N
		}
		return
	}
}

stop :: proc(g: ^Game) -> End {
	if g.phase != .Bounce {return .None}
	if g.kept[g.at] {settle(g, .Taken)} else {g.kept[g.at] = true; settle(g, .Kept)}
	return g.last
}

settle :: proc(g: ^Game, e: End) {
	g.last = e
	n := total(&g.kept)
	g.gained = n - g.score
	g.score = n
	g.phase = g.shots == 0 || n == FULL ? .Over : .Wait
}

bonus :: proc(g: ^Game) -> int {return g.score == FULL ? g.shots : 0}

LINES := [12][4]int {
	{0, 1, 2, 3}, {4, 5, 6, 7}, {8, 9, 10, 11}, {12, 13, 14, 15},
	{0, 4, 8, 12}, {1, 5, 9, 13}, {2, 6, 10, 14}, {3, 7, 11, 15},
	{0, 5, 10, 15}, {3, 6, 9, 12},
	{0, 3, 12, 15}, {5, 6, 9, 10},
}

made :: proc(kept: ^[N * N]bool, l: int) -> bool {
	for c in LINES[l] {if !kept[c] {return false}}
	return true
}

points :: proc(l: int) -> int {return l < 10 ? 1 : 3}

total :: proc(kept: ^[N * N]bool) -> (n: int) {
	for l in 0 ..< len(LINES) {if made(kept, l) {n += points(l)}}
	return
}
