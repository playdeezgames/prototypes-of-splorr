package strike

// Strategy Strike, after David Steenson's program for the TRS-80 (SoftSide, March 1981).
// Two armies of forty hidden pieces on ten by ten squares, with two lakes in the middle. One square a turn,
// never diagonally. Strike a square to fight for it; take the flag to win. The computer general is new.

N :: 10

Kind :: enum i8 {None, Marshal, General, Colonel, Major, Captain, Lieutenant, Sergeant, Miner, Scout, Spy, Flag, Bomb}
ARMY :: [Kind]int{.None = 0, .Marshal = 1, .General = 1, .Colonel = 2, .Major = 3, .Captain = 4, .Lieutenant = 4, .Sergeant = 4, .Miner = 5, .Scout = 8, .Spy = 1, .Flag = 1, .Bomb = 6}

Level :: enum {Private, Captain, Marshal}

Piece :: struct {
	kind:    Kind,
	side:    i8,
	seen:    bool, // the enemy has met it in a fight
	moved:   bool,
	seen_at: int,
}

Fight :: struct {
	from, to: int,
	by, on:   Kind,
	side:     int, // who struck
	result:   int, // 1 the striker stays, 0 both go, -1 the other stays
}

Game :: struct {
	at:     [N * N]Piece,
	turn:   int, // side 0 sits at the bottom, side 1 at the top
	turns:  int,
	quiet:  int, // turns since the last fight
	lost:   [2][Kind]int,
	over:   bool,
	winner: int, // -1 nobody
	why:    Why,
	fight:  Fight,
	trail:  [2][8]int, // where each side's last movers came from
	rng:    u64,
}

Why :: enum {None, Flag, Stuck, Quiet, Gave_Up}
QUIET :: 240

STEP := [4]int{-N, 1, N, -1}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

lake :: proc(c: int) -> bool {
	r, x := c / N, c % N
	return (r == 4 || r == 5) && (x == 2 || x == 3 || x == 6 || x == 7)
}

mobile :: proc(k: Kind) -> bool {return k != .None && k != .Flag && k != .Bomb}

next :: proc(c, d: int) -> (int, bool) {
	if d == 1 && c % N == N - 1 || d == 3 && c % N == 0 {return 0, false}
	t := c + STEP[d]
	return t, t >= 0 && t < N * N && !lake(t)
}

start :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed | 1, winner = -1}
	for _ in 0 ..< 8 {random(g, 2)}
	for &t in g.trail {for &c in t {c = -1}}
	arrange(g, 0)
	arrange(g, 1)
}

// Rows count from a side's own back row (0) to its front (3).
square :: proc(side, row, col: int) -> int {return (side == 0 ? N - 1 - row : row) * N + col}

// A sensible army: the flag at the back behind bombs, miners kept for later, and the rest shuffled forward.
arrange :: proc(g: ^Game, side: int) {
	army := ARMY
	for r in 0 ..< 4 {for c in 0 ..< N {g.at[square(side, r, c)] = {}}}
	put :: proc(g: ^Game, side, c: int, k: Kind) {g.at[c] = {kind = k, side = i8(side)}}
	f := random(g, N)
	put(g, side, square(side, 0, f), .Flag)
	bombs := army[.Bomb]
	if random(g, 6) > 0 {
		put(g, side, square(side, 1, f), .Bomb); bombs -= 1
		if f > 0 {put(g, side, square(side, 0, f - 1), .Bomb); bombs -= 1}
		if f < N - 1 {put(g, side, square(side, 0, f + 1), .Bomb); bombs -= 1}
	}
	for bombs > 0 {
		c := square(side, random(g, 3), random(g, N))
		if g.at[c].kind == .None {put(g, side, c, .Bomb); bombs -= 1}
	}
	FORWARD := [Kind]int{.None = 0, .Marshal = 20, .General = 22, .Colonel = 26, .Major = 27, .Captain = 26, .Lieutenant = 23, .Sergeant = 20, .Miner = 6, .Scout = 24, .Spy = 16, .Flag = 0, .Bomb = 0}
	kinds: [40]Kind
	want: [40]int
	n := 0
	for k in Kind.Marshal ..= Kind.Spy {
		for _ in 0 ..< army[k] {
			w := FORWARD[k] + random(g, 18)
			i := n
			for i > 0 && want[i - 1] < w {want[i], kinds[i] = want[i - 1], kinds[i - 1]; i -= 1}
			want[i], kinds[i] = w, k
			n += 1
		}
	}
	i := 0
	for r := 3; r >= 0; r -= 1 {
		a := random(g, N)
		for x in 0 ..< N {
			c := square(side, r, (a + x * 3) % N)
			if g.at[c].kind == .None {put(g, side, c, kinds[i]); i += 1}
		}
	}
}

// Before the battle, two pieces of one side may change places.
swap :: proc(g: ^Game, a, b: int) -> bool {
	if g.turns > 0 || g.at[a].kind == .None || g.at[b].kind == .None || g.at[a].side != g.at[b].side {return false}
	g.at[a], g.at[b] = g.at[b], g.at[a]
	return true
}

// A side whose every way out is walled with its own bombs cannot begin.
stuck :: proc(g: ^Game, side: int) -> bool {
	for c in 0 ..< N * N {
		if int(g.at[c].side) != side || !mobile(g.at[c].kind) {continue}
		for d in 0 ..< 4 {if t, ok := next(c, d); ok && legal(g, side, c, t) {return false}}
	}
	return true
}

legal :: proc(g: ^Game, side, from, to: int) -> bool {
	p, q := g.at[from], g.at[to]
	if !mobile(p.kind) || int(p.side) != side || lake(to) {return false}
	if q.kind != .None && int(q.side) == side {return false}
	for d in 0 ..< 4 {if t, ok := next(from, d); ok && t == to {return true}}
	return false
}

outcome :: proc(by, on: Kind) -> int {
	#partial switch on {
	case .Flag:
		return 1
	case .Bomb:
		return by == .Miner ? 1 : -1
	case .Marshal:
		if by == .Spy {return 1}
	}
	return by == on ? 0 : by < on ? 1 : -1
}

// One turn. A fight, if there was one, is left in g.fight (g.fight.by is .None otherwise).
move :: proc(g: ^Game, from, to: int) -> bool {
	side := g.turn
	if g.over || !legal(g, side, from, to) {return false}
	p, q := g.at[from], g.at[to]
	g.fight = {from = from, to = to, side = side}
	p.moved = true
	g.turns += 1
	g.quiet += 1
	copy(g.trail[side][1:], g.trail[side][:7])
	g.trail[side][0] = from
	g.at[from] = {}
	if q.kind == .None {
		g.at[to] = p
	} else {
		r := outcome(p.kind, q.kind)
		g.fight.by, g.fight.on, g.fight.result = p.kind, q.kind, r
		g.quiet = 0
		p.seen, q.seen, p.seen_at, q.seen_at = true, true, g.turns, g.turns
		if r <= 0 {g.lost[side][p.kind] += 1}
		if r >= 0 {g.lost[1 - side][q.kind] += 1}
		g.at[to] = r > 0 ? p : r < 0 ? q : {}
		if q.kind == .Flag {finish(g, side, .Flag)}
	}
	g.turn = 1 - side
	if !g.over && stuck(g, g.turn) {finish(g, side, .Stuck)}
	if !g.over && g.quiet >= QUIET {finish(g, -1, .Quiet)}
	return true
}

finish :: proc(g: ^Game, winner: int, why: Why) {g.over, g.winner, g.why = true, winner, why}
