package kriegspiel

// Kriegspiel, after the wargame by Ron Potkin (SoftSide, November 1980): two armies of sixteen on 120 hexes, with
// mountains and a river. The first to march into the other's capital wins.
// Hexes are named as on the listing's screen: x 0 to 15, y 0 to 14, and only where one is odd and the other even;
// going up or down a hex is two rows, and to either side one.
// Pure rules; the computer's general is in general.odin.

W :: 16
H :: 15
CELLS :: W * H
SIDE :: 16 // pieces a side: capital, engineer, six tanks, eight infantry
MOUNTAINS :: 25 // the most there can be

Kind :: enum u8 {Capital, Engineer, Tank, Infantry}
VALUE := [Kind]int{.Capital = 0, .Engineer = 1, .Tank = 2, .Infantry = 1}
MOVES := [Kind]int{.Capital = 0, .Engineer = 5, .Tank = 5, .Infantry = 3}

// Clockwise from the upper right, as the listing numbers them.
DX := [6]int{1, 1, 0, -1, -1, 0}
DY := [6]int{-1, 1, 2, 1, -1, -2}

// What a throw of the die does at each of the odds from 1-6 to 6-1: the listing's own table.
Result :: enum i8 {Attackers_Retreat = -2, Attackers_Lost = -1, Exchange = 0, Defender_Lost = 1, Defender_Retreats = 2}
TABLE := [6][11]i8 {
	{-1, -1, -2, -2, 2, 1, 1, 1, 1, 1, 1},
	{-1, -1, -1, -2, 0, 0, 0, 0, 0, 2, 2},
	{-2, -2, -2, -2, -2, 2, 2, 2, 1, 1, 1},
	{-1, -2, -2, -2, -2, -2, -2, 2, 2, 2, 1},
	{-1, -1, -1, -1, -1, -1, 0, 0, 2, 1, 1},
	{-1, -1, -1, -1, -1, -1, -1, 1, 1, 1, 1},
}
ODDS := [13]string{"UNDER 1-6", "1-6", "1-5", "1-4", "1-3", "1-2", "1-1", "2-1", "3-1", "4-1", "5-1", "6-1", "OVER 6-1"}

Piece :: struct {
	kind:   Kind,
	at:     int, // -1 lost
	moved:  bool, // this turn
	target: int, // the piece it attacks, or -1
	must:   bool, // it came up against an enemy this turn, and has to
}

Game :: struct {
	p:     [2 * SIDE]Piece, // the northwest's, then the southeast's
	hill:  [CELLS]u8, // 0 to 3
	who:   [CELLS]i8, // the piece there, or -1
	river: [CELLS]u8, // a bit for each of the six ways that crosses it
	bridge: [CELLS]u8, // the same, for its bridges, from one bank only
	map_n: int,
	turn:  int, // whose: 0 northwest, 1 southeast
	round: int,
	won:   int, // -1 nobody yet
	taken: bool, // won by entering the capital, not by killing everybody
	rng:   u64,
}

HOME := [2][SIDE]int {
	{200, 516, 576, 456, 276, 156, 208, 328, 216, 336, 396, 268, 140, 80, 260, 320},
	{820, 504, 444, 564, 744, 864, 692, 812, 804, 624, 684, 752, 700, 760, 880, 940},
}

cell :: proc(x, y: int) -> int {return y * W + x}
is_hex :: proc(x, y: int) -> bool {return x >= 0 && x < W && y >= 0 && y < H && (x + y) % 2 == 1}

next :: proc(c, d: int) -> int {
	x, y := c % W + DX[d], c / W + DY[d]
	return is_hex(x, y) ? cell(x, y) : -1
}

distance :: proc(a, b: int) -> int {
	dx, dy := abs(a % W - b % W), abs(a / W - b / W)
	return dx + max(dy - dx, 0) / 2
}

rnd :: proc(r: ^u64, n: int) -> int {
	r^ ~= r^ << 13
	r^ ~= r^ >> 7
	r^ ~= r^ << 17
	return int((r^ >> 11) % u64(n)) // int is 32 bits in wasm
}

side_of :: proc(i: int) -> int {return i / SIDE}

setup :: proc(g: ^Game, map_n, mountains: int, river: bool, seed: u64) {
	m := (u64(map_n) + 1) * 0x9E3779B97F4A7C15 | 1
	for {
		g^ = {map_n = map_n, won = -1, round = 1, rng = seed * 0x9E3779B97F4A7C15 | 1}
		for &w in g.who {w = -1}
		for s in 0 ..< 2 {for h, k in HOME[s] {
			i := s * SIDE + k
			c := cell(h % 64 / 4, h / 64)
			g.p[i] = {k == 0 ? .Capital : k == 1 ? .Engineer : k < 8 ? .Tank : .Infantry, c, false, -1, false}
			g.who[c] = i8(i)
		}}
		for n := 0; n < min(mountains, MOUNTAINS); {
			x, y := rnd(&m, W), rnd(&m, H)
			if !is_hex(x, y) {continue}
			c := cell(x, y)
			if g.hill[c] > 0 || g.who[c] >= 0 {continue}
			g.hill[c] = u8(1 + rnd(&m, 3))
			n += 1
		}
		if river {dig(g, &m)}
		if fair(g) {break}
	}
	g.turn = rnd(&g.rng, 2)
}

// The river wanders from the top edge to the bottom, between the armies, with two or three bridges.
dig :: proc(g: ^Game, m: ^u64) {
	bank: [H]int
	bank[0] = 8 + rnd(m, 3)
	for y in 1 ..< H {bank[y] = clamp(bank[y - 1] + (rnd(m, 2) == 0 ? -1 : 1), 3, 12)}
	edges: [dynamic; 128][2]int
	for c in 0 ..< CELLS {
		if !is_hex(c % W, c / W) || c % W >= bank[c / W] {continue}
		for d in 0 ..< 6 {
			if o := next(c, d); o >= 0 && o % W >= bank[o / W] {
				g.river[c] |= 1 << uint(d)
				g.river[o] |= 1 << uint((d + 3) % 6)
				append(&edges, [2]int{c, d})
			}
		}
	}
	for _ in 0 ..< 2 + rnd(m, 2) {
		e := edges[rnd(m, len(edges))]
		g.bridge[e[0]] |= 1 << uint(e[1])
		g.river[e[0]] &~= 1 << uint(e[1])
		g.river[next(e[0], e[1])] &~= 1 << uint((e[1] + 3) % 6)
	}
}

// Every piece can get to the other capital, round the mountains, and neither capital is walled in.
fair :: proc(g: ^Game) -> bool {
	for s in 0 ..< 2 {
		cap := g.p[s * SIDE].at
		open := 0
		for d in 0 ..< 6 {if n := next(cap, d); n >= 0 && g.hill[n] == 0 {open += 1}}
		if open < 4 {return false}
	}
	seen: [CELLS]bool
	queue: [dynamic; CELLS]int
	append(&queue, g.p[0].at)
	seen[g.p[0].at] = true
	for i := 0; i < len(queue); i += 1 {
		for d in 0 ..< 6 {
			if n := next(queue[i], d); n >= 0 && !seen[n] && g.hill[n] == 0 {
				seen[n] = true
				append(&queue, n)
			}
		}
	}
	for p in g.p {if !seen[p.at] {return false}}
	return true
}

crosses :: proc(g: ^Game, c, d: int) -> bool {return g.river[c] & (1 << uint(d)) != 0}

// Up against an enemy piece, other than the capital.
contact :: proc(g: ^Game, c, side: int) -> bool {
	for d in 0 ..< 6 {
		if n := next(c, d); n >= 0 {
			if w := int(g.who[n]); w >= 0 && side_of(w) != side && w % SIDE != 0 {return true}
		}
	}
	return false
}

// Moves left on getting to each hex, or -1 where a piece cannot get; and the hex before it on the way.
Reach :: struct {
	left: [CELLS]i8,
	from: [CELLS]u8,
}

reach :: proc(g: ^Game, i: int) -> (r: Reach) {
	for &l in r.left {l = -1}
	p := g.p[i]
	if p.at < 0 || MOVES[p.kind] == 0 {return}
	side := side_of(i)
	r.left[p.at] = i8(MOVES[p.kind])
	queue: [dynamic; 1024]int
	append(&queue, p.at)
	for q := 0; q < len(queue); q += 1 {
		c := queue[q]
		left := int(r.left[c])
		if left <= 0 {continue}
		for d in 0 ..< 6 {
			n := next(c, d)
			if n < 0 {continue}
			over := crosses(g, c, d)
			rest := left - (over ? 2 : 1)
			if rest < 0 {continue}
			w := int(g.who[n])
			switch {
			case g.hill[n] > 0:
				// only the engineer, only to cut at it, and not over the river
				if p.kind != .Engineer || over {continue}
				rest = 0
			case w == (1 - side) * SIDE:
				rest = 0 // the capital!
			case w >= 0 && w != i:
				continue
			case contact(g, n, side):
				rest = 0
			}
			if rest > int(r.left[n]) {
				r.left[n] = i8(rest)
				r.from[n] = u8(c)
				if len(queue) < cap(queue) {append(&queue, n)}
			}
		}
	}
	return
}

begin_turn :: proc(g: ^Game) {
	for &p in g.p {p.moved, p.target, p.must = false, -1, false}
}

can_attack :: proc(g: ^Game, i, foe: int) -> bool {
	a, b := g.p[i].at, g.p[foe].at
	return a >= 0 && b >= 0 && side_of(i) != side_of(foe) && foe % SIDE != 0 && i % SIDE != 0 && distance(a, b) == 1
}

// Moves a piece to a hex that reach() allows. Engineers wear a mountain down a step, and stay where they were
// until it is gone.
move :: proc(g: ^Game, i, to: int) {
	p := &g.p[i]
	side := side_of(i)
	r := reach(g, i)
	if r.left[to] < 0 || to == p.at {return}
	p.moved = true
	if g.hill[to] > 0 {
		g.hill[to] -= 1
		stand := int(r.from[to])
		if g.hill[to] == 0 {stand = to}
		place(g, i, stand)
	} else {
		if int(g.who[to]) == (1 - side) * SIDE {
			g.p[(1 - side) * SIDE].at = -1
			g.won, g.taken = side, true
		}
		place(g, i, to)
	}
	p.must = contact(g, p.at, side)
	p.target = p.must ? best_target(g, i) : -1
}

place :: proc(g: ^Game, i, to: int) {
	g.who[g.p[i].at] = -1
	g.p[i].at = to
	g.who[to] = i8(i)
}

// The one next to it already most attacked, or the least worth.
best_target :: proc(g: ^Game, i: int) -> int {
	best, most := -1, -100
	for d in 0 ..< 6 {
		n := next(g.p[i].at, d)
		if n < 0 {continue}
		w := int(g.who[n])
		if w < 0 || !can_attack(g, i, w) {continue}
		v := -VALUE[g.p[w].kind] * 2 - (crosses(g, g.p[i].at, d) ? 3 : 0)
		for q in g.p {if q.target == w {v += 4}}
		if v > most {best, most = w, v}
	}
	return best
}

Fight :: struct {
	foe:     int,
	n:       int,
	who:     [6]int,
	attack:  int, // after the half as much again
	defense: int,
	river:   bool, // all across it, so the defender counts double
	support: int,
	column:  int, // 0 below the table, 1 to 11 in it, 12 above
}

fight_with :: proc(g: ^Game, foe: int) -> (f: Fight) {
	f.foe = foe
	side := 1 - side_of(foe)
	f.river = true
	sum := 0
	for k in 1 ..< SIDE {
		i := side * SIDE + k
		if g.p[i].target != foe || !can_attack(g, i, foe) {continue}
		f.who[f.n] = i
		f.n += 1
		sum += VALUE[g.p[i].kind]
		for d in 0 ..< 6 {if next(g.p[i].at, d) == g.p[foe].at && !crosses(g, g.p[i].at, d) {f.river = false}}
	}
	if f.n == 0 {return}
	f.attack = sum + sum / 2
	f.defense = VALUE[g.p[foe].kind] * (f.river ? 2 : 1)
	// others of the defender's, up against an attacker and not attacked themselves, lend their weight
	for k in 1 ..< SIDE {
		o := (1 - side) * SIDE + k
		if o == foe || g.p[o].at < 0 {continue}
		busy, near := false, false
		for q in g.p[side * SIDE:][:SIDE] {if q.at >= 0 && q.target == o {busy = true}}
		for i in f.who[:f.n] {if distance(g.p[i].at, g.p[o].at) == 1 {near = true}}
		if near && !busy {f.support += VALUE[g.p[o].kind]}
	}
	f.defense += f.support
	if f.attack >= f.defense {
		f.column = min(f.attack / f.defense + 5, 12)
	} else {
		f.column = max(7 - f.defense / f.attack, 0)
	}
	return
}

// How many of the six throws give each result, from the attackers' retreat to the defender's.
chances :: proc(column: int) -> (n: [5]int) {
	if column == 0 {n[1] = 6} else if column == 12 {n[3] = 6} else {
		for row in TABLE {n[int(row[column - 1]) + 2] += 1}
	}
	return
}

Report :: struct {
	fight:  Fight,
	result: Result,
	from:   [7]int, // where the attackers, and last the defender, stood
	lost:   [7]bool,
}

next_fight :: proc(g: ^Game) -> int {
	for p in g.p[g.turn * SIDE:][:SIDE] {if p.at >= 0 && p.target >= 0 {return p.target}}
	return -1
}

lose :: proc(g: ^Game, i: int) {
	if g.p[i].at < 0 {return}
	g.who[g.p[i].at] = -1
	g.p[i].at = -1
	g.p[i].target = -1
}

// Two hexes, neither of them up against an enemy; a piece that cannot is lost. It goes toward its own capital.
retreat :: proc(g: ^Game, i: int) -> bool {
	side := side_of(i)
	home := g.p[side * SIDE].at
	best, least := -1, 1000
	free :: proc(g: ^Game, c, side: int) -> bool {return c >= 0 && g.who[c] < 0 && g.hill[c] == 0 && !contact(g, c, side)}
	for d in 0 ..< 6 {
		a := next(g.p[i].at, d)
		if !free(g, a, side) {continue}
		for e in 0 ..< 6 {
			b := next(a, e)
			if !free(g, b, side) || b == g.p[i].at {continue}
			v := distance(b, home) * 2 - distance(b, g.p[i].at)
			if v < least {best, least = b, v}
		}
	}
	if best < 0 {
		lose(g, i)
		return false
	}
	place(g, i, best)
	g.p[i].target = -1
	return true
}

// Settles one attack.
resolve :: proc(g: ^Game, foe: int) -> (r: Report) {
	r.fight = fight_with(g, foe)
	f := &r.fight
	for i, k in f.who[:f.n] {r.from[k] = g.p[i].at}
	r.from[6] = g.p[foe].at
	r.result = .Defender_Lost
	if f.column == 0 {r.result = .Attackers_Lost} else if f.column < 12 {r.result = Result(TABLE[rnd(&g.rng, 6)][f.column - 1])}
	switch r.result {
	case .Attackers_Lost:
		for i in f.who[:f.n] {lose(g, i)}
	case .Defender_Lost:
		lose(g, foe)
	case .Defender_Retreats:
		retreat(g, foe)
	case .Attackers_Retreat:
		for i in f.who[:f.n] {retreat(g, i)}
	case .Exchange:
		// the attackers give up the least they can that is worth the defender, doubled if he was
		lose(g, foe)
		due := VALUE[g.p[foe].kind] * (f.river ? 2 : 1)
		best, least := 0, 1000
		all := 1 << uint(f.n) - 1
		for m in 1 ..= all {
			v := 0
			for i, k in f.who[:f.n] {if m & (1 << uint(k)) != 0 {v += VALUE[g.p[i].kind]}}
			if (v >= due || m == all) && v < least {best, least = m, v}
		}
		for i, k in f.who[:f.n] {if best & (1 << uint(k)) != 0 {lose(g, i)}}
	}
	for i, k in f.who[:f.n] {
		g.p[i].target = -1
		r.lost[k] = g.p[i].at < 0
	}
	r.lost[6] = g.p[foe].at < 0
	for s in 0 ..< 2 {if g.won < 0 && army(g, 1 - s) == 0 {g.won = s}}
	return
}

army :: proc(g: ^Game, side: int) -> (n: int) {
	for p in g.p[side * SIDE + 1:][:SIDE - 1] {n += p.at >= 0 ? 1 : 0}
	return
}

end_turn :: proc(g: ^Game) {
	g.turn = 1 - g.turn
	begin_turn(g)
	g.round += 1
}
