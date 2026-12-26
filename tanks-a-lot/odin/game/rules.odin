package tanks

// Tanks-a-Lot, after Mark Koenig (SoftSide, February 1981). The listing's maze and controls: turn left, turn right,
// forward, fire. A hit sends both home; ten win. The computer drivers are new.

W :: 21
H :: 13
MAZE := [H]string {
	"#####################",
	"#...................#",
	"#.#####.#####.#####.#",
	"#.#...............#.#",
	"#.#.#.###.#.###.#.#.#",
	"#...#.#.......#.#...#",
	"#.#.#.#.#####.#.#.#.#",
	"#...#.#.......#.#...#",
	"#.#.#.###.#.###.#.#.#",
	"#.#...............#.#",
	"#.###.#########.###.#",
	"#...................#",
	"#####################",
}
HOME := [2][2]int{{1, 1}, {19, 11}}
FACE := [2]int{1, 3}
DIR := [4][2]int{{0, -1}, {1, 0}, {0, 1}, {-1, 0}} // up, right, down, left

HITS :: 10
MOVE :: f32(0.2)
TURN :: f32(0.17)
SHELL :: f32(17) // cells a second
RELOAD :: f32(0.55)
REST :: f32(1.3)

Input :: struct {left, right, forward, fire: bool}
Driver :: enum u8 {Recruit, Sergeant, Captain, Friend}
WARY := [Driver]int{.Recruit = 0, .Sergeant = 25, .Captain = 40, .Friend = 0} // squares it goes round to stay out of a line of fire
THINK := [Driver]f32{.Recruit = 0.55, .Sergeant = 0.26, .Captain = 0.14, .Friend = 9}

Tank :: struct {
	at, from: [2]int,
	slide:    f32, // 1 to 0 on the way from `from`
	dir:      int,
	busy:     f32,
	reload:   f32,
	hits:     int,
	shell:    struct {
		on:   bool,
		at:   [2]int,
		dir:  int,
		part: f32,
	},
	think:    f32,
}

Event :: enum u8 {Drive, Turn, Fire, Wall, Hit, Over}
Events :: bit_set[Event]

Game :: struct {
	driver: Driver,
	tank:   [2]Tank,
	rest:   f32, // after a hit
	struck: int, // who was hit, -1 none
	over:   bool,
	time:   f32,
	quiet:  f32, // since the last hit
	rng:    u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

open :: proc(p: [2]int) -> bool {return p.x >= 0 && p.y >= 0 && p.x < W && p.y < H && MAZE[p.y][p.x] != '#'}

start :: proc(g: ^Game, driver: Driver, seed: u64) {
	g^ = {driver = driver, rng = seed | 1}
	for _ in 0 ..< 8 {rnd(g, 2)}
	home(g)
}

home :: proc(g: ^Game) {
	g.struck, g.quiet = -1, 0
	for &t, i in g.tank {t = {at = HOME[i], from = HOME[i], dir = FACE[i], hits = t.hits, think = 0.3 + f32(rnd(g, 150)) / 100}}
}

step :: proc(g: ^Game, hold: [2]Input, dt: f32) -> (e: Events) {
	if g.over {return}
	if g.rest > 0 {
		g.rest -= dt
		if g.rest <= 0 {home(g)}
		return
	}
	g.time += dt
	g.quiet += dt
	for i in 0 ..< 2 {
		t := &g.tank[i]
		foe := &g.tank[1 - i]
		in_ := hold[i]
		if i == 1 && g.driver != .Friend {in_ = think(g, 1, g.driver, dt)}
		t.busy = max(t.busy - dt, 0)
		t.reload = max(t.reload - dt, 0)
		t.slide = max(t.slide - dt / MOVE, 0)
		if in_.fire && t.reload <= 0 && !t.shell.on {
			t.shell = {on = true, at = t.at, dir = t.dir, part = 0.6}
			t.reload = RELOAD
			e += {.Fire}
		}
		if t.busy <= 0 {
			if in_.left != in_.right {
				t.dir = (t.dir + (in_.right ? 1 : 3)) % 4
				t.busy = TURN
				e += {.Turn}
			} else if in_.forward {
				if n := t.at + DIR[t.dir]; open(n) && n != foe.at {
					t.from, t.at, t.slide, t.busy = t.at, n, 1, MOVE
					e += {.Drive}
				}
			}
		}
	}
	for i in 0 ..< 2 {
		s := &g.tank[i].shell
		if !s.on {continue}
		s.part += dt * SHELL
		for s.part >= 1 && s.on {
			s.part -= 1
			s.at += DIR[s.dir]
			if !open(s.at) {s.on = false; e += {.Wall}} else if s.at == g.tank[1 - i].at {
				s.on = false
				g.tank[i].hits += 1
				g.struck, g.rest = 1 - i, REST
				e += {.Hit}
				if g.tank[i].hits == HITS {g.over = true; e += {.Over}}
				return
			}
		}
	}
	return
}

// The direction from a to b if nothing stands between them, or -1.
sight :: proc(a, b: [2]int) -> int {
	if a == b || a.x != b.x && a.y != b.y {return -1}
	dir := a.x == b.x ? b.y < a.y ? 0 : 2 : b.x > a.x ? 1 : 3
	for p := a; p != b; p += DIR[dir] {if !open(p) {return -1}}
	return dir
}

// One order at a time, as often as the driver can think.
think :: proc(g: ^Game, me: int, d: Driver, dt: f32) -> (in_: Input) {
	t := &g.tank[me]
	foe := &g.tank[1 - me]
	t.think -= dt
	if t.think > 0 || t.busy > dt {return}
	t.think = THINK[d] * (0.7 + f32(rnd(g, 60)) / 100)
	turn :: proc(t: ^Tank, to: int) -> Input {return (to - t.dir + 4) % 4 == 3 ? {left = true} : {right = true}}
	see := sight(t.at, foe.at)
	coming := foe.shell.on && sight(foe.shell.at, t.at) == foe.shell.dir
	if d != .Recruit && coming {
		// out of the line of fire, if one move does it
		if t.dir % 2 != foe.dir % 2 && open(t.at + DIR[t.dir]) {return {forward = true}}
	}
	if see >= 0 {
		if t.dir == see {return {fire = t.reload <= 0}}
		return turn(t, see)
	}
	if d == .Recruit && rnd(g, 3) == 0 {return rnd(g, 2) == 0 ? {left = true} : {forward = true}}
	// the cheapest way to a spot that sees the enemy; the better ones keep off the line the enemy looks along
	BIG :: 1 << 20
	cost: [H][W]int
	from: [H][W][2]int
	for &r in cost {for &c in r {c = BIG}}
	cost[t.at.y][t.at.x] = 0
	queue: [dynamic; W * H * 8][2]int
	append(&queue, t.at)
	for k := 0; k < len(queue); k += 1 {
		q := queue[k]
		for v in DIR {
			n := q + v
			if !open(n) || n == foe.at {continue}
			c := cost[q.y][q.x] + 1
			if sight(foe.at, n) == foe.dir {c += g.quiet > 20 ? 0 : WARY[d]} // but nobody waits for ever
			if c < cost[n.y][n.x] {
				cost[n.y][n.x], from[n.y][n.x] = c, q
				if len(queue) < cap(queue) {append(&queue, n)}
			}
		}
	}
	goal, best := t.at, BIG
	for y in 0 ..< H {for x in 0 ..< W {
			p := [2]int{x, y}
			if p == t.at || cost[y][x] == BIG || sight(p, foe.at) < 0 {continue}
			if c := cost[y][x] + rnd(g, 3); c < best {best, goal = c, p}
		}}
	if goal == t.at {return}
	for from[goal.y][goal.x] != t.at {goal = from[goal.y][goal.x]}
	want := sight(t.at, goal)
	if t.dir == want {return {forward = true}}
	return turn(t, want)
}
