package connect_a_dot

// The computer. All levels close every box they can. EASY then draws nearly anywhere. MIDDLING never gives a box away
// while it can help it, and after that gives the cheapest. HARD also counts what the ends of the game are worth, and
// will leave the last two boxes of a row (or four of a ring) to make you open the next one.

closes :: proc(g: ^Game, l: Line) -> int {
	v := 0
	bs, on := beside(g, l)
	for b, i in bs {if on[i] && sides(g, b[0], b[1]) == 3 {v += worth(b[0], b[1])}}
	return v
}

is_safe :: proc(g: ^Game, l: Line) -> bool {
	bs, on := beside(g, l)
	for b, i in bs {if on[i] && sides(g, b[0], b[1]) >= 2 {return false}}
	return true
}

Lines :: struct {
	l: [2 * MAX * (MAX + 1)]Line,
	n: int,
}

gather :: proc(g: ^Game, want: proc(g: ^Game, l: Line) -> bool) -> (out: Lines) {
	for y in 0 ..= 2 * g.n {
		for x := 1 - y % 2; x <= 2 * g.n; x += 2 {
			l := Line{x, y}
			if !g.drawn[y][x] && want(g, l) {out.l[out.n] = l; out.n += 1}
		}
	}
	return
}

anywhere :: proc(g: ^Game, l: Line) -> bool {return true}

best_line :: proc(g: ^Game, level: Level) -> Line {
	open := gather(g, anywhere)
	if open.n == 0 {return NONE}
	safe := gather(g, is_safe)
	if level == .Hard && safe.n == 0 {
		if l := leave_some(g); l != NONE {return l}
	}
	best, at := 0, NONE
	for l in open.l[:open.n] {
		if v := closes(g, l); v > best {best, at = v, l}
	}
	if at != NONE {return at}
	if level == .Easy && rnd(g, 3) > 0 {return open.l[rnd(g, open.n)]}
	if safe.n > 0 {
		if level == .Hard && safe.n <= 16 {return look_ahead(g, &safe)}
		return safe.l[rnd(g, safe.n)]
	}
	// something must be given away
	r: Rows
	find_rows(g, &r)
	at = open.l[rnd(g, open.n)]
	best = 1 << 30
	for i in 0 ..< r.n {
		v := level == .Hard ? taken(&r, i) : r.row[i].worth
		if v < best {best, at = v, r.row[i].opening}
	}
	return at
}

// ---- rows: boxes with two sides drawn, joined through their open sides; once one is opened, all of it can be taken ----

Row :: struct {
	boxes, worth: int,
	ring:         bool,
	kept:         int, // what the last two boxes (of a ring, four) are worth, about
	opening:      Line,
}
Rows :: struct {
	row: [MAX * MAX]Row,
	n:   int,
}

find_rows :: proc(g: ^Game, r: ^Rows) {
	r.n = 0
	seen: [MAX][MAX]bool
	for y in 0 ..< g.n {
		for x in 0 ..< g.n {
			if seen[y][x] || sides(g, x, y) != 2 {continue}
			stack: [MAX * MAX][2]int
			row: Row
			top, ends, inner := 1, 0, NONE
			outer := NONE
			stack[0] = {x, y}
			seen[y][x] = true
			small, next := 1 << 20, 1 << 20
			for top > 0 {
				top -= 1
				b := stack[top]
				w := worth(b[0], b[1])
				row.boxes += 1
				row.worth += w
				if w < small {small, next = w, small} else if w < next {next = w}
				for l in around(b[0], b[1]) {
					if g.drawn[l.y][l.x] {continue}
					bs, on := beside(g, l)
					o := bs[0] == b ? 1 : 0
					if on[o] && sides(g, bs[o][0], bs[o][1]) == 2 {
						inner = l
						if !seen[bs[o][1]][bs[o][0]] {
							seen[bs[o][1]][bs[o][0]] = true
							stack[top] = bs[o]
							top += 1
						}
					} else {
						ends += 1
						outer = l
					}
				}
			}
			row.ring = ends == 0
			row.kept = row.ring ? row.worth * 4 / row.boxes : small + (next < 1 << 20 ? next : 0)
			// two boxes opened in the middle must both be taken
			row.opening = row.boxes == 2 && !row.ring || outer == NONE ? inner : outer
			r.row[r.n] = row
			r.n += 1
		}
	}
	for i in 1 ..< r.n {
		for j := i; j > 0 && r.row[j].worth < r.row[j - 1].worth; j -= 1 {r.row[j], r.row[j - 1] = r.row[j - 1], r.row[j]}
	}
}

// What the side that must NOT open is ahead by, if the rows are opened from the cheapest on; `skip` is gone already.
ahead :: proc(r: ^Rows, skip := -1) -> int {
	v := 0
	for i := r.n - 1; i >= 0; i -= 1 {
		if i == skip {continue}
		v = gain(r.row[i], v)
	}
	return v
}

gain :: proc(row: Row, rest: int) -> int {
	all := row.worth - rest
	if row.boxes < (row.ring ? 4 : 3) {return all}
	return max(all, row.worth - 2 * row.kept + rest)
}

taken :: proc(r: ^Rows, i: int) -> int {return gain(r.row[i], ahead(r, i))}

// A row being taken, down to its last two boxes (of a ring, two pairs): leave them, if the rest is worth more?
leave_some :: proc(g: ^Game) -> Line {
	three: [MAX * MAX][2]int
	n := 0
	for y in 0 ..< g.n {for x in 0 ..< g.n {if sides(g, x, y) == 3 {three[n] = {x, y}; n += 1}}}
	if n == 0 || n > 2 {return NONE}
	gap :: proc(g: ^Game, b: [2]int, from: Line) -> (Line, [2]int, bool) {
		for l in around(b[0], b[1]) {
			if g.drawn[l.y][l.x] || l == from {continue}
			bs, on := beside(g, l)
			o := bs[0] == b ? 1 : 0
			return l, bs[o], on[o]
		}
		return NONE, {}, false
	}
	a := three[0]
	l1, b, ok := gap(g, a, NONE)
	if !ok || sides(g, b[0], b[1]) != 2 {return NONE}
	l2, c, on := gap(g, b, l1)
	cost := worth(a[0], a[1]) + worth(b[0], b[1])
	at := l2
	if n == 1 {
		if on && sides(g, c[0], c[1]) >= 2 {return NONE} // the row goes on
	} else {
		// a ring's last four: three[0], b, c, three[1]
		if !on || sides(g, c[0], c[1]) != 2 {return NONE}
		_, d, last := gap(g, c, l2)
		if !last || d != three[1] {return NONE}
		cost += worth(c[0], c[1]) + worth(d[0], d[1])
	}
	// what would be left without these
	h := g^
	h.drawn[at.y][at.x] = true
	r: Rows
	find_rows(&h, &r)
	// the boxes left over are two pairs with three sides each, so they are in no row
	return ahead(&r) > cost ? at : NONE
}

// While a few lines are still safe, play the rest of them out by chance and see who has to open the first row.
look_ahead :: proc(g: ^Game, safe: ^Lines) -> Line {
	best, at := -1 << 30, safe.l[0]
	for l in safe.l[:safe.n] {
		v := 0
		for _ in 0 ..< 24 {
			h := g^
			h.rng = u64(rnd(g, 1 << 30)) * 2 + 1
			draw(&h, l)
			for {
				s := gather(&h, is_safe)
				if s.n == 0 {break}
				draw(&h, s.l[rnd(&h, s.n)])
			}
			r: Rows
			find_rows(&h, &r)
			v += h.turn == g.turn ? -ahead(&r) : ahead(&r)
		}
		if v > best {best, at = v, l}
	}
	return at
}
