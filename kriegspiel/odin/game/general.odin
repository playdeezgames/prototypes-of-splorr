package kriegspiel

// The computer's general. It moves one piece at a time: every place every piece could go is tried, the board that
// makes is weighed, and the best move of all is made, until none makes things better.

Level :: enum u8 {Cadet, Captain, General}

// What an attack at these odds is worth to the attackers, whose pieces are worth `own` and the defender `foe`.
worth :: proc(column: int, own, foe: f32) -> f32 {
	n := chances(column)
	return (f32(n[0]) * -0.25 - f32(n[1]) * own + f32(n[2]) * (foe - min(own, foe)) + f32(n[3]) * foe + f32(n[4]) * 0.45) / 6
}

PRICE := [Kind]f32{.Capital = 0, .Engineer = 1.1, .Tank = 2.2, .Infantry = 1}

Eye :: struct {
	level: Level,
	help:  [2 * SIDE]f32, // value of ours that have not moved and could still join an attack on each of theirs
}

column_of :: proc(sum, defense: int) -> int {
	a := sum + sum / 2
	if a >= defense {return min(a / max(defense, 1) + 5, 12)}
	return max(7 - defense / max(a, 1), 0)
}

weigh :: proc(g: ^Game, side: int, e: ^Eye) -> (v: f32) {
	us, them := side * SIDE, (1 - side) * SIDE
	home, goal := g.p[us].at, g.p[them].at
	// attacks
	for k in 1 ..< SIDE {
		foe := them + k
		if g.p[foe].at < 0 {continue}
		f := fight_with(g, foe)
		if f.n == 0 {continue}
		own, sum: f32
		n := 0
		for i in f.who[:f.n] {
			own += PRICE[g.p[i].kind]
			n += VALUE[g.p[i].kind]
		}
		sum = worth(f.column, own, PRICE[g.p[foe].kind])
		if e.level == .General && e.help[foe] > 0 {
			// friends may still come
			more := int(min(e.help[foe], 3))
			c := column_of(n + more, f.defense)
			sum = max(sum, sum * 0.3 + worth(c, own + f32(more), PRICE[g.p[foe].kind]) * 0.7)
		}
		v += sum * 1.6
		// a defender of the goal is worth more dead
		if distance(g.p[foe].at, goal) <= 2 {v += sum * 0.6}
	}
	// where we stand
	push := 1 + min(f32(g.round) / 40, 2) // the longer it lasts, the bolder
	for k in 1 ..< SIDE {
		p := g.p[us + k]
		if p.at < 0 {continue}
		d := distance(p.at, goal)
		v -= push * f32(d) * (p.kind == .Tank ? 0.09 : p.kind == .Infantry ? 0.06 : 0.02)
		if d <= 2 {v += 0.25}
	}
	if e.level == .Cadet {return}
	// what they could do next: hit our pieces, or walk into the capital
	for k in 1 ..< SIDE {
		p := g.p[us + k]
		if p.at < 0 {continue}
		hits, friends := 0, 0
		for q in g.p[them + 1:][:SIDE - 1] {if q.at >= 0 && distance(q.at, p.at) <= MOVES[q.kind] {hits += VALUE[q.kind]}}
		if hits == 0 {continue}
		for q, j in g.p[us + 1:][:SIDE - 1] {if j + 1 != k && q.at >= 0 && distance(q.at, p.at) <= 1 {friends += VALUE[q.kind]}}
		w := worth(column_of(min(hits, 4), VALUE[p.kind] + min(friends, 3)), 2, PRICE[p.kind])
		v -= max(w, 0) * (e.level == .General ? 0.3 : 0.2)
	}
	threat, guards := 100, 0
	for q in g.p[them + 1:][:SIDE - 1] {if q.at >= 0 {threat = min(threat, distance(q.at, home))}}
	for q in g.p[us + 1:][:SIDE - 1] {if q.at >= 0 && distance(q.at, home) <= 2 {guards += VALUE[q.kind]}}
	want := threat <= 5 ? 5 : threat <= 8 ? 3 : 2
	v -= f32(max(want - guards, 0)) * (threat <= 8 ? 0.7 : 0.3)
	return
}

// Whether any of theirs could be in our capital on their next turn.
open_gate :: proc(g: ^Game, side: int) -> bool {
	home := g.p[side * SIDE].at
	for k in 1 ..< SIDE {
		i := (1 - side) * SIDE + k
		if g.p[i].at < 0 || distance(g.p[i].at, home) > MOVES[g.p[i].kind] {continue}
		r := reach(g, i)
		if r.left[home] >= 0 {return true}
	}
	return false
}

// Makes the next move of the side whose turn it is; false when it has made all it wants to.
advise :: proc(g: ^Game, level: Level) -> (piece, to: int, ok: bool) {
	side := g.turn
	us, them := side * SIDE, (1 - side) * SIDE
	e := Eye{level = level}
	places: [SIDE]Reach
	for k in 1 ..< SIDE {
		p := g.p[us + k]
		if p.at < 0 || p.moved {continue}
		places[k] = reach(g, us + k)
		if places[k].left[g.p[them].at] >= 0 {return us + k, g.p[them].at, true}
		for j in 1 ..< SIDE {
			q := g.p[them + j]
			if q.at < 0 {continue}
			for d in 0 ..< 6 {
				if n := next(q.at, d); n >= 0 && g.hill[n] == 0 && places[k].left[n] >= 0 {
					e.help[them + j] += f32(VALUE[p.kind]) * 0.6
					break
				}
			}
		}
	}
	open := level != .Cadet && open_gate(g, side)
	base := weigh(g, side, &e) - (open ? 40 : 0)
	best := base + 0.02
	for k in 1 ..< SIDE {
		i := us + k
		p := g.p[i]
		if p.at < 0 || p.moved {continue}
		for c in 0 ..< CELLS {
			if places[k].left[c] < 0 || c == p.at {continue}
			h := g^
			move(&h, i, c)
			v := weigh(&h, side, &e)
			if g.hill[c] > 0 {v += 0.1}
			if level != .General {v += f32(rnd(&g.rng, 100)) * (level == .Cadet ? 0.015 : 0.009)}
			if v <= best {continue}
			if level != .Cadet && (open || distance(p.at, g.p[us].at) <= 4) && open_gate(&h, side) {v -= 40}
			if v > best {best, piece, to, ok = v, i, c, true}
		}
	}
	return
}

// Pieces that stood next to an enemy all along may attack too, when it helps.
join_in :: proc(g: ^Game, level: Level) {
	side := g.turn
	e := Eye{level = .Cadet}
	for k in 1 ..< SIDE {
		i := side * SIDE + k
		if g.p[i].at < 0 {continue}
		keep := g.p[i].target
		best := weigh(g, side, &e)
		for d in 0 ..< 6 {
			n := next(g.p[i].at, d)
			if n < 0 || g.who[n] < 0 || !can_attack(g, i, int(g.who[n])) {continue}
			old := g.p[i].target
			g.p[i].target = int(g.who[n])
			if v := weigh(g, side, &e); v > best + 0.01 {best, keep = v, g.p[i].target}
			g.p[i].target = old
		}
		g.p[i].target = keep
	}
}
