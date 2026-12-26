package ring_road

// Ring Road, after "Collision" by Mark Pelczarski (SoftSide, November 1980), itself after the arcade's "Head On".
// Five rings of road, one inside another, with a gap in the middle of each side where a car may change rings.
// Yours goes round against the clock and picks up mines; the other car goes round with it, and wants to meet you.
// Pure rules: no drawing, no clock but tick(), which is half the time a car takes to go one place.

W :: 23
H :: 13
CX :: 11
CY :: 6
RINGS :: 5
CARS :: 3
RACK :: 200

Dir :: enum u8 {Right, Down, Left, Up}
DX := [Dir]int{.Right = 1, .Down = 0, .Left = -1, .Up = 0}
DY := [Dir]int{.Right = 0, .Down = 1, .Left = 0, .Up = -1}

Car :: struct {
	x, y:   int,
	fx, fy: int, // where it came from
	dir:    Dir,
	ring:   int, // 1 the inmost, 5 the outmost
	drops:  bool, // leaving bonus mines behind
}

Game :: struct {
	mines:   [H][W]u8, // 0 none, 1 a mine, 2 a bonus mine
	left:    int,
	you:     Car,
	them:    [2]Car,
	n_them:  int,
	fast:    bool, // wanted: double speed
	turn:    int, // wanted: rings out (+) or in (-) at a gap
	turned:  bool, // you changed rings in this tick
	got:     int, // points in this tick
	half:    int,
	score:   int,
	rack:    int, // 1 the first
	cars:    int,
	crashed: bool,
	cleared: bool,
	rng:     u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n)) // int is 32 bits in wasm
}

start :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed * 0x9E3779B97F4A7C15 | 1, cars = CARS}
	new_rack(g)
}

new_rack :: proc(g: ^Game) {
	g.rack += 1
	g.mines = {}
	for y in 0 ..< 5 {for x in 0 ..< 10 {
		g.mines[y][x], g.mines[y][W - 1 - x] = 1, 1
		g.mines[H - 1 - y][x], g.mines[H - 1 - y][W - 1 - x] = 1, 1
	}}
	g.left = RACK
	line_up(g)
}

line_up :: proc(g: ^Game) {
	g.you = {12, 12, 12, 12, .Right, 5, false}
	g.them = {{10, 12, 10, 12, .Left, 5, false}, {10, 0, 10, 0, .Right, 5, false}}
	g.n_them = g.rack > 2 ? 2 : 1
	g.half, g.turn, g.fast = 0, 0, false
	g.crashed, g.cleared = false, false
}

// After a crash or a cleared rack, once the page has shown it.
go_on :: proc(g: ^Game) {
	switch {
	case g.cleared:
		new_rack(g)
	case g.crashed && g.cars > 0:
		line_up(g)
	}
}

over :: proc(g: ^Game) -> bool {return g.crashed && g.cars == 0}

// In the gap in the middle of a side; the last place of it is too late to turn.
in_gap :: proc(c: Car) -> bool {
	dx, dy := c.x - CX, c.y - CY
	if abs(dx) <= 1 {return DX[c.dir] != 0 && dx * DX[c.dir] < 1}
	if abs(dy) <= 1 {return DY[c.dir] != 0 && dy * DY[c.dir] < 1}
	return false
}

// Rings out if this way on the screen is out from the side the car is on: 1, -1, or 0 if it is along the road.
outward :: proc(c: Car, way: Dir) -> int {
	if DX[c.dir] != 0 {return DY[way] * (c.y > CY ? 1 : -1)}
	return DX[way] * (c.x > CX ? 1 : -1)
}

shift :: proc(c: ^Car, z: int) -> bool {
	if z == 0 || c.ring + z < 1 || c.ring + z > RINGS {return false}
	if DX[c.dir] != 0 {c.y += c.y > CY ? z : -z} else {c.x += c.x > CX ? z : -z}
	c.ring += z
	return true
}

move :: proc(c: ^Car, corner: int) {
	if abs(c.x - CX) == c.ring + 6 && abs(c.y - CY) == c.ring + 1 {c.dir = Dir((int(c.dir) + corner) % 4)}
	c.x += DX[c.dir]
	c.y += DY[c.dir]
}

met :: proc(g: ^Game) -> bool {
	for i in 0 ..< g.n_them {if g.them[i].x == g.you.x && g.them[i].y == g.you.y {return true}}
	return false
}

tick :: proc(g: ^Game) {
	g.got, g.turned = 0, false
	if g.crashed || g.cleared {return}
	whole := g.half % 2 == 0
	g.half += 1
	if whole || g.fast {
		c := &g.you
		c.fx, c.fy = c.x, c.y
		if in_gap(c^) {g.turned = shift(c, g.turn)}
		move(c, 3)
		if met(g) {
			crash(g)
			return
		}
		if m := g.mines[c.y][c.x]; m > 0 {
			g.got = m == 1 ? 1 : 5
			g.score += g.got
			g.mines[c.y][c.x] = 0
			g.left -= 1
			if g.left == 0 {
				g.cleared = true
				return
			}
		}
	}
	if !whole {return}
	for &c in g.them[:g.n_them] {
		c.fx, c.fy = c.x, c.y
		if c.x == CX || c.y == CY {
			c.drops = rnd(g, 100) < 5
			d := g.you.ring - c.ring
			shift(&c, d > 0 ? 1 : d < 0 ? -1 : 0)
		}
		move(&c, 1)
		if met(g) {
			crash(g)
			return
		}
		// bonus mines go only where mines go, not in the gaps
		if c.drops && abs(c.x - CX) > 1 && abs(c.y - CY) > 1 {
			if g.mines[c.y][c.x] == 0 {g.left += 1}
			g.mines[c.y][c.x] = 2
		}
	}
}

crash :: proc(g: ^Game) {
	g.crashed = true
	g.cars -= 1
}
