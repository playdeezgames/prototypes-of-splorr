package super_barricade

// Super Barricade. After "Super Barricade" by Paul Johnson (SoftSide, September 1980): two walls grow, a square at a
// time and turn about, until one of them runs into something; the other player scores.
// From the listing: the field of 67 by 33 squares inside its border, where the two begin, the eight directions, a wall
// that keeps going the way it last went, and the diagonal that is not solid: only the square ahead is looked at, so a
// diagonal move slips between two squares of a diagonal wall.
// Changed: a game is first to five (the listing plays on for ever). The round starts for both at the first turn of
// either, and who goes first changes from round to round. Turning straight back on yourself is ignored instead of
// fatal. A computer can play red, at three levels.

W :: 69
H :: 35
TO_WIN :: 5

DX := [8]int{0, 1, 1, 1, 0, -1, -1, -1} // north, then clockwise
DY := [8]int{-1, -1, 0, 1, 1, 1, 0, -1}

Level :: enum u8 {
	Easy,
	Fair,
	Hard,
}

Game :: struct {
	cells:   [H][W]u8, // 0 free, 1 blue, 2 red, 3 the border
	x, y:    [2]int,
	dir:     [2]int,
	want:    [2]int,
	first:   int,
	going:   bool,
	crashed: int, // who, or -1
	score:   [2]int,
	ticks:   int,
	level:   Level,
	rng:     u64,
}

roll :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 20) % u64(n))
}

start :: proc(g: ^Game, level: Level, seed: u64) {
	g^ = Game{level = level, rng = seed | 1}
	for _ in 0 ..< 5 {roll(g, 2)}
	g.first = 1
	round(g)
}

round :: proc(g: ^Game) {
	for y in 0 ..< H {for x in 0 ..< W {g.cells[y][x] = x == 0 || y == 0 || x == W - 1 || y == H - 1 ? 3 : 0}}
	g.x, g.y = {6, W - 8}, {3, H - 6}
	g.dir, g.want = {2, 6}, {2, 6}
	for p in 0 ..< 2 {g.cells[g.y[p]][g.x[p]] = u8(p + 1)}
	g.first = 1 - g.first
	g.going, g.crashed, g.ticks = false, -1, 0
}

steer :: proc(g: ^Game, p, d: int) {
	if g.crashed >= 0 {return}
	if g.going && d == (g.dir[p] + 4) % 8 {return}
	g.want[p] = d
	g.going = true
}

won :: proc(g: ^Game) -> int {
	for p in 0 ..< 2 {if g.score[p] >= TO_WIN {return p}}
	return -1
}

free :: proc(g: ^Game, x, y: int) -> bool {return g.cells[y][x] == 0}

// One square for each player.
tick :: proc(g: ^Game, computer := false) {
	if !g.going || g.crashed >= 0 {return}
	g.ticks += 1
	for i in 0 ..< 2 {
		p := (g.first + i) % 2
		if computer && p == 1 {g.want[1] = think(g, 1)}
		d := g.want[p]
		g.dir[p] = d
		x, y := g.x[p] + DX[d], g.y[p] + DY[d]
		if !free(g, x, y) {
			g.crashed = p
			g.score[1 - p] += 1
			return
		}
		g.x[p], g.y[p] = x, y
		g.cells[y][x] = u8(p + 1)
	}
}

// ---- the computer ----

@(private)
near: [H][W]i16
@(private)
queue: [W * H][2]i8

// How much more of the field p can get to first than the other can, with the other to move next.
@(private)
reach :: proc(g: ^Game, p: int) -> int #no_bounds_check {
	near = {}
	head, tail := 0, 0
	got: [2]int
	// the other moves first, so it goes into the queue first
	for i in 0 ..< 2 {
		q := i == 0 ? 1 - p : p
		queue[tail] = {i8(g.x[q]), i8(g.y[q])}
		near[g.y[q]][g.x[q]] = i16(q + 1)
		tail += 1
	}
	for head < tail {
		x, y := int(queue[head].x), int(queue[head].y)
		head += 1
		q := near[y][x]
		for d in 0 ..< 8 {
			nx, ny := x + DX[d], y + DY[d]
			if g.cells[ny][nx] != 0 || near[ny][nx] != 0 {continue}
			near[ny][nx] = q
			got[q - 1] += 1
			queue[tail] = {i8(nx), i8(ny)}
			tail += 1
		}
	}
	return got[p] - got[1 - p] + (got[p] == 0 ? -4000 : 0)
}

think :: proc(g: ^Game, p: int) -> int {
	run :: proc(g: ^Game, p, d: int) -> int {
		n := 0
		for x, y := g.x[p] + DX[d], g.y[p] + DY[d]; free(g, x, y); x, y = x + DX[d], y + DY[d] {n += 1}
		return n
	}
	back := (g.dir[p] + 4) % 8
	if g.level == .Easy {
		// looks along straight lines, and turns when it must or when it feels like it
		if run(g, p, g.dir[p]) > 2 && roll(g, 14) != 0 {return g.dir[p]}
		best, way := -1, g.dir[p]
		for d in 0 ..< 8 {
			if d == back {continue}
			if n := run(g, p, d) * 4 + roll(g, 30); run(g, p, d) > 0 && n > best {best, way = n, d}
		}
		return way
	}
	if g.level == .Fair && roll(g, 4) == 0 && run(g, p, g.dir[p]) > 1 {return g.dir[p]}
	best, way := min(int), g.dir[p]
	ox, oy := g.x[p], g.y[p]
	for i in 0 ..< 8 {
		d := (g.dir[p] + i) % 8
		x, y := ox + DX[d], oy + DY[d]
		if d == back || !free(g, x, y) {continue}
		g.cells[y][x] = u8(p + 1)
		g.x[p], g.y[p] = x, y
		v := 0
		if g.level == .Hard {
			// the worst that the other can do about it
			q := 1 - p
			v = max(int)
			qx, qy := g.x[q], g.y[q]
			for e in 0 ..< 8 {
				nx, ny := qx + DX[e], qy + DY[e]
				if !free(g, nx, ny) {continue}
				g.cells[ny][nx] = u8(q + 1)
				g.x[q], g.y[q] = nx, ny
				v = min(v, reach(g, p))
				g.cells[ny][nx] = 0
				if best > min(int) && v * 4 + 11 <= best {break} // cannot be the best any more
			}
			g.x[q], g.y[q] = qx, qy
			if v == max(int) {v = 9000}
		} else {v = reach(g, p) + roll(g, 160)} // a rough guess
		v *= 4
		if d == g.dir[p] {v += 3}
		// keep close to walls, so as not to waste the ground
		for e in 0 ..< 8 {if !free(g, x + DX[e], y + DY[e]) {v += 1}}
		g.cells[y][x] = 0
		g.x[p], g.y[p] = ox, oy
		if v > best {best, way = v, d}
	}
	return way
}
