package strike

// The computer general. It knows only what a player in its chair would: where the enemy stands, which pieces
// have moved, and those met in a fight. The Private forgets even that, and the Captain forgets after a while.

WORTH := [Kind]f32{.None = 0, .Marshal = 60, .General = 46, .Colonel = 33, .Major = 24, .Captain = 17, .Lieutenant = 12, .Sergeant = 9, .Miner = 14, .Scout = 5, .Spy = 18, .Flag = 500, .Bomb = 9}

Odds :: [Kind]f32

knows :: proc(g: ^Game, level: Level, p: Piece) -> bool {
	switch level {
	case .Private:
		return p.seen && g.turns - p.seen_at < 4
	case .Captain:
		return p.seen && g.turns - p.seen_at < 40
	case .Marshal:
		return p.seen
	}
	return false
}

// What an enemy piece may be, given what is left.
guess :: proc(g: ^Game, level: Level, c: int, left: ^[Kind]int) -> (o: Odds) {
	p := g.at[c]
	if knows(g, level, p) {o[p.kind] = 1; return}
	row := p.side == 0 ? N - 1 - c / N : c / N
	sum: f32
	for k in Kind.Marshal ..= Kind.Bomb {
		w := f32(left[k])
		if !mobile(k) {
			if p.moved {w = 0}
			if level != .Private {
				if k == .Flag {w *= row == 0 ? 3 : row == 1 ? 0.5 : 0.05} else {w *= row < 2 ? 1.6 : 0.7}
				if level == .Marshal && g.turns > 60 {w *= 1.5}
			}
		}
		o[k] = w
		sum += w
	}
	if sum <= 0 {o[.Scout] = 1; return}
	for &w in o {w /= sum}
	return
}

think :: proc(g: ^Game, level: Level) -> (from, to: int) {
	side := g.turn
	left := ARMY
	for k in Kind {left[k] -= g.lost[1 - side][k]}
	foes: [40]int
	n := 0
	for c in 0 ..< N * N {
		p := g.at[c]
		if p.kind == .None || int(p.side) == side {continue}
		foes[n] = c
		n += 1
		if knows(g, level, p) {left[p.kind] -= 1}
	}
	odds: [40]Odds
	index: [N * N]int
	gain: [40][Kind]f32 // what a kind of ours may expect from striking there
	win: [40][Kind]f32
	threat: [40][Kind]f32 // what it stands to lose if struck from there
	reach: [40][N * N]i8
	for i in 0 ..< n {
		c := foes[i]
		index[c] = i
		odds[i] = guess(g, level, c, &left)
		known := knows(g, level, g.at[c])
		for k in Kind.Marshal ..= Kind.Spy {
			e, w, t: f32
			for f in Kind.Marshal ..= Kind.Bomb {
				o := odds[i][f]
				if o == 0 {continue}
				switch outcome(k, f) {
				case 1:
					e += o * WORTH[f]; w += o
				case 0:
					e += o * (WORTH[f] - WORTH[k])
				case -1:
					e -= o * WORTH[k]
				}
				if mobile(f) {
					r := outcome(f, k)
					if r > 0 {t += o * WORTH[k]} else if r == 0 {t += o * max(WORTH[k] - WORTH[f], 0)} else {t -= o * WORTH[f] * 0.15}
				}
			}
			if !known {e += 4; t *= 0.5} // to know is worth something
			gain[i][k], win[i][k], threat[i][k] = e, w, max(t, 0)
		}
		spread(g, c, &reach[i])
	}
	best: f32 = -1e9
	noise: int = level == .Private ? 160 : level == .Captain ? 40 : 14
	for c in 0 ..< N * N {
		p := g.at[c]
		if int(p.side) != side || !mobile(p.kind) {continue}
		here := pull(&gain, &reach, n, p.kind, c)
		afraid := level == .Private ? 0 : fear(g, side, &index, &threat, p, c, -1)
		for d in 0 ..< 4 {
			t, ok := next(c, d)
			if !ok || !legal(g, side, c, t) {continue}
			v: f32
			if g.at[t].kind != .None {
				i := index[t]
				v = gain[i][p.kind] + afraid * 0.9
				if !p.seen {v -= WORTH[p.kind] * 0.08}
				if level != .Private {v -= win[i][p.kind] * fear(g, side, &index, &threat, p, t, t) * 0.7}
			} else {
				v = pull(&gain, &reach, n, p.kind, t) - here + afraid * 0.9
				if level != .Private {v -= fear(g, side, &index, &threat, p, t, -1)}
				for b, i in g.trail[side] {if b == t {v -= 3 - f32(i) * 0.3}}
				if !p.moved {v -= 0.4}
			}
			v += f32(random(g, noise)) * 0.05
			if v > best {best, from, to = v, c, t}
		}
	}
	return
}

// Steps from a square over empty ones.
spread :: proc(g: ^Game, c: int, far: ^[N * N]i8) {
	for &f in far {f = -1}
	queue: [N * N]int
	queue[0] = c
	far[c] = 0
	tail := 1
	for head := 0; head < tail; head += 1 {
		at := queue[head]
		if at != c && g.at[at].kind != .None {continue}
		for d in 0 ..< 4 {
			t, ok := next(at, d)
			if ok && far[t] < 0 {far[t] = far[at] + 1; queue[tail] = t; tail += 1}
		}
	}
}

pull :: proc(gain: ^[40][Kind]f32, reach: ^[40][N * N]i8, n: int, k: Kind, c: int) -> (best: f32) {
	for i in 0 ..< n {
		if gain[i][k] <= 0 || reach[i][c] < 0 {continue}
		v := gain[i][k]
		for _ in 0 ..< reach[i][c] {v *= 0.88}
		best = max(best, v)
	}
	return
}

fear :: proc(g: ^Game, side: int, index: ^[N * N]int, threat: ^[40][Kind]f32, p: Piece, c, but: int) -> (worst: f32) {
	for d in 0 ..< 4 {
		t, ok := next(c, d)
		if !ok || t == but || g.at[t].kind == .None || int(g.at[t].side) == side {continue}
		worst = max(worst, threat[index[t]][p.kind])
	}
	return p.seen ? worst : worst * 0.6
}
