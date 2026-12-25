package escape

// Escape: walk out of a maze seen from the inside. After "Escape" by Joel Mick, with the levels, the compass and the
// footsteps of "Interna-Maze" by Dennis Ward (both SoftSide, October 1980).
// From the listings: the maze is cut at random from a full grid, wandering on from the last cell and now and then
// jumping to another that is already cut; you watch it being made and see the way in, on the left, and the exit, on the
// right; then it is gone and you stand inside, facing east. A look at the map costs ten points, and a score of 1 to 100
// comes at the end. Ten levels.
// Changed: the score starts at 100 and loses a point for every step beyond the shortest way, where Escape took one for
// every step from 175. The levels are sizes of maze; level 8 is nearly the size of Escape's 21 by 13.

import "core:math"

MAX_W :: 25
MAX_H :: 13
CELLS :: MAX_W * MAX_H
LEVELS :: 10
LOOK :: 10 // points for a look at the map

Dir :: enum {East, South, West, North}
DX := [Dir]int{.East = 1, .South = 0, .West = -1, .North = 0}
DY := [Dir]int{.East = 0, .South = 1, .West = 0, .North = -1}

Cut :: struct {x, y: i8, d: Dir}

Game :: struct {
	seed:     u64,
	level:    int, // from 1
	w, h:     int,
	open:     [MAX_H][MAX_W]bit_set[Dir],
	cuts:     [CELLS]Cut, // in the order they were made
	ncuts:    int,
	from:     int, // the row of the way in
	exit:     int, // the row of the way out
	x, y:     int,
	dir:      Dir,
	been:     [MAX_H][MAX_W]bool,
	steps:    int,
	looks:    int,
	shortest: int, // steps to the exit from the start, with the one that leaves
	out:      bool,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.seed ~= g.seed << 13
	g.seed ~= g.seed >> 7
	g.seed ~= g.seed << 17
	return int(g.seed >> 33) % n
}

inside :: proc(g: ^Game, x, y: int) -> bool {return x >= 0 && y >= 0 && x < g.w && y < g.h}
back :: proc(d: Dir) -> Dir {return Dir((int(d) + 2) % 4)}
turned :: proc(d: Dir, by: int) -> Dir {return Dir((int(d) + by + 8) % 4)}

start :: proc(g: ^Game, level: int, seed: u64) {
	g^ = {seed = seed == 0 ? 21 : seed, level = clamp(level, 1, LEVELS)}
	g.w, g.h = 5 + 2 * g.level, 3 + g.level
	for _ in 0 ..< 4 {_ = rnd(g, 2)}
	seen: [MAX_H][MAX_W]bool
	x, y := rnd(g, g.w), rnd(g, g.h)
	seen[y][x] = true
	for g.ncuts < g.w * g.h - 1 {
		ways: [4]Dir
		n := 0
		for d in Dir {
			i, j := x + DX[d], y + DY[d]
			if inside(g, i, j) && !seen[j][i] {ways[n] = d; n += 1}
		}
		if n == 0 || (n < 3 && rnd(g, 15) < 2) { // go on from somewhere else that is already cut
			for {
				x, y = rnd(g, g.w), rnd(g, g.h)
				if seen[y][x] {break}
			}
			continue
		}
		d := ways[rnd(g, n)]
		g.cuts[g.ncuts] = {i8(x), i8(y), d}
		g.ncuts += 1
		g.open[y][x] += {d}
		x += DX[d]
		y += DY[d]
		g.open[y][x] += {back(d)}
		seen[y][x] = true
	}
	g.from, g.exit = rnd(g, g.h), rnd(g, g.h)
	g.x, g.y, g.dir = 0, g.from, .East
	g.been[g.y][g.x] = true
	g.shortest = way(g, 0, g.from) + 1
}

is_exit :: proc(g: ^Game, x, y: int, d: Dir) -> bool {return d == .East && x == g.w - 1 && y == g.exit}

// Steps from here to the cell with the exit.
way :: proc(g: ^Game, x, y: int) -> int {
	d := distances(g)
	return int(d[y][x])
}

// Steps from every cell to the cell with the exit; -1 where there is no way.
distances :: proc(g: ^Game) -> (dist: [MAX_H][MAX_W]i16) {
	for &row in dist {row = -1}
	queue: [CELLS][2]int
	head, tail := 0, 1
	queue[0] = {g.w - 1, g.exit}
	dist[g.exit][g.w - 1] = 0
	for head < tail {
		c := queue[head]
		head += 1
		for d in g.open[c.y][c.x] {
			i, j := c.x + DX[d], c.y + DY[d]
			if dist[j][i] < 0 {
				dist[j][i] = dist[c.y][c.x] + 1
				queue[tail] = {i, j}
				tail += 1
			}
		}
	}
	return
}

turn :: proc(g: ^Game, by: int) {if !g.out {g.dir = turned(g.dir, by)}}

forward :: proc(g: ^Game) -> bool {
	if g.out {return false}
	if is_exit(g, g.x, g.y, g.dir) {
		g.steps += 1
		g.x += 1
		g.out = true
		return true
	}
	if g.dir not_in g.open[g.y][g.x] {return false}
	g.x += DX[g.dir]
	g.y += DY[g.dir]
	g.been[g.y][g.x] = true
	g.steps += 1
	return true
}

look :: proc(g: ^Game) {if !g.out {g.looks += 1}}

score :: proc(g: ^Game) -> int {return clamp(100 + min(g.shortest - g.steps, 0) - LOOK * g.looks, 1, 100)}

Seen :: struct {
	dist:  f32, // along the ray
	along: f32, // where on the wall, 0 to 1
	side:  bool, // a wall that runs east and west
	exit:  bool,
}

// What a ray from inside the maze meets first. A cell is one across, and walls have no thickness.
cast_ray :: proc(g: ^Game, px, py, dx, dy: f32) -> (s: Seen) {
	x, y := int(math.floor(px)), int(math.floor(py))
	for _ in 0 ..< 64 {
		tx, ty: f32 = 1e9, 1e9
		if dx > 0 {tx = (f32(x + 1) - px) / dx} else if dx < 0 {tx = (f32(x) - px) / dx}
		if dy > 0 {ty = (f32(y + 1) - py) / dy} else if dy < 0 {ty = (f32(y) - py) / dy}
		d: Dir
		if tx < ty {
			d = dx > 0 ? .East : .West
			s = {dist = tx, along = py + dy * tx - f32(y)}
		} else {
			d = dy > 0 ? .South : .North
			s = {dist = ty, along = px + dx * ty - f32(x), side = true}
		}
		if !inside(g, x, y) {return}
		if is_exit(g, x, y, d) {s.exit = true; return}
		if d not_in g.open[y][x] {return}
		x += DX[d]
		y += DY[d]
	}
	return
}
