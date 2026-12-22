package game

// Reflection, after Ted Lindstrom's listing (SoftSide, January 1980): balls hidden in an 8 by 8
// box, found by sending rays in from 32 ports. The rules are those of Eric Solomon's board game
// Black Box. Ports are numbered as lines 1380 to 1410 number them: 1 to 8 down the left side,
// 9 to 16 along the bottom, 17 to 24 up the right, 25 to 32 back along the top.
//
// As printed only the balls missed are counted at the end and any number of squares could be
// marked, so marking them all was free. Here there are only as many marks as balls.

SIZE :: 8
PORTS :: 32
MIN_BALLS :: 3
MAX_BALLS :: 5

Grid :: [SIZE + 2][SIZE + 2]bool // [x][y], 1 to 8 inside

Outcome :: enum {
	None,
	Hit,
	Reflected,
	Out,
}

Ray :: struct {
	outcome: Outcome,
	exit:    int, // the port it came out of (Out only)
}

Point :: struct {
	x, y: int,
}

Path :: struct {
	p: [80]Point,
	n: int,
}

Box :: struct {
	balls, marks: Grid,
	n:            int, // balls hidden
	rays:         [PORTS + 1]Ray, // by the port they went into
	pair:         [PORTS + 1]int, // which pair a port belongs to, from 1
	pairs:        int,
	score:        int,
	over:         bool,
	missed:       int,
}

port_at :: proc(port: int) -> (x, y, dx, dy: int) {
	switch {
	case port <= 8:
		return 0, port, 1, 0
	case port <= 16:
		return port - 8, 9, 0, -1
	case port <= 24:
		return 9, 25 - port, -1, 0
	}
	return 33 - port, 0, 0, 1
}

port_of :: proc(x, y: int) -> int {
	switch {
	case x == 0 && y >= 1 && y <= 8:
		return y
	case y == 9 && x >= 1 && x <= 8:
		return x + 8
	case x == 9 && y >= 1 && y <= 8:
		return 25 - y
	case y == 0 && x >= 1 && x <= 8:
		return 33 - x
	}
	return 0
}

// Lines 1430 to 1890. A ball dead ahead absorbs the ray; one ahead to a side turns it away.
trace :: proc(balls: ^Grid, port: int) -> (r: Ray, path: Path) {
	x, y, dx, dy := port_at(port)
	at :: proc(b: ^Grid, x, y: int) -> bool {return x >= 1 && x <= 8 && y >= 1 && y <= 8 && b[x][y]}
	add :: proc(p: ^Path, x, y: int) {
		if p.n < len(p.p) {p.p[p.n] = {x, y}; p.n += 1}
	}
	add(&path, x, y)
	for _ in 0 ..< 400 {
		if at(balls, x + dx, y + dy) {
			add(&path, x + dx, y + dy)
			return {.Hit, 0}, path
		}
		left := at(balls, x + dx + dy, y + dy - dx)
		right := at(balls, x + dx - dy, y + dy + dx)
		if left || right {
			if port_of(x, y) != 0 {return {.Reflected, 0}, path} // turned back at the door
			if right {dx, dy = dy, -dx} else {dx, dy = -dy, dx}
			continue
		}
		x += dx
		y += dy
		add(&path, x, y)
		if out := port_of(x, y); out != 0 {
			if out == port {return {.Reflected, 0}, path}
			return {.Out, out}, path
		}
	}
	return {.Reflected, 0}, path
}

next :: proc(rng: ^u64) -> u64 {
	rng^ ~= rng^ << 13
	rng^ ~= rng^ >> 7
	rng^ ~= rng^ << 17
	return rng^
}

start :: proc(b: ^Box, n: int, seed: u64) {
	b^ = {}
	b.n = clamp(n, MIN_BALLS, MAX_BALLS)
	rng := seed | 1
	for _ in 0 ..< 8 {next(&rng)}
	for left := b.n; left > 0; {
		x := int((next(&rng) >> 20) % SIZE) + 1
		y := int((next(&rng) >> 20) % SIZE) + 1
		if b.balls[x][y] {continue}
		b.balls[x][y] = true
		left -= 1
	}
}

used :: proc(b: ^Box, port: int) -> bool {return b.rays[port].outcome != .None}

// Sends a ray in. A port already used, either way, has nothing more to tell and is refused.
send :: proc(b: ^Box, port: int) -> Ray {
	if b.over || port < 1 || port > PORTS || used(b, port) {return {}}
	r, _ := trace(&b.balls, port)
	b.rays[port] = r
	b.score += 1
	if r.outcome == .Out {
		b.score += 1
		b.pairs += 1
		b.pair[port] = b.pairs
		b.pair[r.exit] = b.pairs
		b.rays[r.exit] = {.Out, port} // a ray runs the same both ways
	}
	return r
}

count :: proc(g: ^Grid) -> int {
	n := 0
	for x in 1 ..= SIZE {for y in 1 ..= SIZE {if g[x][y] {n += 1}}}
	return n
}

mark :: proc(b: ^Box, x, y: int) -> bool {
	if b.over || x < 1 || x > SIZE || y < 1 || y > SIZE {return false}
	if !b.marks[x][y] && count(&b.marks) >= b.n {return false}
	b.marks[x][y] = !b.marks[x][y]
	return true
}

// Would the marked balls have done all that has been seen?
fits :: proc(b: ^Box) -> bool {
	for p in 1 ..= PORTS {
		if !used(b, p) {continue}
		r, _ := trace(&b.marks, p)
		if r != b.rays[p] {return false}
	}
	return true
}

// Five points for each ball missed. Every ball must be marked first.
finish :: proc(b: ^Box) -> bool {
	if b.over || count(&b.marks) != b.n {return false}
	for x in 1 ..= SIZE {
		for y in 1 ..= SIZE {
			if b.balls[x][y] && !b.marks[x][y] {b.missed += 1}
		}
	}
	b.score += b.missed * 5
	b.over = true
	return true
}
