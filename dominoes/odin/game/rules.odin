package dominoes

// Dominoes, after Peter Kirsch's program for the TRS-80 (SoftSide, April 1981).
// A double-six set and three games: Block, Draw and Bergen. Side 0 is the player, side 1 the computer.

Kind :: enum {Block, Draw, Bergen}
GOAL := [Kind]int{.Block = 50, .Draw = 100, .Bergen = 15}
DEALT := [Kind]int{.Block = 7, .Draw = 7, .Bergen = 6}
FROZEN :: 2 // the last two bones of the yard are never drawn in the Draw game

Tile :: [2]int // on the table: the matching half first, the open half second

Game :: struct {
	kind:    Kind,
	hand:    [2][28]Tile,
	count:   [2]int,
	yard:    [28]Tile,
	left:    int,
	first:   Tile,
	set:     bool,
	chain:   [2][28]Tile, // what grew to the left and to the right of the first bone
	length:  [2]int,
	ends:    [2]int,
	double:  [2]bool, // is the open end a double?
	turn:    int,
	starter: int,
	passes:  int,
	drew:    bool, // Bergen: one draw a turn
	lacks:   [2][7]bool, // numbers a side has shown it does not hold
	score:   [2]int,
	heads:   int, // points for the last bone played in Bergen
	over:    bool, // the hand
	blocked: bool,
	out:     int, // who went out, or -1
	gained:  [2]int, // at the end of the hand
	won:     int, // the match, or -1
	hands:   int,
	lot:     [2]Tile, // the bones drawn to see who starts the first Draw hand
	rng:     u64,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

pips :: proc(t: Tile) -> int {return t[0] + t[1]}

total :: proc(g: ^Game, side: int) -> (n: int) {
	for t in g.hand[side][:g.count[side]] {n += pips(t)}
	return
}

start :: proc(g: ^Game, kind: Kind, seed: u64) {
	g^ = {kind = kind, rng = seed | 1, won = -1}
	for _ in 0 ..< 8 {random(g, 2)}
	shuffle(g)
	for pips(g.yard[0]) == pips(g.yard[1]) {shuffle(g)}
	g.lot = {g.yard[0], g.yard[1]}
	g.starter = pips(g.lot[0]) > pips(g.lot[1]) ? 0 : 1
	deal(g)
}

shuffle :: proc(g: ^Game) {
	n := 0
	for a in 0 ..= 6 {for b in a ..= 6 {g.yard[n] = {a, b}; n += 1}}
	for i := 27; i > 0; i -= 1 {j := random(g, i + 1); g.yard[i], g.yard[j] = g.yard[j], g.yard[i]}
	g.left = 28
}

deal :: proc(g: ^Game) {
	if g.hands > 0 {g.starter = 1 - g.starter}
	g.hands += 1
	g.set, g.over, g.blocked, g.drew = false, false, false, false
	g.length, g.gained, g.passes, g.heads, g.out = {}, {}, 0, 0, -1
	g.lacks = {}
	for {
		shuffle(g)
		for s in 0 ..< 2 {
			g.count[s] = DEALT[g.kind]
			for i in 0 ..< g.count[s] {g.left -= 1; g.hand[s][i] = g.yard[g.left]}
			sort(g, s)
		}
		if g.kind == .Draw {g.turn = g.starter; return}
		// the highest double sets in Block, the lowest in Bergen; no double in play, deal again
		best, who, at := -1, 0, 0
		for s in 0 ..< 2 {
			for t, i in g.hand[s][:g.count[s]] {
				if t[0] == t[1] && (best < 0 || (g.kind == .Block ? t[0] > best : t[0] < best)) {best, who, at = t[0], s, i}
			}
		}
		if best < 0 {continue}
		g.turn, g.starter = who, who
		play(g, at, 0)
		if g.kind == .Bergen {g.heads = 2; score(g, who, 2)}
		return
	}
}

sort :: proc(g: ^Game, s: int) {
	for i in 1 ..< g.count[s] {
		for j := i; j > 0; j -= 1 {
			a, b := g.hand[s][j - 1], g.hand[s][j]
			if a[0] * 7 + a[1] <= b[0] * 7 + b[1] {break}
			g.hand[s][j - 1], g.hand[s][j] = b, a
		}
	}
}

fits :: proc(g: ^Game, t: Tile, end: int) -> bool {return !g.set || t[0] == g.ends[end] || t[1] == g.ends[end]}

can_play :: proc(g: ^Game, s: int) -> bool {
	for t in g.hand[s][:g.count[s]] {if fits(g, t, 0) || fits(g, t, 1) {return true}}
	return false
}

can_draw :: proc(g: ^Game) -> bool {
	if g.over || can_play(g, g.turn) {return false}
	return g.kind == .Draw && g.left > FROZEN || g.kind == .Bergen && g.left > 0 && !g.drew
}

can_pass :: proc(g: ^Game) -> bool {return !g.over && !can_play(g, g.turn) && !can_draw(g)}

score :: proc(g: ^Game, s, n: int) {
	g.score[s] += n
	if g.won < 0 && g.score[s] >= GOAL[g.kind] {g.won = s; g.over = true}
}

play :: proc(g: ^Game, i, end: int) -> bool {
	s := g.turn
	if g.over || i < 0 || i >= g.count[s] {return false}
	t := g.hand[s][i]
	if !fits(g, t, end) {return false}
	for j in i ..< g.count[s] - 1 {g.hand[s][j] = g.hand[s][j + 1]}
	g.count[s] -= 1
	g.heads = 0
	twin := t[0] == t[1]
	if !g.set {
		g.set, g.first, g.ends, g.double = true, t, t, {twin, twin}
	} else {
		if t[0] != g.ends[end] {t = {t[1], t[0]}}
		g.chain[end][g.length[end]] = t
		g.length[end] += 1
		g.ends[end] = t[1]
		g.double[end] = twin
		if g.kind == .Bergen && g.ends[0] == g.ends[1] {
			g.heads = g.double[0] || g.double[1] ? 3 : 2
			score(g, s, g.heads)
			if g.over {return true}
		}
	}
	g.passes, g.drew = 0, false
	if g.count[s] == 0 {finish(g, s); return true}
	g.turn = 1 - s
	return true
}

draw :: proc(g: ^Game) -> bool {
	if !can_draw(g) {return false}
	s := g.turn
	g.lacks[s] = {}
	g.lacks[s][g.ends[0]], g.lacks[s][g.ends[1]] = true, true
	g.left -= 1
	g.hand[s][g.count[s]] = g.yard[g.left]
	g.count[s] += 1
	g.drew = true
	sort(g, s)
	return true
}

pass :: proc(g: ^Game) -> bool {
	if !can_pass(g) {return false}
	s := g.turn
	g.lacks[s][g.ends[0]], g.lacks[s][g.ends[1]] = true, true
	g.drew = false
	g.passes = g.kind == .Bergen && g.left > 0 ? 0 : g.passes + 1
	g.turn = 1 - s
	if g.passes == 2 {finish(g, -1)}
	return true
}

finish :: proc(g: ^Game, out: int) {
	g.over, g.out, g.blocked = true, out, out < 0
	if g.kind == .Bergen {
		if out >= 0 {g.gained[out] = 1}
	} else if out >= 0 {
		g.gained[out] = total(g, 1 - out)
	} else {
		a, b := total(g, 0), total(g, 1)
		if a < b {g.gained[0] = b - a}
		if b < a {g.gained[1] = a - b}
	}
	for n, s in g.gained {if n > 0 {score(g, s, n)}}
}

// ---- the computer ----

Level :: enum {Beginner, Kirsch, Old_Hand}

holds :: proc(g: ^Game, s, n: int) -> (c: int) {
	for t in g.hand[s][:g.count[s]] {c += int(t[0] == n) + int(t[1] == n)}
	return
}

// The bone and the end to play it at. Call only when something fits.
think :: proc(g: ^Game, level: Level) -> (bone, end: int) {
	s := g.turn
	n := g.count[s]
	if level == .Beginner {
		for {
			i, e := random(g, n), random(g, 2)
			if fits(g, g.hand[s][i], e) {return i, e}
		}
	}
	if level == .Kirsch {
		if !g.set {return random(g, n), 0}
		if g.kind == .Bergen { 	// lines 600-620: make both ends alike when it can
			for t, i in g.hand[s][:n] {
				for e in 0 ..< 2 {
					o := g.ends[1 - e]
					if t[0] == g.ends[e] && t[1] == o || t[1] == g.ends[e] && t[0] == o {return i, e}
				}
			}
		}
		// lines 502-517: the first bone that leaves it another of the number it opens, else any
		for h in 0 ..< 2 {
			for e in 0 ..< 2 {
				for t, i in g.hand[s][:n] {
					if t[h] != g.ends[e] {continue}
					bone, end = i, e
					if holds(g, s, t[1 - h]) > 1 {return}
				}
			}
		}
		return
	}
	// New: weighs what it keeps, what the player has shown to lack, and how many bones it gets rid of.
	best := min(int)
	for t, i in g.hand[s][:n] {
		for e in 0 ..< 2 {
			if !fits(g, t, e) || !g.set && e == 1 {continue}
			v := weigh(g, s, t, e)
			if v > best {best, bone, end = v, i, e}
		}
	}
	return
}

@(private)
weigh :: proc(g: ^Game, s: int, t: Tile, e: int) -> (v: int) {
	if g.count[s] == 1 {return 10000}
	open := !g.set ? t : Tile{g.ends[1 - e], t[0] == g.ends[e] ? t[1] : t[0]}
	after := 0
	for o in g.hand[s][:g.count[s]] {
		if o == t {continue}
		if o[0] == open[0] || o[1] == open[0] || o[0] == open[1] || o[1] == open[1] {after += 1}
	}
	v = 5 * after
	if after == 0 {v -= 20}
	if g.kind != .Bergen {v += 2 * pips(t)}
	if t[0] == t[1] {v += 6} // doubles are the hardest to lose
	hidden :: proc(g: ^Game, s, n: int) -> int { 	// bones with this number that are neither on the table nor its own
		c := 7
		count :: proc(t: Tile, n: int) -> int {return int(t[0] == n || t[1] == n)}
		if g.set {c -= count(g.first, n)}
		for side in 0 ..< 2 {for o in g.chain[side][:g.length[side]] {c -= count(o, n)}}
		for o in g.hand[s][:g.count[s]] {c -= count(o, n)}
		return c
	}
	for n, k in open {
		if k == 1 && open[0] == open[1] {v += g.lacks[1 - s][n] ? 14 : 0; break}
		u := hidden(g, s, n)
		v += g.lacks[1 - s][n] || u == 0 ? 14 : -3 * u
	}
	if g.kind == .Bergen && g.set {
		if open[0] == open[1] {v += (t[0] == t[1] || g.double[1 - e]) ? 90 : 60} else {
			v -= 8 // the other side may hold the bone that joins the two
			for o in g.hand[s][:g.count[s]] {if o == {min(open[0], open[1]), max(open[0], open[1])} && o != t {v += 20}}
		}
	}
	return
}
