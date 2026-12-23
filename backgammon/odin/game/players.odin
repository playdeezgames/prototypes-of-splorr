package game

// Who the computer is. Adams scores a position with the listing's own weights (line 35) and rules
// (lines 5050 and 8000 to 8096). Learner is Adams with a wandering mind. Sharp is new: it counts the
// rolls that would hit it, builds points and primes, and wins its races.

Level :: enum {
	Learner,
	Adams,
	Sharp,
}

choose :: proc(before: ^Board, s: int, a, c: int, level: Level, rng: ^u64, out: []Turn) -> Turn {
	n := turns(before, s, a, c, out)
	best := out[0]
	top := min(f32)
	for i in 0 ..< n {
		v: f32
		switch level {
		case .Learner:
			v = adams(before, &out[i].board, s) + f32(next(rng) % 3600) / 100
		case .Adams:
			v = adams(before, &out[i].board, s)
		case .Sharp:
			v = sharp(&out[i].board, s)
		}
		if v > top {top = v; best = out[i]}
	}
	return best
}

adams :: proc(before, b: ^Board, s: int) -> (v: f32) {
	VH, VT, VP, VM, VL, VF, VA: f32 = 11, 5, -7, 5, -2, 10, -1
	me, you := &b[s], &b[1 - s]
	// men hit on the way: worth more low down, where they lose the most
	for p in 1 ..= 24 {
		if before[1 - s][25 - p] == 1 && you[25 - p] == 0 && you[BAR] > before[1 - s][BAR] {
			v += VT
			if p < 11 {v += VT}
		}
	}
	v += VF * f32(me[OFF] - before[s][OFF])
	if all_home(b, s) {v += VM} else {
		for p in 1 ..= 6 {v += f32(me[p]) * VL}
	}
	first := 0 // the enemy man with the furthest to go
	if you[BAR] == 0 {
		for p := 24; p > 0; p -= 1 {if you[25 - p] > 0 {first = p; break}}
		past := true
		for p in 0 ..< first {if me[p] > 0 {past = false; break}}
		if past {return v + VH}
	} else {first = 26}
	for p in 1 ..= 24 {
		if me[p] != 1 {continue}
		if p < 7 {v += VP - VL; continue}
		v += p > first ? VA : VP
		if p > 18 {v -= 2 * f32(you[BAR])}
	}
	if you[BAR] > 0 {
		m := 0
		for p in 19 ..= 24 {if me[p] > 1 {m += 1}}
		v += m == 6 ? 35 : (f32(m) * 3 - 1) / 2
	}
	return
}

// How many of the thirty-six rolls hit a lone man at place p.
shots :: proc(b: ^Board, s, p: int) -> (n: int) {
	e := 1 - s
	q := 25 - p // the same place as the enemy counts it
	open :: proc(b: ^Board, s, at: int) -> bool {return at >= 1 && at <= 24 && b[s][25 - at] < 2}
	for a in 1 ..= 6 {
		for c in a ..= 6 {
			hit := false
			for from in 0 ..< q {
				if b[e][from] == 0 {continue}
				if b[e][BAR] > 0 && from != BAR && !(b[e][BAR] == 1) {break}
				gap := q - from
				held := b[e][BAR] > 0 && from != BAR // one die is spent coming in
				if a == c {
					if gap % a != 0 || gap / a > (held ? 3 : 4) {continue}
					if held && !open(b, s, a) {continue}
					clear_way := true
					for k in 1 ..< gap / a {if !open(b, s, from + a * k) {clear_way = false}}
					hit = hit || clear_way
				} else if held {
					hit = hit || gap == a && open(b, s, c) || gap == c && open(b, s, a)
				} else {
					hit = hit || gap == a || gap == c || gap == a + c && (open(b, s, from + a) || open(b, s, from + c))
				}
				if hit {break}
			}
			if hit {n += a == c ? 1 : 2}
		}
	}
	return
}

sharp :: proc(b: ^Board, s: int) -> (v: f32) {
	me, you := &b[s], &b[1 - s]
	mine, yours := f32(pips(b, s)), f32(pips(b, 1 - s))
	last, first := 25, 0 // my hindmost man, and theirs in my counting
	for p in 0 ..= 24 {if me[p] > 0 {last = p; break}}
	for p in 0 ..= 24 {if you[p] > 0 {first = 25 - p; break}}
	v = f32(me[OFF]) * 4
	if last > first { // a race
		v -= mine
		for p in 19 ..= 24 {if me[p] > 3 {v -= f32(me[p] - 3) * f32(p - 18) * 0.5}}
		if !all_home(b, s) {for p in 19 ..= 24 {v += f32(me[p]) * 0.6}}
		return
	}
	v += (yours - mine) * 0.35
	WORTH := [25]f32{0, 1, 1.5, 3, 5, 6, 3, 2, 1.5, 1.5, 2, 2, 2.5, 1.5, 2.5, 3.5, 4.5, 6, 8, 6, 9, 9, 6, 3.5, 2}
	home, strong := 0, 0
	for p in 1 ..= 6 {if you[p + 18] > 1 {strong += 1}} // points that shut me out
	run, longest := 0, 0
	for p in 1 ..= 24 {
		if me[p] > 1 {
			v += WORTH[p]
			if p > 18 {home += 1}
			run += 1
			// a prime counts for what it is in front of
			if p < first {longest = max(longest, run)}
			if me[p] > 3 {v -= f32(me[p] - 3) * 1.2}
			continue
		}
		run = 0
		if me[p] == 1 {
			risk := f32(shots(b, s, p)) / 36
			v -= risk * (f32(p) * 0.45 + 3 + f32(strong) * 2.2)
			if p > 18 {v -= 0.5}
		}
	}
	if longest >= 3 {v += f32(longest * longest) * 0.7}
	v += f32(you[BAR]) * (7 + f32(home * home) * 0.7)
	v -= f32(me[BAR]) * (7 + f32(strong * strong) * 0.7)
	for p in 1 ..= 3 {v -= f32(me[p]) * 0.6 * f32(strong)}
	return
}
