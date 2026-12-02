package entrapment

// Entrapment. After "Entrapment" by Robert C. Hall, III (SoftSide, June 1979). From the listing:
// the screen is the TRS-80's 128 by 48 graphics grid with a border lit along rows 4 and 47 and
// columns 0, 1, 126 and 127. The left player starts at (10,10) and the right at (120,40), both
// standing still until they press a direction (W up, Z down, A left, S right; P, period, L and
// semicolon on the right). Every pass of the loop each moving player steps one cell and lights
// it; stepping onto a lit cell (the border, either line, even your own by reversing) loses the
// round, and the other player's win count goes up. Then a fresh board.
// Readings: both players crashing on the same step, or stepping onto the same cell together, is
// a draw (the listing moves the left player first, so it gave those to the right); the start
// cells are lit (the listing leaves them dark).
// New here: the article's house rule as an option (a player still sitting when the other has
// moved halfway across the screen loses), and two computer opponents: Rookie, who only looks one
// step ahead, and Ace, who counts the cells it can reach before you can.
// Pure rules: no platform imports.

W :: 128
H :: 48
TOP :: 4 // the border row under the score line
HALFWAY :: 59 // steps, the article's "halfway across the screen" (from x 10 or 120 to 64ish)

Dir :: enum u8 {
	None,
	Up,
	Down,
	Left,
	Right,
}

DX := [Dir]int {
	.None  = 0,
	.Up    = 0,
	.Down  = 0,
	.Left  = -1,
	.Right = 1,
}
DY := [Dir]int {
	.None  = 0,
	.Up    = -1,
	.Down  = 1,
	.Left  = 0,
	.Right = 0,
}

Kind :: enum {
	Two_Players,
	Rookie,
	Ace,
}

Outcome :: enum {
	Playing,
	Left_Wins,
	Right_Wins,
	Draw,
}

Player :: struct {
	x, y:  int,
	dir:   Dir,
	steps: int,
	crashed: bool,
}

Game :: struct {
	kind:     Kind,
	lit:      [H][W]u8, // 0 dark, 1 border, 2 left's line, 3 right's line
	p:        [2]Player,
	outcome:  Outcome,
	wins:     [2]int,
	draws:    int,
	sit_rule: bool, // the article's house rule
	sat_out:  int, // -1, or the player who lost by sitting still
	rng:      u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rand_int :: proc(g: ^Game, n: int) -> int {
	return min(n - 1, int(next_random(g) * f32(n)))
}

init :: proc(g: ^Game, kind: Kind, seed: u64, sit_rule := false) {
	g^ = {}
	g.kind = kind
	g.rng = seed | 1
	g.sit_rule = sit_rule
	for _ in 0 ..< 4 {next_random(g)}
	new_round(g)
}

// Lines 20 to 45: the border and the two starting points.
new_round :: proc(g: ^Game) {
	g.lit = {}
	for x in 0 ..< W {
		g.lit[TOP][x] = 1
		g.lit[H - 1][x] = 1
	}
	for y in TOP + 1 ..< H - 1 {
		g.lit[y][0] = 1
		g.lit[y][1] = 1
		g.lit[y][W - 2] = 1
		g.lit[y][W - 1] = 1
	}
	g.p[0] = {x = 10, y = 10}
	g.p[1] = {x = 120, y = 40}
	g.lit[10][10] = 2
	g.lit[40][120] = 3
	g.outcome = .Playing
	g.sat_out = -1
}

is_lit :: proc(g: ^Game, x, y: int) -> bool {
	if x < 0 || x >= W || y < 0 || y >= H {return true}
	return g.lit[y][x] != 0
}

// A key press: the listing sets the new direction, even straight back into your own line.
steer :: proc(g: ^Game, who: int, d: Dir) {
	if g.outcome != .Playing || d == .None {return}
	g.p[who].dir = d
}

is_computer :: proc(g: ^Game, who: int) -> bool {
	return who == 1 && g.kind != .Two_Players
}

// One pass of the loop (lines 500 to 640): both moving players step.
tick :: proc(g: ^Game) {
	if g.outcome != .Playing {return}
	if g.kind != .Two_Players && g.p[0].dir != .None {
		// the computer waits, as a person would, until the left player has set off
		steer(g, 1, computer_dir(g))
	}
	nx, ny: [2]int
	moving: [2]bool
	for i in 0 ..< 2 {
		pl := &g.p[i]
		if pl.dir == .None {continue}
		moving[i] = true
		nx[i] = pl.x + DX[pl.dir]
		ny[i] = pl.y + DY[pl.dir]
		pl.crashed = is_lit(g, nx[i], ny[i])
	}
	if moving[0] && moving[1] && nx[0] == nx[1] && ny[0] == ny[1] {
		g.p[0].crashed = true
		g.p[1].crashed = true
	}
	for i in 0 ..< 2 {
		if !moving[i] || g.p[i].crashed {continue}
		g.p[i].x = nx[i]
		g.p[i].y = ny[i]
		g.p[i].steps += 1
		g.lit[ny[i]][nx[i]] = u8(2 + i)
	}
	c0 := moving[0] && g.p[0].crashed
	c1 := moving[1] && g.p[1].crashed
	if g.sit_rule && !c0 && !c1 {
		for i in 0 ..< 2 {
			if g.p[i].dir == .None && g.p[1 - i].steps >= HALFWAY {
				g.sat_out = i
				if i == 0 {c0 = true} else {c1 = true}
			}
		}
	}
	switch {
	case c0 && c1:
		g.outcome = .Draw
		g.draws += 1
	case c0:
		g.outcome = .Right_Wins
		g.wins[1] += 1
	case c1:
		g.outcome = .Left_Wins
		g.wins[0] += 1
	}
}

// ---- the computer (right player) ----

OPPOSITE := [Dir]Dir {
	.None  = .None,
	.Up    = .Down,
	.Down  = .Up,
	.Left  = .Right,
	.Right = .Left,
}

// Scratch for territory(), kept off the stack.
dist: [2][H][W]i16
queue: [W * H][2]i16

bfs :: proc(g: ^Game, which, x, y: int, block_x, block_y: int) {
	for row in 0 ..< H {for col in 0 ..< W {dist[which][row][col] = -1}}
	dist[which][y][x] = 0
	if block_x >= 0 {dist[which][block_y][block_x] = -2}
	head, tail := 0, 1
	queue[0] = {i16(x), i16(y)}
	for head < tail {
		cx, cy := int(queue[head][0]), int(queue[head][1])
		head += 1
		for d in Dir.Up ..= Dir.Right {
			ax, ay := cx + DX[d], cy + DY[d]
			if is_lit(g, ax, ay) || dist[which][ay][ax] != -1 {continue}
			dist[which][ay][ax] = dist[which][cy][cx] + 1
			queue[tail] = {i16(ax), i16(ay)}
			tail += 1
		}
	}
}

// My cells less the foe's, when I step to (mx, my) and the foe stands at (fx, fy).
territory :: proc(g: ^Game, mx, my, fx, fy: int) -> int {
	bfs(g, 0, mx, my, fx, fy)
	bfs(g, 1, fx, fy, mx, my)
	n := 0
	for row in TOP + 1 ..< H - 1 {
		for col in 2 ..< W - 2 {
			a, b := dist[0][row][col], dist[1][row][col]
			if a >= 0 && (b < 0 || a < b) {n += 1} else if b >= 0 && (a < 0 || b < a) {n -= 1}
		}
	}
	return n
}

computer_dir :: proc(g: ^Game) -> Dir {
	me := g.p[1]
	foe := g.p[0]
	cur := me.dir
	choices: [4]Dir
	nc := 0
	for d in Dir.Up ..= Dir.Right {
		if cur != .None && d == OPPOSITE[cur] {continue}
		choices[nc] = d
		nc += 1
	}
	switch g.kind {
	case .Two_Players:
		return cur
	case .Rookie:
		// keeps going unless the next cell is lit, now and then turns for no reason
		safe: [4]Dir
		ns := 0
		for d in choices[:nc] {
			if !is_lit(g, me.x + DX[d], me.y + DY[d]) {safe[ns] = d; ns += 1}
		}
		if ns == 0 {return cur == .None ? .Left : cur}
		straight_ok := cur != .None && !is_lit(g, me.x + DX[cur], me.y + DY[cur])
		if straight_ok && next_random(g) > 0.04 {return cur}
		return safe[rand_int(g, ns)]
	case .Ace:
		// takes the way that leaves it the most cells it can reach before the foe can
		best := cur == .None ? Dir.Left : cur
		best_score := -1 << 30
		for d in choices[:nc] {
			nx, ny := me.x + DX[d], me.y + DY[d]
			if is_lit(g, nx, ny) {continue}
			s := territory(g, nx, ny, foe.x, foe.y) * 4
			if d == cur {s += 2}
			s += rand_int(g, 2)
			if s > best_score {best_score = s; best = d}
		}
		return best
	}
	return cur
}
